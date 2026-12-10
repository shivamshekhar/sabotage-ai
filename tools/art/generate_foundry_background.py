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
import hall_lib
import hall_lib as hl
from hall_lib import Canvas, glow_at, lerp, picture_name, rivets, shape_mask, slab, solid_part, wrap_blur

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


hall_lib.use_palette(EDGE, STEEL_HI, STEEL, STEEL_LO, DARK)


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


# BELT_HOOD: the width of the housing at an end of the belt that the wafers go into and come out of (so they never end in thin air).
BELT_HOOD = 30
# ARM_SPAN: how far (left, right) of the robot arm's base the arm reaches over the belt as it swings from side to side. The wafers do not ride there (the arm picks them up and puts them down).
ARM_SPAN = (-130, 130)


def belt_pieces(lay):
    """The stretches of the belt the wafers ride on, as (x0, x1) pairs: the belt between its two housings, less whatever is in front of it (the robot arm, the wafer store, an induction furnace), because a prop is
    drawn over the still picture: it must stop where something covers the belt, so that the wafers look to go behind it. Also returns which ends have a housing (False where the belt ends under something)."""
    x0, x1 = lay["belt"]
    covers = [(lay["arm"] + ARM_SPAN[0], lay["arm"] + ARM_SPAN[1])]
    if lay["store"] is not None:
        covers.append((lay["store"], lay["store"] + 128))
    covers += [(ix - 96, ix + 96) for ix in lay["inductions"]]
    hoods = [not any(a <= x0 + BELT_HOOD and b >= x0 for a, b in covers), not any(a <= x1 and b >= x1 - BELT_HOOD for a, b in covers)]
    pieces = [(x0 + (BELT_HOOD if hoods[0] else 0), x1 - (BELT_HOOD if hoods[1] else 0))]
    for a, b in sorted(covers):
        pieces = [seg for (s, e) in pieces for seg in ((s, min(e, a)), (max(s, b), e)) if seg[1] - seg[0] > 8]
    return pieces, hoods


def conveyor(c, x0, x1, y, floor, hoods=(True, True)):
    """A belt on legs with cross braces and rollers (what rides on it is a prop: belt_items())."""
    for x in range(x0 + 20, x1, 90):
        solid_part(c, x, y + 14, x + 12, floor, STEEL, STEEL_LO)
        c.line([(x + 6, y + 30), (x + 96, floor - 4)], (60, 48, 48), 3)
        c.line([(x + 96, y + 30), (x + 6, floor - 4)], (60, 48, 48), 3)
    solid_part(c, x0, y, x1, y + 16, (92, 78, 74), (46, 38, 38), r=6)
    c.box(x0 + 4, y + 1, x1 - 4, y + 4, (150, 124, 110))
    for x in range(x0 + 14, x1 - 8, 22):                          # rollers under the belt
        c.disc(x, y + 11, 4, (30, 24, 26), outline=EDGE)
    for side, has in zip((0, 1), hoods):                          # the housings at the ends, with a slot at the belt
        if has:
            hx = x0 - 2 if side == 0 else x1 - BELT_HOOD + 2
            solid_part(c, hx, y - 38, hx + BELT_HOOD, y + 4, (118, 98, 92), (64, 52, 50), r=3)
            c.box(hx + (BELT_HOOD - 6 if side == 0 else 0), y - 18, hx + (BELT_HOOD if side == 0 else 6), y - 1, EDGE)
            rivets(c, hx + 6, hx + BELT_HOOD - 6, y - 30, 12)


# BELT_PERIOD: the width of the strip of wafers, chips and trays that rides the conveyor (a prop, see make_props): it repeats, so the belt never runs empty.
BELT_PERIOD = 360
BELT_PICTURE_H = 30         # its height; the belt's top is BELT_BASE px from the top of the strip
BELT_BASE = 26


