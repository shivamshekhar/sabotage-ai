class_name ScorePopups
extends RefCounted
## The small "+100" that floats up from where points were earned and fades away. There is no waiting and no adding together: every award shows its own text
## the moment it is earned (an enemy dies, a text floats away from it). The score itself (GameStats.score) is raised at once, independent of the text.
##
## Use GameStats.add_score(points, at) with a position in the world. The text lives in the level being played, so it goes with the level.

# FLOAT_HEIGHT: how far in pixels the text drifts up while it fades. LIFE: seconds it is visible. FONT_SIZE: kept small on purpose.
const FLOAT_HEIGHT := 46.0
const LIFE := 1.1
const FONT_SIZE := 12

# FADE_START: the share of LIFE after which the text starts to fade (the first part it is fully visible).
const FADE_START := 0.4

# LIFE_FLOAT_HEIGHT / LIFE_TIME: how far (px) and how long (s) the "+1 life" floats up. LIFE_ICON_SIZE: the height (px) the hero's icon is drawn at (twice its own pixels). LIFE_COLOR: the colour of the "+1".
const LIFE_FLOAT_HEIGHT := 60.0
const LIFE_TIME := 1.5
const LIFE_ICON_SIZE := 32.0
const LIFE_COLOR := Color(0.55, 1.0, 0.7)

# Z: drawn over everything in the world.
const Z := 50

const COLOR := Color(1.0, 0.86, 0.35)
const OUTLINE := Color(0.05, 0.04, 0.02, 0.95)


## Float a text of `points` up from the world position `at`, now. Does nothing when there is no scene yet (or no points).
static func add(points: int, at: Vector2) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or points == 0:
		return
	add_text("+%d" % points if points > 0 else str(points), at, COLOR)


## The same for any short text, in `color` (the "+1" of a token picked up).
static func add_text(text: String, at: Vector2, color: Color) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var parent: Node = tree.current_scene if tree.current_scene != null else tree.root
	var p := ScorePopup.new()
	p.text = text
	p.color = color
	p.position = at
	p.z_index = Z
	p.add_to_group(Groups.SCORE_POPUPS)
	parent.add_child(p)
	var tw := p.create_tween().set_parallel(true)
	tw.tween_property(p, "position:y", at.y - FLOAT_HEIGHT, LIFE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "modulate:a", 0.0, LIFE * (1.0 - FADE_START)).set_delay(LIFE * FADE_START)
	tw.chain().tween_callback(p.queue_free)


## A life was won: the hero's little figure (LifeIcon) and a "+1" float up from the world position `at` (above the player's head), a little bigger and longer than the other texts.
static func add_life(at: Vector2) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var parent: Node = tree.current_scene if tree.current_scene != null else tree.root
	var p := LifePopup.new()
	p.position = at
	p.z_index = Z
	p.add_to_group(Groups.SCORE_POPUPS)
	parent.add_child(p)
	var tw := p.create_tween().set_parallel(true)
	tw.tween_property(p, "position:y", at.y - LIFE_FLOAT_HEIGHT, LIFE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "modulate:a", 0.0, LIFE_TIME * (1.0 - FADE_START)).set_delay(LIFE_TIME * FADE_START)
	tw.chain().tween_callback(p.queue_free)


## One floating text.
class ScorePopup:
	extends Node2D

	var text := ""
	var color := ScorePopups.COLOR

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var size := ScorePopups.FONT_SIZE
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := Vector2(-width / 2.0, 0.0)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, ScorePopups.OUTLINE)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## The floating "+1 life": the hero's icon and the number.
class LifePopup:
	extends Node2D

	func _draw() -> void:
		var icon := LifeIcon.texture()
		var font := ThemeDB.fallback_font
		var text := "+1"
		var size := ScorePopups.FONT_SIZE + 4
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var icon_width := ScorePopups.LIFE_ICON_SIZE * icon.get_width() / icon.get_height()
		var total := icon_width + 6.0 + width
		var origin := -total / 2.0
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		draw_texture_rect(icon, Rect2(origin, -ScorePopups.LIFE_ICON_SIZE / 2.0 - 8.0, icon_width, ScorePopups.LIFE_ICON_SIZE), false)
		var at := Vector2(origin + icon_width + 6.0, 4.0)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, ScorePopups.OUTLINE)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ScorePopups.LIFE_COLOR)
