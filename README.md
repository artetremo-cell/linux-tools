# linux-tools

**[🇩🇪 Deutsche Version](README.de.md)**

Small one-click desktop tools for **Linux Mint / Cinnamon** (X11, PipeWire).
Each tool gets a desktop launcher. Double-click it and a small dialog does the rest, so you don't need a terminal.

| Tool | What it does |
|---|---|
| **Mirror display** (`bildschirm-spiegeln.sh`) | Toggles between mirroring a 4K main display onto a 1080p second display and extended desktop. The UI scaling (e.g. 200 %) stays intact. While mirrored, a background watcher restores the mirroring automatically when a display drops out and comes back (e.g. a TV in deep sleep). |
| **Combine audio** (`audio-kombinieren.sh`) | Plays sound on several outputs at once, e.g. two Bluetooth speakers, or wired headphones + a Bluetooth speaker with delay compensation. A background watcher cleans up automatically if a device disconnects. |
| **Backup** (`backup.sh`) | One-click backup: Timeshift system snapshot + compressed archive (`.tar.zst`) of your home folder on an external drive (also works on NTFS). Old archives are rotated. |
| **Mouse buttons** (`mx-tasten.py`) | A simple GUI to remap the buttons of a **Logitech MX Master 3S** (middle, back, forward, gesture button, button behind the wheel). Built on top of [Solaar](https://github.com/pwr-Solaar/Solaar). |
| *Extra:* disable Bluetooth hands-free | WirePlumber config that turns off HFP/HSP (hands-free/headset). Fixes speakers that stay silent because the hands-free profile gets in the way. |

> The user interface of the tools is in German.

## Requirements

- Linux Mint 21/22 (Cinnamon, X11) or a similar Ubuntu-based system
- PipeWire with `pipewire-pulse` and WirePlumber 0.4
- Packages:

```bash
sudo apt install zenity x11-xserver-utils pulseaudio-utils bluez libnotify-bin \
                 python3-gi python3-yaml timeshift zstd solaar
```

## Installation

```bash
git clone https://github.com/artetremo-cell/linux-tools.git
cd linux-tools
./install.sh                       # creates einstellungen.conf + desktop launchers
./install.sh --ohne-freisprechen   # optional: also disable Bluetooth hands-free
```

Then open **`einstellungen.conf`** and enter your own devices. This file is your personal configuration and is not tracked by git.

| Setting | How to find the value |
|---|---|
| `HAUPT_ANZEIGE`, `ZWEIT_ANZEIGE`, `*_MODUS` | `xrandr --query`, lines with `connected` |
| `BOX1_MAC`, `BOX2_MAC` | `bluetoothctl devices` |
| `KOPFHOERER_SINK` / `_KARTE` / `_PORT` | `pactl list short sinks`, `pactl list short cards`, `pactl list sinks` |
| `BACKUP_LABEL` | `lsblk -o NAME,LABEL`, the label of your external drive |

For the **mouse tool**, Solaar must be installed. After installing it, re-plug the receiver once or reboot. Solaar starts automatically on login and has to keep running for the remapping to work.

## Usage

- **Mirror display:** double-click toggles between *mirrored* and *extended*.
  - While mirrored, a small background watcher keeps the mirroring alive: if a display drops out (e.g. a TV going into deep sleep) and comes back, Cinnamon briefly restores the extended layout and the watcher switches back to mirroring after a few seconds. Switching to *extended* stops the watcher.
- **Combine audio:** pick an option in the dialog. *Kombination aufheben* (= undo) returns to a single output.
- **Backup:** confirm, enter your password once (for Timeshift), and wait for the result dialog.
  - Restore the system with the Timeshift app.
  - Restore files by opening the archive, or with `tar --zstd -xf <archive> -C /home`.
- **Mouse buttons:** choose an action for each button and click *Übernehmen* (apply). You can also record your own key combination or start any program.

## Extending

All tools are plain bash/Python and easy to adapt. For example, to add another combination to *Combine audio*, add a line to the `zenity` list and a matching `case` block. The internal sink name must start with `kombi_` so the auto cleanup finds it.

## About

These tools were built together with **Claude** (Anthropic's AI assistant) in [Claude Code](https://claude.com/claude-code). I described what I needed, Claude wrote and tested the scripts on my system, and I tried them out and gave feedback.

## License

**[PolyForm Noncommercial 1.0.0](LICENSE.md)**: free to use, modify and share for any **non-commercial** purpose. When you pass it on, include the license text (or its URL) and the `Required Notice` line.

**Commercial use** needs a separate license. Contact: **artetremo@gmail.com**

© 2026 yingasamo
