"""Makes the two pictures of the AI Bro (the zombie) biting the player: zombie_bite1 (the head thrust forward, the mouth wide open) and zombie_bite2 (the jaws clamped shut on a mouthful, blood at the
corner), which the Bro shows one after the other while it is on top of the player (AIBro, CharacterPoses.PLAIN "bite"). They are made from the Kenney zombie's own lunge (zombie_action2: it leans
in with an arm out), so they look like the rest of the pack: the head and shoulders are moved forward and the mouth is drawn over the face.

Usage (needs Pillow; from the repo root):  python tools/art/generate_zombie_bite.py
Writes assets/characters/kenney_platformer/zombie/zombie_bite1.png and zombie_bite2.png (the same 80 x 110 px as the others), and for looking at only tmp/art_previews/zombie_bite.png.
"""
import os

from PIL import Image, ImageDraw

import art_lib

FOLDER = os.path.join(art_lib.ROOT, "assets", "characters", "kenney_platformer", "zombie")
BASE = "zombie_action2.png"

# HEAD_ROWS: the rows of the picture above which the head and shoulders are (they are moved; the arm and the legs stay). THRUST: how far (px, right and down) the head and shoulders are moved in the
# first picture and in the second (the jaws snap back a little).
HEAD_ROWS = 66
THRUST = [(4, 2), (2, 1)]

# MOUTH: where the middle of the mouth is in the lunge picture (px), before the head is moved. SS: the supersampling the mouth is drawn at.
MOUTH = (37.0, 60.5)
SS = 6

INK = (58, 14, 18, 255)
INSIDE = (128, 18, 32, 255)
TOOTH = (250, 246, 232, 255)
TOOTH_SHADE = (214, 204, 184, 255)
TONGUE = (222, 96, 120, 255)
BLOOD = (200, 24, 30, 255)
BLOOD_DARK = (140, 10, 20, 255)


def moved_head(base, dx, dy):
    """The picture with its head and shoulders moved by (dx, dy)."""
    out = base.copy()
    lower = base.crop((0, HEAD_ROWS, base.width, base.height))
    out.paste(Image.new("RGBA", (base.width, base.height - HEAD_ROWS), (0, 0, 0, 0)), (0, HEAD_ROWS))
    out.alpha_composite(lower, (0, HEAD_ROWS))
    upper = base.crop((0, 0, base.width, HEAD_ROWS))
    out.alpha_composite(upper, (dx, dy))
    return out


def open_mouth(d, cx, cy):
    """A wide open mouth: a dark rim, the red inside, a tongue and rows of teeth above and below."""
    s = SS
    d.ellipse([(cx - 10) * s, (cy - 7.5) * s, (cx + 10) * s, (cy + 7.5) * s], fill=INK)
    d.ellipse([(cx - 8.6) * s, (cy - 6.2) * s, (cx + 8.6) * s, (cy + 6.2) * s], fill=INSIDE)
    d.ellipse([(cx - 5.5) * s, (cy + 0.8) * s, (cx + 5.5) * s, (cy + 6.2) * s], fill=TONGUE)
    for k in range(4):                                     # the upper teeth
        x = cx - 7.2 + k * 3.7
        d.polygon([(x * s, (cy - 6.0) * s), ((x + 3.0) * s, (cy - 6.0) * s), ((x + 1.5) * s, (cy - 1.6) * s)], fill=TOOTH)
    for k in range(3):                                     # and the lower
        x = cx - 5.3 + k * 3.7
        d.polygon([(x * s, (cy + 6.0) * s), ((x + 3.0) * s, (cy + 6.0) * s), ((x + 1.5) * s, (cy + 2.6) * s)], fill=TOOTH_SHADE)


def shut_mouth(d, cx, cy):
    """The jaws clamped shut: a dark line with the teeth in a row along it, and blood at the corner and running down."""
    s = SS
    d.rounded_rectangle([(cx - 10) * s, (cy - 3.2) * s, (cx + 10) * s, (cy + 3.6) * s], radius=2.5 * s, fill=INK)
    for k in range(6):                                     # the upper teeth, the lower, interlocked
        x = cx - 8.6 + k * 3.1
        d.polygon([(x * s, (cy - 2.4) * s), ((x + 2.6) * s, (cy - 2.4) * s), ((x + 1.3) * s, (cy + 0.2) * s)], fill=TOOTH)
        d.polygon([((x + 1.5) * s, (cy + 2.8) * s), ((x + 4.0) * s, (cy + 2.8) * s), ((x + 2.7) * s, (cy + 0.0) * s)], fill=TOOTH_SHADE)
    d.ellipse([(cx + 7.5) * s, (cy - 1.0) * s, (cx + 11.5) * s, (cy + 3.0) * s], fill=BLOOD)           # the blood at the corner of the mouth
    d.rectangle([(cx + 8.4) * s, (cy + 2.0) * s, (cx + 10.0) * s, (cy + 9.0) * s], fill=BLOOD)           # a drip
    d.ellipse([(cx + 8.2) * s, (cy + 8.0) * s, (cx + 10.2) * s, (cy + 10.4) * s], fill=BLOOD_DARK)
    d.rectangle([(cx - 4.0) * s, (cy + 3.2) * s, (cx - 2.6) * s, (cy + 7.5) * s], fill=BLOOD)            # and a second, shorter, under the teeth


def make(index):
    base = Image.open(os.path.join(FOLDER, BASE)).convert("RGBA")
    dx, dy = THRUST[index]
    figure = moved_head(base, dx, dy)
    layer = Image.new("RGBA", (base.width * SS, base.height * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    (open_mouth if index == 0 else shut_mouth)(d, MOUTH[0] + dx, MOUTH[1] + dy)
    figure.alpha_composite(layer.resize(base.size, Image.LANCZOS))
    return figure


def main():
    pictures = [make(0), make(1)]
    for i, picture in enumerate(pictures):
        picture.save(os.path.join(FOLDER, "zombie_bite%d.png" % (i + 1)))
    idle = Image.open(os.path.join(FOLDER, "zombie_idle.png")).convert("RGBA")
    sheet = Image.new("RGBA", (80 * 3 * 4, 110 * 4), (40, 50, 70, 255))
    for k, im in enumerate([idle] + pictures):
        sheet.alpha_composite(im.resize((im.width * 4, im.height * 4), Image.NEAREST), (k * 80 * 4 + 0, 0))
    sheet.crop((0, 0, 80 * 4 * 3, 110 * 4)).save(art_lib.preview_path("zombie_bite.png"))
    print("wrote zombie_bite1.png and zombie_bite2.png")


if __name__ == "__main__":
    main()
