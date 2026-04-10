# System Wide Commands

A collection of scripts and documentation for setting up, managing, and troubleshooting machines — locally and remotely via SSH. Used across multiple projects and devices.

## Structure

```
├── controlmate/          # ControlMate gateway setup and maintenance
│   ├── cm_os_setup.md    # NanoPi R6C full OS setup instructions
│   └── scripts/          # Automation scripts for ControlMate devices
│       └── install_rtw88_wifi.sh
```

## ControlMate

ControlMate gateways run on NanoPi R6C (RK3588S, Debian Bookworm) and serve as SoftEther VPN bridge clients connecting remote sites. Typical setup includes:

- **WAN** (eth0) — upstream internet (WiFi dongle, 4G, or wired)
- **LAN** (eth1) — bridged with VPN tap interface (br0) to site equipment
- **SoftEther VPN** — bridge mode, connecting LAN devices to the central network
- **NodeRED** — automation and monitoring

See [cm_os_setup.md](controlmate/cm_os_setup.md) for full setup instructions.

### Scripts

#### install_rtw88_wifi.sh

Replaces the buggy out-of-tree `rtl8821CU` Realtek WiFi driver with the actively maintained [lwfinger/rtw88](https://github.com/lwfinger/rtw88) mac80211-based driver.

The `rtl8821CU` vendor driver (v5.4.1, 2018) has a known kernel NULL pointer dereference bug in `cfg80211_connect_result` triggered during WiFi reconnection. When this occurs, the WiFi subsystem dies silently — the device stays running but loses all network connectivity, dropping the VPN and becoming unreachable.

```bash
# Run on a remote ControlMate gateway
./controlmate/scripts/install_rtw88_wifi.sh --host eng@192.168.2.7 --password 'yourpassword'

# Run locally on the device
sudo ./install_rtw88_wifi.sh

# Dry run
./controlmate/scripts/install_rtw88_wifi.sh --dry-run
```

**What it does:**
1. Installs kernel headers (from `/opt/archives/` or apt)
2. Installs `firmware-realtek` (from backports for newer firmware)
3. Clones and builds `lwfinger/rtw88`
4. Blacklists and removes the old `rtl8821CU` module
5. Installs the new `rtw88` modules and runs `depmod`

**Requirements:** Debian/Ubuntu, kernel headers, internet access, `sshpass` (for remote execution).

**Tested on:** NanoPi R6C — Debian Bookworm, kernel 6.1.99, aarch64, USB WiFi `0bda:c811`.
