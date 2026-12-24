#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TS="$(date +%s)"

CHECK_ONLY=false
WITH_AUDIO=false
FIX_FILES=false
CLEANUP=false

for arg in "$@"; do
  case "$arg" in
    --check)      CHECK_ONLY=true ;;
    --with-audio) WITH_AUDIO=true ;;
    --fix-files)  FIX_FILES=true ;;
    --cleanup)    CLEANUP=true ;;
    --all)        WITH_AUDIO=true ;;
    -h|--help)
      echo "Usage: ./install.sh [--check] [--with-audio] [--fix-files] [--cleanup] [--all]"
      echo "  --check       Verify all system, Omarchy, Hyprland, and hardware assumptions without modifying files"
      echo "  --with-audio  Also verify and install PipeWire speaker DSP tuning (ALC256)"
      echo "  --fix-files   Remove rclone/GoogleDrive mount & conflicting nautilus.service"
      echo "  --cleanup     Remove unused legacy Waybar configs, replaced plugins, and unused user services"
      echo "  --all         Install everything after all assumptions pass"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

PASSES=()
FAILURES=()

pass() { PASSES+=("$1"); }
fail() { FAILURES+=("$1"); }

check_assumptions() {
  local sys_vendor="" product_name="" product_family=""
  [[ -r /sys/class/dmi/id/sys_vendor ]] && sys_vendor="$(tr -d '\0\n' < /sys/class/dmi/id/sys_vendor)"
  [[ -r /sys/class/dmi/id/product_name ]] && product_name="$(tr -d '\0\n' < /sys/class/dmi/id/product_name)"
  [[ -r /sys/class/dmi/id/product_family ]] && product_family="$(tr -d '\0\n' < /sys/class/dmi/id/product_family)"

  # 1. Exact Laptop Hardware (ASUS TUF Gaming A15 FA506NCG)
  if [[ "$sys_vendor" == *"ASUSTeK"* ]] && [[ "$product_name $product_family" == *"FA506NCG"* || "$product_name $product_family" == *"ASUS TUF Gaming A15"* ]]; then
    pass "Hardware DMI: $sys_vendor / $product_name"
  else
    fail "Hardware DMI mismatch: expected ASUSTeK ASUS TUF Gaming A15 (FA506NCG), found '${sys_vendor:-unknown}' / '${product_name:-unknown}'"
  fi

  # 2. Omarchy OS & Version (4.5.x)
  if command -v omarchy >/dev/null 2>&1 && command -v omarchy-shell >/dev/null 2>&1 && [[ -f /usr/share/omarchy/shell/shell.qml ]]; then
    local omarchy_ver=""
    omarchy_ver="$(omarchy version 2>/dev/null | head -n1 | tr -d '[:space:]' || true)"
    if [[ "$omarchy_ver" =~ ^4\.5\. ]]; then
      pass "Omarchy version: $omarchy_ver"
    else
      fail "Omarchy version mismatch: expected 4.5.x, found '${omarchy_ver:-unknown}'"
    fi
  else
    fail "Omarchy installation missing: requires 'omarchy', 'omarchy-shell', and /usr/share/omarchy/shell/shell.qml"
  fi

  # 3. Hyprland Version (0.56.x), Active Session & Lua Config
  if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    local hypr_ver=""
    hypr_ver="$(hyprctl version -j 2>/dev/null | jq -r '.version // empty' || true)"
    if [[ -z "$hypr_ver" ]]; then
      hypr_ver="$(hyprctl version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || true)"
    fi
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && [[ "$hypr_ver" =~ ^0\.56\. ]]; then
      pass "Hyprland active session: $hypr_ver"
    else
      fail "Hyprland mismatch: expected active Hyprland 0.56.x session, found '${hypr_ver:-inactive}'"
    fi
  else
    fail "Missing 'hyprctl' or 'jq'"
  fi

  if [[ -f "$HOME/.config/hypr/hyprland.lua" ]] && grep -q 'hypr\.looknfeel' "$HOME/.config/hypr/hyprland.lua"; then
    pass "Hyprland Lua entrypoint: ~/.config/hypr/hyprland.lua loads hypr.looknfeel"
  else
    fail "Hyprland config mismatch: ~/.config/hypr/hyprland.lua must exist and require(\"hypr.looknfeel\")"
  fi

  # 4. Internal Display (eDP-1 1920x1080)
  if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    local edp_info=""
    edp_info="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.name == "eDP-1") | "\(.width)x\(.height)"' || true)"
    if [[ "$edp_info" == "1920x1080" ]]; then
      pass "Display output: eDP-1 (1920x1080)"
    else
      fail "Display mismatch: expected eDP-1 at 1920x1080, found '${edp_info:-missing}'"
    fi
  fi

  # 5. Required CLI Tools
  local missing_cmds=()
  for cmd in wpctl brightnessctl powerprofilesctl supergfxctl python3; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
      missing_cmds+=("$cmd")
    fi
  done
  if [[ ${#missing_cmds[@]} -eq 0 ]]; then
    pass "Required utilities: wpctl, brightnessctl, powerprofilesctl, supergfxctl, python3"
  else
    fail "Missing required utilities: ${missing_cmds[*]}"
  fi

  # 6. ASUS Hardware Kernel Interfaces (Fan Curve & Keyboard Backlight)
  local has_asus_hwmon=false has_custom_curve=false
  for h in /sys/class/hwmon/hwmon*; do
    [[ -r "$h/name" ]] || continue
    case "$(cat "$h/name" 2>/dev/null)" in
      asus) has_asus_hwmon=true ;;
      asus_custom_fan_curve) has_custom_curve=true ;;
    esac
  done
  if [[ "$has_asus_hwmon" == true && "$has_custom_curve" == true ]]; then
    pass "Kernel fan interfaces: asus + asus_custom_fan_curve hwmon present"
  else
    fail "Kernel fan interface missing: expected hwmon 'asus' and 'asus_custom_fan_curve'"
  fi

  if [[ -d /sys/class/leds/asus::kbd_backlight ]]; then
    pass "Keyboard backlight sysfs: /sys/class/leds/asus::kbd_backlight"
  else
    fail "Keyboard backlight sysfs missing: expected /sys/class/leds/asus::kbd_backlight"
  fi

  # 7. PipeWire ALC256 Sink Check (when --with-audio / --all)
  if [[ "$WITH_AUDIO" == true ]]; then
    if command -v pactl >/dev/null 2>&1 && pactl list sinks short 2>/dev/null | grep -q 'alsa_output\.pci-0000_05_00\.6\.analog-stereo'; then
      pass "Audio hardware sink: alsa_output.pci-0000_05_00.6.analog-stereo (Realtek ALC256)"
    else
      fail "Audio sink mismatch: expected PipeWire sink 'alsa_output.pci-0000_05_00.6.analog-stereo'"
    fi
  fi
}

print_assumptions_summary() {
  echo ""
  echo "Required System & Hardware Assumptions:"
  echo "  - Laptop:    ASUSTeK ASUS TUF Gaming A15 (FA506NCG)"
  echo "  - OS/Shell:  Omarchy 4.5.x with /usr/share/omarchy/shell/shell.qml"
  echo "  - WM/Config: Active Hyprland 0.56.x session + ~/.config/hypr/hyprland.lua requiring hypr.looknfeel"
  echo "  - Display:   eDP-1 at 1920x1080 (60Hz/144Hz)"
  echo "  - Hardware:  hwmon 'asus' + 'asus_custom_fan_curve', /sys/class/leds/asus::kbd_backlight"
  echo "  - Commands:  omarchy, omarchy-shell, hyprctl, jq, wpctl, brightnessctl, powerprofilesctl, supergfxctl, python3"
  if [[ "$WITH_AUDIO" == true ]]; then
    echo "  - Audio:     PipeWire sink 'alsa_output.pci-0000_05_00.6.analog-stereo' (Realtek ALC256)"
  fi
}

echo "Checking system assumptions..."
check_assumptions

for p in "${PASSES[@]}"; do
  echo "  [PASS] $p"
done

if [[ ${#FAILURES[@]} -gt 0 ]]; then
  echo ""
  for f in "${FAILURES[@]}"; do
    echo "  [FAIL] $f" >&2
  done
  print_assumptions_summary
  echo ""
  echo "Installation aborted: one or more required assumptions did not match. No files were modified." >&2
  exit 1
fi

if [[ "$CHECK_ONLY" == true ]]; then
  echo ""
  echo "All assumptions matched. Ready to install."
  exit 0
fi

backup_if_exists() {
  local target="$1"
  if [[ -f "$target" ]]; then
    cp "$target" "${target}.bak.${TS}"
    echo "Backed up $target -> ${target}.bak.${TS}"
  fi
}

echo ""
echo "All assumptions matched. Installing..."

mkdir -p "$HOME/.config/omarchy/plugins" "$HOME/.config/hypr" "$HOME/.config/kitty" "$HOME/.local/bin"

backup_if_exists "$HOME/.config/omarchy/shell.json"
backup_if_exists "$HOME/.config/omarchy/shell.toml"
backup_if_exists "$HOME/.config/hypr/looknfeel.lua"
backup_if_exists "$HOME/.config/kitty/kitty.conf"

cp "$REPO_DIR/omarchy/shell.json" "$HOME/.config/omarchy/shell.json"
cp "$REPO_DIR/omarchy/shell.toml" "$HOME/.config/omarchy/shell.toml"
cp "$REPO_DIR/hypr/looknfeel.lua" "$HOME/.config/hypr/looknfeel.lua"
cp "$REPO_DIR/kitty/kitty.conf" "$HOME/.config/kitty/kitty.conf"

for plugin_dir in "$REPO_DIR"/omarchy/plugins/*/; do
  plugin_name="$(basename "$plugin_dir")"
  rm -rf "$HOME/.config/omarchy/plugins/$plugin_name"
  cp -r "$plugin_dir" "$HOME/.config/omarchy/plugins/$plugin_name"
done

for script in waybar-refresh-rate omarchy-fan-control asus-fan-hardware-helper omarchy-gpu-toggle gpu-toggle omarchy-keyboard-backlight omarchy-window-opacity screen-time; do
  install -m 0755 "$REPO_DIR/bin/$script" "$HOME/.local/bin/$script"
done

mkdir -p "$HOME/.config/systemd/user"
cp "$REPO_DIR/systemd/user/screen-time.service" "$HOME/.config/systemd/user/"
systemctl --user daemon-reload || true
systemctl --user enable --now screen-time.service || true

if [[ -e /dev/dri/amd-igpu ]]; then
  mkdir -p "$HOME/.config/uwsm"
  backup_if_exists "$HOME/.config/uwsm/env-hyprland"
  cp "$REPO_DIR/uwsm/env-hyprland" "$HOME/.config/uwsm/env-hyprland"
else
  echo "Skipping ~/.config/uwsm/env-hyprland: /dev/dri/amd-igpu not found. Install udev/61-amd-igpu.rules first to enable live dGPU power-off." >&2
fi

if [[ "$WITH_AUDIO" == true ]]; then
  mkdir -p "$HOME/.config/pipewire/omarchy-speaker-tuning.conf.d" "$HOME/.config/systemd/user"
  cp "$REPO_DIR/pipewire/omarchy-speaker-tuning.conf" "$HOME/.config/pipewire/"
  cp "$REPO_DIR/pipewire/omarchy-speaker-tuning.conf.d/"*.conf "$HOME/.config/pipewire/omarchy-speaker-tuning.conf.d/"
  cp "$REPO_DIR/systemd/user/omarchy-speaker-tuning.service" "$HOME/.config/systemd/user/"
  systemctl --user daemon-reload || true
  systemctl --user enable --now omarchy-speaker-tuning.service || true
  echo "Enabled PipeWire speaker tuning service"
fi

if [[ "$FIX_FILES" == true ]]; then
  bash "$REPO_DIR/scripts/fix-nautilus-remove-gdrive.sh"
fi

if [[ "$CLEANUP" == true ]]; then
  bash "$REPO_DIR/scripts/cleanup-unused-waybar-plugins.sh"
fi

hyprctl reload
omarchy restart shell
omarchy restart terminal || true

echo "Done! Configuration installed and active."
