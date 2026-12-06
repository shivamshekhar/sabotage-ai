# Where things go

The full tree, with what each class is for, is in [docs/project-layout.md](../../docs/project-layout.md). The rules:

```
scripts/   code      common/ (reusable, belongs to no kind)  core/ save/ level/ player/ ui/   |   enemies/ hazards/ bosses/ vehicles/ powerups/ pickups/  (kinds of thing)
assets/    pictures, sounds, data: by KIND, the same kinds as scripts/:  tiles/ machines/ hazards/ enemies/ bosses/ vehicles/ powerups/ doors/ effects/ projectiles/ characters/ ui/ audio/ fonts/ data/
           and levels/<id>/ for a level's own art (its background)
levels/    level DATA only (no pictures): levels/<world>/<id>/<world>_<stage>_<title>.sablevel.json
tools/     the scripts you run, checks/ dev/ hooks/ level_editor/ art/ tests/<area>/
docs/      the project's documentation          tmp/  scratch space (git-ignored)          _unused_assets/  parked assets (git-ignored)
```

- **A folder is named for a kind of thing; the same kind has the same name in `scripts/` and `assets/`.** Plural = a collection you add to (`enemies/`, `hazards/`, `bosses/`: a new one is a new folder inside:
  `scripts/enemies/<enemy>/`, `assets/bosses/<boss>/`); singular = one system (`level/`, `player/`, `core/`, `save/`).
- **There is no `assets/common/`.** Art lives with its kind. Only a level's own art is per level (`assets/levels/<id>/`). Reusable _code_ that belongs to no kind goes in `scripts/common/`
  (`combat/`, `effects/`, `ui/`, `util/`, ...), with a general name: a script that mentions "mech" in its name must be about the mech.
- **What belongs together stays together.** A hazard's script is in `scripts/hazards/` and its own art in `assets/hazards/<name>/`; a thing remembered between runs (a file in `user://`) is in `scripts/save/`; a window is in
  `scripts/ui/panels/`, whatever it shows. Do not put a class in a feature's folder just because that feature needed it first: if another kind uses it, move it to `scripts/common/`.
- **Tile pictures are the one exception to "art with its kind":** everything the level editor or the level builder draws with a tile name (the spikes, a hazard's editor icon, the token, the power-up box icon)
  is in `assets/tiles/<set>/<category>/`, because `SpriteLibrary.tile()` finds them by that one rule (`TILE_CATEGORIES`). The feature's _own_ art (a blade, a flame, frames) is in its kind's folder.
- A shader sits next to the one script that uses it. A scene is in `scenes/` (the game's two) or next to its tool.
- A new folder gets its place in `docs/project-layout.md` (and in this list if it is a new kind).
- Moving a file: `git mv` it with its `.import` / `.uid` companions, update `AssetPaths` and every path string (`git grep` the old path), re-import (`godot --headless --path . --import`) and run the tests.
