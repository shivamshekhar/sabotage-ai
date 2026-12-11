"""Generates the health pickup (scripts/pickups/health_pickup.gd): a coin like the Token (tools/art/generate_token.py) with the same flat ring and inset board, but red, with a white cross on it: it
gives the player health points back.

Usage (needs Pillow; from the repo root):  python tools/art/generate_health_pickup.py

Writes assets/tiles/game/pickups/health_pickup.png (a tile picture, TILE px square, so the level editor offers it as a tile) and, for looking at only, tmp/art_previews/health_pickup_preview.png.
"""
import math
import os

from PIL import Image, ImageDraw

import art_lib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "tiles", "game", "pickups", "health_pickup.png")

# TILE / DISC_RADIUS / SS: the picture's size (px), the radius of the coin in it (the same as the Token's, so the two are the same size) and the supersampling.
TILE = 70
DISC_RADIUS = 22.0
SS = 8

RING = (236, 84, 100, 255)              # the outer ring
INSET_LINE = (176, 36, 62, 255)         # the thin line between the ring and the board
INSET = (196, 44, 72, 255)              # the board
TRACE = (255, 150, 164, 255)            # a trace on it
TRACE_EDGE = (132, 20, 46, 255)         # the dark line round a trace
CROSS = (255, 250, 246, 255)
CROSS_SHADE = (232, 196, 200, 255)
CROSS_EDGE = (120, 16, 40, 255)

# CROSS_ARM / CROSS_LENGTH: the thickness of the cross's arms and how far its ends are from the middle (px, before the supersampling).
CROSS_ARM = 8.4
CROSS_LENGTH = 12.5


def s(v):
    return v * SS


def trace(d, points, width):
    """A trace with a dark edge: a polyline that bends at 45 degrees and ends in a pad."""
    for color, w in ((TRACE_EDGE, width + 1.6), (TRACE, width)):
        d.line([(s(x), s(y)) for x, y in points], fill=color, width=int(s(w)), joint="curve")
    x, y = points[-1]
    for color, r in ((TRACE_EDGE, 2.4), (TRACE, 1.6)):
        d.ellipse([s(x - r), s(y - r), s(x + r), s(y + r)], fill=color)
    d.ellipse([s(x - 0.7), s(y - 0.7), s(x + 0.7), s(y + 0.7)], fill=INSET)


def make():
    c = TILE / 2.0
    img = Image.new("RGBA", (TILE * SS, TILE * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for r, color in ((DISC_RADIUS, RING), (DISC_RADIUS - 2.6, INSET_LINE), (DISC_RADIUS - 3.4, INSET)):
        d.ellipse([s(c - r), s(c - r), s(c + r), s(c + r)], fill=color)
    # traces in the four corners of the board, away from the cross
    for sx in (-1, 1):
        for sy in (-1, 1):
            trace(d, [(c + sx * 17, c + sy * 6), (c + sx * 14, c + sy * 9), (c + sx * 14, c + sy * 14), (c + sx * 9, c + sy * 17)], 1.1)
    # the cross: white, with a dark edge and a shaded underside
    for color, grow, dy in ((CROSS_EDGE, 1.4, 0.0), (CROSS_SHADE, 0.0, 0.9), (CROSS, 0.0, -0.3)):
        a, l = CROSS_ARM / 2.0 + grow, CROSS_LENGTH + grow
        for box in ((c - l, c - a + dy, c + l, c + a + dy), (c - a, c - l + dy, c + a, c + l + dy)):
            d.rounded_rectangle([s(box[0]), s(box[1]), s(box[2]), s(box[3])], radius=s(2.2), fill=color)
    return img.resize((TILE, TILE), Image.LANCZOS)


def main():
    picture = make()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    picture.save(OUT)
    token = Image.open(os.path.join(HERE, "..", "..", "assets", "tiles", "game", "pickups", "token.png")).convert("RGBA")
    sheet = Image.new("RGBA", (TILE * 4 * 2, TILE * 4), (22, 28, 44, 255))
    for k, im in enumerate((token, picture)):
        sheet.alpha_composite(im.resize((TILE * 4, TILE * 4), Image.LANCZOS), (k * TILE * 4, 0))
    sheet.save(art_lib.preview_path("health_pickup_preview.png"))
    print("wrote", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
