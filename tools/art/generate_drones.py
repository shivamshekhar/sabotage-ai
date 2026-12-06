"""Makes the searcher drones' pictures (assets/enemies/drones/<skin>/), four skins that share one behaviour (see Drone, scripts/enemies/drone/drone.gd):
saucer, quad (quadcopter), orb (orb sentry) and wing (hunter wing).

A drone is put together by the game from parts that overlap each other, so that nothing ever shows a gap, whatever way a part moves:

    body.png            the hull with its mounts, sockets and lamps switched off
    lamps_orange.png    the lamps lit, the same size as body.png and laid exactly over it (lamps_red.png: the same in red)
    eye_orange.png      the lens, slid left and right inside its socket (eye_red.png)
    barrel.png          the laser barrel, turned about its middle; its root is always hidden under the ball joint
    joint.png           the ball joint, drawn over the barrel's root and the hull's neck
    rotor_1..3.png      the quadcopter's spinning rotor, sitting on its motor shaft (flame_1..3.png: the orb's thruster flame, starting inside the nozzle)
    icon.png            the whole drone, square, for the level editor
    meta.json           where the parts, the lamps and their sizes go, in game pixels from the middle of the drone (read by DroneSkin)

Pictures are saved at ASSET_SCALE times their size in the game. A drone is 76 x 54 game pixels: as wide as an AI Bro and half its height.

Usage (from the repo root; needs numpy, pillow, opencv):
    python tools/art/generate_drones.py
"""
import json
import math
import os

from PIL import Image, ImageDraw

import art_lib as al

OUT = os.path.join(al.ROOT, "assets", "enemies", "drones")

# The size of a drone in game pixels (beacon on top to turret underneath), and how many picture pixels one game pixel is.
SIZE = (76, 54)
ASSET_SCALE = 2

# The designs are drawn on a canvas bigger than the drone, with its middle at (CX, CY); fit() maps them to SIZE.
W, H = 200, 140
CX, CY = 100, 60

# A part picture's canvas (design pixels), with the part's own middle at its middle.
PART = 64

ORANGE = (255, 158, 28)
RED = (255, 42, 48)
STEEL = (122, 132, 150)
DARK = (58, 62, 76)
WHITE = (205, 212, 224)
BLACK = (26, 28, 36)
YELLOW = (232, 180, 40)
LENS_OFF = (74, 78, 94)
FLAME = (90, 200, 255)
# METAL: the connectors (struts, arms, shafts, the barrel): light enough to be seen against a dark level, so no part ever looks as if it floated.
METAL = (108, 117, 138)

# BARREL_LENGTH: design pixels from the joint's middle to the muzzle. JOINT_RADIUS: the ball joint.
BARREL_LENGTH = 22.0
JOINT_RADIUS = 8.5


def new(w=W, h=H):
    return Image.new("RGBA", (w * al.S, h * al.S), (0, 0, 0, 0))


def m(w=W, h=H):
    return al.mk(w, h)


def part(c, mask, col, **kw):
    al.part(c, mask, col, **kw)


class Drone:
    """One design: the layers it is made of and where its moving parts go (design coordinates)."""

    def __init__(self):
        self.body = new()
        self.lamps = []              # (x, y, rx): the lamps, drawn dark on the body and lit on the lamp layers
        self.pivot = (CX, CY + 22)   # the turret's ball joint
        self.eye = (CX, CY)          # the middle of the lens' socket
        self.eye_travel = 5.0        # how far the lens slides to either side
        self.eye_radius = 6.0
        self.visor = False           # a bar instead of a round lens
        self.rotors = []
        self.flames = []

    def lamp(self, x, y, r):
        self.lamps.append((x, y, r))
        mk = al.ell(m(), x, y, r)
        part(self.body, mk, LENS_OFF, outline_w=0.9, radius=r * 0.7, spec=0.7)

    def socket(self, x, y, r, travel):
        self.eye, self.eye_radius, self.eye_travel = (x, y), r * 0.62, travel
        part(self.body, al.ell(m(), x, y, r + 3), DARK, radius=4)
        al.paste(self.body, al.solid(al.ell(m(), x, y, r + 0.8), BLACK))

    def neck(self, top, half):
        """The mount the ball joint sits in: it reaches from inside the hull to inside the joint, so there is never a gap."""
        x, y = self.pivot
        part(self.body, al.poly(m(), [(x - half, top), (x + half, top), (x + half * 0.6, y), (x - half * 0.6, y)]), METAL, radius=4)


