"""Makes the burst where a laser burns into what it hits (see LaserImpact, scripts/common/effects/laser_impact.gd):

    assets/effects/laser_impact/laser_impact_1.png ... _4.png      a white-hot spot in a red glow with splashes of light flying out, a different splash in each frame

The pictures are light (the game adds them onto what is behind), ASSET_SCALE times their size in the game.

Usage (from the repo root; needs numpy, pillow):
    python tools/art/generate_laser_impact.py
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import art_lib as al

OUT = os.path.join(al.ROOT, "assets", "effects", "laser_impact")

FRAMES = 4
SIZE = 64                # the picture's side, game pixels
ASSET_SCALE = 2          # picture pixels per game pixel
SPIKES = 11              # splashes of light per frame

HALO = (255, 30, 45)
SPLASH = (255, 96, 70)
HOT = (255, 238, 225)


def frame(number):
    rng = random.Random(40 + number)
    side = SIZE * ASSET_SCALE
    big = side * al.S
    c = big / 2.0
    unit = big / SIZE

    def layer(draw_on, soften):
        mask = Image.new("L", (big, big), 0)
        draw_on(ImageDraw.Draw(mask))
        return np.asarray(mask.filter(ImageFilter.GaussianBlur(soften * unit)), dtype=np.float32) / 255.0

    def disc(radius):
        return lambda d: d.ellipse([c - radius * unit, c - radius * unit, c + radius * unit, c + radius * unit], fill=255)

    def splashes(d):
        for i in range(SPIKES):
            angle = math.tau * (i + rng.uniform(-0.35, 0.35)) / SPIKES
            reach = rng.uniform(13.0, 29.0) * unit
            half = rng.uniform(0.9, 2.2) * unit
            along = (math.cos(angle), math.sin(angle))
            across = (-along[1] * half, along[0] * half)
            d.polygon([(c + across[0], c + across[1]), (c + along[0] * reach, c + along[1] * reach), (c - across[0], c - across[1])], fill=255)

    # added up as light, widest and faintest first
    parts = [(layer(disc(14.0), 6.0), HALO, 0.85), (layer(splashes, 0.45), SPLASH, 0.95), (layer(disc(8.0), 2.2), SPLASH, 0.8),
             (layer(disc(4.6 + 0.8 * (number % 2)), 0.9), HOT, 1.0)]
    light = np.zeros((big, big, 3), np.float32)
    for mask, color, strength in parts:
        light += mask[..., None] * np.array(color, np.float32) / 255.0 * strength
    alpha = np.clip(light.max(axis=2), 0.0, 1.0)
    rgb = np.clip(light / np.maximum(alpha, 1e-4)[..., None], 0.0, 1.0)
    picture = Image.fromarray((np.dstack([rgb, alpha]) * 255.0 + 0.5).astype(np.uint8), "RGBA")
    return picture.resize((side, side), Image.LANCZOS)


def main():
    os.makedirs(OUT, exist_ok=True)
    frames = [frame(i) for i in range(FRAMES)]
    for i, picture in enumerate(frames):
        picture.save(os.path.join(OUT, "laser_impact_%d.png" % (i + 1)))
    sheet = Image.new("RGBA", (frames[0].width * FRAMES, frames[0].height), (26, 32, 48, 255))
    for i, picture in enumerate(frames):
        sheet.alpha_composite(picture, (i * picture.width, 0))
    sheet.save(al.preview_path("laser_impact.png"))
    print("made", FRAMES, "frames")


if __name__ == "__main__":
    main()
