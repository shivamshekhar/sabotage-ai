class_name FallingLedge
extends Node2D
## One tile of broken one-way ledge (the "ledge_falling" tile): each falls on its own, even in a row of them. It looks like a ledge, but its light strip now and then flickers
## red and sparks spit from its crack. When the player stands on it, it holds for fall_delay seconds, shaking and flickering faster towards the end, then falls away. It stays
## gone until the player dies and is sent back to their checkpoint, when it is there again.

signal fell

# FALL_DELAY: the default, which the level editor can change tile by tile (the registry's "fall_delay"; keep them equal): seconds from the player first standing on it until it falls (it falls even if they step off again). Longer: more forgiving.
const FALL_DELAY := 0.5

# WARNING_TIME: the last seconds of the delay in which it shakes. SHAKE: how far (px) it shakes either way.
const WARNING_TIME := 0.25
const SHAKE := 2.0

# THICKNESS: how thick (px) the part that is stood on is, as for any ledge. STAND_SLACK: how far (px) from its top the player's feet may be and count as on it.
const THICKNESS := 14.0
const STAND_SLACK := 4.0

# FALL_GRAVITY: how fast it speeds up as it falls (px per second, every second). FALL_TIME: seconds it is seen falling, fading as it goes, before it is gone.
const FALL_GRAVITY := 1600.0
const FALL_TIME := 0.9

# FLICKER_GAP: the shortest and longest seconds the strip stays blue between flickers. FLICKER_TIME: how long one red flicker lasts. WARNING_RATE: red flickers a second
# while it is about to fall.
const FLICKER_GAP := Vector2(0.15, 1.1)
const FLICKER_TIME := 0.07
const WARNING_RATE := 9.0

# CRACK: where the sparks come out of the tile, from its top-left (keep in step with the crack drawn by tools/art/generate_tiles.py). SPARK_GAP: the shortest and longest
# seconds between two spits of sparks. SPARKS: how many a spit throws; SPARK_LIFE (seconds), SPARK_SPEED (px per second), SPARK_GRAVITY, SPARK_SIZE (a multiple of the
# spark picture) and SPARK_SPREAD (degrees either side of straight down).
const CRACK := Vector2(42.0, 13.0)
const SPARK_GAP := Vector2(0.25, 1.4)
const SPARKS := 9
const SPARK_LIFE := 0.4
const SPARK_SPEED := Vector2(60.0, 190.0)
const SPARK_GRAVITY := Vector2(0.0, 600.0)
const SPARK_SIZE := Vector2(0.1, 0.22)
const SPARK_SPREAD := 70.0


## What is seen of it: the tiles, their flicker and the sparks. A node of its own, so that it can sleep while far from the screen without the ledge's own clock doing so.
class Look extends Node2D:
	var picture := ""                    # the name of its tile picture; the red one adds "_red"
	var urgent := false                  # about to fall: it flickers fast
	var _tile: Sprite2D
	var _sparks: CPUParticles2D
	var _red := false
	var _until_flicker := 0.0
	var _until_spit := 0.0
	var _clock := 0.0

	func _ready() -> void:
		_tile = Sprites.make(SpriteLibrary.tile(picture), 1.0, 0, false)
		add_child(_tile)
		var preset := ParticlePreset.new()
		preset.texture = AssetPaths.effect("spark")
		preset.additive = true
		preset.explosiveness = 0.85
		preset.amount = FallingLedge.SPARKS
		preset.lifetime = FallingLedge.SPARK_LIFE
		preset.direction = Vector2.DOWN
		preset.spread = FallingLedge.SPARK_SPREAD
		preset.speed_min = FallingLedge.SPARK_SPEED.x
		preset.speed_max = FallingLedge.SPARK_SPEED.y
		preset.gravity = FallingLedge.SPARK_GRAVITY
		preset.scale_min = FallingLedge.SPARK_SIZE.x
		preset.scale_max = FallingLedge.SPARK_SIZE.y
		preset.colors = ParticlePreset.fade_gradient([Color(1.0, 0.97, 0.85, 1.0), Color(1.0, 0.6, 0.2, 1.0), Color(0.9, 0.2, 0.1, 0.0)])
		_sparks = preset.build()
		_sparks.position = FallingLedge.CRACK
		_sparks.emitting = false
		add_child(_sparks)
		_until_spit = randf_range(0.0, FallingLedge.SPARK_GAP.y)
		_until_flicker = randf_range(FallingLedge.FLICKER_GAP.x, FallingLedge.FLICKER_GAP.y)

	## True while the strip shows red.
	func is_red() -> bool:
		return _red

	## Back to blue and still.
	func reset() -> void:
		urgent = false
		_until_flicker = randf_range(FallingLedge.FLICKER_GAP.x, FallingLedge.FLICKER_GAP.y)
		_show_red(false)

	func _show_red(red: bool) -> void:
		if red == _red:
			return
		_red = red
		_tile.texture = SpriteLibrary.tile(picture + "_red" if red else picture)

	func _process(delta: float) -> void:
		_clock += delta
		if urgent:
			_show_red(fposmod(_clock * FallingLedge.WARNING_RATE, 1.0) < 0.5)
		else:
			_until_flicker -= delta
			if _until_flicker <= 0.0:
				_show_red(not _red)
				_until_flicker = FallingLedge.FLICKER_TIME if _red else randf_range(FallingLedge.FLICKER_GAP.x, FallingLedge.FLICKER_GAP.y)
		_until_spit -= delta * (3.0 if urgent else 1.0)
		if _until_spit <= 0.0:
			_until_spit = randf_range(FallingLedge.SPARK_GAP.x, FallingLedge.SPARK_GAP.y)
			_sparks.restart()
			_sparks.emitting = true


