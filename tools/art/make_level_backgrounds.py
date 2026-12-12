"""Give the boss hall (level 1-5) the server hall's background: everything in assets/levels/level_01_01/background/ (made by generate_background.py: the layers, all their variants, and the
props/ of moving things) is copied to the boss level's folder. The other levels have backgrounds of their own: 1-2 generate_cooling_background.py, 1-3 generate_foundry_background.py,
1-4 generate_reactor_background.py.

Usage (from the repo root):
    python tools/art/make_level_backgrounds.py

Afterwards run `godot --headless --path . --import` so Godot imports the new images.
"""
import os
import shutil

SOURCE = "assets/levels/level_01_01/background"

# BOSS_HALLS: the levels that look like the server hall.
BOSS_HALLS = ["level_01_05"]


def main():
    for level in BOSS_HALLS:
        out = "assets/levels/%s/background" % level
        for name in os.listdir(SOURCE):
            source = os.path.join(SOURCE, name)
            if name.endswith(".import"):
                continue                       # (Godot makes its own)
            if os.path.isdir(source):
                shutil.rmtree(os.path.join(out, name), ignore_errors=True)
                shutil.copytree(source, os.path.join(out, name), ignore=shutil.ignore_patterns("*.import"))
            else:
                os.makedirs(out, exist_ok=True)
                shutil.copy(source, os.path.join(out, name))
        print("wrote", out)


if __name__ == "__main__":
    main()
