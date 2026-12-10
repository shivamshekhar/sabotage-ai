class_name BackgroundProp
extends Node2D
## One small moving thing in a level's background: a ladle sliding along a crane rail, a fan turning, steam puffing out of a vent, a beacon sweeping, items riding a conveyor belt.
## The still background is a few big pictures; a prop is a small picture (already blurred like its layer, see tools/art/hall_lib.py) that is moved, turned, faded or cycled on top of it, so only that
## small part changes and the big pictures are never redrawn. LevelBackground puts a prop to sleep (hidden, no _process) while it is far from the screen, as the enemies and machines are, and keeps it at the
## repeat of its layer nearest the camera, so that it is drawn once.
##
## A prop is described by one entry of assets/levels/<id>/background/props/props.json (written by the generator of that background), see setup():
##   common   name, layer (far | mid | cables), variant (which of the layer's pictures it stands on, 0 ...), at [x, y] (the middle of its picture on that picture), picture (file in props/),
##            kind, additive (draw it as light), phase (seconds to start late, so props of one kind are not in step); and for any kind but sway: by [x, y], period (s), bob (px): it travels that
##            far and back (easing at each end), rising and falling a little (bob) as it goes: a ladle on its crane, a trolley, the drips that fall from the ladle
##   frames   frames (pictures side by side in the file), fps
##   spin     speed (radians a second)
##   sweep    something that turns round a vertical axis, seen from the side: its picture (pointing right) shortens to nothing as it points at or away from the viewer and swings out on the other side.
##            speed (radians a second) turns it round and round (a searchlight beam: its picture is the beam, the lamp is the middle of its left edge; dim: its lowest opacity, brighter while it comes
##            towards the viewer; a beam fades out while it is nearly end-on); or range [from, to] (degrees, 0 = pointing right, 180 = left) and period (s) swings it to and fro (a robot arm: with pivot [x, y] from the middle of its picture, to turn
##            about its base, and dim 1 so that it does not fade)
##   sway     angle (degrees either side), period (s), pivot [x, y] (where it hangs from, from the middle of the picture)
##   slide    (a picture that travels: see `by`)
##   pulse    low, high (opacity), period (s), grow (share of size it swells by)
##   flicker  low, high (opacity), fps
##   scroll   width (px of belt it shows), speed (px a second), offset (px along the belt where this piece starts, so pieces of one belt carry on from each other): the picture repeats along it
##   linkage  a jointed arm turning round a vertical axis (a robot arm), seen from the side, made of parts instead of one picture so that nothing gets paper thin when it is end-on: joints [[x, y], ...]
##            (px right and up from the base joint, with the arm pointing right), parts: {"link": [a, b], "length", "picture"} (a picture of a rod `length` px long, as long as the link at full reach, stretched between the
##            two joints: it gets shorter, not thinner), {"joint": i, "offset": [x, y] (px, down is +y), "picture"} (a picture that hangs on a joint: a disc, a gripper); the parts are drawn in order.
##            Turned like a sweep: range [from, to] (degrees) and period (s); `at` is the base joint.
##   rise     amount, lifetime (s), speed [min, max], direction [x, y], spread (degrees), scale [min, max], gravity [x, y], width (px the particles start along), tint [r, g, b, a];
##            texture (the picture of assets/effects/ they are made of: puff, a soft puff, by default; spark_blue for sparks), explosiveness (0 steady, towards 1 in bursts)

enum Kind { FRAMES, SPIN, SWAY, SLIDE, PULSE, FLICKER, SCROLL, RISE, SWEEP, LINKAGE }

# KIND_NAMES: the names a props.json entry uses for each kind of motion.
const KIND_NAMES := {"frames": Kind.FRAMES, "spin": Kind.SPIN, "sweep": Kind.SWEEP, "linkage": Kind.LINKAGE, "sway": Kind.SWAY, "slide": Kind.SLIDE, "pulse": Kind.PULSE, "flicker": Kind.FLICKER, "scroll": Kind.SCROLL, "rise": Kind.RISE}

# DEFAULT_FPS: pictures a second of a frames prop that does not say. FLICKER_SEED: makes the flicker the same every time (no randomness in what the player sees or the tests check).
const DEFAULT_FPS := 12.0
const FLICKER_SEED := 7919

# END_ON_FADE: a light beam (a sweep that is drawn as light) fades out while its picture is narrower than this (a share of its full width), as it turns to point at or away from the viewer.
const END_ON_FADE := 0.4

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
var _joints: Array[Vector2] = []       # a linkage: its joints as they are at full reach (right, up)
var _parts: Array[Dictionary] = []     # a linkage: {"sprite": Sprite2D, "link": [a, b] or "joint": i, "offset": Vector2}
var _particles: CPUParticles2D
var _time := 0.0
var _scroll := 0.0
var _flicker := RandomNumberGenerator.new()
var _flicker_clock := 0.0
var _home := Vector2.ZERO       # where it stands on its layer's first picture (it travels from there if it has a `by`)
var _shift := Vector2.ZERO      # how far it has been moved to the repeat of the layer nearest the camera (see shift_to())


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
	elif kind == Kind.LINKAGE:
		if not _build_linkage(props_dir):
			return false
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


