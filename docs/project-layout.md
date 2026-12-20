# Project layout

The same idea runs through the whole project, so you can guess where something is:

- **A folder is named for a kind of thing.** The kinds are the same in `scripts/` (code) and `assets/` (pictures and sounds): `enemies`, `hazards`, `bosses`, `vehicles`, `powerups`, `pickups`, `tiles`, `machines`, `ui`, `effects`, ...
- **Plural names are collections** (`enemies/`, `hazards/`, `bosses/`: add a new one as a new folder inside); **singular names are one system** (`level/`, `player/`, `core/`, `save/`).
- **There is no "common" folder in `assets/`.** Art lives with its kind, whichever levels use it. Only a level's own art (its background) is per level: `assets/levels/<id>/`. (`scripts/common/` is different: it is reusable code that belongs to no kind.)
- **Adding more of something** (world 2, another boss, another hazard) means adding a folder next to its siblings, not changing the layout. See "Adding things" at the end.

```
export_presets.cfg          Android export presets (no secrets)
icon.png                    App icon (generated)
scenes/
  title.tscn                The game's starting scene: the title screen (runs ui/title/title_screen.gd)
  main.tscn                 The game itself: a level (just runs core/main.gd)

scripts/                    CODE
  common/                   Reusable pieces any feature can use (belongs to no kind of thing)
    constants/              Groups, InputActions, PhysicsLayers, AssetPaths: the names, layers and paths (no other script writes them as strings)
    audio/                  AudioBuses (the Music and SFX buses), Sfx (one-shot sound effects)
    effects/                Explosion, Debris, HeldEffect (ElectricArc, EnergyBeam), ParticlePreset, FrameAnimation, ChargeEffect, GlowPulse, WhiteFlash, GroundShadow, Spinner, GlowLine, LaserShot, LaserImpact, EffectWarmUp: anything that makes a visual effect
    quality/                QualityTiers (the graphics quality tiers, from assets/data/quality_tiers.json), DeviceProfile (a device's specs as a tier), FrameJudge + FrameWatchdog (lower the tier when the game is slow)
    combat/                 Projectile (a thrown object's arc: the player, enemies, the boss and the mech all use it), DamageOverTime (poison, burning)
    ui/                     HealthBar, ScorePopups, Vignette, HazardStrip, Scanlines, SegmentedMeter, ScreenFlash: generic interface pieces
    util/                   SpriteLibrary (how a tile / machine / pose / projectile name becomes a file), Sprites, Blend, Geom, Energy, Homing, WarmUp, SpriteBatch, OffscreenSleeper, FlatShapes, PointAccumulator: small helpers
  core/                     The program itself: main.gd (starts a level: builds it in steps behind the loading screen, then wires level, player, camera, touch UI), load_sequence.gd (those steps and the loading bar's progress), input_setup.gd, game_stats.gd (score, what is carried on), music_player.gd, game_exit.gd, profanity_filter.gd, debug_mode.gd + debug_options.gd (the debug build)
  save/                     Everything remembered between runs (files in user://): Wallet (tokens, purchases), Progress (cleared levels), PlayerProfile (the hero's name), Settings + KeyBindings, Wardrobe (the outfit worn), Loadout (the equipped light attack)
  player/                   The hero
    player.gd               Movement, ladders, health/damage, respawn, vehicle hooks; player_status.gd, player_shadow.gd
    attacks/                LightAttack (the ones that can be bought and equipped), HeavyAttack, AttackShelf (both seen the same way for the shop and CUSTOMIZE), PlayerShot, HomingBlast, Bubble, EmpGun
    outfit/                 Outfit, OutfitComposer, WardrobeCatalog (what the hero can wear and how a picture is recoloured), CharacterPoses, PlayerSprite
  enemies/                  A folder per enemy: ai_bro/ (the AI Bro), drone/ (the searcher drone: Drone, DroneSkin, DroneVisual)
  hazards/                  Everything that hurts and is not an enemy: Buzzsaw, FlameJet, SpikeTrap, LaserField (the laser gates), PitHazard + pit_liquid.gdshader, Piranha, PitCreature (what leaps out of the pits), PitSigns
  bosses/                   boss_fight.gd (the fight that every boss uses) and a folder per boss: saltman/ (RAM Saltman, his bullets and look)
  vehicles/                 A folder per vehicle: mech/ (rules, look and legs, missile, laser beam, part_flash.gdshader)
  powerups/                 The power-up box and what it gives
  pickups/                  Token (the currency, dropped by Bros and lying in levels)
  level/                    Building and describing a level (not what is in it: hazards/, enemies/ ... are)
    level.gd                Builds a level from its tiles (sprites, colliders, hazards, lights)
    level_data.gd           Finds the levels in levels/ and reads their files; the test level; the piece builder behind the level CLI
    level_file.gd           Reads, writes and checks level files (*.sablevel.json, tiles as CSV numbers)
    level_grid.gd           The map as a grid, for building and checking
    tile_registry.gd        The registry of every tile kind (assets/data/tile_registry.json)
    background.gd           Parallax background (5 layers, each in up to 3 variants that take turns; blinking LEDs) and the props on it
    background_prop.gd      One moving thing of a background (spin, sway, slide, frames, pulse, scroll, particles); asleep while far from the screen
    exit_door.gd            The exit door: slides open, takes the player in, finishes the level (also on the title screen)
    falling_ledge.gd        A ledge that falls away when stood on
    machine_fans.gd, machine_screens.gd   GENERATED (by generate_machines.py): where each machine's fans and monitor screens sit
    monitor_screen.gd       The live monitor displays (graph, "AI job" terminal, oscilloscope)
  ui/                       Interface
    hud/                    Hud (score, level number), PauseButton + PauseMenu, TouchControls (on-screen buttons for phones)
    loading_screen.gd       The screen with the level's name and a progress bar that covers the game while a level is built
    panels/                 The windows: SettingsPanel, LevelsPanel, WardrobePanel (CUSTOMIZE), ShopPanel, ProfilePanel, DebugPanel, ConfirmDialog, NameDialog
    minigames/              The unlock puzzle window (HackPopup, HackStyle) and the puzzles
    title/                  The title screen: TitleScreen (the scene), TitleBackdrop (the distant out-of-focus view), TitleMenu, TitleBro

assets/                     ALL pictures, sounds and data, by kind (never loose: assets/<kind>/<name>/)
  tiles/                    Every picture a tile or placed object is drawn with, by category (terrain/, structure/, equipment/, hazards/, lights/, signage/, pickups/, powerups/)
    game/                   Our own tile set (used by every level; preferred)
    kenney_industrial/      The Kenney pack's tiles (CC0; the fallback when game/ has no picture of that name)
  machines/                 The machines (a folder each, with their LED and shadow pictures)
  hazards/                  Art of the hazards that have their own: buzzsaw/, flame_jet/, pit/ (a folder per liquid and its creatures)
  enemies/                  drones/<skin>/ (the AI Bro is a character: see characters/)
  bosses/                   saltman/ (and a folder for each boss to come)
  vehicles/                 mech/
  powerups/                 box/
  doors/                    exit/ (the exit door)
  effects/                  Generic effects any vehicle, enemy or boss can use, a folder for each: explosion/, smoke/, sparks/, glows/, laser_impact/ (a new effect adds its name to `AssetPaths.EFFECT_FOLDERS`)
  projectiles/              thrown/ (the objects the hero throws, a folder per group), energy_blast/
  characters/               <art style>/<character>/: saboteur/ (the hero, in parts that are recoloured) and kenney_platformer/ (the AI Bro's zombie)
  ui/                       icons/, captcha/ (the captcha minigame), title/ (the logo)
  audio/                    music/, sfx/<feature>/
  fonts/                    press_start_2p/ (the game's font)
  data/                     Data the game reads: tile_registry.json (every kind of tile and object), profanity/ (the word list)
  levels/                   Only a level's own art: <id>/background/ (far, mid_base, mid_leds_a, mid_leds_b, cables; each may come as _2 and _3 variants)

levels/                     LEVEL DATA only: a folder per world (level_01/) with a folder per level in it (level_01_01/, ...) holding its 1_1_<title>.sablevel.json

tools/
  run_tests.sh, lint.sh, build_all.sh, build_apk.sh, export_preset.sh, install_hooks.sh, level_editor.sh, level_cli.sh   The scripts you run (the commands the docs name)
  checks/                   What keeps the project tidy: audit_assets.py (+ audit_rules.json: files nothing uses), sync_editor.py (brings new tile pictures and kinds into the level editor)
  dev/                      Helpers for working on the game: boss_stage.sh, captcha_preview.*, solve_level.gd, fetch_profanity_words.py
  hooks/                    The git pre-commit hook and the Claude Code hook (keeps the level editor in step)
  ci/                       Helpers of the GitHub workflows (the pull request comment of pr-builds.yml)
  level_editor/             The editor, the CLI code and catalog.json (docs: docs/level-editor.md, level-cli.md, level-format.md)
  art/                      Art generators (art.md); sources/ holds what they read (ignored by Godot)
  tests/                    Headless tests in a folder per area (bosses, editor, enemies, engine, hazards, levels, player, ui, vehicles); lib/ and fixtures/ have the test arenas, the level solver and checks
build/                      Export output (git-ignored): APK, AAB, export.log
tmp/                        Scratch space for temporary scripts, screenshots, logs and art previews (git-ignored)
_unused_assets/             Assets nothing uses right now, parked to use later (git-ignored; Godot ignores it)
.claude/                    Rules for AI agents working on the project (CLAUDE.md and rules/)
.github/                    workflows/ (checks, PR builds, releases, Pages; docs/ci.md) and actions/setup-godot (the shared step that installs Godot)
```

