class_name FlameJet
extends Node2D
## A flamethrower hose (the "flame_jet" tile): a manifold bolted to a floor, a ceiling or a wall with three outlets, each of which shoots a jet of flame at fixed intervals. It is off for a
## while, its outlets glow for a moment to warn (WARN_TIME), then the three jets burn for a while, and so on. A player who touches a jet is hurt at once (HIT_DAMAGE) and catches fire (Player.apply_burn(): the lava ball's
## burning, after that); enemies are not hurt. The tile's picture has the outlets pointing up; the tile is turned like spikes (180 degrees: hangs from a ceiling and shoots down, 90 or 270: on a wall).
## A jet stops at the first wall, ledge or ceiling in its way (see measure()): it ends there, burns only as far, and the flame rolls out along what it meets (a picture of its own, flame_splash_1 ...).
## A level sets ON_TIME, OFF_TIME and a DELAY (a start offset, so a row of hoses need not burn together) for each one in the level editor.

# TILE: tile size in pixels; must match Level.T.
const TILE := 70

# JET_X: where the three outlets are across the tile (px). NOZZLE_Y: how far down the tile the outlets end. Keep both in step with tools/art/generate_flame_jet.py.
const JET_X: Array[float] = [16.0, 35.0, 54.0]
const NOZZLE_Y := 46.0

# FLAME_LENGTH: how far the flame picture reaches from the outlets (px; the picture's height: four and a half tiles). HURT_SHARE: how much of a jet's length burns: a little less,
# because the tip is thin and fading. HURT_HALF_WIDTH: half the width (px) of what burns round each jet. Bigger: harsher.
const FLAME_LENGTH := 320.0
const HURT_SHARE := 0.9
const HURT_HALF_WIDTH := 8.0

# SPLITS: where (px across the picture) the flame picture is cut into the parts of its three jets, so that each jet can be shortened by what is in its way.
# MEASURE_STEP: how far apart (px) the places are that measure() looks at along a jet. MIN_LENGTH: the shortest a jet can be.
const SPLITS: Array[float] = [0.0, 25.5, 44.5, 70.0]
const MEASURE_STEP := 4.0
const MIN_LENGTH := 8.0

# ON_TIME / OFF_TIME: the default seconds the jets burn and the seconds they are off (the level editor sets them for each hose). WARN_TIME: seconds the outlets glow before the jets
# start. Longer: more time to see it coming.
const ON_TIME := 2.0
const OFF_TIME := 2.0
const WARN_TIME := 0.3

# FRAMES / FPS: the flame's pictures (flame_jet_1 ...: they loop without a join) and how many a second are shown: at 24 the bands of heat in them run up a jet at about 500 px a second.
# GROW_TIME: seconds the jets take to shoot out to full length; FADE_TIME: to die down at the end. PILOT_SCALE: how long the jets are while they only glow (a multiple of the full length).
# FLICKER: how much the length of a jet changes as it burns (a share); FLICKER_SPEED: how fast (radians a second).
const FRAMES := 8
const FPS := 24.0
const GROW_TIME := 0.06
const FADE_TIME := 0.12
const PILOT_SCALE := 0.14
const FLICKER := 0.06
const FLICKER_SPEED := 46.0

# GLOW_SIZE: the size (a multiple of the 64 px soft round light) of the glow at an outlet; GLOW_COLOR: its colour. GLOW_PULSE: how fast it pulses while the outlet warns (radians a second).
# While the jets burn it flickers with the flame: GLOW_FLUTTER is how much (a share) and GLOW_FLUTTER_SPEED how fast (radians a second).
const GLOW_SIZE := 0.42
const GLOW_COLOR := Color(1.0, 0.72, 0.38)
const GLOW_PULSE := 24.0
const GLOW_FLUTTER := 0.18
const GLOW_FLUTTER_SPEED := 38.0
const GLOW_TEXTURE_SIZE := 64

# SPLASH_FRAMES: the pictures of the flame that rolls out along what a jet meets (flame_splash_1 ...). SPLASH_WIDTH: how wide (px) one is: it reaches either side of where its jet lands.
const SPLASH_FRAMES := 8
const SPLASH_WIDTH := 90.0

# HIT_DAMAGE: the health points taken off at once by touching a jet (again each time the player may be hurt again: Player.take_damage() ignores a hit during the moments after one).
const HIT_DAMAGE := 10

# BURN_TICKS / BURN_POINTS: what catching fire does after that: the lava ball's 16 ticks of 1 point of health (DamageOverTime). Standing in the flames starts it again once it has run out.
const BURN_TICKS := 16
const BURN_POINTS := 1.0

enum Phase { OFF, WARN, ON }

## The phase it is in now, and how long it has been in it and how long it still has.
var phase := Phase.OFF
var phase_time := 0.0
var time_left := 0.0

## What a level may set for each hose (see configure()).
var on_time := ON_TIME
var off_time := OFF_TIME
var delay := 0.0