# ---------------------------------------------------------------- the four designs
def saucer():
    d = Drone()
    x, y, c = CX, CY, d.body
    d.pivot = (x, y + 22)
    part(c, al.poly(m(), [(x - 5, y - 21), (x + 5, y - 21), (x + 3, y - 31), (x - 3, y - 31)]), METAL)
    d.lamp(x, y - 31, 5)
    part(c, al.ell(m(), x, y - 7, 25, 17), WHITE, radius=9)
    d.neck(y + 8, 15)
    part(c, al.ell(m(), x, y + 4, 48, 14), STEEL, radius=8)
    al.paste(c, al.solid(al.rr(m(), (x - 46, y + 3, x + 46, y + 5.4), 1), DARK))
    for dx in (-34, -17, 17, 34):
        d.lamp(x + dx, y + 10 - abs(dx) * 0.08, 3.0)
    d.socket(x, y - 5, 9, 6.0)
    return d


def quad():
    d = Drone()
    x, y, c = CX, CY, d.body
    d.pivot = (x, y + 21)
    for sign in (-1, 1):
        part(c, al.line(m(), (x + sign * 14, y), (x + sign * 34, y - 7), 8), METAL)
        part(c, al.line(m(), (x + sign * 15, y + 10), (x + sign * 22, y + 28), 5.0), METAL)
        part(c, al.rr(m(), (x + sign * 22 - 8, y + 26, x + sign * 22 + 8, y + 30.5), 2), METAL)
    for sign in (-1, 1):
        rx = x + sign * 34
        part(c, al.rr(m(), (rx - 3.0, y - 23, rx + 3.0, y - 14), 1), METAL)
        part(c, al.rr(m(), (rx - 5.5, y - 17, rx + 5.5, y - 2), 3), STEEL)
        d.rotors.append((rx, y - 23))
        d.lamp(rx, y + 0.5, 4.0)
    part(c, al.poly(m(), [(x - 7, y - 14), (x + 7, y - 14), (x + 4, y - 20), (x - 4, y - 20)]), DARK)
    d.neck(y + 8, 13)
    part(c, al.rr(m(), (x - 23, y - 15, x + 23, y + 14), 11), WHITE, radius=8)
    part(c, al.rr(m(), (x - 23, y + 5, x + 23, y + 14), 5), STEEL)
    d.lamp(x, y - 20, 4.8)
    d.socket(x, y - 4, 8.5, 5.0)
    return d


def orb():
    d = Drone()
    x, y, c = CX, CY, d.body
    d.pivot = (x, y + 26)
    for sign in (-1, 1):
        fx = x + sign * 38
        part(c, al.rr(m(), (min(x + sign * 16, fx), y - 5, max(x + sign * 16, fx), y + 5), 3), METAL)
        part(c, al.rr(m(), (fx - 6.5, y + 7, fx + 6.5, y + 16), 2), METAL)      # the nozzle the flame comes out of
        d.flames.append((fx, y + 14.5))
        part(c, al.rr(m(), (fx - 10, y - 11, fx + 10, y + 11), 7), STEEL, radius=6)
        al.paste(c, al.solid(al.rr(m(), (fx - 7, y - 5, fx + 7, y + 5), 3), BLACK))
        for k in (-3, 0, 3):
            al.paste(c, al.solid(al.rr(m(), (fx - 6, y + k - 0.6, fx + 6, y + k + 0.6), 0.5), STEEL))
        d.lamp(fx, y - 11, 3.8)
    d.neck(y + 14, 12)
    part(c, al.ell(m(), x, y, 24), WHITE, radius=16, bump=2.6)
    al.paste(c, al.solid(al.rr(m(), (x - 22, y + 10, x + 22, y + 12), 1), DARK))
    part(c, al.rr(m(), (x - 8, y - 28, x + 8, y - 20), 3), DARK)
    d.lamp(x, y - 28, 5.6)
    d.socket(x, y - 3, 11, 7.0)
    return d


