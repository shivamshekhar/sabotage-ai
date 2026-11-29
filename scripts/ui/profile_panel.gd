class_name ProfilePanel
extends CanvasLayer
## The profile window, opened from the settings window's PROFILE button: the name of the hero and a button to change it (the same dialog the title screen asks the name with: NameDialog, with its
## last "are you sure?").
##
##   var panel := ProfilePanel.open(self)
##   panel.closed.connect(on_closed)

signal closed

# LAYER: the canvas layer of the window: above the settings window it is opened from, below the dialogs it opens.
const LAYER := 45

# PANEL_WIDTH: the window's width (px, in the 1280x720 reference screen). STRIP_HEIGHT: the hazard stripe along its top. TITLE_SIZE / LABEL_SIZE / NAME_SIZE: font sizes. BUTTON_SIZE: a button.
const PANEL_WIDTH := 640.0
const STRIP_HEIGHT := 12.0
const TITLE_SIZE := 25
const LABEL_SIZE := 14
const NAME_SIZE := 26
const BUTTON_SIZE := Vector2(260.0, 54.0)

const TITLE_TEXT := "PROFILE"
const LABEL_TEXT := "HERO NAME"
const NO_NAME_TEXT := "NOT NAMED YET"
const CHANGE_TEXT := "CHANGE NAME"
const NAME_COLOR := Color(0.5, 1.0, 0.65)
const CHANGE_COLOR := Color(0.2, 0.55, 0.9)
const BACK_COLOR := Color(0.2, 0.4, 0.7)

var _name_label: Label
var _dialog: NameDialog
var _back: Button


## Show the window under `parent`.
static func open(parent: Node) -> ProfilePanel:
	var panel := ProfilePanel.new()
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
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	column.add_child(HazardStrip.make(STRIP_HEIGHT))
	column.add_child(_label(TITLE_TEXT, TITLE_SIZE, HackStyle.ORANGE))
	column.add_child(_label(LABEL_TEXT, LABEL_SIZE, Color(HackStyle.TEXT, 0.7)))
	_name_label = _label("", NAME_SIZE, NAME_COLOR)
	column.add_child(_name_label)
	column.add_child(_button(CHANGE_TEXT, CHANGE_COLOR, _change))
	_back = _button("BACK", BACK_COLOR, close)
	column.add_child(_back)
	_show_name()
	_back.grab_focus()


func _input(event: InputEvent) -> void:
	if _dialog != null:
		return
	if event is InputEventKey and event.pressed and not event.echo and int(event.physical_keycode) == KeyBindings.CANCEL_KEY:
		get_viewport().set_input_as_handled()
		close()


## Close the window.
func close() -> void:
	closed.emit()
	queue_free()


func _show_name() -> void:
	_name_label.text = PlayerProfile.display_name(NO_NAME_TEXT)


## Ask for a new name; a name the player says yes to is kept.
func _change() -> void:
	if _dialog != null:
		return
	_dialog = NameDialog.open(self, PlayerProfile.hero_name())
	_dialog.named.connect(func(hero_name: String) -> void:
		PlayerProfile.give_name(hero_name)
		_dialog = null
		_show_name()
		_back.grab_focus())
	_dialog.cancelled.connect(func() -> void: _dialog = null)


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
	button.add_theme_font_size_override("font_size", LABEL_SIZE + 4)
	HackStyle.style_button(button, color)
	button.pressed.connect(func() -> void:
		Sfx.play(get_tree(), Sfx.CLICK)
		on_press.call())
	return button
