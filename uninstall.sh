#!/usr/bin/env bash
#
# Omarchy USB Topbar Panel — Uninstaller
# Removes <user>.usb from ~/.config/omarchy/shell.json and deletes the
# user-owned plugin directory.
#

set -euo pipefail

DEFAULT_USER="$(whoami)"
PLUGIN_USER=""
NON_INTERACTIVE=false

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --user) PLUGIN_USER="$2"; shift ;;
        --non-interactive) NON_INTERACTIVE=true ;;
        --help|-h)
            echo "Usage: ./uninstall.sh [--user NAME] [--non-interactive]"
            exit 0
            ;;
        *) echo "Unknown parameter: $1" >&2; exit 1 ;;
    esac
    shift
done

if [[ -z "$PLUGIN_USER" ]]; then
    if [[ "$NON_INTERACTIVE" == true ]]; then
        PLUGIN_USER="$DEFAULT_USER"
    else
        read -rp "Plugin namespace prefix to uninstall (default: ${DEFAULT_USER} -> ${DEFAULT_USER}.usb): " PLUGIN_USER
        PLUGIN_USER="${PLUGIN_USER:-$DEFAULT_USER}"
    fi
fi

PLUGIN_ID="${PLUGIN_USER}.usb"
TARGET_PLUGIN_DIR="$HOME/.config/omarchy/plugins/$PLUGIN_ID"
SHELL_JSON="$HOME/.config/omarchy/shell.json"

echo "========================================================"
echo "    Omarchy USB Topbar Panel Uninstaller                "
echo "========================================================"
echo ""

if [[ -f "$SHELL_JSON" ]] && command -v jq >/dev/null 2>&1; then
    echo "[-] Removing '$PLUGIN_ID' from $SHELL_JSON..."
    jq --arg pid "$PLUGIN_ID" '
        def remove_usb:
            map(select(
                ((type == "object" and .id == $pid) or (type == "string" and . == $pid)) | not
            ));
        if .bar?.layout then
            .bar.layout.left = ((.bar.layout.left // []) | remove_usb) |
            .bar.layout.center = ((.bar.layout.center // []) | remove_usb) |
            .bar.layout.right = ((.bar.layout.right // []) | remove_usb)
        else
            .
        end
    ' "$SHELL_JSON" > "${SHELL_JSON}.tmp" && mv "${SHELL_JSON}.tmp" "$SHELL_JSON"
fi

if [[ -d "$TARGET_PLUGIN_DIR" ]]; then
    echo "[-] Removing plugin directory $TARGET_PLUGIN_DIR..."
    rm -rf "$TARGET_PLUGIN_DIR"
fi

REMOVE_EXTRAS="false"
if [[ "$NON_INTERACTIVE" == false ]]; then
    read -rp "Remove runtime cache and AI agent skill (~/.agents/skills/omarchy-usb-topbar-panel)? [y/N]: " REPLY_EXTRAS
    [[ "$REPLY_EXTRAS" =~ ^[Yy]$ ]] && REMOVE_EXTRAS="true"
fi

if [[ "$REMOVE_EXTRAS" == "true" ]]; then
    RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}"
    rm -f "$RUNTIME_DIR/omarchy-usb-devices.json" "$RUNTIME_DIR/omarchy-usb-devices.json.tmp"
    rm -rf "$HOME/.agents/skills/omarchy-usb-topbar-panel"
    echo "[+] Runtime cache and skill removed."
fi

if command -v omarchy-shell >/dev/null 2>&1; then
    echo "[-] Reloading Omarchy shell plugins..."
    omarchy-shell -q shell rescanPlugins || true
fi

echo ""
echo "[+] Uninstalled $PLUGIN_ID."
