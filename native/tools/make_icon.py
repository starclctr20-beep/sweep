#!/usr/bin/env python3
"""Generate AppIcon.icns from a drawn master PNG."""
import math
import os
import subprocess
import sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, "build")
SIZE = 1024


def squircle_mask(size, radius):
    m = Image.new("L", (size * 4, size * 4), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, size * 4 - 1, size * 4 - 1], radius=radius * 4, fill=255)
    return m.resize((size, size), Image.LANCZOS)


def master():
    s = SIZE
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    # vertical gradient
    top = (122, 108, 255)
    bot = (71, 56, 216)
    grad = Image.new("RGBA", (s, s))
    gp = grad.load()
    for y in range(s):
        t = y / (s - 1)
        gp_row = tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (255,)
        for x in range(s):
            gp[x, y] = gp_row
    img.paste(grad, (0, 0), squircle_mask(s, int(s * 0.225)))

    d = ImageDraw.Draw(img)
    # soft highlight
    hl = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hl)
    hd.ellipse([int(-s * .25), int(-s * .55), int(s * .95), int(s * .42)], fill=(255, 255, 255, 30))
    img.alpha_composite(hl)

    # circular sweep arrow
    cx = cy = s / 2
    r = s * 0.255
    w = int(s * 0.075)
    start, end = 118, 400
    d.arc([cx - r, cy - r, cx + r, cy + r], start=start, end=end, fill=(255, 255, 255, 255), width=w)
    # arrow head at the end of the arc
    a = math.radians(end)
    px, py = cx + r * math.cos(a), cy + r * math.sin(a)
    head = s * 0.115
    tip = math.radians(end + 26)
    tx, ty = cx + (r + head * 0.9) * math.cos(tip), cy + (r + head * 0.9) * math.sin(tip)
    inner = math.radians(end - 26)
    ix, iy = cx + (r - head * 0.15) * math.cos(inner), cy + (r - head * 0.15) * math.sin(inner)
    outer = math.radians(end + 2)
    ox, oy = cx + (r + head * 0.1) * math.cos(outer), cy + (r + head * 0.1) * math.sin(outer)
    d.polygon([(px, py), (tx, ty), (ix, iy)], fill=(255, 255, 255, 255))
    # spark
    sx, sy = s * 0.70, s * 0.30
    d.polygon([(sx, sy - s * .042), (sx + s * .014, sy - s * .014), (sx + s * .042, sy),
               (sx + s * .014, sy + s * .014), (sx, sy + s * .042), (sx - s * .014, sy + s * .014),
               (sx - s * .042, sy), (sx - s * .014, sy - s * .014)], fill=(255, 255, 255, 235))
    return img


def main():
    os.makedirs(BUILD, exist_ok=True)
    img = master()
    iconset = os.path.join(BUILD, "AppIcon.iconset")
    os.makedirs(iconset, exist_ok=True)
    pairs = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]
    for base, scale in pairs:
        px = base * scale
        name = f"icon_{base}x{base}{'@2x' if scale == 2 else ''}.png"
        img.resize((px, px), Image.LANCZOS).save(os.path.join(iconset, name))
    subprocess.run(["iconutil", "-c", "icns", iconset, "-o", os.path.join(BUILD, "AppIcon.icns")], check=True)
    img.save(os.path.join(BUILD, "AppIcon-1024.png"))
    print("icon ok", os.path.join(BUILD, "AppIcon.icns"))


if __name__ == "__main__":
    sys.exit(main())