def wing():
    d = Drone()
    x, y, c = CX, CY, d.body
    d.pivot = (x, y + 19)
    for sign in (-1, 1):
        part(c, al.poly(m(), [(x + sign * 9, y - 15), (x + sign * 16, y - 29), (x + sign * 16, y - 15)]), YELLOW)
    d.neck(y + 7, 13)
    part(c, al.poly(m(), [(x - 48, y - 10), (x - 28, y - 12), (x - 16, y - 18), (x + 16, y - 18), (x + 28, y - 12), (x + 48, y - 10),
                          (x + 32, y + 3), (x + 18, y + 14), (x - 18, y + 14), (x - 32, y + 3)]), DARK, radius=6)
    part(c, al.poly(m(), [(x - 18, y - 16), (x + 18, y - 16), (x + 26, y - 2), (x + 15, y + 11), (x - 15, y + 11), (x - 26, y - 2)]), STEEL, radius=7)
    for sign in (-1, 1):
        fx = x + sign * 33
        part(c, al.ell(m(), fx, y - 5, 12, 6), BLACK)
        al.paste(c, al.solid(al.ell(m(), fx, y - 5, 9, 3), (170, 190, 215), 0.55))
        d.lamp(x + sign * 45, y - 9, 3.6)
    d.lamp(x, y - 19, 4.2)
    al.paste(c, al.solid(al.poly(m(), [(x - 21, y - 7), (x + 21, y - 7), (x + 15, y + 4), (x - 15, y + 4)]), BLACK))
    d.eye, d.eye_travel, d.visor = (x, y - 1.5), 6.0, True
    return d


DESIGNS = {"saucer": saucer, "quad": quad, "orb": orb, "wing": wing}


# ---------------------------------------------------------------- the moving parts
def lamp_layer(d, col):
    layer = new()
    for x, y, r in d.lamps:
        mk = al.ell(m(), x, y, r)
        al.glow(layer, mk, col, radii=(1.5, 4, 9), strengths=(0.9, 0.7, 0.5))
        part(layer, mk, col, outline_w=0.9, radius=r * 0.7, ambient=0.85, spec=0.5)
        al.paste(layer, al.solid(al.ell(m(), x - r * 0.25, y - r * 0.3, r * 0.38), (255, 245, 225), 0.9))
    return layer


def eye_part(d, col):
    c = new(PART, PART)
    x = y = PART / 2
    if d.visor:
        bar = al.rr(m(PART, PART), (x - 10, y - 2.8, x + 10, y + 2.8), 2.6)
        al.glow(c, bar, col, radii=(1.5, 4, 8), strengths=(1.0, 0.8, 0.5))
        al.paste(c, al.solid(bar, col))
        al.paste(c, al.solid(al.rr(m(PART, PART), (x - 6, y - 1.4, x + 2, y + 0.6), 0.9), (255, 240, 220)))
        return c
    r = d.eye_radius
    mk = al.ell(m(PART, PART), x, y, r)
    al.glow(c, mk, col, radii=(1.5, 4, 8), strengths=(0.9, 0.7, 0.4))
    part(c, mk, col, outline_w=0.7, ambient=0.8, spec=0.6)
    al.paste(c, al.solid(al.ell(m(PART, PART), x, y, r * 0.36), (50, 8, 8) if col == RED else (70, 35, 0)))
    al.paste(c, al.solid(al.ell(m(PART, PART), x - r * 0.4, y - r * 0.45, r * 0.26), (255, 255, 255), 0.9))
    return c


def barrel_part():
    """The barrel, pointing right, with the joint's middle at the middle of the picture."""
    c = new(PART, PART)
    x = y = PART / 2

    def box(a, b, half):
        return al.poly(m(PART, PART), [(x + a, y - half), (x + b, y - half), (x + b, y + half), (x + a, y + half)])

    part(c, box(0, BARREL_LENGTH - 3, 4.6), METAL)
    part(c, box(JOINT_RADIUS - 1.5, JOINT_RADIUS + 3.0, 5.4), YELLOW)
    part(c, box(BARREL_LENGTH - 6, BARREL_LENGTH, 5.4), STEEL)
    al.paste(c, al.solid(box(BARREL_LENGTH - 1.8, BARREL_LENGTH - 0.4, 3.2), (255, 120, 110)))
    return c


def joint_part():
    c = new(PART, PART)
    x = y = PART / 2
    part(c, al.ell(m(PART, PART), x, y, JOINT_RADIUS), STEEL, radius=5)
    part(c, al.ell(m(PART, PART), x, y, 3.2), DARK)
    return c


