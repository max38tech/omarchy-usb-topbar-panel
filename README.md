# Omarchy USB Topbar Panel 󱊞

A native [Omarchy Linux](https://omarchy.org/) top bar widget and dropdown panel (`<user>.usb`) that monitors connected USB devices in real time, highlights serial COM ports (`/dev/ttyUSB*`, `/dev/ttyACM*`), and lets you safely eject removable USB drives.

---

## Features

- ⚡ **Live Hotplug Detection**: Listens to `udevadm monitor --udev --subsystem-match=usb` (with a 350ms debounce and 8s fallback poll) so plugged/unplugged devices appear immediately.
- 󱤚 **Serial COM Port Badges**: Automatically discovers `/dev/ttyUSB*`, `/dev/ttyACM*`, and `tty` interfaces from sysfs and displays highlighted port badges for microcontrollers, UART adapters, and dev boards.
- 󱪢 **Storage & Safe Ejection**: Shows mountpoints from `/proc/mounts`, highlights the bar icon in your theme's accent color when USB storage is attached, and provides a one-click `󰅖` eject button (`udisksctl unmount` + `udisksctl power-off`).
- 🔍 **Rich Device Metadata**: Displays product name, Vendor:Product ID (`vid:pid`), Bus/Device numbers, manufacturer, serial number, and negotiated link speed (`Mbps` / `Gbps`).
- 󰘦 **Root Hub Toggle**: Hides Linux root hubs (`1d6b`) by default for a clean list, with a header toggle (`H`) to inspect them when needed.
- 🎨 **Native Omarchy Theme & Keyboard Support**: Built with `BarWidget`, `KeyboardPanel`, and `PanelActionButton` so it inherits your active Omarchy colors, fonts, and focus/tab switching.
- 👤 **100% User-Agnostic**: Works for any Linux username (`<user>.usb`) and resolves all paths dynamically.
- 🤖 **AI Agent Skill Included (`SKILL.md`)**: Ready for Antigravity CLI, Claude Code, Codex, or Cursor to install and configure on any Omarchy PC.

---

## Quick Start (Interactive Installer)

Clone the repository and run the installer:

```bash
git clone https://github.com/max38tech/omarchy-usb-topbar-panel.git
cd omarchy-usb-topbar-panel
./install.sh
```

The installer will:
1. Ask for your preferred plugin namespace (defaults to `<your-username>.usb`) and bar placement (`left`, `center`, or `right`).
2. Verify system dependencies (`python`, `jq`, `usbutils`, `udisks2`).
3. Install the plugin to `~/.config/omarchy/plugins/<user>.usb/`.
4. Back up `~/.config/omarchy/shell.json` and register `<user>.usb` in `.bar.layout`.
5. Optionally install `SKILL.md` to `~/.agents/skills/omarchy-usb-topbar-panel/SKILL.md`.
6. Run an initial USB scan and hot-reload `omarchy-shell`.

### Non-Interactive / Scripted Installation

```bash
./install.sh \
  --user "$(whoami)" \
  --bar-section right \
  --install-skill true \
  --non-interactive
```

---

## AI Agent Installation (`SKILL.md`)

If you use an AI coding assistant (Antigravity CLI, Claude Code, Codex, Cursor):

1. Copy `SKILL.md` to your agent skills directory (or point your agent at this repo):
   ```bash
   mkdir -p ~/.agents/skills/omarchy-usb-topbar-panel
   cp SKILL.md ~/.agents/skills/omarchy-usb-topbar-panel/SKILL.md
   ```
2. Prompt your agent:
   > *"Use the omarchy-usb-topbar-panel skill to install the USB devices topbar panel on my Omarchy PC."*
3. The agent will ask for your namespace and bar placement preference, install prerequisites, deploy the plugin, and reload `omarchy-shell`.

---

## Controls & Shortcuts

| Action | Shortcut / Interaction |
| :--- | :--- |
| **Open / Close Panel** | Left-click `󱊞` in the top bar |
| **Refresh USB Devices** | Right-click `󱊞`, click `󰑐` in panel header, or press `R` |
| **Toggle Root Hubs** | Click `󰘦` / `󱊞` in panel header, or press `H` |
| **Eject USB Storage** | Click `󰅖` on a storage device row |
| **Close / Switch Panel** | Press `Esc` or `Tab` |

---

## Prerequisites

- `python` (`python3`)
- `jq`
- `usbutils` (`lsusb`)
- `udisks2` (`udisksctl`)
- `systemd` (`udevadm`, included by default on Omarchy/Arch)

---

## Uninstallation

To remove `<user>.usb` from `~/.config/omarchy/shell.json` and delete the plugin directory:

```bash
./uninstall.sh
```

---

## License

MIT
