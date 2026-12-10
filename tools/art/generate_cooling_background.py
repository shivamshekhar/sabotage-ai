"""Generates the background of level 1-2, the cooling plant: the hall that keeps the data center cold. Tall coolant tanks with a glowing sight glass and a ladder, long heat exchangers on
saddles, pump sets (motor, coupling guard, a housing you can see the impeller turning in), radiator banks with a fan on top, manifolds of valves and pressure gauges, pipe racks overhead, a
wet floor that gives back the lights. Far away: cooling towers and tank farms in blue haze. It is scenery only: nothing in it can be touched.

Usage (needs Pillow, numpy):  python tools/art/generate_cooling_background.py [assets/levels/level_01_02/background]

It makes the same five layers as the other halls (far, mid_base, mid_leds_a, mid_leds_b, cables; see scripts/level/background.gd), each 1280 x 700 px, in VARIANTS pictures that the game
lays one after the other (MID_LAYOUTS says what stands where in each); nothing crosses the left or right edge of a picture except the long pipes, which run straight on in all of them.
The moving things (bubbles in the tanks, fans, pump impellers, gauge needles, steam, drips) are props (props/props.json, see BackgroundProp): the still layers are drawn without them. The game
tints the layers cool and dim (the TINTS of background.gd), so the colours are drawn brighter. A preview goes to tmp/art_previews/cooling_background.png.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

import art_lib
import hall_lib as hl
from hall_lib import Canvas, FAR_FLOOR, H, MID_FLOOR, SS, VARIANTS, W, cylinder, flange, gauge, glow_at, hazard_band, hpipe, ladder, lerp, picture_name, rivets, shape_mask, solid_part, valve, vpipe, wrap_blur

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/levels/level_01_02/background"

EDGE = (7, 14, 20)
STEEL_HI = (170, 214, 226)
STEEL = (92, 138, 158)
STEEL_LO = (46, 76, 96)
DARK = (18, 34, 46)
WATER = (44, 168, 214)
WATER_DEEP = (16, 84, 128)
FOAM = (214, 248, 255)
CYAN = (110, 236, 255)
AMBER = (255, 196, 70)
RED = (232, 78, 66)
GREEN = (84, 232, 140)
PIPE_BLUE = (70, 130, 190)
PIPE_YELLOW = (214, 178, 66)
hl.use_palette(EDGE, STEEL_HI, STEEL, STEEL_LO, DARK)

# PIPE_RUNS: the long pipes of the pipe rack that run straight across every picture (y, thickness, colour): they are in all of them at the same place, so they join.
PIPE_RUNS = [(176, 22, PIPE_BLUE), (208, 16, STEEL), (234, 12, PIPE_YELLOW)]

# MID_LAYOUTS: what stands where in each variant. Each item is (what, x of its left edge, keyword settings); see the drawing functions. `floor` is MID_FLOOR for all.
MID_LAYOUTS = [
    [("tank", 60, dict(w=170, h=330, level=0.64)), ("pump", 330, {}), ("exchanger", 520, dict(length=380)), ("radiator", 990, dict(w=210, h=300))],
    [("radiator", 40, dict(w=210, h=300)), ("manifold", 330, dict(pipes=4)), ("tank", 620, dict(w=170, h=330, level=0.5)), ("tank", 840, dict(w=150, h=290, level=0.72)), ("pump", 1030, {})],
    [("exchanger", 30, dict(length=380)), ("pump", 470, {}), ("manifold", 640, dict(pipes=3)), ("tank", 900, dict(w=190, h=330, level=0.58)), ("tank", 1130, dict(w=100, h=260, level=0.8))],
]
SIGHT_W = 24            # width of a tank's sight glass
HEADER_Y = 380          # the y of the header pipe behind the machines that pump risers and exchanger nozzles join (the same in every picture)


# ------------------------------------------------------------------------------------------------------------------------------- parts
def tank(c, x0, floor, w=170, h=370, level=0.6):
    """A coolant tank: plinth, banded steel body with a domed top, sight glass showing the water, ladder, pipe and valve. Returns the sight glass box (x0, y0, x1, y1) and the water level y."""
    cx = x0 + w / 2
    top = floor - 26 - h
    solid_part(c, x0 - 10, floor - 26, x0 + w + 10, floor, STEEL, STEEL_LO)
    hazard_band(c, x0 - 8, x0 + w + 8, floor - 14, 8)
    body = c.mask()
    ImageDraw.Draw(body).rectangle([x0 * SS, (top + 8) * SS, (x0 + w) * SS - 1, (floor - 26) * SS - 1], fill=255)
    c.box(x0 - 1, top + 7, x0 + w + 1, floor - 26, EDGE)
    c.hgrad(x0, top + 8, x0 + w * 0.34, floor - 26, lerp(STEEL, EDGE, 0.35), STEEL_HI, body)
    c.hgrad(x0 + w * 0.34, top + 8, x0 + w, floor - 26, STEEL_HI, lerp(STEEL_LO, EDGE, 0.4), body)
    c.box(x0 + 6, top + 14, x0 + 10, floor - 30, (214, 238, 244, 80))
    dome = [(x0 + w / 2 + w / 2 * math.cos(math.radians(a)), top + 12 - 26 * math.sin(math.radians(a))) for a in range(0, 181, 6)]
    c.poly([(p[0] + (1.5 if p[0] > cx else -1.5), p[1] - 1) for p in dome], EDGE)
    dm = shape_mask(c, lambda d: d.polygon([(px * SS, py * SS) for px, py in dome], fill=255))
    c.hgrad(x0, top - 16, x0 + w * 0.4, top + 12, lerp(STEEL, EDGE, 0.3), STEEL_HI, dm)
    c.hgrad(x0 + w * 0.4, top - 16, x0 + w, top + 12, STEEL_HI, lerp(STEEL_LO, EDGE, 0.4), dm)
    for y in range(int(top) + 60, int(floor) - 60, 84):               # the welded bands
        c.box(x0 - 1, y, x0 + w + 1, y + 8, lerp(STEEL_LO, EDGE, 0.3))
        c.box(x0 - 1, y, x0 + w + 1, y + 2, STEEL)
        rivets(c, x0 + 8, x0 + w - 8, y + 5, 16)
    # the sight glass: a slot with the water in it
    gx0 = cx + w * 0.12
    gy0, gy1 = top + 50, floor - 70
    c.box(gx0 - 4, gy0 - 4, gx0 + SIGHT_W + 4, gy1 + 4, EDGE, r=3)
    c.box(gx0 - 2, gy0 - 2, gx0 + SIGHT_W + 2, gy1 + 2, STEEL, r=2)
    c.box(gx0, gy0, gx0 + SIGHT_W, gy1, (10, 26, 38))
    water_y = gy1 - (gy1 - gy0) * level
    c.vgrad(gx0, water_y, gx0 + SIGHT_W, gy1, WATER, WATER_DEEP)
    c.box(gx0, water_y, gx0 + SIGHT_W, water_y + 2, FOAM)
    c.box(gx0 + 3, gy0 + 2, gx0 + 6, gy1 - 2, (255, 255, 255, 60))            # the glass's reflection
    for ty in range(int(gy0) + 10, int(gy1) - 4, 20):                          # the scale beside it
        c.box(gx0 + SIGHT_W + 6, ty, gx0 + SIGHT_W + 14, ty + 2, EDGE)
    gauge(c, x0 + w * 0.3, top + 70, 13)
    ladder(c, x0 + 12, top + 40, floor - 28)
    # outlet low on the right: pipe, flange, valve, and on the top a vent pipe
    vpipe(c, x0 + w + 22, floor - 150, floor - 26, 14, PIPE_BLUE)
    hpipe(c, x0 + w - 2, x0 + w + 22, floor - 150, 14, PIPE_BLUE)
    flange(c, x0 + w + 9, floor - 70, 26, 8)
    valve(c, x0 + w + 22, floor - 110)
    vpipe(c, cx, top - 52, top - 8, 12)
    flange(c, cx - 13, top - 30, 26, 8)
    c.box(cx - 10, top - 58, cx + 10, top - 50, EDGE)
    return (gx0, gy0, gx0 + SIGHT_W, gy1), water_y, (cx, top - 58)


def exchanger(c, x0, floor, length=380, d=112):
    """A shell-and-tube heat exchanger on two saddles: a long banded cylinder with flanged heads, nozzles on top and a name plate. Returns the x of its two nozzles."""
    y0 = floor - 28 - d
    for sx in (x0 + 50, x0 + length - 76):
        solid_part(c, sx, y0 + d - 10, sx + 26, floor, STEEL, STEEL_LO)
        c.poly([(sx - 10, floor), (sx + 36, floor), (sx + 26, y0 + d - 10), (sx, y0 + d - 10)], STEEL_LO, outline=EDGE)
    hpipe(c, x0 + 20, x0 + length - 20, y0 + d / 2, d, STEEL)
    for bx in (x0 + 20, x0 + length - 20):                                       # flanged heads
        c.box(bx - 9, y0 - 8, bx + 9, y0 + d + 8, EDGE, r=3)
        c.box(bx - 7, y0 - 6, bx + 7, y0 + d + 6, STEEL, r=2)
        c.box(bx - 7, y0 - 6, bx + 7, y0 - 3, STEEL_HI)
        for by in range(int(y0) + 6, int(y0 + d), 16):
            c.disc(bx, by, 2.2, EDGE)
    c.box(x0 + 8, y0 + 18, x0 + 22, y0 + d - 18, EDGE, r=3)                      # end cap domes
    c.box(x0 + length - 22, y0 + 18, x0 + length - 8, y0 + d - 18, EDGE, r=3)
    for bx in range(int(x0 + 80), int(x0 + length - 70), 54):                    # the bands round the shell
        c.box(bx, y0 - 1, bx + 8, y0 + d + 1, lerp(STEEL_LO, EDGE, 0.3))
        c.box(bx, y0 - 1, bx + 2, y0 + d + 1, STEEL)
    nozzles = (x0 + 110, x0 + length - 120)
    for nx in nozzles:
        vpipe(c, nx, HEADER_Y, y0 + 4, 22, PIPE_BLUE)
        flange(c, nx - 19, y0 - 34, 38, 8)
        flange(c, nx - 19, HEADER_Y + 22, 38, 8)
    c.box(x0 + length / 2 - 40, y0 + d / 2 - 12, x0 + length / 2 + 40, y0 + d / 2 + 12, EDGE, r=2)       # name plate
    c.box(x0 + length / 2 - 38, y0 + d / 2 - 10, x0 + length / 2 + 38, y0 + d / 2 + 10, (186, 210, 220), r=1)
    for k in range(4):
        c.box(x0 + length / 2 - 30, y0 + d / 2 - 6 + k * 4, x0 + length / 2 + 30 - (k % 2) * 16, y0 + d / 2 - 4 + k * 4, (60, 80, 96))
    return nozzles, HEADER_Y - 10


def pump(c, x0, floor):
    """A pump set: a base frame, an electric motor with cooling fins, a yellow coupling guard, and the pump housing with a round window to the impeller (a prop turns in it)."""
    solid_part(c, x0, floor - 18, x0 + 190, floor, STEEL, STEEL_LO)                  # the frame
    for fx in (x0 + 10, x0 + 170):
        c.box(fx, floor - 26, fx + 10, floor - 18, EDGE)
    motor = (x0 + 6, floor - 104, x0 + 96, floor - 20)
    hpipe(c, motor[0], motor[2], (motor[1] + motor[3]) / 2, motor[3] - motor[1], lerp(STEEL, PIPE_BLUE, 0.35))
    for fx in range(int(motor[0]) + 10, int(motor[2]) - 6, 8):                        # cooling fins
        c.box(fx, motor[1] - 2, fx + 2, motor[3] + 2, lerp(STEEL_LO, EDGE, 0.35))
    c.box(motor[0] - 6, motor[1] + 10, motor[0], motor[3] - 10, EDGE)
    c.box(motor[0] + 24, motor[1] - 14, motor[0] + 52, motor[1] - 2, EDGE, r=2)       # terminal box
    c.box(motor[0] + 26, motor[1] - 12, motor[0] + 50, motor[1] - 4, STEEL)
    c.box(x0 + 96, floor - 86, x0 + 122, floor - 38, EDGE, r=2)                        # the coupling guard
    c.box(x0 + 98, floor - 84, x0 + 120, floor - 40, (232, 192, 64), r=1)
    for gy in range(int(floor) - 80, int(floor) - 42, 8):
        c.box(x0 + 98, gy, x0 + 120, gy + 2, (150, 118, 30))
    cx, cy = x0 + 152, floor - 62                                                   # the housing
    c.disc(cx, cy, 52, EDGE)
    c.disc(cx, cy, 49, STEEL)
    c.disc(cx - 4, cy - 4, 44, lerp(STEEL, STEEL_HI, 0.45))
    c.disc(cx, cy, 38, STEEL_LO)
    c.disc(cx, cy, 33, (6, 16, 24))                                                 # the window
    for a in range(0, 360, 45):
        c.disc(cx + 44 * math.cos(math.radians(a)), cy + 44 * math.sin(math.radians(a)), 2.2, EDGE)
    vpipe(c, cx, HEADER_Y, cy - 48, 20, PIPE_BLUE)
    flange(c, cx - 17, cy - 110, 34, 8)
    flange(c, cx - 17, HEADER_Y + 22, 34, 8)
    hpipe(c, cx + 44, cx + 72, cy, 20, PIPE_BLUE)                                        # the outlet turns down into the low pipe run
    vpipe(c, cx + 64, cy - 10, MID_FLOOR - 40, 16, PIPE_BLUE)
    flange(c, cx + 52, cy + 28, 24, 8)
    return (cx, cy)


# PLENUM: the height of the box on top of a radiator that holds its fan. FAN_OPENING: the radius of the round opening the fan turns in (the fan prop is a little smaller than it).
PLENUM = 98
FAN_OPENING = 36


def radiator(c, x0, floor, w=210, h=300):
    """A radiator bank: a frame full of thin fins, header pipes down both sides joined to it, a top plenum with a bolted round shroud and the fan opening in it (a prop turns in it) and louvres.
    Returns the middle of the fan."""
    y0 = floor - 24 - h
    solid_part(c, x0 - 8, floor - 24, x0 + w + 8, floor, STEEL, STEEL_LO)
    c.box(x0 - 1, y0 - 1, x0 + w + 1, floor - 24, EDGE)
    fins = c.mask()
    ImageDraw.Draw(fins).rectangle([x0 * SS, (y0 + PLENUM) * SS, (x0 + w) * SS - 1, (floor - 24) * SS - 1], fill=255)
    c.hgrad(x0, y0 + PLENUM, x0 + w, floor - 24, lerp(STEEL_LO, EDGE, 0.4), lerp(STEEL, EDGE, 0.2), fins)
    for fx in range(int(x0) + 8, int(x0 + w) - 6, 6):                                # the fins
        c.box(fx, y0 + PLENUM + 2, fx + 3, floor - 26, lerp(STEEL_HI, STEEL, 0.4))
        c.box(fx + 3, y0 + PLENUM + 2, fx + 4, floor - 26, EDGE)
    for ty in range(int(y0) + PLENUM + 36, int(floor) - 40, 56):                       # tube plates across the fins
        c.box(x0, ty, x0 + w, ty + 6, lerp(STEEL, EDGE, 0.3))
        c.box(x0, ty, x0 + w, ty + 1, STEEL_HI)
    top_stub, bottom_stub = y0 + PLENUM + 22, floor - 52
    for side, hx in ((-1, x0 - 16), (1, x0 + w + 4)):                                  # header pipes, each joined to the frame at the top and at the bottom
        vpipe(c, hx + 6, top_stub - 6, floor - 40, 14, PIPE_BLUE)
        for sy in (top_stub, bottom_stub):
            hpipe(c, min(hx + 6, x0 if side < 0 else x0 + w), max(hx + 6, x0 if side < 0 else x0 + w), sy, 11, PIPE_BLUE)
        flange(c, hx - 4, y0 + PLENUM + 50, 20, 8)
        flange(c, hx - 4, floor - 90, 20, 8)
    solid_part(c, x0 - 4, y0, x0 + w + 4, y0 + PLENUM, STEEL, STEEL_LO, r=4)             # the plenum
    for lx0 in (x0 + 12, x0 + w - 12 - 44):                                              # louvres at the sides of the shroud
        for ly in range(int(y0) + 22, int(y0) + PLENUM - 18, 8):
            c.box(lx0, ly, lx0 + 44, ly + 3, lerp(STEEL_LO, EDGE, 0.55))
            c.box(lx0, ly + 3, lx0 + 44, ly + 4, lerp(STEEL_HI, STEEL, 0.5))
    fcx, fcy = x0 + w / 2, y0 + PLENUM / 2
    c.disc(fcx, fcy, FAN_OPENING + 16, EDGE)                                           # the shroud: a bolted ring round the opening
    c.disc(fcx, fcy, FAN_OPENING + 13, STEEL)
    c.disc(fcx - 2, fcy - 2, FAN_OPENING + 9, lerp(STEEL, STEEL_HI, 0.4))
    c.disc(fcx, fcy, FAN_OPENING + 4, STEEL_LO)
    for a in range(0, 360, 30):
        c.disc(fcx + (FAN_OPENING + 9) * math.cos(math.radians(a)), fcy + (FAN_OPENING + 9) * math.sin(math.radians(a)), 2.0, EDGE)
    c.disc(fcx, fcy, FAN_OPENING + 1, EDGE)                                            # the recess the fan turns in
    c.disc(fcx, fcy, FAN_OPENING - 1, (6, 16, 24))
    return (fcx, fcy)


def manifold(c, x0, floor, pipes=4):
    """A manifold: pipes of different colours that hang from the header run behind the machines (HEADER_Y), each joined to it by a flanged tee, with a valve and a gauge, down to a base.
    Returns the gauges' centres and the places its joints are (where it can leak steam)."""
    gauges, joints = [], []
    width = pipes * 52 + 30
    colors = [PIPE_BLUE, PIPE_YELLOW, STEEL, (150, 70, 70)]
    for i in range(pipes):
        px = x0 + 40 + i * 52
        col = colors[i % len(colors)]
        vpipe(c, px, HEADER_Y, floor, 18, col)
        flange(c, px - 14, HEADER_Y + 14, 28, 8)                                       # the joint with the header
        flange(c, px - 14, floor - 36, 28, 8)
        valve(c, px, HEADER_Y + 62, RED if i % 2 == 0 else AMBER)
        gauge(c, px, HEADER_Y + 124, 14)
        gauges.append((px, HEADER_Y + 124))
        joints.append((px, HEADER_Y + 18))
        c.box(px - 10, floor - 12, px + 10, floor, EDGE)
    solid_part(c, x0 - 4, floor - 12, x0 + width + 4, floor, STEEL, STEEL_LO)
    return gauges, joints


