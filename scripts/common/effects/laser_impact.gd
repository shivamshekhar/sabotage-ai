class_name LaserImpact
extends Node2D
## The burn where a laser strikes: a flickering splash of light (assets/effects/laser_impact/laser_impact_*.png, made by tools/art/generate_laser_impact.py), drawn over what is hit,
## with sparks thrown back towards where the beam came from. Whatever owns the beam places it, aims it (face()) and fades it (show_strength()).

# PICTURE: the name of the splash's pictures in the effects folder, numbered from 1.
const PICTURE := "laser_impact_%d"

# FRAMES: how many pictures the splash has; FRAME_RATE: how many are shown a second (higher: a more nervous flicker).
const FRAMES := 4
const FRAME_RATE := 28.0

# SIZE: the splash's size as a multiple of the picture (which is twice its size in the game: 0.5 is as drawn). PULSE: how much it swells and shrinks, as a share of SIZE.
const SIZE := 0.75
const PULSE := 0.14

# DEPTH: its z_index above the beam's: over the one who is hit.
const DEPTH := 4

# The sparks: how many at a time, how long they live (seconds), their speed (px per second), what pulls them down, their size (a multiple of the spark picture) and how widely
# (degrees either side) they fan out.
const SPARKS := 14
const SPARK_LIFE := 0.22
const SPARK_SPEED := Vector2(90.0, 240.0)
const SPARK_GRAVITY := Vector2(0.0, 500.0)
const SPARK_SIZE := Vector2(0.12, 0.26)
const SPARK_SPREAD := 70.0

var _splash: Sprite2D
var _sparks: CPUParticles2D
var _clock := 0.0


func _ready() -> void:
	z_index = DEPTH
	_splash = Sprites.glow(AssetPaths.effect(PICTURE % 1), SIZE)
	_splash.texture_filter = Sprites.SMOOTH
	add_child(_splash)
	var preset := ParticlePreset.new()
	preset.texture = AssetPaths.effect("spark")
	preset.additive = true
	preset.one_shot = false
	preset.explosiveness = 0.0
	preset.amount = SPARKS
	preset.lifetime = SPARK_LIFE
	preset.spread = SPARK_SPREAD
	preset.speed_min = SPARK_SPEED.x
	preset.speed_max = SPARK_SPEED.y
	preset.gravity = SPARK_GRAVITY
	preset.scale_min = SPARK_SIZE.x
	preset.scale_max = SPARK_SIZE.y
	preset.colors = ParticlePreset.fade_gradient([Color(1.0, 0.95, 0.9, 1.0), Color(1.0, 0.35, 0.25, 1.0), Color(0.9, 0.05, 0.1, 0.0)])
	_sparks = preset.build()
	add_child(_sparks)


## Throw the sparks towards `back`, a direction in the world: where the beam came from.
func face(back: Vector2) -> void:
	_sparks.global_rotation = 0.0        # (so that its gravity stays downward however the beam's owner leans)
	_sparks.direction = back.normalized()


## How strong the burn is, 1 to 0. Below 1 no new sparks are thrown.
func show_strength(strength: float) -> void:
	_splash.modulate.a = strength
	_sparks.emitting = strength >= 1.0


func _process(delta: float) -> void:
	_clock += delta
	var step := int(_clock * FRAME_RATE)
	_splash.texture = AssetPaths.effect(PICTURE % (step % FRAMES + 1))
	_splash.global_rotation = float(step) * 2.4          # (each picture at another angle, so four look like many)
	_splash.scale = Vector2.ONE * SIZE * (1.0 + PULSE * sin(_clock * FRAME_RATE * 1.7))
