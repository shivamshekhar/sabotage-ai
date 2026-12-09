class_name Buzzsaw
extends SpikeTrap
## A buzzsaw set in the floor (map character Z): a blade spinning in a slot, throwing off a burst of sparks at random moments. It hurts like the spikes it is a kind of
## (standing in it costs Player.hazard_damage() every Player.INVULN_TIME seconds, it never kills outright, enemies are immune); only its look differs.

# RADIUS: the blade's radius (px, to the tips of its teeth). CENTRE: where its middle is, from the tile's top-left: low down, so only the upper part shows above the floor.
# Keep both in step with tools/art/generate_buzzsaw.py.
const RADIUS := 36.0
const CENTRE := Vector2(35.0, 64.0)

# HURT_BOX: the part of the tile (px) that hurts: the blade above the floor, a little narrower than it, so grazing its edge is safe.
const HURT_BOX := Rect2(10, 32, 50, 38)

# SPIN_SPEED: how fast the blade turns (radians per second, clockwise). Much faster and its twelve teeth would seem to run backwards at 60 pictures a second.
const SPIN_SPEED := 12.0

# SPARK_GAP: the shortest and longest seconds between two bursts of sparks. SPARKS: how many a burst throws. SPARK_LIFE: seconds one flies. SPARK_SPEED: slowest and fastest
# (px per second). SPARK_GRAVITY: what pulls them down. SPARK_SIZE: smallest and largest (a multiple of the spark picture). SPARK_LIFT: how far (radians) above the floor
# they leave the slot. SPARK_SPREAD: how widely (degrees) they fan out.
const SPARK_GAP := Vector2(0.35, 1.7)
const SPARKS := 18
const SPARK_LIFE := 0.45
const SPARK_SPEED := Vector2(140.0, 330.0)
const SPARK_GRAVITY := Vector2(0.0, 700.0)
const SPARK_SIZE := Vector2(0.13, 0.3)
const SPARK_LIFT := 0.6
const SPARK_SPREAD := 22.0

# ARC_POINTS: how many pieces the round edge of the drawn part of the blade is made of (more: a rounder edge); an even number.
const ARC_POINTS := 32


## The turning blade, its slot and its sparks: a node of its own, so that it can sleep while it is far from the screen without the hurting area doing so.
class Blade extends Node2D:
	var angle := 0.0
	var wait := 0.0
	var sparks: CPUParticles2D
	var texture: Texture2D

	func _ready() -> void:
		texture = AssetPaths.buzzsaw("blade")
		angle = randf() * TAU
		wait = randf_range(Buzzsaw.SPARK_GAP.x, Buzzsaw.SPARK_GAP.y)
		var preset := ParticlePreset.new()
		preset.texture = AssetPaths.effect("spark")
		preset.additive = true
		preset.one_shot = true
		preset.explosiveness = 0.9
		preset.amount = Buzzsaw.SPARKS
		preset.lifetime = Buzzsaw.SPARK_LIFE
		preset.spread = Buzzsaw.SPARK_SPREAD
		preset.speed_min = Buzzsaw.SPARK_SPEED.x
		preset.speed_max = Buzzsaw.SPARK_SPEED.y
		preset.gravity = Buzzsaw.SPARK_GRAVITY.rotated(-global_rotation)       # (down is down, however the saw is turned)
		preset.scale_min = Buzzsaw.SPARK_SIZE.x
		preset.scale_max = Buzzsaw.SPARK_SIZE.y
		preset.colors = ParticlePreset.fade_gradient([Color(1.0, 0.97, 0.8, 1.0), Color(1.0, 0.62, 0.15, 1.0), Color(0.9, 0.25, 0.05, 0.0)])
		sparks = preset.build()
		sparks.emitting = false
		var slot := Sprites.make(AssetPaths.buzzsaw("slot"), 0.5, 0, false)
		slot.position = Vector2(Buzzsaw.CENTRE.x - slot.texture.get_width() * 0.25, SpikeTrap.TILE - slot.texture.get_height() * 0.5)
		add_child(slot)
		add_child(sparks)

	func _process(delta: float) -> void:
		angle = fposmod(angle + Buzzsaw.SPIN_SPEED * delta, TAU)
		wait -= delta
		if wait <= 0.0:
			wait = randf_range(Buzzsaw.SPARK_GAP.x, Buzzsaw.SPARK_GAP.y)
			burst()
		queue_redraw()

	## A burst of sparks from where the blade meets the floor, on one side or the other, flying up and away.
	func burst() -> void:
		var side := 1.0 if randf() < 0.5 else -1.0
		var floor_y := SpikeTrap.TILE - 8.0
		sparks.position = Vector2(Buzzsaw.CENTRE.x + side * Buzzsaw.RADIUS * 0.85, floor_y)
		sparks.direction = Vector2(side * cos(Buzzsaw.SPARK_LIFT), -sin(Buzzsaw.SPARK_LIFT))
		sparks.restart()
		sparks.emitting = true

	## The part of the turning blade above the bottom of the tile: slices from the middle, two arc pieces each, and the triangle under the middle. (Drawn as primitives, which
	## make no new geometry; see FlatShapes.)
	func _draw() -> void:
		var radius := texture.get_width() * 0.25
		var floor_y := SpikeTrap.TILE - 4.0
		var low := asin(clampf((floor_y - Buzzsaw.CENTRE.y) / radius, -1.0, 1.0))
		var offsets := PackedVector2Array()
		for i in Buzzsaw.ARC_POINTS + 1:
			# from the right end of the cut, over the top, to the left end
			offsets.append(Vector2.from_angle(lerpf(low, -PI - low, float(i) / Buzzsaw.ARC_POINTS)) * radius)
		for i in range(0, Buzzsaw.ARC_POINTS, 2):
			_slice([Vector2.ZERO, offsets[i], offsets[i + 1], offsets[i + 2]], radius)
		_slice([Vector2.ZERO, offsets[Buzzsaw.ARC_POINTS], offsets[0]], radius)

	## One piece of the blade: `offsets` are its corners from the blade's middle.
	func _slice(offsets: Array, radius: float) -> void:
		var points := PackedVector2Array()
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		for offset: Vector2 in offsets:
			points.append(Buzzsaw.CENTRE + offset)
			colors.append(Color.WHITE)
			uvs.append(Vector2(0.5, 0.5) + offset.rotated(-angle) / (radius * 2.0))
		draw_primitive(points, colors, uvs, texture)


## The turning part (what a level lets sleep while it is far off).
var blade: Blade


## A saw in map cell (column, row), turned `degrees` clockwise (180: hanging from a ceiling; 90 or 270: out of a wall).
func _init(column: int = 0, row: int = 0, degrees: int = 0) -> void:
	super(column, row, true, degrees)


func _build_look() -> void:
	blade = Blade.new()
	add_child(blade)


func _local_box() -> Rect2:
	return HURT_BOX
