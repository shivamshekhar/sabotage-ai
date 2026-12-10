"""The drawing toolkit that the background generators share (generate_foundry_background.py, generate_cooling_background.py, generate_reactor_background.py, ...): a canvas drawn at twice its
size and smoothed down, shaded steel parts with a dark edge and a lit lip, rivets, soft glows, blurs that wrap sideways (so a layer still tiles), and the writer of the moving props
(BackgroundProp, scripts/level/background_prop.gd) that stand on a background.

Every background layer is W x H px, one storey of a hall that tiles on X and Y (scripts/level/background.gd has the same W and H, as TILE_W and TILE_H). A level's background comes in VARIANTS
pictures per layer that the game lays one after the other, so a hall does not repeat every 1280 px.

Colours: a generator calls use_palette(...) with the colours of its hall; the helpers here read them. The game tints the layers cool and dim (the TINTS of background.gd), so the colours are drawn
brighter and warmer than they end up.
"""
import json
import math
import os
import re

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import art_lib

W, H = 1280, 700
SS = 2                      # a picture is drawn at SS times its size and smoothed down
FAR_FLOOR = 520             # where the floor top sits in the far layer's picture (y); it is higher up than the mid one: further floors rise to the horizon
MID_FLOOR = 600
VARIANTS = 3                # how many pictures of each layer are made (the game's LevelBackground.MAX_VARIANTS at most)
BLUR_FAR = 1.8              # depth of field: blur radius (px) per layer. The further the layer, the blurrier, so the gameplay in front stays crisp
BLUR_MID = 1.6
BLUR_LEDS = 2.2
BLUR_NEAR = 1.0
PROP_BLUR = {"far": BLUR_FAR, "mid": BLUR_MID, "cables": BLUR_NEAR}     # the blur of a moving prop is that of the layer it is part of

# The colours of the hall being drawn (see use_palette()). Names: the dark outline of everything, steel highlight / body / shade, a deep dark, and the lit and shaded parts of a brick-like surface.
EDGE = (14, 12, 16)
STEEL_HI = (176, 150, 134)
STEEL = (122, 100, 92)
STEEL_LO = (74, 60, 58)
DARK = (34, 28, 30)


def use_palette(edge, steel_hi, steel, steel_lo, dark):
    """Set the colours of the hall the generator draws (an (r, g, b) each)."""
    global EDGE, STEEL_HI, STEEL, STEEL_LO, DARK
    EDGE, STEEL_HI, STEEL, STEEL_LO, DARK = edge, steel_hi, steel, steel_lo, dark


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def picture_name(layer, variant):
    """The file name of a layer's picture number `variant` (0 is the plain name; see LevelBackground.image_name())."""
    return "%s.png" % layer if variant == 0 else "%s_%d.png" % (layer, variant + 1)


class Canvas:
    """A picture drawn at SS times its size. `size` is its size in px (the whole tile by default)."""

    def __init__(self, bg=(0, 0, 0, 0), size=(W, H)):
        self.size = size
        self.im = Image.new("RGBA", (size[0] * SS, size[1] * SS), bg)
        self.d = ImageDraw.Draw(self.im)

    def box(self, x0, y0, x1, y1, fill, outline=None, r=0):
        b = [x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1]
        if r:
            self.d.rounded_rectangle(b, radius=r * SS, fill=fill, outline=outline, width=SS if outline else 0)
        else:
            self.d.rectangle(b, fill=fill, outline=outline, width=SS if outline else 0)

    def poly(self, pts, fill, outline=None):
        self.d.polygon([(x * SS, y * SS) for x, y in pts], fill=fill, outline=outline)

    def line(self, pts, fill, width=1.0):
        self.d.line([(x * SS, y * SS) for x, y in pts], fill=fill, width=max(1, int(width * SS)), joint="curve")

    def disc(self, cx, cy, r, fill, outline=None):
        self.d.ellipse([(cx - r) * SS, (cy - r) * SS, (cx + r) * SS, (cy + r) * SS], fill=fill, outline=outline, width=SS if outline else 0)

    def oval(self, cx, cy, rx, ry, fill):
        self.d.ellipse([(cx - rx) * SS, (cy - ry) * SS, (cx + rx) * SS, (cy + ry) * SS], fill=fill)

    def vgrad(self, x0, y0, x1, y1, top, bottom, mask=None):
        """A vertical gradient in the rectangle (clipped to `mask`, a PIL "L" image of the whole canvas, if given)."""
        strip = Image.new("RGBA", (max(1, round((x1 - x0) * SS)), max(1, round((y1 - y0) * SS))))
        sd = ImageDraw.Draw(strip)
        for y in range(strip.height):
            sd.line([(0, y), (strip.width, y)], fill=lerp(top, bottom, y / max(1, strip.height - 1)) + (255,))
        layer = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        layer.paste(strip, (round(x0 * SS), round(y0 * SS)))
        if mask is not None:
            layer.putalpha(ImageChops.multiply(layer.getchannel("A"), mask))
        self.im.alpha_composite(layer)

    def hgrad(self, x0, y0, x1, y1, left, right, mask=None):
        """The same, left to right (a cylinder lit from the left: pipes, tanks, columns)."""
        strip = Image.new("RGBA", (max(1, round((x1 - x0) * SS)), max(1, round((y1 - y0) * SS))))
        sd = ImageDraw.Draw(strip)
        for x in range(strip.width):
            sd.line([(x, 0), (x, strip.height)], fill=lerp(left, right, x / max(1, strip.width - 1)) + (255,))
        layer = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        layer.paste(strip, (round(x0 * SS), round(y0 * SS)))
        if mask is not None:
            layer.putalpha(ImageChops.multiply(layer.getchannel("A"), mask))
        self.im.alpha_composite(layer)

    def mask(self):
        return Image.new("L", self.im.size, 0)

    def done(self):
        return self.im.resize(self.size, Image.LANCZOS)