def belt_items():
    """The wafers, chips and trays on the belt, one period of them (they stay inside it, so the strip repeats without a join)."""
    c = Canvas(size=(BELT_PERIOD, BELT_PICTURE_H))
    y = BELT_BASE

    def wafer(x):
        c.oval(x, y - 3, 22, 4.5, EDGE)
        c.oval(x, y - 4, 20, 3.4, (200, 190, 200))
        c.oval(x - 5, y - 5, 8, 1.4, (250, 244, 250))

    def chips(x):
        for k in range(3):
            c.box(x + k * 16, y - 12, x + k * 16 + 12, y, EDGE)
            c.box(x + k * 16 + 1, y - 11, x + k * 16 + 11, y - 1, (50, 52, 68))
            for p in range(3):
                c.box(x + k * 16 + 2 + p * 4, y - 14, x + k * 16 + 4 + p * 4, y - 11, (190, 170, 150))

    def tray(x):
        solid_part(c, x, y - 12, x + 40, y, (110, 92, 86), (64, 52, 50))
        for k in range(4):
            c.box(x + 4 + k * 9, y - 9, x + 9 + k * 9, y - 3, (190, 200, 210))

    wafer(32)
    chips(78)
    tray(150)
    wafer(238)
    wafer(292)
    return c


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


def robot_base(c, bx, floor, belt_y):
    """The pedestal of the robot arm, with its hazard stripe. (The arm itself turns on it: it is a prop made of parts, see arm_parts().)"""
    solid_part(c, bx - 34, belt_y - 36, bx + 34, floor, STEEL, STEEL_LO)
    c.box(bx - 30, belt_y - 24, bx + 30, belt_y - 20, HAZARD)


# ARM_JOINTS: the joints of the robot arm with it pointing right, as (right, up) px from its base joint: the base, the elbow and the wrist. The arm is a `linkage` prop made of parts (see arm_parts()):
# two links, three joints, the gripper's rod and its plate, so that turning it round its base never makes it paper thin (a link gets shorter, not thinner).
ARM_JOINTS = [(0, 0), (46, 80), (112, 42)]
ARM_LINKS = [((130, 108, 98), 17, 22), ((150, 124, 112), 13, 18)]       # the colour, the width and the width with its outline of each link
ARM_ROD = 70                # the length of the gripper's rod, down from the wrist


def link_picture(index):
    """One link of the arm: a rod as long as the link at full reach with a dark outline and a light stripe along it (the arm stretches it between two joints)."""
    color, width, outer = ARM_LINKS[index]
    (ax, ay), (bx, by) = ARM_JOINTS[index], ARM_JOINTS[index + 1]
    length = round(math.hypot(bx - ax, by - ay))
    c = Canvas(size=(length, outer))
    c.box(0, 0, length, outer, EDGE)
    c.box(0, (outer - width) / 2, length, (outer + width) / 2, color)
    c.box(0, (outer - width) / 2, length, (outer - width) / 2 + 3, lerp(color, (255, 240, 225), 0.35))
    return c, length


def joint_picture(lamp=False):
    """A joint of the arm: a round hub with a dark ring (the elbow has a red lamp on it)."""
    c = Canvas(size=(26, 26))
    c.disc(13, 13, 12, EDGE)
    c.disc(13, 13, 9, (176, 150, 134))
    c.disc(13, 13, 4, (60, 48, 48))
    if lamp:
        c.disc(17, 9, 3.2, (255, 90, 80))
        c.disc(17, 9, 1.6, (255, 200, 190))
    return c


def rod_picture():
    c = Canvas(size=(8, ARM_ROD))
    c.box(0, 0, 8, ARM_ROD, EDGE)
    c.box(1, 0, 7, ARM_ROD - 1, (130, 108, 98))
    return c


def plate_picture():
    c = Canvas(size=(24, 10))
    c.poly([(0, 0), (24, 0), (20, 9), (4, 9)], (90, 74, 70), outline=EDGE)
    return c


def arm_parts(sheet):
    """Draw the pictures of the arm's parts into the prop sheet and return the parts in the order they are drawn (see BackgroundProp, kind linkage)."""
    parts = []
    for index in range(2):
        picture, length = link_picture(index)
        parts.append({"link": [index, index + 1], "length": length, "picture": sheet.save_picture("arm_link_%d" % (index + 1), picture)})
    hub, elbow_hub = sheet.save_picture("arm_joint", joint_picture()), sheet.save_picture("arm_joint_lamp", joint_picture(True))
    for joint in range(3):
        parts.append({"joint": joint, "picture": elbow_hub if joint == 1 else hub})
    parts.append({"joint": 2, "offset": [0, ARM_ROD / 2], "picture": sheet.save_picture("arm_rod", rod_picture())})
    parts.append({"joint": 2, "offset": [0, ARM_ROD + 0.5], "picture": sheet.save_picture("arm_plate", plate_picture())})
    return parts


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
    c.box(cx - 96, 252, cx + 96, 262, STEEL)                         # the front lip of the hopper; its round mouth is drawn over it (we look a little down into it)
    c.box(cx - 96, 252, cx + 96, 255, STEEL_HI)
    c.oval(cx, 250, 99, 13, EDGE)
    c.oval(cx, 249, 96, 11, STEEL_HI)
    c.oval(cx, 250, 88, 8, (28, 14, 10))                              # the inside, and the molten metal filling it (the glow layer and the props make it shine)
    c.oval(cx, 251, 82, 6, (176, 74, 22))
    c.oval(cx - 14, 250, 44, 3, (255, 166, 64))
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
    c.box(cx + 120, floor - 22, cx + 154, floor - 18, (255, 150, 60))      # the ingot the stream falls on is hot