# ---------------------------------------------------------------------------------------------------------------- the layers
def draw_mid(variant):
    """The racks of machinery of one variant on the floor. Returns the places the moving parts and glows need."""
    c = Canvas()
    marks = {"sight": [], "fans": [], "impellers": [], "gauges": [], "nozzles": [], "vents": [], "joints": []}
    hpipe(c, 0, W, MID_FLOOR - 44, 12, lerp(PIPE_BLUE, STEEL, 0.4))                     # a low pipe run behind the machines: the same height in every picture, so it joins on
    for x in range(40, W, 160):
        flange(c, x, MID_FLOOR - 52, 10, 16)
    hpipe(c, 0, W, HEADER_Y, 20, lerp(PIPE_BLUE, STEEL, 0.25))                           # and a header higher up that the pumps, the exchangers' nozzles and the manifolds join
    for x in range(100, W, 160):
        flange(c, x, HEADER_Y - 14, 10, 28)
    for what, x, kw in MID_LAYOUTS[variant]:
        if what == "tank":
            sight, water_y, vent = tank(c, x, MID_FLOOR, **kw)
            marks["sight"].append((sight, water_y))
            marks["vents"].append(vent)
        elif what == "exchanger":
            nozzles, top = exchanger(c, x, MID_FLOOR, **kw)
            marks["nozzles"] += [(nx, top) for nx in nozzles]
            marks["joints"] += [(nx, HEADER_Y + 26) for nx in nozzles[1:]]
        elif what == "pump":
            marks["impellers"].append(pump(c, x, MID_FLOOR))
            marks["joints"].append((marks["impellers"][-1][0], HEADER_Y + 22))
        elif what == "radiator":
            marks["fans"].append(radiator(c, x, MID_FLOOR, **kw))
        elif what == "manifold":
            gauges, joints = manifold(c, x, MID_FLOOR, **kw)
            marks["gauges"] += gauges
            marks["joints"] += joints[::2]                                # (a leak at every other tee)
    # the floor: a wet slab with a gloss strip, drain grates and the lights along it
    hl.slab(c, MID_FLOOR, top=(60, 96, 116), bottom=(14, 26, 36), lip=(190, 232, 244), light=(150, 235, 255), rail=(26, 44, 58))
    c.box(0, MID_FLOOR + 5, W, MID_FLOOR + 9, (110, 190, 220, 90))                       # (the wet floor)
    return c, marks


