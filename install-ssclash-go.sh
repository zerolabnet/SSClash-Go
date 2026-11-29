#!/bin/sh
# SSClash-Go bootstrap installer — detects platform and runs the matching script.
#
# OpenWrt / Keenetic:
#   echo "[ssclash-go] downloading installer..." >&2
#   if wget -T 30 -O /tmp/install-ssclash-go.sh \
#     https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh \
#     && [ -s /tmp/install-ssclash-go.sh ]; then
#     ash /tmp/install-ssclash-go.sh
#   else
#     echo "[ssclash-go] ERROR: download failed" >&2
#     false
#   fi
#
# Linux (systemd):
#   echo "[ssclash-go] downloading installer..." >&2
#   if curl -fL --retry 2 --connect-timeout 15 --max-time 120 \
#     -o /tmp/install-ssclash-go.sh \
#     https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh \
#     && [ -s /tmp/install-ssclash-go.sh ]; then
#     sudo sh /tmp/install-ssclash-go.sh
#   else
#     echo "[ssclash-go] ERROR: download failed" >&2
#     false
#   fi
#
# Override detection: SSCLASH_PLATFORM=openwrt|keenetic|linux
set -e

echo "[ssclash-go] bootstrap loaded" >&2

REPO="zerolabnet/SSClash-Go"
BRANCH="${SSCLASH_INSTALL_BRANCH:-main}"
GITHUB_RAW="https://github.com/${REPO}/raw/refs/heads/${BRANCH}"
# FETCH_ERR captures the stderr of the last fetch attempt so a total failure
# can speak the underlying reason instead of a bare timeout.
FETCH_ERR="${TMPDIR:-/tmp}/.ssclash-fetch.err"

say()  { echo "[ssclash-go] $*"; }
warn() { echo "[ssclash-go] ! $*" >&2; }
die()  { echo "[ssclash-go] ERROR: $*" >&2; exit 1; }

# fetch_error_advice turns the captured stderr of the last fetch attempt into
# one actionable line; empty output keeps the generic hint.
fetch_error_advice() {
	case "$1" in
		*certificate*|*locally*verify*|*issuer*)
			printf '%s' "TLS certificate could not be verified — install CA certificates (ca-bundle) with the package manager"
			;;
		*ssl*|*SSL*|*openssl*|*TLS*|*tls*)
			printf '%s' "the fetcher has no HTTPS support — install wget-ssl (or curl) and CA certificates with the package manager"
			;;
		*Connection*timed*out*|*timed*out*|*Connection*error*|*Failed*to*connect*)
			printf '%s' "the connection to GitHub timed out — this network likely blocks or throttles GitHub; try another network or a VPN"
			;;
		*Network*is*unreachable*|*No*route*to*host*)
			printf '%s' "the route to GitHub is unreachable — often broken IPv6 or routing; check the WAN setup"
			;;
		*bad*address*|*not*known*|*Name*or*service*|*Temporary*failure*|*resolve*|*Try*again*)
			printf '%s' "DNS lookup failed — check the router resolver"
			;;
		*403*|*rate*limit*)
			printf '%s' "GitHub answered HTTP 403 (rate limit) — retry in a few minutes"
			;;
		*404*|*Not*Found*)
			printf '%s' "GitHub answered HTTP 404 — the expected file is missing"
			;;
		*)
			printf '%s' ""
			;;
	esac
}

# fetch_fail_detail speaks the captured stderr of the last fetch attempt.
fetch_fail_detail() {
	_last="$(tail -n 1 "$FETCH_ERR" 2>/dev/null || true)"
	[ -n "$_last" ] || return 0
	warn "last fetch error: ${_last}"
	_adv="$(fetch_error_advice "${_last}")"
	[ -n "${_adv}" ] && warn "${_adv}"
	return 0
}

detect_platform() {
	if [ -n "${SSCLASH_PLATFORM:-}" ]; then
		case "$(echo "$SSCLASH_PLATFORM" | tr 'A-Z' 'a-z')" in
			openwrt)  echo openwrt; return 0 ;;
			keenetic) echo keenetic; return 0 ;;
			linux)    echo linux; return 0 ;;
			*) die "unknown SSCLASH_PLATFORM=$SSCLASH_PLATFORM (use openwrt, keenetic, linux)" ;;
		esac
	fi
	if [ -f /etc/openwrt_release ]; then
		echo openwrt
		return 0
	fi
	for m in /bin/ndm /bin/ndmc /usr/sbin/ndmc /etc/ndm; do
		if [ -e "$m" ]; then
			echo keenetic
			return 0
		fi
	done
	echo linux
}

ssclash_is_running() {
	pidof ssclash >/dev/null 2>&1 && return 0
	if [ -f /var/run/ssclash.pid ]; then
		_p="$(cat /var/run/ssclash.pid 2>/dev/null)"
		[ -n "$_p" ] && [ -d "/proc/$_p" ] \
			&& grep -q ssclash "/proc/$_p/cmdline" 2>/dev/null && return 0
	fi
	command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet ssclash.service 2>/dev/null && return 0
	return 1
}

