class_name DroneVisual
extends Node2D
## How a searcher drone looks, put together from its skin's parts (see DroneSkin): the hull with its warning lamps (orange and blinking slowly while it searches, red and blinking
## fast once it has seen someone), the lens that slides to either side as it looks around, the turret that turns, the glow that gathers at the muzzle as it charges, and the
## spinning rotors or thruster flames of the skins that have them. Every lamp and the lens give off a soft light in their colour. The searchlight (`cone`) shines out of the muzzle. The parts overlap, drawn back to front, so none ever
## comes loose from the rest. The Drone says what to show; this only draws it.

# SEARCH_BLINK / ALERT_BLINK: seconds of one blink of the lamps while searching and once alarmed. SEARCH_LIT / ALERT_LIT: the part of a blink the lamps are on (0 to 1).
const SEARCH_BLINK := 1.2
const SEARCH_LIT := 0.7
const ALERT_BLINK := 0.2
const ALERT_LIT := 0.55

# LAMP_GLOW / EYE_GLOW: how wide the light round a lamp and round the lens is, as a multiple of its own width. Higher: a wider, softer bloom.
const LAMP_GLOW := 4.5
const EYE_GLOW := 3.2

# SEARCH_GLOW / ALERT_GLOW: the colour and (alpha) strength of that light while searching and once alarmed; it is added onto what is behind.
const SEARCH_GLOW := Color(1.0, 0.6, 0.12, 0.75)
const ALERT_GLOW := Color(1.0, 0.14, 0.16, 0.95)

# EYE_SPEED: how fast the lens slides, in socket widths per second. Higher: snappier glances.
const EYE_SPEED := 5.0

# ROTOR_FPS / FLAME_FPS: pictures per second of the spinning rotors and of the flickering flames.
const ROTOR_FPS := 24.0
const FLAME_FPS := 16.0

# CHARGE_GLOW: the size of the glow at the muzzle at the start and at the end of a charge (a multiple of the 64 px glow picture). CORE_GLOW: the white-hot middle, as a share of it.
const CHARGE_GLOW := Vector2(0.12, 0.5)
const CORE_GLOW := 0.4
const CHARGE_COLOR := Color(1.0, 0.18, 0.2)
const CORE_COLOR := Color(1.0, 0.85, 0.8)

# HURT_FLASH: seconds the drone flashes bright when hit. HURT_TINT: the colour it is multiplied by then.
const HURT_FLASH := 0.14
const HURT_TINT := Color(2.4, 2.4, 2.4)

## The searchlight under the drone; the Drone aims it (see LightCone).
var cone: LightCone

var _skin: DroneSkin
var _lamps: Sprite2D
var _halos: Node2D                 # the light round the lamps: on and off with them
var _eye_halo: Sprite2D
var _eye: Sprite2D
var _barrel: Sprite2D
var _glow: Sprite2D
var _core: Sprite2D
var _rotors: Array[Sprite2D] = []
var _flames: Array[Sprite2D] = []
var _alert := false
var _look := 0.0
var _look_wanted := 0.0
var _angle := PI / 2.0
var _clock := 0.0
var _blink_clock := 0.0
var _hurt := 0.0


func setup(skin: DroneSkin) -> void:
	_skin = skin
	cone = LightCone.new()
	cone.show_behind_parent = true
	add_child(cone)
	for at in skin.flames:
		var flame := skin.sprite("flame_1")
		flame.position = at
		add_child(flame)
		_flames.append(flame)
	add_child(skin.sprite("body"))
	for at in skin.rotors:
		var rotor := skin.sprite("rotor_1")
		rotor.position = at
		add_child(rotor)
		_rotors.append(rotor)
	_lamps = skin.sprite("lamps_orange")
	add_child(_lamps)
	_eye = skin.sprite("eye_orange")
	_eye.position = skin.eye
	add_child(_eye)
	_barrel = skin.sprite("barrel")
	_barrel.position = skin.pivot
	_barrel.rotation = _angle
	add_child(_barrel)
	var joint := skin.sprite("joint")
	joint.position = skin.pivot
	add_child(joint)
	_halos = Node2D.new()
	add_child(_halos)
	for lamp in skin.lamps:
		var halo := _halo(lamp.z, LAMP_GLOW)
		halo.position = Vector2(lamp.x, lamp.y)
		_halos.add_child(halo)
	_eye_halo = _halo(skin.eye_radius, EYE_GLOW)
	_eye_halo.position = skin.eye
	add_child(_eye_halo)
	_glow = Sprites.glow(PitHazard.glow_texture(), CHARGE_GLOW.x)
	_glow.modulate = CHARGE_COLOR
	_core = Sprites.glow(PitHazard.glow_texture(), CHARGE_GLOW.x * CORE_GLOW)
	_core.modulate = CORE_COLOR
	for g: Sprite2D in [_glow, _core]:
		g.visible = false
		add_child(g)


