"""Generates the background of level 1-4, the reactor core: the hall that powers the data center. A reactor vessel with a glowing core window and the housings of its control rods, racks of
fuel rods, a turbine and its generator, a transformer with its insulators, a round containment door with a wheel, control consoles with green screens. Far away: the containment dome and the
cooling stacks in a green haze. It is scenery only: nothing in it can be touched.

Usage (needs Pillow, numpy):  python tools/art/generate_reactor_background.py [assets/levels/level_01_04/background]

It makes the same five layers as the other halls (far, mid_base, mid_leds_a, mid_leds_b, cables; see scripts/level/background.gd), each 1280 x 700 px, in VARIANTS pictures that the game
lays one after the other (MID_LAYOUTS says what stands where in each); nothing crosses the left or right edge of a picture. The moving things (the core's pulse and the motes rising from it, the
control rods, the turbine shaft, the arcs on the transformer, the warning beacons, steam, the hanging sign) are props (props/props.json, see BackgroundProp): the still layers are drawn
without them. The game tints the layers cool and dim (the TINTS of background.gd), so the colours are drawn brighter. A preview goes to tmp/art_previews/reactor_background.png.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import art_lib
import hall_lib as hl
from hall_lib import Canvas, FAR_FLOOR, H, MID_FLOOR, SS, VARIANTS, W, cylinder, flange, gauge, glow_at, hazard_band, hpipe, ladder, lerp, picture_name, rivets, shape_mask, solid_part, valve, vpipe, wrap_blur

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/levels/level_01_04/background"

EDGE = (5, 12, 10)
STEEL_HI = (176, 218, 194)
STEEL = (88, 132, 110)
STEEL_LO = (42, 70, 58)
DARK = (12, 26, 20)
CONCRETE = (96, 112, 104)
CONCRETE_LO = (54, 66, 60)
GREEN = (90, 255, 150)
CORE = (214, 255, 228)
HAZARD = (255, 206, 60)
RED = (240, 72, 60)
AMBER = (255, 176, 60)
PIPE_GREEN = (62, 150, 98)
PIPE_YELLOW = (206, 174, 62)
hl.use_palette(EDGE, STEEL_HI, STEEL, STEEL_LO, DARK)

# STEAM_Y: the y of the steam header, a pipe along the whole hall behind the machines (the same in every picture, so it joins on): the turbine's steam pipe rises to it.
STEAM_Y = 366

# MID_LAYOUTS: what stands where in each variant: (what, x of its left edge, keyword settings); see the drawing functions. Nothing crosses x = 0 or x = 1280.
MID_LAYOUTS = [
    [("rack", 40, dict(w=150)), ("vessel", 280, dict(w=300, h=370)), ("rack", 690, dict(w=150)), ("door", 960, dict(w=250))],
    [("turbine", 30, dict(length=500)), ("transformer", 600, dict(w=200, h=240)), ("console", 880, dict(w=230)), ("rack", 1130, dict(w=120))],
    [("door", 30, dict(w=220)), ("vessel", 300, dict(w=200, h=330)), ("vessel", 640, dict(w=200, h=330)), ("console", 940, dict(w=200)), ("rack", 1190, dict(w=70))],
]


# ------------------------------------------------------------------------------------------------------------------------------- parts
def trefoil(c, cx, cy, r):
    """The radiation sign: a yellow disc with the three black blades."""
    c.disc(cx, cy, r + 2, EDGE)
    c.disc(cx, cy, r, HAZARD)
    for k in range(3):
        a0 = math.radians(90 + k * 120 - 30)
        pts = [(cx, cy)] + [(cx + r * 0.86 * math.cos(a0 + math.radians(d)), cy - r * 0.86 * math.sin(a0 + math.radians(d))) for d in range(0, 61, 6)]
        c.poly(pts, (20, 20, 20))
    c.disc(cx, cy, r * 0.2, (20, 20, 20))
    c.disc(cx, cy, r * 0.12, HAZARD)


def insulator(c, cx, y0, y1, r=11):
    """A ribbed porcelain insulator with a metal cap: a stack of discs getting smaller towards the top."""
    c.box(cx - r * 0.5 - 1, y0, cx + r * 0.5 + 1, y1, EDGE)
    rib = 0
    for y in range(int(y1) - 6, int(y0) + 14, -9):
        rr = r * (1.0 - 0.18 * rib / max(1, (y1 - y0) / 9))
        c.oval(cx, y, rr + 1, 4.6, EDGE)
        c.oval(cx, y, rr, 3.6, (186, 214, 196))
        c.oval(cx - rr * 0.3, y - 1, rr * 0.5, 1.4, (238, 250, 242))
        rib += 1
    c.box(cx - r * 0.6, y0 - 4, cx + r * 0.6, y0 + 8, EDGE, r=2)
    c.box(cx - r * 0.5, y0 - 3, cx + r * 0.5, y0 + 7, STEEL_HI, r=1)
    c.disc(cx, y0 - 6, 5, EDGE)
    c.disc(cx, y0 - 6, 3.6, STEEL_HI)
    return (cx, y0 - 6)


def vessel(c, x0, floor, w=300, h=370):
    """A reactor vessel on a concrete plinth: a banded steel body with a domed top, five rod housings on it, a round core window, the radiation sign, pipes down both sides and a ladder.
    Returns {window, tubes, vent}: the middle of the core window, the (x, y) of the top of each rod housing, and where it breathes out."""
    cx = x0 + w / 2
    pl_top = floor - 40
    solid_part(c, x0 - 34, pl_top, x0 + w + 34, floor, CONCRETE, CONCRETE_LO)
    hazard_band(c, x0 - 30, x0 + w + 30, pl_top + 18, 9)
    top = pl_top - h
    body = c.mask()
    ImageDraw.Draw(body).rectangle([x0 * SS, (top + 40) * SS, (x0 + w) * SS - 1, pl_top * SS - 1], fill=255)
    c.box(x0 - 1, top + 39, x0 + w + 1, pl_top, EDGE)
    c.hgrad(x0, top + 40, x0 + w * 0.32, pl_top, lerp(STEEL, EDGE, 0.35), STEEL_HI, body)
    c.hgrad(x0 + w * 0.32, top + 40, x0 + w, pl_top, STEEL_HI, lerp(STEEL_LO, EDGE, 0.45), body)
    c.box(x0 + 8, top + 50, x0 + 13, pl_top - 6, (220, 244, 230, 70))
    dome = [(cx + w / 2 * math.cos(math.radians(a)), top + 44 - 54 * math.sin(math.radians(a))) for a in range(0, 181, 5)]
    c.poly([(p[0] + (1.5 if p[0] > cx else -1.5), p[1] - 1.5) for p in dome], EDGE)
    dm = shape_mask(c, lambda d: d.polygon([(px * SS, py * SS) for px, py in dome], fill=255))
    c.hgrad(x0, top - 12, x0 + w * 0.4, top + 44, lerp(STEEL, EDGE, 0.3), STEEL_HI, dm)
    c.hgrad(x0 + w * 0.4, top - 12, x0 + w, top + 44, STEEL_HI, lerp(STEEL_LO, EDGE, 0.5), dm)
    for y in range(int(top) + 80, int(pl_top) - 30, 70):                  # the heavy bands with bolt heads
        c.box(x0 - 2, y, x0 + w + 2, y + 12, lerp(STEEL_LO, EDGE, 0.35))
        c.box(x0 - 2, y, x0 + w + 2, y + 3, STEEL)
        for bx in range(int(x0) + 12, int(x0 + w) - 8, 24):
            c.disc(bx, y + 7, 3.6, EDGE)
            c.disc(bx - 0.6, y + 6.4, 2.6, STEEL_HI)
    tubes = []
    for k in range(-2, 3):                                                # the control rod housings
        tx = cx + k * (w * 0.15)
        ty = top + 44 - 54 * math.sqrt(max(0.0, 1 - ((tx - cx) / (w / 2)) ** 2)) - 6
        vpipe(c, tx, ty - 46, ty + 8, 18)
        c.box(tx - 13, ty - 52, tx + 13, ty - 42, EDGE, r=2)
        c.box(tx - 11, ty - 50, tx + 11, ty - 44, STEEL_HI, r=1)
        c.box(tx - 6, ty - 62, tx + 6, ty - 52, EDGE)                     # the socket the rod comes out of
        tubes.append((tx, ty - 62))
    wy = top + h * 0.5                                                    # the core window
    c.disc(cx, wy, 52, EDGE)
    c.disc(cx, wy, 49, STEEL)
    c.disc(cx - 3, wy - 3, 44, lerp(STEEL, STEEL_HI, 0.5))
    c.disc(cx, wy, 37, EDGE)
    c.disc(cx, wy, 34, (6, 30, 20))
    for a in range(0, 360, 30):
        c.disc(cx + 44 * math.cos(math.radians(a)), wy + 44 * math.sin(math.radians(a)), 2.6, EDGE)
    trefoil(c, x0 + w * 0.2, top + h * 0.75, 17)
    for side in (-1, 1):                                                  # coolant pipes out of the sides and down
        px = x0 + w / 2 + side * (w / 2 + 44)
        hpipe(c, min(px, x0 + w / 2 + side * (w / 2 - 6)), max(px, x0 + w / 2 + side * (w / 2 - 6)), top + h * 0.3, 20, PIPE_GREEN)
        vpipe(c, px, top + h * 0.3, pl_top, 20, PIPE_GREEN)
        flange(c, px - 17, top + h * 0.5, 34, 9)
        valve(c, px, top + h * 0.62 + 20)
    gauge(c, cx - w * 0.28, top + h * 0.28, 14, RED)
    ladder(c, x0 + w - 40, top + 80, pl_top - 4)
    rx = cx + w * 0.3                                                      # a relief pipe on the dome: the steam goes out of it
    ry = top + 44 - 54 * math.sqrt(max(0.0, 1 - ((rx - cx) / (w / 2)) ** 2))
    vpipe(c, rx, ry - 32, ry + 6, 12)
    c.box(rx - 9, ry - 38, rx + 9, ry - 30, EDGE, r=2)
    c.box(rx - 7, ry - 36, rx + 7, ry - 32, STEEL_HI)
    elbows = [(x0 + w / 2 + side * (w / 2 + 44), top + h * 0.3) for side in (-1, 1)]
    return {"window": (cx, wy), "tubes": tubes, "vent": (rx, ry - 40), "joints": elbows[1:]}


def rack(c, x0, floor, w=150, h=300):
    """A rack of fuel rods: a frame with a cage of tall rods, their tips glowing, a crane rail across the top. Returns the (x, y) of each rod tip."""
    top = floor - 16 - h
    solid_part(c, x0 - 6, floor - 16, x0 + w + 6, floor, CONCRETE, CONCRETE_LO)
    for fx in (x0, x0 + w - 10):                                           # uprights
        solid_part(c, fx, top, fx + 10, floor - 16, STEEL, STEEL_LO)
    solid_part(c, x0 - 4, top - 10, x0 + w + 4, top + 4, STEEL, STEEL_LO)
    solid_part(c, x0, floor - 70, x0 + w, floor - 58, STEEL, STEEL_LO)
    for y in range(int(top) + 60, int(floor) - 100, 90):                   # cross braces
        c.line([(x0 + 10, y), (x0 + w - 10, y + 70)], lerp(STEEL_LO, EDGE, 0.3), 3)
        c.line([(x0 + w - 10, y), (x0 + 10, y + 70)], lerp(STEEL_LO, EDGE, 0.3), 3)
    tips = []
    n = max(3, int((w - 24) // 18))
    for i in range(n):
        rx = x0 + 14 + (w - 28) * (i + 0.5) / n
        cylinder(c, rx - 5, top + 20, rx + 5, floor - 70, (170, 206, 186), (96, 134, 116), (30, 52, 42))
        c.box(rx - 5, top + 14, rx + 5, top + 22, EDGE, r=2)
        c.box(rx - 3, top + 15, rx + 3, top + 20, (210, 255, 226), r=1)
        tips.append((rx, top + 17))
    gauge(c, x0 + w / 2, floor - 36, 12, RED)
    return tips


def turbine(c, x0, floor, length=500):
    """A turbine hall set: the steam turbine (a ribbed casing with a window onto the shaft) and, coupled to it, the generator (a fat cylinder with cooling fins and a name plate)."""
    d_t, d_g = 120, 160
    split = x0 + length * 0.55
    base_y = floor - 26
    for sx in (x0 + 40, split - 70, x0 + length - 90):
        solid_part(c, sx, base_y - 14, sx + 40, floor, CONCRETE, CONCRETE_LO)
    ty = base_y - d_t / 2 - 8
    hpipe(c, x0 + 10, split, ty, d_t, STEEL)
    for bx in range(int(x0) + 40, int(split) - 20, 46):                      # the ribs of the casing
        c.box(bx, ty - d_t / 2 - 1, bx + 9, ty + d_t / 2 + 1, lerp(STEEL_LO, EDGE, 0.3))
        c.box(bx, ty - d_t / 2 - 1, bx + 2, ty + d_t / 2 + 1, STEEL)
    c.box(x0 - 4, ty - 26, x0 + 14, ty + 26, EDGE, r=3)                    # bearing housing
    c.box(x0 - 2, ty - 24, x0 + 12, ty + 24, STEEL, r=2)
    vpipe(c, x0 + 110, STEAM_Y, ty - d_t / 2 + 6, 24, PIPE_YELLOW)             # steam in, from the header
    flange(c, x0 + 94, STEAM_Y + 18, 32, 9)
    flange(c, x0 + 94, ty - d_t / 2 - 40, 32, 9)
    wx, wy = x0 + length * 0.28, ty                                           # the window onto the shaft
    c.disc(wx, wy, 30, EDGE)
    c.disc(wx, wy, 27, STEEL_LO)
    c.disc(wx, wy, 22, (8, 24, 18))
    gy = base_y - d_g / 2 - 6                                                 # the generator
    hpipe(c, split - 10, x0 + length, gy, d_g, lerp(STEEL, (120, 140, 160), 0.3))
    for fx in range(int(split) + 20, int(x0 + length) - 30, 12):               # cooling fins
        c.box(fx, gy - d_g / 2 - 7, fx + 4, gy - d_g / 2 + 4, lerp(STEEL_LO, EDGE, 0.3))
    c.box(split + 6, gy - d_g / 2 + 30, split + 22, gy + d_g / 2 - 30, EDGE, r=3)
    c.box(x0 + length - 14, gy - 40, x0 + length, gy + 40, EDGE, r=3)
    c.box(split + length * 0.22 - 34, gy - 18, split + length * 0.22 + 34, gy + 18, EDGE, r=2)
    c.box(split + length * 0.22 - 32, gy - 16, split + length * 0.22 + 32, gy + 16, (190, 216, 204), r=1)
    for k in range(4):
        c.box(split + length * 0.22 - 26, gy - 10 + k * 5, split + length * 0.22 + 26 - (k % 2) * 14, gy - 8 + k * 5, (54, 84, 70))
    hazard_band(c, split + 40, x0 + length - 30, gy + d_g / 2 - 22, 12)
    return {"shaft": (wx, wy), "joints": [(x0 + 110, STEAM_Y + 24), (x0 + 110, ty - d_t / 2 - 34)]}


def transformer(c, x0, floor, w=200, h=240):
    """A big transformer: a ribbed tank with banks of radiator fins at both sides, a conservator tank and three insulators on the top. Returns the tops of the insulators."""
    top = floor - 30 - h
    solid_part(c, x0 - 8, floor - 30, x0 + w + 8, floor, CONCRETE, CONCRETE_LO)
    c.box(x0 - 1, top - 1, x0 + w + 1, floor - 30, EDGE)
    tank = c.mask()
    ImageDraw.Draw(tank).rectangle([x0 * SS, top * SS, (x0 + w) * SS - 1, (floor - 30) * SS - 1], fill=255)
    c.hgrad(x0, top, x0 + w * 0.3, floor - 30, lerp(STEEL, EDGE, 0.3), lerp(STEEL, STEEL_HI, 0.4), tank)
    c.hgrad(x0 + w * 0.3, top, x0 + w, floor - 30, lerp(STEEL, STEEL_HI, 0.4), lerp(STEEL_LO, EDGE, 0.4), tank)
    for rx in range(int(x0) + 14, int(x0 + w) - 8, 18):                      # the ribs
        c.box(rx, top + 6, rx + 3, floor - 36, lerp(STEEL_LO, EDGE, 0.4))
    for side, rx0 in ((-1, x0 - 46), (1, x0 + w + 4)):                        # radiator banks
        c.box(rx0 - 1, top + 36, rx0 + 43, floor - 36, EDGE)
        for fx in range(int(rx0), int(rx0) + 42, 6):
            c.box(fx, top + 38, fx + 3, floor - 38, lerp(STEEL_HI, STEEL, 0.4))
        c.box(rx0, top + 36, rx0 + 42, top + 44, lerp(STEEL, EDGE, 0.2))
        c.box(rx0, floor - 44, rx0 + 42, floor - 36, lerp(STEEL, EDGE, 0.2))
    cons_y = top - 40                                                         # the conservator tank on its brackets
    hpipe(c, x0 + 20, x0 + w - 20, cons_y + 18, 36, STEEL)
    for bx in (x0 + 50, x0 + w - 56):
        c.box(bx, cons_y + 34, bx + 6, top, EDGE)
    tips = [insulator(c, x0 + w * (0.22 + 0.28 * k), top - 78, top + 2, 12) for k in range(3)]
    hazard_band(c, x0 + 6, x0 + w - 6, floor - 52, 10)
    trefoil(c, x0 + w / 2, top + h * 0.45, 15)
    return tips


def console(c, x0, floor, w=230):
    """A control console: a desk with a sloped panel of buttons and three screens, and a tall display above it. Returns the middles of the screens."""
    top = floor - 150
    solid_part(c, x0, floor - 84, x0 + w, floor, STEEL, STEEL_LO)
    c.poly([(x0 - 6, floor - 84), (x0 + w + 6, floor - 84), (x0 + w - 12, top + 40), (x0 + 12, top + 40)], EDGE)
    c.poly([(x0 - 3, floor - 86), (x0 + w + 3, floor - 86), (x0 + w - 14, top + 43), (x0 + 14, top + 43)], lerp(STEEL, STEEL_LO, 0.4))
    for row in range(2):                                                      # buttons
        for i in range(int((w - 40) // 16)):
            col = (RED, AMBER, GREEN, (150, 200, 220))[(i + row) % 4]
            c.box(x0 + 22 + i * 16, floor - 80 + row * 12, x0 + 32 + i * 16, floor - 74 + row * 12, lerp(col, EDGE, 0.45))
    screens = []
    for k in range(3):                                                        # three screens on the panel
        sx = x0 + 16 + k * (w - 32) / 3
        c.box(sx - 2, top + 44, sx + (w - 32) / 3 - 10, top + 84, EDGE, r=2)
        c.box(sx, top + 46, sx + (w - 32) / 3 - 12, top + 82, (6, 26, 18), r=1)
        screens.append((sx + 1, top + 47, sx + (w - 32) / 3 - 13, top + 81))
    solid_part(c, x0 + w / 2 - 40, top - 30, x0 + w / 2 + 40, top + 36, STEEL, STEEL_LO, r=3)     # the tall display
    c.box(x0 + w / 2 - 34, top - 24, x0 + w / 2 + 34, top + 30, (6, 26, 18))
    screens.append((x0 + w / 2 - 33, top - 23, x0 + w / 2 + 33, top + 29))
    return screens


def door(c, x0, floor, w=250):
    """The round containment door in its frame: concentric rings, a ring of bolts, a hand wheel in the middle, hinge blocks, the radiation sign and a warning lamp. Returns the middle of the lamp."""
    top = floor - 330
    solid_part(c, x0, top, x0 + w, floor - 10, CONCRETE, CONCRETE_LO)
    solid_part(c, x0 - 8, floor - 14, x0 + w + 8, floor, STEEL, STEEL_LO)
    hazard_band(c, x0 + 6, x0 + w - 6, top + 8, 12)
    cx, cy, r = x0 + w / 2, top + 168, min(w / 2 - 22, 104)
    c.disc(cx, cy, r + 8, EDGE)
    c.disc(cx, cy, r + 5, STEEL)
    c.disc(cx - 3, cy - 3, r, lerp(STEEL, STEEL_HI, 0.5))
    c.disc(cx, cy, r - 16, lerp(STEEL, STEEL_LO, 0.5))
    c.disc(cx, cy, r - 18, EDGE)
    c.disc(cx, cy, r - 20, lerp(STEEL_LO, STEEL, 0.5))
    for a in range(0, 360, 20):
        c.disc(cx + (r - 8) * math.cos(math.radians(a)), cy + (r - 8) * math.sin(math.radians(a)), 3.4, EDGE)
        c.disc(cx + (r - 8) * math.cos(math.radians(a)) - 0.6, cy + (r - 8) * math.sin(math.radians(a)) - 0.6, 2.4, STEEL_HI)
    for a in range(0, 360, 60):                                               # the hand wheel
        c.line([(cx, cy), (cx + 40 * math.cos(math.radians(a + 20)), cy + 40 * math.sin(math.radians(a + 20)))], EDGE, 8)
        c.line([(cx, cy), (cx + 40 * math.cos(math.radians(a + 20)), cy + 40 * math.sin(math.radians(a + 20)))], STEEL_HI, 4)
    c.disc(cx, cy, 13, EDGE)
    c.disc(cx, cy, 10, STEEL_HI)
    for hy in (cy - 60, cy + 60):
        solid_part(c, x0 + 6, hy - 14, x0 + 26, hy + 14, STEEL, STEEL_LO)
    trefoil(c, cx, top + 56, 20)
    c.box(cx - 14, top + 14, cx + 14, top + 28, EDGE, r=3)
    c.box(cx - 12, top + 16, cx + 12, top + 26, lerp(RED, EDGE, 0.4), r=2)
    return (cx, top + 21)


# ---------------------------------------------------------------------------------------------------------------- the layers
def draw_mid(variant):
    """What stands in the hall in one variant. Returns the canvas and the places the glows and the props need."""
    c = Canvas()
    marks = {"windows": [], "tubes": [], "tips": [], "shafts": [], "arcs": [], "screens": [], "lamps": [], "vents": [], "gauges": [], "joints": []}
    hpipe(c, 0, W, MID_FLOOR - 46, 12, lerp(PIPE_GREEN, STEEL, 0.4))             # a low pipe run behind the machines: the same in every picture, so it joins on
    for x in range(40, W, 160):
        flange(c, x, MID_FLOOR - 54, 10, 16)
    hpipe(c, 0, W, STEAM_Y, 18, lerp(PIPE_YELLOW, STEEL, 0.35))                       # the steam header
    for x in range(100, W, 160):
        flange(c, x, STEAM_Y - 12, 10, 24)
    for what, x, kw in MID_LAYOUTS[variant]:
        if what == "vessel":
            m = vessel(c, x, MID_FLOOR, **kw)
            marks["windows"].append(m["window"])
            marks["tubes"] += m["tubes"]
            marks["vents"].append(m["vent"])
            marks["joints"] += m["joints"]
        elif what == "rack":
            marks["tips"] += rack(c, x, MID_FLOOR, **kw)
        elif what == "turbine":
            m = turbine(c, x, MID_FLOOR, **kw)
            marks["shafts"].append(m["shaft"])
            marks["joints"] += m["joints"]
        elif what == "transformer":
            marks["arcs"].append(transformer(c, x, MID_FLOOR, **kw))
        elif what == "console":
            marks["screens"] += console(c, x, MID_FLOOR, **kw)
        elif what == "door":
            marks["lamps"].append(door(c, x, MID_FLOOR, **kw))
    hl.slab(c, MID_FLOOR, top=(54, 84, 70), bottom=(10, 20, 16), lip=(150, 210, 176), light=(140, 255, 180), rail=(24, 40, 32))
    c.box(0, MID_FLOOR + 5, W, MID_FLOOR + 9, (120, 230, 170, 70))
    return c, marks


def make_mid_base(variant):
    c, marks = draw_mid(variant)
    return wrap_blur(c.done(), hl.BLUR_MID), marks


def make_leds(which, variant, marks):
    """The glowing parts. a: the core windows and the tips of the fuel rods. b: the screens and the status lights."""
    c = Canvas()
    if which == "a":
        for wx, wy in marks["windows"]:
            glow_at(c, wx, wy, 66, 66, GREEN, 1.0, CORE)
        for tx, ty in marks["tips"]:
            glow_at(c, tx, ty, 14, 14, GREEN, 0.9, CORE)
        for tx, ty in marks["tubes"]:
            glow_at(c, tx, ty + 8, 8, 8, GREEN, 0.6)
    else:
        for x0, y0, x1, y1 in marks["screens"]:
            c.box(x0, y0, x1, y1, (60, 220, 130, 255))
            for ly in range(int(y0) + 5, int(y1) - 3, 6):
                c.box(x0 + 4, ly, x0 + 4 + (x1 - x0 - 12) * (0.5 + 0.4 * math.sin(ly * 1.7)), ly + 2, (16, 90, 56, 255))
            glow_at(c, (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 + 8, (y1 - y0) / 2 + 8, GREEN, 0.5)
        for sx, sy in marks["shafts"]:
            glow_at(c, sx, sy, 22, 22, GREEN, 0.5)
    return wrap_blur(c.done(), hl.BLUR_LEDS if which == "a" else 1.6)


# CEILINGS: for each variant: the x of the crane's hanging sign, of the lamps and of the support columns.
CEILINGS = [
    dict(sign=420, lamps=(180, 760), columns=(0, W - 18)),
    dict(sign=900, lamps=(300, 1000), columns=(520, 1120)),
    dict(sign=640, lamps=(120, 900), columns=(780,)),
]


def make_cables(variant):
    """The ceiling: heavy cable bundles with a green sheen, a crane rail with its trolley and hook (the sign that hangs from it is a prop), lamps, and columns with warning bands."""
    c = Canvas()
    ceiling = CEILINGS[variant]
    for y, h in ((6, 22), (36, 12)):
        solid_part(c, 0, y, W, y + h, lerp(STEEL, STEEL_HI, 0.15), STEEL_LO)
        for x in range(40, W, 160):
            c.box(x, y - 4, x + 12, y + h + 4, EDGE)
            c.box(x + 2, y - 3, x + 10, y + h + 3, STEEL_HI)
    for x0, sag, wd in ((60, 90, 12), (420, 70, 14), (760, 100, 11), (1040, 80, 13)):       # fat cable bundles
        x0 = (x0 + variant * 170) % (W - 300)
        pts = [(x0 + 240 * t, 56 + sag * math.sin(math.pi * t) ** 1.4) for t in [i / 40 for i in range(41)]]
        for off, col, w in ((0, (6, 18, 12), wd), (1, (36, 86, 60), wd * 0.55), (-1, (92, 190, 130), wd * 0.2)):
            c.line([(x, y + off) for x, y in pts], col, w)
    solid_part(c, 0, 70, W, 86, lerp(STEEL, STEEL_HI, 0.1), STEEL_LO)                       # the crane's rail
    c.box(0, 86, W, 91, EDGE)
    for x in range(30, W, 60):
        c.line([(x, 88), (x + 30, 108), (x + 60, 88)], lerp(STEEL_LO, EDGE, 0.2), 3)
    tx = ceiling["sign"]
    solid_part(c, tx - 36, 78, tx + 36, 108, STEEL, STEEL_LO, r=3)
    for wx in (tx - 24, tx + 24):
        c.disc(wx, 78, 7, EDGE)
        c.disc(wx, 78, 4, STEEL_HI)
    for x in ceiling["lamps"]:
        c.box(x - 2, 90, x + 2, 140, EDGE)
        c.poly([(x - 30, 162), (x + 30, 162), (x + 16, 140), (x - 16, 140)], (118, 168, 138), outline=EDGE)
        c.box(x - 24, 160, x + 24, 166, (214, 255, 228))
    for x in ceiling["columns"]:
        x0, x1 = (0, 34) if x == 0 else ((W - 18, W) if x >= W - 18 else (x - 16, x + 16))
        solid_part(c, x0, 56, x1, H, (88, 132, 110), (36, 62, 50))
        for y in range(120, H - 20, 180):
            hazard_band(c, x0, x1, y, 12)
        if x0 > 0 and x1 < W:
            trefoil(c, (x0 + x1) / 2, 330, 13)
    return wrap_blur(c.done(), hl.BLUR_NEAR)


def make_far(variant):
    """A distant hall in green haze: the containment dome and cooling stacks with their glow, a pylon line, the roof trusses, a floor that gives back the glow."""
    rng = random.Random(41 + variant)
    c = Canvas((0, 0, 0, 255))
    c.vgrad(0, 0, W, FAR_FLOOR, (4, 14, 12), (30, 86, 64))
    for x in range(0, W, 160):
        c.line([(x, 0), (x + 80, 80), (x + 160, 0)], (16, 44, 34), 5)
    c.box(0, 80, W, 87, (16, 44, 34))
    sil, sil_lit = (12, 34, 26), (28, 72, 54)
    domes = [[(180, 330), (820, 300)], [(520, 330), (1040, 270)], [(120, 290), (700, 340)]][variant]
    for x, dw in domes:                                                          # containment domes
        dw = int(dw * 0.6)
        pts = [(x - dw / 2 + dw * i / 24, FAR_FLOOR - (FAR_FLOOR - 190) * math.sin(math.pi * i / 24) ** 0.6 * 0.9) for i in range(25)]
        c.poly(pts + [(x + dw / 2, FAR_FLOOR), (x - dw / 2, FAR_FLOOR)], sil)
        m = shape_mask(c, lambda d, p=pts, xx=x, ww=dw: d.polygon([(px * SS, py * SS) for px, py in p] + [((xx + ww / 2) * SS, FAR_FLOOR * SS), ((xx - ww / 2) * SS, FAR_FLOOR * SS)], fill=255))
        c.hgrad(x - dw / 2, 190, x + dw / 2, FAR_FLOOR, sil_lit, lerp(sil, EDGE, 0.5), m)
        c.line([(x - dw / 2 + 6, FAR_FLOOR - 90), (x + dw / 2 - 6, FAR_FLOOR - 90)], (18, 52, 40), 3)
    for x in [(60, 300, 520, 760, 1000, 1200), (240, 480, 700, 940, 1160, 40), (100, 360, 600, 880, 1100, 1240)][variant]:        # stacks with a lit rim
        top = 240 + int(rng.random() * 80)
        c.box(x, top, x + 26, FAR_FLOOR, sil)
        c.box(x - 3, top - 6, x + 29, top + 4, sil_lit)
        c.oval(x + 13, top - 6, 14, 4, (120, 255, 170))
    for x in range(0, W, 200):                                                   # a line of pylons
        c.line([(x + 60, FAR_FLOOR), (x + 80, 372), (x + 100, FAR_FLOOR)], (22, 56, 44), 3)
        c.line([(x + 40, 380), (x + 120, 380)], (22, 56, 44), 3)
    c.line([(0, 380), (W, 380)], (30, 70, 56), 2)
    for x in range(0, W, 40):                                                    # lit windows on the low sheds
        for y in (452, 474, 496):
            if rng.random() < 0.45:
                c.box(x + 6, y, x + 22, y + 7, (110, 240, 160) if rng.random() < 0.6 else (214, 255, 228))
    haze = Image.new("RGBA", c.im.size, (0, 0, 0, 0))
    ImageDraw.Draw(haze).rectangle([0, (FAR_FLOOR - 160) * SS, W * SS, FAR_FLOOR * SS], fill=(90, 255, 150, 90))
    c.im.alpha_composite(haze.filter(ImageFilter.GaussianBlur(38 * SS)))
    c.vgrad(0, FAR_FLOOR, W, H, (44, 90, 68), (8, 20, 16))
    c.box(0, FAR_FLOOR, W, FAR_FLOOR + 3, (150, 230, 180))
    for x in range(40, W, 80):
        c.box(x, FAR_FLOOR + 14, x + 12, FAR_FLOOR + 20, (130, 255, 180))
    return wrap_blur(c.done(), hl.BLUR_FAR)


# ----------------------------------------------------------------------------------------------------------------- the moving props
def rod_picture(height=84):
    """A control rod: a slim shaded rod with a bright collar, partly drawn out of its housing."""
    c = Canvas(size=(16, height))
    cylinder(c, 3, 0, 13, height - 4, (190, 226, 204), (100, 140, 120), (30, 52, 42))
    c.box(1, height - 14, 15, height - 6, EDGE, r=2)
    c.box(2, height - 13, 14, height - 8, STEEL_HI, r=1)
    c.box(3, 0, 13, 4, EDGE)
    return c


def shaft_picture(diameter=44):
    """The turbine's shaft seen through its window: a ringed shaft whose bands show it turning."""
    c = Canvas(size=(diameter, diameter))
    r = diameter / 2
    c.disc(r, r, r - 1, (8, 24, 18))
    for k in range(6):
        a = k * math.pi / 3
        c.line([(r + 5 * math.cos(a), r + 5 * math.sin(a)), (r + (r - 3) * math.cos(a), r + (r - 3) * math.sin(a))], (150, 196, 170), 4)
        c.line([(r + 5 * math.cos(a), r + 5 * math.sin(a)), (r + (r - 3) * math.cos(a), r + (r - 3) * math.sin(a))], EDGE, 1.2)
    c.disc(r, r, 7, STEEL)
    c.disc(r, r, 4, STEEL_HI)
    return c


