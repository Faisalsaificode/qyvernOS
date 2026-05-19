#!/usr/bin/env bash
# qyvernOS — build the live ISO from scratch (no live-build).
#
# Pipeline: debootstrap → configure chroot → install packages → run hooks →
#           mksquashfs → assemble ISO tree → grub-mkrescue (hybrid BIOS+UEFI).
#
# Idempotent: re-running reuses an existing chroot. Force a fresh start with:
#   FRESH=1 bash scripts/build.sh

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$HOME/qyvernos-build}"
CHROOT="$BUILD_DIR/chroot"
ISO_TREE="$BUILD_DIR/iso"

VERSION="${QYVERNOS_VERSION:-0.1.0-alpha}"
DIST="noble"
ARCH="amd64"
MIRROR="http://archive.ubuntu.com/ubuntu/"
SECMIRROR="http://security.ubuntu.com/ubuntu/"
ISO_NAME="qyvernos-${VERSION}-${ARCH}.iso"
OUT_ISO="$PROJECT_DIR/out/$ISO_NAME"

# ---------------------------------------------------------------------------
echo "[qyvernOS] Project:   $PROJECT_DIR"
echo "[qyvernOS] Build at:  $BUILD_DIR"
echo "[qyvernOS] Version:   $VERSION ($DIST/$ARCH)"
echo "[qyvernOS] Output:    $OUT_ISO"

mkdir -p "$BUILD_DIR" "$PROJECT_DIR/out"

# Force a clean rebuild if requested
if [[ "${FRESH:-0}" == "1" ]]; then
  echo "[qyvernOS] FRESH=1 — removing $BUILD_DIR"
  sudo rm -rf "$BUILD_DIR"
  mkdir -p "$BUILD_DIR"
fi

# ---------------------------------------------------------------------------
# Trap: always unmount the chroot bind-mounts on exit.
unmount_chroot() {
  for m in dev/pts dev sys proc; do
    if mountpoint -q "$CHROOT/$m" 2>/dev/null; then
      sudo umount -lf "$CHROOT/$m" || true
    fi
  done
}
trap unmount_chroot EXIT

# ---------------------------------------------------------------------------
# Stage 1 — debootstrap the base Ubuntu rootfs.
if [[ -e "$CHROOT/etc/lsb-release" ]]; then
  echo "[qyvernOS] [1/8] chroot exists — skipping debootstrap"
else
  echo "[qyvernOS] [1/8] debootstrap $DIST → $CHROOT (5–10 min)"
  sudo debootstrap --arch="$ARCH" --variant=minbase "$DIST" "$CHROOT" "$MIRROR"
fi

# ---------------------------------------------------------------------------
# Stage 2 — configure apt sources + dns inside the chroot.
echo "[qyvernOS] [2/8] configuring chroot apt sources + dns"
sudo cp /etc/resolv.conf "$CHROOT/etc/resolv.conf"
sudo tee "$CHROOT/etc/apt/sources.list" >/dev/null <<EOF
deb $MIRROR $DIST main restricted universe multiverse
deb $MIRROR ${DIST}-updates main restricted universe multiverse
deb $MIRROR ${DIST}-backports main restricted universe multiverse
deb $SECMIRROR ${DIST}-security main restricted universe multiverse
EOF

# Don't start services / trigger initramfs rebuilds during chroot install
sudo tee "$CHROOT/usr/sbin/policy-rc.d" >/dev/null <<'EOF'
#!/bin/sh
exit 101
EOF
sudo chmod +x "$CHROOT/usr/sbin/policy-rc.d"

# ---------------------------------------------------------------------------
# Stage 3 — bind-mount kernel filesystems for chroot operations.
echo "[qyvernOS] [3/8] bind-mounting /proc /sys /dev into chroot"
sudo mkdir -p "$CHROOT/proc" "$CHROOT/sys" "$CHROOT/dev" "$CHROOT/dev/pts"
mountpoint -q "$CHROOT/proc"     || sudo mount --bind /proc     "$CHROOT/proc"
mountpoint -q "$CHROOT/sys"      || sudo mount --bind /sys      "$CHROOT/sys"
mountpoint -q "$CHROOT/dev"      || sudo mount --bind /dev      "$CHROOT/dev"
mountpoint -q "$CHROOT/dev/pts"  || sudo mount --bind /dev/pts  "$CHROOT/dev/pts"

# ---------------------------------------------------------------------------
# Stage 4 — install all packages (kernel, casper, our list).
echo "[qyvernOS] [4/8] installing packages in chroot"

# Collect package names from every config/package-lists/*.list.chroot
PKG_LIST="$(
  for f in "$PROJECT_DIR/config/package-lists/"*.list.chroot; do
    [[ -f "$f" ]] || continue
    grep -vE '^[[:space:]]*(#|$)' "$f" || true
  done | sort -u | tr '\n' ' '
)"

# Core packages we always need for a bootable live ISO
CORE_PKGS="linux-image-generic linux-headers-generic \
casper \
ubuntu-standard \
grub-pc-bin grub-efi-amd64-signed shim-signed grub2-common \
plymouth plymouth-themes \
systemd-sysv"

sudo chroot "$CHROOT" /bin/bash -e <<CHROOT_EOF
export DEBIAN_FRONTEND=noninteractive
export LANG=C.UTF-8
apt-get update
apt-get install -y --no-install-recommends $CORE_PKGS
# User-defined packages (may be empty)
if [ -n "$(echo "$PKG_LIST" | tr -d ' ')" ]; then
  apt-get install -y --no-install-recommends $PKG_LIST
