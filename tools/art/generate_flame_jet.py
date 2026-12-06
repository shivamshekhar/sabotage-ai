"""Draws the flamethrower hose (a manifold with three outlets) and the flame its outlets shoot.

Usage (from the repo root; needs Pillow, numpy):  python tools/art/generate_flame_jet.py

HOSE    assets/common/tiles/data_center/hazards/flame_hose.png : a one-tile manifold bolted to the floor, its three outlets pointing up (the game turns it for a ceiling or a wall).
FLAME   assets/common/flame_jet/flame_jet_<1..8>.png : the flame of all three outlets, 70 x 320 px, its root at the bottom (the outlets are at HOSE_NOZZLE_Y in the tile; see FlameJet).
        Each jet is a burner's flame: a small dark gap at the outlet, a thin blue-white cone, then a hot white core, off-yellow, orange and red towards the tip, with a bright inner cone inside
        an orange-red envelope and a glowing ring at the outlet. The eight frames loop without a join, and bands of heat travel up each jet from one frame to the next, so it looks like a jet
        that is being shot out and not a flame that stands still.
SPLASH assets/common/flame_jet/flame_splash_<1..8>.png : where a jet meets a wall, a ledge or a ceiling the flame rolls along the surface: 90 x 44 px, the surface at the top edge and the
        jet's end in the middle of it. The same colours and the same eight-frame loop as the jets.
Also tmp/art_previews/flame_jet.png (the hose with its flame, and the frames, for looking at only).
"""
import math
import os
import random

import cv2
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import art_lib

SS = 4
T = 70
FRAME_W, FRAME_H = 70, 320
FRAMES = 8
JET_X = [16.0, 35.0, 54.0]          # where the three outlets are across the tile (keep in step with FlameJet.JET_X)
HOSE_BAR_BOTTOM = 50                # the lowest row of the hose in the tile before it is lowered onto the floor
HOSE_NOZZLE_Y = 46.0                # where the outlets end in the tile (keep in step with FlameJet.NOZZLE_Y)
OUT_TILE = os.path.join(art_lib.ROOT, "assets", "common", "tiles", "data_center", "hazards")
OUT_FLAME = os.path.join(art_lib.ROOT, "assets", "common", "flame_jet")

EDGE = (11, 14, 22)
STEEL_TOP = (62, 76, 108)
STEEL_MID = (46, 57, 82)
STEEL_BOT = (26, 33, 50)
STEEL_LIP = (132, 154, 198)
RIVET = (98, 116, 152)
HAZARD = (255, 206, 60)

# The flame's layers, outermost first: the lava ball's colours.
LAYERS = [((214, 50, 22), 1.0), ((240, 92, 24), 0.84), ((255, 150, 34), 0.66), ((255, 210, 80), 0.46), ((255, 244, 170), 0.28)]
EMBER_COLORS = [(232, 52, 28), (255, 96, 30), (255, 150, 40)]


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


# ---------------------------------------------------------------------------------------------------------------- the hose
def new(w=T, h=T):
    return Image.new("L", (w * SS, h * SS), 0)


def poly(m, pts):
    ImageDraw.Draw(m).polygon([(x * SS, y * SS) for x, y in pts], fill=255)


def rect(m, x0, y0, x1, y1):
    ImageDraw.Draw(m).rectangle([round(x0 * SS), round(y0 * SS), round(x1 * SS) - 1, round(y1 * SS) - 1], fill=255)


def rrect(m, x0, y0, x1, y1, r):
    ImageDraw.Draw(m).rounded_rectangle([round(x0 * SS), round(y0 * SS), round(x1 * SS) - 1, round(y1 * SS) - 1], radius=r * SS, fill=255)


def grad(y0, y1, stops):
    im = Image.new("RGBA", (T * SS, T * SS))
    d = ImageDraw.Draw(im)
    for y in range(T * SS):
        t = min(1.0, max(0.0, (y / SS - y0) / max(1e-6, y1 - y0)))
        for i in range(len(stops) - 1):
            if t <= stops[i + 1][0]:
                u = (t - stops[i][0]) / max(1e-6, stops[i + 1][0] - stops[i][0])
                d.line([(0, y), (T * SS, y)], fill=lerp(stops[i][1], stops[i + 1][1], u) + (255,))
                break
    return im


def steel(y0, y1):
    return grad(y0, y1, [(0, STEEL_LIP), (0.18, STEEL_TOP), (0.7, STEEL_MID), (1, STEEL_BOT)])