def rotor_part(frame):
    """A spinning rotor seen from the side: a faint disc with the blades' streak in it, longer or shorter from frame to frame, over a hub."""
    c = new(PART, PART)
    x = y = PART / 2
    al.paste(c, al.solid(al.ell(m(PART, PART), x, y, 17, 3.4), (200, 215, 235), 0.35))
    al.paste(c, al.solid(al.ell(m(PART, PART), x, y, (15.5, 10.0, 5.0)[frame], 1.5), (235, 245, 255), 0.85))
    part(c, al.ell(m(PART, PART), x, y, 2.6), STEEL)
    return c


def flame_part(frame):
    """A thruster's flame, its root at the middle of the picture."""
    c = new(PART, PART)
    x = y = PART / 2
    length = (11.0, 14.0, 9.0)[frame]
    mk = al.poly(m(PART, PART), [(x - 4.5, y), (x + 4.5, y), (x + 2.0, y + length * 0.6), (x, y + length), (x - 2.0, y + length * 0.6)])
    al.glow(c, mk, FLAME, radii=(1.5, 3, 6), strengths=(0.9, 0.7, 0.45))
    al.paste(c, al.solid(mk, (170, 230, 255), 0.9))
    al.paste(c, al.solid(al.ell(m(PART, PART), x, y + length * 0.25, 2.0, length * 0.25), (245, 252, 255)))
    return c


# ---------------------------------------------------------------- fitting the design to the drone's size
def rest_pose(d):
    """The whole drone put together at rest (turret down), on the design canvas: what its size is measured on, and the icon."""
    c = new()
    s = al.S

    def at(img, x, y, angle=0.0):
        turned = img.rotate(-angle, resample=Image.BICUBIC) if angle else img
        pad = new(W + PART * 2, H + PART * 2)
        pad.alpha_composite(turned, (round((x + PART / 2) * s), round((y + PART / 2) * s)))
        c.alpha_composite(pad.crop((PART * s, PART * s, (W + PART) * s, (H + PART) * s)))

    for fx, fy in d.flames:
        at(flame_part(0), fx, fy)
    c.alpha_composite(d.body)
    for rx, ry in d.rotors:
        at(rotor_part(0), rx, ry)
    c.alpha_composite(lamp_layer(d, ORANGE))
    at(eye_part(d, ORANGE), *d.eye)
    at(barrel_part(), d.pivot[0], d.pivot[1], 90.0)
    at(joint_part(), *d.pivot)
    return c


def fit(d):
    """How the design maps to the game: (sx, sy, middle x, middle y), so that its solid shape is SIZE game pixels."""
    box = rest_pose(d).getchannel("A").point(lambda v: 255 if v > 200 else 0).getbbox()
    x0, y0, x1, y1 = [v / al.S for v in box]
    return SIZE[0] / (x1 - x0), SIZE[1] / (y1 - y0), (x0 + x1) / 2.0, (y0 + y1) / 2.0


def save(img, folder, name, size):
    img.resize((max(1, round(size[0])), max(1, round(size[1]))), Image.LANCZOS).save(os.path.join(folder, name + ".png"))