def make_mid_base(variant):
    c, marks = draw_mid(variant)
    return wrap_blur(c.done(), hl.BLUR_MID), marks


def make_leds(which, variant, marks):
    """The glowing parts. a: the water in the sight glasses and the gauge rims. b: the status lights of the pumps, manifolds and radiators."""
    c = Canvas()
    if which == "a":
        for (gx0, gy0, gx1, gy1), water_y in marks["sight"]:
            c.box(gx0, water_y, gx1, gy1, CYAN + (255,))
            glow_at(c, (gx0 + gx1) / 2, (water_y + gy1) / 2, 26, (gy1 - water_y) / 2 + 12, CYAN, 0.9)
        for gx, gy in marks["gauges"]:
            glow_at(c, gx, gy, 12, 12, FOAM, 0.5)
    else:
        for cx, cy in marks["impellers"]:
            glow_at(c, cx - 126, cy + 36, 6, 5, GREEN, 0.9)
            glow_at(c, cx - 112, cy + 36, 6, 5, AMBER, 0.8)
        for fx, fy in marks["fans"]:
            glow_at(c, fx - 70, fy + 26, 6, 5, GREEN, 0.9)
        for (nx, ny) in marks["nozzles"]:
            glow_at(c, nx, ny - 8, 7, 6, RED, 0.9)
    return wrap_blur(c.done(), hl.BLUR_LEDS if which == "a" else 1.6)


