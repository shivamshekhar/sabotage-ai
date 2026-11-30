class_name LightCone
extends Node2D
## A cone of light from a lamp, such as a searchlight. It is made of a fan of rays that stop at walls and floors, so the light never passes through them, and it fades away with
## distance. Aim it every step it is on with shine(); touches() says whether something stands in the light; switch_off() puts it out.
##
##   var cone := LightCone.new()
##   add_child(cone)
##   cone.shine(lamp_position, PI / 2.0, [player.get_rid()])    # straight down, from a world position
##   if cone.touches(player.body_box()): ...

# LENGTH: how far (px) the light reaches. HALF_ANGLE: half of the cone's opening, in radians. RAYS: how many rays make up the fan (more: it follows corners more closely, at more cost).
const LENGTH := 300.0
const HALF_ANGLE := 0.4
const RAYS := 11

# MOUTH: the width (px) of the lamp the light comes out of: the cone starts this wide.
const MOUTH := 7.0

# COLOR: the light's colour, with its strength at the lamp as its alpha. FADE_IN: seconds it takes to come fully on.
const COLOR := Color(1.0, 0.62, 0.15, 0.42)
const FADE_IN := 0.12

var length := LENGTH
var half_angle := HALF_ANGLE
var color := COLOR

var _starts := PackedVector2Array()     # world positions: where each ray leaves the lamp, and where it ends
var _ends := PackedVector2Array()
var _on := false
var _strength := 0.0
var _bounds := Rect2()                  # round all of the light
var _query := PhysicsRayQueryParameters2D.new()      # (kept, so that no ray makes a new one)


func _ready() -> void:
	material = Blend.additive()
	_query.collision_mask = PhysicsLayers.WORLD


## Light up from the world position `from` towards `angle` (radians, PI / 2 is down). Walls and floors stop the light; `ignore` are bodies that do not.
func shine(from: Vector2, angle: float, ignore: Array[RID] = []) -> void:
	_on = true
	_starts.resize(RAYS)
	_ends.resize(RAYS)
	var space := get_world_2d().direct_space_state
	var across := Vector2.from_angle(angle).orthogonal()
	_query.exclude = ignore
	_bounds = Rect2(from, Vector2.ZERO)
	for i in RAYS:
		var t := float(i) / float(RAYS - 1)
		var start := from + across * lerpf(MOUTH, -MOUTH, t) * 0.5
		var end := start + Vector2.from_angle(angle + lerpf(-half_angle, half_angle, t)) * length
		_query.from = start
		_query.to = end
		var hit := space.intersect_ray(_query)
		_starts[i] = start
		_ends[i] = hit["position"] if not hit.is_empty() else end
		_bounds = _bounds.expand(start).expand(_ends[i])
	queue_redraw()


func switch_off() -> void:
	if _on:
		_on = false
		_strength = 0.0
		queue_redraw()


func is_on() -> bool:
	return _on


## True if the light, when on, falls on any part of `box` (world pixels).
func touches(box: Rect2) -> bool:
	if not _on or not _bounds.intersects(box, true):      # (nowhere near: no need to look closer)
		return false
	var target := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	for i in RAYS - 1:
		var piece := Geometry2D.convex_hull(PackedVector2Array([_starts[i], _ends[i], _ends[i + 1], _starts[i + 1]]))
		if piece.size() >= 4 and not Geometry2D.intersect_polygons(piece, target).is_empty():
			return true
	return false


func _process(delta: float) -> void:
	if _on and _strength < 1.0:
		_strength = minf(1.0, _strength + delta / FADE_IN)
		queue_redraw()


func _draw() -> void:
	if not _on or _ends.size() < RAYS:
		return
	var near := Color(color, color.a * _strength)
	for i in RAYS - 1:
		var corners := PackedVector2Array([to_local(_starts[i]), to_local(_ends[i]), to_local(_ends[i + 1]), to_local(_starts[i + 1])])
		var fade_a := 1.0 - clampf(_starts[i].distance_to(_ends[i]) / length, 0.0, 1.0)
		var fade_b := 1.0 - clampf(_starts[i + 1].distance_to(_ends[i + 1]) / length, 0.0, 1.0)
		var shades := PackedColorArray([near, Color(color, near.a * fade_a), Color(color, near.a * fade_b), near])
		draw_primitive(corners, shades, PackedVector2Array())      # (a plain four-cornered piece: no working out of triangles, and one with no area is fine)