## A soft round light `widths` times as wide as the thing of `radius` px it surrounds.
func _halo(radius: float, widths: float) -> Sprite2D:
	var texture := PitHazard.glow_texture()
	var halo := Sprites.glow(texture, radius * 2.0 * widths / texture.get_width())
	halo.modulate = SEARCH_GLOW
	return halo


## Red and fast (true), or orange and slow (false).
func set_alert(alert: bool) -> void:
	if alert == _alert:
		return
	_alert = alert
	_blink_clock = 0.0
	_lamps.texture = _skin.texture("lamps_red" if alert else "lamps_orange")
	_eye.texture = _skin.texture("eye_red" if alert else "eye_orange")
	var light := ALERT_GLOW if alert else SEARCH_GLOW
	for halo: Sprite2D in _halos.get_children():
		halo.modulate = light
	_eye_halo.modulate = light


func is_alert() -> bool:
	return _alert


## Where the lens should look: -1 fully left, 0 ahead, 1 fully right. It slides there.
func look(side: float) -> void:
	_look_wanted = clampf(side, -1.0, 1.0)


## Turn the turret to `angle` radians (0 right, PI / 2 straight down), in the drone's own space.
func aim_turret(angle: float) -> void:
	_angle = angle
	_barrel.rotation = angle


func turret_angle() -> float:
	return _angle


## The tip of the barrel, in this node's space: where the searchlight and the laser come out.
func muzzle() -> Vector2:
	return _skin.pivot + Vector2.from_angle(_angle) * _skin.barrel_length


## How far the laser's charge has gathered at the muzzle: 0 (none) to 1 (about to fire).
func set_charge(amount: float) -> void:
	_glow.visible = amount > 0.0
	_core.visible = amount > 0.0
	if amount > 0.0:
		var size := lerpf(CHARGE_GLOW.x, CHARGE_GLOW.y, clampf(amount, 0.0, 1.0))
		_glow.position = muzzle()
		_core.position = muzzle()
		_glow.scale = Vector2.ONE * size
		_core.scale = Vector2.ONE * size * CORE_GLOW


## A flash: the drone has been hit.
func flash() -> void:
	_hurt = HURT_FLASH
	modulate = HURT_TINT


## Whether the lamps are lit at this moment of their blinking.
func lamps_lit() -> bool:
	return _lamps.visible


func _process(delta: float) -> void:
	_clock += delta
	_blink_clock += delta
	var period := ALERT_BLINK if _alert else SEARCH_BLINK
	_lamps.visible = fposmod(_blink_clock, period) < period * (ALERT_LIT if _alert else SEARCH_LIT)
	_halos.visible = _lamps.visible
	_look = move_toward(_look, _look_wanted, EYE_SPEED * delta)
	_eye.position = _skin.eye + Vector2(_look * _skin.eye_travel, 0.0)
	_eye_halo.position = _eye.position
	for rotor in _rotors:
		rotor.texture = _skin.texture("rotor_%d" % (int(_clock * ROTOR_FPS) % DroneSkin.ANIMATION_FRAMES + 1))
	for flame in _flames:
		flame.texture = _skin.texture("flame_%d" % (int(_clock * FLAME_FPS) % DroneSkin.ANIMATION_FRAMES + 1))
	if _hurt > 0.0:
		_hurt -= delta
		if _hurt <= 0.0:
			modulate = Color.WHITE