def build(skin, design):
    folder = os.path.join(OUT, skin)
    os.makedirs(folder, exist_ok=True)
    d = design()
    kx, ky, mx, my = fit(d)
    k = (kx + ky) / 2.0           # the turning and round parts keep their shape

    def game(x, y):
        return [round((x - mx) * kx, 2), round((y - my) * ky, 2)]

    # the hull and its lamps: a canvas symmetric about the drone's middle, so that the game only has to centre it
    half_w, half_h = W / 2.0, H / 2.0
    for name, layer in (("body", d.body), ("lamps_orange", lamp_layer(d, ORANGE)), ("lamps_red", lamp_layer(d, RED))):
        shifted = new()
        shifted.alpha_composite(layer.transform(layer.size, Image.AFFINE, (1, 0, (mx - half_w) * al.S, 0, 1, (my - half_h) * al.S), resample=Image.BICUBIC))
        save(shifted, folder, name, (W * kx * ASSET_SCALE, H * ky * ASSET_SCALE))
    part_size = (PART * k * ASSET_SCALE, PART * k * ASSET_SCALE)
    save(eye_part(d, ORANGE), folder, "eye_orange", part_size)
    save(eye_part(d, RED), folder, "eye_red", part_size)
    save(barrel_part(), folder, "barrel", part_size)
    save(joint_part(), folder, "joint", part_size)
    for frame in range(3):
        if d.rotors:
            save(rotor_part(frame), folder, "rotor_%d" % (frame + 1), part_size)
        if d.flames:
            save(flame_part(frame), folder, "flame_%d" % (frame + 1), part_size)

    # the editor's picture: the drone at rest in the middle of a square
    pose = rest_pose(d)
    whole = pose.resize((round(W * kx * ASSET_SCALE), round(H * ky * ASSET_SCALE)), Image.LANCZOS)
    side = round(SIZE[0] * ASSET_SCALE * 1.1)
    icon = Image.new("RGBA", (side * 3, side * 3), (0, 0, 0, 0))
    icon.alpha_composite(whole, (round(side * 1.5 - mx * kx * ASSET_SCALE), round(side * 1.5 - my * ky * ASSET_SCALE)))
    icon.crop((side, side, side * 2, side * 2)).save(os.path.join(folder, "icon.png"))

    meta = {
        "size": list(SIZE),
        "asset_scale": ASSET_SCALE,
        "pivot": game(*d.pivot),
        "barrel_length": round(BARREL_LENGTH * k, 2),
        "eye": game(*d.eye),
        "eye_travel": round(d.eye_travel * kx, 2),
        "eye_radius": round(d.eye_radius * k, 2),
        "lamps": [game(x, y) + [round(r * k, 2)] for x, y, r in d.lamps],      # (x, y, radius): where the game puts the light round each
        "rotors": [game(*r) for r in d.rotors],
        "flames": [game(*f) for f in d.flames],
    }
    with open(os.path.join(folder, "meta.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(meta, f, indent=2)
        f.write("\n")
    return d, kx, ky, mx, my


def preview(built):
    """A sheet of every skin with the turret at several angles, over a dark ground: to look for gaps. Written to tmp/."""
    angles = (90, 0, 45, 135, 180)
    zoom = 3
    cell = (130, 100)
    sheet = Image.new("RGBA", (cell[0] * len(angles) * zoom, cell[1] * len(built) * zoom), (34, 38, 60, 255))
    for row, skin in enumerate(built):
        meta = json.load(open(os.path.join(OUT, skin, "meta.json")))

        def load(name):
            img = Image.open(os.path.join(OUT, skin, name + ".png")).convert("RGBA")
            return img.resize((round(img.width * zoom / ASSET_SCALE), round(img.height * zoom / ASSET_SCALE)), Image.LANCZOS)

        for col, angle in enumerate(angles):
            origin = ((col + 0.5) * cell[0] * zoom, (row + 0.5) * cell[1] * zoom)
            red = col > 0

            def put(img, offset, turn=0.0):
                if turn:
                    img = img.rotate(-turn, resample=Image.BICUBIC)
                x = round(origin[0] + offset[0] * zoom - img.width / 2)
                y = round(origin[1] + offset[1] * zoom - img.height / 2)
                pad = Image.new("RGBA", (sheet.width + 800, sheet.height + 800), (0, 0, 0, 0))
                pad.alpha_composite(img, (x + 400, y + 400))
                sheet.alpha_composite(pad.crop((400, 400, 400 + sheet.width, 400 + sheet.height)))

            for f in meta["flames"]:
                put(load("flame_1"), f)
            put(load("body"), (0, 0))
            for r in meta["rotors"]:
                put(load("rotor_1"), r)
            put(load("lamps_red" if red else "lamps_orange"), (0, 0))
            put(load("eye_red" if red else "eye_orange"), meta["eye"])
            put(load("barrel"), meta["pivot"], angle)
            put(load("joint"), meta["pivot"])
            if col == 2:
                a = math.radians(angle)
                tip = (origin[0] + (meta["pivot"][0] + math.cos(a) * meta["barrel_length"]) * zoom,
                       origin[1] + (meta["pivot"][1] + math.sin(a) * meta["barrel_length"]) * zoom)
                ImageDraw.Draw(sheet).line([tip, (tip[0] + math.cos(a) * 90, tip[1] + math.sin(a) * 90)], fill=RED + (255,), width=6)
    sheet.save(al.preview_path("drone_parts.png"))


def main():
    for skin, design in DESIGNS.items():
        build(skin, design)
    preview(list(DESIGNS))
    print("done")


if __name__ == "__main__":
    main()
