class_name Bubble
extends PlayerShot
## The light attack of the aloha-shirt outfit: a soap bubble blown from the toy gun. It does not fall like a thrown object: it drifts straight ahead (with a little sway) for RANGE
## pixels, hurting the first enemy it meets, then floats up for FLOAT_TIME seconds and pops. A bubble that hits an enemy or a wall pops at once.

# SPEED: how fast it drifts forward (px per second). RANGE: how far (px) it goes before it starts to float up (a burn shortens it like it does a throw: see Player.throw_range_scale()).
const SPEED := 330.0
const RANGE := 380.0

# DAMAGE: the hit points a bubble takes off an enemy (the same as a thrown object).
const DAMAGE := Projectile.DAMAGE

# WOBBLE_SIZE: how far (px) it sways up and down while it drifts forward; WOBBLE_SPEED: how fast (radians per second).
const WOBBLE_SIZE := 7.0
const WOBBLE_SPEED := 9.0

# FLOAT_SPEED: how fast (px per second) it rises once it floats; FLOAT_DRAG: how quickly its forward speed dies away (per second). FLOAT_TIME: seconds it floats before it pops.
# FLOAT_GROWTH: how much bigger it gets by then (a multiple).
const FLOAT_SPEED := 85.0
const FLOAT_DRAG := 2.5
const FLOAT_TIME := 1.0
const FLOAT_GROWTH := 1.35

# SCALE: the size of the picture on screen (a multiple of its 32 px). POP_TIME: seconds the pop takes (it swells and fades); POP_GROWTH: how much it swells; POP_SPARKS: how many
# droplets fly out.
const SCALE := 0.9
const POP_TIME := 0.14
const POP_GROWTH := 1.5
const POP_SPARKS := 7

var _facing := 1
var _range := RANGE
var _travelled := 0.0
var _floating_for := -1.0       # seconds it has floated, or -1 while it still drifts forward
var _wobble_clock := 0.0
var _forward_speed := SPEED
var _sprite: Sprite2D
var _popping := false


## Blow a bubble from `from` towards `facing` (1 right, -1 left) under `parent`; `range_scale` shortens or lengthens how far it drifts.
static func launch(parent: Node, from: Vector2, facing: int, range_scale: float = 1.0) -> Bubble:
	var b := Bubble.new()
	b.position = from
	b._facing = facing
	b._range = RANGE * range_scale
	parent.add_child(b)
	return b


## True while it floats up (it has gone its whole range) and has not popped.
func is_floating() -> bool:
	return _floating_for >= 0.0 and not _popping


func _ready() -> void:
	z_index = 3
	add_to_group(Groups.PLAYER_SHOTS)
	_sprite = Sprites.make(SpriteLibrary.projectile("bubble"), SCALE)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if _popping:
		return
	if _floating_for < 0.0:
		_drift(delta)
	else:
		_float(delta)


## Forward flight: straight ahead with a sway, until RANGE is used up.
func _drift(delta: float) -> void:
	var step := _forward_speed * delta
	var from := global_position
	var wobble := WOBBLE_SIZE * (sin((_wobble_clock + delta) * WOBBLE_SPEED) - sin(_wobble_clock * WOBBLE_SPEED))
	var to := from + Vector2(_facing * step, wobble)
	_wobble_clock += delta
	var enemy := enemy_on_the_way(from, to)
	if enemy != null:
		enemy.take_hit(DAMAGE, from.x)
		_pop()
		return
	var wall := wall_on_the_way(from, to)
	if not wall.is_empty():
		global_position = wall["position"]
		_pop()
		return
	global_position = to
	_travelled += step
	if _travelled >= _range:
		_floating_for = 0.0


## Where it will be `seconds` from now if it hits nothing; Vector2.INF once it hurts nothing (floating up, or popping).
func position_after(seconds: float) -> Vector2:
	if _popping or _floating_for >= 0.0:
		return Vector2.INF
	return global_position + Vector2(_facing * _forward_speed * seconds, 0.0)


## After the range: it slows, rises, swells a little, and pops when its time is up (it hurts nothing now).
func _float(delta: float) -> void:
	_floating_for += delta
	_forward_speed *= maxf(0.0, 1.0 - FLOAT_DRAG * delta)
	global_position += Vector2(_facing * _forward_speed, -FLOAT_SPEED) * delta
	_sprite.scale = Vector2.ONE * SCALE * lerpf(1.0, FLOAT_GROWTH, _floating_for / FLOAT_TIME)
	if _floating_for >= FLOAT_TIME:
		_pop()


## It bursts: swells, fades, and throws out a few droplets.
func _pop() -> void:
	_popping = true
	var drops := ParticlePreset.new()
	drops.texture = AssetPaths.effect("spark_blue")
	drops.additive = true
	drops.one_shot = true
	drops.explosiveness = 1.0
	drops.amount = POP_SPARKS
	drops.lifetime = POP_TIME * 2.0
	drops.spread = 180.0
	drops.speed_min = 40.0
	drops.speed_max = 110.0
	drops.scale_min = 0.08
	drops.scale_max = 0.16
	drops.colors = ParticlePreset.fade_gradient([Color(0.85, 0.97, 1.0, 1.0), Color(0.6, 0.85, 1.0, 0.0)])
	var burst := drops.build()
	add_child(burst)
	burst.emitting = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_sprite, "scale", _sprite.scale * POP_GROWTH, POP_TIME)
	tw.tween_property(_sprite, "modulate:a", 0.0, POP_TIME)
	await tw.finished
	queue_free()