def arc_frames(width, height=96, count=7):
    """Bolts of electricity jumping between the insulator tops (the three tips are at x = 6, width / 2 and width - 6): count pictures, some dark (so it flashes and crackles instead of burning
    steadily), the others a bolt between two neighbours or all the way across, each a different zigzag, drawn as light."""
    rng = random.Random(5)
    xs = (6, width / 2, width - 6)
    plans = [(0, 2), (0, 1), None, (1, 2), (0, 1), (0, 2), None][:count]
    frames = []
    for plan in plans:
        c = Canvas((0, 0, 0, 0), size=(width, height))
        for _ in range(0 if plan is None else 2):
            x0, x1 = xs[plan[0]], xs[plan[1]]
            n = 7
            lift = 30 if plan == (0, 2) else 18
            pts = [(x0, height - 10)]
            for i in range(1, n):
                pts.append((x0 + (x1 - x0) * i / n, height - 10 - lift * math.sin(math.pi * i / n) + rng.uniform(-9, 9)))
            pts.append((x1, height - 10))
            c.line(pts, (80, 190, 255, 150), 8)
            c.line(pts, (170, 225, 255, 230), 3.4)
            c.line(pts, (255, 255, 255, 255), 1.4)
        frames.append(c.done())
    return frames


def sign_picture():
    """The radiation sign hanging on two chains from the crane (the picture's top is where it hangs)."""
    c = Canvas(size=(70, 96))
    for cx in (14, 56):
        for y in range(0, 36, 6):
            c.box(cx - 2, y, cx + 2, y + 5, EDGE)
            c.box(cx - 1, y, cx + 1, y + 4, STEEL_HI)
    solid_part(c, 6, 34, 64, 90, (214, 176, 56), (150, 118, 30), r=3)
    trefoil(c, 35, 60, 17)
    return c