def put(img, mask, fill):
    """Paint `mask` with `fill` (a picture) and give it a dark edge."""
    k = int(1.3 * SS) * 2 + 1
    edge = ImageChops.subtract(mask.filter(ImageFilter.MaxFilter(k)), mask)
    img.alpha_composite(Image.composite(Image.new("RGBA", mask.size, EDGE + (255,)), Image.new("RGBA", mask.size, (0, 0, 0, 0)), edge))
    img.alpha_composite(Image.composite(fill, Image.new("RGBA", mask.size, (0, 0, 0, 0)), mask))


def rivet(img, cx, cy):
    d = ImageDraw.Draw(img)
    d.ellipse([(cx - 1.9) * SS, (cy - 1.9) * SS, (cx + 1.9) * SS, (cy + 1.9) * SS], fill=EDGE + (255,))
    d.ellipse([(cx - 1.2) * SS, (cy - 1.2) * SS, (cx + 1.2) * SS, (cy + 1.2) * SS], fill=RIVET + (255,))


def hose():
    """The manifold: a bar with hazard stripes and three outlets. Drawn hanging from a ceiling, then turned over for the floor and lowered so that the bar sits on it."""
    img = Image.new("RGBA", (T * SS, T * SS), (0, 0, 0, 0))
    bar = new()
    rrect(bar, 6, 20, 64, 32, 3)
    put(img, bar, steel(20, 32))
    band = new()
    for x in range(-20, 100, 10):
        poly(band, [(x, 32), (x + 5, 32), (x + 5 + 8, 24), (x + 8, 24)])
    band = ImageChops.multiply(band, bar)
    img.alpha_composite(Image.composite(Image.new("RGBA", bar.size, HAZARD + (255,)), Image.new("RGBA", bar.size, (0, 0, 0, 0)), band))
    for x in JET_X:
        outlet = new()
        poly(outlet, [(x - 4, 31), (x + 4, 31), (x + 5.5, 43), (x - 5.5, 43)])
        put(img, outlet, steel(31, 43))
        hole = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(hole).ellipse([(x - 3.6) * SS, 40.6 * SS, (x + 3.6) * SS, 44.2 * SS], fill=(22, 10, 6, 255))
        img.alpha_composite(hole)
    rivet(img, 11, 26)
    rivet(img, 59, 26)
    out = img.resize((T, T), Image.LANCZOS).transpose(Image.FLIP_TOP_BOTTOM)
    lowered = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    lowered.paste(out.crop((0, 0, T, HOSE_BAR_BOTTOM)), (0, T - HOSE_BAR_BOTTOM))          # (the bar is the lowest part now: it stands on the bottom edge of the tile)
    return lowered


# ---------------------------------------------------------------------------------------------------------------- the flame
SCALE = 3                                   # the flame is drawn this many times bigger and shrunk, for smooth edges
GAP_SHARE = 0.017                           # how much of the flame's length (a share) is the dark gap of unburnt gas at the outlet
# STOPS: the colour of the flame from the outlet outwards (s from 0 to 1): blue, blue-white, white, off-yellow, orange, red, dark red.
STOPS = [(0.00, (100, 160, 255)), (0.09, (190, 225, 255)), (0.19, (255, 255, 240)), (0.34, (255, 240, 160)), (0.55, (255, 176, 56)), (0.78, (226, 74, 26)), (1.00, (120, 26, 16))]

# What the two layers of a jet look like: the outer envelope (orange to red, wide) and the inner cone (blue-white root, white, yellow). "length" in px, "w0" / "w1": half-width at the
# outlet and at its widest, "s0" / "hot" / "edge_heat": the colour along the length and towards the edges, "blur" in px, "rough": how ragged the edge is, "sway": how far it wanders.
OUTER = dict(length=300.0, w0=3.6, w1=11.0, wexp=0.5, taper=0.9, edge=0.3, s0=0.36, hot=0.6, edge_heat=0.3, blur=1.5, rough=0.25, sway=6.0, blue_len=0.0, gap=0.0, rise=0.02)
INNER = dict(length=208.0, w0=2.8, w1=6.8, wexp=0.5, taper=0.9, edge=0.3, s0=0.0, hot=0.6, edge_heat=0.45, blur=1.2, rough=0.2, sway=4.5, blue_len=0.075, gap=GAP_SHARE, rise=0.03)
FLICKER = 0.08                              # how much each jet's length changes over a loop (a share)
PULSE = 0.12                                # how much the colour pulses as bands of heat travel up the jet
PULSE_WAVES = 26.0                          # how many radians of the pulse there are along the jet (more: more bands, closer together)
PULSE_LOOPS = 3                             # how many bands pass a point in one loop of the eight frames (a whole number, so the loop has no join)


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(s):
    s = np.clip(s, 0, 1)
    out = np.zeros(s.shape + (3,), np.float32)
    for i in range(len(STOPS) - 1):
        a, ca = STOPS[i]
        b, cb = STOPS[i + 1]
        sel = (s >= a) & (s <= b)
        u = ((s - a) / (b - a))[..., None]
        out = np.where(sel[..., None], np.array(ca, np.float32) * (1 - u) + np.array(cb, np.float32) * u, out)
    return out