## How far each of the three jets reaches (px from its outlet): FLAME_LENGTH, or less where something is in the way (see measure()).
var lengths: Array[float] = [FLAME_LENGTH, FLAME_LENGTH, FLAME_LENGTH]

## What is seen of it: a node of its own, so that it can sleep while far from the screen without the burning doing so.
var look: Look

var _clock := 0.0
var _area: Area2D
var _shapes: Array[CollisionShape2D] = []


## The picture and the flames, their glow at the outlets and the flame that rolls along what a jet meets.
class Look extends Node2D:
	static var _glow_texture: GradientTexture2D

	var jet: FlameJet
	var flames: Array[Sprite2D] = []            # one for each jet (a part of the flame picture each, so that each can end where something is in its way)
	var glows: Array[Sprite2D] = []
	var splashes: Array[Sprite2D] = []
	var _clock := 0.0
	var _flicker_phase := randf() * TAU

	## A soft round light, made once.
	static func glow_texture() -> GradientTexture2D:
		if _glow_texture == null:
			var gradient := Gradient.new()
			gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
			_glow_texture = GradientTexture2D.new()
			_glow_texture.gradient = gradient
			_glow_texture.fill = GradientTexture2D.FILL_RADIAL
			_glow_texture.fill_from = Vector2(0.5, 0.5)
			_glow_texture.fill_to = Vector2(1.0, 0.5)
			_glow_texture.width = FlameJet.GLOW_TEXTURE_SIZE
			_glow_texture.height = FlameJet.GLOW_TEXTURE_SIZE
		return _glow_texture

	func _ready() -> void:
		var hose := Sprite2D.new()
		hose.texture = SpriteLibrary.tile("flame_hose")
		hose.centered = false
		add_child(hose)
		for i in FlameJet.JET_X.size():
			var part := Sprite2D.new()
			part.centered = false
			part.region_enabled = true
			part.z_index = 2
			part.texture = AssetPaths.flame_jet(1)
			part.visible = false
			add_child(part)
			flames.append(part)
			var glow := Sprite2D.new()
			glow.texture = glow_texture()
			glow.material = Blend.additive()
			glow.position = Vector2(FlameJet.JET_X[i], FlameJet.NOZZLE_Y)
			glow.scale = Vector2.ONE * FlameJet.GLOW_SIZE
			glow.modulate = FlameJet.GLOW_COLOR
			glow.visible = false
			add_child(glow)
			glows.append(glow)
			var splash := Sprite2D.new()
			splash.texture = AssetPaths.flame_splash(1)
			splash.centered = false
			splash.offset = Vector2(-FlameJet.SPLASH_WIDTH / 2.0, 0.0)        # (its top edge is the surface the jet meets)
			splash.z_index = 3
			splash.visible = false
			add_child(splash)
			splashes.append(splash)
		fit()

	## Cut every jet's picture to the room it has, and put the flame that rolls along a surface where the jet ends (called when the jets have been measured).
	func fit() -> void:
		for i in flames.size():
			var x0 := FlameJet.SPLITS[i]
			var length := jet.lengths[i]
			flames[i].region_rect = Rect2(x0, FlameJet.FLAME_LENGTH - length, FlameJet.SPLITS[i + 1] - x0, length)
			flames[i].position = Vector2(x0, FlameJet.NOZZLE_Y)
			flames[i].offset = Vector2(0.0, -length)                      # (so that the jet grows from its outlet)
			splashes[i].position = Vector2(FlameJet.JET_X[i], FlameJet.NOZZLE_Y - length)

	func _process(delta: float) -> void:
		_clock += delta
		var warn := jet.phase == FlameJet.Phase.WARN
		var burning := jet.phase == FlameJet.Phase.ON
		for i in glows.size():
			var glow := glows[i]
			glow.visible = warn or burning
			if warn:
				glow.modulate.a = 0.55 + 0.45 * sin(jet.phase_time * FlameJet.GLOW_PULSE)
				glow.scale = Vector2.ONE * FlameJet.GLOW_SIZE * 0.8
			else:
				var flutter := sin(_clock * FlameJet.GLOW_FLUTTER_SPEED + i * 2.1)
				glow.scale = Vector2.ONE * FlameJet.GLOW_SIZE * (1.0 + FlameJet.GLOW_FLUTTER * flutter)
				glow.modulate.a = 0.85 + 0.15 * flutter
		var shown := warn or burning
		var step := int((jet.phase_time + jet.delay) * FlameJet.FPS)
		var grown := 1.0
		var fade := 1.0
		if warn:
			grown = FlameJet.PILOT_SCALE
			fade = 0.6 + 0.4 * sin(jet.phase_time * FlameJet.GLOW_PULSE * 0.7)
		elif burning:
			grown = lerpf(FlameJet.PILOT_SCALE, 1.0, clampf(jet.phase_time / FlameJet.GROW_TIME, 0.0, 1.0)) * (1.0 + FlameJet.FLICKER * sin(_clock * FlameJet.FLICKER_SPEED + _flicker_phase))
			fade = clampf(jet.time_left / FlameJet.FADE_TIME, 0.0, 1.0)
		for i in flames.size():
			flames[i].visible = shown
			if shown:
				flames[i].texture = AssetPaths.flame_jet(1 + step % FlameJet.FRAMES)
				flames[i].scale = Vector2(1.0, grown)
				flames[i].modulate.a = fade
			var meets: bool = jet.lengths[i] < FlameJet.FLAME_LENGTH - 1.0
			var rolling: bool = burning and meets
			splashes[i].visible = rolling
			if rolling:
				splashes[i].texture = AssetPaths.flame_splash(1 + (step + i * 3) % FlameJet.SPLASH_FRAMES)          # (the three do not flicker alike)
				splashes[i].scale = Vector2(clampf(grown, 0.0, 1.0), 1.0)
				splashes[i].modulate.a = fade


