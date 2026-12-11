class_name LoadingScreen
extends CanvasLayer
## What is on the screen while a level is being made (see LoadSequence): the level's number and name, and a bar that fills as the work is done. It covers the game, which waits behind it, until
## the game is ready, and then fades away.
##
##   var screen := LoadingScreen.show_for(self, "1-2", "COOLING PLANT")
##   load_sequence.progressed.connect(screen.set_progress)
##   load_sequence.finished.connect(screen.fade_out)

# LAYER: the canvas layer it is on: above the game and its windows and banners, below the flash of the title screen's start (ScreenFlash.LAYER), which clears away from white to this.
const LAYER := 90

# BACKGROUND: the colour behind everything. The other colours are the game's own (the menus and the HUD).
const BACKGROUND := Color(0.03, 0.045, 0.08)
const CAPTION_COLOR := Color(0.45, 0.8, 1.0)
const TITLE_COLOR := Color(1.0, 1.0, 1.0)
const OUTLINE := Color(0.0, 0.0, 0.0)

# CAPTION_SIZE / TITLE_SIZE / STATUS_SIZE: the font sizes of the level's number, its name, and the "LOADING" line. OUTLINE_SIZE: the thick dark outline that keeps the letters readable.
const CAPTION_SIZE := 18
const TITLE_SIZE := 34
const STATUS_SIZE := 14
const OUTLINE_SIZE := 8

# BAR_SIZE: the size (px) of the bar. SEGMENTS: how many blocks it is made of (like the volume bars of the settings window). GAP: the space (px) between blocks.
const BAR_SIZE := Vector2(480.0, 34.0)
const SEGMENTS := 24
const GAP := 4.0

# BAR_FILL / BAR_EMPTY / BAR_EDGE: the colours of a lit block, an unlit block and the frame (the same as SegmentedMeter's).
const BAR_FILL := Color(0.23, 0.82, 1.0)
const BAR_EMPTY := Color(0.07, 0.1, 0.17)
const BAR_EDGE := Color(0.16, 0.42, 0.56)

# COMPACT_ALPHA / COMPACT_CAPTION_SIZE / COMPACT_TITLE_SIZE / COMPACT_BAR_SIZE: the small screen of a respawn: how much of the game is hidden behind it, and the smaller letters and bar.
const COMPACT_ALPHA := 0.78
const COMPACT_CAPTION_SIZE := 14
const COMPACT_TITLE_SIZE := 22
const COMPACT_BAR_SIZE := Vector2(260.0, 22.0)

# SPACING: the space (px) between the lines of text and the bar. FILL_SPEED: how fast the bar's blocks follow the real progress (a share of the bar a second), so that it moves smoothly instead
# of jumping from step to step. FADE_TIME: seconds the screen takes to clear away at the end.
const SPACING := 22
const FILL_SPEED := 2.5
const FADE_TIME := 0.35

var _bar: Control
var _bar_size := BAR_SIZE
var _status: Label
var _target := 0.0          # the real progress, 0 to 1
var _shown := 0.0           # what the bar shows: it follows _target
var _fading := false
var _root: Control


## Put a loading screen for the level numbered `stage` and named `title` on `parent`. A `compact` one is the small screen of a respawn: the game shows dimmed behind a small panel instead of being covered.
static func show_for(parent: Node, stage: String, title: String, compact := false) -> LoadingScreen:
	var screen := LoadingScreen.new()
	screen._build(stage, title, compact)
	parent.add_child(screen)
	return screen


## The real progress, 0 to 1 (see LoadSequence.progressed).
func set_progress(fraction: float) -> void:
	_target = clampf(fraction, 0.0, 1.0)


## How much of the bar is lit now, 0 to 1.
func shown() -> float:
	return _shown


## Clear away (a quick fade), then remove itself.
func fade_out() -> void:
	if _fading:
		return
	_fading = true
	_target = 1.0
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 0.0, FADE_TIME)
	tween.finished.connect(queue_free)


func _process(delta: float) -> void:
	_shown = move_toward(_shown, _target, FILL_SPEED * delta)
	_bar.queue_redraw()
	_status.text = "LOADING %d%%" % roundi(_shown * 100.0)


func _build(stage: String, title: String, compact := false) -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS            # (the game is paused while it loads)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP     # (nothing behind it can be clicked)
	add_child(_root)
	var background := ColorRect.new()
	background.color = Color(BACKGROUND, COMPACT_ALPHA) if compact else BACKGROUND
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(background)
	_root.add_child(Scanlines.make())
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", SPACING)
	_root.add_child(column)
	column.add_child(_label(stage, COMPACT_CAPTION_SIZE if compact else CAPTION_SIZE, CAPTION_COLOR))
	column.add_child(_label(title, COMPACT_TITLE_SIZE if compact else TITLE_SIZE, TITLE_COLOR))
	_bar_size = COMPACT_BAR_SIZE if compact else BAR_SIZE
	_bar = Control.new()
	_bar.custom_minimum_size = _bar_size
	_bar.draw.connect(_draw_bar)
	column.add_child(_bar)
	_status = _label("LOADING 0%", STATUS_SIZE, CAPTION_COLOR)
	_status.visible = not compact
	column.add_child(_status)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", OUTLINE_SIZE)
	return label


## The blocks of the bar: rectangles only (no polygons, see docs/performance.md).
func _draw_bar() -> void:
	var width := (_bar_size.x - GAP * (SEGMENTS - 1)) / SEGMENTS
	_bar.draw_rect(Rect2(Vector2.ZERO, _bar_size), BAR_EDGE, false, 2.0)
	for i in SEGMENTS:
		var lit := _shown * SEGMENTS > float(i) + 0.001
		_bar.draw_rect(Rect2(Vector2(i * (width + GAP), 3.0), Vector2(width, _bar_size.y - 6.0)), BAR_FILL if lit else BAR_EMPTY)
