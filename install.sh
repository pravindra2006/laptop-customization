#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TS="$(date +%s)"

WITH_AUDIO=false
WITH_HARDWARE=false

for arg in "$@"; do
  case "$arg" in
    --with-audio)    WITH_AUDIO=true ;;
    --with-hardware) WITH_HARDWARE=true ;;
    --all)           WITH_AUDIO=true; WITH_HARDWARE=true ;;
    -h|--help)
      echo "Usage: ./install.sh [--with-hardware] [--with-audio] [--all]"
      echo "  (default)        Install Liquid Glass UI, Hyprland blur, bar plugins, and refresh-rate toggle"
      echo "  --with-hardware  Also install ASUS fan, GPU mode, and keyboard backlight scripts to ~/.local/bin"
      echo "  --with-audio     Also install PipeWire speaker DSP tuning and user systemd service"
      echo "  --all            Install UI + hardware scripts + PipeWire audio tuning"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

backup_if_exists() {
  local target="$1"
  if [[ -f "$target" ]]; then
    cp "$target" "${target}.bak.${TS}"
    echo "Backed up $target -> ${target}.bak.${TS}"
  fi
}

echo "Installing Omarchy Liquid Glass UI..."

mkdir -p "$HOME/.config/omarchy/plugins" "$HOME/.config/hypr" "$HOME/.local/bin"

backup_if_exists "$HOME/.config/omarchy/shell.json"
backup_if_exists "$HOME/.config/omarchy/shell.toml"
backup_if_exists "$HOME/.config/hypr/looknfeel.lua"

cp "$REPO_DIR/omarchy/shell.json" "$HOME/.config/omarchy/shell.json"
cp "$REPO_DIR/omarchy/shell.toml" "$HOME/.config/omarchy/shell.toml"
cp "$REPO_DIR/hypr/looknfeel.lua" "$HOME/.config/hypr/looknfeel.lua"

for plugin_dir in "$REPO_DIR"/omarchy/plugins/*/; do
  plugin_name="$(basename "$plugin_dir")"
  rm -rf "$HOME/.config/omarchy/plugins/$plugin_name"
  cp -r "$plugin_dir" "$HOME/.config/omarchy/plugins/$plugin_name"
done

install -m 0755 "$REPO_DIR/bin/waybar-refresh-rate" "$HOME/.local/bin/waybar-refresh-rate"

if [[ "$WITH_HARDWARE" == true ]]; then
  for script in omarchy-fan-control asus-fan-hardware-helper omarchy-gpu-toggle omarchy-keyboard-backlight; do
    install -m 0755 "$REPO_DIR/bin/$script" "$HOME/.local/bin/$script"
  done
  echo "Installed hardware helper scripts to ~/.local/bin"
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

if command -v hyprctl >/dev/null 2>&1; then
  hyprctl reload || true
fi

if command -v omarchy >/dev/null 2>&1; then
  omarchy restart shell || true
fi

echo "Done! Liquid Glass UI is active."
