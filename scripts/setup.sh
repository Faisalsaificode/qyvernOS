#!/usr/bin/env bash
# qyvernOS — one-time host setup for WSL2 Ubuntu 24.04
# Run this ONCE with: sudo bash scripts/setup.sh
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run as root: sudo bash $0"
  exit 1
fi

echo "[qyvernOS] Updating apt..."
apt-get update

echo "[qyvernOS] Installing live-build toolchain + QEMU/KVM..."
DEBIAN_FRONTEND=noninteractive apt-get install -y \
  live-build \
  debootstrap \
  squashfs-tools \
  xorriso \
  isolinux \
  syslinux-common \
  syslinux-utils \
  grub-pc-bin \
  grub-efi-amd64-bin \
  mtools \
  dosfstools \
  ca-certificates \
  curl \
  rsync \
  git \
  qemu-system-x86 \
  qemu-utils \
  ovmf

# Add the invoking user to kvm group so QEMU can use /dev/kvm without root
TARGET_USER="${SUDO_USER:-$USER}"
if id "$TARGET_USER" &>/dev/null; then
  usermod -aG kvm "$TARGET_USER" || true
  echo "[qyvernOS] Added $TARGET_USER to kvm group (re-open WSL shell to take effect)."
fi

echo
echo "[qyvernOS] Setup complete."
echo "Next: bash scripts/build.sh"
