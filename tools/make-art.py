#!/usr/bin/env python3
"""Generate Toonix artwork: wallpapers, logo PNG/SVG.

Everything here is drawn from scratch (no Fedora or Government of Canada
marks). The leaf is a parametric, stylised shape, deliberately not the
flag leaf.

Usage: python3 tools/make-art.py [output_dir] [distro_id]
       (defaults: branding/ toonix). File names and the wordmark use distro_id.
Requires: Pillow
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "branding")
NAME = sys.argv[2] if len(sys.argv) > 2 else "toonix"
OUT.mkdir(parents=True, exist_ok=True)

LEAF_RED = (217, 58, 43)
INK = (8, 14, 26)


def leaf_points(cx, cy, size):
    """Stylised leaf polygon, pointing up, centred on (cx, cy).

    Hand-drawn right half in leaf units (x right, y up), mirrored.
    """
    right = [
        (0.00, 1.00), (0.11, 0.76), (0.23, 0.83), (0.19, 0.58),
        (0.10, 0.40),
        (0.33, 0.47), (0.38, 0.62), (0.52, 0.52), (0.86, 0.68),
        (0.70, 0.40), (0.80, 0.30), (0.52, 0.22),
        (0.30, 0.10),
        (0.54, 0.00), (0.44, -0.10), (0.24, -0.08),
        (0.05, -0.20),
    ]
    half = right + [(-x, y) for x, y in reversed(right[1:])]
    return [(cx + size * x, cy - size * (y - 0.35)) for x, y in half]


def stem_rect(cx, cy, size):
    w = size * 0.05
    top, bot = cy + size * 0.45, cy + size * 0.80
    return [(cx - w / 2, top), (cx + w / 2, top), (cx + w * 0.9, bot), (cx - w * 0.1, bot)]


def draw_leaf(draw, cx, cy, size, fill):
    draw.polygon(leaf_points(cx, cy, size), fill=fill)
    draw.polygon(stem_rect(cx, cy, size), fill=fill)


def logo(px):
    ss = 4
    img = Image.new("RGBA", (px * ss, px * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    r = px * ss * 0.22
    d.rounded_rectangle([0, 0, px * ss - 1, px * ss - 1], radius=r, fill=(16, 28, 48, 255))
    draw_leaf(d, px * ss / 2, px * ss * 0.42, px * ss * 0.42, LEAF_RED + (255,))
    return img.resize((px, px), Image.LANCZOS)


def logo_svg():
    s = 256
    pts = " ".join(f"{x:.1f},{y:.1f}" for x, y in leaf_points(s / 2, s * 0.42, s * 0.42))
    st = " ".join(f"{x:.1f},{y:.1f}" for x, y in stem_rect(s / 2, s * 0.42, s * 0.42))
    fill = "#%02x%02x%02x" % LEAF_RED
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {s} {s}" width="{s}" height="{s}">\n'
            f'  <rect width="{s}" height="{s}" rx="{s*0.22:.0f}" fill="#101c30"/>\n'
            f'  <polygon points="{pts}" fill="{fill}"/>\n'
            f'  <polygon points="{st}" fill="{fill}"/>\n'
            f'</svg>\n')


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def wallpaper(w, h, seed=45):
    rnd = random.Random(seed)
    horizon = int(h * 0.64)
    sky = Image.new("RGB", (w, horizon))
    sd = ImageDraw.Draw(sky)
    top, mid, low = (6, 10, 28), (14, 34, 62), (34, 74, 96)
    for y in range(horizon):
        t = y / horizon
        c = lerp(top, mid, t / 0.6) if t < 0.6 else lerp(mid, low, (t - 0.6) / 0.4)
        sd.line([(0, y), (w, y)], fill=c)
    # stars
    for _ in range(int(w * h / 9000)):
        x, y = rnd.randrange(w), rnd.randrange(int(horizon * 0.8))
        b = rnd.randint(120, 255)
        sd.point((x, y), fill=(b, b, b))
    # aurora: soft translucent bands
    aur = Image.new("RGBA", (w, horizon), (0, 0, 0, 0))
    ad = ImageDraw.Draw(aur)
    for band, (col, amp, base, ph) in enumerate([
        ((60, 220, 150), 0.06, 0.28, 0.0),
        ((80, 200, 210), 0.05, 0.36, 1.7),
        ((150, 110, 220), 0.04, 0.22, 3.1),
    ]):
        for x in range(0, w, 2):
            yc = horizon * (base + amp * math.sin(x / w * 6.0 + ph) + 0.02 * math.sin(x / w * 23 + ph))
            ad.line([(x, yc - horizon * 0.10), (x, yc + horizon * 0.03)], fill=col + (38,), width=2)
    aur = aur.filter(ImageFilter.GaussianBlur(w / 120))
    sky = Image.alpha_composite(sky.convert("RGBA"), aur)
    sd = ImageDraw.Draw(sky)
    # hills and spruce
    hill = [(0, horizon)]
    for x in range(0, w + 40, 40):
        hill.append((x, horizon - h * (0.05 + 0.03 * math.sin(x / w * 4 + 1) + 0.015 * math.sin(x / w * 17))))
    hill.append((w, horizon))
    sd.polygon(hill, fill=INK + (255,))
    x = 0
    while x < w:
        th = h * rnd.uniform(0.04, 0.11) * (1.3 if rnd.random() < 0.15 else 1)
        tw = th * 0.32
        base_y = horizon - h * (0.03 + 0.02 * math.sin(x / w * 4 + 1))
        for k in range(4):
            f = k / 4
            sd.polygon([(x - tw * (1 - f) / 2, base_y - th * f * 0.9),
                        (x + tw * (1 - f) / 2, base_y - th * f * 0.9),
                        (x, base_y - th * (f + 0.35))], fill=INK + (255,))
        x += int(rnd.uniform(0.006, 0.02) * w)
    # moon-ish leaf, low in the sky
    glow = Image.new("RGBA", sky.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    lx, ly, ls = w * 0.78, horizon * 0.30, h * 0.075
    gd.ellipse([lx - ls * 1.6, ly - ls * 1.5, lx + ls * 1.6, ly + ls * 1.7], fill=LEAF_RED + (70,))
    glow = glow.filter(ImageFilter.GaussianBlur(ls * 0.8))
    sky = Image.alpha_composite(sky, glow)
    draw_leaf(ImageDraw.Draw(sky), lx, ly, ls, LEAF_RED + (255,))

    img = Image.new("RGB", (w, h), INK)
    img.paste(sky.convert("RGB"), (0, 0))
    # lake reflection
    refl = sky.convert("RGB").transpose(Image.FLIP_TOP_BOTTOM).crop((0, 0, w, h - horizon))
    refl = refl.filter(ImageFilter.GaussianBlur(3))
    dark = Image.new("RGB", refl.size, (4, 8, 18))
    refl = Image.blend(refl, dark, 0.45)
    rd = ImageDraw.Draw(refl)
    for _ in range(int(w / 6)):
        y = rnd.randrange(refl.height)
        x0 = rnd.randrange(w)
        rd.line([(x0, y), (x0 + rnd.randint(20, 160), y)], fill=(4, 8, 18), width=1)
    img.paste(refl, (0, horizon))
    # a loon, floating
    d = ImageDraw.Draw(img)
    bx, by, bs = w * 0.30, horizon + h * 0.10, h * 0.035
    d.ellipse([bx - bs * 1.6, by - bs * 0.45, bx + bs * 1.6, by + bs * 0.35], fill=INK)
    d.polygon([(bx + bs * 0.9, by - bs * 0.2), (bx + bs * 1.5, by - bs * 1.1),
               (bx + bs * 1.8, by - bs * 1.0), (bx + bs * 1.4, by - bs * 0.1)], fill=INK)
    d.ellipse([bx + bs * 1.35, by - bs * 1.45, bx + bs * 2.0, by - bs * 0.9], fill=INK)
    d.polygon([(bx + bs * 1.95, by - bs * 1.25), (bx + bs * 2.6, by - bs * 1.12),
               (bx + bs * 1.95, by - bs * 1.05)], fill=INK)
    d.ellipse([bx + bs * 1.72, by - bs * 1.30, bx + bs * 1.82, by - bs * 1.20], fill=(170, 30, 30))
    for k in range(1, 4):
        d.arc([bx - bs * (1.6 + k * 0.9), by - bs * 0.2 * k, bx + bs * (1.6 + k * 0.9), by + bs * (0.5 + 0.3 * k)],
              start=10, end=170, fill=(60, 90, 110), width=1)
    # wordmark
    try:
        font = ImageFont.truetype("DejaVuSans-Bold.ttf", int(h * 0.028))
    except OSError:
        font = ImageFont.load_default()
    d.text((w * 0.965, h * 0.955), NAME, font=font, fill=(150, 170, 190), anchor="rs")
    return img


if __name__ == "__main__":
    for w, h in [(1920, 1080), (2560, 1440)]:
        wallpaper(w, h).save(OUT / f"{NAME}-{w}x{h}.jpg", quality=88, optimize=True)
    for px in (48, 128, 256):
        logo(px).save(OUT / f"{NAME}-logo-{px}.png")
    (OUT / f"{NAME}-logo.svg").write_text(logo_svg())
    print("art written to", OUT)
