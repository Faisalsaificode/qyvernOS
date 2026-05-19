#!/usr/bin/env python3
"""
qyvernOS — generate the production Obsidian Ember wallpaper + logo.

Outputs:
  config/includes.chroot/usr/share/backgrounds/qyvernos/obsidian-ember.png  (1920x1080)
  config/includes.chroot/usr/share/icons/qyvernos/qyvernos-logo.png         (512x512)
  config/includes.chroot/usr/share/icons/qyvernos/qyvernos-logo-256.png     (256x256)
  config/includes.chroot/usr/share/icons/qyvernos/qyvernos-logo-128.png     (128x128)
  config/includes.chroot/usr/share/icons/qyvernos/qyvernos-logo-64.png      (64x64)
  branding/<copies of above>
"""

import math
import os
import random
import sys

try:
    from PIL import Image, ImageDraw, ImageFilter
except ImportError:
    print("ERROR: python3-pil not installed. Run: sudo apt-get install -y python3-pil",
          file=sys.stderr)
    sys.exit(1)


W, H = 1920, 1080
OBSIDIAN_TOP = (12, 16, 24)
OBSIDIAN_BOTTOM = (3, 5, 8)
AMBER = (255, 158, 59)
AMBER_DEEP = (210, 100, 30)


def ease_in_out(t):
    return 0.5 - 0.5 * math.cos(math.pi * t)


def vertical_gradient(img):
    """Smooth eased gradient — no banding."""
    d = ImageDraw.Draw(img)
    for y in range(img.height):
        t = ease_in_out(y / (img.height - 1))
        c = tuple(int(OBSIDIAN_TOP[i] * (1 - t) + OBSIDIAN_BOTTOM[i] * t)
                  for i in range(3))
        d.line([(0, y), (img.width, y)], fill=c)


def radial_glow(size, center, max_radius, color_rgb, peak_alpha, falloff,
                blur_radius=28):
    """Soft radial glow rendered into an RGBA layer."""
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = center
    steps = 100
    for i in range(steps, 0, -1):
        r = int(max_radius * i / steps)
        t = i / steps
        a = int(peak_alpha * (t ** falloff))
        if a <= 0:
            continue
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color_rgb + (a,))
    return layer.filter(ImageFilter.GaussianBlur(radius=blur_radius))


def add_grain(img, intensity=4):
    """Add subtle pixel noise to break up gradient banding."""
    pixels = img.load()
    rnd = random.Random(7)
    for y in range(img.height):
        for x in range(0, img.width, 3):  # every 3rd pixel — cheap & invisible
            n = rnd.randint(-intensity, intensity)
            r, g, b = pixels[x, y][:3]
            pixels[x, y] = (
                max(0, min(255, r + n)),
                max(0, min(255, g + n)),
                max(0, min(255, b + n)),
            )


def make_wallpaper(out_path):
    img = Image.new("RGB", (W, H), OBSIDIAN_TOP)
    vertical_gradient(img)
    img = img.convert("RGBA")

    # Primary amber glow — off-canvas, lower-right (off-screen ember source).
    glow1 = radial_glow(
        (W, H),
        center=(int(W * 1.15), int(H * 0.95)),
        max_radius=int(min(W, H) * 1.5),
        color_rgb=AMBER, peak_alpha=110, falloff=2.6, blur_radius=40,
    )
    img = Image.alpha_composite(img, glow1)

    # Deep amber undertone, focused — adds warmth to the lower-right corner.
    glow1b = radial_glow(
        (W, H),
        center=(int(W * 0.95), int(H * 0.85)),
        max_radius=int(W * 0.45),
        color_rgb=AMBER_DEEP, peak_alpha=75, falloff=3.0, blur_radius=30,
    )
    img = Image.alpha_composite(img, glow1b)

    # Cool counter-glow at upper-left — slight amber but very dim — depth.
    glow2 = radial_glow(
        (W, H),
        center=(int(W * -0.15), int(H * 0.1)),
        max_radius=int(W * 0.65),
        color_rgb=AMBER, peak_alpha=32, falloff=3.5, blur_radius=50,
    )
    img = Image.alpha_composite(img, glow2)

    out = img.convert("RGB")
    add_grain(out, intensity=3)
    out.save(out_path, "PNG", optimize=True)
    print(f"[wallpaper] Saved {W}x{H}: {out_path}")


def make_logo(out_path, size):
    """Stylized wyvern glyph — interlocking triangles with a pointed eye.
    Drawn on transparent background, amber strokes/fills.
    """
    canvas = size * 4  # 4x supersample for crisp edges, then downscale
    img = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = canvas / 2
    s = canvas * 0.40   # glyph half-size

    # Outer hexagram-like wyvern silhouette: two triangles, slightly rotated for dynamism.
    up = [(cx, cy - s),
          (cx - s * 0.866, cy + s * 0.5),
          (cx + s * 0.866, cy + s * 0.5)]
    dn = [(cx, cy + s),
          (cx - s * 0.866, cy - s * 0.5),
          (cx + s * 0.866, cy - s * 0.5)]
    stroke = max(2, int(canvas * 0.016))
    d.polygon(up, outline=AMBER + (235,), width=stroke)
    d.polygon(dn, outline=AMBER + (235,), width=stroke)

    # Inner pointed "eye" triangle, filled — gives the wyvern its focus.
    es = s * 0.22
    eye = [(cx, cy - es * 1.2),
           (cx - es, cy + es * 0.6),
           (cx + es, cy + es * 0.6)]
    d.polygon(eye, fill=AMBER + (255,))

    # Tiny inner dot for the "pupil".
    pup = s * 0.045
    d.ellipse([cx - pup, cy + es * 0.05 - pup,
               cx + pup, cy + es * 0.05 + pup],
              fill=OBSIDIAN_BOTTOM + (255,))

    img = img.resize((size, size), Image.LANCZOS)
    img.save(out_path, "PNG", optimize=True)
    print(f"[logo] Saved {size}x{size}: {out_path}")


def main():
    project_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

    # 1. Wallpaper goes into the rootfs at /usr/share/backgrounds/qyvernos/.
    wp_dir = os.path.join(project_dir,
                          "config", "includes.chroot",
                          "usr", "share", "backgrounds", "qyvernos")
    os.makedirs(wp_dir, exist_ok=True)
    make_wallpaper(os.path.join(wp_dir, "obsidian-ember.png"))

    # 2. Logos at /usr/share/icons/qyvernos/.
    logo_dir = os.path.join(project_dir,
                            "config", "includes.chroot",
                            "usr", "share", "icons", "qyvernos")
    os.makedirs(logo_dir, exist_ok=True)
    for sz in (512, 256, 128, 64):
        suffix = "" if sz == 512 else f"-{sz}"
        make_logo(os.path.join(logo_dir, f"qyvernos-logo{suffix}.png"), sz)

    # 3. Mirror to the source tree's branding/ dir so the user can preview.
    branding_dir = os.path.join(project_dir, "branding")
    os.makedirs(branding_dir, exist_ok=True)
    # Re-save (cheap; uses the already-saved canonical files).
    src_wp = os.path.join(wp_dir, "obsidian-ember.png")
    Image.open(src_wp).save(os.path.join(branding_dir, "obsidian-ember.png"))
    src_logo = os.path.join(logo_dir, "qyvernos-logo.png")
    Image.open(src_logo).save(os.path.join(branding_dir, "qyvernos-logo.png"))


if __name__ == "__main__":
    main()
