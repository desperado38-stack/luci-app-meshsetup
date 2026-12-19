# luci-app-meshsetup

**One-Click 802.11s Wireless & Hybrid Mesh Onboarding for OpenWrt / ImmortalWrt**

[English](README.md) | [繁體中文](README_zh-TW.md)

[![License](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)
[![OpenWrt](https://img.shields.io/badge/OpenWrt-23.05%20%7C%2024.10%20%7C%2025.12-00B5E2.svg)](https://openwrt.org/)
[![Zero Extra Kmods](https://img.shields.io/badge/Backhaul-Native%20802.11s%20%2B%20STP-1d8f4c.svg)](#features)

`luci-app-meshsetup` brings consumer-grade **one-click Mesh pairing** (like ASUS AiMesh / TP-Link Deco) to standard OpenWrt routers — built purely on native **IEEE 802.11s (`wpad-mesh-openssl`)**, `ucode`, and Linux Bridge STP with **zero extra kernel modules** (no `batman-adv` required) and **zero legacy Wi-Fi WPS vulnerabilities**.

---

## Why `luci-app-meshsetup`?

Stock OpenWrt supports 802.11s natively, but setting up multi-node Mesh manually requires editing 15+ options across `network`, `dhcp`, `firewall`, and `wireless` on every node — and it's easy to hit subtle pitfalls (DFS channel deadlocks, `HE160` mismatches, L2 loops, `802.11r` WPA3 misconfiguration, `.local` hostname collisions).

| Feature | Stock OpenWrt / Manual | `luci-app-easymesh` (batman-adv) | **`luci-app-meshsetup`** |
|---|---|---|---|
| Native 802.11s (no extra kmods) | Yes | No (`batman-adv`) | **Yes** |
| Zero-Setup Satellite (WPS 2s Hold + Master Approve) | No | No | **Yes** |
| Web Auto-Discovery + 6-Digit One-Time PIN | No | No | **Yes** |
| Offline Portable Pairing Code (`MESH1-…`) | No | No | **Yes** |
| Authenticated Master→Satellite Wi-Fi Auto-Sync | No | Partial | **Yes (Challenge Nonce + Encrypted)** |
| Scheduled 5G Channel Switch & Channel Hunt | No | No | **Yes (45s coordinated switch)** |
| Auto-Rollback (180s) & Rescue Mode (10m) | No | No | **Yes (Non-destructive `192.168.1.1`)** |
| Zero 5G Drop While Pairing New Nodes | — | — | **Yes (isolated 2.4G onboarding)** |
| Auto Non-DFS & 80 MHz Protection | Manual | Manual | **Automatic** |
| Hybrid Wired-First + Wireless-Failover Backhaul | Manual | Partial | **Automatic (STP Root `4096`)** |
| Live Multi-Hop (2-Hop+) Node & Backhaul Monitor | CLI only | Basic | **Live LuCI UI** |
| Cross-Model WAN Port Bridging & Clean Restore | Manual | Manual | **Automatic (persistent flash backup)** |
| Built-in Bilingual UI (EN / 繁體中文) | — | Partial | **Yes (1-click toggle)** |

---

## Features

### 3 Coexisting Secure Onboarding Modes
1. **Mode 1 — Physical WPS / Mesh Button + Master Web Approval (Zero-Setup Satellite)**
   - Click **Start Auto-Pairing (120s)** on Master's LuCI page.
   - Power on a fresh satellite and **hold its WPS / Mesh button for 2 seconds** (LED blinks). No browser, no cable, no initial password required on the satellite.
   - Master's Web UI immediately displays the join request (`Model + MAC`) → click **Allow into Mesh**.
   - Optional: automatically syncs Master's `root` password hash to blank new satellites (never overwrites existing passwords).
2. **Mode 2 — Web Auto-Scan + 6-Digit One-Time PIN**
   - Works on routers without physical WPS buttons.
   - Master displays a random 6-digit PIN (auto-locks after 5 wrong tries).
   - Satellite scans nearby pairing masters, enters the 6-digit PIN, and completes encrypted onboarding automatically.
3. **Mode 3 — Offline Pairing Code (`MESH1-…`)**
   - Self-contained base64url code for offline/remote setup or **in-place re-syncing** when Master's Wi-Fi SSID/password/channel changes (no reset to `192.168.1.1` needed).

### Authenticated Auto-Sync & Self-Healing Protection
- **Master → Satellite Wi-Fi Auto-Sync (every 30s, zero extra deps)**:
  - Satellite requests a one-time 24-hex challenge nonce from Master (`/cgi-bin/mesh-sync`, clock-skew immune, burned on use), signs with `sha256(mesh_key:nonce:mac:mesh_key)`, and receives an encrypted snapshot (`SHA-256` chained stream cipher). Unauthenticated requests return HTTP `403 Forbidden`.
  - Compares every UCI wireless option before committing — **zero Wi-Fi reload** when settings already match.
- **Coordinated 5G Channel Switch + Auto Channel Hunt**:
  - Switch Master's non-DFS 5G channel safely via **Coordinated Global 5G Channel Switch** (notifies satellites first, then Master & satellites switch together 45s later).
  - If a satellite ever misses a switch, it automatically scans 5G non-DFS channels after 180s offline to find and rejoin its Mesh ID.
- **180s Auto-Rollback & 10-Min Non-Destructive Rescue Mode**:
  - Stores pre-Mesh backups persistently in `/etc/meshsetup-backup/` (survives reboot!).
  - Arms a 180s rollback guard after joining or syncing — with a live countdown banner (**Keep New Settings / Rollback Now**) in LuCI.
  - If Master is simply powered off for >10 minutes, satellites **do not wipe settings**; they attach a temporary `192.168.1.1` rescue alias (`br-lan:rescue`) so you can still access LuCI over Ethernet, and auto-remove it the instant Master returns.

### Production-Grade Multi-Node & Hybrid Backhaul
- **Wired-First + Wireless-Failover Hybrid Mesh**:
  - Automatically configures Master as **STP Root Bridge (`priority=4096`)** and satellites with `priority=32768`, `forward_delay=4`.
  - Plug an Ethernet cable between Master and any Satellite port (including the former WAN port) → STP automatically switches to **1000 Mbps wired backhaul** within ~8 seconds and places 802.11s wireless on standby. Unplug the cable → automatically fails back to 5G wireless Mesh.
  - The LuCI UI shows **Wired Backhaul (`lanX · 1000M`)** vs **5G Wireless Backhaul** live for every node.
- **3+ Node Ready**:
  - Parses both `iw station dump` (1-hop peers with signal dBm & TX/RX bitrate) and `iw mpath dump` (2-hop+ multi-hop relay nodes with hop count & HWMP metric).
  - Auto-assigns unique hostnames (`Mesh-Node-XXXX`) so `.local` mDNS never collides across multiple satellites.
  - Dynamically detects & bridges each router's actual physical WAN device (`wan`, `eth1`, etc.) across different router models, and restores it cleanly on **Leave Mesh**.
- **Automatic RF & Roaming Best Practices**:
  - Automatically avoids DFS radar channels (52–144) that stall `wpa_supplicant` 802.11s and caps 160 MHz to 80 MHz (`HE80`) for universal AX1800/AX3000 compatibility.
  - Picks high-power non-DFS **Channel 149** on FCC/TW/US/CN/AU domains (up to 27–29 dBm) and **Channel 36** on ETSI/EU/JP domains.
  - Properly configures **802.11r + 802.11k + 802.11v** for both WPA2 (`ft_psk_generate_local=1`) and WPA3/SAE-Mixed (`ft_psk_generate_local=0` so OpenWrt auto-derives shared `r0kh`/`r1kh` keys across all nodes).

---

## Security Architecture

```mermaid
flowchart LR
    S["New Satellite<br/>(WPS 2s Hold or Web Scan)"] -->|"Isolated 2.4G VAP<br/>169.254.77.x (No LAN/WAN)"| C["Ephemeral uhttpd<br/>169.254.77.1:18443<br/>(120s Window Only)"]
    C -->|"Mode 1: Master Clicks Allow<br/>Mode 2: 6-Digit PIN (5-try lock)"| M["Mesh Master<br/>(Authenticated LuCI)"]
    M -.->|"Zero 5G Drop"| B["5G 802.11s Mesh<br/>(WPA3-SAE Encrypted)"]
```

- **No Legacy Wi-Fi WPS**: Standard Wi-Fi WPS (WPS PIN / PBC) is **never enabled** — completely immune to Reaver / Pixie Dust attacks. The physical WPS button is only read as a local Linux GPIO trigger.
- **Zero Surface When Idle**: Outside the 120-second pairing window, no pairing SSID is broadcast and no onboarding port is listening.
- **Strict L3 Firewall Isolation**: During the 120-second window, the temporary 2.4G VAP is isolated in its own `meshpair` firewall zone (`input=REJECT`, `forward=REJECT`) permitting **only DHCP (UDP 67–68) and the ephemeral onboarding CGI (TCP 18443)** — zero access to LAN, WAN, LuCI, or SSH.
- **Crash/Power-Loss Safe**: A boot-time init script (`S97meshpair-cleanup`) automatically scrubs any temporary pairing config if power is lost mid-window.

---

## Requirements

- **OpenWrt 23.05 / 24.10** or **ImmortalWrt 24.10 / 25.12** (works with both `opkg` and `apk`)
- **`wpad-mesh-openssl`** (or `wpad-mesh-mbedtls` / `wpad-mesh-wolfssl`) installed in place of `wpad-basic` / `wpad-openssl`
- 5 GHz radio supporting `mesh point` (`iw list | grep "mesh point"`)
- Optional: `umdns` for `.local` hostname discovery

---

## Installation

### Method 1: Quick Install on Running OpenWrt Routers (Master & Satellites)

1. Ensure `wpad-mesh-openssl` is installed:
   ```sh
   # OpenWrt 24.10 (opkg)
   opkg update && opkg remove wpad-basic-mbedtls wpad-openssl 2>/dev/null
   opkg install wpad-mesh-openssl && /etc/init.d/wpad restart && wifi reload

   # OpenWrt / ImmortalWrt 25.12+ (apk)
   apk update && apk del wpad-basic-mbedtls wpad-openssl 2>/dev/null
   apk add wpad-mesh-openssl && /etc/init.d/wpad restart && wifi reload
   ```
2. Copy this repository to your router (or download tarball) and run:
   ```sh
   sh install.sh
   ```
3. Log out and log back into LuCI, then open **Network → Wireless Mesh**.

### Method 2: Build as an OpenWrt Package (SDK / Buildroot)

Copy this directory into `package/luci-app-meshsetup` in your OpenWrt buildroot and select `LuCI → Applications → luci-app-meshsetup` in `make menuconfig`.

### Uninstall
```sh
sh uninstall.sh
```

---

## Quick Start

1. **On Master Router**: Open **Network → Wireless Mesh** → click **Enable Mesh Master**.
2. **Start Pairing**: Click **Start Auto-Pairing (120s)**.
3. **On New Satellite** (choose either):
   - **WPS Button**: Power on and hold the physical **WPS / Mesh** button for **2 seconds** → click **Allow into Mesh** on Master's Web UI.
   - **Web PIN**: Open **Network → Wireless Mesh** on Satellite → click **Scan Nearby Mesh Masters** → enter the **6-digit PIN** shown on Master → click **Verify PIN & Auto-Join**.
4. Wait **15–30 seconds** — the satellite joins automatically on encrypted 5G 802.11s (or plug in an Ethernet cable anytime for automatic Gigabit wired backhaul with wireless failover!).

---

## Compatibility & Tested Hardware

### Verified on Real Hardware
- **CMCC RAX3000M** (MediaTek MT7981 / `mt76`, OpenWrt 24.10.7, WAN `eth1`) — Master
- **ASUS RT-AX1800S V2 / RT-AX57M** (MediaTek MT7981 / `mt76`, ImmortalWrt 25.12.2, WAN `wan`) — Satellite
- Real-world 5G 802.11s backhaul: **960–1200 Mbps** PHY link (`80 MHz HE-MCS 9–11`), `< 1.2 ms` latency, zero 5G drop during 2.4G onboarding.

### Other Platforms (Untested — Community Reports Welcome!)

| Platform / Driver | Status | Notes & Caveats |
|---|---|---|
| **MediaTek MT7986 / MT7621 / MT7622 (`mt76`)** | Expected to work (untested) | Same `mt76` + DSA stack as MT7981; requires `wpad-mesh-openssl`. |
| **Qualcomm IPQ / Atheros (`ath9k`, `ath10k`, `ath11k`, `ath12k`)** | Untested | Dynamically detects `2g`/`5g` radio order (`radio0` vs `radio1`). For **`ath10k`**, replace `-ct` firmware/kmod (`ath10k-firmware-*-ct`) with mainline non-`-ct` firmware for `mesh point + AP` support. |
| **Legacy non-DSA (`swconfig`) devices** | Limited | Automatic WAN-port bridging & STP target modern DSA `config device` (`br-lan`) bridges (OpenWrt 21.02+). |
| **x86 / x86_64** | Wi-Fi card dependent | Most Intel Wi-Fi cards do **not** support 5 GHz AP/802.11s mode; requires a `mesh point`-capable card (e.g., `mt7915`/`mt7916`/`ath11k`). |

If you test `luci-app-meshsetup` on another chipset or router model, please open an Issue or PR to share your results!

---

## License

Apache-2.0 — see [LICENSE](LICENSE).
