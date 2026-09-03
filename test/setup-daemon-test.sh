#!/usr/bin/env bash
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK/bin" "$WORK/home" "$WORK/runtime"

printf '#!/bin/bash\nexit 0\n' > "$WORK/bin/rclone"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "$SYSTEMCTL_LOG"\n' > "$WORK/bin/systemctl"
chmod +x "$WORK/bin/rclone" "$WORK/bin/systemctl"

HOME="$WORK/home" \
XDG_RUNTIME_DIR="$WORK/runtime" \
SYSTEMCTL_LOG="$WORK/systemctl.log" \
PATH="$WORK/bin:$PATH" \
  bash "$PLUGIN_DIR/setup-daemon.sh" >/dev/null

UNIT="$WORK/home/.config/systemd/user/rclone-rcd.service"
grep -qx 'SuccessExitStatus=143' "$UNIT"
grep -qx 'Restart=on-failure' "$UNIT"
grep -qx -- '--user daemon-reload' "$WORK/systemctl.log"
grep -qx -- '--user enable --now rclone-rcd.service' "$WORK/systemctl.log"

echo "setup writes a clean-stop-aware rclone service"