# CEILINGS: for each variant: the x of the hanging pipe loops, of the lamps, and of the support columns (the first variant has one at each edge, like the other halls).
CEILINGS = [
    dict(loops=(90, 520, 880), lamps=(300, 800), columns=(0, W - 18)),
    dict(loops=(40, 450, 900), lamps=(200, 700, 1100), columns=(330, 960)),
    dict(loops=(150, 620, 1000), lamps=(420, 900), columns=(640,)),
]


def make_cables(variant):
    """The ceiling: two big pipes along it with flanges, the pipe rack's long runs, hanging hoses, lamps and columns. (Drips fall from it: props.)"""
    c = Canvas()
    for y, d, col in PIPE_RUNS:                                                      # the pipe rack: the same in every picture, so it runs on
        hpipe(c, 0, W, y, d, col)
        for x in range(80, W, 160):
            flange(c, x, y - d / 2 - 3, 12, d + 6)
    for x in range(0, W, 160):                                                        # hangers: from the ceiling to the first run, and clamps that hold the runs together
        c.box(x + 74, 56, x + 80, PIPE_RUNS[0][0] - PIPE_RUNS[0][1] / 2, EDGE)
        c.box(x + 75, 56, x + 77, PIPE_RUNS[0][0] - PIPE_RUNS[0][1] / 2, STEEL_HI)
        for (y0_, d0, _), (y1_, d1, _) in zip(PIPE_RUNS, PIPE_RUNS[1:]):
            c.box(x + 72, y0_ + d0 / 2, x + 82, y1_ - d1 / 2, EDGE)
            c.box(x + 74, y0_ + d0 / 2, x + 80, y1_ - d1 / 2, STEEL)
    for y, h in ((8, 24), (42, 14)):                                                  # two ceiling pipes
        solid_part(c, 0, y, W, y + h, lerp(STEEL, STEEL_HI, 0.2), STEEL_LO)
        for x in range(60, W, 160):
            c.box(x, y - 4, x + 12, y + h + 4, EDGE)
            c.box(x + 2, y - 3, x + 10, y + h + 3, STEEL_HI)
    ceiling = CEILINGS[variant]
    for x0 in ceiling["loops"]:                                                       # hoses hanging in loops
        pts = [(x0 + 280 * t, 64 + 70 * math.sin(math.pi * t) ** 1.5) for t in [i / 40 for i in range(41)]]
        for off, col, wd in ((0, (14, 28, 38), 8), (2, (66, 126, 156), 3)):
            c.line([(x, y + off) for x, y in pts], col, wd)
    for x in ceiling["lamps"]:                                                        # lamps on stems
        c.box(x - 2, 52, x + 2, 120, EDGE)
        c.poly([(x - 34, 144), (x + 34, 144), (x + 18, 120), (x - 18, 120)], (110, 170, 192), outline=EDGE)
        c.box(x - 28, 142, x + 28, 148, (214, 248, 255))
    for x in ceiling["columns"]:                                                      # support columns with hazard bands
        solid_part(c, x - 16 if x > 0 else 0, 56, x + 16 if x > 0 else 34, H, (92, 138, 158), (40, 66, 84))
        for y in range(120, H - 20, 180):
            hazard_band(c, (x - 16 if x > 0 else 0), (x + 16 if x > 0 else 34), y, 12)
    return wrap_blur(c.done(), hl.BLUR_NEAR)