var look := Look.new()
var fall_delay := FALL_DELAY

var _home := Vector2.ZERO
var _shape := CollisionShape2D.new()
var _standing_clock := -1.0      # seconds since the player first stood on it; -1: not yet
var _falling_clock := -1.0       # seconds it has been falling; -1: not yet
var _speed := 0.0
var _player: Player


## The ledge tile in map cell (column, row), drawn as the `part` of a row of ledge: "start", "middle", "end" or "single".
func _init(column: int = 0, row: int = 0, part: String = "single") -> void:
	_home = Vector2(column, row) * Level.T
	position = _home
	look.picture = "ledge_falling_" + part


func _ready() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var rect := RectangleShape2D.new()
	rect.size = Vector2(Level.T, THICKNESS)
	_shape.shape = rect
	_shape.position = rect.size / 2.0
	_shape.one_way_collision = true
	body.add_child(_shape)
	add_child(body)
	add_child(look)


## The area it covers while it is in its place (world pixels).
func rect() -> Rect2:
	return Rect2(_home, Vector2(Level.T, THICKNESS))


## Take the values set for this tile in the level editor.
func configure(values: Dictionary) -> void:
	fall_delay = float(values.get("fall_delay", fall_delay))


## True from the moment the player has stood on it.
func is_triggered() -> bool:
	return _standing_clock >= 0.0


## True once it has given way.
func has_fallen() -> bool:
	return _falling_clock >= 0.0


## Put it back in its place, whole (the player died and is back at their checkpoint).
func restore() -> void:
	_standing_clock = -1.0
	_falling_clock = -1.0
	_speed = 0.0
	position = _home
	reset_physics_interpolation()
	modulate.a = 1.0
	visible = true
	_shape.set_deferred("disabled", false)
	look.reset()


func _physics_process(delta: float) -> void:
	_find_player()
	if has_fallen():
		_fall(delta)
		return
	if not is_triggered():
		if _stood_on():
			_standing_clock = 0.0
		return
	_standing_clock += delta
	var warning := _standing_clock >= fall_delay - WARNING_TIME
	look.urgent = warning
	position = _home + (Vector2(randf_range(-SHAKE, SHAKE), 0.0) if warning else Vector2.ZERO)
	if _standing_clock >= fall_delay:
		_falling_clock = 0.0
		position = _home
		_shape.set_deferred("disabled", true)
		fell.emit()


func _fall(delta: float) -> void:
	if not visible:
		return
	_falling_clock += delta
	_speed += FALL_GRAVITY * delta
	position.y += _speed * delta
	modulate.a = 1.0 - clampf(_falling_clock / FALL_TIME, 0.0, 1.0)
	if _falling_clock >= FALL_TIME:
		visible = false


func _find_player() -> void:
	if _player != null and is_instance_valid(_player):
		return
	_player = get_tree().get_first_node_in_group(Groups.PLAYER) as Player
	if _player != null:
		_player.died.connect(func(_cause: String) -> void: restore())


## True while the player's feet are on its top.
func _stood_on() -> bool:
	if _player == null or not _player.is_on_floor():
		return false
	var feet := _player.global_position
	var half := _player.half_width()
	return absf(feet.y - _home.y) <= STAND_SLACK and feet.x > _home.x - half and feet.x < _home.x + Level.T + half