## Stand at the repeat of the layer that is `shift` (a multiple of the layer's repeat size) from the first one: the layers repeat sideways and up and down, but a prop is drawn once, where the
## camera is (a copy of every prop for every repeat of the layer would cost many times more).
func shift_to(shift: Vector2) -> void:
	_shift = shift
	position = _home + _shift


## Run (awake) or be hidden and still (asleep).
func set_awake(awake: bool) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED
	visible = awake                    # (an asleep prop is also hidden: it is not on the screen, and a hidden thing costs the renderer nothing)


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
	if kind == Kind.SWEEP:
		if _spec.has("pivot"):
			var hinge := _vec(_spec["pivot"])
			_sprite.offset = -hinge
			position += hinge
		else:
			_sprite.offset = Vector2(texture.get_width() / 2.0, 0.0)      # (the lamp is the middle of the picture's left edge: the node is there, and the beam goes out from it)
	if kind == Kind.SWAY:
		var pivot := _vec(_spec.get("pivot", [0, 0]))
		_sprite.offset = -pivot           # (the node is the hinge: the picture hangs from it)
		position += pivot
	add_child(_sprite)


## A linkage: a sprite for each part (see the header). Returns false (and says why) if a picture is missing.
func _build_linkage(props_dir: String) -> bool:
	for joint: Array in _spec.get("joints", []):
		_joints.append(Vector2(float(joint[0]), -float(joint[1])))          # (screen coordinates: y down)
	for part: Dictionary in _spec.get("parts", []):
		var path := props_dir + str(part.get("picture", "")) + ".png"
		var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
		if texture == null:
			push_error("BackgroundProp %s: no picture %s" % [name_in_file, path])
			return false
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.texture_filter = Sprites.SMOOTH
		add_child(sprite)
		var entry := {"sprite": sprite}
		if part.has("link"):
			entry["link"] = part["link"]
			entry["length"] = maxf(float(part.get("length", texture.get_width())), 1.0)
		else:
			entry["joint"] = int(part.get("joint", 0))
			entry["offset"] = _vec(part.get("offset", [0, 0]))
		_parts.append(entry)
	return true


func _build_particles() -> void:
	var preset := ParticlePreset.new()
	preset.texture = AssetPaths.effect(str(_spec.get("texture", PARTICLE_TEXTURE)))
	preset.amount = int(_spec.get("amount", 8))
	preset.lifetime = float(_spec.get("lifetime", 2.0))
	preset.one_shot = false
	preset.explosiveness = float(_spec.get("explosiveness", 0.0))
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
		Kind.SWEEP:
			var angle := _time * float(_spec.get("speed", 2.0))
			if _spec.has("range"):
				var turn := _vec(_spec["range"])
				angle = deg_to_rad(lerpf(turn.x, turn.y, 0.5 - 0.5 * cos(_time * TAU / float(_spec.get("period", 6.0)))))       # (to and fro, slowing at each end)
			_sprite.scale.x = cos(angle)                                   # (turning round a vertical axis, seen from the side: the beam's length shows as the cosine)
			_sprite.modulate.a = lerpf(float(_spec.get("dim", 0.35)), 1.0, 0.5 + 0.5 * sin(angle))
			if bool(_spec.get("additive", false)):
				_sprite.modulate.a *= smoothstep(0.0, END_ON_FADE, absf(_sprite.scale.x))        # (a beam of light that points at or away from the viewer is not a bright thin line: it fades out)
		Kind.LINKAGE:
			_pose_linkage(deg_to_rad(lerpf(_vec(_spec["range"]).x, _vec(_spec["range"]).y, 0.5 - 0.5 * cos(_time * TAU / float(_spec.get("period", 6.0))))))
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
		position = _home + _shift + _vec(_spec["by"]) * along
		if _sprite != null:
			_sprite.position.y = -float(_spec.get("bob", 0.0)) * sin(_time * TAU * BOB_RATE)


## Put the parts of a linkage where the arm is when it has turned `angle` (0 = pointing right) round its vertical axis: the joints go where they are seen from the side (the cosine of the angle
## shortens their distances from the base), a link is stretched and turned between its two joints, and what hangs on a joint hangs there at its full size.
func _pose_linkage(angle: float) -> void:
	var turned: Array[Vector2] = []
	for joint in _joints:
		turned.append(Vector2(joint.x * cos(angle), joint.y))
	for part in _parts:
		var sprite := part["sprite"] as Sprite2D
		if part.has("link"):
			var a := turned[int(part["link"][0])]
			var b := turned[int(part["link"][1])]
			sprite.position = (a + b) / 2.0
			sprite.rotation = (b - a).angle()
			sprite.scale = Vector2(maxf((b - a).length() / float(part["length"]), 0.001), 1.0)       # (shorter, never thinner)
		else:
			sprite.position = turned[int(part["joint"])] + (part["offset"] as Vector2)


## Everything the prop can cover, on the first picture of its layer: its picture, and as far as its motion takes it.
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
		Kind.LINKAGE:
			var reach := 0.0
			for joint in _joints:
				reach = maxf(reach, joint.length())
			reach += 60.0                                      # (and what hangs on its joints)
			rect = Rect2(position - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)
		Kind.SWEEP:
			rect = Rect2(position - Vector2(size.x, size.y / 2.0), Vector2(size.x * 2.0, size.y))      # (it reaches out to both sides)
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
