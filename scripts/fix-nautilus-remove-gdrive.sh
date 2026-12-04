#!/usr/bin/env bash
set -euo pipefail

# Removes rclone Google Drive mount/config and fixes slow Nautilus (Files) startup
# caused by FUSE mount timeouts and a conflicting custom nautilus.service unit.

DRY_RUN=false
TS="$(date +%s)"

for arg in "$@"; do
  case "$arg" in
    --dry-run|-n) DRY_RUN=true ;;
    -h|--help)
      echo "Usage: $0 [--dry-run]"
      echo "  --dry-run, -n   Show what would be changed without modifying the system"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

log() { echo "[fix-files] $*"; }

run_cmd() {
  if [[ "$DRY_RUN" == true ]]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

RCLONE_UNIT="$HOME/.config/systemd/user/rclone-gdrive.service"
NAUTILUS_UNIT="$HOME/.config/systemd/user/nautilus.service"
GDRIVE_DIR="$HOME/GoogleDrive"
RCLONE_BIN="$HOME/.local/bin/rclone"
RCLONE_CONF_DIR="$HOME/.config/rclone"
RCLONE_CACHE_DIR="$HOME/.cache/rclone"
BOOKMARKS_FILE="$HOME/.config/gtk-3.0/bookmarks"

SYSTEMD_CHANGED=false

# 1. Stop, disable, and remove rclone-gdrive.service
if systemctl --user list-unit-files rclone-gdrive.service >/dev/null 2>&1 && \
   systemctl --user list-unit-files rclone-gdrive.service | grep -q 'rclone-gdrive\.service'; then
  log "Stopping and disabling rclone-gdrive.service"
  run_cmd systemctl --user disable --now rclone-gdrive.service || true
  SYSTEMD_CHANGED=true
fi

if [[ -f "$RCLONE_UNIT" ]]; then
  log "Removing $RCLONE_UNIT"
  run_cmd rm -f "$RCLONE_UNIT"
  SYSTEMD_CHANGED=true
fi

# 2. Unmount and safely remove ~/GoogleDrive (only if empty)
if mountpoint -q "$GDRIVE_DIR" 2>/dev/null; then
  log "Unmounting $GDRIVE_DIR"
  if command -v fusermount3 >/dev/null 2>&1; then
    run_cmd fusermount3 -u "$GDRIVE_DIR"
  else
    run_cmd umount "$GDRIVE_DIR"
  fi
fi

if [[ -d "$GDRIVE_DIR" ]]; then
  if [[ "$DRY_RUN" == true ]]; then
    log "[dry-run] Would remove $GDRIVE_DIR if empty after unmount"
  elif [[ -z "$(ls -A "$GDRIVE_DIR")" ]]; then
    log "Removing empty mount directory $GDRIVE_DIR"
    rmdir "$GDRIVE_DIR"
  else
    log "WARNING: $GDRIVE_DIR is not empty; skipping directory removal to protect local files." >&2
  fi
fi

# 3. Remove rclone binary, configuration, and cache
for target in "$RCLONE_BIN" "$RCLONE_CONF_DIR" "$RCLONE_CACHE_DIR"; do
  if [[ -e "$target" || -L "$target" ]]; then
    log "Removing $target"
    run_cmd rm -rf "$target"
  fi
done

# 4. Remove GoogleDrive bookmark from GTK bookmarks
if [[ -f "$BOOKMARKS_FILE" ]] && grep -qE '^file://.*/GoogleDrive([[:space:]]|$)' "$BOOKMARKS_FILE"; then
  log "Removing GoogleDrive entry from $BOOKMARKS_FILE"
  if [[ "$DRY_RUN" == true ]]; then
    echo "[dry-run] Would back up $BOOKMARKS_FILE and strip GoogleDrive lines"
  else
    cp "$BOOKMARKS_FILE" "${BOOKMARKS_FILE}.bak.${TS}"
    tmp_file="$(mktemp)"
    grep -vE '^file://.*/GoogleDrive([[:space:]]|$)' "$BOOKMARKS_FILE" > "$tmp_file" || true
    mv "$tmp_file" "$BOOKMARKS_FILE"
  fi
fi

# 5. Remove conflicting custom nautilus.service (Nautilus uses D-Bus activation)
if systemctl --user list-unit-files nautilus.service >/dev/null 2>&1 && \
   systemctl --user list-unit-files nautilus.service | grep -q '^nautilus\.service'; then
  log "Disabling conflicting custom nautilus.service"
  run_cmd systemctl --user disable nautilus.service || true
  SYSTEMD_CHANGED=true
fi

if [[ -f "$NAUTILUS_UNIT" ]]; then
  log "Removing $NAUTILUS_UNIT"
  run_cmd rm -f "$NAUTILUS_UNIT"
  SYSTEMD_CHANGED=true
fi

if [[ "$SYSTEMD_CHANGED" == true ]]; then
  log "Reloading user systemd daemon"
  run_cmd systemctl --user daemon-reload
fi

log "Done. Rclone/Google Drive removed and Nautilus startup conflicts cleared."
