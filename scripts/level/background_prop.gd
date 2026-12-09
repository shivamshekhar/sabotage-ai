class_name BackgroundProp
extends Node2D
## One small moving thing in a level's background: a ladle sliding along a crane rail, a fan turning, steam puffing out of a vent, a beacon sweeping, items riding a conveyor belt.
## The still background is a few big pictures; a prop is a small picture (already blurred like its layer, see tools/art/hall_lib.py) that is moved, turned, faded or cycled on top of it, so only that
## small part changes and the big pictures are never redrawn. LevelBackground puts a prop to sleep (no _process) while it is far from the screen, as the enemies and machines are.
##
## A prop is described by one entry of assets/levels/<id>/background/props/props.json (written by the generator of that background), see setup():
##   common   name, layer (far | mid | cables), variant (which of the layer's pictures it stands on, 0 ...), at [x, y] (the middle of its picture on that picture), picture (file in props/),
##            kind, additive (draw it as light), phase (seconds to start late, so props of one kind are not in step); and for any kind but sway: by [x, y], period (s), bob (px): it travels that
##            far and back (easing at each end), rising and falling a little (bob) as it goes: a ladle on its crane, a trolley, the drips that fall from the ladle
##   frames   frames (pictures side by side in the file), fps
##   spin     speed (radians a second)
##   sway     angle (degrees either side), period (s), pivot [x, y] (where it hangs from, from the middle of the picture)
##   slide    (a picture that travels: see `by`)
##   pulse    low, high (opacity), period (s), grow (share of size it swells by)
##   flicker  low, high (opacity), fps
##   scroll   width (px of belt it shows), speed (px a second), offset (px along the belt where this piece starts, so pieces of one belt carry on from each other): the picture repeats along it
##   rise     amount, lifetime (s), speed [min, max], direction [x, y], spread (degrees), scale [min, max], gravity [x, y], width (px the particles start along), tint [r, g, b, a]

enum Kind { FRAMES, SPIN, SWAY, SLIDE, PULSE, FLICKER, SCROLL, RISE }

# KIND_NAMES: the names a props.json entry uses for each kind of motion.
const KIND_NAMES := {"frames": Kind.FRAMES, "spin": Kind.SPIN, "sway": Kind.SWAY, "slide": Kind.SLIDE, "pulse": Kind.PULSE, "flicker": Kind.FLICKER, "scroll": Kind.SCROLL, "rise": Kind.RISE}

# DEFAULT_FPS: pictures a second of a frames prop that does not say. FLICKER_SEED: makes the flicker the same every time (no randomness in what the player sees or the tests check).
const DEFAULT_FPS := 12.0
const FLICKER_SEED := 7919

# BOB_RATE: how many times a second a sliding prop with a `bob` rises and falls.
const BOB_RATE := 1.3

# PARTICLE_TEXTURE: the soft round picture the particles of a rise prop are made of (in assets/effects/, blurred like the background).
const PARTICLE_TEXTURE := "puff"

var kind := Kind.FRAMES
var name_in_file := ""
var layer := "mid"              # which layer of the background it is part of (far, mid or cables)
var variant := 0                # which of the layer's pictures it stands on
var area := Rect2()             # everything it can ever cover, on the layer (the middle of its picture is `at`): LevelBackground wakes it while this is near the screen
var _spec: Dictionary = {}
var _sprite: Sprite2D
var _particles: CPUParticles2D
var _time := 0.0
var _scroll := 0.0
var _flicker := RandomNumberGenerator.new()
var _flicker_clock := 0.0
var _home := Vector2.ZERO       # where it stands (it travels from there if it has a `by`)


## Build the prop from its description. `props_dir` is the folder holding its picture (assets/levels/<id>/background/props/). Returns false (and says why) if the description is wrong.
func setup(spec: Dictionary, props_dir: String) -> bool:
	_spec = spec
	name_in_file = str(spec.get("name", ""))
	if not KIND_NAMES.has(str(spec.get("kind", ""))):
		push_error("BackgroundProp %s: unknown kind '%s'" % [name_in_file, spec.get("kind", "")])
		return false
	kind = KIND_NAMES[str(spec["kind"])]
	layer = str(spec.get("layer", "mid"))
	variant = int(spec.get("variant", 0))
	var at := _vec(spec.get("at", [0, 0]))
	position = Vector2(variant * LevelBackground.TILE_W, 0.0) + at
	_time = float(spec.get("phase", 0.0))
	if kind == Kind.RISE:
		_build_particles()
	else:
		var path := props_dir + str(spec.get("picture", name_in_file)) + ".png"
		var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
		if texture == null:
			push_error("BackgroundProp %s: no picture %s" % [name_in_file, path])
			return false
		_build_sprite(texture)
	_flicker.seed = FLICKER_SEED + variant * 31 + int(at.x)
	_home = position
	area = _reach()
	_apply(0.0)
	return true


## Run (awake) or hold still (asleep). An asleep prop keeps the picture it had.
func set_awake(awake: bool) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	_time += delta
	_apply(delta)


func _build_sprite(texture: Texture2D) -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.texture_filter = Sprites.SMOOTH
	if bool(_spec.get("additive", false)):
		_sprite.material = Blend.additive()
	var frames := int(_spec.get("frames", 1))
	if kind == Kind.FRAMES and frames > 1:
		_sprite.hframes = frames
	if kind == Kind.SCROLL:
		var width := float(_spec.get("width", texture.get_width()))
		_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_sprite.region_enabled = true
		_sprite.region_rect = Rect2(0.0, 0.0, width, texture.get_height())
	if kind == Kind.SWAY:
		var pivot := _vec(_spec.get("pivot", [0, 0]))
		_sprite.offset = -pivot           # (the node is the hinge: the picture hangs from it)
		position += pivot
	add_child(_sprite)


