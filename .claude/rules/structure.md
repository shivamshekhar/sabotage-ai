# Where things go

```
scripts/
  common/                 reusable, feature-independent pieces
    constants/            Groups, InputActions, PhysicsLayers, AssetPaths
    audio/                AudioBuses, Sfx (the sound groups and one-shot effects)
    effects/              Explosion, Debris, HeldEffect (ElectricArc, EnergyBeam), LightCone, LaserShot, LaserImpact, ParticlePreset, FrameAnimation, ChargeEffect, EffectWarmUp (anything that makes a visual effect)
    ui/                   HealthBar, ScorePopups, Vignette, HazardStrip, Scanlines, SegmentedMeter, ScreenFlash, GreenTick (generic UI)
    util/                 Sprites, Blend, Geom, Homing, WarmUp, SpriteBatch, OffscreenSleeper (small helpers; the last three keep the game smooth, see docs/performance.md)
  core/                   startup, input, settings and key bindings, music, running totals (GameStats)
  player/ enemy/ boss/ vehicle/ powerup/ shop/ level/ ui/     one folder per kind of thing in the game (ui/title/ is the title screen)
assets/                   ALL pictures and sounds, grouped as <category>/<feature>/ (same rule everywhere: a category folder, then the feature's own folder)
  common/                 art that does not belong to one level: tiles/, machines/, door/, pit_hazards/, effects/ (explosion, smoke, fire, sparks, glows), powerups/box/, vehicles/mech/, drones/<skin>/, buzzsaw/, ui/{icons,captcha,title}/
  levels/                 only a level's own art: <id>/background/ (the art side of levels/)
  fonts/press_start_2p/  bosses/saltman/  characters/  projectiles/  data/profanity/  audio/{music,sfx/<feature>}/
levels/                   level DATA only (no pictures): one folder per level + common/tile_registry.json
tools/                    scripts, art generators (tools/art/), level editor, tests (tools/tests/)
docs/                     the project's documentation
tmp/                      scratch space (git-ignored)
```

- If something in a feature folder could be used by another feature (an effect, a picture, a helper), **move it to `common/` (code) / `assets/common/<feature>/` (pictures)** and
  give it a general name. A script that mentions "mech" in its name must be about the mech.
- A new folder gets its place in this list and in `docs/project-layout.md`.
- Moving a picture: move its `.import` file with it (`git mv`), then re-import (`godot --headless --path . --import`).
