#!/usr/bin/env bash
# qyvernOS — build the live ISO
# Run from WSL2: bash scripts/build.sh
set -euo pipefail

# Project root on Windows side (where this script lives)
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

# live-build cannot run on /mnt/c (no proper unix perms / chroot issues),
# so we mirror config into the WSL2 filesystem and build there.
BUILD_DIR="${BUILD_DIR:-$HOME/qyvernos-build}"

VERSION="${QYVERNOS_VERSION:-0.1.0-alpha}"
ISO_NAME="qyvernos-${VERSION}-amd64.iso"

echo "[qyvernOS] Project:  $PROJECT_DIR"
echo "[qyvernOS] Build at: $BUILD_DIR"
echo "[qyvernOS] Version:  $VERSION"

mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"

# Clean any prior build artifacts but keep cache for speed
if [[ -d config ]]; then
  echo "[qyvernOS] Cleaning previous build..."
  sudo lb clean --purge || true
fi

# Initialize live-build config for Ubuntu 24.04 noble (amd64)
echo "[qyvernOS] Configuring live-build..."
lb config \
  --mode ubuntu \
  --distribution noble \
  --architecture amd64 \
  --binary-images iso-hybrid \
  --archive-areas "main restricted universe multiverse" \
  --apt-indices false \
  --apt-recommends true \
  --memtest none \
  --bootloader syslinux \
  --iso-application "qyvernOS" \
  --iso-publisher "qyvernOS Project" \
  --iso-volume "qyvernOS ${VERSION}"

# Mirror our config tree (package-lists, hooks, includes) into the build dir
echo "[qyvernOS] Syncing config from project..."
rsync -a --delete "$PROJECT_DIR/config/" "$BUILD_DIR/config/"

# Make any hook scripts executable
find "$BUILD_DIR/config/hooks" -type f -name "*.chroot" -exec chmod +x {} \; 2>/dev/null || true

# Build (needs root for chroot, mount, squashfs)
echo "[qyvernOS] Starting build (this takes 15–40 min on first run)..."
sudo lb build 2>&1 | tee "$BUILD_DIR/build.log"

# Locate the produced ISO and copy it to project /out
PRODUCED_ISO="$(ls -1 "$BUILD_DIR"/*.iso 2>/dev/null | head -n1 || true)"
if [[ -z "$PRODUCED_ISO" ]]; then
  echo "[qyvernOS] ERROR: no ISO produced. Check $BUILD_DIR/build.log"
  exit 1
fi

mkdir -p "$PROJECT_DIR/out"
cp -v "$PRODUCED_ISO" "$PROJECT_DIR/out/$ISO_NAME"
echo
echo "[qyvernOS] Build complete:"
echo "  $PROJECT_DIR/out/$ISO_NAME"
echo
echo "Boot it: bash scripts/run-qemu.sh"