# TOWERS: the cooling towers and tank farms of the far layer for each variant: (x, top, width, kind).
TOWERS = [
    [(60, 150, 190, "tower"), (380, 250, 140, "tank"), (640, 130, 210, "tower"), (960, 240, 150, "tank"), (1180, 190, 80, "stack")],
    [(30, 220, 130, "tank"), (260, 140, 200, "tower"), (560, 230, 160, "tank"), (840, 160, 190, "tower"), (1120, 240, 120, "tank")],
    [(80, 180, 100, "stack"), (260, 150, 210, "tower"), (600, 250, 170, "tank"), (900, 150, 200, "tower"), (1170, 200, 90, "stack")],
]


def make_far(variant):
    """A distant hall in blue haze: cooling towers, tank farms and stacks with steam, ceiling lights, a pipe bridge and a wet floor that mirrors the lights."""
    rng = random.Random(31 + variant)
    c = Canvas((0, 0, 0, 255))
    c.vgrad(0, 0, W, FAR_FLOOR, (8, 20, 34), (40, 96, 128))
    sil, sil_lit = (18, 44, 62), (34, 78, 102)
    for x in range(0, W, 160):                                                         # roof trusses
        c.line([(x, 0), (x + 80, 80), (x + 160, 0)], (22, 54, 76), 5)
    c.box(0, 80, W, 87, (22, 54, 76))
    for x in range(0, W, 320):                                                         # ceiling lamps with a cool cone
        cone = Image.new("RGBA", c.im.size, (0, 0, 0, 0))
        ImageDraw.Draw(cone).polygon([((x + 60) * SS, 0), ((x + 260) * SS, 0), ((x + 330) * SS, 320 * SS), ((x - 10) * SS, 320 * SS)], fill=(170, 230, 255, 30))
        from PIL import ImageFilter
        c.im.alpha_composite(cone.filter(ImageFilter.GaussianBlur(14 * SS)))
        c.box(x + 60, 0, x + 260, 12, (214, 244, 255))
    for x, top, w, kind in TOWERS[variant]:
        if kind == "tower":                                                            # a hyperbolic cooling tower
            pts = [(x, FAR_FLOOR), (x + w * 0.1, top + (FAR_FLOOR - top) * 0.55), (x + w * 0.22, top), (x + w * 0.78, top), (x + w * 0.9, top + (FAR_FLOOR - top) * 0.55), (x + w, FAR_FLOOR)]
            c.poly(pts, sil)
            m = shape_mask(c, lambda d, p=pts: d.polygon([(px * SS, py * SS) for px, py in p], fill=255))
            c.hgrad(x, top, x + w, FAR_FLOOR, sil_lit, lerp(sil, EDGE, 0.5), m)
            c.oval(x + w / 2, top, w * 0.28, 7, (120, 180, 206))
        elif kind == "tank":
            c.box(x, top + 14, x + w, FAR_FLOOR, sil, r=4)
            c.oval(x + w / 2, top + 14, w / 2, 14, sil_lit)
            c.box(x + w * 0.2, top + 40, x + w * 0.3, FAR_FLOOR - 20, (60, 130, 160, 120))
        else:                                                                           # a thin stack
            c.box(x, top, x + w * 0.4, FAR_FLOOR, sil)
            c.box(x - 3, top - 6, x + w * 0.4 + 3, top + 4, sil_lit)
    c.box(0, 380, W, 392, (30, 70, 96))                                                  # the pipe bridge across the hall
    for x in range(40, W, 200):
        c.box(x, 392, x + 8, FAR_FLOOR, (26, 58, 80))
    for x in range(0, W, 40):                                                            # small lit windows and gauges on the low sheds
        for y in (452, 474, 496):
            if rng.random() < 0.5:
                c.box(x + 6, y, x + 22, y + 7, (120, 222, 250) if rng.random() < 0.6 else (200, 245, 255))
    haze = Image.new("RGBA", c.im.size, (0, 0, 0, 0))
    ImageDraw.Draw(haze).rectangle([0, (FAR_FLOOR - 120) * SS, W * SS, FAR_FLOOR * SS], fill=(130, 214, 244, 90))
    from PIL import ImageFilter
    c.im.alpha_composite(haze.filter(ImageFilter.GaussianBlur(34 * SS)))
    c.vgrad(0, FAR_FLOOR, W, H, (60, 112, 138), (10, 22, 32))                           # the wet floor, with a gloss
    c.box(0, FAR_FLOOR, W, FAR_FLOOR + 3, (170, 226, 244))
    for x in range(40, W, 80):
        c.box(x, FAR_FLOOR + 14, x + 12, FAR_FLOOR + 20, (150, 235, 255))
    return wrap_blur(c.done(), hl.BLUR_FAR)


