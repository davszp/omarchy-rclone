#!/usr/bin/env bash
# Helpers run from the watched plugin directory must not write __pycache__.
set -uo pipefail

PLUGIN_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/plugin/test/fixtures" "$WORK/home/.config/rclone"
cp "$PLUGIN_DIR/status.py" "$PLUGIN_DIR/rcclient.py" "$PLUGIN_DIR/rclone-config" "$WORK/plugin/"
cp "$PLUGIN_DIR/test/fixtures/onedrive-like.json" "$WORK/plugin/test/fixtures/"
printf 'RCLONE_RC_ADDR=unix://%s/missing.sock\n' "$WORK" > "$WORK/home/.config/rclone/rcd.env"

(
  cd "$WORK/plugin" || exit 1
  HOME="$WORK/home" python3 status.py 1 >/dev/null
  HOME="$WORK/home" python3 rclone-config start fixture __fixture__ >/dev/null
)

if [ -e "$WORK/plugin/__pycache__" ]; then
  echo "helpers wrote __pycache__ into the watched plugin directory"
  exit 1
fi

echo "helpers left the watched plugin directory unchanged"