## A hose in map cell (column, row), turned `degrees` clockwise in its tile (the flame and what burns turn with it).
func _init(column: int = 0, row: int = 0, degrees: int = 0) -> void:
	var corner := Vector2(column * TILE, row * TILE)
	transform = Geom.turned_about(corner + Vector2(TILE, TILE) / 2.0, degrees) * Transform2D(0.0, corner)
	z_index = 1


## Take the values set for this hose in the level editor (see the registry entry of the tile).
func configure(values: Dictionary) -> void:
	on_time = maxf(0.1, float(values.get("on_time", on_time)))
	off_time = maxf(0.0, float(values.get("off_time", off_time)))
	delay = float(values.get("delay", delay))


func _ready() -> void:
	look = Look.new()
	look.jet = self
	add_child(look)
	_area = Area2D.new()
	for x in JET_X:
		var shape := CollisionShape2D.new()
		shape.shape = RectangleShape2D.new()
		_area.add_child(shape)
		_shapes.append(shape)
	add_child(_area)
	_fit_shapes()
	_set_phase()


## Shorten every jet to the room it has: `blocks` is a Callable that says whether a world point is inside a wall, a ledge or anything else a flame cannot pass (Level.blocks_flame()). It looks
## along each jet from its outlet, MEASURE_STEP px at a time, and a jet that finds something ends just before it. What is in a level does not move, so this is done once.
func measure(blocks: Callable) -> void:
	var along := transform.basis_xform(Vector2.UP).normalized()
	for i in JET_X.size():
		var outlet := transform * Vector2(JET_X[i], NOZZLE_Y)
		var length := FLAME_LENGTH
		var d := MEASURE_STEP
		while d <= FLAME_LENGTH:
			if blocks.call(outlet + along * d):
				length = maxf(MIN_LENGTH, d - MEASURE_STEP * 0.5)
				break
			d += MEASURE_STEP
		lengths[i] = length
	if look != null:
		look.fit()
	_fit_shapes()


func _fit_shapes() -> void:
	for i in _shapes.size():
		var burning := lengths[i] * HURT_SHARE
		(_shapes[i].shape as RectangleShape2D).size = Vector2(2.0 * HURT_HALF_WIDTH, burning)
		_shapes[i].position = Vector2(JET_X[i], NOZZLE_Y - burning / 2.0)


## The world rectangle the picture and the flames can be in (a level lets the picture sleep while this is far from the screen).
func reach() -> Rect2:
	return transform * Rect2(0.0, NOZZLE_Y - FLAME_LENGTH, TILE, FLAME_LENGTH + TILE - NOZZLE_Y)


## The world rectangles of the three jets that burn (while the jets are on).
func jet_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i in JET_X.size():
		var burning := lengths[i] * HURT_SHARE
		out.append(transform * Rect2(JET_X[i] - HURT_HALF_WIDTH, NOZZLE_Y - burning, 2.0 * HURT_HALF_WIDTH, burning))
	return out


## True while the jets burn.
func is_on() -> bool:
	return phase == Phase.ON


func _physics_process(delta: float) -> void:
	_clock += delta
	_set_phase()
	if phase != Phase.ON:
		return
	for body in _area.get_overlapping_bodies():
		if body is Player:
			var player := body as Player
			player.take_damage(HIT_DAMAGE, reach().get_center().x, false, Player.SOFT_KNOCKBACK)       # (ignored while the player may not be hurt again)
			if not player.is_burning():
				player.apply_burn(BURN_TICKS, BURN_POINTS)


## Work out which phase the clock says, how long it has lasted and how long it has left.
func _set_phase() -> void:
	var cycle := off_time + WARN_TIME + on_time
	var t := fposmod(_clock + delay, cycle)
	if t < off_time:
		phase = Phase.OFF
		phase_time = t
		time_left = off_time - t
	elif t < off_time + WARN_TIME:
		phase = Phase.WARN
		phase_time = t - off_time
		time_left = off_time + WARN_TIME - t
	else:
		phase = Phase.ON
		phase_time = t - off_time - WARN_TIME
		time_left = cycle - t
