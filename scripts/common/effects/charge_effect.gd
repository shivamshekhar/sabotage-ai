class_name ChargeEffect
extends Node2D
## The glow a fighter gathers in a hand before a big attack, drawn in light (everything is additive) at a spot that follows the hand. Two looks:
##   BALL   a ball of energy that forms out of nothing: it swells while specks of light stream in towards it (a kamehameha),
##   BLADE  a hand that glows and crackles with lightning, more and more of it (a lightning blade).
## Tell it how far the charge has got (0 to 1) every step with follow(); at 1 it is at full strength and stays so (it pulses) until release() lets it fade.
##
##   var glow := ChargeEffect.start(get_parent(), ChargeEffect.Kind.BALL)
##   glow.follow(hand_position, charged / charge_time)

enum Kind { BALL, BLADE }

# DEPTH: the z_index of the effect: in front of the hero.
const DEPTH := 5

# FADE_TIME: seconds the glow takes to fade out after release().
const FADE_TIME := 0.18

# STEP: seconds between two pictures of the crackling (the lightning is drawn anew each time; 0.05 is 20 a second, which looks like real lightning, not smooth).
const STEP := 0.05

# PULSE_SPEED / PULSE_SIZE: how fast (radians per second) and how much (a fraction of the size) the glow breathes once it is fully charged.
const PULSE_SPEED := 30.0
const PULSE_SIZE := 0.1

# --- BALL
# BALL_START_RADIUS / BALL_RADIUS: the radius (px) of the ball when the charge starts and when it is full. BALL_CORE_SHARE: the white core as a share of the radius.
const BALL_START_RADIUS := 2.0
const BALL_RADIUS := 22.0
const BALL_CORE_SHARE := 0.55
const BALL_COLOR := Color(0.3, 0.75, 1.0)
const CORE_COLOR := Color(0.92, 1.0, 1.0)

# INFLOW_SPECKS: how many specks of light stream in. INFLOW_RADIUS: how far (px) out they start. INFLOW_RATE: how many trips to the ball a speck makes a second. SPECK_LENGTH: the length (px)
# of the streak a speck leaves. SPIN: how fast (radians per second) the stream turns round the ball.
const INFLOW_SPECKS := 16
const INFLOW_RADIUS := 64.0
const INFLOW_RATE := 1.4
const SPECK_LENGTH := 9.0
const SPIN := 2.2

# --- BLADE
# BLADE_START_RADIUS / BLADE_RADIUS: the radius (px) of the glow round the hand at the start of the charge and when it is full. BLADE_COLOR: its colour.
const BLADE_START_RADIUS := 5.0
const BLADE_RADIUS := 17.0
const BLADE_COLOR := Color(0.55, 0.78, 1.0)

# ARCS: how many bolts of lightning crackle round the hand (at the start and when full). ARC_LENGTH: how long (px) a bolt is (at the start and when full). ARC_JOINTS: how many bends it has.
# ARC_JAG: how far (px) a bend strays from a straight line.
const ARCS := Vector2i(2, 7)
const ARC_LENGTH := Vector2(10.0, 30.0)
const ARC_JOINTS := 4
const ARC_JAG := 3.5

# SOFT_TEXTURE: the picture of a soft round glow (an effect picture), which the glow is drawn with.
const SOFT_TEXTURE := "laser_orb"

var kind := Kind.BALL
var _progress := 0.0
var _clock := 0.0
var _step_clock := 0.0
var _releasing := false
var _fade := 1.0
var _soft: Texture2D
var _rng := RandomNumberGenerator.new()
var _bolts: Array[PackedVector2Array] = []      # the lightning of the picture now (BLADE)
var _phases := PackedFloat32Array()              # where each speck starts its trip (BALL)


## Start a glow of `kind` under `parent` (it is nothing until follow() puts it somewhere).
static func start(parent: Node, glow_kind: Kind) -> ChargeEffect:
	var e := ChargeEffect.new()
	e.kind = glow_kind
	parent.add_child(e)
	return e


