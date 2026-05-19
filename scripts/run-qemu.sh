#!/usr/bin/env bash
# qyvernOS — boot the produced ISO in QEMU (KVM accelerated, UEFI firmware).
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ISO="${1:-$(ls -1t "$PROJECT_DIR/out"/qyvernos-*.iso 2>/dev/null | head -n1 || true)}"

if [[ -z "${ISO:-}" || ! -f "$ISO" ]]; then
  echo "No ISO found. Build one first: bash scripts/build.sh"
  exit 1
fi

# Locate OVMF firmware. Noble uses the 4M split layout; older releases used
# a single OVMF_CODE.fd. Prefer the modern split CODE+VARS layout.
OVMF_CODE=""
OVMF_VARS_SRC=""
for c in /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd; do
  [[ -f "$c" ]] && OVMF_CODE="$c" && break
done
for v in /usr/share/OVMF/OVMF_VARS_4M.fd /usr/share/OVMF/OVMF_VARS.fd; do
  [[ -f "$v" ]] && OVMF_VARS_SRC="$v" && break
done

if [[ -z "$OVMF_CODE" ]]; then
  echo "OVMF firmware not found. Install with: sudo apt-get install ovmf"
  exit 1
fi

# Give each run its own writable VARS file so EFI variables don't clobber the system copy.
RUN_DIR="${RUN_DIR:-$HOME/qyvernos-build/qemu}"
mkdir -p "$RUN_DIR"
OVMF_VARS_RW="$RUN_DIR/OVMF_VARS.fd"
if [[ -n "$OVMF_VARS_SRC" && ! -f "$OVMF_VARS_RW" ]]; then
  cp "$OVMF_VARS_SRC" "$OVMF_VARS_RW"
fi

echo "[qyvernOS] Booting $ISO"
echo "[qyvernOS]   OVMF CODE: $OVMF_CODE"
echo "[qyvernOS]   OVMF VARS: ${OVMF_VARS_RW:-<none>}"

# Sanity-check KVM access
if [[ ! -r /dev/kvm || ! -w /dev/kvm ]]; then
  echo "[qyvernOS] WARNING: /dev/kvm not accessible — re-open WSL (group 'kvm' needs to apply)."
  echo "[qyvernOS]          Falling back to TCG (much slower)."
  ACCEL_OPTS=()
else
  ACCEL_OPTS=(-enable-kvm -cpu host)
fi

QEMU_ARGS=(
  "${ACCEL_OPTS[@]}"
  -smp 4
  -m 4096
  -machine q35
  -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
)
if [[ -f "$OVMF_VARS_RW" ]]; then
  QEMU_ARGS+=(-drive "if=pflash,format=raw,file=$OVMF_VARS_RW")
fi
QEMU_ARGS+=(
  -device virtio-vga-gl
  -display gtk,gl=on
  -device intel-hda -device hda-duplex
  -netdev user,id=net0 -device virtio-net-pci,netdev=net0
  -boot d
  -cdrom "$ISO"
)

exec qemu-system-x86_64 "${QEMU_ARGS[@]}"
