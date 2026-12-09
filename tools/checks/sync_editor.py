"""Brings every new tile picture into the level editor (and the level command-line tool): run it after adding pictures to the tile folders.

Usage (from the repo root):
    python tools/checks/sync_editor.py            adds a tile-registry entry for every tile picture the editor does not offer yet
    python tools/checks/sync_editor.py --check    changes nothing; exit code 1 and a list if something is missing (for tests and hooks)
    python tools/checks/sync_editor.py --add-kind KEY --name "Spike pit" --group Hazards --behavior spike_pit --sprite-tile spike_pit_icon [--rotatable] [--paint]
            [--prop "key|label|float|default|min|max|step" ...]       adds one kind (a new hazard, an object with settings) to the registry without editing JSON by hand;
            `--registry PATH` works on another copy of the registry (the tests do)

How the editor learns about things: its palette is built from the tile registry (assets/data/tile_registry.json), so a picture in
assets/tiles/** is only placeable once it has an entry there. This tool finds the pictures that have no entry (nothing in the registry or
the game code names them) and adds one each, as decor (a picture behind the player) in a group named after its folder, with the next free id.
Change `behavior` to "solid" (a block the player stands on) or move the entry to another group by hand if the new tile should be something else.
It also reports registry entries whose picture no longer exists. Other things the editor lists (objects, minigames, level/terrain/player values)
come from tools/level_editor/catalog.json, which tools/tests/editor/editor_sync_test.gd checks against the game.
"""
import argparse
import json
import os
import re
import subprocess
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
REGISTRY = os.path.join(ROOT, "assets", "data", "tile_registry.json")
TILE_FOLDERS = (os.path.join("assets", "tiles", "game"), os.path.join("assets", "tiles", "kenney_industrial"))
LF = chr(10)                              # (the registry is written with Unix line ends)
NEXT_DECOR_ID = 1000                     # decor and anything else starts here (see the registry's own doc)
GROUP_PREFIX = "Extra decor: "
# BUILT_IN_FAMILIES: tile families the game picks by building the name (SpriteLibrary.TILE_CATEGORIES): ground_start / _middle / _end ..., ledge_*, ladder_* ...
BUILT_IN_FAMILIES = {"ground", "ledge", "ladder", "spikes", "monitor", "panel", "gear", "canister", "siren", "lamp", "sign", "arrow", "powerup", "barrier", "token"}


def tile_pictures():
    """{stem: category folder} of every tile picture (the themed folder wins when both have one)."""
    found = {}
    for folder in reversed(TILE_FOLDERS):
        for dirpath, _, files in os.walk(os.path.join(ROOT, folder)):
            for f in files:
                if f.endswith(".png"):
                    found[f[:-4]] = os.path.basename(dirpath)
    return found


