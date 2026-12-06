# Level and editor rules

- Levels are data, grouped by world: `levels/level_<world>/level_<world>_<stage>/<world>_<stage>_<title>.sablevel.json` (the id is the folder name, e.g. `level_01_02` is 1-2).
  **A world has 5 levels: four, then the boss fight as the fifth** (1-5); after the boss the next world would start at 2-1. A level's art is `assets/levels/<id>/`.
- tile kinds are entries in `assets/data/tile_registry.json`. A level is made with the level editor
  (`tools/level_editor.sh`) or the CLI (`tools/level_cli.sh`, docs in `docs/level-cli.md`).
- Every level can be traversed from start to exit (or ends with a boss fight): `LEVEL=<id> godot --headless --path . --script res://tools/tests/levels/level_traversal_test.gd`
  checks it. Every laser gate has its computer in front of it. Gates are checkpoints the
  player chooses to clear: a level may have a harder, rewarding route past one (so a gate need not be sealed to the ceiling).
- Every level has room for its exit door (3 tiles up and one beside it, nothing solid; checked by `LevelChecks`).
- Every deadly pit has its warning sign on the ground before it (`PitSigns`; `tools/level_cli.sh pit-signs <file>` adds the missing ones; `solve` fails without them).
- **The editor follows the game by itself; keep it that way.** Write editor code so that a new game feature needs no editor change:
  - What the editor offers and draws comes from data, not from a branch per thing: the palette from `assets/data/tile_registry.json`, the inspectors from
    `tools/level_editor/catalog.json`, the pictures from the registry entry's `sprite`. A kind with only a registry entry is drawn by `EditorCanvas._draw_registry_kind()`; a
    kind it cannot draw shows as a **magenta labelled square, never as nothing** (the power-up box was once invisible because only `decor` kinds were drawn).
  - Do not add a `match` arm to the canvas for something a registry entry can say. A new **behavior** of tile kind, a new sprite spec key, a new minigame or level key: teach
    `EditorCatalog.texture()` / the catalog, and `tools/tests/editor/editor_sync_test.gd` (which fails for any kind without a picture, minigame or meta key the editor lacks) goes green.
  - It updates by itself: the Claude hook (`.claude/settings.json` -> `tools/hooks/claude_post_edit.py`) runs `sync_editor.py` and the editor tests after every edit of a file the
    editor depends on and returns what is missing as feedback (**act on it in the same turn**); the pre-commit hook adds the missing registry entries to the commit; a running editor
    reloads the registry, catalog and pictures when its window gets focus (or Ctrl+R).
  - A game change that touches what the editor depends on (tile kinds, pictures, object types, minigames, level keys, constants) is not finished until `tools/run_tests.sh` passes.
- **The editor must always be up to date.** Its palette comes from the tile registry and its inspectors from `tools/level_editor/catalog.json`. What needs no AI and no hand-edited JSON:
  a new tile picture in `assets/tiles/**` -> `python tools/checks/sync_editor.py` (adds it as decor); a new hazard or object with settings ->
  `python tools/checks/sync_editor.py --add-kind KEY --behavior B --sprite-tile T --prop "key|label|float|default|min|max|step"` (the game still needs the code for its behavior: a case in `Level._build_generic()`);
  a new level background -> nothing (a folder in `assets/levels/<id>/background/` is offered by itself, and its variants `far_2.png` ... are shown as the game shows them). After adding a minigame or a level-meta key add it to the catalog.
  `tools/tests/editor/editor_sync_test.gd` fails when something the game knows is missing from the editor.