# ----------------------------------------------------------------------------------------------------------------- the moving props
def impeller_picture(diameter=64, vanes=7):
    """A pump impeller: curved vanes round a hub, in a dark casing."""
    c = Canvas(size=(diameter, diameter))
    r = diameter / 2
    c.disc(r, r, r - 1, (6, 16, 24))
    for k in range(vanes):
        a0 = k * 2 * math.pi / vanes
        pts = [(r + (6 + t * (r - 7)) * math.cos(a0 + 1.1 * t), r + (6 + t * (r - 7)) * math.sin(a0 + 1.1 * t)) for t in np.linspace(0, 1, 12)]
        c.line(pts, lerp(STEEL, STEEL_HI, 0.5), 3.4)
        c.line(pts, EDGE, 1.0)
    c.disc(r, r, 8, STEEL)
    c.disc(r, r, 5, STEEL_HI)
    c.disc(r, r, 2, EDGE)
    return c


def needle_picture(length=22):
    """A gauge needle, pivot in the middle of the picture (it swings round it)."""
    c = Canvas(size=(length * 2 + 4, length * 2 + 4))
    m = length + 2
    c.poly([(m - 1.5, m), (m, m - length), (m + 1.5, m)], (232, 70, 60), outline=EDGE)
    c.disc(m, m, 3, EDGE)
    c.disc(m, m, 1.6, STEEL_HI)
    return c


