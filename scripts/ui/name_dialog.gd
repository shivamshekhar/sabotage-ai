class_name NameDialog
extends CanvasLayer
## Asks the player to name their hero, in the game's own look (see HackStyle): a text box (at most PlayerProfile.MAX_LENGTH characters), what is wrong with the name so far (a swear word, a
## character the game's font has not got...), OK and CANCEL. On a phone the system keyboard opens for the box. When the player presses OK with a good name a last question asks "are you sure?"
## (ConfirmDialog); only a yes ends the dialog with `named`. CANCEL (or Esc) ends it with `cancelled`.
##
##   var ask := NameDialog.open(self, PlayerProfile.hero_name())
##   ask.named.connect(func(name: String) -> void: PlayerProfile.give_name(name))

signal named(hero_name: String)
signal cancelled

# LAYER: the canvas layer of the dialog: above the settings and the debug window, below the question it asks (ConfirmDialog.LAYER).
const LAYER := 55

# PANEL_WIDTH: the window's width (px, in the 1280x720 reference screen). STRIP_HEIGHT: the hazard stripe along its top. TITLE_SIZE / HINT_SIZE / INPUT_SIZE / BUTTON_FONT: font sizes.
# INPUT_SIZE_PX: the size of the text box. BUTTON_SIZE: the size of a button.
const PANEL_WIDTH := 600.0
const STRIP_HEIGHT := 12.0
const TITLE_SIZE := 24
const HINT_SIZE := 12
const INPUT_SIZE := 22
const INPUT_BOX := Vector2(420.0, 60.0)
const BUTTON_FONT := 18
const BUTTON_SIZE := Vector2(250.0, 54.0)

# The words on the screen. SURE_TITLE / SURE_HINT / SURE_BUTTON: the last question (%s is the name).
const TITLE_TEXT := "NAME YOUR HERO"
const HINT_TEXT := "UP TO %d CHARACTERS. YOU CAN CHANGE IT LATER IN SETTINGS > PROFILE."
const PLACEHOLDER := "YOUR NAME"
const OK_TEXT := "OK"
const CANCEL_TEXT := "CANCEL"
const SURE_TITLE := "CALL YOUR HERO %s?"
const SURE_HINT := "ARE YOU SURE?"
const SURE_BUTTON := "YES, THAT'S IT"

# OK_COLOR / CANCEL_COLOR: the buttons' colours. ERROR_COLOR: what is wrong with the name.
const OK_COLOR := Color(0.18, 0.6, 0.3)
const CANCEL_COLOR := Color(0.2, 0.4, 0.7)
const ERROR_COLOR := Color(1.0, 0.45, 0.4)

var _start_text := ""
var _box: LineEdit
var _message: Label
var _ok: Button
var _question: ConfirmDialog
var _done := false


## Show the dialog under `parent`, with `current` in the box (the name to change, or "").
static func open(parent: Node, current := "") -> NameDialog:
	var dialog := NameDialog.new()
	dialog._start_text = current
	parent.add_child(dialog)
	return dialog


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
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	column.add_child(HazardStrip.make(STRIP_HEIGHT))
	column.add_child(_label(TITLE_TEXT, TITLE_SIZE, HackStyle.ORANGE))
	_box = LineEdit.new()
	_box.text = _start_text
	_box.max_length = PlayerProfile.MAX_LENGTH
	_box.placeholder_text = PLACEHOLDER
	_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.custom_minimum_size = INPUT_BOX
	_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.virtual_keyboard_enabled = true                    # (on a phone the system keyboard opens when the box has the focus)
	_box.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	_box.add_theme_font_size_override("font_size", INPUT_SIZE)
	_box.text_changed.connect(_on_text_changed)
	_box.text_submitted.connect(func(_text: String) -> void: _try_to_accept())
	column.add_child(_box)
	_message = _label("", HINT_SIZE, ERROR_COLOR)
	_message.custom_minimum_size = Vector2(PANEL_WIDTH - 60.0, 32.0)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_message)
	column.add_child(_label(HINT_TEXT % PlayerProfile.MAX_LENGTH, HINT_SIZE, Color(HackStyle.TEXT, 0.65)))
	_ok = _button(OK_TEXT, OK_COLOR, _try_to_accept)
	column.add_child(_ok)
	column.add_child(_button(CANCEL_TEXT, CANCEL_COLOR, cancel))
	_on_text_changed(_box.text)
	_box.grab_focus.call_deferred()
	_box.caret_column = _box.text.length()
	_show_keyboard.call_deferred()


func _input(event: InputEvent) -> void:
	if _question != null:
		return
	if event is InputEventKey and event.pressed and not event.echo and int(event.physical_keycode) == KeyBindings.CANCEL_KEY:
		get_viewport().set_input_as_handled()
		cancel()


## The player gives up (the button, or Esc).
func cancel() -> void:
	_finish(cancelled, "")


## OK was pressed: a name that is not good is refused with the reason; a good one is asked about once more.
func _try_to_accept() -> void:
	if _question != null or _done:
		return
	var problem := PlayerProfile.problem_with(_box.text)
	if problem != "":
		_message.text = problem
		return
	var hero_name := _box.text.strip_edges()
	_hide_keyboard()
	_question = ConfirmDialog.open(self, SURE_TITLE % hero_name.to_upper(), SURE_HINT, SURE_BUTTON, OK_COLOR)
	_question.confirmed.connect(func() -> void:
		_question = null
		_finish(named, hero_name))
	_question.cancelled.connect(func() -> void:
		_question = null
		_box.grab_focus()
		_show_keyboard())


func _on_text_changed(text: String) -> void:
	var problem := PlayerProfile.problem_with(text)
	_message.text = "" if (problem == "" or text.strip_edges() == "") else problem        # (nothing is said about an empty box until OK is pressed)
	_ok.disabled = problem != ""


func _finish(result: Signal, hero_name: String) -> void:
	if _done:
		return
	_done = true
	_hide_keyboard()
	if result == named:
		named.emit(hero_name)
	else:
		cancelled.emit()
	queue_free()


## On a phone (or anything with a keyboard of its own) show the system keyboard for the box.
func _show_keyboard() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) and is_instance_valid(_box):
		DisplayServer.virtual_keyboard_show(_box.text, Rect2(_box.global_position, _box.size), DisplayServer.KEYBOARD_TYPE_DEFAULT, PlayerProfile.MAX_LENGTH, _box.caret_column, _box.caret_column)


func _hide_keyboard() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()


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
