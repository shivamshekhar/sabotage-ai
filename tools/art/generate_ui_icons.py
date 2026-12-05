"""Draws the game's small icons:

    icon_firewall.png     a steel shield with a brick wall in it and a flame over it: the title of the puzzle window (HackPopup)
    icon_lock.png         a closed padlock (hazard yellow): the puzzle is not solved yet, or a level is locked
    icon_unlocked.png     an open padlock (green): access granted
    icon_lightning.png    a forked bolt: the lightning attack in the shop and CUSTOMIZE

and the icons of the title screen's menu and the shop's categories, all in one simple style (a pale shape, a dark edge, a faint cyan glow, one yellow detail): icon_levels (steps with a
flag), icon_upgrades (two chevrons), icon_shop (a cart), icon_wardrobe (a T-shirt), icon_settings (a cog), icon_exit (a doorway with an arrow), icon_gadgets (a chip) and
icon_vehicles (the mech).

Usage (from the repo root; needs Pillow, numpy, opencv):
    python tools/art/generate_ui_icons.py       writes assets/common/ui/icons/icon_*.png (128x128) and tmp/art_previews/ui_icons.png (all of them, for looking at only)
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


# ---------------------------------------------------------------------------------------------------------------------------
# The menu and shop icons: one simple shape each, in the same flat style (pale steel, a dark edge, a faint cyan glow) with a single hazard-yellow accent.
PALE_TOP = (236, 244, 255)
PALE_BOT = (150, 172, 214)


def body(img, mask, y0=20, y1=108):
    """The main shape of an icon."""
    glow(img, mask, CYAN, radii=(3, 7), strengths=(0.35, 0.2))
    paste(img, lit(mask, gradient_y(y0, y1, [(0, PALE_TOP), (1, PALE_BOT)]), radius=2.0, bump=1.2, spec=0.35, ambient=0.92))
    paste(img, outline(mask, 2.0, EDGE))


def accent(img, mask, y0=20, y1=108):
    """The one yellow detail of an icon."""
    paste(img, lit(mask, gradient_y(y0, y1, [(0, HAZARD_TOP), (1, HAZARD_BOT)]), radius=1.4, bump=1.2, spec=0.35, ambient=0.92))
    paste(img, outline(mask, 1.6, EDGE))


def icon_levels():
    """Three steps with a flag on the highest: the levels."""
    img = new_layer()
    steps = add(add(rrect((16, 82, 48, 110), 4), rrect((48, 64, 80, 110), 4)), rrect((80, 46, 112, 110), 4))
    body(img, steps, 46, 110)
    paste(img, solid(line_mask([(94, 46), (94, 14)], 5), PALE_TOP))
    accent(img, poly([(94, 14), (62, 23), (94, 34)]), 14, 34)
    return img


def icon_upgrades():
    """Two chevrons pointing up."""
    img = new_layer()
    accent(img, poly([(64, 16), (106, 56), (92, 70), (64, 44), (36, 70), (22, 56)]), 16, 70)
    body(img, poly([(64, 60), (106, 100), (92, 114), (64, 88), (36, 114), (22, 100)]), 60, 114)
    return img


def icon_shop():
    """A shopping cart with yellow wheels."""
    img = new_layer()
    handle = line_mask([(14, 24), (30, 24), (44, 80), (98, 80)], 9)
    body(img, handle, 20, 84)
    body(img, smooth(poly([(34, 36), (114, 36), (102, 70), (43, 70)]), 1.2), 36, 70)
    accent(img, add(disc(52, 100, 11), disc(92, 100, 11)), 89, 111)
    return img


def icon_vehicles():
    """The mech, seen from the front: a cab with its window, two legs and their feet."""
    img = new_layer()
    legs = add(add(rrect((36, 74, 50, 100), 3), rrect((78, 74, 92, 100), 3)), add(rrect((24, 96, 54, 112), 5), rrect((74, 96, 104, 112), 5)))
    body(img, legs, 74, 112)
    body(img, rrect((22, 20, 106, 80), 18), 20, 80)
    accent(img, rrect((40, 36, 88, 58), 11), 36, 58)
    return img


def icon_gadgets():
    """A chip with its pins."""
    img = new_layer()
    pins = new_mask()
    for p in (46, 64, 82):
        for box in ((p - 4, 14, p + 4, 34), (p - 4, 94, p + 4, 114), (14, p - 4, 34, p + 4), (94, p - 4, 114, p + 4)):
            pins = add(pins, rrect(box, 3))
    body(img, pins, 14, 114)
    body(img, rrect((28, 28, 100, 100), 12), 28, 100)
    accent(img, rrect((48, 48, 80, 80), 6), 48, 80)
    return img


def icon_wardrobe():
    """A T-shirt with a yellow collar."""
    img = new_layer()
    shirt = poly([(44, 18), (84, 18), (116, 40), (102, 62), (90, 55), (90, 112), (38, 112), (38, 55), (26, 62), (12, 40)])
    body(img, smooth(shirt, 1.4), 18, 112)
    collar = ImageChops.multiply(sub(ellipse(64, 18, 20, 18), ellipse(64, 18, 11, 10)), rrect((0, 18, N, N), 1))
    accent(img, collar, 18, 36)
    return img


def icon_settings():
    """A cog with a yellow hub."""
    img = new_layer()
    cog = disc(64, 64, 36)
    for k in range(8):
        angle = k * np.pi / 4.0
        along = np.array([np.cos(angle), np.sin(angle)])
        across = np.array([-along[1], along[0]])
        centre = np.array([64.0, 64.0])
        cog = add(cog, poly([tuple(centre + along * r + across * w) for r, w in ((30, -11), (50, -7), (50, 7), (30, 11))]))
    body(img, sub(smooth(cog, 1.2), disc(64, 64, 18)), 14, 114)
    accent(img, disc(64, 64, 9), 55, 73)
    return img


def icon_exit():
    """A doorway with an arrow leaving it."""
    img = new_layer()
    body(img, sub(rrect((18, 14, 76, 114), 8), rrect((32, 28, 80, 100), 3)), 14, 114)
    accent(img, poly([(46, 55), (84, 55), (84, 38), (116, 64), (84, 90), (84, 73), (46, 73)]), 38, 90)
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