def jet_layer(style, cx, w, j, phases, h, wd):
    """One layer of one jet at time `w` (0 to 1 over the loop): its colour and its opacity, as arrays. Every motion is a whole number of turns over the loop, so frame 8 leads into frame 1."""
    ys, xs = np.mgrid[0:h, 0:wd].astype(np.float32)
    ys /= SCALE
    xs /= SCALE
    tau = 2.0 * math.pi
    length = style["length"] * (1.0 + FLICKER * math.sin(tau * 2 * w + phases[0]))
    t = (FRAME_H - 1.0 - ys) / length                              # 0 at the outlet, 1 at the tip
    live = (t > 0) & (t < 1)
    tc = np.clip(t, 0, 1)
    axis = cx + style["sway"] * t * (np.sin(t * 6.0 + phases[1] - tau * 2 * w) + 0.5 * np.sin(t * 13.0 + phases[2] - tau * 3 * w))
    width = style["w0"] + (style["w1"] - style["w0"]) * np.sin(tc ** style["wexp"] * math.pi)
    width = np.maximum(width * (1.0 - tc ** style["taper"]), 0.01)
    rough = 1.0 + style["rough"] * (np.sin(t * 29 + phases[3] - tau * 4 * w) * 0.5 + np.sin(t * 53 + phases[4] - tau * 5 * w) * 0.35)
    r = np.abs(xs - axis) / (width * rough)
    alpha = (1.0 - smooth(r, style["edge"], 1.0)) * live
    alpha *= smooth(t, style["gap"], style["gap"] + style["rise"]) if style["gap"] > 0 else smooth(t, 0.0, style["rise"])
    pulse = np.sin(t * PULSE_WAVES - tau * PULSE_LOOPS * w + phases[5])      # bands of heat that move up the jet
    alpha = np.clip(alpha * (0.88 + 0.12 * pulse) * 1.3, 0, 1)
    s = style["s0"] + style["hot"] * tc + style["edge_heat"] * np.clip(r, 0, 1) ** 1.4 - PULSE * pulse
    s = np.where(t < style["gap"] + style["blue_len"], np.minimum(s, 0.02 + 0.45 * np.clip(r, 0, 1)), s)
    return ramp(s), alpha


def premultiplied_blur(rgb, alpha, blur):
    arr = np.dstack([rgb * alpha[..., None], alpha * 255.0]).astype(np.float32)
    arr = cv2.GaussianBlur(arr, (0, 0), blur * SCALE)
    a = arr[..., 3:4] / 255.0
    arr[..., :3] = np.where(a > 1e-3, arr[..., :3] / np.maximum(a, 1e-3), 0)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def flame_frame(frame):
    w = frame / FRAMES
    h, wd = FRAME_H * SCALE, FRAME_W * SCALE
    layers = []
    for style, seed in ((OUTER, 0), (INNER, 3)):
        rgb_acc = np.zeros((h, wd, 3), np.float32)
        a_acc = np.zeros((h, wd), np.float32)
        for j, cx in enumerate(JET_X):
            rng = random.Random(40 + 11 * j + seed)                   # (the same for every frame: a jet keeps its own character through the loop)
            phases = [rng.uniform(0, 2 * math.pi) for _ in range(6)]
            rgb, a = jet_layer(style, cx, w + (0.0 if seed == 0 else 0.37), j, phases, h, wd)
            over = a > a_acc
            rgb_acc = np.where(over[..., None], rgb, rgb_acc)
            a_acc = np.maximum(a_acc, a)
        layers.append(premultiplied_blur(rgb_acc, a_acc, style["blur"]))
    out = Image.alpha_composite(layers[0], layers[1])
    d = ImageDraw.Draw(out)
    for cx in JET_X:                                             # the small bright ring where a jet leaves its outlet
        d.ellipse([(cx - 5) * SCALE, (FRAME_H - 2.4) * SCALE, (cx + 5) * SCALE, (FRAME_H + 0.6) * SCALE], fill=(235, 245, 255, 235))
    glow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for cx in JET_X:                                             # a warm glow round every jet
        gd.ellipse([(cx - 10) * SCALE, (FRAME_H - 300) * SCALE, (cx + 10) * SCALE, (FRAME_H + 1) * SCALE], fill=(255, 130, 40, 28))
    glow = Image.fromarray(cv2.GaussianBlur(np.asarray(glow, np.float32), (0, 0), 6 * SCALE).astype(np.uint8), "RGBA")
    return Image.alpha_composite(glow, out).resize((FRAME_W, FRAME_H), Image.LANCZOS)


