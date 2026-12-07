#!/bin/sh
# Keenetic detect_arch: KeeneticOS reports "mips" on little-endian models, so the
# byte order comes from the Entware arch, then from a native ELF header. Runs
# elf_byte_order, detect_arch and refuse_foreign_bin from the installer with
# stubbed uname/opkg. Does not touch the network.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
FAILS=0
KEENETIC="$ROOT/packaging/keenetic/install-keenetic.sh"

note_ok() { printf 'ok: %s\n' "$1"; }
note_fail() { printf 'FAIL: %s\n' "$1" >&2; FAILS=$((FAILS + 1)); }

extract_fn() {
	awk -v fn="$2" '
		$0 ~ "^" fn "\\(\\)" { p = 1 }
		p { print }
		p && /^}/ { exit }
	' "$1"
}

expect_eq() {
	_got=$1
	_want=$2
	_name=$3
	if [ "$_got" = "$_want" ]; then
		note_ok "$_name"
	else
		note_fail "$_name got [${_got}] want [${_want}]"
	fi
}

WORKDIR=$(mktemp -d)
trap 'rm -rf "$WORKDIR"' EXIT INT TERM

# e_ident up to EI_DATA: 01 is little-endian, 02 is big-endian.
printf '\177\105\114\106\001\001' > "$WORKDIR/le32"
printf '\177\105\114\106\002\001' > "$WORKDIR/le64"
printf '\177\105\114\106\001\002' > "$WORKDIR/be32"
printf '\177\105\114\106\002\002' > "$WORKDIR/be64"
printf '#!/bin/sh\n' > "$WORKDIR/script"
: > "$WORKDIR/empty"

RUNNER="$WORKDIR/runner.sh"
{
	printf '%s\n' '#!/bin/sh' 'set -eu'
	printf '%s\n' 'die() { printf "ERR %s\n" "$*" >&2; exit 1; }'
	printf '%s\n' 'warn() { printf "WARN %s\n" "$*" >&2; }'
	printf '%s\n' 'info() { :; }'
	# real_elf_byte_order stays reachable once a stub replaces elf_byte_order.
	extract_fn "$KEENETIC" elf_byte_order | sed 's/^elf_byte_order()/real_elf_byte_order()/'
	extract_fn "$KEENETIC" elf_byte_order
	extract_fn "$KEENETIC" detect_arch
	extract_fn "$KEENETIC" refuse_foreign_bin
	extract_fn "$KEENETIC" install_ssclash
} > "$RUNNER"

MOCK_UNAME="$WORKDIR/uname"
MOCK_OPKG="$WORKDIR/opkg"
mkdir -p "$MOCK_UNAME" "$MOCK_OPKG"
cat > "$MOCK_UNAME/uname" << 'EOF'
#!/bin/sh
printf '%s\n' "${STUB_UNAME_M:?}"
EOF
cat > "$MOCK_OPKG/opkg" << 'EOF'
#!/bin/sh
[ "$1" = print-architecture ] || exit 2
printf '%s\n' "${STUB_OPKG_ARCH:?}"
EOF
chmod +x "$MOCK_UNAME/uname" "$MOCK_OPKG/opkg"

cat > "$WORKDIR/detect.sh" << 'EOF'
#!/bin/sh
. "$1"
elf_byte_order() { printf '%s\n' "$STUB_NATIVE"; }
detect_arch
printf '%s %s\n' "$SSCLASH_ASSET" "$MIHOMO_ARCH"
EOF

# host.sh stands in for the firmware: /bin/busybox answers with $STUB_NATIVE
# while the binary under test keeps the real probe. The action script is then
# sourced; after the shift it finds its own arguments from $2 on.
cat > "$WORKDIR/host.sh" << 'EOF'
#!/bin/sh
. "$1"
elf_byte_order() {
	case "$1" in
		/bin/busybox) printf '%s\n' "$STUB_NATIVE" ;;
		*) real_elf_byte_order "$1" ;;
	esac
}
SSCLASH_ASSET=mipsle-softfloat
shift
. "$1"
EOF

cat > "$WORKDIR/guard.sh" << 'EOF'
#!/bin/sh
refuse_foreign_bin "$2" "${2##*/}"
printf 'accepted\n'
EOF

cat > "$WORKDIR/install.sh" << 'EOF'
#!/bin/sh
say() { :; }
asset_digest() { printf '%s\n' deadbeef; }
github_get() { cp "$STUB_BINARY" "$2"; }
check_sha256() { return 0; }
install_bin() { printf 'installed\n'; }
SSCLASH_BIN=/opt/clash/bin/ssclash
FROM=""
RELEASE_JSON="{}"
SSCLASH_BIN_URL="https://example.invalid/download/$4"
if [ "$3" = from ]; then
	FROM="$STUB_BINARY"
fi
install_ssclash
EOF

probe() {
	sh -c '. "$1"; elf_byte_order "$2"' sh "$RUNNER" "$1"
}

# detect <uname -m> <opkg print-architecture, "" without opkg> <native byte order, "" unknown>
detect() {
	_path="$PATH"
	if [ -n "$2" ]; then
		_path="$MOCK_OPKG:$_path"
	fi
	STUB_UNAME_M="$1" STUB_OPKG_ARCH="$2" STUB_NATIVE="$3" \
		PATH="$MOCK_UNAME:$_path" sh "$WORKDIR/detect.sh" "$RUNNER" 2> "$WORKDIR/detect.err"
}