def shape_mask(canvas, painter):
    """A mask of the shape `painter` (a function of an ImageDraw, in the canvas's SS-times pixels) draws."""
    m = canvas.mask()
    painter(ImageDraw.Draw(m))
    return m


def solid_part(c, x0, y0, x1, y1, top=None, bottom=None, r=0):
    """A steel block with a dark edge and a lit top-left lip."""
    top = top or STEEL
    bottom = bottom or STEEL_LO
    c.box(x0 - 1, y0 - 1, x1 + 1, y1 + 1, EDGE, r=r)
    m = shape_mask(c, lambda d: d.rounded_rectangle([x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1], radius=r * SS, fill=255))
    c.vgrad(x0, y0, x1, y1, top, bottom, m)
    c.box(x0, y0, x1, y0 + 2, STEEL_HI, r=0)


def cylinder(c, x0, y0, x1, y1, light, mid, shade, vertical=True):
    """A round body (a pipe, a tank, a column) lit from the left (or from above): bright stripe, body, a dark side, and a dark outline."""
    c.box(x0 - 1, y0 - 1, x1 + 1, y1 + 1, EDGE)
    m = shape_mask(c, lambda d: d.rectangle([x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1], fill=255))
    third = (x1 - x0) / 3.0 if vertical else (y1 - y0) / 3.0
    if vertical:
        c.hgrad(x0, y0, x0 + third, y1, mid, light, m)
        c.hgrad(x0 + third, y0, x1, y1, light, shade, m)
    else:
        c.vgrad(x0, y0, x1, y0 + third, mid, light, m)
        c.vgrad(x0, y0 + third, x1, y1, light, shade, m)


# ---- parts every hall has: pipes, flanges, valves, gauges, ladders, hazard bands (they read the palette)
def flange(c, x, y, w=26, h=10):
    """A bolted pipe flange (a plate across a pipe)."""
    c.box(x - 1, y - 1, x + w + 1, y + h + 1, EDGE, r=1)
    c.box(x, y, x + w, y + h, STEEL)
    c.box(x, y, x + w, y + 2, STEEL_HI)
    for bx in (x + 4, x + w - 5):
        c.disc(bx, y + h / 2, 1.6, EDGE)


def vpipe(c, x, y0, y1, d, color=None):
    """A vertical pipe of diameter d, lit from the left."""
    lit = lerp(color or STEEL, (255, 255, 255), 0.35)
    cylinder(c, x - d / 2, y0, x + d / 2, y1, lit, color or STEEL, lerp(color or STEEL, EDGE, 0.55))


def hpipe(c, x0, x1, y, d, color=None):
    lit = lerp(color or STEEL, (255, 255, 255), 0.35)
    cylinder(c, x0, y - d / 2, x1, y + d / 2, lit, color or STEEL, lerp(color or STEEL, EDGE, 0.55), vertical=False)


def valve(c, cx, cy, color=(232, 78, 66)):
    """A hand wheel on a stem: the red valve the operators turn."""
    c.box(cx - 3, cy, cx + 3, cy + 22, EDGE)
    c.box(cx - 2, cy, cx + 2, cy + 22, STEEL_HI)
    c.disc(cx, cy, 13, EDGE)
    c.disc(cx, cy, 11, color)
    c.disc(cx, cy, 7, lerp(color, EDGE, 0.55))
    for a in range(0, 360, 60):
        c.line([(cx, cy), (cx + 10 * math.cos(math.radians(a)), cy + 10 * math.sin(math.radians(a)))], lerp(color, (255, 255, 255), 0.4), 1.5)
    c.disc(cx, cy, 2.5, EDGE)