# Stop SSClash (and its Mihomo child) so transparent proxy does not break GitHub
# downloads and so in-use binaries can be replaced safely.
stop_ssclash_if_running() {
	ssclash_is_running || pidof clash >/dev/null 2>&1 || return 0

	_stopped=0
	if [ -x /etc/init.d/ssclash ]; then
		warn "stopping /etc/init.d/ssclash for reliable download / upgrade..."
		/etc/init.d/ssclash stop 2>/dev/null || true
		_stopped=1
	elif [ -x /opt/etc/init.d/S99ssclash ]; then
		warn "stopping /opt/etc/init.d/S99ssclash for reliable download / upgrade..."
		/opt/etc/init.d/S99ssclash stop 2>/dev/null || true
		_stopped=1
	elif command -v systemctl >/dev/null 2>&1; then
		warn "stopping ssclash.service for reliable download / upgrade..."
		systemctl stop ssclash.service 2>/dev/null || true
		_stopped=1
	elif pidof ssclash >/dev/null 2>&1; then
		warn "stopping leftover ssclash process..."
		kill $(pidof ssclash) 2>/dev/null || true
		_stopped=1
	fi
	if [ "$_stopped" = "1" ] || pidof ssclash >/dev/null 2>&1 || pidof clash >/dev/null 2>&1; then
		_i=0
		while pidof ssclash >/dev/null 2>&1 && [ "$_i" -lt 20 ]; do
			sleep 1
			_i=$((_i + 1))
		done
		if pidof clash >/dev/null 2>&1; then
			warn "stopping leftover Mihomo (clash) process..."
			kill $(pidof clash) 2>/dev/null || true
			sleep 1
			kill -9 $(pidof clash) 2>/dev/null || true
		fi
	fi
}

fetch_url_once() {
	_url="$1"
	_out="$2"
	_max="${SSCLASH_FETCH_MAX_TIME:-120}"
	if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
		die "wget or curl required"
	fi
	: > "$FETCH_ERR" 2>/dev/null
	if command -v curl >/dev/null 2>&1; then
		if curl -fsSL --retry 2 --connect-timeout 15 --max-time "$_max" -o "$_out" "$_url" 2>"$FETCH_ERR" \
			&& [ -s "$_out" ]; then
			return 0
		fi
	fi
	if command -v wget >/dev/null 2>&1; then
		# No -t: OpenWrt stock wget is often uclient-fetch and rejects GNU-only flags.
		if wget -T "$_max" -qO "$_out" "$_url" 2>>"$FETCH_ERR" \
			&& [ -s "$_out" ]; then
			return 0
		fi
	fi
	return 1
}

# OpenWrt ships uclient-fetch as wget; GitHub HTTPS is more reliable with wget-ssl
# (or curl) plus ca-bundle. opkg mirrors usually still work so this can self-heal.
ensure_openwrt_https_tools() {
	[ -f /etc/openwrt_release ] || return 1
	say "ensuring OpenWrt HTTPS tools (ca-bundle, wget-ssl)..."
	if command -v opkg >/dev/null 2>&1; then
		opkg update >/dev/null 2>&1 || warn "opkg update failed (continuing)"
		opkg install ca-bundle >/dev/null 2>&1 || true
		if opkg install wget-ssl >/dev/null 2>&1; then
			say "wget-ssl installed"
			return 0
		fi
		if opkg install curl >/dev/null 2>&1; then
			say "curl installed"
			return 0
		fi
	elif command -v apk >/dev/null 2>&1; then
		apk update >/dev/null 2>&1 || warn "apk update failed (continuing)"
		if apk add ca-bundle wget-ssl >/dev/null 2>&1; then
			say "wget-ssl installed"
			return 0
		fi
		if apk add ca-bundle curl >/dev/null 2>&1; then
			say "curl installed"
			return 0
		fi
	fi
	warn "could not install wget-ssl/curl automatically"
	return 1
}

fetch_url() {
	_url="$1"
	_out="$2"
	_plat="${3:-}"
	if fetch_url_once "$_url" "$_out"; then
		return 0
	fi
	warn "download failed - stopping ssclash (if running) and retrying once..."
	stop_ssclash_if_running
	if fetch_url_once "$_url" "$_out"; then
		return 0
	fi
	if [ "$_plat" = "openwrt" ]; then
		warn "download still failing - installing wget-ssl/ca-bundle and retrying..."
		ensure_openwrt_https_tools || true
		fetch_url_once "$_url" "$_out"
		return $?
	fi
	return 1
}

fetch_installer() {
	_out="$1"
	_path="$2"
	_plat="$3"
	_url="${GITHUB_RAW}/${_path}"
	say "fetching ${_path}..."
	if fetch_url "$_url" "$_out" "$_plat"; then
		return 0
	fi
	fetch_fail_detail
	die "download failed: ${_url} (check DNS/HTTPS: nslookup github.com; on OpenWrt: opkg update && opkg install ca-bundle wget-ssl)"
}

verify_installer() {
	_file="$1"
	if grep -q 'github_get\|install_bin\|install_file' "$_file" 2>/dev/null; then
		return 0
	fi
	die "downloaded installer looks invalid — save manually: wget -O /tmp/i.sh ${GITHUB_RAW}/${subpath}"
}

platform=$(detect_platform)
case "$platform" in
	openwrt)  subpath="packaging/openwrt/install-openwrt.sh" ;;
	keenetic) subpath="packaging/keenetic/install-keenetic.sh" ;;
	linux)    subpath="packaging/linux/install-linux.sh" ;;
	*) die "unsupported platform: $platform" ;;
esac

say "platform: ${platform}"

TMP="$(mktemp)"
cleanup() { rm -f "$TMP"; }
trap cleanup EXIT INT HUP TERM

fetch_installer "$TMP" "$subpath" "$platform"
verify_installer "$TMP"

exec sh "$TMP" "$@"
