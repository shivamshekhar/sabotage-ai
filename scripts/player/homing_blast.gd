class_name HomingBlast
extends PlayerShot
## The light attack of the martial-arts outfit: a ball of energy with a tail of streaks (pictures made by tools/art/generate_energy_blast.py, shown in turn so it shimmers) that
## leaves the hand and chases the nearest enemy, curving in like the mech's missile (see Homing). A hit does half of what a thrown object does (it cannot miss as easily). It ends
## in a burst of specks on an enemy or a wall, and fades the same way when it runs out of time.

# SPEED: how fast it flies (px per second): 20% faster than the version before (516), 44% faster than the first (430). Higher: harder to dodge and quicker to arrive.
const SPEED := 619.2

# START_SPEED_SHARE: the share of SPEED the blast leaves the hand at; ACCELERATION: how much speed (px per second, per second) it gains until it has SPEED. Lower start / acceleration: a slower
# take-off, a longer wait before it is fast.
const START_SPEED_SHARE := 0.45
const ACCELERATION := 1500.0

# MAX_STRETCH / MIN_SQUASH: how the picture is shaped as the blast gains speed: along its flight it grows to MAX_STRETCH times its length and across it shrinks to MIN_SQUASH of its width,
# so a round ball at take-off becomes an elongated drop at full speed (1 = no change).
const MAX_STRETCH := 1.55
const MIN_SQUASH := 0.82

# TURN_RATE: how fast it can curve towards its target, radians per second (the missile: 2.2). Higher: it turns on a coin. HOMING_RANGE: how near (px) an enemy must be to be chased.
# HOMING_CONE: how far ahead an enemy must be (cosine of the angle from the flight direction: 0 is anywhere in front, not behind).
const TURN_RATE := 3.6
const HOMING_RANGE := 620.0
const HOMING_CONE := 0.0

# DAMAGE_SHARE: the share of a thrown object's damage (Projectile.DAMAGE) that a blast does: it is homing, so it hits more often. DAMAGE: the hit points it takes off an enemy.
const DAMAGE_SHARE := 0.5
const DAMAGE := int(Projectile.DAMAGE * DAMAGE_SHARE)

# LIFETIME: seconds before a blast that hit nothing fades out.
const LIFETIME := 2.2

# The pictures (made by tools/art/generate_energy_blast.py: keep these in step with it). FLY_FRAMES / HIT_FRAMES: how many there are of the ball in flight and of the burst.
# FLY_SIZE: the size of a flying picture (px) and HEAD_X: where the middle of the ball is across it (the tail is behind it, to the left; the picture turns to where the blast flies).
const FLY_FRAMES := 4
const HIT_FRAMES := 4
const FLY_SIZE := Vector2(112.0, 64.0)
const HEAD_X := 88.0

# FLY_FPS: how many pictures of the ball are shown a second. HIT_FPS: the same for the burst. SPRITE_SCALE: how big the pictures are drawn (a multiple of their size).
const FLY_FPS := 24.0
const HIT_FPS := 16.0
const SPRITE_SCALE := 1.4

static var _fly: Array[Texture2D] = []
static var _hit: Array[Texture2D] = []

var _heading := 0.0
var _speed := SPEED * START_SPEED_SHARE
var _age := 0.0
var _ended := false
var _sprite: Sprite2D


## Fire a blast from `from` towards `facing` (1 right, -1 left), under `parent`.
static func launch(parent: Node, from: Vector2, facing: int) -> HomingBlast:
	var b := HomingBlast.new()
	b.position = from
	b._heading = 0.0 if facing >= 0 else PI
	parent.add_child(b)
	return b


## Every picture of the blast (read once, kept): for the warm-up, so none is read while the game is played.
static func pictures() -> Array[Texture2D]:
	if _fly.is_empty():
		for i in FLY_FRAMES:
			_fly.append(AssetPaths.energy_blast("blast_fly_%d" % (i + 1)))
		for i in HIT_FRAMES:
			_hit.append(AssetPaths.energy_blast("blast_hit_%d" % (i + 1)))
	return _fly + _hit


func _ready() -> void:
	z_index = 3
	add_to_group(Groups.PLAYER_SHOTS)
	pictures()
	_sprite = Sprites.glow(_fly[0], SPRITE_SCALE, 0, false)
	_sprite.offset = Vector2(-HEAD_X, -FLY_SIZE.y / 2.0)         # (so the node's position is the middle of the ball)
	_sprite.rotation = _heading
	_sprite.scale = _shape()
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if _ended:
		return
	_age += delta
	if _age > LIFETIME:
		_end(global_position)
		return
	var target: Variant = Homing.nearest_enemy(get_tree(), global_position, _heading, HOMING_RANGE, HOMING_CONE)
	if target != null:
		_heading = Homing.steer(_heading, global_position, target, TURN_RATE, delta)
	var from := global_position
	_speed = minf(SPEED, _speed + ACCELERATION * delta)
	var to := from + Vector2.from_angle(_heading) * _speed * delta
	var enemy := enemy_on_the_way(from, to)
	if enemy != null:
		enemy.take_hit(DAMAGE, from.x)
		_end(to)
		return
	var wall := wall_on_the_way(from, to)
	if not wall.is_empty():
		_end(wall["position"])
		return
	global_position = to
	_sprite.rotation = _heading
	_sprite.scale = _shape()
	_sprite.texture = _fly[int(_age * FLY_FPS) % FLY_FRAMES]


## Where it will be `seconds` from now if it flies on as it is; Vector2.INF once it has ended.
func position_after(seconds: float) -> Vector2:
	if _ended:
		return Vector2.INF
	return global_position + Vector2.from_angle(_heading) * _speed * seconds


## How the picture is scaled now: the closer to full speed, the more it is stretched along its flight and squeezed across it (a drop).
func _shape() -> Vector2:
	var gained := inverse_lerp(SPEED * START_SPEED_SHARE, SPEED, _speed)
	return Vector2(lerpf(1.0, MAX_STRETCH, gained), lerpf(1.0, MIN_SQUASH, gained)) * SPRITE_SCALE


## The blast ends at `at`: the burst plays there, and it is gone.
func _end(at: Vector2) -> void:
	_ended = true
	FrameAnimation.play(get_parent(), _hit, at, HIT_FPS, SPRITE_SCALE, true)
	queue_free()
