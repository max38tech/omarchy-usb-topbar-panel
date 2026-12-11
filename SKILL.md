---
name: omarchy-usb-topbar-panel
description: >
  Install, configure, customize, and troubleshoot the Omarchy USB Devices topbar
  widget and dropdown panel (`<user>.usb`). Displays connected USB devices in real
  time via udevadm, highlights serial COM ports (/dev/ttyUSB*, /dev/ttyACM*), shows
  mountpoints and link speeds, and supports safe drive ejection via udisksctl.
  Triggers: usb, usb devices, usb topbar, usb panel, serial port, com port,
  ttyUSB, ttyACM, omarchy usb, eject usb.
---

# Omarchy USB Topbar Panel Skill

This skill provides complete instructions for autonomous AI coding assistants (Antigravity CLI, Claude Code, Codex, Cursor, etc.) to install, customize, and troubleshoot the USB Devices bar plugin on [Omarchy Linux](https://omarchy.org/).

---

## 1. MANDATORY INTERACTIVE DISCOVERY (DO THIS FIRST)

> [!IMPORTANT]
> **NEVER hardcode another user's username, home path, or preferences.**
> Before installing or modifying the plugin on any machine, inspect the current environment (`whoami`, `~/.config/omarchy/shell.json`) and **ask the user** for their preferences:

1. **Plugin Namespace Prefix**:
   - Omarchy forbids user plugins from using the `omarchy.*` prefix.
   - Default to the target machine's current username (`$(whoami).usb`, e.g., `alice.usb`), or ask if they prefer a custom prefix.
2. **Status Bar Placement**:
   - If a `*.usb` widget is already in `~/.config/omarchy/shell.json`, replace it in place.
   - Otherwise, ask which bar section (`left`, `center`, or `right` — default `right`) they want the `󱊞` icon placed in.

---

## 2. CRITICAL TECHNICAL ARCHITECTURE & GOTCHAS

### A. Never Edit `/usr/share/omarchy/`
- `/usr/share/omarchy/` is owned by the system package and overwritten on `omarchy update`.
- Always deploy to `~/.config/omarchy/plugins/<user>.usb/` and reference `<user>.usb` in `~/.config/omarchy/shell.json`.
- In `Panel.qml`, resolve `usb-list.py` dynamically relative to the plugin directory:
  ```qml
  readonly property string pluginDir: Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, "")
  readonly property string scriptPath: pluginDir + "/usb-list.py"
  ```
  Never hardcode `/home/<username>/...` inside QML or scripts.

### B. Keep the JSON Cache Outside `~/.config/omarchy/plugins/`
- Quickshell's plugin loader watches `~/.config/omarchy/plugins/` for file changes.
- Writing `omarchy-usb-devices.json` inside the plugin directory would trigger an infinite reload loop.
- Both `usb-list.py` and `Panel.qml` **must** read/write the cache in `$XDG_RUNTIME_DIR/omarchy-usb-devices.json` (falling back to `/tmp/omarchy-usb-devices.json`).

### C. Live Hotplug Detection & Safe Ejection
- `Panel.qml` spawns `udevadm monitor --udev --subsystem-match=usb` via `Quickshell.Io.Process` and debounces events with a 350ms `Timer`, alongside an 8000ms fallback polling timer.
- `usb-list.py` scans `/sys/bus/usb/devices` and enriches device names with `lsusb`, serial ports (`tty`, `ttyUSB*`, `ttyACM*`), block devices (`block`), and `/proc/mounts`.
- `usb-list.py eject /dev/<blockdev>` runs `udisksctl unmount -b <dev>` followed by `udisksctl power-off -b <dev>`.

---

## 3. INSTALLATION PROCEDURE

### Option A: Automated Script Installation (Recommended)
If this repository is cloned locally (or clone it from `https://github.com/max38tech/omarchy-usb-topbar-panel.git`), run `install.sh`:
```bash
./install.sh \
  --user "$(whoami)" \
  --bar-section right \
  --install-skill true \
  --non-interactive
```
*(Or run `./install.sh` interactively in a terminal.)*

### Option B: Direct Agent Setup (Without Repo Clone)
If creating the plugin directly on an Omarchy machine without cloning the repo:
1. Ensure dependencies are installed:
   ```bash
   sudo pacman -S --needed python jq usbutils udisks2
   ```
2. Create `~/.config/omarchy/plugins/<user>.usb/` containing:
   - `manifest.json` (rendered from `plugin/manifest.json.template` with `<user>.usb` and `<user>`)
   - `BarWidget.qml` (from `plugin/BarWidget.qml`)
   - `Panel.qml` (from `plugin/Panel.qml`)
   - `usb-list.py` (from `plugin/usb-list.py`, with `chmod +x`)
3. Back up `~/.config/omarchy/shell.json` and add `{"id": "<user>.usb"}` to `.bar.layout.<section>` using `jq`.
4. Run `~/.config/omarchy/plugins/<user>.usb/usb-list.py >/dev/null` and reload plugins:
   ```bash
   omarchy-shell -q shell rescanPlugins
   ```

---

## 4. VERIFICATION & TROUBLESHOOTING

1. **Verify Device Scanner JSON Output**:
   ```bash
   ~/.config/omarchy/plugins/"$(whoami)".usb/usb-list.py | jq '.[] | {product, id, category, serial_port_str}'
   ```
   Should output valid JSON objects for each connected USB device and write `$XDG_RUNTIME_DIR/omarchy-usb-devices.json`.
2. **Verify Shell Registration**:
   ```bash
   jq '.bar.layout' ~/.config/omarchy/shell.json
   ```
   Confirm `<user>.usb` is present in the chosen bar section, then run:
   ```bash
   omarchy-shell -q shell rescanPlugins
   ```
3. **If Serial Ports Don't Appear**:
   - Check `ls -la /dev/ttyUSB* /dev/ttyACM*` and verify the user is in the `uucp` (or `dialout`) group if accessing the port.
4. **If Eject Fails**:
   - Verify `udisks2` is installed and `udisksctl status` works without root prompts.
