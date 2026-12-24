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
| CLI Dependencies | `jq`, `wpctl`, `brightnessctl`, `powerprofilesctl`, `supergfxctl`, `python3` |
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

# Also remove unused legacy Waybar configs, replaced plugins, and inactive user daemons
./install.sh --cleanup
```

Existing `~/.config/omarchy/shell.json`, `~/.config/omarchy/shell.toml`, `~/.config/hypr/looknfeel.lua`, `~/.config/kitty/kitty.conf`, and (when `/dev/dri/amd-igpu` exists) `~/.config/uwsm/env-hyprland` files are automatically backed up with a timestamp before applying.

## Live NVIDIA dGPU Toggle (`pravindra.gpu`)

To power off the NVIDIA dGPU live without rebooting via the `GPU Switch` bar widget (`omarchy/plugins/pravindra.gpu/`) and `bin/gpu-toggle` (`supergfxctl`), Hyprland must bind only to the AMD iGPU using `uwsm/env-hyprland` (`AQ_DRM_DEVICES=/dev/dri/amd-igpu`) backed by `udev/61-amd-igpu.rules`:

```bash
sudo cp udev/61-amd-igpu.rules /etc/udev/rules.d/61-amd-igpu.rules
sudo udevadm control --reload-rules && sudo udevadm trigger --subsystem-match=drm
./install.sh
```

Log out and back in once after installing `uwsm/env-hyprland` so Hyprland picks up `AQ_DRM_DEVICES=/dev/dri/amd-igpu`.

## Screen Time (`pravindra.screen-time`)

Liquid Glass bar widget (`omarchy/plugins/pravindra.screen-time/`), live tracker CLI (`bin/screen-time`), and systemd user daemon (`systemd/user/screen-time.service`) that track active unlocked screen-on time while automatically reconstructing historical usage across past boots from `systemd-logind`, sleep/suspend, RTC-corrected `systemd-timesyncd`, and Omarchy lock/idle journal events:

- **Today / Day View**: Live ticking session counter, 24-hour activity chart (`00h–23h`), sessions timeline, and Prev/Next day navigation for any historical date.
- **History**: Interactive 30-day bar chart (click any bar to inspect that day), month filter pills, and scrollable daily history.
- **All-Time**: Grand totals, current/best streaks, `Mon–Sun` weekday average chart, and monthly archive cards.

## File Manager Fix & Rclone Cleanup

[`scripts/fix-nautilus-remove-gdrive.sh`](scripts/fix-nautilus-remove-gdrive.sh) resolves slow Files (`nautilus`) startup caused by a blocking FUSE `rclone` Google Drive mount (25s `gvfsd-trash` D-Bus timeouts when offline/slow) and a conflicting custom `nautilus.service` racing D-Bus activation:

```bash
# Preview cleanup actions without modifying anything
./scripts/fix-nautilus-remove-gdrive.sh --dry-run

# Apply cleanup (stops/removes rclone-gdrive, ~/GoogleDrive if empty, bookmarks, and nautilus.service)
./scripts/fix-nautilus-remove-gdrive.sh
```

## Legacy Waybar, Plugin & Service Cleanup

[`scripts/cleanup-unused-waybar-plugins.sh`](scripts/cleanup-unused-waybar-plugins.sh) removes legacy Waybar configs (`~/.config/waybar*`, `waybar-fan-control`, `waybar-gpu-mode`), unused splash files, 11 replaced `pravindra.*` shell plugins + `.bak.*` backups, and unused background services (`omarchy-network-traffic.service`, `omarchy-wallpaper-sync.service`, `productivity-os.service`) while preserving active scripts (`waybar-refresh-rate`, `omarchy-fan-control`, etc.):

```bash
# Preview cleanup actions without modifying anything
./scripts/cleanup-unused-waybar-plugins.sh --dry-run

# Apply cleanup
./scripts/cleanup-unused-waybar-plugins.sh
```
