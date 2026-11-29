"""Makes the buzzsaw hazard's pictures (see Buzzsaw, scripts/level/buzzsaw.gd):

    assets/common/buzzsaw/blade.png      the round blade, whole (the game turns it and shows the part above the floor)
    assets/common/buzzsaw/slot.png       the steel slot in the floor it spins in, drawn over the blade's lower edge
    assets/common/tiles/data_center/hazards/buzzsaw.png      the saw as it stands in a tile: the level editor's picture

The blade and the slot are saved at ASSET_SCALE times their size in the game.

Usage (from the repo root; needs numpy, pillow, opencv):
    python tools/art/generate_buzzsaw.py
"""
import math
import os

from PIL import Image

import art_lib as al

OUT = os.path.join(al.ROOT, "assets", "common", "buzzsaw")
TILE_OUT = os.path.join(al.ROOT, "assets", "common", "tiles", "data_center", "hazards", "buzzsaw.png")

ASSET_SCALE = 2          # picture pixels per game pixel
RADIUS = 36.0            # the blade's radius to the tips of its teeth, game pixels (keep in step with Buzzsaw.RADIUS)
TEETH = 12
TILE = 70
CENTRE_Y = 64            # where the middle of the blade is in its tile (keep in step with Buzzsaw.CENTRE)
SLOT = (76, 12)          # the slot's size, game pixels

STEEL = (172, 184, 204)
DARK_STEEL = (92, 100, 120)
DARK = (40, 44, 56)
HOT = (255, 96, 48)
YELLOW = (232, 180, 40)


def blade():
    side = int(RADIUS * 2) + 4
    c = side / 2.0
    canvas = Image.new("RGBA", (side * al.S, side * al.S), (0, 0, 0, 0))

    def m():
        return al.mk(side, side)

    # hooked teeth: each rises steeply to its tip and falls back along the way the blade turns (clockwise)
    points = []
    for i in range(TEETH):
        a = math.tau * i / TEETH
        for offset, radius in ((0.0, RADIUS - 8.0), (0.62, RADIUS), (0.70, RADIUS - 1.5), (0.86, RADIUS - 8.5)):
            t = a + offset * math.tau / TEETH
            points.append((c + math.cos(t) * radius, c + math.sin(t) * radius))
    al.part(canvas, al.poly(m(), points), STEEL, radius=3.0, spec=0.6)
    al.part(canvas, al.ell(m(), c, c, RADIUS - 11.0), DARK_STEEL, outline_w=0.8, radius=9.0)
    # three curved vent slots and a streak of heat: what makes the turning visible
    for k in range(3):
        a = math.tau * k / 3
        arc = [(c + math.cos(a + t * 0.16) * (RADIUS - 17 + t), c + math.sin(a + t * 0.16) * (RADIUS - 17 + t)) for t in range(5)]
        for start, end in zip(arc, arc[1:]):
            al.paste(canvas, al.solid(al.line(m(), start, end, 3.2), DARK))
    heat = al.line(m(), (c + RADIUS * 0.50, c - RADIUS * 0.28), (c + RADIUS * 0.62, c + RADIUS * 0.04), 2.0)
    al.glow(canvas, heat, HOT, radii=(1, 2.5, 5), strengths=(0.8, 0.6, 0.4))
    al.part(canvas, al.ell(m(), c, c, 8.0), STEEL, outline_w=0.8, radius=5.0)
    al.part(canvas, al.ell(m(), c, c, 3.4), DARK)
    return canvas.resize((side * ASSET_SCALE, side * ASSET_SCALE), Image.LANCZOS)


def slot():
    w, h = SLOT
    canvas = Image.new("RGBA", (w * al.S, h * al.S), (0, 0, 0, 0))

    def m():
        return al.mk(w, h)

    al.part(canvas, al.rr(m(), (1, 1, w - 1, h - 1), 3), DARK_STEEL, radius=2.5)
    al.paste(canvas, al.solid(al.rr(m(), (6, 2, w - 6, 4.2), 1), DARK))       # the cut the blade runs in
    for x in range(6, w - 8, 10):
        al.paste(canvas, al.solid(al.poly(m(), [(x, h - 2), (x + 4, 6), (x + 8, 6), (x + 4, h - 2)]), YELLOW, 0.9))
    for x in (4.5, w - 4.5):
        al.part(canvas, al.ell(m(), x, h / 2 + 1, 2.0), STEEL, outline_w=0.5)
    return canvas.resize((w * ASSET_SCALE, h * ASSET_SCALE), Image.LANCZOS)


def tile(blade_picture, slot_picture):
    """The saw as it stands in its tile, at game size."""
    canvas = Image.new("RGBA", (TILE, TILE * 2), (0, 0, 0, 0))
    b = blade_picture.resize((blade_picture.width // ASSET_SCALE, blade_picture.height // ASSET_SCALE), Image.LANCZOS)
    canvas.alpha_composite(b.crop((max(0, (b.width - TILE) // 2), 0, max(0, (b.width - TILE) // 2) + min(TILE, b.width), b.height)),
                           (max(0, (TILE - b.width) // 2), CENTRE_Y - b.height // 2))
    out = canvas.crop((0, 0, TILE, TILE))
    s = slot_picture.resize(SLOT, Image.LANCZOS)
    edge = (SLOT[0] - TILE) // 2          # (the slot is a little wider than a tile: the editor shows the middle of it)
    out.alpha_composite(s.crop((edge, 0, edge + TILE, SLOT[1])), (0, TILE - SLOT[1]))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    b, s = blade(), slot()
    b.save(os.path.join(OUT, "blade.png"))
    s.save(os.path.join(OUT, "slot.png"))
    tile(b, s).save(TILE_OUT)
    print("done")


if __name__ == "__main__":
    main()