## Adding things

| To add                 | Do this                                                                                                                                                                                             |
| ---------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| A level (2-1, ...)     | Make it in the level editor (or `tools/level_cli.sh new`): `levels/level_02/level_02_01/`; its art is `assets/levels/level_02_01/background/`. The editor offers every level's background by itself |
| A boss                 | `scripts/bosses/<boss>/` (the fight itself is `boss_fight.gd`), `assets/bosses/<boss>/`, a generator in `tools/art/`                                                                                |
| An enemy               | `scripts/enemies/<enemy>/`, `assets/enemies/<enemy>/` (or `assets/characters/` for a character made of poses); a registry entry (below)                                                             |
| A hazard               | `scripts/hazards/<hazard>.gd`, art in `assets/hazards/<hazard>/`, its tile picture in `assets/tiles/game/hazards/`, a case in `Level._build_generic()`, a registry entry (below)                    |
| A tile picture         | Drop it in `assets/tiles/game/<category>/` and run `python tools/checks/sync_editor.py`: the editor offers it as decor (the pre-commit hook does this too)                                          |
| A kind with settings   | `python tools/checks/sync_editor.py --add-kind KEY --behavior B --sprite-tile T --prop "key\|label\|float\|default\|min\|max\|step"`: no JSON to edit by hand (see level-editor.md)                 |
| A world's own tile set | A folder next to `assets/tiles/game/` and the constant for it in `AssetPaths`                                                                                                                       |
