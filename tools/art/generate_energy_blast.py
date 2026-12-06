"""Generates the pictures of the martial-arts energy blast (scripts/player/attacks/homing_blast.gd): a ball of cyan energy with a white core and a tail of speed streaks, and the burst of
specks it ends in.

Usage (needs Pillow and numpy; from the repo root):  python tools/art/generate_energy_blast.py

Writes assets/projectiles/energy_blast/ (the ball moves to the right: the game turns it to where it flies):
  blast_fly_1..FLY_FRAMES.png   the ball in flight, FLY_SIZE px: a pulsing head on the right, a different set of streaks behind it in every frame, so it shimmers when they are shown in turn
  blast_hit_1..HIT_FRAMES.png   the end of the blast, HIT_SIZE px: a flash, then specks flying out and fading
"""
import os

import numpy as np
from PIL import Image

import art_lib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "projectiles", "energy_blast")

# FLY_SIZE / FLY_FRAMES: the size (w, h, px) and the number of the pictures of the ball in flight. HEAD_X: where the middle of the ball is across it (the tail fills the rest).
FLY_SIZE = (112, 64)
FLY_FRAMES = 4
HEAD_X = 88.0

# EDGE_FADE: over how many px (at the top, bottom and right; the tail may reach the left edge) the picture fades to nothing, so that its glow never ends in a visible straight edge.
EDGE_FADE = 12.0

# HIT_SIZE / HIT_FRAMES: the size (px) and the number of the pictures of the burst.
HIT_SIZE = 64
HIT_FRAMES = 4

# BALL_RADIUS: the radius (px) of the ball; the pulse changes it by up to PULSE px between frames. CORE_RATIO: the white middle as a share of the radius.
BALL_RADIUS = 11.0
PULSE = 1.2
CORE_RATIO = 0.55

# STREAKS: how many speed streaks trail behind the ball in each frame. STREAK_LENGTH: the shortest and longest (px). STREAK_SPREAD: how far (px) above and below the middle they start.
STREAKS = 16
STREAK_LENGTH = (14.0, 64.0)
STREAK_SPREAD = 9.0

# The colours: the cyan of the glow and the ball's rim, the white-cyan of the core and the streaks, and the darker blue of the swirl inside the ball.
CYAN = np.array([32.0, 176.0, 255.0])
CYAN_LIGHT = np.array([170.0, 232.0, 255.0])
WHITE = np.array([245.0, 252.0, 255.0])
SWIRL = np.array([18.0, 120.0, 232.0])

# HIT_SPECKS: how many specks fly out of the burst; HIT_REACH: how far (px) they have flown in the last picture.
HIT_SPECKS = 46
HIT_REACH = 30.0


def blank(w, h):
    return np.zeros((h, w, 4), np.float32)


def over(canvas, rgb, alpha):
    """Lay colour `rgb` (a colour or a picture of colours) over the canvas where `alpha` (0 to 1, a picture) says."""
    a = np.clip(alpha, 0.0, 1.0)[..., None]
    out_a = a + canvas[..., 3:4] * (1.0 - a)
    colour = np.where(out_a > 0, (np.asarray(rgb) * a + canvas[..., :3] * canvas[..., 3:4] * (1.0 - a)) / np.maximum(out_a, 1e-6), 0.0)
    canvas[..., :3] = colour
    canvas[..., 3:4] = out_a


def save(canvas, name):
    os.makedirs(OUT, exist_ok=True)
    picture = Image.fromarray(np.concatenate([np.clip(canvas[..., :3], 0, 255), np.clip(canvas[..., 3:4], 0, 1) * 255], axis=-1).astype(np.uint8), "RGBA")
    picture.save(os.path.join(OUT, name))
    return picture


