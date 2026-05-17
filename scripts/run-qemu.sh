#!/usr/bin/env bash
# qyvernOS — boot the produced ISO in QEMU/KVM
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ISO="${1:-$(ls -1t "$PROJECT_DIR/out"/qyvernos-*.iso 2>/dev/null | head -n1 || true)}"

if [[ -z "${ISO:-}" || ! -f "$ISO" ]]; then
  echo "No ISO found. Build one first: bash scripts/build.sh"
  exit 1
fi

echo "[qyvernOS] Booting $ISO in QEMU (UEFI + KVM)..."
# WSLg gives us a display server, so QEMU can open a GTK window on Windows.
exec qemu-system-x86_64 \
  -enable-kvm \
  -cpu host \
  -smp 4 \
  -m 4096 \
  -machine q35 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE.fd \
  -device virtio-vga-gl \
  -display gtk,gl=on \
  -device intel-hda -device hda-duplex \
  -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
  -boot d \
  -cdrom "$ISO"
