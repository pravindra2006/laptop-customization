#!/usr/bin/env bash
set -euo pipefail

# Removes unused legacy Waybar configs/scripts, replaced Omarchy shell plugins,
# unused splash files, and unused background user systemd services.
# Preserves active scripts (including waybar-refresh-rate) and user projects.

DRY_RUN=false

for arg in "$@"; do
  case "$arg" in
    --dry-run|-n) DRY_RUN=true ;;
    -h|--help)
      echo "Usage: $0 [--dry-run]"
      echo "  --dry-run, -n   Show what would be removed without modifying the system"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

log() { echo "[cleanup] $*"; }

run_cmd() {
  if [[ "$DRY_RUN" == true ]]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

SYSTEMD_CHANGED=false

# 1. Disable, stop, and remove unused user systemd services & daemons
UNUSED_SERVICES=(
  omarchy-network-traffic.service
  omarchy-wallpaper-sync.service
  productivity-os.service
)

for svc in "${UNUSED_SERVICES[@]}"; do
  unit_file="$HOME/.config/systemd/user/$svc"
  if systemctl --user list-unit-files "$svc" >/dev/null 2>&1 && \
     systemctl --user list-unit-files "$svc" | grep -q "${svc//./\\.}"; then
    log "Disabling and stopping $svc"
    run_cmd systemctl --user disable --now "$svc" || true
    SYSTEMD_CHANGED=true
  fi
  if [[ -f "$unit_file" || -L "$unit_file" ]]; then
    log "Removing $unit_file"
    run_cmd rm -f "$unit_file"
    SYSTEMD_CHANGED=true
  fi
done

if [[ "$SYSTEMD_CHANGED" == true ]]; then
  log "Reloading user systemd daemon"
  run_cmd systemctl --user daemon-reload
fi

# 2. Remove unused legacy Waybar configs, scripts, splash, and daemon artifacts
TARGETS=(
  "$HOME/.config/waybar"
  "$HOME/.config/omarchy/splash"
  "$HOME/.local/bin/waybar-fan-control"
  "$HOME/.local/bin/waybar-gpu-mode"
  "$HOME/.local/bin/omarchy-welcome-splash"
  "$HOME/.local/bin/omarchy-network-traffic"
  "$HOME/.local/bin/omarchy-wallpaper-sync"
  "$HOME/.local/state/omarchy/network-traffic.json"
  "$HOME/.local/state/omarchy/network-traffic.pid"
)

for target in "${TARGETS[@]}"; do
  if [[ -e "$target" || -L "$target" ]]; then
    log "Removing $target"
    run_cmd rm -rf "$target"
  fi
done

shopt -s nullglob
for wb_bak in "$HOME"/.config/waybar.bak.*; do
  log "Removing $wb_bak"
  run_cmd rm -rf "$wb_bak"
done
shopt -u nullglob

# 3. Remove unused Omarchy shell plugins and plugin backup clutter
PLUGINS_DIR="$HOME/.config/omarchy/plugins"
UNUSED_PLUGINS=(
  pravindra.bar
  pravindra.cpu
  pravindra.fan-control
  pravindra.gpu-toggle
  pravindra.keyboard-backlight
  pravindra.lock
  pravindra.memory
  pravindra.menu
  pravindra.network-speed
  pravindra.power-menu
  pravindra.temperature
  .legacy_backups
)

for plugin in "${UNUSED_PLUGINS[@]}"; do
  p_path="$PLUGINS_DIR/$plugin"
  if [[ -e "$p_path" || -L "$p_path" ]]; then
    log "Removing unused plugin $p_path"
    run_cmd rm -rf "$p_path"
  fi
done

shopt -s nullglob
for p_bak in "$PLUGINS_DIR"/.pravindra.menu.bak.*; do
  log "Removing $p_bak"
  run_cmd rm -rf "$p_bak"
done
shopt -u nullglob

if [[ -d "$PLUGINS_DIR" ]]; then
  while IFS= read -r -d '' bak_file; do
    log "Removing plugin backup $bak_file"
    run_cmd rm -f "$bak_file"
  done < <(find "$PLUGINS_DIR" -name '*.bak.*' -print0 2>/dev/null)
fi

log "Done. Unused Waybar configs, legacy plugins, and inactive daemons cleaned up."
