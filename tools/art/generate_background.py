"""Generates the data-center parallax background layers.

Usage (needs Pillow):  python tools/art/generate_background.py assets/levels/level_01_01/background

Every layer is 1280px wide and tiles seamlessly on X, and is one STOREY tall (H px) and tiles on Y too
(Godot repeats it with Parallax2D). A storey is a hall with a floor slab: server racks stand on the floor,
a gantry with stairs and support columns shows the layout of the rest of the data center, and the
underside of the slab above is the ceiling. Because every rack stands on a floor inside the image,
nothing ever floats, wherever the camera is. scripts/level/background.gd must use the same W and H.

Layers: far.png, mid_base.png, mid_leds_a.png, mid_leds_b.png, cables.png, and VARIANTS - 1 more pictures of each (far_2.png, far_3.png ...): a hall that repeats every 1280 px looks
repetitive, so the game lays the variants one after the other (each of them tiles on its own too: nothing crosses its left or right edge, and floor and ceiling are at the same height in
all). The variants differ in what stands in the hall (MID_LAYOUTS), the lights and racks of make_far() and the cables; the plain names are the first variant.
The two LED layers are the same racks' bright LEDs split into two random halves;
the game pulses them in opposite phase so the racks look alive.
"""
import math
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import numpy as np

import hall_lib as hl

W, H = 1280, 700
# Where the floor top sits inside each layer's image (y in px from the top). The far floor is higher up the
# image than the mid one: further-away floors rise towards the horizon, which gives depth.
FAR_FLOOR = 520
MID_FLOOR = 600
SLAB = 34   # thickness of a floor slab as seen edge-on
# Depth of field: blur radius (px) per layer. The further the layer, the blurrier, so the
# gameplay plane in front stays crisp and the background recedes.
BLUR_FAR = 1.8
BLUR_MID = 2.4
BLUR_NEAR = 1.0
# VARIANTS: how many different pictures of each layer are made (at most LevelBackground.MAX_VARIANTS in the game).
VARIANTS = 3
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/levels/level_01_01/background"
os.makedirs(OUT, exist_ok=True)


def picture_name(layer, variant):
    """The file name of a layer's picture number `variant` (0 is the plain name; see LevelBackground.image_name())."""
    return "%s.png" % layer if variant == 0 else "%s_%d.png" % (layer, variant + 1)

LED_COLORS = [
    ((46, 230, 107), 0.72),   # green
    ((58, 208, 255), 0.12),   # cyan
    ((240, 138, 36), 0.10),   # orange
    ((255, 77, 77), 0.06),    # red
]


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def vgrad(top, bottom, size=(W, H)):
    im = Image.new("RGBA", size)
    d = ImageDraw.Draw(im)
    for y in range(size[1]):
        d.line([(0, y), (size[0], y)], fill=lerp(top, bottom, y / (size[1] - 1)) + (255,))
    return im


def wrap_blur(im, radius):
    """Gaussian blur that wraps on X (so the layer still tiles seamlessly) and is
    alpha-aware (premultiplied) so transparent edges don't get dark fringes.
    Used for depth-of-field: the further a layer, the blurrier."""
    mode = im.mode
    w, h = im.size
    work = im.convert("RGBa") if mode == "RGBA" else im
    tiled = Image.new(work.mode, (w * 3, h))
    for i in range(3):
        tiled.paste(work, (i * w, 0))
    tiled = tiled.filter(ImageFilter.GaussianBlur(radius)).crop((w, 0, 2 * w, h))
    return tiled.convert("RGBA") if mode == "RGBA" else tiled


def pick_led(rng):
    r, acc = rng.random(), 0.0
    for color, p in LED_COLORS:
        acc += p
        if r <= acc:
            return color
    return LED_COLORS[0][0]


def wrapped(draw_fn):
    """Call draw_fn(x_offset) at -W, 0, +W so blurred glows wrap seamlessly."""
    for ox in (-W, 0, W):
        draw_fn(ox)


def glow_layer(blobs, blur):
    """blobs: list of (x, y, radius, rgba). Returns a blurred RGBA layer (wraps on X)."""
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    def draw(ox):
        for x, y, r, col in blobs:
            d.ellipse([x + ox - r, y - r, x + ox + r, y + r], fill=col)

    wrapped(draw)
    return layer.filter(ImageFilter.GaussianBlur(blur))


