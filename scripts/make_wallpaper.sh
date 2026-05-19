#!/usr/bin/env bash
# qyvernOS — install Pillow (if missing) and generate the Obsidian Ember
# wallpaper + qyvernOS logo PNG set.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

if ! python3 -c "import PIL" 2>/dev/null; then
  echo "[branding] Installing python3-pil..."
  sudo apt-get install -y python3-pil
fi

python3 "$PROJECT_DIR/scripts/_make_wallpaper.py"

echo "[branding] Done. Now rebuild: bash scripts/build.sh"
