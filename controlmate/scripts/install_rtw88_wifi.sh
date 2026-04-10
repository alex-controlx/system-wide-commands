#!/usr/bin/env bash
#
# install_rtw88_wifi.sh
#
# Replaces the buggy out-of-tree rtl8821CU WiFi driver with the actively
# maintained lwfinger/rtw88 mac80211-based driver.
#
# Supports:
#   - Local execution:  sudo ./install_rtw88_wifi.sh
#   - Remote via SSH:   ./install_rtw88_wifi.sh --host <user@host> [--password <pass>]
#
# Tested on: NanoPi R6C, Debian Bookworm, kernel 6.1.x (aarch64)

set -euo pipefail

# --- Configuration ---
RTW88_REPO="https://github.com/lwfinger/rtw88.git"
OLD_DRIVER_MODULE="rtl8821CU"
HEADERS_ARCHIVE_DIR="/opt/archives"

# --- Color output ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*"; exit 1; }

# --- Parse arguments ---
REMOTE_HOST=""
REMOTE_PASS=""
DRY_RUN=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --host)     REMOTE_HOST="$2"; shift 2 ;;
        --password) REMOTE_PASS="$2"; shift 2 ;;
        --dry-run)  DRY_RUN=true; shift ;;
        -h|--help)
            echo "Usage: $0 [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  --host <user@host>    Run on remote machine via SSH"
            echo "  --password <pass>     SSH password (uses sshpass)"
            echo "  --dry-run             Show what would be done without executing"
            echo "  -h, --help            Show this help"
            exit 0
            ;;
        *) error "Unknown option: $1" ;;
    esac
done

# --- Remote execution ---
if [[ -n "$REMOTE_HOST" ]]; then
    info "Copying script to $REMOTE_HOST..."

    SSH_OPTS="-o StrictHostKeyChecking=no -o ConnectTimeout=10"
    if [[ -n "$REMOTE_PASS" ]]; then
        command -v sshpass >/dev/null 2>&1 || error "sshpass is required for --password. Install it first."
        SSH_CMD="sshpass -p '$REMOTE_PASS' ssh $SSH_OPTS $REMOTE_HOST"
        SCP_CMD="sshpass -p '$REMOTE_PASS' scp $SSH_OPTS"
    else
        SSH_CMD="ssh $SSH_OPTS $REMOTE_HOST"
        SCP_CMD="scp $SSH_OPTS"
    fi

    # Copy script to remote
    eval "$SCP_CMD '$0' '$REMOTE_HOST:/tmp/install_rtw88_wifi.sh'"

    # Determine sudo prefix
    REMOTE_USER="${REMOTE_HOST%%@*}"
    if [[ "$REMOTE_USER" == "root" ]]; then
        SUDO_PREFIX=""
    elif [[ -n "$REMOTE_PASS" ]]; then
        SUDO_PREFIX="echo '$REMOTE_PASS' | sudo -S"
    else
        SUDO_PREFIX="sudo"
    fi

    info "Running script on $REMOTE_HOST..."
    eval "$SSH_CMD 'chmod +x /tmp/install_rtw88_wifi.sh && $SUDO_PREFIX bash /tmp/install_rtw88_wifi.sh'"
    exit $?
fi

# --- Local execution (must be root) ---
if [[ $EUID -ne 0 ]]; then
    error "This script must be run as root (or use --host for remote execution)"
fi

KERNEL_VER=$(uname -r)
ARCH=$(uname -m)
info "System: kernel $KERNEL_VER, arch $ARCH"

# --- Step 1: Ensure kernel headers are installed ---
info "Checking kernel headers..."

if [[ -d "/lib/modules/$KERNEL_VER/build" ]] && [[ -f "/lib/modules/$KERNEL_VER/build/Makefile" ]]; then
    info "Kernel headers already installed."
elif HEADERS_DEB=$(find "$HEADERS_ARCHIVE_DIR" -maxdepth 1 -name "linux-headers-${KERNEL_VER}_*.deb" 2>/dev/null | head -1) && [[ -n "$HEADERS_DEB" ]]; then
    info "Installing kernel headers from $HEADERS_DEB..."
    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] dpkg -i $HEADERS_DEB"
    else
        dpkg -i "$HEADERS_DEB"
    fi
else
    warn "No local kernel headers found. Trying apt..."
    if [[ "$DRY_RUN" == true ]]; then
        info "[DRY RUN] apt-get install linux-headers-$KERNEL_VER"
    else
        apt-get update -qq
        apt-get install -y "linux-headers-$KERNEL_VER" 2>/dev/null || \
            error "Cannot find kernel headers for $KERNEL_VER. Place them in $HEADERS_ARCHIVE_DIR or install manually."
    fi
fi

