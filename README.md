# Omarchy Liquid Glass UI

## Assumptions

`install.sh` verifies all of the following before modifying any file and aborts if any requirement does not match:

| Requirement | Expected |
|---|---|
| Laptop Hardware | `ASUSTeK COMPUTER INC.` — `ASUS TUF Gaming A15` (`FA506NCG`) |
| Omarchy | `4.5.x` (`omarchy`, `omarchy-shell`, `/usr/share/omarchy/shell/shell.qml`) |
| Hyprland | Active `0.56.x` Wayland session with `~/.config/hypr/hyprland.lua` requiring `hypr.looknfeel` |
| Display | `eDP-1` at `1920x1080` (`60Hz` / `144Hz`) |
| Hardware Interfaces | `/sys/class/hwmon/*` (`asus`, `asus_custom_fan_curve`), `/sys/class/leds/asus::kbd_backlight` |
| CLI Dependencies | `jq`, `wpctl`, `brightnessctl`, `powerprofilesctl`, `supergfxctl` |
| Audio (`--with-audio`) | PipeWire sink `alsa_output.pci-0000_05_00.6.analog-stereo` (Realtek ALC256) |

## Usage

```bash
git clone https://github.com/pravindra2006/laptop-customization.git
cd laptop-customization
chmod +x install.sh

# Dry-run assumption check (makes no changes)
./install.sh --check

# Install UI, Hyprland blur, bar plugins, and hardware scripts
./install.sh

# Install everything including PipeWire ALC256 speaker tuning
./install.sh --all

# Also remove rclone Google Drive mount & conflicting nautilus.service
./install.sh --fix-files
```

Existing `~/.config/omarchy/shell.json`, `~/.config/omarchy/shell.toml`, and `~/.config/hypr/looknfeel.lua` files are automatically backed up with a timestamp before applying.

## File Manager Fix & Rclone Cleanup

[`scripts/fix-nautilus-remove-gdrive.sh`](scripts/fix-nautilus-remove-gdrive.sh) resolves slow Files (`nautilus`) startup caused by a blocking FUSE `rclone` Google Drive mount (25s `gvfsd-trash` D-Bus timeouts when offline/slow) and a conflicting custom `nautilus.service` racing D-Bus activation:

```bash
# Preview cleanup actions without modifying anything
./scripts/fix-nautilus-remove-gdrive.sh --dry-run

# Apply cleanup (stops/removes rclone-gdrive, ~/GoogleDrive if empty, bookmarks, and nautilus.service)
./scripts/fix-nautilus-remove-gdrive.sh
```