# check_detect <name> <uname -m> <opkg output> <native byte order> <asset> [warn]
# warn: the run must say that it trusted uname -m. Otherwise stderr stays empty.
check_detect() {
	_got=$(detect "$2" "$3" "$4") || { note_fail "$1 (exit $?)"; return; }
	expect_eq "$_got" "$5 $5" "$1"
	if [ "${6:-}" = warn ]; then
		if grep -q 'trusting uname -m' "$WORKDIR/detect.err"; then
			note_ok "$1 says it trusted uname -m"
		else
			note_fail "$1 trusted uname -m silently"
		fi
	elif [ -s "$WORKDIR/detect.err" ]; then
		note_fail "$1 needed a fallback: $(cat "$WORKDIR/detect.err")"
	else
		note_ok "$1 needed no fallback"
	fi
}

# run_host <guard.sh|install.sh> <binary> <native byte order> [from|download] [asset]
# The binary lands in $2 of the called script, the optional pair in $3 and $4.
run_host() {
	_out=$(STUB_NATIVE="$3" STUB_BINARY="$WORKDIR/$2" \
		sh "$WORKDIR/host.sh" "$RUNNER" "$WORKDIR/$1" "$WORKDIR/$2" "${4:-}" "${5:-}" \
		2> "$WORKDIR/host.err") && _rc=0 || _rc=$?
}

# expect_refused <name> <error>: the last run_host failed with this on stderr.
expect_refused() {
	if [ "$_rc" = 0 ]; then
		note_fail "$1 (accepted)"
	else
		expect_eq "$(cat "$WORKDIR/host.err")" "$2" "$1"
	fi
}

# expect_accepted <name> <output>: the last run_host printed this.
expect_accepted() {
	if [ "$_rc" != 0 ]; then
		note_fail "$1 (exit $_rc)"
	else
		expect_eq "$_out" "$2" "$1"
	fi
}

# --- elf_byte_order ----------------------------------------------------------
expect_eq "$(probe "$WORKDIR/le32")" "little" "ELF32 LE is little"
expect_eq "$(probe "$WORKDIR/le64")" "little" "ELF64 LE is little"
expect_eq "$(probe "$WORKDIR/be32")" "big" "ELF32 BE is big"
expect_eq "$(probe "$WORKDIR/be64")" "big" "ELF64 BE is big"
expect_eq "$(probe "$WORKDIR/script")" "" "a script has no byte order"
expect_eq "$(probe "$WORKDIR/empty")" "" "an empty file has no byte order"
expect_eq "$(probe "$WORKDIR/missing")" "" "a missing file has no byte order"

# --- detect_arch --------------------------------------------------------------
# opkg print-architecture on a Keenetic Giant (KN-2610), issue #71.
GIANT='arch all 100
arch mipsel-3.4 150
arch mipsel-3.4_kn 200'
DSL='arch all 100
arch mips-3.4 150'
NOARCH='arch all 100
arch noarch 200
arch mipsel-3.4 150'
HARD='arch all 100
arch mipsel-3.4_hardfloat 150'

check_detect "Keenetic Giant picks mipsle" mips "$GIANT" "" mipsle-softfloat
check_detect "Entware mipsel agrees with uname mipsel" mipsel "$GIANT" little mipsle-softfloat
check_detect "big-endian Keenetic picks mips" mips "$DSL" big mips-softfloat
check_detect "arch noarch is skipped" mips "$NOARCH" "" mipsle-softfloat
check_detect "hardfloat arch picks hardfloat" mips "$HARD" "" mipsle-hardfloat
check_detect "without opkg a native LE ELF picks mipsle" mips "" little mipsle-softfloat
check_detect "without opkg a native BE ELF picks mips" mips "" big mips-softfloat
check_detect "uname mipsel is the last resort" mipsel "" "" mipsle-softfloat warn
check_detect "uname mips is the last resort" mips "" "" mips-softfloat warn
check_detect "aarch64 picks arm64" aarch64 'arch all 100
arch aarch64-3.10 150' little arm64
check_detect "armv7l picks armv7" armv7l 'arch all 100
arch armv7sf-k2.6 150' little armv7

if _out=$(detect mips64 "$GIANT" little); then
	note_fail "unsupported CPU accepted: ${_out}"
else
	expect_eq "$(cat "$WORKDIR/detect.err")" \
		"ERR unsupported CPU: mips64 (supported: aarch64, mipsel, mips, armv7l)" "unsupported CPU is rejected"
fi

# --- refuse_foreign_bin and install_ssclash -----------------------------------
BE_ON_LE='ERR be32 is big-endian but this host runs little-endian binaries — use ssclash-linux-mipsle-softfloat'
MIPS_ON_LE='ERR ssclash-linux-mips-softfloat is big-endian but this host runs little-endian binaries — use ssclash-linux-mipsle-softfloat'

run_host guard.sh be32 little
expect_refused "guard names both byte orders and the asset" "$BE_ON_LE"
run_host guard.sh be32 big
expect_accepted "guard accepts a BE file on a BE host" "accepted"
run_host guard.sh le32 little
expect_accepted "guard accepts an LE file on an LE host" "accepted"
run_host guard.sh be32 ""
expect_accepted "guard steps aside when the host is unknown" "accepted"
run_host guard.sh script little
expect_accepted "guard leaves a non-ELF file to the later checks" "accepted"

run_host install.sh be32 little from
expect_refused "--from refuses the other byte order" "$BE_ON_LE"
run_host install.sh le32 little from
expect_accepted "--from installs a matching binary" "installed"
run_host install.sh be32 little download ssclash-linux-mips-softfloat
expect_refused "download refuses the other byte order" "$MIPS_ON_LE"
run_host install.sh le32 little download ssclash-linux-mipsle-softfloat
expect_accepted "download installs a matching binary" "installed"

printf 'keenetic-arch-fixture: %s checks failed\n' "$FAILS"
[ "$FAILS" -eq 0 ]