fi
CHROOT_EOF

# ---------------------------------------------------------------------------
# Stage 5 — copy includes.chroot into the rootfs, run chroot hooks.
echo "[qyvernOS] [5/8] applying includes.chroot + hooks"

if [[ -d "$PROJECT_DIR/config/includes.chroot" ]]; then
  sudo rsync -a "$PROJECT_DIR/config/includes.chroot/" "$CHROOT/"
fi

if [[ -d "$PROJECT_DIR/config/hooks/normal" ]]; then
  shopt -s nullglob
  for hook in "$PROJECT_DIR/config/hooks/normal/"*.hook.chroot; do
    echo "[qyvernOS]   running hook: $(basename "$hook")"
    sudo install -m 0755 "$hook" "$CHROOT/tmp/qyvernos-hook.sh"
    sudo chroot "$CHROOT" /bin/bash /tmp/qyvernos-hook.sh
    sudo rm -f "$CHROOT/tmp/qyvernos-hook.sh"
  done
  shopt -u nullglob
fi

# ---------------------------------------------------------------------------
# Stage 6 — clean up the chroot before squashing.
echo "[qyvernOS] [6/8] cleaning chroot"
sudo chroot "$CHROOT" /bin/bash -e <<'CHROOT_EOF'
apt-get -y autoremove
apt-get -y clean
rm -rf /var/lib/apt/lists/*
rm -rf /var/cache/apt/archives/*.deb
rm -f  /var/lib/dbus/machine-id
rm -f  /etc/machine-id
truncate -s 0 /etc/resolv.conf
CHROOT_EOF
sudo rm -f "$CHROOT/usr/sbin/policy-rc.d"

# Unmount before squash so /proc /sys etc aren't included
unmount_chroot

# ---------------------------------------------------------------------------
# Stage 7 — assemble the ISO tree (kernel, initrd, squashfs, grub.cfg).
echo "[qyvernOS] [7/8] assembling ISO tree"
sudo rm -rf "$ISO_TREE"
mkdir -p "$ISO_TREE/casper" "$ISO_TREE/boot/grub"

# Kernel + initrd
KVER="$(sudo ls "$CHROOT/boot/" | grep -oP 'vmlinuz-\K[0-9].*' | head -n1)"
if [[ -z "$KVER" ]]; then
  echo "[qyvernOS] ERROR: no kernel installed in $CHROOT/boot/"
  sudo ls "$CHROOT/boot/" || true
  exit 1
fi
echo "[qyvernOS]   kernel: $KVER"
sudo cp "$CHROOT/boot/vmlinuz-$KVER"   "$ISO_TREE/casper/vmlinuz"
sudo cp "$CHROOT/boot/initrd.img-$KVER" "$ISO_TREE/casper/initrd"
sudo chown "$USER:$USER" "$ISO_TREE/casper/vmlinuz" "$ISO_TREE/casper/initrd"

# Manifest
sudo chroot "$CHROOT" dpkg-query -W --showformat='${Package} ${Version}\n' \
  | sudo tee "$ISO_TREE/casper/filesystem.manifest" >/dev/null

# Squash the rootfs (this is the slow step — ~3–5 min, ~1 GB out)
echo "[qyvernOS]   mksquashfs (this is the slow step)"
sudo mksquashfs "$CHROOT" "$ISO_TREE/casper/filesystem.squashfs" \
  -noappend -comp xz -no-recovery -e boot \
  -wildcards -e "proc/*" "sys/*" "dev/*" "run/*" "tmp/*"

# Filesystem size hint for casper
sudo du -sx --block-size=1 "$CHROOT" | cut -f1 \
  | sudo tee "$ISO_TREE/casper/filesystem.size" >/dev/null

# GRUB config (single source, used for both BIOS and UEFI by grub-mkrescue)
cat > "$ISO_TREE/boot/grub/grub.cfg" <<GRUBEOF
search --set=root --file /casper/filesystem.squashfs

insmod all_video
insmod gfxterm
terminal_output gfxterm

set default=0
set timeout=5

menuentry "Try qyvernOS ${VERSION} (live)" {
    linux /casper/vmlinuz boot=casper quiet splash ---
    initrd /casper/initrd
}
menuentry "qyvernOS ${VERSION} (safe graphics)" {
    linux /casper/vmlinuz boot=casper xforcevesa nomodeset noapic ---
    initrd /casper/initrd
}
menuentry "Check disc for defects" {
    linux /casper/vmlinuz boot=casper integrity-check quiet splash ---
    initrd /casper/initrd
}
GRUBEOF

# ---------------------------------------------------------------------------
# Stage 8 — build the bootable hybrid (BIOS + UEFI) ISO.
echo "[qyvernOS] [8/8] grub-mkrescue → $OUT_ISO"
sudo chown -R "$USER:$USER" "$ISO_TREE/boot" "$ISO_TREE/casper/filesystem.manifest" "$ISO_TREE/casper/filesystem.size" 2>/dev/null || true

grub-mkrescue \
  --product-name="qyvernOS" \
  --product-version="$VERSION" \
  -o "$OUT_ISO" "$ISO_TREE" \
  -- -volid "QYVERNOS_${VERSION//./_}"

echo
echo "[qyvernOS] ============================================"
echo "[qyvernOS] Build complete:"
ls -lh "$OUT_ISO"
echo "[qyvernOS] ============================================"
echo "Boot it:  bash scripts/run-qemu.sh"