def fly_frame(k):
    """The ball in flight, picture number k (from 0)."""
    w, h = FLY_SIZE
    rng = np.random.default_rng(100 + k)
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = HEAD_X, h / 2.0
    c = blank(w, h)
    # the soft glow: round round the ball, and a cone of light that thins out behind it
    d = np.hypot(xs - cx, ys - cy)
    over(c, CYAN, np.exp(-(d / (BALL_RADIUS * 1.9)) ** 2) * 0.55)
    behind = np.clip((cx - xs) / (cx - 6.0), 0.0, 1.0)
    cone = np.exp(-((ys - cy) / (2.0 + 9.0 * (1.0 - behind) ** 0.6 + 1.0)) ** 2) * np.clip(behind * 6.0, 0.0, 1.0) * (1.0 - behind) ** 1.3
    over(c, CYAN, cone * 0.5)
    # the streaks: thin lines that start somewhere behind the ball and end at its edge, brighter and thicker towards it
    for _ in range(STREAKS):
        y = cy + rng.uniform(-STREAK_SPREAD, STREAK_SPREAD)
        length = rng.uniform(*STREAK_LENGTH)
        row = int(round(y))
        if not 0 <= row < h:
            continue
        x_end = cx - BALL_RADIUS * 0.4
        x_start = x_end - length
        along = np.clip((xs[row] - x_start) / max(1.0, length), 0.0, 1.0)
        line = np.where((xs[row] >= x_start) & (xs[row] <= x_end), along ** 1.6, 0.0)
        mix = rng.uniform(0.2, 1.0)
        strip = np.zeros((h, w), np.float32)
        strip[row] = line * (0.45 + 0.55 * mix)
        over(c, CYAN_LIGHT * mix + CYAN * (1.0 - mix), strip)
    # the ball: a rim of cyan, a swirl, a white core; a little egg-shaped, fuller towards the tail
    radius = BALL_RADIUS + PULSE * np.sin(k * np.pi / 2.0)
    shape = np.hypot((xs - cx) / np.where(xs < cx, 1.15, 0.95), ys - cy)
    over(c, CYAN, np.clip((radius + 0.8 - shape) / 1.6, 0.0, 1.0))
    over(c, CYAN_LIGHT, np.clip((radius - 1.6 - shape) / (radius * 0.9), 0.0, 1.0) ** 0.8)
    angle = np.arctan2(ys - cy, xs - cx) + k * 0.7
    swirl = np.clip(np.sin(3.0 * angle + shape * 0.55) * 0.5 + 0.5, 0.0, 1.0) * np.clip(1.0 - shape / (radius * 0.85), 0.0, 1.0) * np.clip(shape / (radius * 0.25) - 0.4, 0.0, 1.0)
    over(c, SWIRL, swirl * 0.55)
    core = np.hypot((xs - cx + 1.5) / 1.1, ys - cy)
    over(c, WHITE, np.clip(1.0 - core / (radius * CORE_RATIO), 0.0, 1.0) ** 0.7)
    fade_x = np.clip((w - 1 - xs) / EDGE_FADE, 0.0, 1.0)
    fade_y = np.clip(np.minimum(ys, h - 1 - ys) / EDGE_FADE, 0.0, 1.0)
    left = np.clip(xs / 6.0, 0.0, 1.0)
    c[..., 3] *= (fade_x * fade_y * left) ** 1.5
    return c


def hit_frame(k):
    """The burst at its end, picture number k (from 0): a flash that dies, and specks that fly out and fade."""
    n = HIT_SIZE
    rng = np.random.default_rng(200)                      # the same specks in every picture, further out each time
    ys, xs = np.mgrid[0:n, 0:n].astype(np.float32)
    c = blank(n, n)
    middle = n / 2.0
    progress = (k + 1) / HIT_FRAMES
    d = np.hypot(xs - middle, ys - middle)
    flash = max(0.0, 1.0 - k * 0.5)
    if flash > 0:
        over(c, CYAN, np.exp(-(d / (10.0 + 6.0 * k)) ** 2) * 0.7 * flash)
        over(c, WHITE, np.clip(1.0 - d / (7.0 - 2.0 * k), 0.0, 1.0) ** 0.8 * flash)
    for _ in range(HIT_SPECKS):
        theta = rng.uniform(0.0, 2.0 * np.pi)
        reach = rng.uniform(0.35, 1.0) * HIT_REACH * progress
        x, y = middle + np.cos(theta) * reach, middle + np.sin(theta) * reach
        fade = (1.0 - progress * 0.85) * rng.uniform(0.6, 1.0)
        size = 1 if rng.random() < 0.7 else 2
        for dx in range(size):
            for dy in range(size):
                px, py = int(round(x)) + dx, int(round(y)) + dy
                if 0 <= px < n and 0 <= py < n:
                    colour = WHITE if rng.random() < 0.5 else CYAN_LIGHT
                    mask = np.zeros((n, n), np.float32)
                    mask[py, px] = fade
                    over(c, colour, mask)
    edge = np.clip((n / 2.0 - np.maximum(np.abs(xs - n / 2.0), np.abs(ys - n / 2.0))) / EDGE_FADE, 0.0, 1.0)
    c[..., 3] *= edge ** 1.5
    return c


if __name__ == "__main__":
    flies = [save(fly_frame(k), "blast_fly_%d.png" % (k + 1)) for k in range(FLY_FRAMES)]
    hits = [save(hit_frame(k), "blast_hit_%d.png" % (k + 1)) for k in range(HIT_FRAMES)]
    sheet = Image.new("RGBA", (FLY_SIZE[0] * 2 + 8, FLY_SIZE[1] * 2 + HIT_SIZE + 12), (0, 0, 0, 255))     # (a look-at-only sheet, in the scratch folder)
    for i, picture in enumerate(flies):
        sheet.alpha_composite(picture, ((i % 2) * (FLY_SIZE[0] + 4), (i // 2) * (FLY_SIZE[1] + 4)))
    for i, picture in enumerate(hits):
        sheet.alpha_composite(picture.crop((0, 0, HIT_SIZE, HIT_SIZE)), ((i % 3) * (HIT_SIZE + 2), 2 * (FLY_SIZE[1] + 4)))
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(art_lib.preview_path("energy_blast_sheet.png"))
    print("wrote the energy blast pictures to", os.path.normpath(OUT))