def make_mid_base(variant=0):
    lay = MID_LAYOUTS[variant]
    c = Canvas()
    if lay["furnace"] is not None:
        blast_furnace(c, lay["furnace"], MID_FLOOR)
    if lay["lith"] is not None:
        lithography(c, lay["lith"], MID_FLOOR)
    if lay["belt"]:
        conveyor(c, lay["belt"][0], lay["belt"][1], BELT_Y, MID_FLOOR, belt_pieces(lay)[1])
        robot_base(c, lay["arm"], MID_FLOOR, BELT_Y)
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
            glow_at(c, ix, 250, 96, 14, MOLTEN, 0.9, HOT)                                    # the molten metal in the hopper's mouth
            glow_at(c, ix + 124, 460, 26, 18, MOLTEN, 0.9, HOT)                              # the spout's tip
            glow_at(c, ix + 138, MID_FLOOR - 24, 30, 12, MOLTEN, 0.9, HOT)                   # the ingot the stream falls on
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
    return wrap_blur(c.done(), BLUR_LEDS if which == "a" else 1.6)


# ---------------------------------------------------------------------------------------------------------------- the cables layer
# CEILINGS: for each variant, the x of the hooks of the cable loops, of the lamps and of the support columns.
CEILINGS = [
    dict(loops=(120, 520, 940), lamps=(300, 1180), columns=(60, 1220)),
    dict(loops=(60, 460, 800), lamps=(560, 1000), columns=(400, 900)),
    dict(loops=(200, 640, 980), lamps=(120, 760), columns=(300, 1150)),
]


def lamp_picture():
    """A lamp on its stem (the picture's top is where it hangs from): a prop that sways a little."""
    c = Canvas(size=(80, 110))
    c.box(38, 2, 42, 78, EDGE)
    c.poly([(6, 98), (74, 98), (58, 76), (22, 76)], (150, 120, 100), outline=EDGE)
    c.box(12, 96, 68, 102, (255, 214, 150))
    return c


def ladle_picture():
    """The crane's trolley, its chain and the ladle of molten metal under it (the picture's top is the trolley's wheels): a prop that rides the rail."""
    c = Canvas(size=(130, 224))
    tx = 65

    def y(v):
        return v - 184
    solid_part(c, tx - 42, y(188), tx + 42, y(226), STEEL, STEEL_LO, r=3)
    for wx in (tx - 30, tx + 30):
        c.disc(wx, y(188), 8, EDGE)
        c.disc(wx, y(188), 5, STEEL_HI)
    for k in range(10):
        c.box(tx - 3, y(228 + k * 9), tx + 3, y(234 + k * 9), EDGE)
        c.box(tx - 2, y(229 + k * 9), tx + 2, y(233 + k * 9), (176, 150, 134))
    c.box(tx - 40, y(318), tx + 40, y(328), EDGE)
    c.poly([(tx - 56, y(328)), (tx + 56, y(328)), (tx + 42, y(392)), (tx - 42, y(392))], EDGE)
    c.poly([(tx - 52, y(330)), (tx + 52, y(330)), (tx + 39, y(389)), (tx - 39, y(389))], (92, 76, 72))
    c.box(tx - 52, y(330), tx + 52, y(338), (176, 150, 134))
    c.oval(tx, y(332), 46, 6, MOLTEN + (255,))
    c.oval(tx, y(331), 30, 3, HOT + (255,))
    for k in range(3):
        c.box(tx - 38 + k * 38, y(350), tx - 34 + k * 38, y(380), (60, 48, 48))
    return c