def code_words():
    """Every word in the game's code (comments left out): tiles the game picks by name need no registry entry."""
    out = subprocess.run(["git", "ls-files", "--cached", "--others", "--exclude-standard", "scripts"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
    words = set()
    for f in out.splitlines():
        if f.endswith(".gd") and os.path.exists(os.path.join(ROOT, f)):
            text = open(os.path.join(ROOT, f), encoding="utf-8", errors="ignore").read()
            text = "\n".join(l for l in text.splitlines() if not l.lstrip().startswith("#"))
            words.update(re.findall(r"[A-Za-z0-9_]+", text))
    return words


def parse_prop(text):
    """One `--prop "key|label|type|default|min|max|step"` (min, max and step only for numbers) as a registry prop."""
    parts = text.split("|")
    if len(parts) < 4 or parts[2] not in ("float", "int", "string"):
        sys.exit('--prop wants "key|label|float|default|min|max|step" (type float, int or string; min, max, step optional): got "%s"' % text)
    key, label, kind, default = parts[:4]
    prop = {"key": key, "label": label, "type": kind}
    if kind == "string":
        prop["default"] = default
        return prop
    number = float if kind == "float" else int
    prop["default"] = number(default)
    for name, value in zip(("min", "max", "step"), parts[4:7]):
        prop[name] = number(value)
    return prop


def next_kind_id(kinds, behavior):
    """The next free id in the range of the new kind (see the registry's doc): 100-999 for solid blocks, 1000 up for decor, the game's own kinds (0-99) otherwise."""
    if behavior == "solid":
        low, high = 100, 999
    elif behavior == "decor":
        low, high = NEXT_DECOR_ID, 10**9
    else:
        low, high = 0, 99
    used = [k["id"] for k in kinds if low <= k["id"] <= high]
    free = max(used) + 1 if used else low         # (above the highest, never in a gap: the id of a kind that was removed is not reused, see the registry's doc)
    if free > high:
        sys.exit("No free kind id between %d and %d" % (low, high))
    return free


def add_kind(registry, args):
    """Append a kind built from the command line to `registry` (a dict read from the registry file); returns the new entry."""
    kinds = registry["kinds"]
    if any(k["key"] == args.add_kind for k in kinds):
        sys.exit("The registry already has a kind called %s" % args.add_kind)
    if not args.sprite_tile and not args.sprite_machine:
        sys.exit("Give the picture: --sprite-tile NAME (a tile picture in assets/tiles/) or --sprite-machine NAME")
    kind = {"id": next_kind_id(kinds, args.behavior), "key": args.add_kind, "name": args.name or args.add_kind.replace("_", " ").capitalize(), "group": args.group, "behavior": args.behavior}
    kind["sprite"] = {"tile": args.sprite_tile} if args.sprite_tile else {"machine": args.sprite_machine}
    if args.props:
        kind["type"] = args.add_kind           # (a kind with settings is an object: the editor shows an inspector with its props, level files keep them under "objects")
        kind["props"] = [parse_prop(p) for p in args.props]
    if args.rotatable:
        kind["rotatable"] = True
    if args.paint:
        kind["paint"] = True
    kinds.append(kind)
    return kind


def write_registry(path, registry):
    with open(path, "w", encoding="utf-8", newline=LF) as f:
        json.dump(registry, f, indent=2, ensure_ascii=False)
        f.write(LF)


def main():
    parser = argparse.ArgumentParser(description="Brings new tile pictures and new kinds into the level editor.")
    parser.add_argument("--check", action="store_true", help="change nothing; exit 1 if the editor lacks a tile picture")
    parser.add_argument("--registry", default=REGISTRY, help="the tile registry to work on (default: the game's)")
    parser.add_argument("--add-kind", metavar="KEY", help="add one kind to the registry (see the top of this file)")
    parser.add_argument("--name", help="the kind's name in the palette")
    parser.add_argument("--group", default="Hazards", help="the palette group (default Hazards)")
    parser.add_argument("--behavior", default="decor", help="what the game does with it (solid, decor, or a behavior Level builds, such as flame_jet)")
    parser.add_argument("--sprite-tile", help="the tile picture the editor draws it with")
    parser.add_argument("--sprite-machine", help="a machine picture to draw it with instead")
    parser.add_argument("--rotatable", action="store_true", help="the editor may turn it")
    parser.add_argument("--paint", action="store_true", help="drag-painting places it tile by tile")
    parser.add_argument("--prop", dest="props", action="append", help='a setting: "key|label|float|default|min|max|step" (repeat for more)')
    args = parser.parse_args()
    check_only = args.check
    registry = json.load(open(args.registry, encoding="utf-8"))
    if args.add_kind:
        kind = add_kind(registry, args)
        write_registry(args.registry, registry)
        print("Added the kind %s (id %d) to the tile registry. The level editor offers it after Ctrl+R (or when its window gets focus)." % (kind["key"], kind["id"]))
        if args.behavior not in {k.get("behavior") for k in registry["kinds"][:-1]} | {"solid", "decor"}:
            print("Note: the game builds a behavior only if Level._build_generic() has a case for it (scripts/level/level.gd); add one for %s." % args.behavior)
        return 0
    kinds = registry["kinds"]
    named = set()
    for k in kinds:
        sprite = k.get("sprite", {})
        if isinstance(sprite, dict):
            named.update(v for v in sprite.values() if isinstance(v, str))
    pictures = tile_pictures()
    words = code_words()
    def used_by_code(stem):
        """True if the code names the picture, or builds its name from a family prefix ("ground_" + kind)."""
        if stem in words:
            return True
        family = stem.split("_")[0]
        return family in BUILT_IN_FAMILIES
    missing = sorted(s for s in pictures if s not in named and not used_by_code(s))
    gone = sorted(k["key"] for k in kinds if isinstance(k.get("sprite"), dict) and "tile" in k["sprite"] and k["sprite"]["tile"] not in pictures)
    if gone:
        print("Registry entries whose picture is missing:", ", ".join(gone))
    if not missing:
        print("The editor offers every tile picture.")
        return 1 if gone else 0
    print("%d tile picture(s) the editor does not offer yet:" % len(missing))
    for s in missing:
        print("  ", s, "(", pictures[s], ")")
    if check_only:
        return 1
    next_id = max(NEXT_DECOR_ID, max(k["id"] for k in kinds) + 1)
    for s in missing:
        kinds.append({"id": next_id, "key": "decor_" + s, "name": s.replace("_", " ").capitalize(), "group": GROUP_PREFIX + pictures[s], "behavior": "decor", "sprite": {"tile": s}})
        next_id += 1
    with open(REGISTRY, "w", encoding="utf-8", newline="\n") as f:
        json.dump(registry, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("Added %d entries to the tile registry (decor; edit behavior/group by hand if needed)." % len(missing))
    return 0


if __name__ == "__main__":
    sys.exit(main())
