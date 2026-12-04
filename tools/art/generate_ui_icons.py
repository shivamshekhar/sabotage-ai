"""Draws the small icons of the puzzle window (HackPopup), in the style of the level tiles (navy steel, cyan and hazard-yellow edges, lit bevels):

    icon_firewall.png     a steel shield with a brick wall in it and a flame over it: the title of the window
    icon_lock.png         a closed padlock (hazard yellow): the puzzle is not solved yet
    icon_unlocked.png     an open padlock (green): access granted

Usage (from the repo root; needs Pillow, numpy, opencv):
    python tools/art/generate_ui_icons.py       writes assets/common/ui/icons/icon_*.png (128x128) and tmp/art_previews/ui_icons.png (all of them, for looking at only)

and the icons of the title screen's menu, detailed in the same style: icon_levels (a server rack with drive bays, vents and lights), icon_upgrades (an arrow up out of a hazard-striped
base), icon_vehicles (the mech with its pilot), icon_gadgets (a chip), icon_wardrobe (a shirt on a hanger), icon_settings (a bolted cog with a glowing core), icon_shop (a kiosk with an awning, shelves and a token on its screen), and icon_exit (an open door with a red arrow leaving it: the exit button).

Also icon_lightning (a forked bolt): the lightning attack in the shop and CUSTOMIZE.
"""
import os

import numpy as np
from PIL import Image, ImageChops, ImageDraw

import art_lib
from art_lib import S, lit, outline, solid, paste, glow, rrect_mask, poly_mask, gradient_y, blur

OUT = os.path.join(art_lib.ROOT, "assets", "common", "ui", "icons")
N = 128                      # the icon's size, in final pixels
W = N * S

EDGE = (11, 14, 22)
CYAN = (58, 208, 255)
STEEL_LIP = (132, 154, 198)
STEEL_TOP = (70, 86, 122)
STEEL_BOT = (30, 38, 58)
BRICK_TOP = (255, 160, 60)
BRICK_BOT = (200, 70, 30)
HAZARD_TOP = (255, 226, 110)
HAZARD_BOT = (214, 140, 10)
GREEN_TOP = (150, 255, 170)
GREEN_BOT = (40, 170, 80)


def u(v):
    return int(round(v * S))


def new_mask():
    return Image.new("L", (W, W), 0)


def new_layer():
    return Image.new("RGBA", (W, W), (0, 0, 0, 0))


def poly(points):
    return poly_mask([(u(x), u(y)) for x, y in points], (W, W))


def disc(cx, cy, r):
    m = new_mask()
    ImageDraw.Draw(m).ellipse([u(cx - r), u(cy - r), u(cx + r), u(cy + r)], fill=255)
    return m


def ellipse(cx, cy, rx, ry):
    m = new_mask()
    ImageDraw.Draw(m).ellipse([u(cx - rx), u(cy - ry), u(cx + rx), u(cy + ry)], fill=255)
    return m


def rrect(box, r):
    return rrect_mask((W, W), [u(box[0]), u(box[1]), u(box[2]), u(box[3])], u(r))


def smooth(mask, radius=1.2):
    return blur(mask, radius).point(lambda v: 255 if v > 128 else 0)


def add(a, b):
    return ImageChops.lighter(a, b)


def sub(a, b):
    return ImageChops.subtract(a, b)


