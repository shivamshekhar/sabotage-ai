class_name GlowLine
extends RefCounted
## A glowing line with sharp corners, such as a bolt of lightning, cheap enough to draw again every frame. It is given as layers, widest first, as if each were a line drawn over
## the one before with additive blending; they are added up once into a picture of the line's cross-section, which is then stretched along every straight piece. Drawing the
## layers as polylines instead builds new geometry for each of them at every redraw, which dropped the web version to about 30 frames a second (see docs/performance.md).
## The canvas drawn on must blend additively (Blend.additive()) and filter its textures linearly.
##
##   var glow := GlowLine.new([[12.0, Color(0, 0.5, 1, 0.2)], [2.0, Color.WHITE]])
##   glow.draw(self, points, 1.0)        # from _draw()

# ROWS: how finely (pixels of the picture) the cross-section is drawn. More: sharper thin layers on a very wide line.
const ROWS := 96

# EDGE: pixels over which each layer's edge fades out (what antialiasing would do).
const EDGE := 1.0

# MITER_LIMIT: how far a corner may stick out, as a multiple of half the width, where two pieces meet at a sharp angle.
const MITER_LIMIT := 2.0

var width := 0.0                 # of the picture, in pixels: the widest layer and its soft edge
var texture: ImageTexture


## `layers`: [width in pixels, colour (its alpha is its strength)] each.
func _init(layers: Array) -> void:
	for layer in layers:
		width = maxf(width, float(layer[0]) + EDGE * 2.0)
	var image := Image.create(1, ROWS, false, Image.FORMAT_RGBA8)
	for row in ROWS:
		var from_middle := absf((float(row) + 0.5) / ROWS - 0.5) * width
		var light := Vector3.ZERO          # what all the layers add at this distance from the middle
		for layer in layers:
			var color: Color = layer[1]
			var covered := clampf((float(layer[0]) / 2.0 - from_middle) / EDGE + 0.5, 0.0, 1.0)
			light += Vector3(color.r, color.g, color.b) * color.a * covered
		var strength := minf(1.0, maxf(light.x, maxf(light.y, light.z)))
		if strength > 0.0:
			var color := light / strength
			image.set_pixel(0, row, Color(minf(color.x, 1.0), minf(color.y, 1.0), minf(color.z, 1.0), strength))
	texture = ImageTexture.create_from_image(image)


## Draw the line through `points` on `canvas` (call it from its _draw()), at `strength` (0 to 1), with every width `thin` times as large.
func draw(canvas: CanvasItem, points: PackedVector2Array, strength: float, thin: float = 1.0) -> void:
	if points.size() < 2 or strength <= 0.0:
		return
	var half := width * thin / 2.0
	var tint := Color(1, 1, 1, strength)
	var colors := PackedColorArray([tint, tint, tint, tint])
	var uvs := PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(0.5, 1.0)])
	var start_out := _outward(points, 0) * half
	for i in points.size() - 1:
		var end_out := _outward(points, i + 1) * half
		var corners := PackedVector2Array([points[i] + start_out, points[i + 1] + end_out, points[i + 1] - end_out, points[i] - start_out])
		var along := points[i + 1] - points[i]
		_uncross(corners, 0, 1, along)
		_uncross(corners, 3, 2, along)
		canvas.draw_primitive(corners, colors, uvs, texture)
		start_out = end_out


## On the inside of a sharp corner a short piece's edge can run backwards and cross itself, which shows as a white speck: its two ends (corners `a` and `b`) become one point then.
static func _uncross(corners: PackedVector2Array, a: int, b: int, along: Vector2) -> void:
	if (corners[b] - corners[a]).dot(along) < 0.0:
		var middle := (corners[a] + corners[b]) / 2.0
		corners[a] = middle
		corners[b] = middle


## Which way (and how far, as a multiple of half the width) the line's edge lies from its point `i`: square to the line, or at a corner halfway between the two pieces,
## so that neighbouring pieces share their edge and leave no gap.
static func _outward(points: PackedVector2Array, i: int) -> Vector2:
	var before := (points[i] - points[maxi(i - 1, 0)]).normalized()
	var after := (points[mini(i + 1, points.size() - 1)] - points[i]).normalized()
	var next := (after if after != Vector2.ZERO else before).orthogonal()
	var previous := (before if before != Vector2.ZERO else after).orthogonal()
	var middle := (previous + next).normalized()
	if middle == Vector2.ZERO:
		return next
	return middle / maxf(middle.dot(next), 1.0 / MITER_LIMIT)