def make_props(variants_marks):
    """Everything that moves in this hall, from where the machines stand (`variants_marks`: the marks of draw_mid for each variant)."""
    sheet = hl.PropSheet(OUT)
    pulse = hl.glow_picture(150, GREEN)
    rod = rod_picture()
    shaft = shaft_picture()
    beam = hl.beam_picture(170, 40, AMBER)
    lamp = hl.glow_picture(40, AMBER)
    sign = sign_picture()
    for v, marks in enumerate(variants_marks):
        for i, (wx, wy) in enumerate(marks["windows"]):
            sheet.add("core_%d_%d" % (v, i), "mid", v, (wx, wy), "pulse", pulse, additive=True, low=0.45, high=1.0, period=2.8, grow=0.1, phase=i * 0.9)
            sheet.add("motes_%d_%d" % (v, i), "mid", v, (wx, wy - 150), "rise", None, additive=True, amount=10, lifetime=3.2, speed=[14, 34], direction=[0, -1], spread=24, scale=[0.12, 0.26],
                      gravity=[0, -4], width=150, tint=[0.55, 1.0, 0.7, 0.8])
        for i, (tx, ty) in enumerate(marks["tubes"]):
            sheet.add("rod_%d_%d" % (v, i), "mid", v, (tx, ty - 28), "slide", rod, by=[0, -26], period=7.5 + (i % 3) * 1.6, phase=i * 1.3)
        for i, (sx, sy) in enumerate(marks["shafts"]):
            sheet.add("shaft_%d_%d" % (v, i), "mid", v, (sx, sy), "spin", shaft, speed=12.0)
        for i, tips in enumerate(marks["arcs"]):
            width = int(tips[2][0] - tips[0][0])
            frames = arc_frames(width)
            sheet.add("arc_%d_%d" % (v, i), "mid", v, ((tips[0][0] + tips[2][0]) / 2, tips[0][1] - 38), "frames", hl.frame_strip(frames), additive=True, frames=len(frames), fps=14.0, blur_radius=0.5)
            for k, (tx, ty) in enumerate(tips):                                          # sparks thrown off each terminal, and falling back
                sheet.add("sparks_%d_%d_%d" % (v, i, k), "mid", v, (tx, ty - 4), "rise", None, additive=True, texture="spark_blue", amount=12, lifetime=0.8, explosiveness=0.5,
                          speed=[80, 190], direction=[0, -1], spread=80, scale=[0.3, 0.6], gravity=[0, 420], width=6, tint=[1.0, 1.0, 1.0, 1.0], phase=k * 0.23 + i)
        for i, (lx, ly) in enumerate(marks["lamps"]):
            sheet.add("beacon_%d_%d" % (v, i), "mid", v, (lx, ly), "sweep", beam, additive=True, speed=2.8)
            sheet.add("beacon_lamp_%d_%d" % (v, i), "mid", v, (lx, ly), "pulse", lamp, additive=True, low=0.7, high=1.0, period=1.2, grow=0.1)
        for i, (jx, jy) in enumerate(marks["joints"]):                                          # steam leaking from flanged joints, in short hissing puffs
            sheet.add("leak_%d_%d" % (v, i), "mid", v, (jx, jy), "rise", None, additive=True, amount=5, lifetime=1.3, speed=[22, 46], direction=[0.35 if i % 2 else -0.35, -1], spread=24,
                      scale=[0.32, 0.7], gravity=[0, -14], width=18, tint=[0.78, 1.0, 0.86, 0.22], phase=i * 0.37)
        for i, (vx, vy) in enumerate(marks["vents"]):
            sheet.add("steam_%d_%d" % (v, i), "mid", v, (vx, vy), "rise", None, additive=True, amount=6, lifetime=2.8, speed=[14, 30], direction=[0, -1], spread=24, scale=[0.5, 1.0],
                      gravity=[0, -6], width=24, tint=[0.78, 1.0, 0.86, 0.14])
        sheet.add("sign_%d" % v, "cables", v, (CEILINGS[v]["sign"], 110 + 48), "sway", sign, angle=7.0, period=5.2, pivot=[0, -48])
    sheet.save()
    return sheet


def main():
    os.makedirs(OUT, exist_ok=True)
    all_layers, all_marks = [], []
    for v in range(VARIANTS):
        mid, marks = make_mid_base(v)
        layers = {"far": make_far(v).convert("RGB").convert("RGBA"), "mid_base": mid, "mid_leds_a": make_leds("a", v, marks), "mid_leds_b": make_leds("b", v, marks), "cables": make_cables(v)}
        for name, im in layers.items():
            (im.convert("RGB") if name == "far" else im).save(os.path.join(OUT, picture_name(name, v)))
        all_layers.append(layers)
        all_marks.append(marks)
    sheet = make_props(all_marks)
    hl.preview(all_layers, sheet, "reactor_background.png")
    print("done")


if __name__ == "__main__":
    main()