LADLE_SPAN = 320            # how far the ladle rides along the rail and back
LADLE_TOP = 184             # where the top of its picture is on the layer (y)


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
    for x in ceiling["columns"]:                                          # support columns
        solid_part(c, x - 16, 56, x + 16, H, (118, 98, 92), (60, 50, 50))
        for y in range(120, H, 90):
            c.box(x - 18, y, x + 18, y + 8, EDGE)
            c.box(x - 16, y + 1, x + 16, y + 4, STEEL_HI)
    solid_part(c, 0, 176, W, 196, (118, 98, 92), (58, 48, 48))       # the crane's rail
    c.box(0, 196, W, 202, EDGE)
    for x in range(30, W, 60):
        c.line([(x, 198), (x + 30, 226), (x + 60, 198)], (70, 58, 56), 3)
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


# STREAM_SIZE: the size (px) of one picture of the stream of molten metal that pours from the induction furnace's spout, and STREAM_FRAMES how many there are (they run in a loop).
STREAM_SIZE = (26, 118)
STREAM_FRAMES = 8


def stream_frames():
    """A stream of molten metal falling, as pictures that loop: a white-hot core with an orange edge, bright bands running down it, a little thicker at the bottom where it speeds up and a wobble
    from one picture to the next. Drawn as light."""
    w, h = STREAM_SIZE
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    frames = []
    for n in range(STREAM_FRAMES):
        phase = n / STREAM_FRAMES
        sway = 0.9 * np.sin(yy / h * 5.0 + phase * 2 * np.pi)
        half = 4.6 + 3.4 * (yy / h) ** 1.3                                       # the stream is thinner at the top (the spout) and thickens as it falls
        across = np.clip(1.0 - np.abs(xx - w / 2.0 - sway) / (half * 1.5), 0, 1)
        core = np.clip(1.0 - np.abs(xx - w / 2.0 - sway) / (half * 0.6), 0, 1) ** 1.2
        bands = 0.72 + 0.28 * np.sin((yy / h * 4.0 - phase) * 2 * np.pi)       # bright bands that move down it, and repeat after STREAM_FRAMES pictures
        fade_in = np.clip(yy / 6.0, 0, 1)                                         # (it leaves the spout without a hard edge)
        a = np.clip(across * bands * fade_in, 0, 1)
        r = np.full_like(a, 255)
        g = 150 + 100 * core
        b = 40 + 150 * core ** 2
        rgba = np.dstack([r, g, b, a * 240]).astype(np.uint8)
        frames.append(Image.fromarray(rgba, "RGBA"))
    return frames