def gauge(c, cx, cy, r=15, danger=(232, 78, 66)):
    """A round pressure gauge: a pale face with ticks and a red zone. The needle is a prop (it swings)."""
    c.disc(cx, cy, r + 3, EDGE)
    c.disc(cx, cy, r + 1, STEEL_HI)
    c.disc(cx, cy, r - 1, (226, 238, 240))
    for a in range(-210, 31, 30):
        c.line([(cx + (r - 2) * math.cos(math.radians(a)), cy + (r - 2) * math.sin(math.radians(a))), (cx + (r - 6) * math.cos(math.radians(a)), cy + (r - 6) * math.sin(math.radians(a)))], (40, 50, 60), 1.2)
    for a in range(-20, 31, 10):
        c.line([(cx + (r - 3) * math.cos(math.radians(a)), cy + (r - 3) * math.sin(math.radians(a))), (cx + (r - 5) * math.cos(math.radians(a)), cy + (r - 5) * math.sin(math.radians(a)))], danger, 1.6)
    c.disc(cx, cy, 2, EDGE)


def ladder(c, x, y0, y1):
    c.box(x, y0, x + 3, y1, EDGE)
    c.box(x + 14, y0, x + 17, y1, EDGE)
    c.box(x + 1, y0, x + 2, y1, STEEL_HI)
    c.box(x + 15, y0, x + 16, y1, STEEL_HI)
    for y in range(int(y0) + 8, int(y1) - 4, 14):
        c.box(x + 3, y, x + 14, y + 3, STEEL)
        c.box(x + 3, y, x + 14, y + 1, STEEL_HI)


def hazard_band(c, x0, x1, y, h=10):
    c.box(x0, y, x1, y + h, EDGE)
    for x in range(int(x0), int(x1), 16):
        c.poly([(x, y + h), (x + 8, y + h), (x + 16, y), (x + 8, y)], (255, 206, 60))


def rivets(c, x0, x1, y, step=14, color=(190, 170, 150)):
    x = x0
    while x <= x1:
        c.disc(x, y, 1.5, EDGE)
        c.disc(x, y, 1.0, color)
        x += step


def wrap_blur(im, radius):
    """A blur that wraps on X (the layer still tiles) and does not leave dark fringes round transparent parts."""
    if radius <= 0:
        return im
    w = im.size[0]
    arr = np.asarray(im.convert("RGBA"), np.float32)
    arr[..., :3] *= arr[..., 3:4] / 255.0
    tiled = np.concatenate([arr, arr, arr], axis=1)
    pre = Image.fromarray(tiled.astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(radius))
    out = np.asarray(pre, np.float32)[:, w:2 * w]
    a = out[..., 3:4]
    rgb = np.where(a > 0, out[..., :3] * 255.0 / np.maximum(a, 1.0), 0)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a]).astype(np.uint8), "RGBA")


def blur(im, radius):
    """The same blur without the wrapping (a prop is a picture of its own, not a tile): a margin of transparent pixels keeps its edges from being cut."""
    margin = int(radius * 3) + 1
    padded = Image.new("RGBA", (im.width + 2 * margin, im.height + 2 * margin), (0, 0, 0, 0))
    padded.paste(im, (margin, margin))
    arr = np.asarray(padded, np.float32)
    arr[..., :3] *= arr[..., 3:4] / 255.0
    pre = Image.fromarray(arr.astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(radius))
    out = np.asarray(pre, np.float32)
    a = out[..., 3:4]
    rgb = np.where(a > 0, out[..., :3] * 255.0 / np.maximum(a, 1.0), 0)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a]).astype(np.uint8), "RGBA")


def glow_at(c, x, y, rx, ry, color, strength=1.0, hot=None):
    """A soft glow (and a hot core) for the LED layers and the props."""
    for sx, sy, a in ((1.0, 1.0, 0.22), (0.62, 0.62, 0.38), (0.32, 0.32, 0.7)):
        layer = Image.new("RGBA", c.im.size, (0, 0, 0, 0))
        ImageDraw.Draw(layer).ellipse([(x - rx * sx) * SS, (y - ry * sy) * SS, (x + rx * sx) * SS, (y + ry * sy) * SS], fill=tuple(color) + (int(255 * a * strength),))
        c.im.alpha_composite(layer.filter(ImageFilter.GaussianBlur(max(2, rx * sx * 0.35) * SS)))
    if hot:
        c.oval(x, y, rx * 0.22, ry * 0.22, tuple(hot) + (255,))


