class_name GreenTick
extends Control
## A green tick in a dark round badge, drawn by code (so it is sharp at any size): "done", "bought", "owned". Give it a size with custom_minimum_size and it fills that.
##
##   var tick := GreenTick.new()
##   tick.custom_minimum_size = Vector2(40, 40)

# BADGE_COLOR / EDGE_COLOR: the badge's fill and rim. TICK_COLOR: the tick. TICK_OUTLINE: the dark line round the tick. TICK_WIDTH: the tick's thickness as a share of the badge's width.
const BADGE_COLOR := Color(0.03, 0.12, 0.07, 0.92)
const EDGE_COLOR := Color(0.35, 1.0, 0.55)
const TICK_COLOR := Color(0.45, 1.0, 0.6)
const TICK_OUTLINE := Color(0.02, 0.08, 0.04)
const TICK_WIDTH := 0.14

# TICK_POINTS: the three corners of the tick as shares of the badge's width and height from its top left: the start, the bottom of the check, the end.
const TICK_POINTS := [Vector2(0.26, 0.54), Vector2(0.43, 0.70), Vector2(0.76, 0.32)]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var side := minf(size.x, size.y)
	var middle := size / 2.0
	var radius := side / 2.0 - 1.0
	draw_circle(middle, radius, BADGE_COLOR)
	draw_arc(middle, radius, 0.0, TAU, 40, EDGE_COLOR, maxf(2.0, side * 0.06), true)
	var origin := middle - Vector2(side, side) / 2.0
	var points := PackedVector2Array()
	for p: Vector2 in TICK_POINTS:
		points.append(origin + p * side)
	draw_polyline(points, TICK_OUTLINE, side * TICK_WIDTH + 4.0, true)
	draw_polyline(points, TICK_COLOR, side * TICK_WIDTH, true)