def slab(d, floor_y, edge, face, under, hi):
    """A floor slab seen edge-on: top edge at floor_y, a front face, then dark underside beams."""
    d.rectangle([0, floor_y, W, floor_y + SLAB], fill=face)
    d.line([(0, floor_y), (W, floor_y)], fill=hi, width=2)
    d.line([(0, floor_y + SLAB), (W, floor_y + SLAB)], fill=edge, width=2)
    d.rectangle([0, floor_y + SLAB + 1, W, H], fill=under)
    for x in range(0, W, 160):  # underside I-beams, every 160 px (divides W so the tile stays seamless)
        d.rectangle([x + 70, floor_y + SLAB + 1, x + 90, H], fill=edge)
        d.rectangle([x + 58, floor_y + SLAB + 1, x + 102, floor_y + SLAB + 7], fill=face)
    for x in range(0, W, 80):   # warning ticks along the slab's front face
        d.rectangle([x + 8, floor_y + 10, x + 22, floor_y + 16], fill=(120, 96, 30, 255))


# ---------------------------------------------------------------- far layer
def make_far(variant=0):
    """The far layer. Returns the picture and where its fans are (the props that turn in them)."""
    rng = random.Random(7 + variant)
    fans = {}
    im = vgrad((8, 11, 20), (20, 28, 48))
    d = ImageDraw.Draw(im)

    # A distant floor plane: racks stand on it (their bottoms are inside it), so they read as grounded.
    for y in range(FAR_FLOOR, FAR_FLOOR + 70):
        d.line([(0, y), (W, y)], fill=lerp((34, 50, 80), (22, 32, 54), (y - FAR_FLOOR) / 70) + (255,))

    def rack_row(base_y, h, body, edge, slot, led_dim):
        w, gap = 70, 10  # period 80 divides 1280
        x = 0
        while x < W:
            if variant == 2 and x % 160 == 0:
                # a cooling unit instead of two racks: wide, with a big round fan
                top = base_y - h + 30
                d.rectangle([x, top, x + 149, base_y], fill=body)
                d.line([(x, top), (x + 149, top)], fill=edge)
                d.ellipse([x + 25, top + 40, x + 125, top + 140], fill=slot, outline=edge)
                fans[x] = (x + 75, top + 90)                       # (the blades are a prop that turns: see make_props)
                d.rectangle([x, base_y - 4, x + 149, base_y], fill=(8, 11, 19, 255))
                x += 160
                continue
            if variant == 1:
                h = max(200, h + rng.choice((-40, -20, 0, 0, 14)))     # (the racks of this hall are of different heights)
            d.rectangle([x, base_y - h, x + w - 1, base_y], fill=body)
            d.line([(x, base_y - h), (x + w - 1, base_y - h)], fill=edge)
            d.line([(x, base_y - h), (x, base_y)], fill=edge)
            d.rectangle([x, base_y - 4, x + w - 1, base_y], fill=(8, 11, 19, 255))  # dark plinth
            for yy in range(base_y - h + 12, base_y - 10, 14):
                d.line([(x + 6, yy), (x + w - 7, yy)], fill=slot)
                if rng.random() < 0.55:
                    c = pick_led(rng)
                    d.rectangle([x + 9, yy - 5, x + 11, yy - 3], fill=lerp(body[:3], c, led_dim) + (255,))
            x += w + gap

    rack_row(FAR_FLOOR + 8, 250, (19, 26, 43, 255), (30, 40, 62, 255), (14, 19, 32, 255), 0.35)   # back row
    rack_row(FAR_FLOOR + 34, 270, (25, 34, 55, 255), (40, 54, 82, 255), (17, 23, 38, 255), 0.5)   # front row

    # The slab the far floor sits on, and the dark underside that is the ceiling of the storey below.
    slab(d, FAR_FLOOR + 70, (10, 14, 24, 255), (16, 22, 38, 255), (9, 12, 21, 255), (52, 70, 104, 255))

    # Blue haze rising from the floor
    haze = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    hd = ImageDraw.Draw(haze)
    for y in range(180, FAR_FLOOR + 70):
        a = int(110 * min(1.0, (y - 180) / 340))
        hd.line([(0, y), (W, y)], fill=(35, 80, 130, a))
    im = Image.alpha_composite(im, haze)

    # Ceiling light panels, light shafts and glow blobs
    # the ceiling lights of each variant: (x of the panel, its width, how far its light slants sideways)
    panels = [
        [(60 + 320 * k, 200, 100) for k in range(4)],
        [(30 + 256 * k, 130, -130) for k in range(5)],
        [(120, 400, 0), (760, 400, 0)],
    ][variant]
    shafts = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shafts)
    for px, pw, slant in panels:
        for ox in (-W, 0, W):
            sd.polygon([(px + ox, 14), (px + pw + ox, 14), (px + pw + slant + ox + 100, FAR_FLOOR), (px + slant + ox - 100, FAR_FLOOR)], fill=(130, 180, 255, 20))
    im = Image.alpha_composite(im, shafts.filter(ImageFilter.GaussianBlur(14)))
    blobs = [(px + pw // 2, 20, 90 if pw < 300 else 150, (150, 200, 255, 120)) for px, pw, slant in panels]
    blobs += [(px + pw // 2 + slant // 2, FAR_FLOOR - 80, 120, (30, 90, 160, 55)) for px, pw, slant in panels]
    im = Image.alpha_composite(im, glow_layer(blobs, 40))
    d = ImageDraw.Draw(im)
    for px, pw, slant in panels:
        d.rectangle([px, 0, px + pw - 1, 12], fill=(205, 225, 255, 255))
    if variant == 1:
        # a far-away catwalk: a beam on posts across the whole hall
        for x in range(0, W, 160):
            d.rectangle([x + 70, 330, x + 78, FAR_FLOOR], fill=(24, 33, 54, 255))
        d.rectangle([0, 322, W, 334], fill=(36, 50, 80, 255))
        d.line([(0, 322), (W, 322)], fill=(70, 94, 140, 255), width=2)
    wrap_blur(im.convert("RGB"), BLUR_FAR).save(os.path.join(OUT, picture_name("far", variant)))
    return list(fans.values())


# ---------------------------------------------------------------- mid layer
# MID_LAYOUTS: what stands in the middle layer of each variant. racks: the x of every rack (160 wide); gantry: the x range of the walkway above racks (or None); stairs: the x range of the
# flight up to its left end; columns: the x of its support columns (a pair is braced between them); cart: the x of a cart parked on the floor (or None); crates: the x of a stack of crates
# (or None); trunk: the x range of a cooling pipe over the racks and the x of its drops to the floor (or None); beacon: the x of a warning light on a mast on a rack; patrol: the x range a
# service robot rolls along (on the gantry's deck, or the floor if there is no gantry): props, see make_props().
MID_LAYOUTS = [
    dict(seed=21, racks=(0, 160, 560, 720, 1040), gantry=(556, 1044), stairs=(334, 556), columns=(900, 1018), cart=1214, crates=None, trunk=None, beacon=240, patrol=(596, 1004)),
    dict(seed=22, racks=(40, 200, 880, 1040), gantry=(876, 1204), stairs=(654, 876), columns=(1210, 1246), cart=None, crates=400, trunk=None, beacon=280, patrol=(916, 1164)),
    dict(seed=23, racks=(0, 160, 420, 580, 840, 1000), gantry=None, stairs=None, columns=(), cart=1190, crates=None, trunk=(330, 1170, (362, 782)), beacon=660, patrol=(742, 836)),
]


def make_mid(variant=0):
    lay = MID_LAYOUTS[variant]
    rng = random.Random(lay["seed"])
    base = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(base)
    bright = {"a": [], "b": []}

    RW = 160
    RH = 300
    TOP = MID_FLOOR - RH
    GANTRY = MID_FLOOR - 400          # y of the walkway deck's top
    EDGE, FACE, HI = (12, 15, 24, 255), (30, 38, 58, 255), (78, 94, 126, 255)

    slab(d, MID_FLOOR, EDGE, FACE, (14, 18, 29, 255), HI)

    def draw_rack(x):
        for y in range(TOP, MID_FLOOR):
            c = lerp((38, 47, 68), (22, 28, 42), (y - TOP) / (MID_FLOOR - TOP))
            d.line([(x, y), (x + RW - 1, y)], fill=c + (255,))
        d.rectangle([x, TOP, x + 5, MID_FLOOR], fill=(12, 15, 24, 255))
        d.rectangle([x + RW - 6, TOP, x + RW - 1, MID_FLOOR], fill=(12, 15, 24, 255))
        d.line([(x + 7, TOP), (x + 7, MID_FLOOR)], fill=HI, width=2)
        # Top plate + cable stubs
        d.rectangle([x, TOP - 14, x + RW - 1, TOP + 10], fill=(27, 33, 49, 255))
        d.line([(x, TOP - 14), (x + RW - 1, TOP - 14)], fill=(70, 85, 115, 255))
        for i in range(5):
            cx = x + 20 + i * 28
            col = [(240, 138, 36), (58, 150, 230), (16, 20, 30), (240, 138, 36), (16, 20, 30)][i]
            d.rectangle([cx, TOP - 40, cx + 7, TOP - 14], fill=col + (255,))
        # Server units
        for y in range(TOP + 30, MID_FLOOR - 26, 40):
            d.rectangle([x + 14, y, x + RW - 15, y + 33], fill=(41, 52, 78, 255), outline=(17, 22, 34, 255))
            d.rectangle([x + 14, y, x + RW - 15, y + 2], fill=(62, 76, 108, 255))
            for v in range(6):
                d.line([(x + 92 + v * 8, y + 8), (x + 92 + v * 8, y + 26)], fill=(24, 30, 46, 255), width=2)
            for i in range(4):
                color = pick_led(rng)
                lx, ly = x + 24 + i * 13, y + 13
                dim = lerp((41, 52, 78), color, 0.28) + (255,)
                d.rectangle([lx, ly, lx + 6, ly + 6], fill=dim)
                if rng.random() < 0.7:  # this LED is "active"
                    bright["a" if rng.random() < 0.5 else "b"].append((lx + 3, ly + 3, color))
        # Base plinth: the rack sits ON the floor, with a dark contact line
        d.rectangle([x - 2, MID_FLOOR - 14, x + RW + 1, MID_FLOOR], fill=(12, 15, 24, 255))
        d.line([(x - 2, MID_FLOOR - 14), (x + RW + 1, MID_FLOOR - 14)], fill=(52, 66, 96, 255))

    for rx in lay["racks"]:
        draw_rack(rx)

    # A cooling pipe along the tops of the racks, with drops to the floor in the aisles
    if lay["trunk"]:
        t0, t1, drops = lay["trunk"]
        ty = TOP - 86
        d.rectangle([t0, ty, t1, ty + 22], fill=(48, 62, 90, 255), outline=(12, 15, 24, 255))
        d.line([(t0, ty + 3), (t1, ty + 3)], fill=(110, 130, 172, 255), width=2)
        for fx in range(t0 + 40, t1, 120):
            d.rectangle([fx, ty - 4, fx + 10, ty + 26], fill=(20, 26, 40, 255))
        for dx_ in drops:
            d.rectangle([dx_, ty + 22, dx_ + 18, MID_FLOOR], fill=(40, 52, 78, 255), outline=(12, 15, 24, 255))
            d.line([(dx_ + 3, ty + 22), (dx_ + 3, MID_FLOOR)], fill=HI, width=2)
            d.rectangle([dx_ - 6, MID_FLOOR - 10, dx_ + 24, MID_FLOOR], fill=(14, 18, 29, 255))
        d.rectangle([t1 - 10, ty, t1 + 8, TOP + 8], fill=(40, 52, 78, 255), outline=(12, 15, 24, 255))

    # A stack of crates in the aisle
    if lay["crates"]:
        for row, count in enumerate((4, 3, 2)):
            for k in range(count):
                cx = lay["crates"] + k * 46 + row * 23
                cy = MID_FLOOR - 40 * (row + 1)
                d.rectangle([cx, cy, cx + 44, cy + 38], fill=(150, 104, 40, 255), outline=(14, 18, 28, 255))
                d.line([(cx, cy + 19), (cx + 44, cy + 19)], fill=(110, 76, 28, 255), width=3)
                d.line([(cx + 22, cy), (cx + 22, cy + 38)], fill=(110, 76, 28, 255), width=3)

    bx = lay["beacon"]                                                    # a mast with a lamp housing on a rack: the beacon on it turns (a prop)
    d.rectangle([bx - 3, TOP - 54, bx + 3, TOP - 14], fill=(12, 15, 24, 255))
    d.rectangle([bx - 9, TOP - 60, bx + 9, TOP - 50], fill=(30, 38, 58, 255), outline=(12, 15, 24, 255))
    d.rectangle([bx - 6, TOP - 58, bx + 6, TOP - 54], fill=(90, 106, 140, 255))
    cart_x = lay["cart"]
    if cart_x is not None:
        d.rectangle([cart_x, MID_FLOOR - 26, cart_x + 56, MID_FLOOR - 8], fill=(52, 64, 92, 255), outline=(14, 18, 28, 255))
        d.rectangle([cart_x + 8, MID_FLOOR - 46, cart_x + 36, MID_FLOOR - 26], fill=(150, 104, 40, 255), outline=(14, 18, 28, 255))
        for wx in (cart_x + 8, cart_x + 46):
            d.ellipse([wx - 6, MID_FLOOR - 12, wx + 6, MID_FLOOR], fill=(12, 15, 24, 255))
    if lay["gantry"]:
        gx0, gx1 = lay["gantry"]
        d.rectangle([gx0, GANTRY, gx1, GANTRY + 8], fill=(58, 72, 102, 255))           # deck
        d.line([(gx0, GANTRY), (gx1, GANTRY)], fill=(120, 140, 184, 255), width=2)
        d.rectangle([gx0, GANTRY + 9, gx1, GANTRY + 20], fill=(20, 26, 40, 255))        # underside beam
        for x in range(gx0 + 6, gx1, 12):                                               # grating ticks
            d.line([(x, GANTRY + 10), (x, GANTRY + 19)], fill=(40, 50, 74, 255))
        for x in range(gx0 + 4, gx1, 48):                                               # railing posts
            d.rectangle([x, GANTRY - 46, x + 3, GANTRY], fill=(90, 106, 140, 255))
        d.line([(gx0, GANTRY - 46), (gx1, GANTRY - 46)], fill=(120, 140, 184, 255), width=3)
        d.line([(gx0, GANTRY - 24), (gx1, GANTRY - 24)], fill=(70, 86, 118, 255), width=2)
        # Support columns down to the floor (in the gaps between racks), with base plates and cross braces
        for cx in lay["columns"]:
            d.rectangle([cx, GANTRY + 21, cx + 16, MID_FLOOR], fill=(36, 46, 68, 255))
            d.line([(cx + 2, GANTRY + 21), (cx + 2, MID_FLOOR)], fill=HI, width=2)
            d.rectangle([cx - 8, MID_FLOOR - 8, cx + 24, MID_FLOOR], fill=(14, 18, 29, 255))   # base plate
        c0, c1 = lay["columns"][0], lay["columns"][-1]
        for y in range(GANTRY + 40, MID_FLOOR - 40, 90):                                       # X braces between the columns
            d.line([(c0 + 16, y), (c1, y + 80)], fill=(30, 38, 58, 255), width=3)
            d.line([(c1, y), (c0 + 16, y + 80)], fill=(30, 38, 58, 255), width=3)
        # Lights under the gantry
        for x in range(gx0 + 24, gx1 - 14, 90):
            d.rectangle([x, GANTRY + 21, x + 30, GANTRY + 25], fill=(160, 200, 255, 255))

        # Stairs from the floor up to the gantry, in the gap between rack groups A and B
        sx0, sx1 = lay["stairs"]
        steps = 14
        dx, dy = (sx1 - sx0) / steps, (MID_FLOOR - GANTRY) / steps
        d.polygon([(sx0, MID_FLOOR), (sx1, GANTRY), (sx1, MID_FLOOR)], fill=(18, 23, 36, 255))  # dark mass under the flight
        for i in range(steps):
            x = sx0 + i * dx
            y = MID_FLOOR - (i + 1) * dy
            d.rectangle([x, y, x + dx + 1, y + 5], fill=(88, 106, 142, 255))                   # tread
            d.rectangle([x, y + 5, x + dx + 1, y + dy], fill=(30, 38, 58, 255))                # riser
        d.line([(sx0, MID_FLOOR - 4), (sx1, GANTRY - 2)], fill=(12, 15, 24, 255), width=7)       # stringer
        d.line([(sx0, MID_FLOOR - 52), (sx1, GANTRY - 52)], fill=(120, 140, 184, 255), width=3)  # handrail
        for i in range(0, steps + 1, 2):
            x = sx0 + i * dx
            y = MID_FLOOR - max(i, 1) * dy
            d.line([(x, y - 2), (x, y - 50)], fill=(90, 106, 140, 255), width=3)

    wrap_blur(base, BLUR_MID).save(os.path.join(OUT, picture_name("mid_base", variant)))

    for key, leds in bright.items():
        core = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        cd = ImageDraw.Draw(core)
        halo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        hd = ImageDraw.Draw(halo)
        for x, y, c in leds:
            cd.rectangle([x - 3, y - 3, x + 3, y + 3], fill=c + (255,))
            hd.ellipse([x - 11, y - 11, x + 11, y + 11], fill=c + (110,))
        halo = halo.filter(ImageFilter.GaussianBlur(5))
        wrap_blur(Image.alpha_composite(halo, core), BLUR_MID).save(os.path.join(OUT, picture_name("mid_leds_" + key, variant)))


# -------------------------------------------------------------- cables layer
# CABLE_SPECS: the hanging cable bundles of each variant, as (x where it hangs from, x where it goes up again, how far it sags, colour, thickness, y of its ends) inside a period of PERIODS' width.
# CABLE_PERIODS: the x where each period of a variant starts (the bundles repeat in every). CABLE_COLUMNS: the x of the support columns of each variant (the first has one at each edge).
CABLE_SPECS = [
    [(0, 640, 80, (240, 138, 36), 7, 36), (0, 640, 60, (58, 150, 230), 6, 40), (60, 580, 100, (14, 18, 28), 11, 34), (200, 640, 70, (220, 60, 60), 5, 38), (0, 420, 50, (14, 18, 28), 8, 36)],
    [(20, 300, 110, (58, 150, 230), 8, 38), (90, 420, 60, (14, 18, 28), 9, 36), (160, 400, 90, (240, 138, 36), 6, 40), (300, 420, 40, (220, 60, 60), 5, 34)],
    [(30, 1250, 150, (14, 18, 28), 12, 36), (120, 1100, 90, (240, 138, 36), 7, 40), (400, 900, 120, (58, 150, 230), 6, 34)],
]
CABLE_PERIODS = [(0, 640), (0, 427, 853), (0,)]
CABLE_COLUMNS = [(0, W - 18), (330, 960), (620,)]


def make_cables(variant=0):
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    # Hanging cable bundles (those of the first variant end on period boundaries, so the picture tiles seamlessly)
    specs = CABLE_SPECS[variant]
    for p in CABLE_PERIODS[variant]:
        for x0, x1, sag, col, wd, yb in specs:
            pts = []
            for i in range(41):
                t = i / 40
                pts.append((p + x0 + t * (x1 - x0), yb + sag * 4 * t * (1 - t)))
            d.line(pts, fill=col + (255,), width=wd, joint="curve")

    # Ceiling cable tray (under the slab above)
    d.rectangle([0, 0, W, 34], fill=(16, 20, 32, 255))
    d.line([(0, 34), (W, 34)], fill=(52, 66, 96, 255), width=3)
    for x in range(10, W, 40):
        d.rectangle([x, 12, x + 20, 20], fill=(32, 40, 60, 255))

    # Support columns, floor to ceiling
    for x0 in CABLE_COLUMNS[variant]:
        d.rectangle([x0, 0, x0 + 17, H], fill=(13, 17, 27, 255))
        d.line([(x0 + (2 if x0 < W / 2 else 15), 0), (x0 + (2 if x0 < W / 2 else 15), H)], fill=(44, 57, 84, 255), width=2)
    for y in range(120, H - 20, 180):  # hazard bands on the columns
        for x0 in CABLE_COLUMNS[variant]:
            d.rectangle([x0, y, x0 + 17, y + 14], fill=(245, 197, 24, 255))
            for s in range(0, 18, 8):
                d.polygon([(x0 + s, y), (x0 + s + 4, y), (x0 + s + 8, y + 14), (x0 + s + 4, y + 14)], fill=(20, 20, 24, 255))
    wrap_blur(im, BLUR_NEAR).save(os.path.join(OUT, picture_name("cables", variant)))


# ----------------------------------------------------------------------------------------------------------------- the moving props
def robot_picture():
    """A small inspection robot on tracks with a sensor dome and an amber lens: it rolls along the gantry (a prop)."""
    hl.use_palette((10, 14, 22), (140, 164, 206), (70, 90, 124), (36, 46, 70), (14, 18, 29))
    c = hl.Canvas(size=(52, 44))
    hl.solid_part(c, 4, 26, 48, 40, (58, 66, 84), (26, 32, 46), r=6)                  # the tracks
    for x in range(10, 46, 8):
        c.disc(x, 33, 3.2, (14, 18, 28))
        c.disc(x, 33, 1.4, (120, 134, 170))
    hl.solid_part(c, 10, 10, 42, 28, (96, 120, 164), (44, 58, 88), r=4)                # the body
    c.box(14, 16, 28, 21, (14, 18, 28), r=1)
    c.box(15, 17, 27, 20, (60, 200, 255))                                              # a screen
    c.disc(35, 18, 5, (14, 18, 28))
    c.disc(35, 18, 3.6, (255, 176, 60))                                                # the lens
    c.disc(34, 17, 1.2, (255, 236, 190))
    c.box(24, 4, 28, 11, (14, 18, 28))                                                  # an antenna
    c.disc(26, 4, 2.4, (14, 18, 28))
    c.disc(26, 4, 1.4, (255, 90, 80))
    return c


def pulse_picture(period=160, height=14):
    """Streaks of light, like data on its way along a cable tray: a bright head and a fading tail, green and cyan. One period of them (they repeat without a join)."""
    a = np.zeros((height, period, 4), np.float32)
    for x0, length, color in ((14, 46, (60, 255, 150)), (92, 30, (80, 220, 255))):
        for i in range(length):
            k = (i / length) ** 1.6
            a[height // 2 - 1:height // 2 + 1, x0 + i, :3] = color
            a[height // 2 - 1:height // 2 + 1, x0 + i, 3] = 255 * k
            a[height // 2 - 3:height // 2 + 3, x0 + i, :3] = color
            a[height // 2 - 3:height // 2 + 3, x0 + i, 3] = np.maximum(a[height // 2 - 3:height // 2 + 3, x0 + i, 3], 90 * k)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def make_props(fans_by_variant):
    """Everything that moves in this hall: the beacons that turn on the racks, the inspection robot on the gantry (or the floor), data streaking along the cable tray, and the fans of the
    far cooling units."""
    sheet = hl.PropSheet(OUT)
    robot = robot_picture()
    beam = hl.beam_picture(170, 40, (255, 176, 60))
    lamp = hl.glow_picture(46, (255, 190, 90))
    pulses = pulse_picture()
    hl.use_palette((10, 14, 22), (140, 164, 206), (70, 90, 124), (36, 46, 70), (14, 18, 29))
    for v in range(VARIANTS):
        lay = MID_LAYOUTS[v]
        top = MID_FLOOR - 300                                                             # the tops of the racks
        sheet.add("beacon_%d" % v, "mid", v, (lay["beacon"], top - 64), "sweep", beam, additive=True, speed=2.6, phase=v * 0.9)
        sheet.add("beacon_lamp_%d" % v, "mid", v, (lay["beacon"], top - 64), "pulse", lamp, additive=True, low=0.7, high=1.0, period=1.2, grow=0.1)
        x0, x1 = lay["patrol"]
        deck = MID_FLOOR - 400 if lay["gantry"] else MID_FLOOR
        sheet.add("robot_%d" % v, "mid", v, (x0 + 26, deck - 22), "slide", robot, by=[x1 - x0 - 52, 0], period=20.0 + 3 * v, bob=0.8, phase=v * 5.0)
        sheet.add("data_%d" % v, "cables", v, (hl.W / 2, 16), "scroll", pulses, additive=True, width=hl.W, speed=70.0 + 20 * v, blur_radius=0.5)
    for i, (fx, fy) in enumerate(fans_by_variant[2]):
        sheet.add("far_fan_%d" % i, "far", 2, (fx, fy), "spin", hl.fan_picture(92, 6, 0.42), speed=(5.0 if i % 2 == 0 else -4.0), phase=i * 0.4)
    sheet.save()
    return sheet


if __name__ == "__main__":
    fans = []
    for variant in range(VARIANTS):
        fans.append(make_far(variant))
        make_mid(variant)
        make_cables(variant)
    make_props(fans)
    print("wrote layers to", OUT)