def bubble_strip(width=SIGHT_W, height=120):
    """Rising bubbles in a sight glass, drawn as tiny soft discs: the picture a bubbles prop is tinted from (its particles use the shared puff; this is the faint sheen over the water)."""
    c = Canvas((0, 0, 0, 0), size=(width, height))
    for i in range(6):
        c.disc(5 + (i * 7) % (width - 8), 14 + i * (height - 28) / 5, 1.6 + (i % 3) * 0.6, (214, 248, 255, 200))
    return c


def make_props(variants_marks):
    """Everything that moves in this hall, from where the machines stand (`variants_marks`: the marks of draw_mid for each variant)."""
    sheet = hl.PropSheet(OUT)
    fan = hl.fan_picture(FAN_OPENING * 2 - 6)
    imp = impeller_picture()
    needle = needle_picture()
    for v, marks in enumerate(variants_marks):
        for i, (fx, fy) in enumerate(marks["fans"]):
            sheet.add("fan_%d_%d" % (v, i), "mid", v, (fx, fy), "spin", fan, speed=9.0 + i, phase=i * 0.3)
            sheet.add("steam_fan_%d_%d" % (v, i), "mid", v, (fx, fy - 30), "rise", None, additive=True, amount=7, lifetime=2.6, speed=[16, 34], direction=[0, -1], spread=18, scale=[0.5, 1.0],
                      gravity=[0, -6], width=60, tint=[0.78, 0.94, 1.0, 0.16])
        for i, (cx, cy) in enumerate(marks["impellers"]):
            sheet.add("impeller_%d_%d" % (v, i), "mid", v, (cx, cy), "spin", imp, speed=-14.0)
        for i, (gx, gy) in enumerate(marks["gauges"]):
            sheet.add("needle_%d_%d" % (v, i), "mid", v, (gx, gy), "sway", needle, angle=38.0, period=3.4 + 0.5 * (i % 3), pivot=[0, 0], phase=i * 0.7)
        for i, ((gx0, gy0, gx1, gy1), water_y) in enumerate(marks["sight"]):
            sheet.add("bubbles_%d_%d" % (v, i), "mid", v, ((gx0 + gx1) / 2, gy1 - 6), "rise", None, additive=True, amount=9, lifetime=2.2, speed=[(gy1 - water_y) / 2.4, (gy1 - water_y) / 2.0], direction=[0, -1], spread=6,
                      scale=[0.16, 0.3], width=gx1 - gx0 - 8, tint=[0.8, 0.97, 1.0, 0.8])
        for i, (nx, ny) in enumerate(marks["nozzles"]):
            sheet.add("steam_nozzle_%d_%d" % (v, i), "mid", v, (nx, ny), "rise", None, additive=True, amount=6, lifetime=2.4, speed=[14, 30], direction=[0, -1], spread=22, scale=[0.5, 1.0],
                      gravity=[0, -8], width=26, tint=[0.8, 0.94, 1.0, 0.14])
        for i, (jx, jy) in enumerate(marks["joints"]):                                          # steam leaking from flanged joints, in short hissing puffs
            sheet.add("leak_%d_%d" % (v, i), "mid", v, (jx, jy), "rise", None, additive=True, amount=5, lifetime=1.3, speed=[22, 46], direction=[0.35 if i % 2 else -0.35, -1], spread=24,
                      scale=[0.32, 0.7], gravity=[0, -14], width=18, tint=[0.86, 0.96, 1.0, 0.22], phase=i * 0.37)
        for i, (vx, vy) in enumerate(marks["vents"]):
            sheet.add("steam_vent_%d_%d" % (v, i), "mid", v, (vx, vy), "rise", None, additive=True, amount=5, lifetime=2.8, speed=[12, 26], direction=[0, -1], spread=26, scale=[0.4, 0.8],
                      gravity=[0, -6], width=14, tint=[0.84, 0.96, 1.0, 0.12])
        for i, x in enumerate(CEILINGS[v]["loops"]):                                          # condensation dripping from the hose loops
            sheet.add("drip_%d_%d" % (v, i), "cables", v, (x + 140, 134), "rise", None, additive=True, amount=3, lifetime=1.1, speed=[10, 30], direction=[0, 1], spread=4, scale=[0.1, 0.18],
                      gravity=[0, 640], width=60, tint=[0.7, 0.92, 1.0, 0.9])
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
    hl.preview(all_layers, sheet, "cooling_background.png")
    print("done")


if __name__ == "__main__":
    main()
