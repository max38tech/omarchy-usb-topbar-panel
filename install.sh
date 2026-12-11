#!/usr/bin/env bash
#
# Omarchy USB Topbar Panel — Interactive & Scriptable Installer
# Installs a native Omarchy bar widget and dropdown panel that monitors
# connected USB devices, serial COM ports (/dev/ttyUSB*, /dev/ttyACM*),
# and removable storage with safe drive ejection.
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_USER="$(whoami)"

PLUGIN_USER=""
BAR_SECTION=""
INSTALL_SKILL=""
NON_INTERACTIVE=false

usage() {
    cat <<EOF
Usage: ./install.sh [OPTIONS]

Options:
  --user NAME             Plugin namespace prefix (default: current user '$DEFAULT_USER' -> <user>.usb)
  --bar-section SECTION   Bar section if not already on bar (left|center|right, default: right)
  --install-skill BOOL    Install SKILL.md to ~/.agents/skills/omarchy-usb-topbar-panel/ (true|false)
  --non-interactive       Use defaults/flags without interactive prompts
  --help, -h              Show this help message
EOF
}

normalize_bool() {
    local val="${1:-}"
    case "${val,,}" in
        true|yes|y|1|on) echo "true" ;;
        false|no|n|0|off) echo "false" ;;
        *) echo "$2" ;;
    esac
}

prompt_yes_no() {
    local prompt_text="$1"
    local default_val="$2"
    local hint="[Y/n]"
    [[ "$default_val" == "false" ]] && hint="[y/N]"
    local reply=""
    read -rp "$prompt_text $hint: " reply
    if [[ -z "$reply" ]]; then
        echo "$default_val"
    else
        normalize_bool "$reply" "$default_val"
    fi
}

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --user) PLUGIN_USER="$2"; shift ;;
        --bar-section) BAR_SECTION="$2"; shift ;;
        --install-skill) INSTALL_SKILL="$(normalize_bool "$2" "true")"; shift ;;
        --non-interactive) NON_INTERACTIVE=true ;;
        --help|-h) usage; exit 0 ;;
        *) echo "Unknown parameter: $1" >&2; usage; exit 1 ;;
    esac
    shift
done

echo "========================================================"
echo "    Omarchy USB Topbar Panel Installer                  "
echo "========================================================"
echo ""

# 1. Plugin namespace
if [[ -z "$PLUGIN_USER" ]]; then
    if [[ "$NON_INTERACTIVE" == true ]]; then
        PLUGIN_USER="$DEFAULT_USER"
    else
        read -rp "1. Plugin namespace prefix (default: ${DEFAULT_USER} -> ${DEFAULT_USER}.usb): " PLUGIN_USER
        PLUGIN_USER="${PLUGIN_USER:-$DEFAULT_USER}"
    fi
fi

# Sanitize namespace (Omarchy forbids 'omarchy.*' for user plugins)
PLUGIN_USER="$(echo "$PLUGIN_USER" | tr -cd 'a-zA-Z0-9_-')"
if [[ -z "$PLUGIN_USER" || "${PLUGIN_USER,,}" == "omarchy" ]]; then
    echo "[!] Note: Omarchy reserves 'omarchy.*' for stock plugins. Using '${DEFAULT_USER}' instead."
    PLUGIN_USER="$DEFAULT_USER"
fi
PLUGIN_ID="${PLUGIN_USER}.usb"

# 2. Bar section
if [[ -z "$BAR_SECTION" ]]; then
    if [[ "$NON_INTERACTIVE" == true ]]; then
        BAR_SECTION="right"
    else
        read -rp "2. Top bar section (left|center|right, default: right): " BAR_SECTION
        BAR_SECTION="${BAR_SECTION:-right}"
    fi
fi
case "${BAR_SECTION,,}" in
    left|center|right) BAR_SECTION="${BAR_SECTION,,}" ;;
    *) BAR_SECTION="right" ;;
esac

# 3. Agent skill installation
if [[ -z "$INSTALL_SKILL" ]]; then
    if [[ "$NON_INTERACTIVE" == true ]]; then
        INSTALL_SKILL="true"
    else
        INSTALL_SKILL="$(prompt_yes_no "3. Install AI Agent Skill (SKILL.md) to ~/.agents/skills/omarchy-usb-topbar-panel/?" "true")"
    fi
fi

echo ""
echo "[-] Verifying system prerequisites..."
MISSING_PKGS=()
command -v python3 >/dev/null 2>&1 || MISSING_PKGS+=("python")
command -v jq >/dev/null 2>&1 || MISSING_PKGS+=("jq")
command -v lsusb >/dev/null 2>&1 || MISSING_PKGS+=("usbutils")
command -v udisksctl >/dev/null 2>&1 || MISSING_PKGS+=("udisks2")