def slab(c, floor_y, top=(70, 58, 56), bottom=(22, 18, 20), lip=(150, 124, 110), light=(255, 168, 60), rail=(40, 32, 34), bottom_y=H):
    """The floor slab seen edge-on, with a row of lights along it (like every hall has)."""
    c.vgrad(0, floor_y, W, bottom_y, top, bottom)
    c.box(0, floor_y, W, floor_y + 3, lip)
    c.box(0, floor_y + 3, W, floor_y + 5, EDGE)
    for x in range(40, W, 80):
        c.box(x, floor_y + 12, x + 12, floor_y + 18, light)
        c.box(x - 18, floor_y + 34, x + 30, floor_y + 38, rail)


class PropSheet:
    """The moving props of one hall (written to assets/levels/<id>/background/props/): add() draws and saves one picture and records its entry, save() writes props.json.

    The picture is blurred as much as the layer it belongs to (PROP_BLUR), so a prop is as soft as what is round it. See BackgroundProp (scripts/level/background_prop.gd) for the kinds of motion and
    their values: `values` is what that kind takes, `at` where the middle of the picture is on the layer's picture number `variant`."""

    def __init__(self, out_dir):
        self.dir = os.path.join(out_dir, "props")
        self.entries = []
        self._saved = {}                        # the bytes of each picture saved -> its name: identical pictures (the same fan in every picture of a hall) are saved once
        os.makedirs(self.dir, exist_ok=True)
        for f in os.listdir(self.dir):          # (a regenerated hall starts from nothing: a prop that is no longer drawn must not stay)
            os.remove(os.path.join(self.dir, f))

    def add(self, name, layer, variant, at, kind, picture=None, blur_radius=None, additive=False, **values):
        """Record a prop. `picture` is a Canvas (drawn at its SS size) or a ready PIL image; None for a prop made of particles."""
        entry = {"name": name, "layer": layer, "variant": variant, "at": [round(at[0], 1), round(at[1], 1)], "kind": kind}
        if additive:
            entry["additive"] = True
        entry.update(values)
        if picture is not None:
            entry["picture"] = self.save_picture(name, picture, layer, additive, blur_radius)
        self.entries.append(entry)
        return entry

    def save_picture(self, name, picture, layer="mid", additive=False, blur_radius=None):
        """Draw, blur and save a picture under `name` (once: an identical picture that is already saved is used instead) and return the name it is saved under. For the pictures that the parts of a
        `linkage` prop are made of (they are not props themselves)."""
        im = picture.done() if isinstance(picture, Canvas) else picture
        radius = PROP_BLUR[layer] if blur_radius is None else blur_radius
        blurred = blur(im, radius * (0.6 if additive else 1.0))      # (a glow is already soft)
        key = blurred.tobytes() + str(blurred.size).encode()
        if key not in self._saved:
            self._saved[key] = name
            blurred.save(os.path.join(self.dir, name + ".png"))
        return self._saved[key]

    def save(self):
        with open(os.path.join(self.dir, "props.json"), "w", encoding="utf-8", newline=chr(10)) as f:
            json.dump({"doc": "The moving things of this background (BackgroundProp). Written by the generator of the hall: do not edit by hand.", "props": self.entries}, f, indent=1)
            f.write(chr(10))


