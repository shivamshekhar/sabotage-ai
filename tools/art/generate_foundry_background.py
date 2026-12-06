"""Generates the background of level 1-3, the foundry: a hall where silicon chips are made and the metal for them is smelted. Blast furnaces with glowing tap holes, a conveyor
line that carries wafers and chips past a lithography cabinet, a robot arm and a wafer store, an induction furnace with a hopper, ingots, and overhead a crane with a ladle of
molten metal. It is scenery only: nothing in it can be touched.

Usage (needs Pillow, numpy):  python tools/art/generate_foundry_background.py [assets/levels/level_01_03/background]

It makes the same five layers as tools/art/generate_background.py (far, mid_base, mid_leds_a, mid_leds_b, cables; see scripts/level/background.gd), each 1280 x 700 px, in VARIANTS
pictures that the game lays one after the other (far.png, far_2.png, far_3.png ...: the machines stand elsewhere in each, see MID_LAYOUTS), each one storey
that tiles on X and Y: the furnaces and machines stand on a floor drawn inside the picture, and nothing crosses the left or right edge. The game tints the layers cool and dim (the
TINTS of background.gd), so the colours here are warm and bright to come out right. A preview of the layers stacked the way the game stacks them goes to tmp/art_previews/foundry_background.png.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import art_lib

W, H = 1280, 700
SS = 2
FAR_FLOOR = 520
MID_FLOOR = 600
BLUR_FAR = 1.8
BLUR_MID = 1.6
BLUR_LEDS = 2.2
BLUR_NEAR = 1.0
# VARIANTS: how many different pictures of each layer are made (at most LevelBackground.MAX_VARIANTS in the game).
VARIANTS = 3
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/levels/level_01_03/background"

EDGE = (14, 12, 16)
STEEL_HI = (176, 150, 134)
STEEL = (122, 100, 92)
STEEL_LO = (74, 60, 58)
DARK = (34, 28, 30)
BRICK = (150, 78, 52)
BRICK_LO = (96, 46, 34)
MOLTEN = (255, 150, 40)
HOT = (255, 226, 130)
CYAN = (90, 220, 255)
GREEN = (70, 240, 120)
RED = (255, 80, 70)
HAZARD = (255, 206, 60)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


class Canvas:
    """A picture drawn at SS times its size."""

    def __init__(self, bg=(0, 0, 0, 0)):
        self.im = Image.new("RGBA", (W * SS, H * SS), bg)
        self.d = ImageDraw.Draw(self.im)

    def box(self, x0, y0, x1, y1, fill, outline=None, r=0):
        b = [x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1]
        if r:
            self.d.rounded_rectangle(b, radius=r * SS, fill=fill, outline=outline, width=SS if outline else 0)
        else:
            self.d.rectangle(b, fill=fill, outline=outline, width=SS if outline else 0)

    def poly(self, pts, fill, outline=None):
        self.d.polygon([(x * SS, y * SS) for x, y in pts], fill=fill, outline=outline)

    def line(self, pts, fill, width=1.0):
        self.d.line([(x * SS, y * SS) for x, y in pts], fill=fill, width=max(1, int(width * SS)), joint="curve")

    def disc(self, cx, cy, r, fill, outline=None):
        self.d.ellipse([(cx - r) * SS, (cy - r) * SS, (cx + r) * SS, (cy + r) * SS], fill=fill, outline=outline, width=SS if outline else 0)

    def oval(self, cx, cy, rx, ry, fill):
        self.d.ellipse([(cx - rx) * SS, (cy - ry) * SS, (cx + rx) * SS, (cy + ry) * SS], fill=fill)

    def vgrad(self, x0, y0, x1, y1, top, bottom, mask=None):
        """A vertical gradient in the rectangle (clipped to `mask`, a PIL "L" image of the whole canvas, if given)."""
        strip = Image.new("RGBA", (max(1, round((x1 - x0) * SS)), max(1, round((y1 - y0) * SS))))
        sd = ImageDraw.Draw(strip)
        for y in range(strip.height):
            sd.line([(0, y), (strip.width, y)], fill=lerp(top, bottom, y / max(1, strip.height - 1)) + (255,))
        layer = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        layer.paste(strip, (round(x0 * SS), round(y0 * SS)))
        if mask is not None:
            layer.putalpha(ImageChops.multiply(layer.getchannel("A"), mask))
        self.im.alpha_composite(layer)

    def mask(self):
        return Image.new("L", self.im.size, 0)

    def done(self):
        return self.im.resize((W, H), Image.LANCZOS)


def shape_mask(canvas, painter):
    m = canvas.mask()
    painter(ImageDraw.Draw(m))
    return m


def solid_part(c, x0, y0, x1, y1, top=STEEL, bottom=STEEL_LO, r=0):
    """A steel block with a dark edge and a lit top-left lip."""
    c.box(x0 - 1, y0 - 1, x1 + 1, y1 + 1, EDGE, r=r)
    m = shape_mask(c, lambda d: d.rounded_rectangle([x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1], radius=r * SS, fill=255))
    c.vgrad(x0, y0, x1, y1, top, bottom, m)
    c.box(x0, y0, x1, y0 + 2, STEEL_HI, r=0)


def rivets(c, x0, x1, y, step=14, color=(190, 170, 150)):
    x = x0
    while x <= x1:
        c.disc(x, y, 1.5, EDGE)
        c.disc(x, y, 1.0, color)
        x += step


def wrap_blur(im, radius):
    """A blur that wraps on X (the layer still tiles) and does not leave dark fringes round transparent parts."""
    if radius <= 0:
        return im
    arr = np.asarray(im.convert("RGBA"), np.float32)
    arr[..., :3] *= arr[..., 3:4] / 255.0
    tiled = np.concatenate([arr, arr, arr], axis=1)
    pre = Image.fromarray(tiled.astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(radius))
    out = np.asarray(pre, np.float32)[:, W:2 * W]
    a = out[..., 3:4]
    rgb = np.where(a > 0, out[..., :3] * 255.0 / np.maximum(a, 1.0), 0)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a]).astype(np.uint8), "RGBA")


def glow_at(c, x, y, rx, ry, color, strength=1.0, hot=None):
    """A soft glow (and a hot core) for the LED layers."""
    for k, (sx, sy, a) in enumerate(((1.0, 1.0, 0.22), (0.62, 0.62, 0.38), (0.32, 0.32, 0.7))):
        layer = Image.new("RGBA", c.im.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).ellipse([(x - rx * sx) * SS, (y - ry * sy) * SS, (x + rx * sx) * SS, (y + ry * sy) * SS], fill=color + (int(255 * a * strength),))
        c.im.alpha_composite(layer.filter(ImageFilter.GaussianBlur(max(2, rx * sx * 0.35) * SS)))
    if hot:
        c.oval(x, y, rx * 0.22, ry * 0.22, hot + (255,))


def slab(c, floor_y, bottom=H):
    """The floor slab seen edge-on, with a row of amber lights along it (like the other levels' halls)."""
    c.vgrad(0, floor_y, W, bottom, (70, 58, 56), (22, 18, 20))
    c.box(0, floor_y, W, floor_y + 3, (150, 124, 110))
    c.box(0, floor_y + 3, W, floor_y + 5, EDGE)
    for x in range(40, W, 80):
        c.box(x, floor_y + 12, x + 12, floor_y + 18, (255, 168, 60))
        c.box(x - 18, floor_y + 34, x + 30, floor_y + 38, (40, 32, 34))


# ---------------------------------------------------------------------------------------------------------------- mid layers
# MID_LAYOUTS: where the machines stand in each variant. furnace: the x of the middle of the blast furnace (or None); lith: the x of the left of the lithography cabinet (or None); belt:
# the x range of the conveyor (or None) and arm: the x of the robot arm at it; store: the x of the left of the wafer store (or None); inductions: the x of the middle of each induction
# furnace; ladle: the x of the crane's ladle. Nothing crosses x = 0 or x = 1280. A glowing part is drawn by make_leds() where its machine stands.
MID_LAYOUTS = [
    dict(furnace=170, lith=405, belt=(370, 905), arm=600, store=770, inductions=[1030], ladle=700),
    dict(furnace=1110, lith=840, belt=(620, 950), arm=690, store=460, inductions=[170], ladle=330),
    dict(furnace=None, lith=900, belt=None, arm=None, store=1110, inductions=[150, 620], ladle=1000),
]
BELT_Y = 508          # the y of the top of the conveyor belt
PORT_YS = (255, 315, 375)   # the y of the furnace's viewing ports


def blast_furnace(c, cx, floor):
    """A tall riveted furnace: a plinth, banded body, shoulder, stack, pipe, ladder, hazard band, ports and a tap hole."""
    solid_part(c, cx - 112, floor - 40, cx + 112, floor, STEEL, STEEL_LO)
    body = [(cx - 92, floor - 40), (cx - 92, 180), (cx - 62, 130), (cx + 62, 130), (cx + 92, 180), (cx + 92, floor - 40)]
    c.poly([(x - 1.5 if x < cx else x + 1.5, y) for x, y in body], EDGE)
    m = shape_mask(c, lambda d: d.polygon([(x * SS, y * SS) for x, y in body], fill=255))
    c.vgrad(cx - 92, 130, cx + 92, floor - 40, (150, 124, 112), (84, 66, 62), m)
    c.box(cx - 92, 130, cx - 70, floor - 40, (176, 150, 134, 70))
    for y in range(190, floor - 60, 58):                        # the steel bands
        c.box(cx - 94, y, cx + 94, y + 9, (60, 48, 48))
        c.box(cx - 94, y, cx + 94, y + 2, STEEL_HI)
        rivets(c, cx - 82, cx + 82, y + 5, 18)
    solid_part(c, cx - 44, 36, cx + 44, 132, STEEL, STEEL_LO)       # the stack
    solid_part(c, cx - 56, 28, cx + 56, 42, STEEL_HI, STEEL)
    for y in (70, 100):
        c.box(cx - 46, y, cx + 46, y + 5, (60, 48, 48))
    pipe_x = cx + 128
    solid_part(c, cx + 92, 196, pipe_x + 8, 212, STEEL, STEEL_LO)    # the downcomer pipe
    solid_part(c, pipe_x - 8, 196, pipe_x + 10, floor - 6, STEEL, STEEL_LO)
    for y in (226, 330, 440):
        solid_part(c, pipe_x - 11, y, pipe_x + 13, y + 10, STEEL_HI, STEEL)
    solid_part(c, cx - 150, floor - 6, cx - 132, floor, STEEL_HI, STEEL)
    solid_part(c, cx - 118, 210, cx - 104, floor - 40, STEEL_LO, DARK)       # a ladder
    for y in range(220, floor - 50, 16):
        c.box(cx - 118, y, cx - 104, y + 3, STEEL_HI)
    for x in range(cx - 112, cx + 112, 28):                     # the hazard band on the plinth
        c.poly([(x, floor - 40), (x + 14, floor - 40), (x + 28, floor - 26), (x + 14, floor - 26)], HAZARD)
    for py in PORT_YS:                                           # viewing ports
        px = cx
        c.disc(px, py, 17, EDGE)
        c.disc(px, py, 14, (62, 52, 50))
        c.disc(px, py, 10, (26, 14, 10))
    c.box(cx - 36, floor - 100, cx + 36, floor - 40, EDGE, r=2)           # the tap hole: a dark arch
    c.poly([(cx - 33, floor - 40), (cx - 33, floor - 80), (cx - 18, floor - 95), (cx + 18, floor - 95), (cx + 33, floor - 80), (cx + 33, floor - 40)], (28, 12, 8))
    c.box(cx - 40, floor - 104, cx + 40, floor - 98, STEEL_HI)


def conveyor(c, x0, x1, y, floor):
    """A belt on legs with cross braces, rollers, and wafers and chips travelling along it."""
    for x in range(x0 + 20, x1, 90):
        solid_part(c, x, y + 14, x + 12, floor, STEEL, STEEL_LO)
        c.line([(x + 6, y + 30), (x + 96, floor - 4)], (60, 48, 48), 3)
        c.line([(x + 96, y + 30), (x + 6, floor - 4)], (60, 48, 48), 3)
    solid_part(c, x0, y, x1, y + 16, (92, 78, 74), (46, 38, 38), r=6)
    c.box(x0 + 4, y + 1, x1 - 4, y + 4, (150, 124, 110))
    for x in range(x0 + 14, x1 - 8, 22):                          # rollers under the belt
        c.disc(x, y + 11, 4, (30, 24, 26), outline=EDGE)
    rng = random.Random(3)
    x = x0 + 24
    while x < x1 - 30:
        kind = rng.choice(["wafer", "wafer", "chip", "tray"])
        if kind == "wafer":
            c.oval(x, y - 3, 22, 4.5, EDGE)
            c.oval(x, y - 4, 20, 3.4, (200, 190, 200))
            c.oval(x - 5, y - 5, 8, 1.4, (250, 244, 250))
            x += 56
        elif kind == "chip":
            for k in range(3):
                c.box(x + k * 16, y - 12, x + k * 16 + 12, y, EDGE)
                c.box(x + k * 16 + 1, y - 11, x + k * 16 + 11, y - 1, (50, 52, 68))
                for p in range(3):
                    c.box(x + k * 16 + 2 + p * 4, y - 14, x + k * 16 + 4 + p * 4, y - 11, (190, 170, 150))
            x += 66
        else:
            solid_part(c, x, y - 12, x + 40, y, (110, 92, 86), (64, 52, 50))
            for k in range(4):
                c.box(x + 4 + k * 9, y - 9, x + 9 + k * 9, y - 3, (190, 200, 210))
            x += 62


def lithography(c, x0, floor):
    """A cabinet with a window and a tall signal lamp on top."""
    solid_part(c, x0, 372, x0 + 124, floor, STEEL, STEEL_LO)
    c.box(x0 + 12, 392, x0 + 112, 452, EDGE, r=3)
    c.box(x0 + 15, 395, x0 + 109, 449, (18, 28, 44), r=2)
    for k in range(4):
        c.box(x0 + 14, 466 + k * 8, x0 + 110, 470 + k * 8, (50, 40, 40))
    solid_part(c, x0 + 56, 332, x0 + 68, 374, STEEL_HI, STEEL)
    for k, col in enumerate(((120, 30, 24), (120, 90, 20), (24, 90, 44))):
        c.box(x0 + 50, 304 + k * 10, x0 + 74, 312 + k * 10, EDGE)
        c.box(x0 + 52, 305 + k * 10, x0 + 72, 311 + k * 10, col)


def robot_arm(c, bx, floor, belt_y):
    """A two-jointed arm on a base, with a gripper reaching down to the belt."""
    solid_part(c, bx - 34, belt_y - 36, bx + 34, floor, STEEL, STEEL_LO)
    c.box(bx - 30, belt_y - 24, bx + 30, belt_y - 20, HAZARD)
    c.line([(bx, belt_y - 36), (bx + 46, 392)], EDGE, 22)
    c.line([(bx, belt_y - 36), (bx + 46, 392)], (130, 108, 98), 17)
    c.line([(bx + 46, 392), (bx + 112, 430)], EDGE, 18)
    c.line([(bx + 46, 392), (bx + 112, 430)], (150, 124, 112), 13)
    for jx, jy in ((bx, belt_y - 36), (bx + 46, 392), (bx + 112, 430)):
        c.disc(jx, jy, 12, EDGE)
        c.disc(jx, jy, 9, (176, 150, 134))
        c.disc(jx, jy, 4, (60, 48, 48))
    c.box(bx + 108, 430, bx + 116, belt_y - 8, EDGE)
    c.box(bx + 109, 430, bx + 115, belt_y - 9, (130, 108, 98))
    c.poly([(bx + 100, belt_y - 12), (bx + 124, belt_y - 12), (bx + 120, belt_y - 3), (bx + 104, belt_y - 3)], (90, 74, 70), outline=EDGE)


def wafer_store(c, x0, floor):
    """A tall cabinet of slots, each holding a wafer carrier, and a screen on top showing a chip die map."""
    solid_part(c, x0, 340, x0 + 128, floor, STEEL, STEEL_LO)
    for row in range(5):
        for col in range(3):
            x = x0 + 12 + col * 38
            y = 358 + row * 44
            c.box(x, y, x + 32, y + 34, EDGE, r=2)
            c.box(x + 2, y + 2, x + 30, y + 32, (46, 38, 40))
            for k in range(4):
                c.box(x + 4, y + 6 + k * 6, x + 28, y + 8 + k * 6, (170, 160, 172))
    solid_part(c, x0 + 8, 264, x0 + 120, 336, (70, 58, 56), (36, 30, 32))
    c.box(x0 + 14, 270, x0 + 114, 330, (10, 22, 34))
    solid_part(c, x0 + 58, 336, x0 + 70, 344, STEEL_HI, STEEL)


def induction(c, cx, floor):
    """A hopper, a short neck and a squat furnace with a spout; ingots in a stack beside it."""
    hopper = [(cx - 94, 250), (cx + 94, 250), (cx + 44, 336), (cx - 44, 336)]
    c.poly([(x - (2 if x < cx else -2), y) for x, y in hopper], EDGE)
    m = shape_mask(c, lambda d: d.polygon([(x * SS, y * SS) for x, y in hopper], fill=255))
    c.vgrad(cx - 94, 250, cx + 94, 336, (150, 124, 112), (84, 66, 62), m)
    c.box(cx - 96, 246, cx + 96, 258, STEEL_HI)
    c.box(cx - 96, 258, cx + 96, 262, EDGE)
    solid_part(c, cx - 34, 334, cx + 34, 372, STEEL, STEEL_LO)
    solid_part(c, cx - 76, 370, cx + 76, floor - 30, STEEL, STEEL_LO, r=10)
    for y in range(386, floor - 50, 44):
        c.box(cx - 78, y, cx + 78, y + 7, (60, 48, 48))
        rivets(c, cx - 66, cx + 66, y + 3, 22)
    solid_part(c, cx - 96, floor - 34, cx + 96, floor, STEEL_HI, STEEL)
    c.poly([(cx + 76, 420), (cx + 126, 452), (cx + 126, 466), (cx + 76, 446)], EDGE)
    c.poly([(cx + 76, 422), (cx + 122, 452), (cx + 122, 462), (cx + 76, 444)], (110, 90, 84))
    for k in range(3):                                           # a stack of ingots
        for j in range(3 - k):
            x = cx + 118 + k * 20 + j * 40
            c.box(x, floor - 22 - k * 20, x + 38, floor - 4 - k * 20, EDGE)
            c.box(x + 2, floor - 20 - k * 20, x + 36, floor - 6 - k * 20, (170, 120, 90))
            c.box(x + 2, floor - 20 - k * 20, x + 36, floor - 16 - k * 20, (222, 170, 130))


def make_mid_base(variant=0):
    lay = MID_LAYOUTS[variant]
    c = Canvas()
    if lay["furnace"] is not None:
        blast_furnace(c, lay["furnace"], MID_FLOOR)
    if lay["lith"] is not None:
        lithography(c, lay["lith"], MID_FLOOR)
    if lay["belt"]:
        conveyor(c, lay["belt"][0], lay["belt"][1], BELT_Y, MID_FLOOR)
        robot_arm(c, lay["arm"], MID_FLOOR, BELT_Y)
    if lay["store"] is not None:
        wafer_store(c, lay["store"], MID_FLOOR)
    for ix in lay["inductions"]:
        induction(c, ix, MID_FLOOR)
    slab(c, MID_FLOOR)
    return wrap_blur(c.done(), BLUR_MID)


def make_leds(which, variant=0):
    """The glowing parts. a: the metal (tap hole, ports, hopper, ingots). b: the lights of the machines (window, screen, lamps, status LEDs)."""
    lay = MID_LAYOUTS[variant]
    c = Canvas()
    if which == "a":
        if lay["furnace"] is not None:
            glow_at(c, lay["furnace"], 540, 56, 46, MOLTEN, 1.0, HOT)
            for py in PORT_YS:
                glow_at(c, lay["furnace"], py, 22, 22, MOLTEN, 0.9, HOT)
        for ix in lay["inductions"]:
            glow_at(c, ix, 290, 80, 36, MOLTEN, 0.8, HOT)
            glow_at(c, ix + 112, 460, 34, 22, MOLTEN, 0.9, HOT)
            for k in range(3):
                for j in range(3 - k):
                    x = ix + 118 + k * 20 + j * 40
                    if k >= 1:
                        glow_at(c, x + 19, MID_FLOOR - 14 - k * 20, 30, 16, MOLTEN, 0.6, None)
    else:
        lx0 = lay["lith"]
        if lx0 is not None:
            c.box(lx0 + 15, 395, lx0 + 109, 449, CYAN + (255,))
            for k in range(4):
                c.box(lx0 + 19 + k * 22, 405, lx0 + 27 + k * 22, 440, (18, 60, 84, 255))
            for k, col in enumerate((RED, HAZARD, GREEN)):
                glow_at(c, lx0 + 62, 309 + k * 10, 9, 6, col, 1.0, None)
        sx0 = lay["store"]
        if sx0 is not None:
            screen = (sx0 + 14, 270, sx0 + 114, 330)
            c.box(*screen, (24, 120, 150, 255))
            for gx in range(screen[0] + 6, screen[2], 10):
                c.line([(gx, screen[1] + 3), (gx, screen[3] - 3)], CYAN + (255,), 1)
            for gy in range(screen[1] + 6, screen[3], 10):
                c.line([(screen[0] + 3, gy), (screen[2] - 3, gy)], CYAN + (255,), 1)
            c.disc(sx0 + 64, 300, 24, (210, 250, 255, 255))
            for k in range(6):
                c.line([(sx0 + 64 - 24 + k * 9, 280), (sx0 + 64 - 24 + k * 9, 320)], (24, 120, 150, 255), 1)
            for x in (sx0 + 40, sx0 + 78, sx0 + 116):
                glow_at(c, x, 346, 6, 5, GREEN, 0.9, None)
        if lay["belt"]:
            for x in range(lay["belt"][0] + 30, lay["belt"][1] - 20, 46):
                c.box(x, BELT_Y + 5, x + 6, BELT_Y + 9, GREEN + (255,))
            glow_at(c, lay["arm"] + 66, 392, 12, 12, RED, 0.9, None)
    return wrap_blur(c.done(), BLUR_LEDS if which == "a" else 1.6)


# ---------------------------------------------------------------------------------------------------------------- the cables layer
# CEILINGS: for each variant, the x of the hooks of the cable loops, of the lamps and of the support columns.
CEILINGS = [
    dict(loops=(120, 520, 940), lamps=(300, 1180), columns=(60, 1220)),
    dict(loops=(60, 460, 800), lamps=(560, 1000), columns=(400, 900)),
    dict(loops=(200, 640, 980), lamps=(120, 760), columns=(300, 1150)),
]


def make_cables(variant=0):
    """The ceiling: pipes, a hanging cable loop, lamps, support columns, and a crane with a ladle of molten metal."""
    ceiling = CEILINGS[variant]
    c = Canvas()
    for y, h in ((8, 22), (40, 14)):                              # two pipes along the ceiling with flanges
        solid_part(c, 0, y, W, y + h, (130, 106, 98), (64, 52, 50))
        for x in range(60, W, 160):
            c.box(x, y - 4, x + 12, y + h + 4, EDGE)
            c.box(x + 2, y - 3, x + 10, y + h + 3, (180, 156, 140))
    for x0 in ceiling["loops"]:                                    # cables hanging in loops between hooks
        pts = []
        for i in range(41):
            t = i / 40
            pts.append((x0 + 300 * t, 62 + 56 * math.sin(math.pi * t) ** 1.6))
        for off, col, wd in ((0, (28, 22, 24), 7), (2, (92, 76, 70), 3)):
            c.line([(x, y + off) for x, y in pts], col, wd)
    for x in ceiling["lamps"]:                                         # lamps on stems, with a lit cone that is only shade here
        c.box(x - 2, 54, x + 2, 130, EDGE)
        c.poly([(x - 34, 150), (x + 34, 150), (x + 18, 128), (x - 18, 128)], (150, 120, 100), outline=EDGE)
        c.box(x - 28, 148, x + 28, 154, (255, 214, 150))
    for x in ceiling["columns"]:                                          # support columns
        solid_part(c, x - 16, 56, x + 16, H, (118, 98, 92), (60, 50, 50))
        for y in range(120, H, 90):
            c.box(x - 18, y, x + 18, y + 8, EDGE)
            c.box(x - 16, y + 1, x + 16, y + 4, STEEL_HI)
    solid_part(c, 0, 176, W, 196, (118, 98, 92), (58, 48, 48))       # the crane's rail
    c.box(0, 196, W, 202, EDGE)
    for x in range(30, W, 60):
        c.line([(x, 198), (x + 30, 226), (x + 60, 198)], (70, 58, 56), 3)
    tx = MID_LAYOUTS[variant]["ladle"]                                  # the trolley, a chain and the ladle
    solid_part(c, tx - 42, 188, tx + 42, 226, STEEL, STEEL_LO, r=3)
    for wx in (tx - 30, tx + 30):
        c.disc(wx, 188, 8, EDGE)
        c.disc(wx, 188, 5, STEEL_HI)
    for k in range(10):
        c.box(tx - 3, 228 + k * 9, tx + 3, 234 + k * 9, EDGE)
        c.box(tx - 2, 229 + k * 9, tx + 2, 233 + k * 9, (176, 150, 134))
    c.box(tx - 40, 318, tx + 40, 328, EDGE)
    c.poly([(tx - 56, 328), (tx + 56, 328), (tx + 42, 392), (tx - 42, 392)], EDGE)
    c.poly([(tx - 52, 330), (tx + 52, 330), (tx + 39, 389), (tx - 39, 389)], (92, 76, 72))
    c.box(tx - 52, 330, tx + 52, 338, (176, 150, 134))
    c.oval(tx, 332, 46, 6, MOLTEN + (255,))
    c.oval(tx, 331, 30, 3, HOT + (255,))
    for k in range(3):
        c.box(tx - 38 + k * 38, 350, tx - 34 + k * 38, 380, (60, 48, 48))
    return wrap_blur(c.done(), BLUR_NEAR)


# ---------------------------------------------------------------------------------------------------------------- the far layer
# DISTANT_HALLS: for each variant of the far layer, the seed of its windows, the pitch of the roof trusses (it divides 1280), the pitch of the ceiling lamps (a multiple of it), the cooling
# towers (x, top, width) and the x of the thin chimneys.
DISTANT_HALLS = [
    dict(seed=11, truss=160, lamps=320, towers=[(70, 170, 130), (330, 120, 160), (600, 190, 110), (880, 140, 150), (1130, 170, 120)], chimneys=(230, 480, 760, 1010, 1240)),
    dict(seed=12, truss=128, lamps=256, towers=[(40, 200, 110), (280, 100, 170), (560, 160, 120), (850, 210, 100), (1100, 130, 150)], chimneys=(200, 430, 720, 980, 1200)),
    dict(seed=13, truss=320, lamps=640, towers=[(100, 120, 200), (700, 150, 180)], chimneys=(380, 420, 460, 1000, 1040, 1080, 1240)),
]


def make_far(variant=0):
    """A distant hall in warm haze: roof trusses, hot chimneys, cooling towers, furnace silhouettes and a glow on the horizon."""
    hall = DISTANT_HALLS[variant]
    c = Canvas((0, 0, 0, 255))
    c.vgrad(0, 0, W, FAR_FLOOR, (12, 8, 12), (96, 52, 36))
    rng = random.Random(hall["seed"])
    pitch = hall["truss"]
    for x in range(0, W, pitch):                                  # roof trusses
        c.line([(x, 0), (x + pitch // 2, 96), (x + pitch, 0)], (44, 30, 32), 5)
    c.box(0, 96, W, 104, (44, 30, 32))
    for x in range(0, W, hall["lamps"]):                          # ceiling lamps with a warm cone
        cone = Image.new("RGBA", c.im.size, (0, 0, 0, 0))
        ImageDraw.Draw(cone).polygon([((x + 60) * SS, 0), ((x + 260) * SS, 0), ((x + 330) * SS, 300 * SS), ((x - 10) * SS, 300 * SS)], fill=(255, 170, 90, 30))
        c.im.alpha_composite(cone.filter(ImageFilter.GaussianBlur(14 * SS)))
        c.box(x + 60, 0, x + 260, 14, (255, 206, 160))
    sil = (30, 20, 24)
    for x, top, w in hall["towers"]:                                      # furnace stacks and cooling towers
        c.poly([(x, FAR_FLOOR), (x + 16, top + 70), (x + 28, top), (x + w - 28, top), (x + w - 16, top + 70), (x + w, FAR_FLOOR)], sil)
        c.box(x + 26, top - 6, x + w - 26, top, (52, 32, 30))
        c.oval(x + w / 2, top - 6, (w - 52) / 2, 5, (255, 150, 60))
    for x in hall["chimneys"]:                                   # thin chimneys
        c.box(x, 210, x + 22, FAR_FLOOR, sil)
        c.box(x - 3, 204, x + 25, 214, (52, 32, 30))
        c.oval(x + 11, 204, 12, 4, (255, 140, 50))
    for x in range(0, W, 40):                                     # rows of small lit windows on the low sheds
        for y in (452, 474):
            if rng.random() < 0.55:
                c.box(x + 6, y, x + 22, y + 8, (255, 150, 60) if rng.random() < 0.6 else (255, 214, 130))
    c.box(0, 440, W, FAR_FLOOR, (20, 14, 18))
    for x in range(0, W, 40):
        for y in (452, 474, 496):
            if rng.random() < 0.5:
                c.box(x + 6, y, x + 22, y + 8, (255, 150, 60) if rng.random() < 0.6 else (255, 214, 130))
    horizon = Image.new("RGBA", c.im.size, (0, 0, 0, 0))
    ImageDraw.Draw(horizon).rectangle([0, (FAR_FLOOR - 80) * SS, W * SS, FAR_FLOOR * SS], fill=(255, 120, 40, 90))
    c.im.alpha_composite(horizon.filter(ImageFilter.GaussianBlur(30 * SS)))
    c.vgrad(0, FAR_FLOOR, W, H, (46, 34, 34), (12, 9, 11))
    c.box(0, FAR_FLOOR, W, FAR_FLOOR + 3, (120, 90, 80))
    for x in range(40, W, 80):
        c.box(x, FAR_FLOOR + 14, x + 12, FAR_FLOOR + 20, (255, 168, 60))
    return wrap_blur(c.done(), BLUR_FAR)


def picture_name(layer, variant):
    """The file name of a layer's picture number `variant` (0 is the plain name; see LevelBackground.image_name())."""
    return "%s.png" % layer if variant == 0 else "%s_%d.png" % (layer, variant + 1)


def preview(layers):
    """The layers of each variant stacked and tinted the way scripts/level/background.gd does it, the variants side by side, for looking at only."""
    tints = {"far": (0.50, 0.56, 0.74), "mid_base": (0.40, 0.45, 0.62), "mid_leds_a": (0.52, 0.58, 0.78), "mid_leds_b": (0.52, 0.58, 0.78), "cables": (0.46, 0.50, 0.64)}
    out = Image.new("RGB", (W * VARIANTS, H))
    for variant in range(VARIANTS):
        stack = Image.new("RGBA", (W, H), (0, 0, 0, 255))
        for name in ("far", "mid_base", "mid_leds_a", "mid_leds_b", "cables"):
            a = np.asarray(layers[variant][name].convert("RGBA"), np.float32)
            a[..., :3] *= np.array(tints[name], np.float32)
            stack.alpha_composite(Image.fromarray(a.astype(np.uint8), "RGBA"))
        out.paste(stack.convert("RGB"), (W * variant, 0))
    out.save(art_lib.preview_path("foundry_background.png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    all_layers = []
    for variant in range(VARIANTS):
        layers = {"far": make_far(variant).convert("RGB").convert("RGBA"), "mid_base": make_mid_base(variant), "mid_leds_a": make_leds("a", variant), "mid_leds_b": make_leds("b", variant), "cables": make_cables(variant)}
        for name, im in layers.items():
            (im.convert("RGB") if name == "far" else im).save(os.path.join(OUT, picture_name(name, variant)))
        all_layers.append(layers)
    preview(all_layers)
    print("done")


if __name__ == "__main__":
    main()
