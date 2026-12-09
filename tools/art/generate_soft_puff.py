"""Makes assets/effects/glows/puff.png: a soft round puff of white light that the particles of a background prop (steam, bubbles, embers, motes; see BackgroundProp, kind "rise") are made of. The prop
tints it. Usage (from the repo root; needs Pillow, numpy):  python tools/art/generate_soft_puff.py
"""
import os

import art_lib
import hall_lib

OUT = os.path.join(art_lib.ROOT, "assets", "effects", "glows")


def main():
    os.makedirs(OUT, exist_ok=True)
    hall_lib.soft_puff(96).save(os.path.join(OUT, "puff.png"))
    print("wrote", os.path.join(OUT, "puff.png"))


if __name__ == "__main__":
    main()
