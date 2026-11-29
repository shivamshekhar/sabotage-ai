"""Generates the Token, the currency of the game (scripts/shop/token.gd): a round coin that is a piece of a green printed circuit board, drawn flat like a cartoon coin (a ring, an inset board, no outline and no glow).

Usage (needs Pillow and numpy; from the repo root):  python tools/art/generate_token.py

Writes assets/levels/common/tiles/data_center/pickups/token.png (a tile picture, TILE px square, so the level editor offers it as the "Token" tile) and, for looking at only,
tmp/art_previews/token_preview.png. The look is a real board seen from above: a deep green mask, bundles of light traces with a dark outline that bend at 45 degrees and end in ring pads,
dotted pad arrays (like the underside of a processor), silver solder balls, and a flat outer ring.
"""
import os

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import art_lib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "levels", "common", "tiles", "data_center", "pickups", "token.png")

# TILE: the picture's size (px): a level tile. DISC_RADIUS: the radius (px) of the coin in it; the rest is the glow. SS: the supersampling (the picture is drawn this many times bigger).
TILE = 70
DISC_RADIUS = 22.0
SS = 8

# The colours.
INK = (4, 26, 14, 255)
RING = (62, 196, 104, 255)               # the outer ring of the coin
INSET_LINE = (30, 140, 72, 255)          # the thin line between the ring and the board
INSET = (28, 150, 76, 255)               # the board inside the ring
TRACE = (112, 226, 138, 255)             # a trace
TRACE_EDGE = (16, 108, 54, 255)          # the dark line round a trace
PAD_RING = (180, 240, 190, 255)
SILVER = (226, 232, 238, 255)
SILVER_SHADE = (120, 130, 140, 255)


def s(v):
    return int(round(v * SS))


def canvas():
    return Image.new("RGBA", (TILE * SS, TILE * SS), (0, 0, 0, 0))


def mask():
    return Image.new("L", (TILE * SS, TILE * SS), 0)


def disc(cx, cy, r):
    m = mask()
    ImageDraw.Draw(m).ellipse([s(cx - r), s(cy - r), s(cx + r), s(cy + r)], fill=255)
    return m


def polyline(points, width):
    """A thick line through the points (in tile px) with round joints, as a mask."""
    m = mask()
    d = ImageDraw.Draw(m)
    pts = [(s(x), s(y)) for x, y in points]
    d.line(pts, fill=255, width=s(width), joint="curve")
    for x, y in pts:
        d.ellipse([x - s(width) / 2, y - s(width) / 2, x + s(width) / 2, y + s(width) / 2], fill=255)
    return m


def paint(img, m, color, clip=None, alpha=1.0):
    if clip is not None:
        m = ImageChops.multiply(m, clip)
    layer = Image.new("RGBA", img.size, color[:3] + (0,))
    layer.putalpha(m.point(lambda v: int(v * alpha * (color[3] / 255 if len(color) > 3 else 1))))
    img.alpha_composite(layer)


def radial(size, centre, inner, outer, radius):
    """A picture that goes from colour `inner` at `centre` to `outer` at `radius` px (tile px) from it."""
    ys, xs = np.mgrid[0:size[1], 0:size[0]].astype(np.float32)
    k = np.clip(np.hypot(xs / SS - centre[0], ys / SS - centre[1]) / radius, 0.0, 1.0)[..., None]
    arr = np.array(inner, np.float32) * (1 - k) + np.array(outer, np.float32) * k
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def trace(img, points, clip, width=1.1):
    """A trace: a light line with a dark outline (the way a board's copper looks under the mask)."""
    paint(img, polyline(points, width + 1.3), TRACE_EDGE, clip=clip)
    paint(img, polyline(points, width), TRACE, clip=clip)


def pad(img, x, y, clip, r=1.9):
    """A ring pad at the end of a trace: a dark ring, a light ring and a dark hole."""
    paint(img, disc(x, y, r + 0.7), TRACE_EDGE, clip=clip)
    paint(img, disc(x, y, r), PAD_RING, clip=clip)
    paint(img, disc(x, y, r * 0.5), INK, clip=clip)


def solder_ball(img, x, y, clip, r=1.5):
    """A silver solder ball: a dark ring, a silver body, a bright glint."""
    paint(img, disc(x, y, r + 0.5), INK, clip=clip, alpha=0.8)
    paint(img, disc(x, y, r), SILVER_SHADE, clip=clip)
    paint(img, disc(x - r * 0.15, y - r * 0.2, r * 0.75), SILVER, clip=clip)
    paint(img, disc(x - r * 0.4, y - r * 0.45, r * 0.3), (255, 255, 255, 255), clip=clip)


def dot_array(img, x0, y0, columns, rows, pitch, clip):
    """A grid of small dark pads with a light rim, like the underside of a chip."""
    for i in range(columns):
        for j in range(rows):
            x, y = x0 + i * pitch, y0 + j * pitch
            paint(img, disc(x, y, 0.95), TRACE, clip=clip, alpha=0.9)
            paint(img, disc(x, y, 0.6), INK, clip=clip, alpha=0.9)


def make():
    c = TILE / 2.0
    img = canvas()
    # flat, like a cartoon coin: an outer ring of one green, a darker inset board inside it with a thin dark line between them (no glow, no outline)
    paint(img, disc(c, c, DISC_RADIUS), RING)
    paint(img, disc(c, c, DISC_RADIUS - 3.0), INSET_LINE)
    inside = disc(c, c, DISC_RADIUS - 3.5)
    paint(img, inside, INSET)
    # a dotted pad array on the upper right and another on the lower left (clipped to the coin)
    dot_array(img, c + 1.5, c - 15.5, 7, 6, 2.3, inside)
    dot_array(img, c - 17.5, c + 3.5, 6, 6, 2.3, inside)
    # bundles of traces: parallel lines that run across, bend at 45 degrees and end in pads
    bundles = [
        ([(c - 20, c - 6), (c - 12, c - 6), (c - 6, c - 12), (c - 6, c - 18)], 3),
        ([(c - 20, c - 11), (c - 14, c - 11), (c - 10, c - 15), (c - 10, c - 20)], 1),
        ([(c - 4, c + 20), (c - 4, c + 10), (c + 4, c + 2), (c + 14, c + 2), (c + 20, c - 4)], 3),
        ([(c + 3, c + 20), (c + 3, c + 13), (c + 9, c + 7), (c + 20, c + 7)], 2),
        ([(c - 12, c + 18), (c - 12, c + 12), (c - 8, c + 8)], 1),
        ([(c + 6, c - 20), (c + 6, c - 12), (c + 10, c - 8)], 1),
    ]
    for points, lanes in bundles:
        for lane in range(lanes):
            shifted = [(x + lane * 1.7 * 0.7, y + lane * 1.7 * 0.7) for x, y in points]
            trace(img, shifted, inside)
            pad(img, shifted[-1][0], shifted[-1][1], inside)
    # silver solder balls
    for x, y in ((c - 2, c - 4), (c + 8, c + 12), (c - 15, c - 2), (c + 13, c - 5), (c - 6, c + 14), (c + 3, c - 14)):
        solder_ball(img, x, y, inside)
    return img.resize((TILE, TILE), Image.LANCZOS)


if __name__ == "__main__":
    token = make()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    token.save(OUT)
    preview = Image.new("RGBA", (TILE * 4 + 20, TILE * 4 + 20), (14, 20, 34, 255))
    preview.alpha_composite(token.resize((TILE * 4, TILE * 4), Image.NEAREST), (10, 10))
    preview.save(art_lib.preview_path("token_preview.png"))
    print("wrote", os.path.normpath(OUT))
