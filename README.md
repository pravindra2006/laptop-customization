# Omarchy Liquid Glass UI

Ready-to-use Liquid Glass theme, Hyprland blur configuration, and Omarchy shell plugins.

## Quick Install

```bash
git clone https://github.com/pravindra2006/laptop-customization.git
cd laptop-customization
chmod +x install.sh
./install.sh
```

Existing `~/.config/omarchy/shell.json`, `~/.config/omarchy/shell.toml`, and `~/.config/hypr/looknfeel.lua` files are automatically backed up with a timestamp before applying.

### Optional Flags

```bash
./install.sh --with-hardware   # Also install ASUS fan, GPU mode, and keyboard RGB scripts
./install.sh --with-audio      # Also install PipeWire speaker DSP tuning service
./install.sh --all             # Install everything
```

## Included

- `omarchy/shell.toml` & `omarchy/shell.json` — Glassy bar layout and `135deg` specular rim tokens
- `omarchy/plugins/` — Liquid Glass UI kit, top-left CPU/RAM percentages, sliders (Audio, Brightness, Text Size), OSD, Power, Workspaces, and Hardware panel
- `hypr/looknfeel.lua` — Hyprland rounded corners, blur vibrancy, layer rules, and spring animations
- `bin/` — Display refresh rate toggle and optional hardware scripts
- `pipewire/` & `systemd/user/` — Optional PipeWire speaker tuning config and user service
