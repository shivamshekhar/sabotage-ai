class_name LaserShot
extends Node2D
## One short bolt of laser light from a muzzle to where it ends: a white-hot core in a coloured glow, with a bright spot at both ends, that thins and fades away at once. It is
## drawn in its parent's space, so a bolt fired by something that moves stays on its muzzle. It removes itself.
##
##   LaserShot.fire(visual, muzzle_position, end_position)

# LIFE: seconds the bolt is seen.
const LIFE := 0.22

# The layers of the bolt, widest first: [width in px, colour].
const LAYERS := [
	[11.0, Color(1.0, 0.08, 0.12, 0.28)],
	[6.0, Color(1.0, 0.14, 0.18, 0.75)],
	[2.2, Color(1.0, 0.9, 0.86, 1.0)],
]

# MUZZLE_GLOW / END_GLOW: radius (px) of the bright spots where the bolt leaves and where it ends.
const MUZZLE_GLOW := 13.0
const END_GLOW := 17.0
const GLOW_COLOR := Color(1.0, 0.25, 0.25, 0.9)

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _age := 0.0


## A bolt from `from` to `to`, both in `parent`'s space.
static func fire(parent: Node, from: Vector2, to: Vector2) -> LaserShot:
	var shot := LaserShot.new()
	shot._from = from
	shot._to = to
	shot.material = Blend.additive()
	parent.add_child(shot)
	return shot


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var left := 1.0 - _age / LIFE
	for layer in LAYERS:
		var shade: Color = layer[1]
		draw_line(_from, _to, Color(shade, shade.a * left), float(layer[0]) * lerpf(0.4, 1.0, left), true)
	var glow := PitHazard.glow_texture()
	for spot in [[_from, MUZZLE_GLOW], [_to, END_GLOW]]:
		var radius := float(spot[1]) * lerpf(0.5, 1.0, left)
		draw_texture_rect(glow, Rect2((spot[0] as Vector2) - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, Color(GLOW_COLOR, GLOW_COLOR.a * left))