def shrink(mask, px):
    """The mask pulled in by about `px` final pixels."""
    from PIL import ImageFilter
    return mask.filter(ImageFilter.MinFilter(max(3, u(px) // 2 * 2 + 1)))


# ---------------------------------------------------------------------------------------------------------------------------
def icon_firewall():
    img = new_layer()
    # the shield: a flat top with rounded corners narrowing to a point
    shield = smooth(add(rrect((16, 10, 112, 74), 12), poly([(16, 46), (112, 46), (102, 86), (64, 120), (26, 86)])), 1.6)
    glow(img, shield, CYAN, radii=(2, 6), strengths=(0.5, 0.3))
    paste(img, lit(shield, gradient_y(10, 120, [(0, STEEL_LIP), (0.5, STEEL_TOP), (1, STEEL_BOT)]), radius=3.0, bump=1.8, spec=0.5, ambient=0.8))
    paste(img, outline(shield, 1.4, EDGE))
    inner = smooth(shrink(shield, 8.0), 1.0)
    paste(img, solid(inner, (16, 22, 38)))
    # the brick wall inside: rows of bricks with a gap between (mortar), every other row shifted half a brick
    bricks = new_mask()
    d = ImageDraw.Draw(bricks)
    row_h, brick_w, gap = 15.0, 29.0, 3.0
    for row in range(8):
        y = 18.0 + row * row_h
        shift = (brick_w / 2.0) if row % 2 else 0.0
        x = 12.0 - shift
        while x < 120.0:
            d.rounded_rectangle([u(x + gap / 2), u(y + gap / 2), u(x + brick_w - gap / 2), u(y + row_h - gap / 2)], radius=u(1.5), fill=255)
            x += brick_w
    bricks = ImageChops.multiply(bricks, inner)
    paste(img, lit(bricks, gradient_y(18, 118, [(0, BRICK_TOP), (1, BRICK_BOT)]), radius=1.2, bump=2.0, spec=0.4, ambient=0.72))
    paste(img, outline(inner, 1.0, EDGE))
    # a flame over the wall
    fx, fy = 64.0, 66.0
    flame = smooth(poly([(fx + 1, fy - 34), (fx + 9, fy - 18), (fx + 21, fy - 6), (fx + 24, fy + 10), (fx + 18, fy + 24), (fx + 3, fy + 32), (fx - 12, fy + 28),
                         (fx - 23, fy + 14), (fx - 22, fy - 2), (fx - 14, fy - 10), (fx - 12, fy + 3), (fx - 4, fy - 8), (fx - 5, fy - 22)]), 2.0)
    glow(img, flame, (255, 110, 30), radii=(2, 6), strengths=(0.6, 0.4))
    paste(img, lit(flame, gradient_y(fy - 34, fy + 32, [(0, (255, 226, 90)), (0.5, (255, 130, 28)), (1, (214, 50, 24))]), radius=3.0, bump=1.6, spec=0.5, ambient=0.8))
    paste(img, outline(flame, 1.2, EDGE))
    core = smooth(poly([(fx + 2, fy - 8), (fx + 11, fy + 6), (fx + 12, fy + 17), (fx + 3, fy + 26), (fx - 8, fy + 22), (fx - 10, fy + 11), (fx - 3, fy + 3), (fx, fy + 8)]), 1.8)
    paste(img, lit(core, gradient_y(fy - 8, fy + 26, [(0, (255, 252, 200)), (1, (255, 196, 40))]), radius=2.0, bump=1.2, spec=0.4, ambient=0.9))
    return img


def _padlock(body_top, body_bottom, open_lock):
    img = new_layer()
    body = rrect((22, 56, 106, 116), 12)
    # the shackle: a thick arch of steel; open: raised, with only the right leg in the body
    ring = sub(ellipse(64, 58, 30, 40), ellipse(64, 58, 17, 27))
    if not open_lock:
        shackle = ImageChops.multiply(ring, rrect((0, 0, N, 62), 1))
        shackle = add(shackle, rrect((34, 56, 47, 66), 1))
        shackle = add(shackle, rrect((81, 56, 94, 66), 1))
    else:
        # open: the arch is lifted off the body; only its right leg stays in it, the left one hangs free above the body
        raised = new_mask()
        raised.paste(ring, (0, -u(14)))
        left = ImageChops.multiply(raised, rrect((0, 0, 64, 50), 1))
        right = ImageChops.multiply(raised, rrect((64, 0, N, 60), 1))
        shackle = add(add(left, right), rrect((81, 44, 94, 66), 1))
    shackle = smooth(shackle, 0.8)
    paste(img, lit(shackle, gradient_y(10, 64, [(0, STEEL_LIP), (1, STEEL_TOP)]), radius=2.6, bump=2.0, spec=0.7, ambient=0.8))
    paste(img, outline(shackle, 1.3, EDGE))
    glow(img, body, CYAN if not open_lock else (80, 255, 140), radii=(2, 6), strengths=(0.35, 0.25))
    paste(img, lit(body, gradient_y(56, 116, [(0, body_top), (1, body_bottom)]), radius=3.0, bump=1.8, spec=0.6, ambient=0.78))
    paste(img, outline(body, 1.4, EDGE))
    # the keyhole
    hole = add(disc(64, 82, 8.0), poly([(59, 86), (69, 86), (72, 104), (56, 104)]))
    paste(img, solid(smooth(hole, 0.7), (26, 28, 38)))
    paste(img, solid(disc(61.5, 79.5, 1.6), (255, 255, 255), 0.5))
    # rivets
    for rx, ry in ((32, 66), (96, 66), (32, 106), (96, 106)):
        paste(img, lit(disc(rx, ry, 2.2), (190, 200, 220), radius=0.6, bump=2.4, spec=0.9))
    return img



def line_mask(points, width):
    """A thick line through `points` (round ends), as a mask."""
    m = new_mask()
    d = ImageDraw.Draw(m)
    pts = [(u(x), u(y)) for x, y in points]
    d.line(pts, fill=255, width=u(width), joint="curve")
    for x, y in pts:
        d.ellipse([x - u(width) // 2, y - u(width) // 2, x + u(width) // 2, y + u(width) // 2], fill=255)
    return m


def steel(img, mask, y0, y1, glow_color=CYAN):
    glow(img, mask, glow_color, radii=(2, 6), strengths=(0.4, 0.25))
    paste(img, lit(mask, gradient_y(y0, y1, [(0, STEEL_LIP), (0.4, STEEL_TOP), (1, STEEL_BOT)]), radius=2.6, bump=1.8, spec=0.5, ambient=0.8))
    paste(img, outline(mask, 1.4, EDGE))


def led(img, cx, cy, color):
    glow(img, disc(cx, cy, 3.2), color, radii=(2, 5), strengths=(0.7, 0.4))
    paste(img, solid(disc(cx, cy, 3.2), color))
    paste(img, solid(disc(cx - 0.9, cy - 0.9, 1.1), (255, 255, 255), 0.7))


def screw(img, cx, cy, r=2.4):
    """A small steel screw head with a slot, for panel corners."""
    paste(img, lit(disc(cx, cy, r), (200, 210, 230), radius=0.6, bump=2.4, spec=0.9))
    paste(img, outline(disc(cx, cy, r), 0.8, EDGE))
    paste(img, solid(line_mask([(cx - r * 0.55, cy + r * 0.3), (cx + r * 0.55, cy - r * 0.3)], 0.7), EDGE, 0.8))


def inset(img, box, radius, color=(14, 18, 30), light=None):
    """A dark recessed slot (a vent, a drive bay), with a thin lit lower lip, and `light` (a colour) as a glowing strip inside it."""
    slot = rrect(box, radius)
    paste(img, solid(slot, color))
    paste(img, outline(slot, 0.8, EDGE))
    lip = ImageChops.subtract(rrect((box[0], box[1] + 0.8, box[2], box[3] + 0.8), radius), slot)
    paste(img, solid(lip, STEEL_LIP, 0.55))
    if light is not None:
        strip = rrect((box[0] + 1.2, (box[1] + box[3]) / 2 - 0.9, box[2] - 1.2, (box[1] + box[3]) / 2 + 0.9), 0.8)
        glow(img, strip, light, radii=(1.5, 3), strengths=(0.6, 0.3))
        paste(img, solid(strip, light, 0.95))


def icon_levels():
    """A server rack: a dark frame with rails and mounting holes and three units, each with its own lights, a power button, drive bays, a vent and screws: the data centers (the levels)."""
    img = new_layer()
    frame = rrect((6, 4, 122, 124), 9)
    steel(img, frame, 4, 124)
    cavity = rrect((13, 10, 115, 118), 5)
    paste(img, solid(cavity, (12, 16, 28)))
    paste(img, outline(cavity, 1.0, EDGE))
    for y in (18, 36, 54, 72, 90, 108):                                     # the mounting holes in the rails
        for x in (9.5, 118.5):
            paste(img, solid(disc(x, y, 1.1), (6, 8, 14)))
    accents = ((80, 255, 140), (255, 190, 60), (58, 208, 255))
    for i, top in enumerate((14, 50, 86)):
        light = accents[i]
        unit = rrect((17, top, 111, top + 32), 5)
        steel(img, unit, top, top + 32)
        paste(img, solid(ImageChops.subtract(unit, rrect((17, top + 2.4, 111, top + 32), 5)), (255, 255, 255), 0.18))    # a lit top edge
        led(img, 27, top + 10, light)
        led(img, 38, top + 10, (255, 80, 70) if i == 1 else light)
        paste(img, lit(disc(32.5, top + 23, 4.0), (176, 190, 218), radius=1.0, bump=2.6, spec=0.9))      # the power button
        paste(img, outline(disc(32.5, top + 23, 4.0), 0.9, EDGE))
        paste(img, solid(disc(32.5, top + 23, 1.4), light, 0.9))
        for k in range(4):                                                  # the drive bays: a dark slot each, with an activity light
            inset(img, (50 + k * 13, top + 7, 59 + k * 13, top + 25), 1.6, light=light if (k + i) % 2 == 0 else None)
        for k in range(4):                                                  # the vent
            paste(img, solid(rrect((104, top + 8 + k * 4.6, 109, top + 9.8 + k * 4.6), 0.5), EDGE, 0.85))
        screw(img, 21, top + 4.5, 1.6)
        screw(img, 107, top + 27.5, 1.6)
    return img


def icon_upgrades():
    """A green arrow pointing up out of a hazard-striped base plate, with circuit lines, speed streaks and stacked chevrons: stronger."""
    img = new_layer()
    plate = rrect((14, 98, 114, 120), 6)
    steel(img, plate, 98, 120)
    stripes = new_mask()
    for k in range(-2, 9):
        stripes = add(stripes, poly([(20 + k * 13, 120), (28 + k * 13, 120), (38 + k * 13, 98), (30 + k * 13, 98)]))
    stripes = ImageChops.multiply(stripes, rrect((19, 102, 109, 116), 3))
    paste(img, lit(stripes, gradient_y(102, 116, [(0, HAZARD_TOP), (1, HAZARD_BOT)]), radius=1.0, bump=1.4, spec=0.4, ambient=0.9))
    for x in (21, 107):
        screw(img, x, 109, 2.2)
    for x, h in ((12, 36), (22, 22), (106, 22), (116, 36)):                  # speed streaks beside the arrow
        streak = rrect((x - 1.2, 88 - h, x + 1.2, 88), 1.2)
        glow(img, streak, (80, 255, 140), radii=(1.5, 4), strengths=(0.5, 0.25))
        paste(img, solid(streak, (150, 255, 180), 0.75))
    arrow = smooth(poly([(64, 4), (112, 54), (84, 54), (84, 94), (44, 94), (44, 54), (16, 54)]), 1.2)
    glow(img, arrow, (80, 255, 140), radii=(2, 6, 12), strengths=(0.6, 0.4, 0.25))
    paste(img, lit(arrow, gradient_y(4, 94, [(0, GREEN_TOP), (1, GREEN_BOT)]), radius=3.2, bump=1.8, spec=0.6, ambient=0.8))
    paste(img, outline(arrow, 1.5, EDGE))
    panel = smooth(shrink(arrow, 5.0), 1.0)                                    # a recessed panel inside the arrow
    paste(img, solid(panel, (20, 90, 50), 0.32))
    paste(img, outline(panel, 0.9, (10, 60, 30)))
    for k, y in enumerate((64, 76, 88)):                                       # three stacked chevrons, brighter towards the top
        chevron = smooth(poly([(52, y), (64, y - 11), (76, y), (76, y + 6), (64, y - 4), (52, y + 6)]), 0.6)
        paste(img, solid(chevron, (230, 255, 236), 0.95 - k * 0.22))
    for x in (49, 79):                                                         # circuit lines on the shaft
        paste(img, solid(line_mask([(x, 58), (x, 90)], 0.9), (200, 255, 215), 0.45))
        paste(img, solid(disc(x, 58, 1.4), (230, 255, 236), 0.7))
    return img


def icon_vehicles():
    """The mech: a yellow body with panel seams, a hazard belt and rivets, a cyan canopy with the pilot in it, a gun with a glowing muzzle, an antenna and four jointed legs with feet."""
    img = new_layer()
    legs = new_mask()
    joints = []
    for sx in (-1, 1):
        for hip, knee, foot in (((18, 78), (36, 92), (40, 114)), ((8, 80), (14, 96), (14, 114))):
            legs = add(legs, line_mask([(64 + sx * hip[0], hip[1]), (64 + sx * knee[0], knee[1]), (64 + sx * foot[0], foot[1])], 6))
            legs = add(legs, rrect((64 + sx * foot[0] - 7, 111, 64 + sx * foot[0] + 7, 118), 2.5))          # the foot pad
            joints.append((64 + sx * knee[0], knee[1]))
    legs = smooth(legs, 1.0)
    paste(img, lit(legs, gradient_y(78, 118, [(0, STEEL_LIP), (1, STEEL_BOT)]), radius=2.4, bump=1.6, spec=0.5, ambient=0.8))
    paste(img, outline(legs, 1.3, EDGE))
    for jx, jy in joints:                                                       # a bolt at every knee
        paste(img, lit(disc(jx, jy, 3.6), (200, 210, 230), radius=0.8, bump=2.4, spec=0.9))
        paste(img, outline(disc(jx, jy, 3.6), 0.9, EDGE))
    antenna = line_mask([(40, 40), (36, 20)], 1.6)
    paste(img, solid(antenna, STEEL_TOP))
    paste(img, outline(antenna, 0.8, EDGE))
    led(img, 36, 19, (255, 80, 70))
    barrel = rrect((84, 46, 118, 56), 3)
    steel(img, barrel, 46, 56)
    for x in (92, 100):
        paste(img, solid(line_mask([(x, 46.5), (x, 55.5)], 1.0), EDGE, 0.7))
    muzzle = rrect((116, 44, 124, 58), 2.5)
    glow(img, muzzle, CYAN, radii=(2, 6), strengths=(0.7, 0.4))
    paste(img, lit(muzzle, (150, 220, 255), radius=1.0, bump=1.4, spec=0.8, ambient=0.9))
    paste(img, outline(muzzle, 1.0, EDGE))
    body = rrect((24, 40, 98, 84), 12)
    glow(img, body, (255, 190, 40), radii=(2, 6), strengths=(0.45, 0.3))
    paste(img, lit(body, gradient_y(40, 84, [(0, HAZARD_TOP), (1, HAZARD_BOT)]), radius=3.2, bump=1.8, spec=0.6, ambient=0.8))
    paste(img, outline(body, 1.5, EDGE))
    belt = ImageChops.multiply(rrect((24, 66, 98, 76), 1), body)                # a dark hazard belt round the middle, with chevrons
    paste(img, solid(belt, (34, 38, 52)))
    for k in range(9):
        paste(img, solid(ImageChops.multiply(poly([(24 + k * 9, 76), (29 + k * 9, 76), (34 + k * 9, 66), (29 + k * 9, 66)]), belt), HAZARD_TOP, 0.95))
    paste(img, solid(line_mask([(60, 46), (60, 64)], 0.8), (150, 100, 10), 0.8))   # panel seams
    paste(img, solid(line_mask([(36, 58), (50, 58)], 0.8), (150, 100, 10), 0.8))
    canopy = smooth(sub(ellipse(54, 44, 24, 24), rrect((0, 44, N, N), 1)), 1.0)
    paste(img, lit(canopy, gradient_y(20, 44, [(0, (190, 245, 255)), (1, (60, 170, 220))]), radius=2.4, bump=1.4, spec=0.9, ambient=0.85))
    paste(img, outline(canopy, 1.3, EDGE))
    pilot = smooth(add(disc(54, 36, 6.5), rrect((46, 40, 62, 44), 1)), 0.6)       # the pilot's head, with a visor
    paste(img, solid(ImageChops.multiply(pilot, canopy), (30, 48, 80), 0.85))
    paste(img, solid(ImageChops.multiply(rrect((49, 33, 59, 37), 1.5), canopy), CYAN, 0.9))
    paste(img, solid(line_mask([(40, 26), (47, 22)], 1.6), (255, 255, 255), 0.7))  # a glint on the glass
    for rx, ry in ((32, 50), (90, 50), (32, 78), (90, 78)):
        screw(img, rx, ry, 2.0)
    return img


def icon_gadgets():
    """A processor chip with pins and a glowing die."""
    img = new_layer()
    pins = new_mask()
    for i in range(5):
        p = 38 + i * 13
        for box in ((p - 3, 14, p + 3, 34), (p - 3, 94, p + 3, 114), (14, p - 3, 34, p + 3), (94, p - 3, 114, p + 3)):
            pins = add(pins, rrect(box, 1.5))
    paste(img, lit(pins, gradient_y(14, 114, [(0, (214, 222, 240)), (1, (130, 144, 180))]), radius=1.0, bump=2.0, spec=0.6, ambient=0.85))
    paste(img, outline(pins, 1.1, EDGE))
    chip = rrect((28, 28, 100, 100), 8)
    steel(img, chip, 28, 100)
    die = rrect((44, 44, 84, 84), 5)
    glow(img, die, CYAN, radii=(2, 6, 12), strengths=(0.8, 0.5, 0.3))
    paste(img, lit(die, gradient_y(44, 84, [(0, (170, 240, 255)), (1, (30, 130, 190))]), radius=2.0, bump=1.4, spec=0.7, ambient=0.9))
    paste(img, outline(die, 1.3, EDGE))
    paste(img, solid(disc(36, 36, 2.2), (255, 210, 80)))
    return img


def icon_wardrobe():
    """A shirt on a hanger: collar, sleeves with cuffs, a hazard-yellow sash, a chest pocket, a button placket, stitching and folds, and a glowing cyan button: the wardrobe."""
    img = new_layer()
    hook = line_mask([(64, 18), (64, 10), (70, 6), (76, 10)], 3.0)               # the hanger hook
    steel(img, hook, 4, 18)
    body = poly([(44, 18), (84, 18), (118, 40), (104, 64), (93, 53), (93, 114), (35, 114), (35, 53), (24, 64), (10, 40)])
    shirt = smooth(sub(body, ellipse(64, 16, 14, 11)), 1.4)
    steel(img, shirt, 18, 114)
    paste(img, outline(ellipse(64, 16, 14, 11), 1.4, EDGE))
    collar = ImageChops.subtract(ellipse(64, 20, 17, 12), ellipse(64, 16, 12, 9))                # the ribbed collar
    paste(img, lit(ImageChops.multiply(collar, rrect((0, 0, N, 40), 1)), (112, 132, 176), radius=1.0, bump=1.6, spec=0.5, ambient=0.9))
    paste(img, outline(ImageChops.multiply(collar, rrect((0, 0, N, 40), 1)), 0.9, EDGE))
    for pts in (((22, 62), (32, 52)), ((106, 62), (96, 52)), ((37, 108), (91, 108))):        # cuffs and hem: a darker band
        paste(img, solid(line_mask(list(pts), 3.0), (28, 36, 56), 0.9))
    for k in range(10):                                                                           # stitching along the hem
        paste(img, solid(line_mask([(40 + k * 5.4, 104), (42.4 + k * 5.4, 104)], 0.7), (190, 205, 235), 0.7))
    fold_a = ImageChops.multiply(poly([(48, 30), (54, 30), (60, 112), (52, 112)]), shirt)         # soft folds
    paste(img, solid(fold_a, (10, 14, 26), 0.2))
    fold_b = ImageChops.multiply(poly([(84, 56), (88, 56), (86, 112), (80, 112)]), shirt)
    paste(img, solid(fold_b, (10, 14, 26), 0.22))
    strap = ImageChops.multiply(poly([(38, 46), (54, 46), (100, 104), (86, 114)]), shirt)
    paste(img, lit(strap, gradient_y(46, 114, [(0, HAZARD_TOP), (1, HAZARD_BOT)]), radius=1.4, bump=1.8, spec=0.5, ambient=0.85))
    paste(img, outline(strap, 1.1, EDGE))
    for k in range(8):
        paste(img, solid(line_mask([(44 + k * 7.2, 52 + k * 7.6), (46 + k * 7.2, 53.6 + k * 7.6)], 0.6), (120, 80, 8), 0.7))
    pocket = rrect((42, 66, 62, 84), 2.5)
    paste(img, solid(pocket, (44, 56, 86), 0.9))
    paste(img, outline(pocket, 0.9, EDGE))
    paste(img, solid(line_mask([(44, 70), (60, 70)], 0.7), (190, 205, 235), 0.6))
    for y in (22, 34, 46):                                                                         # the buttons of the placket
        paste(img, lit(disc(64, y, 2.2), (150, 220, 255), radius=0.6, bump=2.2, spec=0.9))
        paste(img, outline(disc(64, y, 2.2), 0.7, EDGE))
    button = disc(52, 94, 5.4)
    glow(img, button, CYAN, radii=(2, 5), strengths=(0.7, 0.4))
    paste(img, solid(button, (120, 220, 255)))
    paste(img, solid(disc(50.5, 92.5, 1.6), (255, 255, 255), 0.8))
    return img


def icon_settings():
    """A cog with chamfered teeth, a ring of bolts, a grooved inner ring, spokes and a glowing core in a hex nut."""
    import math
    img = new_layer()
    cx = cy = 64.0
    teeth = new_mask()
    for k in range(8):
        a = k * math.tau / 8
        ca, sa = math.cos(a), math.sin(a)
        pts = []
        for r, half in ((34, 12), (57, 8)):
            for sign in (-1, 1):
                pts.append((cx + ca * r + (-sa) * half * sign, cy + sa * r + ca * half * sign))
        teeth = add(teeth, poly([pts[0], pts[2], pts[3], pts[1]]))
    ring = disc(cx, cy, 43)
    cog = smooth(sub(add(teeth, ring), disc(cx, cy, 14)), 1.2)
    steel(img, cog, 7, 121)
    face = smooth(sub(disc(cx, cy, 36), disc(cx, cy, 14)), 0.8)                  # the inner face is a little darker and lower
    paste(img, solid(face, (12, 18, 34), 0.35))
    paste(img, outline(disc(cx, cy, 36), 1.0, EDGE))
    for k in range(24):                                                            # grooves round the inner ring
        a = k * math.tau / 24
        paste(img, solid(line_mask([(cx + math.cos(a) * 29, cy + math.sin(a) * 29), (cx + math.cos(a) * 33, cy + math.sin(a) * 33)], 0.8), EDGE, 0.6))
    for k in range(8):                                                             # a bolt at every tooth
        a = k * math.tau / 8 + math.tau / 16
        screw(img, cx + math.cos(a) * 24, cy + math.sin(a) * 24, 2.4)
    spokes = new_mask()
    for k in range(4):
        a = k * math.tau / 4
        spokes = add(spokes, line_mask([(cx + math.cos(a) * 12, cy + math.sin(a) * 12), (cx + math.cos(a) * 30, cy + math.sin(a) * 30)], 4.0))
    paste(img, lit(spokes, gradient_y(30, 98, [(0, STEEL_LIP), (1, STEEL_TOP)]), radius=1.2, bump=1.6, spec=0.5, ambient=0.9))
    paste(img, outline(spokes, 0.9, EDGE))
    hexagon = poly([(cx + math.cos(k * math.tau / 6) * 15, cy + math.sin(k * math.tau / 6) * 15) for k in range(6)])
    steel(img, hexagon, 49, 79)
    hub = disc(cx, cy, 8)
    glow(img, hub, CYAN, radii=(2, 5, 9), strengths=(0.8, 0.5, 0.3))
    paste(img, lit(hub, gradient_y(56, 72, [(0, (190, 245, 255)), (1, (50, 160, 220))]), radius=1.6, bump=1.6, spec=0.9, ambient=0.9))
    paste(img, outline(hub, 1.0, EDGE))
    return img


def icon_exit():
    """An exit: a steel doorway with the door swung open, a dim room inside, a hazard-yellow lintel with an exit lamp, and a red arrow leaving through it: exit the game."""
    img = new_layer()
    frame = rrect((10, 8, 84, 122), 6)
    steel(img, frame, 8, 122)
    room = rrect((20, 20, 74, 122), 3)                                          # the dark room seen through the doorway
    paste(img, lit(room, gradient_y(20, 122, [(0, (20, 30, 54)), (1, (6, 9, 18))]), radius=1.0, bump=0.6, spec=0.1, ambient=1.0))
    paste(img, outline(room, 1.2, EDGE))
    floor_glow = ImageChops.multiply(rrect((20, 104, 74, 122), 2), room)
    paste(img, solid(floor_glow, (255, 120, 60), 0.18))
    door = poly([(20, 20), (50, 28), (50, 124), (20, 122)])                       # the door leaf, opened towards us: a trapezoid
    steel(img, door, 20, 124)
    for y0, y1 in ((36, 62), (72, 108)):                                         # two raised panels on the door
        panel = poly([(25, y0 + 1), (45, y0 + 4), (45, y1 - 1), (25, y1 + 1)])
        paste(img, solid(panel, (22, 30, 52), 0.75))
        paste(img, outline(panel, 0.9, EDGE))
    paste(img, lit(disc(44, 78, 3.0), (255, 226, 110), radius=0.7, bump=2.4, spec=0.9))                  # the handle
    paste(img, outline(disc(44, 78, 3.0), 0.8, EDGE))
    for y in (34, 110):                                                          # hinges
        paste(img, lit(rrect((17, y, 22, y + 9), 1.2), (190, 200, 224), radius=0.5, bump=2.0, spec=0.8))
    lintel = rrect((8, 2, 86, 18), 4)                                           # the hazard lintel with the lamp
    paste(img, lit(lintel, gradient_y(2, 18, [(0, HAZARD_TOP), (1, HAZARD_BOT)]), radius=1.4, bump=1.6, spec=0.5, ambient=0.9))
    paste(img, outline(lintel, 1.2, EDGE))
    for k in range(5):
        paste(img, solid(ImageChops.multiply(poly([(12 + k * 15, 18), (19 + k * 15, 18), (25 + k * 15, 2), (18 + k * 15, 2)]), lintel), (34, 38, 52), 0.9))
    lamp = rrect((34, 5, 60, 15), 3)
    glow(img, lamp, (80, 255, 140), radii=(2, 5), strengths=(0.6, 0.3))
    paste(img, solid(lamp, (20, 70, 40)))
    paste(img, solid(rrect((36, 7, 58, 13), 2), (110, 255, 160), 0.95))
    arrow = smooth(poly([(62, 56), (96, 56), (96, 40), (124, 68), (96, 96), (96, 80), (62, 80)]), 1.2)
    glow(img, arrow, (255, 90, 60), radii=(2, 6, 12), strengths=(0.7, 0.45, 0.25))
    paste(img, lit(arrow, gradient_y(40, 96, [(0, (255, 170, 120)), (1, (210, 50, 40))]), radius=3.0, bump=1.8, spec=0.6, ambient=0.85))
    paste(img, outline(arrow, 1.5, EDGE))
    for k in range(3):                                                            # chevrons in the arrow, pointing the way out
        x = 70 + k * 10
        chevron = smooth(poly([(x, 52), (x + 8, 68), (x, 84), (x - 4, 84), (x + 4, 68), (x - 4, 52)]), 0.5)
        paste(img, solid(ImageChops.multiply(chevron, arrow), (255, 236, 220), 0.9 - k * 0.2))
    return img


def icon_shop():
    """A shop kiosk: a striped awning over a steel counter, a screen showing a green token, shelves with goods and a hanging price tag: the shop."""
    img = new_layer()
    back = rrect((14, 28, 114, 112), 5)                                         # the back wall of the kiosk, with a dark inside
    steel(img, back, 28, 112)
    inner = rrect((22, 38, 106, 98), 3)
    paste(img, lit(inner, gradient_y(38, 98, [(0, (24, 34, 58)), (1, (8, 12, 24))]), radius=1.0, bump=0.6, spec=0.1, ambient=1.0))
    paste(img, outline(inner, 1.1, EDGE))
    for y in (62, 84):                                                           # two shelves with goods
        shelf = rrect((24, y, 104, y + 3.5), 1)
        paste(img, lit(shelf, (150, 164, 196), radius=0.6, bump=1.6, spec=0.6, ambient=0.9))
        paste(img, outline(shelf, 0.8, EDGE))
    for x, y, color in ((28, 50, (255, 190, 60)), (42, 52, (58, 208, 255)), (80, 51, (255, 90, 90)), (94, 52, (150, 255, 170))):        # boxes on the upper shelf
        box = rrect((x, y, x + 9, y + 12), 1.5)
        paste(img, lit(box, gradient_y(y, y + 12, [(0, color), (1, tuple(int(c * 0.55) for c in color))]), radius=0.8, bump=1.6, spec=0.5, ambient=0.9))
        paste(img, outline(box, 0.9, EDGE))
    for x, y in ((30, 70), (46, 71), (84, 70), (96, 71)):                        # goods on the lower shelf: little chips and bottles
        chip = rrect((x, y, x + 8, y + 11), 1.2)
        paste(img, lit(chip, gradient_y(y, y + 11, [(0, (70, 90, 130)), (1, (30, 40, 70))]), radius=0.8, bump=1.4, spec=0.5, ambient=0.9))
        paste(img, outline(chip, 0.9, EDGE))
        paste(img, solid(rrect((x + 2, y + 3, x + 6, y + 7), 0.8), CYAN, 0.9))
    screen = rrect((50, 38, 78, 60), 3)                                          # the glowing screen with a token on it
    glow(img, screen, (80, 255, 150), radii=(2, 5), strengths=(0.6, 0.3))
    paste(img, lit(screen, gradient_y(38, 60, [(0, (30, 90, 60)), (1, (8, 36, 22))]), radius=1.0, bump=0.8, spec=0.3, ambient=1.0))
    paste(img, outline(screen, 1.0, EDGE))
    coin = disc(64, 49, 7.5)
    paste(img, lit(coin, gradient_y(41, 57, [(0, (60, 200, 110)), (1, (18, 110, 60))]), radius=1.4, bump=1.6, spec=0.6, ambient=0.9))
    paste(img, outline(coin, 1.0, (250, 214, 110)))
    chip_body = rrect((60, 45, 68, 53), 1)
    paste(img, solid(chip_body, (20, 28, 30)))
    paste(img, solid(rrect((61.5, 46.5, 66.5, 51.5), 0.6), (60, 220, 140), 0.9))
    counter = rrect((8, 98, 120, 120), 5)                                        # the counter in front
    steel(img, counter, 98, 120)
    paste(img, solid(rrect((16, 105, 112, 108), 1), (14, 18, 30), 0.8))
    for x in (20, 108):
        screw(img, x, 112, 2.0)
    awning = rrect((6, 8, 122, 34), 6)                                           # the awning: hazard stripes with a scalloped edge
    paste(img, lit(awning, gradient_y(8, 34, [(0, HAZARD_TOP), (1, HAZARD_BOT)]), radius=2.0, bump=1.6, spec=0.5, ambient=0.9))
    stripes = new_mask()
    for k in range(0, 8):
        stripes = add(stripes, rrect((10 + k * 30, 8, 24 + k * 30, 34), 0))
    dark = new_mask()
    for k in range(6):
        dark = add(dark, poly([(10 + k * 20, 8), (20 + k * 20, 8), (14 + k * 20, 34), (4 + k * 20, 34)]))
    paste(img, solid(ImageChops.multiply(dark, awning), (34, 38, 52), 0.92))
    paste(img, outline(awning, 1.4, EDGE))
    for k in range(6):                                                           # scallops hanging under the awning
        scallop = ellipse(15 + k * 19.2, 34, 9.6, 6)
        scallop = ImageChops.multiply(scallop, rrect((0, 34, N, 44), 0))
        paste(img, lit(scallop, gradient_y(34, 44, [(0, HAZARD_BOT), (1, (150, 90, 8))]), radius=1.0, bump=1.2, spec=0.3, ambient=0.9))
        paste(img, outline(scallop, 1.0, EDGE))
    tag = rrect((100, 40, 118, 56), 2.5)                                         # a price tag on a string
    paste(img, solid(line_mask([(109, 34), (109, 42)], 0.9), (210, 220, 240), 0.9))
    paste(img, lit(tag, (250, 250, 255), radius=0.8, bump=1.2, spec=0.4, ambient=0.95))
    paste(img, outline(tag, 1.0, EDGE))
    paste(img, solid(disc(109, 44, 1.5), (60, 70, 100), 0.9))
    paste(img, solid(rrect((104, 49, 114, 51), 0.5), (200, 40, 40), 0.9))
    return img


def icon_lightning():
    """A forked bolt of lightning, white-hot in the middle with a cyan glow: the lightning attack."""
    img = new_layer()
    bolt = poly([(76, 6), (32, 70), (58, 70), (44, 122), (98, 50), (70, 50), (96, 6)])
    glow(img, bolt, CYAN, radii=(2, 7, 14), strengths=(0.9, 0.6, 0.35))
    paste(img, lit(bolt, gradient_y(6, 122, [(0, (235, 252, 255)), (1, (70, 190, 255))]), radius=2.0, bump=1.6, spec=0.7, ambient=0.95))
    paste(img, outline(bolt, 1.6, EDGE))
    paste(img, solid(line_mask([(80, 14), (50, 62), (72, 60), (56, 100)], 3.0), (255, 255, 255)))
    for points in ([(32, 70), (18, 76), (22, 90)], [(98, 50), (112, 46), (110, 32)]):      # the forks
        paste(img, solid(line_mask(points, 2.6), (170, 235, 255)))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    icons = {"icon_firewall": icon_firewall(), "icon_lock": _padlock(HAZARD_TOP, HAZARD_BOT, False), "icon_unlocked": _padlock(GREEN_TOP, GREEN_BOT, True),
             "icon_levels": icon_levels(), "icon_upgrades": icon_upgrades(), "icon_vehicles": icon_vehicles(), "icon_gadgets": icon_gadgets(), "icon_wardrobe": icon_wardrobe(), "icon_settings": icon_settings(), "icon_exit": icon_exit(), "icon_shop": icon_shop(),
             "icon_lightning": icon_lightning()}
    sheet = Image.new("RGBA", (N * len(icons) + 10 * (len(icons) + 1), N + 20), (24, 30, 46, 255))
    for i, (name, layer) in enumerate(icons.items()):
        small = layer.resize((N, N), Image.LANCZOS)
        small.save(os.path.join(OUT, name + ".png"))
        sheet.alpha_composite(small, (10 + i * (N + 10), 10))
    sheet.save(art_lib.preview_path("ui_icons.png"))
    print("done")


if __name__ == "__main__":
    main()