def make_props():
    """Everything that moves in this hall: the ladle on its crane (dripping), the lamps that sway, the wafers on the belt, smoke from the chimneys, embers at the furnaces."""
    sheet = hl.PropSheet(OUT)
    lamp = lamp_picture()
    ladle = ladle_picture()
    items = belt_items()
    for v in range(VARIANTS):
        lay = MID_LAYOUTS[v]
        lx = lay["ladle"]
        sheet.add("ladle_%d" % v, "cables", v, (lx - LADLE_SPAN / 2, LADLE_TOP + 112), "slide", ladle, by=[LADLE_SPAN, 0], period=26.0, phase=v * 4.0)
        sheet.add("ladle_drip_%d" % v, "cables", v, (lx - LADLE_SPAN / 2, LADLE_TOP + 214), "rise", None, additive=True, by=[LADLE_SPAN, 0], period=26.0, phase=v * 4.0, amount=4, lifetime=1.0,
                  speed=[4, 14], direction=[0, 1], spread=8, scale=[0.12, 0.22], gravity=[0, 520], width=60, tint=[1.0, 0.62, 0.2, 0.9])
        for i, x in enumerate(CEILINGS[v]["lamps"]):
            sheet.add("lamp_%d_%d" % (v, i), "cables", v, (x, 107), "sway", lamp, angle=3.0, period=6.5 + i, pivot=[0, -53], phase=i * 1.7)
        if lay["belt"]:
            sheet.add("arm_%d" % v, "mid", v, (lay["arm"], BELT_Y - 36), "linkage", None, joints=[list(j) for j in ARM_JOINTS], parts=arm_parts(sheet), range=[0, 160], period=9.0, phase=v * 2.0)
            for i, (px0, px1) in enumerate(belt_pieces(lay)[0]):
                sheet.add("belt_%d_%d" % (v, i), "mid", v, ((px0 + px1) / 2, BELT_Y - BELT_BASE + BELT_PICTURE_H / 2), "scroll", items, width=px1 - px0, speed=34.0, offset=px0 - lay["belt"][0])
        if lay["furnace"] is not None:
            fx = lay["furnace"]
            sheet.add("tap_embers_%d" % v, "mid", v, (fx, 548), "rise", None, additive=True, amount=7, lifetime=1.4, speed=[24, 60], direction=[0, -1], spread=32, scale=[0.1, 0.2], gravity=[0, -16],
                      width=44, tint=[1.0, 0.66, 0.24, 0.9])
            sheet.add("stack_smoke_%d" % v, "mid", v, (fx, 26), "rise", None, additive=True, amount=6, lifetime=3.6, speed=[16, 30], direction=[0, -1], spread=16, scale=[0.9, 1.7], gravity=[8, -4],
                      width=60, tint=[0.95, 0.56, 0.3, 0.12])
        for i, ix in enumerate(lay["inductions"]):
            pool = hl.glow_picture(120, MOLTEN).resize((190, 26))
            sheet.add("pool_%d_%d" % (v, i), "mid", v, (ix, 250), "pulse", pool, additive=True, low=0.45, high=1.0, period=2.4 + 0.5 * i, grow=0.04, phase=i * 1.1)
            sheet.add("pool_fumes_%d_%d" % (v, i), "mid", v, (ix, 240), "rise", None, additive=True, amount=7, lifetime=2.6, speed=[14, 32], direction=[0, -1], spread=18, scale=[0.6, 1.2], gravity=[0, -6],
                      width=120, tint=[1.0, 0.6, 0.3, 0.13], phase=i * 0.6)
            sheet.add("pool_sparks_%d_%d" % (v, i), "mid", v, (ix, 246), "rise", None, additive=True, texture="spark", amount=5, lifetime=1.2, explosiveness=0.4, speed=[30, 80], direction=[0, -1],
                      spread=40, scale=[0.12, 0.26], gravity=[0, 140], width=110, tint=[1.0, 0.7, 0.3, 1.0], phase=i * 0.9)
            stream = stream_frames()
            sx, sy = ix + 130, 462                                                                 # the molten metal pouring from the spout's tip onto the ingot
            sheet.add("stream_%d_%d" % (v, i), "mid", v, (sx, sy + STREAM_SIZE[1] / 2), "frames", hl.frame_strip(stream), additive=True, frames=len(stream), fps=16.0, phase=i * 0.3, blur_radius=0.9)
            sheet.add("stream_glow_%d_%d" % (v, i), "mid", v, (ix + 138, MID_FLOOR - 22), "pulse", hl.glow_picture(70, MOLTEN).resize((90, 30)), additive=True, low=0.5, high=1.0, period=0.7, grow=0.1)
            sheet.add("stream_splash_%d_%d" % (v, i), "mid", v, (sx, MID_FLOOR - 24), "rise", None, additive=True, texture="spark", amount=8, lifetime=0.6, explosiveness=0.3, speed=[50, 130],
                      direction=[0, -1], spread=70, scale=[0.1, 0.22], gravity=[0, 520], width=10, tint=[1.0, 0.75, 0.35, 1.0])
            sheet.add("spout_drip_%d_%d" % (v, i), "mid", v, (ix + 112, 458), "rise", None, additive=True, texture="spark", amount=2, lifetime=0.7, speed=[4, 14], direction=[0, 1], spread=10,
                      scale=[0.1, 0.16], gravity=[0, 420], width=14, tint=[1.0, 0.7, 0.3, 1.0])
        for i, x in enumerate(DISTANT_HALLS[v]["chimneys"]):
            sheet.add("chimney_%d_%d" % (v, i), "far", v, (x + 11, 198), "rise", None, additive=True, amount=5, lifetime=4.5, speed=[10, 22], direction=[0, -1], spread=14, scale=[0.8, 1.5],
                      gravity=[6, -3], width=14, tint=[0.95, 0.56, 0.3, 0.14])
    sheet.save()
    return sheet


def main():
    os.makedirs(OUT, exist_ok=True)
    all_layers = []
    for variant in range(VARIANTS):
        layers = {"far": make_far(variant).convert("RGB").convert("RGBA"), "mid_base": make_mid_base(variant), "mid_leds_a": make_leds("a", variant), "mid_leds_b": make_leds("b", variant), "cables": make_cables(variant)}
        for name, im in layers.items():
            (im.convert("RGB") if name == "far" else im).save(os.path.join(OUT, picture_name(name, variant)))
        all_layers.append(layers)
    sheet = make_props()
    hl.preview(all_layers, sheet, "foundry_background.png")
    print("done")


if __name__ == "__main__":
    main()
