# qyvernOS

A custom GUI Linux distribution with a non-traditional desktop, built on Ubuntu 24.04.

**Codename:** Obsidian Ember
**Aesthetic:** dark obsidian base, dragon-fire amber accents, frosted-glass blur, animated tiling.

## Stack

| Layer | Choice |
|---|---|
| Base | Ubuntu 24.04 LTS (noble), amd64 |
| Display server | Wayland |
| Compositor | Hyprland (dynamic tiling + animations) |
| Bar | Waybar |
| Launcher | Wofi |
| Terminal | Kitty |
| Login | SDDM (custom theme, Phase 4) |
| Build tool | `live-build` |

## Build host

WSL2 Ubuntu 24.04 on Windows 11 with KVM (`/dev/kvm` present).
The build cannot run on `/mnt/c` — `scripts/build.sh` mirrors `config/` into `~/qyvernos-build` inside the WSL2 filesystem and builds there.

## Quickstart

```bash
# One-time host setup (installs live-build, QEMU, etc.)
sudo bash scripts/setup.sh

# Build the ISO (15–40 min on first run; produces out/qyvernos-*.iso)
bash scripts/build.sh

# Boot the ISO in QEMU/KVM (uses WSLg for display)
bash scripts/run-qemu.sh
```

## Layout

```
qyvernOS/
├── scripts/
│   ├── setup.sh         one-time apt install
│   ├── build.sh         run a build
│   └── run-qemu.sh      boot the latest ISO
├── config/              live-build config (mirrored into build dir)
│   ├── package-lists/   .list.chroot package selections
│   ├── hooks/normal/    .hook.chroot scripts run inside the chroot
│   └── includes.chroot/ files copied into the rootfs
├── branding/            wallpapers, logos, theme sources (Phase 4)
└── out/                 produced ISOs (gitignored)
```

## Phases

- [x] Phase 1 — bootstrap build env + project skeleton
- [ ] Phase 2 — minimal bootable Ubuntu 24.04 live ISO
- [ ] Phase 3 — Hyprland desktop stack
- [ ] Phase 4 — Obsidian Ember branding/theme
- [ ] Phase 5 — Calamares installer for disk installs
