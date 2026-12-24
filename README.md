Read this in other languages:
- [Русский](README.ru.md)

<p align="center">
  <img src=".github/assets/images/logos/SSClash.png" alt="SSClash" width="200">
</p>

<p align="center"><em>Super Simple Clash — centralized selective routing and transparent proxy powered by Mihomo (Clash.Meta)</em></p>

**SSClash** is a self-contained daemon with an embedded web UI and a native firewall and policy-routing engine for routers and Linux gateways. It requires no LuCI packages or OpenWrt SDK and serves as the modern Go successor to the original [zerolabnet/SSClash](https://github.com/zerolabnet/SSClash) LuCI application while keeping the familiar `/opt/clash` directory layout.

---

## Contents

- [Highlights](#highlights)
- [Quick Start](#quick-start)
  - [1. Install SSClash](#1-install-ssclash)
  - [2. First Run](#2-first-run)
- [Updating SSClash and the kernel](#updating-ssclash-and-the-kernel)
  - [Update from the Web UI (Recommended)](#update-from-the-web-ui-recommended)
  - [Update via the Installer (`--update`)](#update-via-the-installer---update)
- [Common Installation Scenarios & Flags](#common-installation-scenarios--flags)
  - [Installer Options Reference](#installer-options-reference)
  - [Offline & Manual Installation](#offline--manual-installation)
- [Operating Modes & Proxy Modes](#operating-modes--proxy-modes)
  - [Gateway vs. Server Mode](#gateway-vs-server-mode)
  - [Proxy Modes (Gateway)](#proxy-modes-gateway)
  - [Platform Notes: Keenetic](#platform-notes-keenetic)
- [Settings & Traffic Control](#settings--traffic-control)
  - [Interface Selection Modes](#interface-selection-modes)
  - [DNS Interception & DoT/DoH Blocking](#dns-interception--dotdoh-blocking)
  - [Parental DNS Filter](#parental-dns-filter)
  - [Firewall Options & Filtering](#firewall-options--filtering)
  - [Maintenance, RAM Storage, HWID & Backups](#maintenance-ram-storage-hwid--backups)
- [Web UI Guide](#web-ui-guide)
  - [Configuration, Profiles, Subscriptions & Listeners](#configuration-profiles-subscriptions--listeners)
  - [Rule Lists & Fake-IP Whitelist](#rule-lists--fake-ip-whitelist)
  - [DNS Filtering](#dns-filtering)
  - [Built-in Mihomo Dashboard](#built-in-mihomo-dashboard)
  - [Smart Groups (kernels with Smart group support)](#smart-groups-kernels-with-smart-group-support)
  - [System Log](#system-log)
- [Technical Reference](#technical-reference)
  - [Directory Layout & Migration](#directory-layout--migration)
  - [Command-Line Interface (CLI)](#command-line-interface-cli)
  - [Environment Variables](#environment-variables)
  - [Key Constants & Release Assets](#key-constants--release-assets)
- [Uninstall](#uninstall)
- [License & Support](#license--support)

---

## Highlights

- **Single static binary for every architecture** — pre-built binaries for `amd64`, `arm64`, `armv5`/`v6`/`v7`, `386`, `loong64`, `riscv64`, `ppc64le`, `s390x`, and `mips`/`mipsle` (hardfloat and softfloat). The web UI is embedded directly into the daemon.
- **Full-featured web UI (English & Russian)** — **Configuration** editor, **Settings**, **Rule Lists**, built-in **Proxies / Connections / Rules / Core Logs** dashboard with full **Smart group** tooling on kernels with Smart group support, live **System Log**, and **DNS filtering** when the OpenWrt **Parental DNS filter** module is on.
- **Managed Mihomo core** — automatic architecture detection, one-click download and updates from GitHub Releases (**Stable** and **Alpha** channels), pre-flight `clash -t` config validation, service control, and hot reload via the Mihomo API.
- **Native firewall & routing engine** — atomic `nft -f -` ruleset (`table inet clash`) or `iptables`/`ipset` backend; **TPROXY**, **HYBRID**, **TUN**, **MIXED**, and **MIXED2** capture modes; **Explicit** and **Exclude** interface modes; Keenetic access-policy integration; QUIC and DoT/DoH blocking; port filter; per-client bypass; reserved networks; DSCP bypass and force-proxy marks; optional router self-traffic proxying; forwarded IPv6 drop; a gateway kill switch; and an optional OpenWrt **Parental DNS filter**.
- **Policy routing** — managed `ip rule` / `ip route` rules (routing tables `100`/`101`; fwmarks `0x1`/`0x2`/`0x3` on OpenWrt and Linux, or `0x80000000`/`0x10000000` with mask `0x90000000` on Keenetic).
- **Secure by default** — mandatory admin password setup on first run (`PBKDF2-HMAC-SHA256`), `HMAC`-signed session cookies, CSRF protection, and optional HTTPS (` TLS`).
- **Cross-platform** — first-class support for **OpenWrt**, **Keenetic (Entware)**, and **generic Linux (systemd)**.

---

## Quick Start

### 1. Install SSClash

The autoinstaller detects your OS and CPU architecture, installs `/opt/clash/bin/ssclash`, installs a proxy kernel (on a terminal it asks which kernel; otherwise Mihomo Stable), and registers the system service.

> [!NOTE]
> If SSClash is already running, the installer **stops the service first** so active transparent-proxy rules do not interrupt GitHub downloads and binaries can be replaced safely.

#### OpenWrt

Stock OpenWrt includes `wget` (`uclient-fetch`) and `ash` out of the box, but the stock `wget` has no HTTPS support: without `wget-ssl` and CA certificates the download may fail with an unhelpful connection error (`Connection timed out`). Run on the router over SSH:

```bash
# OpenWrt >= 25 (apk):
apk update && apk add wget-ssl ca-bundle && wget -O /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && ash /tmp/install-ssclash-go.sh

# OpenWrt < 25 (opkg):
opkg update && opkg install wget-ssl ca-bundle && wget -O /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && ash /tmp/install-ssclash-go.sh
```

#### Keenetic (Entware)

1. Set up **Entware** on a USB drive.
2. In the Keenetic web UI (**General system settings → Components**), make sure these components are installed, and **reboot the router** if prompted:
   - **Open packages (Entware)**
   - **Ext file system**
   - **Netfilter subsystem kernel modules** *(required for kernel `xt_TPROXY` / netfilter support)*
3. Connect to Entware over SSH as `root`. Because firmware BusyBox `wget` lacks HTTPS support (`not an http or ftp url`), install `wget-ssl` and `ca-bundle` from Entware first, then run the installer:

```bash
opkg update && opkg install wget-ssl ca-bundle && export PATH="/opt/bin:/opt/sbin:$PATH" && wget -O /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && ash /tmp/install-ssclash-go.sh
```

#### Generic Linux (systemd)

Requires `systemd`, `ip` (`iproute2`), `nft` or `iptables`, and `curl`:

```bash
curl -fsSL -o /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && sudo sh /tmp/install-ssclash-go.sh
```

---

### 2. First Run

1. Open `http://<router-or-host-ip>:9091` in your browser (or your custom `--port` / HTTPS address) and **choose an admin password**.
   - The web UI is available in **English** and **Russian**. The language switcher in the header remembers your selection (`Auto` uses your browser language). Changing the language reloads the page, and signing out does not reset the selected language.
2. Open the **Configuration** tab — SSClash creates a working default `config.yaml` on first start. Add your proxy subscription (**Add subscription**), paste share links, or load a full remote config (**Load from URL**).
3. Click **Start** in the top toolbar.

> [!TIP]
> If you chose `--kernel=skip` or the kernel download was interrupted, open **Settings** and download a kernel before starting the service.

---

## Updating SSClash and the kernel

### Update from the Web UI (Recommended)

You can update both SSClash and the proxy kernel directly from **Settings** without SSH:

1. **Update SSClash**: Open **Settings → SSClash** (top card). Click **Check updates** to query the latest stable GitHub release, then click **Update**. SSClash replaces `/opt/clash/bin/ssclash` and restarts the service automatically. *(On systemd Linux, the service user must have permission to run `systemctl restart ssclash.service`.)*
2. **Update the proxy kernel**: Open **Settings → Proxy kernel**. Select the kernel (**Mihomo Stable**, **Mihomo Alpha**, **Prizrak Core**, or **Prizrak Kroha**) and click **Check updates** or **Download / Update**.
   - On `amd64`, downloading the kernel from the web UI selects a build the processor can execute: the standard `mihomo-linux-amd64` asset is built for `x86-64-v3`, while older processors receive a `v1` or `compatible` build if present in the release.
   - On small flash storage, SSClash streams the new kernel directly over the old binary without keeping a second uncompressed copy in `/tmp`, and automatically cleans up temporary `.mihomo-new.*` files if a download fails.

### Update via the Installer (`--update`)

Passing `--update` to the installer upgrades **only** the SSClash binary and the selected kernel (when a newer release exists). Your operating mode (`gateway`/`server`), listen address, TLS configuration, `config.yaml`, and service unit/init script are preserved.

**OpenWrt & Keenetic (Entware):**

```bash
export PATH="/opt/bin:/opt/sbin:$PATH" && wget -O /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && ash /tmp/install-ssclash-go.sh --update
```

*(If the stock `wget` lacks HTTPS support and the command fails with a connection error, run `opkg update && opkg install wget-ssl ca-bundle` first.)*

**Generic Linux (systemd):**

```bash
curl -fsSL -o /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && sudo sh /tmp/install-ssclash-go.sh --update
```

---

## Common Installation Scenarios & Flags

Each command below downloads a fresh copy of the installer to `/tmp/install-ssclash-go.sh` and runs it with the desired flags *(on Keenetic Entware, prepend `export PATH="/opt/bin:/opt/sbin:$PATH" && ` if `/opt/bin` is not already first in `PATH`)*:

- **Dedicated Proxy Server on a Linux VPS (`--mode server`)**
  Runs Mihomo as an inbound server without gateway firewall or routing rules, binds the web UI to port `8443` with a self-signed HTTPS certificate, and seeds `config.yaml` with an example `listeners:` block:
  ```bash
  curl -fsSL -o /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && sudo sh /tmp/install-ssclash-go.sh --mode server --port 8443 --tls-self-signed
  ```
- **Custom Web UI Port & Self-Signed HTTPS on a Router**
  Changes the web UI port from `9091` to `8443` and generates `$ROOT/.ssclash/tls.{crt,key}` (requires `openssl`):
  ```bash
  wget -O /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && ash /tmp/install-ssclash-go.sh --port 8443 --tls-self-signed
  ```
- **Bind Web UI to LAN IP Only**
  Restricts the web UI listener to a specific interface address instead of `0.0.0.0`:
  ```bash
  wget -O /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && ash /tmp/install-ssclash-go.sh --bind 192.168.1.1 --port 9091
  ```
- **Install SSClash without downloading a kernel (`--kernel=skip`)**
  Useful when you already have a custom `/opt/clash/bin/clash` binary or want to download the kernel later from the Web UI:
  ```bash
  wget -O /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && ash /tmp/install-ssclash-go.sh --kernel=skip
  ```
- **Update only SSClash and keep the current kernel (`--update --kernel=skip`)**
  ```bash
  wget -O /tmp/install-ssclash-go.sh https://github.com/zerolabnet/SSClash-Go/raw/refs/heads/main/install-ssclash-go.sh && ash /tmp/install-ssclash-go.sh --update --kernel=skip
  ```

### Installer Options Reference

| Flag | Description |
| :--- | :--- |
| `--port <n>` | Web UI port (default: `9091` on all interfaces). |
| `--bind <ip>` | Bind the web UI to a specific IP address (used together with `--port`). |
| `--addr <host:port>` | Full `SSCLASH_ADDR` listen address (overrides `--port` and `--bind`). |
| `--root <path>` | **OpenWrt only** — installation directory (default: `/opt/clash`; preserved across upgrades unless passed again). |
| `--tls-cert <path>` | Path to a PEM TLS certificate for the web UI (requires `--tls-key`). |
| `--tls-key <path>` | Path to a PEM TLS private key for the web UI (requires `--tls-cert`). |
| `--tls-self-signed` | Generate a self-signed certificate at `$ROOT/.ssclash/tls.{crt,key}` (requires `openssl`). |
| `--mode gateway\|server` | **Linux only** — operating mode: `gateway` (transparent proxy) or `server` (inbound server; seeds a sample `listeners:` block in `config.yaml` on fresh install). |
| `--version <tag>` | Install a specific SSClash release tag (default: latest release). |
| `--from <path>` | Install SSClash from a local binary path instead of downloading from GitHub. |
| `--kernel <id>` | Kernel id: `mihomo-stable`, `mihomo-alpha`, `prizrak-core`, `prizrak-kroha`, `skip`, or `keep`. On a terminal, the installer shows a menu when you omit `--kernel`. Without a terminal it installs `mihomo-stable`, or `keep` with `--update`. A fresh install also asks about self-signed HTTPS when you omit `--tls-*`. |
| `--update` | Upgrade an existing installation (replaces only SSClash and the selected kernel; preserves mode, address, TLS, and the service file). Can be combined with `--from`, `--version`, and `--kernel`. Do not combine with `--mode`, `--port`, `--bind`, `--addr`, `--root`, or `--tls-*`. On a terminal, an existing install asks update or reinstall when you omit `--update`. The kernel menu defaults to keep current when you omit `--kernel`. |

On a terminal the installer prints a banner, then menus for an existing install, the kernel, and the web UI port. Linux also asks for gateway or server mode. A flag skips that question. Without a terminal the defaults are a fresh install unless you pass `--update`, kernel `mihomo-stable`, gateway mode, and port `9091`.

> [!NOTE]
> Platform-specific installer scripts with identical behavior are located in `packaging/{openwrt,linux,keenetic}/`.

---

### Offline & Manual Installation

Use the sections below when your router or server cannot reach GitHub or OS package repositories directly.

<details>
<summary><strong>OpenWrt — Manual & Offline Installation / Update</strong></summary>

#### Manual Installation on OpenWrt

1. **Update package index:**
   ```bash
   # OpenWrt >= 25 (apk):
   apk update

   # OpenWrt < 25 (opkg):
   opkg update
   ```
2. **Install required kernel modules and packages:**
   - `kmod-tun` — required for TUN, MIXED, and MIXED2 modes
   - `kmod-nft-tproxy` — transparent proxy support for `firewall4` / `nftables`
   - `iptables-mod-tproxy` — transparent proxy support for legacy `firewall3` / `iptables` (OpenWrt < 22.03)
   ```bash
   # OpenWrt >= 25 (firewall4 / nftables):
   apk add kmod-tun kmod-nft-tproxy

   # OpenWrt 22.03 – 24.x (firewall4 / nftables):
   opkg install kmod-tun kmod-nft-tproxy

   # OpenWrt < 22.03 (firewall3 / iptables):
   opkg install kmod-tun iptables-mod-tproxy
   ```
3. **Download and install the SSClash binary and init service:**
   Pick the binary matching your architecture from [GitHub Releases](https://github.com/zerolabnet/SSClash-Go/releases) and replace `<tag>` with the release version:
   ```bash
   mkdir -p /opt/clash/bin
   wget -O /opt/clash/bin/ssclash \
     https://github.com/zerolabnet/SSClash-Go/releases/download/<tag>/ssclash-linux-arm64
   chmod +x /opt/clash/bin/ssclash

   wget -O /tmp/ssclash-openwrt-service.tar.gz \
     https://github.com/zerolabnet/SSClash-Go/releases/download/<tag>/ssclash-openwrt-service.tar.gz
   tar -xzf /tmp/ssclash-openwrt-service.tar.gz -C /
   /etc/init.d/ssclash enable
   /etc/init.d/ssclash start
   ```

#### Offline Update on OpenWrt

> [!IMPORTANT]
> A first-time run of `install-openwrt.sh` refreshes the package index (`opkg update` / `apk update`) and stops if the feed is unreachable, even when packages are already installed. For an existing installation, you can update completely offline.

1. Copy `packaging/openwrt/install-openwrt.sh` from this repository and the matching `ssclash-linux-*` binary to `/tmp/` on the router. (`curl` or `wget-ssl` must already be installed; if only stock `uclient-fetch` is present, the script will attempt to update the package feed.)
2. Optionally, unpack the new Mihomo binary to `/opt/clash/bin/clash` (`gunzip` the matching `mihomo-linux-*.gz` and run `chmod 755 /opt/clash/bin/clash`).
3. Run the offline update (preserves the init script, listen address, TLS settings, and install root):
   ```bash
   sh /tmp/install-openwrt.sh --update --from /tmp/ssclash-linux-arm64 --kernel=skip
   ```
4. To update the init script offline as well:
   ```bash
   /etc/init.d/ssclash stop
   tar -xzf /tmp/ssclash-openwrt-service.tar.gz -C /
   /etc/init.d/ssclash start
   ```

</details>

<details>
<summary><strong>Keenetic (Entware) — Offline Installation & Update</strong></summary>

Use this procedure when the Keenetic router has no direct access to GitHub or the Entware package repository. Download the required files on another computer and copy them to `/tmp` on the router via SCP or USB.

1. **Select the right binaries for your CPU (`uname -m`):**
   - `aarch64` / `arm64` → `ssclash-linux-arm64` and `mihomo-linux-arm64-<tag>.gz`
   - `armv7l` → `ssclash-linux-armv7` and `mihomo-linux-armv7-<tag>.gz`
   - MIPS: KeeneticOS reports `mips` from `uname -m` on little-endian models too, so take the arch from the `mipsel-…` or `mips-…` entry of `opkg print-architecture`.
   - `mipsel` → `ssclash-linux-mipsle-<float>` and `mihomo-linux-mipsle-<tag>-<float>.gz`
   - `mips` → `ssclash-linux-mips-<float>` and `mihomo-linux-mips-<tag>-<float>.gz`
   - `<float>` is `hardfloat` if `opkg print-architecture` contains `hard`, otherwise `softfloat`
   - Also download `ssclash-keenetic-service.tar.gz` (contains `opt/etc/init.d/S99ssclash`) and `packaging/keenetic/install-keenetic.sh`.
2. **Download required Entware `.ipk` packages (plus their `Depends:`):**
   - `ip-full`, `conntrack`, `ipset`
   - `iptables-legacy` (or `iptables` if `iptables -V` does not report `nf_tables`). You can skip `iptables-legacy` if firmware `/sbin/iptables` is already an `xtables` binary.
   - *(Note: BusyBox `wget` or `curl` must exist on `PATH` because the installer checks for one of them.)*
3. **Prepare the layout and run the offline installer:**
   ```bash
   mkdir -p /tmp/ssclash-offline/etc/init.d /tmp/ssclash-offline/ipk /tmp/ssclash-svc
   # Copy install-keenetic.sh, ssclash binary, .ipk files, and ssclash-keenetic-service.tar.gz to /tmp/

   tar -xzf /tmp/ssclash-keenetic-service.tar.gz -C /tmp/ssclash-svc
   cp /tmp/ssclash-svc/opt/etc/init.d/S99ssclash /tmp/ssclash-offline/etc/init.d/

   export PATH="/opt/bin:/opt/sbin:$PATH"
   opkg install /tmp/ssclash-offline/ipk/*.ipk

   mkdir -p /opt/clash/bin
   gunzip -c /tmp/mihomo-linux-arm64-<tag>.gz > /opt/clash/bin/clash
   chmod 755 /opt/clash/bin/clash

   sh /tmp/ssclash-offline/install-keenetic.sh --from /tmp/ssclash-offline/ssclash-linux-arm64 --kernel=skip
   ```
4. **Offline update of an existing Keenetic installation:**
   ```bash
   sh /tmp/ssclash-offline/install-keenetic.sh --update --from /tmp/ssclash-offline/ssclash-linux-arm64 --kernel=skip
   ```

</details>

<details>
<summary><strong>Generic Linux (systemd) — Offline Installation & Update</strong></summary>

1. Save `packaging/linux/install-linux.sh` from this repository and download the matching binary (`x86_64` → `ssclash-linux-amd64`, `aarch64` → `ssclash-linux-arm64`). The script generates the `systemd` unit directly (no service tarball is needed).
2. Make sure `ip` and either `nft` or `iptables` are installed. In Gateway mode, the installer also attempts `apt-get install conntrack ipset` if missing (if offline, install `conntrack` and `ipset` beforehand; `apt-get` failure only logs a warning).
3. Place the Mihomo binary at `/opt/clash/bin/clash` (`chmod 755`).
4. **Fresh offline install:**
   ```bash
   sudo sh /tmp/install-linux.sh --from /tmp/ssclash-linux-amd64 --mode gateway --kernel=skip
   ```
5. **Offline update of an existing installation:**
   ```bash
   sudo sh /tmp/install-linux.sh --update --from /tmp/ssclash-linux-amd64 --kernel=skip
   ```

</details>

<details>
<summary><strong>Manual Mihomo Kernel Installation</strong></summary>

If you prefer to install or replace the Mihomo kernel manually from [MetaCubeX/mihomo Releases](https://github.com/MetaCubeX/mihomo/releases), download `mihomo-linux-<arch>-<tag>.gz`, decompress it to `/opt/clash/bin/clash`, and make it executable:

```bash
cd /opt/clash/bin
wget -O clash.gz \
  https://github.com/MetaCubeX/mihomo/releases/download/<tag>/mihomo-linux-arm64-<tag>.gz
gunzip clash.gz && chmod +x clash
```

Restart the SSClash service after replacing the kernel.

</details>

---

## Operating Modes & Proxy Modes

### Gateway vs. Server Mode

SSClash operates in one of two modes (**Settings → Operating mode**):

- **Gateway** *(default on routers)* — Transparent-proxy gateway that intercepts LAN traffic with firewall rules, policy routing, and DNS redirection.
- **Server** — Runs the Mihomo core only without touching firewall rules, policy routing, or system DNS. Enables the visual **Listeners** builder on the **Configuration** tab for configuring inbound proxy listeners (`listeners:`).

### Proxy Modes (Gateway)

When **Save & Apply** or **Start** runs, SSClash automatically synchronizes the required port and `tun:` settings in the active `config.yaml`, validates the file with `clash -t`, and applies the netfilter/routing rules:

| Mode | Traffic Capture Mechanism | `config.yaml` (auto-synced) | Best For / Notes |
| :--- | :--- | :--- | :--- |
| **TPROXY** | `mangle` TPROXY to `:7894` (TCP & UDP) | `tproxy-port: 7894` | **Default on OpenWrt & Linux.** Uses policy-routing marks; no `clash-tun` device needed. |
| **HYBRID** | TCP via `nat` DNAT → `127.0.0.1:7893`; UDP via TPROXY `:7894` | `redir-port: 7893`, `tproxy-port: 7894` | **Default on Keenetic.** Supports all SSClash firewall options and works with router HTTPS on port 443. |
| **TUN** | Packet mark (`fwmark`) → `clash-tun` (TCP & UDP) | `tun:` block (`auto-route: false`, `auto-redirect: false`) | Full L3 tunnel on OpenWrt, Linux, and Keenetic. Selectable stack in Settings. |
| **MIXED** | TCP via TPROXY `:7894`; UDP via `clash-tun` | `tproxy-port: 7894` + `tun:` | Split path when TPROXY handles UDP/QUIC poorly. *(Avoid on Keenetic if router HTTPS is on 443 — use **MIXED2** instead.)* |
| **MIXED2** | TCP via `nat` DNAT → `127.0.0.1:7893`; UDP via `clash-tun` | `redir-port: 7893` + `tun:` *(no `tproxy-port`)* | **Recommended on Keenetic for heavy UDP/QUIC:** combines HYBRID TCP compatibility with `clash-tun` UDP. |

**TUN Stack (`tun.stack`):** For **TUN**, **MIXED**, and **MIXED2**, you can choose the stack in **Settings**:
- **`system`** *(default)* — kernel network stack; best performance on Linux and OpenWrt.
- **`gvisor`** — userspace network stack; try if `system` is unstable on your platform.
- **`mixed`** — `system` stack for TCP + `gvisor` stack for UDP.
- **`mips`** — Mihomo's own pure-Go IP stack ([mipstack](https://github.com/MetaCubeX/mipstack), MIPS = Mihomo IP Stack, not the CPU architecture); recommended by the Mihomo wiki unless it misbehaves. `tun.congestion-controller` applies only to this stack.

---

### Platform Notes: Keenetic

- **Recommended Proxy Modes on Keenetic (in order):**
  1. **HYBRID** *(installer default)* — full SSClash firewall features; no conflict with Keenetic management HTTPS on TCP port 443.
  2. **MIXED2** — same `nat` DNAT path for TCP as HYBRID, plus `clash-tun` for better UDP/QUIC handling.
  3. **TPROXY** — works only if you move the Keenetic web UI HTTPS management port off TCP `443` (e.g. to `8443`).
  4. **TUN** — SSClash marks TCP and UDP into `clash-tun` (same architecture as OpenWrt). Supports access policies, bypass clients, port filter, and reserved networks. *(If upgrading from an older build that used Mihomo `auto-redirect`, click **Stop** and then **Start**.)*
- **Keenetic Access Policies:** In **Settings → Keenetic access policy**, enable **Respect Keenetic access policy** and select one or more policies configured in the Keenetic web UI (**Internet → Access policies**). SSClash matches NDMS `connmark` values so only LAN clients assigned to those policies enter the proxy (works in all proxy modes, including **TUN**).
- **RCI Access Token (KeeneticOS 5.2+):** Starting with KeeneticOS 5.2, local RCI (`127.0.0.1:79`) requires an authentication token for policy filtering and accurate policy/client names. Create a token in the Keenetic web UI under **Users and access**, paste it into **Settings → Keenetic access policy → RCI access token**, and click **Save & Apply**.

<details>
<summary><strong>Keenetic Architecture Details (iptables, NDMS Netfilter Hook, TCP 443 Limit)</strong></summary>

- **Fixed `iptables` (xtables) Backend:** KeeneticOS does not support kernel `nftables` for LAN forwarding. SSClash locks the firewall backend to `iptables` (`xtables`) and starts Mihomo with `DISABLE_NFTABLES=1` in TUN mode. Entware binaries where `iptables -V` reports `nf_tables` cannot intercept Keenetic LAN traffic and are rejected on start; SSClash uses firmware `/sbin/iptables` or installs `iptables-legacy` / xtables `iptables` automatically.
- **Full `iproute2` Required:** BusyBox `ip` on Keenetic lacks `ip rule` support. The installer automatically runs `opkg install ip-full` when `ip rule` is unavailable.
- **NDMS Netfilter Hook (`/opt/etc/ndm/netfilter.d/50-ssclash.sh`):** KeeneticOS flushes and rebuilds `filter`/`nat`/`mangle` tables whenever router settings are saved or WAN reconnects. While running, SSClash installs an official NDMS hook (24-second timeout) that immediately restores `PREROUTING -j CLASH` and DNS/QUIC jumps using the resolved xtables `iptables` binary, running a full reload only if custom chains were deleted.
- **Why TPROXY Conflicts with TCP Port 443 on Keenetic:** KeeneticOS reserves port 443 internally in `xt_TPROXY` when router HTTPS management listens on 443, preventing LAN HTTPS traffic from reaching Mihomo in `TPROXY` or `MIXED` mode. Using **HYBRID**, **MIXED2**, **TUN**, or moving Keenetic HTTPS management to another port (such as `8443`) avoids this limitation completely.

</details>

---

## Settings & Traffic Control

### Interface Selection Modes

Under **Settings → Traffic interception → Interface mode**, choose how SSClash selects incoming traffic:

- **Explicit mode (`Proxy only selected` — Recommended)**
  Intercepts traffic **only** on the interfaces you check (for example, a specific LAN bridge or VLAN). Traffic on all other interfaces is ignored at the firewall level and never reaches Mihomo. **Auto-detect LAN** automatically adds the primary LAN interface.
- **Exclude mode (`Exclude selected` — Simple Default)**
  Acts as a whole-LAN gateway: intercepts traffic on **all** interfaces except those you select (typically your WAN interface). **Auto-detect WAN** automatically adds the detected WAN interface to the bypass list.
- **Firewall backend (`Auto` / `nftables` / `iptables`)**
  Available on OpenWrt and generic Linux under **Settings → Traffic interception**: **Auto** selects `nftables` (`table inet clash`) when `nft` is supported by the kernel and falls back to `iptables` otherwise; you can also force **nftables** or **iptables** explicitly. On Keenetic, the backend is fixed to **iptables** (`xtables`).

---

### DNS Interception & DoT/DoH Blocking

Sending LAN DNS queries to Mihomo (`:7874`) is strongly recommended so domain rules (`DOMAIN-SUFFIX`, `GEOSITE`) and `fake-ip` work properly. Clients should receive the router IP as their DNS server via DHCP.

#### DNS interception modes

- **OpenWrt dnsmasq upstream** *(optional on OpenWrt)* — On **Start**, SSClash adds `127.0.0.1#7874` as the upstream server in `dnsmasq` and sets `noresolv=1` (backing up original UCI settings in `.ssclash/` and restoring them on **Stop**).
- **Firewall redirect** *(default on OpenWrt, Keenetic, and Linux)* — Redirects LAN TCP/UDP port `53` directly to Mihomo (`:7874`) via netfilter without modifying `dnsmasq`. Also catches hard-coded public DNS servers (such as `8.8.8.8:53`) on LAN clients. Keep `dns.listen: 0.0.0.0:7874` in `config.yaml`. *(On OpenWrt, **OpenWrt dnsmasq upstream** and **Firewall redirect** are mutually exclusive.)*

#### Blocking Encrypted DNS Bypass (DoT / DoH)

Even when port `53` is intercepted, devices with encrypted DNS (such as Android Private DNS or browsers with DoH enabled) can bypass Mihomo. When DNS interception is active, **Settings → DNS interception** provides three pre-proxy drop switches for LAN clients:

- **Block DoT (port 853)** — Drops LAN TCP/UDP packets to port `853`, forcing clients to fall back to standard DNS through Mihomo.
- **Block known DoH (dibdot)** — Drops LAN TCP/UDP packets to port `443` for IPv4 addresses in the [dibdot DoH IP blocklists](https://github.com/dibdot/DoH-IP-blocklists) (downloaded at runtime and refreshed daily).
  > [!WARNING]
  > Blocking known DoH IPs also blocks direct HTTPS access to those IP addresses (such as `https://1.1.1.1/` or `https://8.8.8.8/`) from filtered LAN clients.
- **Block DoH (custom list)** — Applies the same port `443` drop to your own list of `https://host/path` URLs (stored in `.ssclash/doh-custom.txt`; hostnames are resolved to IPv4 on save).

> [!NOTE]
> - DoT/DoH drops apply only to LAN IPv4 traffic; the router itself and **Bypass clients (firewall)** are not affected.
> - On the `iptables` backend, DoH IP blocking requires `ipset` (`iptables-mod-tproxy` on OpenWrt, `xt_set` on Keenetic).
> - If `conntrack` (`conntrack-tools`) is installed, SSClash flushes existing LAN sessions on port `53` when toggling Firewall redirect and on port `853` when enabling Block DoT so changes take effect immediately.

The OpenWrt **Parental DNS filter** can send selected clients to a different DNS server before this ordinary LAN path. See [Parental DNS Filter](#parental-dns-filter).

---

### Parental DNS Filter

The **Parental DNS filter** is an OpenWrt module in **Gateway** mode. Turn on **Settings → Modules → Parental DNS filter** and click **Save & Apply**. The sidebar then shows **DNS filtering**. Keenetic and generic Linux keep the module off. **Server** mode hides the pages. The intercept rules apply while the gateway is running. If the gateway is stopped, click **Start** after you finish setup.

SSClash does not decide which domains to block. It redirects IPv4 TCP and UDP queries to port `53` from selected clients to the DNS server chosen for their group. Domain rules stay on that DNS server. **AdGuard Home** is the supported list host. SSClash serves the filter list and can ask AdGuard Home to refresh it. The AdGuard Home HTTP API is not a DNS server for clients, and SSClash does not install AdGuard Home.

#### What the filter changes

The filter runs only after **DNS when on** names a saved DNS server. While the gateway is running, SSClash intercepts those client queries before the ordinary LAN DNS path.

- A group with the filter on sends its devices to **DNS when on**. The group can keep that default or choose its own saved server.
- A group with the filter off sends its devices to **DNS when off**. **LAN DNS** leaves those clients on the existing LAN DNS path. A saved server can be chosen instead.
- Clients that are not in a group keep the DNS path from [DNS Interception & DoT/DoH Blocking](#dns-interception--dotdoh-blocking).
- The intercept covers IPv4 only. IPv6 DNS from the same device is not redirected by this module.
- **Bypass clients (firewall)** and **DSCP bypass** skip this intercept, the same way they skip the ordinary firewall DNS redirect.
- The DNS intercept covers port `53` only. DoT and DoH still bypass the chosen DNS server unless the matching drop switches in **Settings → DNS interception** are on.
- A DNS server address, the AdGuard Home API host, and the router itself are never treated as filtered clients.

If the chosen DNS server is AdGuard Home, set the AdGuard upstream to Mihomo DNS at `127.0.0.1:7874`, or to the router LAN IPv4 address on port `7874` when AdGuard Home runs on another host. Keep `dns.listen: 0.0.0.0:7874` in `config.yaml`. Otherwise filtered clients skip Mihomo DNS and `fake-ip`.

#### Setup

1. Open **DNS filtering → Settings**. Add each DNS server as a name and an `IPv4:port` address. You can save up to 8 servers.
2. Choose **DNS when on**. Until that default is set, the filter does not run.
3. Optionally enter the AdGuard Home API address, username, and password, then click **Test connection**. SSClash uses that API only to refresh the filter list.
4. On **Groups**, create a group and select devices. The device list is the OpenWrt DHCP host reservations that have a name and an IPv4 address. A client with only a dynamic lease does not appear. A device can belong to one group.
5. On **Filter list**, enter the domains and save. A plain domain is stored as `||domain^`. A line that already uses AdGuard syntax stays as written. Add the URL shown on that page as a filter list in AdGuard Home. The URL ends with `/dns-filter/filter.list` and does not require a browser login. After a save, SSClash tries to refresh the list in AdGuard Home when the API is configured.
6. On **Control**, turn the group filter on or off, set **Group DNS**, and optionally block internet access for a device.

#### Schedules and internet block

An enabled schedule is an interval when the group filter is off. Outside those intervals the filter is on. If the end time is earlier than the start time, the interval crosses midnight, and the selected day is the day the interval starts. An empty day selection means every day. Enabled schedules on one group must not overlap. A manual toggle turns every schedule on that group off. While any schedule on the group is enabled, the schedule decides whether the filter is on. Schedule times use the router clock.

**Block internet access while the filter is on** drops that device's forwarded IPv4 traffic to public destinations. The router, `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, CGNAT `100.64.0.0/10`, broadcast, and multicast stay reachable. The block applies only while that group filter is on. The block is IPv4 only. IPv6 from a blocked device is not dropped by this module.

#### Files, backup, and the firewall backend

The module stores groups, schedules, DNS servers, and the AdGuard Home password in `.ssclash/dns-filter.json`. The filter list is `.ssclash/dns-filter.list`. A backup archive includes both files, so the AdGuard Home password is inside the archive even when the admin password is left out.

On the `iptables` backend the module needs `ipset`. Without `ipset`, SSClash skips the **Parental DNS filter** rules and writes a warning to the **System Log**.

While the gateway is running, SSClash re-reads DHCP addresses and schedules about every 20 seconds. A DHCP address change or a schedule boundary takes effect on that pass. If `conntrack` is installed, a change of intercepted client addresses also flushes LAN sessions on port `53`.

---

### Firewall Options & Filtering

All firewall options below are configured in **Settings → Options** (Gateway mode):

| Option | Purpose & Behavior |
| :--- | :--- |
| **Block QUIC** | Rejects `UDP/443` on LAN ingress so browsers and apps quickly fall back to `TCP/443` through the proxy (improves YouTube and HTTP/3 proxying). |
| **Bypass clients (firewall)** | Source IPv4 addresses/CIDRs that completely skip transparent-proxy marking, firewall DNS redirection, and the **Parental DNS filter** intercept in all modes (including TUN). Checked *before* Keenetic access policies and Mihomo `SRC-IP-CIDR` rules. *(If you use `fake-ip`, assign a public DNS server directly on bypassed devices, especially when using OpenWrt `dnsmasq` upstream.)* |
| **Port filter (firewall)** | Filters destination TCP/UDP ports in netfilter *before* Mihomo:<br>• **Bypass destination ports** — traffic to these ports never enters Mihomo (use **Torrent bypass** if your client uses a fixed port range).<br>• **Proxy destination ports only** — only listed ports enter Mihomo. On weak routers, click **Common ports only** (`80, 443, …`) so random high-port BitTorrent traffic stays out of the core. *(If both lists are set, bypass takes priority.)* |
| **Reserved networks (firewall)** | Destination IPv4 CIDRs that bypass transparent-proxy marking. Includes RFC special-use subnets and CGNAT `100.64.0.0/10` (**Tailscale / Headscale CGNAT** — remove it if you want Tailnet traffic routed through Mihomo; Mihomo `private-ips` rules are separate). *(In **TPROXY**, **HYBRID**, and **MIXED** modes, table `100` also receives a `scope-link` route for each connected IPv4 prefix on an intercepted interface so `fwmark` source lookup succeeds when Tailscale sets `src_valid_mark=1`; **TUN** and **MIXED2** do not add these routes.)* |
| **External subnet lists (geo bypass)** | Its own block in Options: turn it on and list subnet source URLs, one per line, and/or select `ipcidr` rule-providers from `config.yaml` to merge into the same set. Plain text (one IPv4 CIDR per line) and native Mihomo `.mrs` rulesets with the `ipcidr` behavior are supported (the RU/BY/UA/KZ/CN/IR preset buttons fill in public per-country lists; for any other country, enter its two-letter country code). Lists are downloaded, merged, and loaded into the same firewall bypass set as the reserved networks: traffic to these subnets is never marked and never reaches Mihomo, regardless of core restarts and config reloads. Lists are checked on every periodic maintenance pass (re-downloaded when older than 24 hours), plus a **Refresh lists** button; list sources and freshness are the user's responsibility. The merged list lives in the data directory (`geo-bypass-cidrs.txt`) and survives a reboot; the download cache sits on tmpfs (`/tmp`) and does not wear the flash. **Exceptions** — subnets that must still go through Mihomo (e.g. a site whose IP landed in a country list): add them as inline CIDRs, as list URLs (same formats), or by selecting `ipcidr` rule-providers from `config.yaml`; exception lists refresh on the same 24-hour cycle, and provider files are updated by the core itself. *(The iptables backend — the Keenetic default — requires the `ipset` package with the `xt_set` module; without it external lists are skipped with a log warning while the built-in RFC ranges keep working.)* |
| **Proxy router traffic** | Routes the router's own outbound IPv4 TCP/UDP traffic (`OUTPUT` chain) through Mihomo using the same firewall exclusions as LAN clients. *(Keenetic access policies and the Kill switch do not apply to the router itself.)* |
| **DSCP marks (firewall)** | Matches IP packet DSCP values set by client OS/apps:<br>• **DSCP bypass** (e.g. `62`) — skips proxy interception, firewall DNS redirect, **Parental DNS filter** intercept, QUIC block, and DoT/DoH blocks.<br>• **DSCP force proxy** (e.g. `63`) — forces traffic into Mihomo, bypassing interface selection, Keenetic access policies, `fake-ip` destination filtering, and port filter (still respects QUIC and DoT/DoH blocks). |
| **Drop forwarded IPv6** | Drops transit IPv6 traffic forwarded from LAN clients so clients stay on IPv4 through Mihomo, while the router keeps its own IPv6 connectivity. |
| **Kill switch** | Blocks LAN-to-WAN internet forwarding whenever the proxy is stopped. Router Web UI, SSH, router self-traffic, LAN-to-LAN traffic, and existing WAN port forwards remain reachable. Persists across `fw4` reloads on OpenWrt (`/var/etc/ssclash-ks.include`) and NDMS rebuilds on Keenetic. |

---

### Maintenance, RAM Storage, HWID & Backups

- **Auto fake-ip whitelist & RAM storage (`Store rule lists in tmpfs`):**
  - **Auto fake-ip whitelist** automatically rebuilds the `AUTO` block in `local-rules/fakeip-whitelist-ipcidr.txt` on **Start** and **Apply** from inline `IP-CIDR` rules that route to a proxy or proxy group, `IP-CIDR` entries from `rule-providers` referenced by such rules, and `dns.fake-ip-filter` entries (when `fake-ip-filter-mode` is `whitelist` or `rule`). See [Rule Lists & Fake-IP Whitelist](#rule-lists--fake-ip-whitelist) for details.
  - **Store rule lists in tmpfs** symlinks `rule-providers/` and `proxy-providers/` to RAM (`/tmp/ssclash`) to reduce flash/NAND wear on routers.
- **Periodic maintenance:**
  - **Auto-refresh subscription IPs** — periodically re-resolves proxy server hostnames and updates firewall bypass sets (just like a WAN-up refresh).
  - **Auto-refresh fake-ip whitelist** — periodically rebuilds whitelist CIDRs and syncs `nft`/`ipset` sets while the proxy is running (default interval: `30` minutes, range `5–1440`).
- **Remnawave compatibility (`Inject HWID headers`):**
  - Automatically attaches `User-Agent`, `x-hwid` (16-character MD5 derived from LAN MAC or custom), `x-device-os`, `x-ver-os`, and `x-device-model` headers to `proxy-providers` and remote config requests.
- **NAT masquerade on WAN *(Generic Linux only)*:**
  - Applies a runtime `MASQUERADE` rule for LAN clients using the Linux machine as their default gateway without modifying files in `/etc`.
- **Backup & restore:**
  - Export or restore a single `.tar.gz` archive containing SSClash settings, named config profiles, subscriptions, custom DoH lists, local rule lists, and the parental DNS filter files `.ssclash/dns-filter.json` and `.ssclash/dns-filter.list` (with optional inclusion of the admin password, external dashboard UI files, and provider caches). The AdGuard Home password is stored in `dns-filter.json` and is included whenever that file exists.

<details>
<summary><strong>Screenshots: Settings (Gateway & Server Modes)</strong></summary>

<p align="center">
  <img src=".github/assets/images/screenshots/scr-02.png" alt="Settings — Gateway mode on OpenWrt" width="800">
</p>

<p align="center">
  <img src=".github/assets/images/screenshots/scr-03.png" alt="Settings — Server mode" width="800">
</p>

</details>

---

## Web UI Guide

### Configuration, Profiles, Subscriptions & Listeners

The **Configuration** tab provides a full YAML editor with section navigation and subscription management:

- **Named Config Profiles** — create, duplicate, rename, switch, and delete profiles stored in `configs/`.
- **Proxy Subscriptions** — add HTTPS subscription URLs or paste share links (`vless://`, `vmess://`, `trojan://`, `ss://`, `ssr://`, `hysteria2://`, `tuic://`, `anytls://`, `mieru://`, `socks5://`). Subscriptions can be toggled on/off (commented out in YAML) or updated via the Mihomo API without losing active connections.
- **Load Full Config from URL (`profile remote`)** — fetches a complete Mihomo YAML into the `remote` profile. When the primary URL returns HTTP 200 with a subscription list instead of YAML, and Remnawave `/mihomo` fallback is enabled (the default), SSClash retries `/sub/{token}/mihomo`. A primary HTTP or network error does not fall back and keeps the last working profile. Turn the fallback off when the two URLs serve different full profiles. Optional auto-updates use `Profile-Update-Interval` or a custom `1–168h` interval.
- **Inbound Listeners *(Server mode only)*** — click **Add listener** in the top action bar to build an inbound Mihomo listener (`listeners:` entry); the **Listeners** card appears once at least one listener exists.

<details>
<summary><strong>Screenshot: Configuration Editor</strong></summary>

<p align="center">
  <img src=".github/assets/images/screenshots/scr-01.png" alt="Configuration editor" width="800">
</p>

</details>

---

### Rule Lists & Fake-IP Whitelist

The **Rule Lists** tab manages local classical rule files under `local-rules/` for use with `rule-providers`:

- **Auto-prefix on save** — bare lines automatically receive a Clash rule prefix based on the list filename suffix (`-domain`, `-keyword`, `-ip`, `-src-ip`, `-geoip`, `-geosite`).
- **One-click insertion** — **Add to config** inserts the list as a `rule-provider` in `config.yaml`.
- **Fake-IP Whitelist (`local-rules/fakeip-whitelist-ipcidr.txt`)**:
  - **What goes into the `AUTO` block** — inline `IP-CIDR` rules whose action routes to a proxy or a proxy group (`DIRECT`, `REJECT`, `REJECT-DROP`, and `PASS` are excluded; IPv6 and `SRC-IP-CIDR` are excluded), `IP-CIDR` entries from `rule-providers` referenced by such rules, and `dns.fake-ip-filter` entries. These are real destination IPv4 addresses/subnets: matching DNS queries receive a real IP address instead of a `fake-ip`, while the firewall still routes traffic to those addresses into the Mihomo core.
  - **Save vs. Regenerate** — clicking **Save** writes the file text as-is and, if the proxy is running, updates the kernel set without rebuilding the `AUTO` block. Rebuilding the `AUTO` block is triggered by the **Regenerate** button, as well as on **Start** and **Apply** when **Auto fake-ip whitelist** is enabled. Manual lines outside the `AUTO` markers are preserved across rebuilds; edits inside the `AUTO` markers last until the next rebuild.
  - **Progress banner** — while the whitelist is being built or loaded into the kernel, a persistent banner remains under the header warning that a large network list may take several minutes (not a pop-up toast notification). System log lines for this work remain in English.

<details>
<summary><strong>Screenshot: Rule Lists</strong></summary>

<p align="center">
  <img src=".github/assets/images/screenshots/scr-04.png" alt="Rule Lists" width="800">
</p>

</details>

---

### DNS Filtering

When **Parental DNS filter** is on, the sidebar shows **DNS filtering**. The pages are **Control**, **Groups**, **Filter list**, and **Settings**. Setup and behavior are described in [Parental DNS Filter](#parental-dns-filter).

---

### Built-in Mihomo Dashboard

SSClash includes a native four-tab Mihomo dashboard — **Proxies**, **Connections**, **Rules**, and **Core Logs**:

- **Secure API proxying** — the browser communicates only with `/api/mihomo/*` over your authenticated SSClash session; Mihomo's `external-controller` (`:9090`) and `secret` never need to be exposed to the network.
- **Cross-device preference sync** — UI preferences (sorting, table columns, latency thresholds) are saved in `localStorage` and optionally mirrored to Mihomo's `/storage/ssclash` endpoint when **Auto-sync settings to core** is enabled.
- **External UI support** — if you configure `external-ui` in `config.yaml` and place a third-party dashboard in `ui/`, clicking **Open dashboard** on the Configuration tab opens it in a new tab.

#### Smart Groups (kernels with Smart group support)

On kernels with Smart group support (the **Prizrak Core** kernel, or any other kernel that supports Smart groups) the Proxies tab gets full Smart group tooling. On kernels without it (Mihomo **Stable**/**Alpha**) these elements are hidden:

- **Smart statistics strip** — a bar above the group list shows every Smart group with per-node weight, current latency and usage rank, laid out as an aligned table on wide screens; clicking a node pins it, the pin button in the strip returns the group to auto selection.
- **Weight badges** — node cards inside Smart groups show the learned weight (0–100, colored by rank); hovering a node shows its usage rank, hovering the badge explains the number.
- **No duplicated servers in `include-all` groups** — when a Smart group is a member of an `include-all` group, its servers are listed only inside the Smart group itself.
- **Selection chain** — every group header shows the current selection chain (pinned Smart groups are marked); clicking a chain element opens the chain dialog where you can browse the chain and pin nodes.
- **Clear smart weights** — one click resets the learned statistics (visible only when a Smart group exists).
- **Live latency testing** — the group delay chip doubles as the test button: clicking it runs per-node tests with a live progress toast showing how many nodes are still alive.
- **Sort smart groups by usage frequency** — optional ordering that follows the kernel's learned weights (Proxies settings); it also orders the statistics strip.

<details>
<summary><strong>Screenshots: Proxies, Connections, Rules & Core Logs</strong></summary>

<p align="center">
  <img src=".github/assets/images/screenshots/scr-05.png" alt="Proxies" width="800">
</p>

<p align="center">
  <img src=".github/assets/images/screenshots/scr-06.png" alt="Connections" width="800">
</p>

<p align="center">
  <img src=".github/assets/images/screenshots/scr-07.png" alt="Rules" width="800">
</p>

<p align="center">
  <img src=".github/assets/images/screenshots/scr-08.png" alt="Core Logs" width="800">
</p>

</details>

---

### System Log

The **System Log** tab streams real-time Server-Sent Events (SSE) across all components in one place, color-coded by source:
- `clash` — Mihomo core startup and runtime output
- `gateway` — firewall rules, policy routing, DNS interception, and hotplug events
- `ssclash` — daemon lifecycle and web UI events

<details>
<summary><strong>Screenshot: System Log</strong></summary>

<p align="center">
  <img src=".github/assets/images/screenshots/scr-09.png" alt="System Log" width="800">
</p>

</details>

---

## Technical Reference

### Directory Layout & Migration

All persistent files reside under `/opt/clash` by default (override with `SSCLASH_ROOT`):

```text
/opt/clash/
├── bin/ssclash              # SSClash daemon binary
├── bin/clash                # Mihomo kernel binary
├── config.yaml              # Active configuration file
├── configs/                 # Named configuration profiles
├── local-rules/             # Local user rule lists (was lst/ in LuCI SSClash)
├── rule-providers/          # Downloaded rule-provider files (was ruleset/)
├── proxy-providers/         # Downloaded proxy-provider files (was proxy_providers/)
├── subscriptions/           # Pasted share-link lists (file providers)
├── ui/                      # Optional external dashboard files
├── .ssclash/                # Settings, password hash, session key, doh-custom.txt, dns-filter.json, dns-filter.list, UCI backup
└── (runtime) /tmp/ssclash/  # Ephemeral caches, tmpfs symlinks, resolved IP sets
```

<details>
<summary><strong>Migrating from Legacy LuCI SSClash</strong></summary>

SSClash (Go) uses the same `/opt/clash/config.yaml` and `/opt/clash/bin/clash` kernel path as the original LuCI application. If upgrading in place, rename the following paths:

| Legacy LuCI SSClash | SSClash (Go) |
| :--- | :--- |
| `lst/` | `local-rules/` |
| `ruleset/` | `rule-providers/` |
| `proxy_providers/` | `proxy-providers/` |
| `settings` (in root) | `.ssclash/settings` |
| `/tmp/clash/` | `/tmp/ssclash/` |

</details>

---

### Command-Line Interface (CLI)

```text
ssclash [serve]              Run the daemon and web UI (default)
ssclash fw start|stop|update Apply, remove, or refresh firewall and policy routing
ssclash fw validate-policy   Check policy routing rules and tables
ssclash fw repair-policy     Repair policy routing rules and tables
ssclash fw validate-forward  Check firewall forwarding rules
ssclash fw repair-forward    Repair firewall forwarding rules
ssclash fw ndm-reload        Restore SSClash jumps after KeeneticOS netfilter rebuild
ssclash fw sync-killswitch   Install or remove the gateway kill switch (exit 10 = drop active)
ssclash fw diagnose          Dump intercept wiring, policies, and iptables counters
ssclash hotplug wan|tun      Run WAN-up or TUN-add handlers (manual or cron)
ssclash cleanup              Clean up orphan Mihomo process and firewall rules after unclean stop
ssclash setpass [password]   Set or reset the web UI admin password
ssclash version              Print SSClash version
```

---

### Environment Variables

| Variable | Default | Description |
| :--- | :--- | :--- |
| `SSCLASH_ROOT` | `/opt/clash` | Working directory for configs, kernel, and rule lists. |
| `SSCLASH_TMP` | `/tmp/ssclash` | Runtime temporary directory for caches and `tmpfs` symlinks. |
| `SSCLASH_PLATFORM` | `auto` | Force platform detection: `openwrt`, `keenetic`, or `linux`. |
| `SSCLASH_ADDR` | `:9091` | Web UI listen address (`host:port` or `:port`). |
| `SSCLASH_SECRET` | `auto` | Session signing secret (generated and persisted automatically if unset). |
| `SSCLASH_TLS_CERT` / `SSCLASH_TLS_KEY` | — | Paths to PEM certificate and private key to enable HTTPS for the web UI. |
| `SSCLASH_DEBUG` | `0` | Set to `1` for verbose boot diagnostics on `stderr` and extra gateway warnings. |
| `SSCLASH_BRAND` | `SSClash` | Custom product name displayed in the authenticated UI. |
| `SSCLASH_LOGIN_TITLE` | — | Optional custom title on the login and initial password setup screens. |

---

### Key Constants & Release Assets

<details>
<summary><strong>Internal Ports, Marks, Routing Tables & Release Assets</strong></summary>

#### Key Constants (aligned with `config.yaml`)

| Parameter | Value |
| :--- | :--- |
| **TPROXY port (`tproxy-port`)** | `7894` |
| **HYBRID / MIXED2 TCP redirect port (`redir-port`)** | `7893` |
| **Mihomo DNS listen port (`dns.listen`)** | `7874` (`0.0.0.0:7874`) |
| **Mihomo API (`external-controller`)** | `:9090` |
| **Firewall marks (OpenWrt & Linux)** | `0x1` / `0x2` / `0x3` |
| **Firewall marks (Keenetic)** | `0x80000000` / `0x10000000` (mask `0x90000000`) |
| **Policy routing tables & rule priorities** | Tables `100` / `101`, priorities `1000` / `1001` |
| **nftables table / TUN interface** | `inet clash` / `clash-tun` |
| **Default `fake-ip` range** | `198.18.0.0/15` |

#### GitHub Release Assets

Each [GitHub Release](https://github.com/zerolabnet/SSClash-Go/releases) provides:

| Asset | Description |
| :--- | :--- |
| `ssclash-linux-amd64`, `ssclash-linux-arm64`, … | Static SSClash binaries for 16 Linux architecture targets |
| `ssclash-openwrt-service.tar.gz` | OpenWrt `/etc/init.d/ssclash` service archive |
| `ssclash-keenetic-service.tar.gz` | Keenetic Entware `/opt/etc/init.d/S99ssclash` init script archive |
| `sha256sums.txt` | SHA-256 checksums for all release assets |

</details>

---

## Uninstall

> [!IMPORTANT]
> If **Kill switch** is enabled in **Settings → Options**, turn it **off** and click **Save & Apply** before stopping and removing the service so the WAN drop rules and OpenWrt firewall include (`/var/etc/ssclash-ks.include`) are cleanly removed.

**OpenWrt:**

```bash
/etc/init.d/ssclash stop
/etc/init.d/ssclash disable
rm -f /etc/init.d/ssclash
rm -rf /opt/clash
```

**Keenetic (Entware):**

```bash
/opt/etc/init.d/S99ssclash stop
rm -f /opt/etc/init.d/S99ssclash
rm -f /opt/etc/ndm/netfilter.d/50-ssclash.sh
rm -rf /opt/clash
```

**Generic Linux (systemd):**

```bash
sudo systemctl stop ssclash
sudo systemctl disable ssclash
sudo rm -f /etc/systemd/system/ssclash.service
sudo systemctl daemon-reload
sudo rm -rf /opt/clash
```

---

## License & Support

- **License:** SSClash binaries and installation scripts in this repository are distributed under the proprietary [SSClash Binary Software License](LICENSE). The **Mihomo** kernel is a separate third-party component governed by its own license; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- **Support Development:** If SSClash is useful to you, consider [supporting the project](https://zerolab.net/donate/) by [ZeroChaos](https://zerolab.net).
