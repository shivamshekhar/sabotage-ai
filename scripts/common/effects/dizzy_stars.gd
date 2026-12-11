class_name DizzyStars
extends Node2D
## A few little stars going round in a flat circle: what circles over the head of someone knocked out. It draws itself and turns by itself until it is freed; put it where the head is.
##
##   var stars := DizzyStars.new()
##   stars.position = Vector2(0.0, -120.0)
##   add_child(stars)

# STAR_COUNT: how many stars there are. More: a busier halo.
const STAR_COUNT := 3

# ORBIT: the half width and half height (px) of the flat circle the stars go round: wide and low, as a circle seen from the side. SPIN_SPEED: how fast they go round (radians a second).
const ORBIT := Vector2(34.0, 10.0)
const SPIN_SPEED := 2.6

# STAR_RADIUS: the size (px) of a star's points; the stars on the far side of the circle are a little smaller and fainter (DEPTH_SCALE, FAR_ALPHA) so the circle looks round.
# INNER_SHARE: the share of the radius that the star's inner corners (and its bright middle) are at: lower is a spikier star.
const STAR_RADIUS := 9.0
const DEPTH_SCALE := 0.25
const FAR_ALPHA := 0.65
const INNER_SHARE := 0.45

# STAR_COLOR / CENTRE_COLOR / EDGE_COLOR: a gold star with a pale middle and a dark gold edge.
const STAR_COLOR := Color(1.0, 0.89, 0.28)
const CENTRE_COLOR := Color(1.0, 0.98, 0.75)
const EDGE_COLOR := Color(0.47, 0.31, 0.04)

# TURN_PER_STAR: how far (radians) a star has turned on itself when it is at the front of the circle: they twinkle as they go round.
const TURN_PER_STAR := 0.5

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for i in STAR_COUNT:
		var angle := _time * SPIN_SPEED + TAU * i / STAR_COUNT
		var depth := sin(angle)                                       # (1 at the front of the circle, -1 at the back)
		var at := Vector2(cos(angle) * ORBIT.x, depth * ORBIT.y)
		var radius := STAR_RADIUS * (1.0 + DEPTH_SCALE * depth)
		var alpha := lerpf(FAR_ALPHA, 1.0, (depth + 1.0) / 2.0)
		var outer := _star_points(at, radius, angle * TURN_PER_STAR)
		draw_colored_polygon(outer, Color(STAR_COLOR, alpha))
		draw_polyline(outer + PackedVector2Array([outer[0]]), Color(EDGE_COLOR, alpha), 1.5)
		draw_colored_polygon(_star_points(at, radius * INNER_SHARE, angle * TURN_PER_STAR), Color(CENTRE_COLOR, alpha))


## The ten corners of a five-pointed star, alternating the points and the inner corners, turned by `tilt` radians.
func _star_points(centre: Vector2, radius: float, tilt: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 10:
		var r := radius if k % 2 == 0 else radius * INNER_SHARE
		points.append(centre + Vector2.from_angle(tilt + k * PI / 5.0 - PI / 2.0) * r)
	return points
