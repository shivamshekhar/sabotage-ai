class_name FlatShapes
extends RefCounted
## Discs, arcs and lines drawn without building new geometry. Godot's draw_circle(), draw_arc(), draw_polygon(), draw_colored_polygon() and draw_polyline() each make a new
## buffer on the graphics card at every redraw: about seven times the cost of the calls used here on a PC, and far worse on a phone, where it shows as stutters. Use these
## (or draw_rect(), draw_line(), draw_texture_rect() and draw_primitive()) in anything that redraws all the time (see docs/performance.md).
##
##   func _draw() -> void:
##       FlatShapes.disc(self, Vector2.ZERO, 12.0, Color.GREEN)

# DISC_PIXELS: the size (px) of the picture a disc is drawn with. Larger: a smoother edge on a very large disc.
const DISC_PIXELS := 64

# DISC_EDGE: how far out in that picture (1 is its edge) the disc ends; just inside, so the edge is not cut off by the picture's own.
const DISC_EDGE := 0.97

static var _disc: GradientTexture2D


## A filled circle.
static func disc(canvas: CanvasItem, centre: Vector2, radius: float, color: Color) -> void:
	var reach := radius / DISC_EDGE
	canvas.draw_texture_rect(_disc_texture(), Rect2(centre - Vector2(reach, reach), Vector2(reach, reach) * 2.0), false, color)


## The line through `points`, one straight piece at a time.
static func line_strip(canvas: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	for i in points.size() - 1:
		canvas.draw_line(points[i], points[i + 1], color, width)


## Part of a circle's edge, from the angle `from` to `to` (radians), in `pieces` straight pieces. Each piece reaches a little past its ends, so that a thick arc has no
## notches where they meet.
static func arc(canvas: CanvasItem, centre: Vector2, radius: float, from: float, to: float, pieces: int, color: Color, width: float) -> void:
	var overlap := width / 2.0 * tan(absf(to - from) / pieces / 2.0)
	var last := centre + Vector2.from_angle(from) * radius
	for i in range(1, pieces + 1):
		var next := centre + Vector2.from_angle(lerpf(from, to, float(i) / pieces)) * radius
		var along := last.direction_to(next)
		var before := Vector2.ZERO if i == 1 else along * overlap        # (the arc's own two ends stay where they are)
		var after := Vector2.ZERO if i == pieces else along * overlap
		canvas.draw_line(last - before, next + after, color, width)
		last = next


static func _disc_texture() -> GradientTexture2D:
	if _disc == null:
		var gradient := Gradient.new()
		gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		gradient.offsets = PackedFloat32Array([0.0, DISC_EDGE])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		_disc = GradientTexture2D.new()
		_disc.gradient = gradient
		_disc.fill = GradientTexture2D.FILL_RADIAL
		_disc.fill_from = Vector2(0.5, 0.5)
		_disc.fill_to = Vector2(1.0, 0.5)
		_disc.width = DISC_PIXELS
		_disc.height = DISC_PIXELS
	return _disc