## Put the glow at the world position `at` and say how far the charge has got (0 to 1).
func follow(at: Vector2, progress: float) -> void:
	global_position = at
	_progress = clampf(progress, 0.0, 1.0)


## Let go: it fades out and removes itself.
func release() -> void:
	_releasing = true


## True while it has not been released.
func is_held() -> bool:
	return not _releasing


func _ready() -> void:
	z_index = DEPTH
	material = Blend.additive()
	_soft = AssetPaths.effect(SOFT_TEXTURE)
	_rng.randomize()
	for i in INFLOW_SPECKS:
		_phases.append(_rng.randf())


func _process(delta: float) -> void:
	_clock += delta
	if _releasing:
		_fade -= delta / FADE_TIME
		if _fade <= 0.0:
			queue_free()
			return
	_step_clock += delta
	if _step_clock >= STEP:
		_step_clock = 0.0
		if kind == Kind.BLADE:
			_make_bolts()
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + (PULSE_SIZE * sin(_clock * PULSE_SPEED) if _progress >= 1.0 else 0.0)
	if kind == Kind.BALL:
		_draw_ball(pulse)
	else:
		_draw_blade(pulse)


func _glow(radius: float, color: Color) -> void:
	draw_texture_rect(_soft, Rect2(Vector2(-radius, -radius), Vector2(radius, radius) * 2.0), false, Color(color, color.a * _fade))


func _draw_ball(pulse: float) -> void:
	var radius := lerpf(BALL_START_RADIUS, BALL_RADIUS, _progress * _progress * (3.0 - 2.0 * _progress)) * pulse
	_glow(radius * 2.2, Color(BALL_COLOR, 0.55))
	_glow(radius * 1.25, Color(BALL_COLOR, 1.0))
	_glow(radius * BALL_CORE_SHARE * 1.6, Color(CORE_COLOR, 1.0))
	var strength := 1.0 - _progress * 0.6                       # (the stream is fainter once the ball is full)
	for i in INFLOW_SPECKS:
		var trip := fposmod(_clock * INFLOW_RATE + _phases[i], 1.0)       # 0: far out, 1: arrived
		var reach := lerpf(INFLOW_RADIUS, radius, trip)
		var angle := float(i) / INFLOW_SPECKS * TAU + _clock * SPIN + trip * 2.0
		var outer := Vector2.from_angle(angle) * reach
		var inner := Vector2.from_angle(angle) * maxf(radius, reach - SPECK_LENGTH * (1.0 - trip * 0.5))
		draw_line(outer, inner, Color(CORE_COLOR, strength * trip * _fade), 1.6)


func _draw_blade(pulse: float) -> void:
	var radius := lerpf(BLADE_START_RADIUS, BLADE_RADIUS, _progress) * pulse
	_glow(radius * 2.0, Color(BLADE_COLOR, 0.5))
	_glow(radius, Color(CORE_COLOR, 0.95))
	for bolt in _bolts:
		FlatShapes.line_strip(self, bolt, Color(BLADE_COLOR, 0.55 * _fade), 4.0)
		FlatShapes.line_strip(self, bolt, Color(CORE_COLOR, _fade), 1.5)


## New lightning for the next picture: a few jagged bolts from the middle of the hand in every direction.
func _make_bolts() -> void:
	_bolts.clear()
	var count := roundi(lerpf(ARCS.x, ARCS.y, _progress))
	var length := lerpf(ARC_LENGTH.x, ARC_LENGTH.y, _progress)
	for i in count:
		var direction := Vector2.from_angle(_rng.randf() * TAU)
		var sideways := direction.orthogonal()
		var bolt := PackedVector2Array()
		for j in ARC_JOINTS + 1:
			var along := float(j) / ARC_JOINTS
			var stray := 0.0 if j == 0 else _rng.randf_range(-ARC_JAG, ARC_JAG)
			bolt.append(direction * length * along * _rng.randf_range(0.8, 1.0) + sideways * stray)
		_bolts.append(bolt)