def frame_strip(frames):
    """Pictures of the same size side by side in one image (a frames prop: BackgroundProp's hframes)."""
    strip = Image.new("RGBA", (frames[0].width * len(frames), frames[0].height), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        strip.paste(f, (i * f.width, 0))
    return strip


def soft_puff(size=96):
    """A soft round puff of light: what the particles of a rise prop (steam, bubbles, embers, motes) are made of; tinted by the prop."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    r = np.hypot(xx - size / 2 + 0.5, yy - size / 2 + 0.5) / (size / 2)
    a = np.clip(1.0 - r, 0, 1) ** 1.8
    rgba = np.dstack([np.full_like(a, 255), np.full_like(a, 255), np.full_like(a, 255), a * 255]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def glow_picture(size=150, color=(255, 255, 255)):
    """A round soft glow, brightest in the middle: the pulse of a core or a lamp."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    r = np.hypot(xx - size / 2 + 0.5, yy - size / 2 + 0.5) / (size / 2)
    a = np.clip(1.0 - r, 0, 1) ** 1.6
    rgba = np.dstack([np.full_like(a, color[0]), np.full_like(a, color[1]), np.full_like(a, color[2]), a * 230]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def beam_picture(length=150, spread=26, color=(255, 176, 60)):
    """The beam of a searchlight or beacon, going right from the middle of the picture's left edge (the lamp): a soft cone that widens and fades with distance, brightest in the middle of it. It is
    swung round the lamp by a `sweep` prop and drawn as light (a lamp's own glow is a separate pulse prop)."""
    height = spread * 2 + 2
    yy, xx = np.mgrid[0:height, 0:length].astype(np.float32)
    dist = xx / length
    half = 3.0 + dist * spread                       # the cone's half width at this distance
    across = np.clip(1.0 - np.abs(yy - height / 2.0) / half, 0, 1)
    a = (across ** 0.7) * (np.clip(1.0 - dist, 0, 1) ** 0.8) * (0.45 + 0.55 * np.clip(1.0 - dist * 1.4, 0, 1)) * 215
    rgba = np.dstack([np.full_like(a, color[0]), np.full_like(a, color[1]), np.full_like(a, color[2]), a]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


# TINTS: the colours the game multiplies each layer with (the TINTS of scripts/level/background.gd), for the previews.
TINTS = {"far": (0.50, 0.56, 0.74), "mid_base": (0.40, 0.45, 0.62), "mid_leds_a": (0.52, 0.58, 0.78), "mid_leds_b": (0.52, 0.58, 0.78), "cables": (0.46, 0.50, 0.64)}


def preview(layers, sheet, file_name):
    """The layers of each variant stacked and tinted the way scripts/level/background.gd does it, side by side, with the first picture of each prop where it stands. For looking at only
    (written to tmp/art_previews/<file_name>); `layers` is a list (a variant each) of {layer name: picture}, `sheet` the PropSheet (or None)."""
    out = Image.new("RGB", (W * len(layers), H))
    for v, per_variant in enumerate(layers):
        stack = Image.new("RGBA", (W, H), (0, 0, 0, 255))
        for name in ("far", "mid_base", "mid_leds_a", "mid_leds_b", "cables"):
            a = np.asarray(per_variant[name].convert("RGBA"), np.float32)
            a[..., :3] *= np.array(TINTS[name], np.float32)
            stack.alpha_composite(Image.fromarray(a.astype(np.uint8), "RGBA"))
        for e in (sheet.entries if sheet else []):
            if e["variant"] != v or "picture" not in e:
                continue
            pic = Image.open(os.path.join(sheet.dir, e["picture"] + ".png")).convert("RGBA")
            if e.get("frames"):
                pic = pic.crop((0, 0, pic.width // e["frames"], pic.height))
            if e["kind"] == "scroll":
                pic = pic.crop((0, 0, min(pic.width, int(e.get("width", pic.width))), pic.height))
            a = np.asarray(pic, np.float32)
            a[..., :3] *= np.array(TINTS["mid_leds_a" if e.get("additive") else {"far": "far", "cables": "cables"}.get(e["layer"], "mid_base")], np.float32)
            pic = Image.fromarray(a.astype(np.uint8), "RGBA")
            stack.alpha_composite(pic, (int(e["at"][0] - pic.width / 2), int(e["at"][1] - pic.height / 2)))
        out.paste(stack.convert("RGB"), (W * v, 0))
    out.save(art_lib.preview_path(file_name))


def fan_picture(diameter=84, blades=6, tone=1.0):
    """A fan seen from above, hub and curved blades shaded and outlined: the prop that turns in a fan opening. `tone` darkens it (a far-away fan)."""
    def shade(col):
        return tuple(int(v * tone) for v in col)
    c = Canvas(size=(diameter, diameter))
    r = diameter / 2
    c.disc(r, r, r - 2, shade(EDGE))
    for k in range(blades):
        a0 = k * 2 * math.pi / blades
        pts = []
        for t in np.linspace(0, 1, 14):                                                   # a blade: curved leading edge out to the rim
            a = a0 + t * 0.55
            pts.append((r + (8 + t * (r - 10)) * math.cos(a), r + (8 + t * (r - 10)) * math.sin(a)))
        for t in np.linspace(1, 0, 14):
            a = a0 + 0.55 * t + 0.62 * (1 - abs(2 * t - 1) * 0.3)
            pts.append((r + (8 + t * (r - 10)) * math.cos(a), r + (8 + t * (r - 10)) * math.sin(a)))
        c.poly(pts, shade(lerp(STEEL, STEEL_HI, 0.35)), outline=shade(EDGE))
    c.disc(r, r, 9, shade(EDGE))
    c.disc(r, r, 7, shade(STEEL_HI))
    c.disc(r, r, 3, shade(EDGE))
    return c
