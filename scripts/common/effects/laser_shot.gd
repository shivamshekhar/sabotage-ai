class_name LaserShot
extends Node2D
## One short bolt of laser light from a muzzle to where it ends: a white-hot core in a coloured glow, with a bright spot at both ends. It stays at full strength for a moment, so it
## can be seen, then thins and fades away. It is drawn in its parent's space, so a bolt fired by something that moves stays on its muzzle. Given the
## thing it struck, its end stays on that spot of it while it is seen and burns there (LaserImpact). It removes itself.
##
##   LaserShot.fire(visual, muzzle_position, end_position)
##   LaserShot.fire(visual, muzzle_position, hit_position, player)      # struck: the end follows the player, with a burn there

# HOLD: seconds the bolt stays at full strength. FADE: seconds it then takes to fade away. LIFE: all the time it is seen. Longer: easier to see (a drone holds still for LIFE
# as it fires, see Drone.FIRE_TIME). The harm is done the moment it is fired; the light that lingers does none.
const HOLD := 0.3
const FADE := 0.25
const LIFE := HOLD + FADE

# FOLLOW_REACH: the furthest (px) the end follows what it struck from where it hit; beyond that (a respawn at a checkpoint) it stays where it was.
const FOLLOW_REACH := 180.0

# The layers of the bolt, widest first: [width in px, colour].
const LAYERS := [
	[18.0, Color(1.0, 0.08, 0.12, 0.3)],
	[10.0, Color(1.0, 0.14, 0.18, 0.8)],
	[4.0, Color(1.0, 0.9, 0.86, 1.0)],
]

# MUZZLE_GLOW / END_GLOW: radius (px) of the bright spots where the bolt leaves and where it ends.
const MUZZLE_GLOW := 18.0
const END_GLOW := 24.0
const GLOW_COLOR := Color(1.0, 0.25, 0.25, 0.9)

static var _line: GlowLine          # the layers as one (made once; no new geometry at each redraw, see GlowLine)

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _age := 0.0
var _target: Node2D                 # what was struck (none: the bolt ended on a wall or in the air)
var _on_target := Vector2.ZERO      # where it was struck, in its own space
var _struck_at := Vector2.ZERO      # and in the world
var _impact: LaserImpact


## A bolt from `from` to `to`, both in `parent`'s space; `target` is what it struck there, if anything.
static func fire(parent: Node, from: Vector2, to: Vector2, target: Node2D = null) -> LaserShot:
	var shot := LaserShot.new()
	shot._from = from
	shot._to = to
	shot.material = Blend.additive()
	shot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	parent.add_child(shot)
	if target != null:
		shot._burn_into(target)
	return shot


## Where the bolt ends now, in the world.
func end_position() -> Vector2:
	return (get_parent() as Node2D).to_global(_to)


func _burn_into(target: Node2D) -> void:
	_target = target
	_struck_at = end_position()
	_on_target = target.to_local(_struck_at)
	_impact = LaserImpact.new()
	add_child(_impact)
	_place_impact()


func _place_impact() -> void:
	_impact.position = _to
	_impact.face((get_parent() as Node2D).to_global(_from) - end_position())
	_impact.show_strength(strength())


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	if _impact != null:
		if is_instance_valid(_target):
			var now := _target.to_global(_on_target)
			if now.distance_to(_struck_at) <= FOLLOW_REACH:
				_to = (get_parent() as Node2D).to_local(now)
		_place_impact()
	queue_redraw()


## How strong the bolt is now: 1 while it holds, then down to 0 over FADE.
func strength() -> float:
	return clampf((LIFE - _age) / FADE, 0.0, 1.0)


func _draw() -> void:
	var left := strength()
	if _line == null:
		_line = GlowLine.new(LAYERS)
	_line.draw(self, PackedVector2Array([_from, _to]), left, lerpf(0.4, 1.0, left))
	var glow := PitHazard.glow_texture()
	for spot in [[_from, MUZZLE_GLOW], [_to, END_GLOW]]:
		var radius := float(spot[1]) * lerpf(0.5, 1.0, left)
		draw_texture_rect(glow, Rect2((spot[0] as Vector2) - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, Color(GLOW_COLOR, GLOW_COLOR.a * left))