if (( ${#MISSING_PKGS[@]} > 0 )); then
    echo "[!] Missing packages: ${MISSING_PKGS[*]}"
    if command -v pacman >/dev/null 2>&1; then
        echo "[*] Installing missing dependencies via pacman..."
        sudo pacman -S --needed --noconfirm "${MISSING_PKGS[@]}"
    else
        echo "Please install ${MISSING_PKGS[*]} using your system package manager." >&2
        exit 1
    fi
fi
echo "[+] Dependencies verified."

# Install Quickshell plugin
TARGET_PLUGIN_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"
echo "[-] Installing Quickshell plugin to $TARGET_PLUGIN_DIR..."
mkdir -p "$TARGET_PLUGIN_DIR"

cp "$SCRIPT_DIR/plugin/BarWidget.qml" "$TARGET_PLUGIN_DIR/"
cp "$SCRIPT_DIR/plugin/Panel.qml" "$TARGET_PLUGIN_DIR/"
cp "$SCRIPT_DIR/plugin/usb-list.py" "$TARGET_PLUGIN_DIR/"
chmod +x "$TARGET_PLUGIN_DIR/usb-list.py"

sed \
    -e "s|{{USER_PLUGIN_ID}}|$PLUGIN_ID|g" \
    -e "s|{{USER_NAME}}|$PLUGIN_USER|g" \
    "$SCRIPT_DIR/plugin/manifest.json.template" > "$TARGET_PLUGIN_DIR/manifest.json"

# Update ~/.config/omarchy/shell.json
SHELL_JSON="$HOME/.config/omarchy/shell.json"
if [[ ! -f "$SHELL_JSON" ]] && [[ -f "/usr/share/omarchy/config/omarchy/shell.json" ]]; then
    mkdir -p "$(dirname "$SHELL_JSON")"
    cp "/usr/share/omarchy/config/omarchy/shell.json" "$SHELL_JSON"
fi

if [[ -f "$SHELL_JSON" ]]; then
    BACKUP_PATH="${SHELL_JSON}.bak.$(date +%s)"
    cp "$SHELL_JSON" "$BACKUP_PATH"
    echo "[-] Backed up shell.json to $BACKUP_PATH"
    echo "[-] Registering $PLUGIN_ID in $SHELL_JSON..."
    jq --arg pid "$PLUGIN_ID" --arg sec "$BAR_SECTION" '
        def replace_usb:
            map(if type == "object" and (.id | tostring | endswith(".usb")) then .id = $pid
                elif type == "string" and endswith(".usb") then $pid
                else . end);
        if .bar?.layout then
            .bar.layout.left = ((.bar.layout.left // []) | replace_usb) |
            .bar.layout.center = ((.bar.layout.center // []) | replace_usb) |
            .bar.layout.right = ((.bar.layout.right // []) | replace_usb) |
            if ([.bar.layout.left[], .bar.layout.center[], .bar.layout.right[]] | any((type == "object" and .id == $pid) or . == $pid)) then
                .
            else
                .bar.layout[$sec] = ([{ "id": $pid }] + (.bar.layout[$sec] // []))
            end
        else
            .
        end
    ' "$SHELL_JSON" > "${SHELL_JSON}.tmp" && mv "${SHELL_JSON}.tmp" "$SHELL_JSON"
fi

# Install AI Agent Skill if requested
if [[ "$INSTALL_SKILL" == "true" ]]; then
    SKILL_DIR="$HOME/.agents/skills/omarchy-usb-topbar-panel"
    echo "[-] Installing AI Agent Skill to $SKILL_DIR/SKILL.md..."
    mkdir -p "$SKILL_DIR"
    cp "$SCRIPT_DIR/SKILL.md" "$SKILL_DIR/SKILL.md"
fi

# Run initial device scan and reload Omarchy shell
echo "[-] Running initial USB device scan..."
"$TARGET_PLUGIN_DIR/usb-list.py" >/dev/null || true

if command -v omarchy-shell >/dev/null 2>&1; then
    echo "[-] Reloading Omarchy shell plugins..."
    omarchy-shell -q shell rescanPlugins || true
fi

echo ""
echo "========================================================"
echo "    Installation Complete!                              "
echo "========================================================"
echo ""
echo "Installed plugin : $PLUGIN_ID ($TARGET_PLUGIN_DIR)"
echo "Controls         :"
echo "  - Left-click bar icon (󱊞)  : Open / close USB Devices panel"
echo "  - Right-click bar icon     : Refresh USB device list"
echo "  - Press R in panel         : Refresh USB device list"
echo "  - Press H in panel         : Toggle USB root hubs visibility"
echo "  - Click 󰅖 next to storage  : Unmount and power-off USB drive"
echo ""