SPLASH_W, SPLASH_H = 90, 44
SPLASH_REACH = 40.0          # how far (px) the flame rolls out either side of where a jet lands
SPLASH_THICK = 15.0          # how thick (px) it is where the jet lands


def splash_frame(frame):
    """The flame of a jet that meets a surface: it spreads out either way along the surface (the top edge of the picture) and curls away from it at the ends, white-yellow where the jet lands,
    then orange and red towards the ends. It flickers with the loop like the jets do."""
    w = frame / FRAMES
    tau = 2.0 * math.pi
    h, wd = SPLASH_H * SCALE, SPLASH_W * SCALE
    ys, xs = np.mgrid[0:h, 0:wd].astype(np.float32)
    ys /= SCALE
    xs /= SCALE
    u = np.abs(xs - SPLASH_W / 2.0) / SPLASH_REACH                       # 0 where the jet lands, 1 at the end of the lick
    reach = 1.0 + 0.12 * math.sin(tau * 2 * w)
    uu = u / reach
    live = uu < 1.0
    bend = 2.0 + 15.0 * np.clip(uu, 0, 1) ** 2                           # the middle of the lick curls away from the surface towards its end
    thick = SPLASH_THICK * (1.0 - np.clip(uu, 0, 1) ** 1.2) + 1.5
    wave = 1.0 + 0.22 * np.sin(uu * 11.0 - tau * 3 * w + (xs > SPLASH_W / 2.0) * 1.7)
    r = np.abs(ys - bend) / (thick * wave)
    alpha = (1.0 - smooth(r, 0.35, 1.0)) * live * smooth(ys, -0.5, 1.5)    # (cut off flat at the surface)
    alpha = np.clip(alpha * 1.3, 0, 1)
    s = 0.2 + 0.58 * np.clip(uu, 0, 1) + 0.26 * np.clip(r, 0, 1) ** 1.4 - 0.08 * np.sin(uu * 9.0 - tau * 3 * w)
    rgb = ramp(s)
    img = premultiplied_blur(rgb, alpha, 1.1)
    return img.resize((SPLASH_W, SPLASH_H), Image.LANCZOS)


def main():
    os.makedirs(OUT_TILE, exist_ok=True)
    os.makedirs(OUT_FLAME, exist_ok=True)
    tile = hose()
    tile.save(os.path.join(OUT_TILE, "flame_hose.png"))
    frames = [flame_frame(i) for i in range(FRAMES)]
    for i, fr in enumerate(frames):
        fr.save(os.path.join(OUT_FLAME, "flame_jet_%d.png" % (i + 1)))
    for i in range(FRAMES):
        splash_frame(i).save(os.path.join(OUT_FLAME, "flame_splash_%d.png" % (i + 1)))
    sheet = Image.new("RGBA", (T + FRAMES * (FRAME_W + 6) + 24, FRAME_H + 80), (20, 22, 34, 255))
    scene = Image.new("RGBA", (T, FRAME_H + 70), (20, 22, 34, 255))
    scene.alpha_composite(frames[1], (0, int(FRAME_H + 70 - T + HOSE_NOZZLE_Y - FRAME_H)))
    scene.alpha_composite(tile, (0, FRAME_H))
    sheet.alpha_composite(scene, (6, 6))
    for i, fr in enumerate(frames):
        sheet.alpha_composite(fr, (T + 18 + i * (FRAME_W + 6), 6 + 70))
    sheet = sheet.resize((sheet.width * 2, sheet.height * 2), Image.LANCZOS)
    sheet.save(art_lib.preview_path("flame_jet.png"))
    print("done")


if __name__ == "__main__":
    main()
