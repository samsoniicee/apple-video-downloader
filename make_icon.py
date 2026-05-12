#!/usr/bin/env python3
"""
Generates AppIcon.icns — clean minimalist download arrow on dark background.
Run: python3 make_icon.py
"""

import os, subprocess, shutil, math
from pathlib import Path

try:
    from PIL import Image, ImageDraw
except ImportError:
    subprocess.run(["pip3", "install", "Pillow", "-q"], check=True)
    from PIL import Image, ImageDraw

SCRIPT  = Path(__file__).parent
ICONSET = SCRIPT / "AppIcon.iconset"
ICNS    = SCRIPT / "AppIcon.icns"
ICONSET.mkdir(exist_ok=True)

BG    = (20, 20, 20, 255)      # near-black
WHITE = (255, 255, 255, 255)


def draw_icon(size: int) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d   = ImageDraw.Draw(img)

    # Rounded-rect background
    pad = size * 0.07
    r   = size * 0.22
    d.rounded_rectangle([pad, pad, size - pad, size - pad], radius=r, fill=BG)

    # Arrow shaft — vertical, centred, upper 55% of icon interior
    cx   = size / 2
    s    = size / 100          # scale factor
    sw   = 10 * s              # shaft width
    sh   = 32 * s              # shaft height
    sy   = 22 * s              # shaft top y
    d.rounded_rectangle(
        [cx - sw/2, sy, cx + sw/2, sy + sh],
        radius=sw * 0.45,
        fill=WHITE,
    )

    # Arrowhead triangle (points downward)
    hw   = 30 * s              # half-width of head
    hh   = 22 * s              # height of head
    tip  = sy + sh + hh        # tip y
    d.polygon([
        (cx,        tip),
        (cx - hw,   tip - hh),
        (cx + hw,   tip - hh),
    ], fill=WHITE)

    # Baseline bar under arrow
    bw   = 34 * s
    bh   =  7 * s
    by   = tip + 5 * s
    d.rounded_rectangle(
        [cx - bw/2, by, cx + bw/2, by + bh],
        radius=bh * 0.45,
        fill=WHITE,
    )

    return img


SIZES = [16, 32, 64, 128, 256, 512, 1024]

for sz in SIZES:
    draw_icon(sz).save(ICONSET / f"icon_{sz}x{sz}.png")
    if sz <= 512:
        draw_icon(sz * 2).save(ICONSET / f"icon_{sz}x{sz}@2x.png")

subprocess.run(["iconutil", "-c", "icns", str(ICONSET), "-o", str(ICNS)], check=True)
shutil.rmtree(ICONSET)
print(f"✅  Icon written to {ICNS}")
