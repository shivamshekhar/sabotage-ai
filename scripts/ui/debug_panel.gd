class_name DebugPanel
extends CanvasLayer
## The debug window, opened from the settings window's DEBUG OPTIONS button (which is there only in a debug build: see DebugMode). It lists every option of DebugOptions.PARAMS in a scrolling
## list: a toggle is a button that says ON or OFF, a slider is a slider with its value beside it, an action is a button. The rows are built from the list, so a new option needs no change here.
##
##   var panel := DebugPanel.open(self)
##   panel.closed.connect(on_closed)

signal closed

# LAYER: the canvas layer of the window: above the settings window it is opened from.
const LAYER := 50

# PANEL_WIDTH / LIST_HEIGHT: the window's width and the height of the scrolling list (px, in the 1280x720 reference screen): a list longer than that scrolls.
const PANEL_WIDTH := 900.0
const LIST_HEIGHT := 400.0

# STRIP_HEIGHT: the hazard stripe along the top. TITLE_SIZE / ROW_SIZE / HINT_SIZE: font sizes. ROW_HEIGHT: the height of a row. LABEL_WIDTH: the width of an option's name.
const STRIP_HEIGHT := 12.0
const TITLE_SIZE := 25
const ROW_SIZE := 14
const HINT_SIZE := 11
const ROW_HEIGHT := 44.0
const LABEL_WIDTH := 330.0

# SLIDER_WIDTH / VALUE_WIDTH: the size of a slider and of the number beside it. TOGGLE_SIZE: the size of a toggle's button.
const SLIDER_WIDTH := 320.0
const VALUE_WIDTH := 190.0
const NORMAL_TAG := " NORMAL"
const TOGGLE_SIZE := Vector2(120.0, 38.0)
const ACTION_SIZE := Vector2(470.0, 38.0)
const BACK_SIZE := Vector2(220.0, 54.0)

# ON_COLOR / OFF_COLOR: a toggle that is on / off. ACTION_COLOR / BACK_COLOR: the other buttons.
const ON_COLOR := Color(0.18, 0.6, 0.3)
const OFF_COLOR := Color(0.25, 0.3, 0.4)
const ACTION_COLOR := Color(0.55, 0.35, 0.15)
const BACK_COLOR := Color(0.2, 0.55, 0.9)

const TITLE_TEXT := "DEBUG OPTIONS"
const HINT_TEXT := "ONLY IN DEBUG BUILDS. THEY ARE KEPT BETWEEN RUNS."

var _toggles := {}          # option id -> its button
var _back: Button


## Show the window under `parent`.
static func open(parent: Node) -> DebugPanel:
	var panel := DebugPanel.new()
	parent.add_child(panel)
	return panel


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	panel.add_theme_stylebox_override("panel", HackStyle.panel())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(HazardStrip.make(STRIP_HEIGHT))
	column.add_child(_label(TITLE_TEXT, TITLE_SIZE, HackStyle.ORANGE, HORIZONTAL_ALIGNMENT_CENTER))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, LIST_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for param: Dictionary in DebugOptions.PARAMS:
		list.add_child(_row(param))
	column.add_child(_label(HINT_TEXT, HINT_SIZE, Color(HackStyle.TEXT, 0.65), HORIZONTAL_ALIGNMENT_CENTER))
	_back = _button("BACK", BACK_COLOR, BACK_SIZE, close)
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_back)
	_back.grab_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and int(event.physical_keycode) == KeyBindings.CANCEL_KEY:
		get_viewport().set_input_as_handled()
		close()


## Close the window.
func close() -> void:
	closed.emit()
	queue_free()


## The row of one option: its name and what changes it.
func _row(param: Dictionary) -> Control:
	var id: StringName = param["id"]
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	row.add_theme_constant_override("separation", 16)
	match param["kind"]:
		DebugOptions.Kind.TOGGLE:
			var name_label := _label(str(param["label"]), ROW_SIZE, HackStyle.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
			name_label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
			row.add_child(name_label)
			var toggle := _button("", OFF_COLOR, TOGGLE_SIZE, func() -> void:
				DebugOptions.set_value(id, not bool(DebugOptions.value(id)))
				_show_toggle(id))
			_toggles[id] = toggle
			row.add_child(toggle)
			_show_toggle(id)
		DebugOptions.Kind.SLIDER:
			var name_label := _label(str(param["label"]), ROW_SIZE, HackStyle.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
			name_label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
			row.add_child(name_label)
			var slider := HSlider.new()
			slider.min_value = float(param["min"])
			slider.max_value = float(param["max"])
			slider.step = float(param["step"])
			slider.value = float(DebugOptions.value(id))
			slider.custom_minimum_size = Vector2(SLIDER_WIDTH, ROW_HEIGHT)
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(slider)
			var number := _label(_slider_text(slider.value, float(param["default"])), ROW_SIZE, HackStyle.MINT, HORIZONTAL_ALIGNMENT_LEFT)
			number.custom_minimum_size = Vector2(VALUE_WIDTH, 0.0)
			row.add_child(number)
			slider.value_changed.connect(func(v: float) -> void:
				DebugOptions.set_value(id, v)
				number.text = _slider_text(v, float(param["default"])))
		_:
			row.add_child(_button(str(param["label"]), ACTION_COLOR, ACTION_SIZE, func() -> void:
				DebugOptions.run_action(id)
				if id == &"reset_options":
					_refresh()))
	return row


## What a slider's number says: the value, and NORMAL beside it when it is the normal value (the default), so it is clear where 1X is on the slider.
func _slider_text(v: float, default: float) -> String:
	return "x%.2f%s" % [v, NORMAL_TAG if is_equal_approx(v, default) else ""]


## A toggle's button says whether its option is on, in the colour that tells.
func _show_toggle(id: StringName) -> void:
	var on := bool(DebugOptions.value(id))
	var toggle: Button = _toggles[id]
	toggle.text = "ON" if on else "OFF"
	HackStyle.style_button(toggle, ON_COLOR if on else OFF_COLOR)


## Show every option as it is now (after they were all reset): the window is built again.
func _refresh() -> void:
	var parent := get_parent()
	closed.emit()
	queue_free()
	DebugPanel.open(parent)


func _label(text: String, size: int, color: Color, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	HackStyle.style_text(label, color)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _button(text: String, color: Color, min_size: Vector2, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", ROW_SIZE)
	HackStyle.style_button(button, color)
	button.pressed.connect(func() -> void:
		Sfx.play(get_tree(), Sfx.CLICK)
		on_press.call())
	return button
