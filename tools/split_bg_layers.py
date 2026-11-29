#!/usr/bin/env python3
"""Split assets/bg/level1_bg.png into three parallax layers.

    far   – the sky: moon, clouds (opaque, fills the whole frame)
    mid   – the hills, castle and village + mist (transparent above the skyline)
    near  – the dark foreground: dead trees, cliffs, ground (transparent elsewhere)

The skyline is a hand-traced polyline (image pixel coordinates, 427x240 source).
Near = very dark pixels (luminance < NEAR_LUM). Mid = everything under the skyline
that is not near. Far = the sky above the skyline; below it the sky colour is
extended downwards so no gaps can show when the layers scroll apart.

Run from the project root:  python3 tools/split_bg_layers.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets/bg/level1_bg.png"
OUT = ROOT / "assets/bg"

NEAR_LUM = 50

# (x, y) control points of the skyline – the top edge of the hills/castle/village.
SKYLINE = [
    (0, 108), (20, 104), (40, 100), (60, 99), (75, 98), (82, 97), (90, 101),
    (100, 108), (108, 114), (115, 119), (130, 123), (150, 128), (170, 132),
    (190, 137), (210, 141), (230, 145), (245, 149), (260, 150), (268, 140),
    (271, 126), (278, 123), (290, 122), (297, 120), (301, 100), (305, 84),
    (307, 82), (310, 100), (315, 120), (318, 128), (335, 129), (342, 138),
    (350, 141), (358, 146), (370, 141), (380, 138), (390, 135), (400, 130),
    (412, 123), (426, 116),
]


def main() -> None:
    img = np.asarray(Image.open(SRC).convert("RGB")).astype(np.uint8)
    h, w, _ = img.shape

    xs = np.arange(w)
    xp, yp = zip(*SKYLINE)
    sky_y = np.interp(xs, xp, yp).round().astype(int)  # skyline y per column
    rows = np.arange(h)[:, None]
    below = rows >= sky_y[None, :]  # True where the pixel is under the skyline

    lum = 0.299 * img[..., 0] + 0.587 * img[..., 1] + 0.114 * img[..., 2]
    near = lum < NEAR_LUM

    # far: sky, with the colour just above the skyline carried down
    far = img.copy()
    # smooth the carried colour across columns so the fill has no vertical streaks
    edge = np.stack([img[max(sky_y[x] - 1, 0), x] for x in range(w)]).astype(float)
    k = np.ones(41) / 41
    padded = np.pad(edge, ((20, 20), (0, 0)), mode="edge")
    smooth = np.stack([np.convolve(padded[:, c], k, mode="valid") for c in range(3)], axis=1)
    for x in range(w):
        far[sky_y[x]:, x] = smooth[x].round().astype(np.uint8)
    far_rgba = np.dstack([far, np.full((h, w), 255, np.uint8)])

    # mid: under the skyline, minus the near foreground
    mid_alpha = np.where(below & ~near, 255, 0).astype(np.uint8)
    mid_rgba = np.dstack([img, mid_alpha])

    # near: dark foreground only
    near_alpha = np.where(near, 255, 0).astype(np.uint8)
    near_rgba = np.dstack([img, near_alpha])

    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(far_rgba, "RGBA").save(OUT / "level1_far.png")
    Image.fromarray(mid_rgba, "RGBA").save(OUT / "level1_mid.png")
    Image.fromarray(near_rgba, "RGBA").save(OUT / "level1_near.png")
    print("wrote level1_far.png, level1_mid.png, level1_near.png")


if __name__ == "__main__":
    main()