func _build_particles() -> void:
	var preset := ParticlePreset.new()
	preset.texture = AssetPaths.effect(PARTICLE_TEXTURE)
	preset.amount = int(_spec.get("amount", 8))
	preset.lifetime = float(_spec.get("lifetime", 2.0))
	preset.one_shot = false
	preset.explosiveness = 0.0
	preset.direction = _vec(_spec.get("direction", [0, -1]))
	preset.spread = float(_spec.get("spread", 20.0))
	var speed := _vec(_spec.get("speed", [10, 30]))
	preset.speed_min = speed.x
	preset.speed_max = speed.y
	var sizes := _vec(_spec.get("scale", [0.3, 0.6]))
	preset.scale_min = sizes.x
	preset.scale_max = sizes.y
	preset.gravity = _vec(_spec.get("gravity", [0, 0]))
	preset.additive = bool(_spec.get("additive", false))
	preset.world_space = false          # (they are part of the layer: they scroll with it)
	var tint := _spec.get("tint", [1, 1, 1, 1]) as Array
	var color := Color(float(tint[0]), float(tint[1]), float(tint[2]), float(tint[3]))
	preset.colors = ParticlePreset.fade_gradient([Color(color, 0.0), color, Color(color, 0.0)])
	preset.random_angle = true
	var width := float(_spec.get("width", 0.0))
	if width > 0.0:
		preset.emission_points = PackedVector2Array([Vector2(-width / 2.0, 0.0), Vector2.ZERO, Vector2(width / 2.0, 0.0)])
	_particles = preset.build()
	add_child(_particles)
	_particles.preprocess = preset.lifetime          # (it is already in full flow when first seen)


func _apply(delta: float) -> void:
	match kind:
		Kind.FRAMES:
			_sprite.frame = int(_time * float(_spec.get("fps", DEFAULT_FPS))) % maxi(1, _sprite.hframes)
		Kind.SPIN:
			_sprite.rotation = _time * float(_spec.get("speed", 1.0))
		Kind.SWAY:
			var period := float(_spec.get("period", 4.0))
			rotation = deg_to_rad(float(_spec.get("angle", 5.0))) * sin(_time * TAU / period)
		Kind.SLIDE:
			pass                      # (it only travels, below)
		Kind.PULSE:
			var low := float(_spec.get("low", 0.5))
			var high := float(_spec.get("high", 1.0))
			var wave := 0.5 + 0.5 * sin(_time * TAU / float(_spec.get("period", 2.0)))
			_sprite.modulate.a = lerpf(low, high, wave)
			_sprite.scale = Vector2.ONE * (1.0 + float(_spec.get("grow", 0.0)) * wave)
		Kind.FLICKER:
			_flicker_clock += delta
			if _flicker_clock >= 1.0 / float(_spec.get("fps", 12.0)):
				_flicker_clock = 0.0
				_sprite.modulate.a = _flicker.randf_range(float(_spec.get("low", 0.2)), float(_spec.get("high", 1.0)))
		Kind.SCROLL:
			_scroll = fmod(_scroll + float(_spec.get("speed", 40.0)) * delta, float(_sprite.texture.get_width()))
			_sprite.region_rect.position.x = fposmod(float(_spec.get("offset", 0.0)) - _scroll, float(_sprite.texture.get_width()))
		Kind.RISE:
			pass
	if _spec.has("by"):
		var period := float(_spec.get("period", 10.0))
		var along := 0.5 - 0.5 * cos(_time * TAU / period)        # 0 to 1 and back, easing at each end
		position = _home + _vec(_spec["by"]) * along
		if _sprite != null:
			_sprite.position.y = -float(_spec.get("bob", 0.0)) * sin(_time * TAU * BOB_RATE)


## Everything the prop can cover, on its layer: its picture, and as far as its motion takes it.
func _reach() -> Rect2:
	var size := Vector2(40.0, 40.0)
	if _sprite != null:
		size = _sprite.get_rect().size
		if kind == Kind.FRAMES:
			size.x /= maxf(1.0, float(_sprite.hframes))
		if kind == Kind.SCROLL:
			size = Vector2(float(_spec.get("width", size.x)), size.y)
	var rect := Rect2(position - size / 2.0, size)
	match kind:
		Kind.SWAY, Kind.SPIN:
			rect = Rect2(position - Vector2.ONE * size.length() / 2.0, Vector2.ONE * size.length())
		Kind.PULSE:
			rect = rect.grow(size.x * float(_spec.get("grow", 0.0)))
		Kind.RISE:
			var speed := _vec(_spec.get("speed", [10, 30]))
			var life := float(_spec.get("lifetime", 2.0))
			var gravity := _vec(_spec.get("gravity", [0, 0]))
			var travel := speed.y * life + 0.5 * gravity.length() * life * life
			rect = Rect2(position, Vector2.ZERO).grow(travel + float(_spec.get("width", 0.0)) / 2.0 + 40.0)
	if _spec.has("by"):
		rect = rect.merge(Rect2(rect.position + _vec(_spec["by"]), rect.size)).grow(float(_spec.get("bob", 0.0)))
	return rect


static func _vec(value: Variant) -> Vector2:
	var list := value as Array
	return Vector2(float(list[0]), float(list[1]))
