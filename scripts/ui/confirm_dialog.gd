class_name ConfirmDialog
extends CanvasLayer
## A question the player must answer before something that cannot be undone, in the game's own look (see HackStyle): a dimmed screen, a window with a title, a line of explanation and two
## buttons (CANCEL on top unless asked otherwise). The safe one (CANCEL) has the focus, so Enter or a tap by accident does not do the thing; Esc cancels. Exactly one of the two signals is sent, and the dialog is gone.
##
##   var ask := ConfirmDialog.open(self, "EXIT THE GAME?", "ARE YOU SURE YOU WANT TO EXIT?", "EXIT")
##   ask.confirmed.connect(do_it)

signal confirmed
signal cancelled

# LAYER: the canvas layer of the dialog: above the menus and windows under it.
const LAYER := 60

# PANEL_WIDTH: the window's width (px, in the 1280x720 reference screen). STRIP_HEIGHT: the hazard stripe along its top. BUTTON_SIZE: the size of a button. TITLE_SIZE / HINT_SIZE / BUTTON_FONT: font sizes.
const PANEL_WIDTH := 560.0
const STRIP_HEIGHT := 12.0
const BUTTON_SIZE := Vector2(250.0, 56.0)
const TITLE_SIZE := 24
const HINT_SIZE := 13
const BUTTON_FONT := 18

# DIM_COLOR: what the screen under the window is covered with (so the player's eyes go to the window). CANCEL_COLOR / CONFIRM_COLOR: the two buttons.
const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.72)
const CANCEL_COLOR := Color(0.2, 0.55, 0.9)
const CONFIRM_COLOR := Color(0.72, 0.22, 0.18)

# CANCEL_TEXT: the safe button's name.
const CANCEL_TEXT := "CANCEL"

var _title := ""
var _hint := ""
var _confirm_text := ""
var _confirm_color := CONFIRM_COLOR
var _confirm_first := false
var _cancel: Button
var _done := false


## Show the dialog under `parent`: `title` big, `hint` under it, and the button that does the thing named `confirm_text` (red, or in `confirm_color`: green for something good).
## `confirm_first` puts that button above CANCEL instead of under it; CANCEL keeps the focus either way.
static func open(parent: Node, title: String, hint: String, confirm_text: String, confirm_color := CONFIRM_COLOR, confirm_first := false) -> ConfirmDialog:
	var dialog := ConfirmDialog.new()
	dialog._confirm_color = confirm_color
	dialog._confirm_first = confirm_first
	dialog._title = title
	dialog._hint = hint
	dialog._confirm_text = confirm_text
	parent.add_child(dialog)
	return dialog


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = DIM_COLOR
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
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	column.add_child(HazardStrip.make(STRIP_HEIGHT))
	column.add_child(_label(_title, TITLE_SIZE, HackStyle.ORANGE))
	var hint := _label(_hint, HINT_SIZE, Color(HackStyle.TEXT, 0.75))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(PANEL_WIDTH - 60.0, 0.0)
	column.add_child(hint)
	_cancel = _button(CANCEL_TEXT, CANCEL_COLOR, cancel)
	column.add_child(_cancel)
	var yes := _button(_confirm_text, _confirm_color, confirm)
	column.add_child(yes)
	if _confirm_first:
		column.move_child(yes, _cancel.get_index())
	_cancel.grab_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and int(event.physical_keycode) == KeyBindings.CANCEL_KEY:
		get_viewport().set_input_as_handled()
		cancel()


## The player says yes.
func confirm() -> void:
	_finish(confirmed)


## The player says no (the button, or Esc).
func cancel() -> void:
	_finish(cancelled)


func _finish(result: Signal) -> void:
	if _done:
		return
	_done = true
	result.emit()
	queue_free()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	HackStyle.style_text(label, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _button(text: String, color: Color, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", BUTTON_FONT)
	HackStyle.style_button(button, color)
	button.pressed.connect(func() -> void:
		Sfx.play(get_tree(), Sfx.CLICK)
		on_press.call())
	return button