# --- Step 2: Install build dependencies and firmware ---
info "Checking build dependencies..."
DEPS_NEEDED=()
for pkg in build-essential git; do
    if ! dpkg -s "$pkg" &>/dev/null; then
        DEPS_NEEDED+=("$pkg")
    fi
done

if [[ ${#DEPS_NEEDED[@]} -gt 0 ]]; then
    info "Installing: ${DEPS_NEEDED[*]}"
    if [[ "$DRY_RUN" != true ]]; then
        apt-get update -qq
        apt-get install -y "${DEPS_NEEDED[@]}"
    fi
fi

info "Ensuring rtw88 firmware is installed..."
if [[ "$DRY_RUN" == true ]]; then
    info "[DRY RUN] apt-get install -y -t *-backports firmware-realtek"
else
    # Prefer backports for newer firmware (required by lwfinger/rtw88)
    CODENAME=$(grep VERSION_CODENAME /etc/os-release 2>/dev/null | cut -d= -f2)
    if apt-get install -y -t "${CODENAME}-backports" firmware-realtek 2>/dev/null; then
        info "Installed firmware-realtek from backports."
    elif apt-get install -y firmware-realtek 2>/dev/null; then
        info "Installed firmware-realtek from main."
    else
        warn "Could not install firmware-realtek. The driver may not work without firmware."
    fi
fi

# --- Step 3: Clone and build rtw88 ---
BUILD_DIR="/tmp/rtw88-build"
info "Cloning lwfinger/rtw88..."

if [[ "$DRY_RUN" == true ]]; then
    info "[DRY RUN] git clone $RTW88_REPO $BUILD_DIR"
else
    rm -rf "$BUILD_DIR"
    git clone --depth 1 "$RTW88_REPO" "$BUILD_DIR"
    cd "$BUILD_DIR"

    info "Building rtw88 modules..."
    make -j"$(nproc)"
fi

# --- Step 4: Blacklist old driver ---
info "Blacklisting old $OLD_DRIVER_MODULE driver..."
BLACKLIST_FILE="/etc/modprobe.d/blacklist-rtl8821cu.conf"
BLACKLIST_CONTENT="# Blacklist the old out-of-tree Realtek driver (buggy, causes kernel oops)
blacklist $OLD_DRIVER_MODULE
# Prevent auto-loading by alias
install $OLD_DRIVER_MODULE /bin/false"

if [[ "$DRY_RUN" == true ]]; then
    info "[DRY RUN] Write $BLACKLIST_FILE"
else
    echo "$BLACKLIST_CONTENT" > "$BLACKLIST_FILE"
fi

# --- Step 5: Remove old driver module file ---
OLD_MODULE_PATH="/lib/modules/$KERNEL_VER/extra/${OLD_DRIVER_MODULE}.ko"
if [[ -f "$OLD_MODULE_PATH" ]]; then
    info "Removing old driver: $OLD_MODULE_PATH"
    if [[ "$DRY_RUN" != true ]]; then
        rm -f "$OLD_MODULE_PATH"
    fi
else
    info "Old driver module file not found (already removed or different path)."
fi

# --- Step 6: Install new driver ---
if [[ "$DRY_RUN" == true ]]; then
    info "[DRY RUN] make install (in $BUILD_DIR)"
else
    cd "$BUILD_DIR"
    info "Installing rtw88 modules..."
    make install

    info "Updating module dependencies..."
    depmod -a
fi

# --- Step 7: Unload old, load new ---
if [[ "$DRY_RUN" != true ]]; then
    if lsmod | grep -q "^${OLD_DRIVER_MODULE}"; then
        info "Unloading old $OLD_DRIVER_MODULE driver..."
        modprobe -r "$OLD_DRIVER_MODULE" 2>/dev/null || warn "Could not unload $OLD_DRIVER_MODULE (may need reboot)"
    fi

    # Try loading the new driver
    info "Loading rtw88 driver..."
    modprobe rtw_8821cu 2>/dev/null || warn "Could not load rtw_8821cu now. Will be active after reboot."
fi

# --- Step 8: Cleanup ---
if [[ "$DRY_RUN" != true ]]; then
    info "Cleaning up build directory..."
    rm -rf "$BUILD_DIR"
fi

# --- Done ---
echo ""
info "================================================================"
info "  rtw88 driver installation complete!"
info "================================================================"
echo ""
info "  Old driver:  $OLD_DRIVER_MODULE (blacklisted and removed)"
info "  New driver:  rtw88_8821cu (lwfinger/rtw88)"
info ""
info "  A reboot is recommended to ensure clean driver loading:"
info "    sudo reboot"
info ""
info "  After reboot, verify with:"
info "    lsmod | grep rtw"
info "    iw dev"
info "    nmcli device status"
info "================================================================"
