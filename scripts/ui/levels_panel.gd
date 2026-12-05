class_name LevelsPanel
extends CanvasLayer
## The LEVELS window of the title screen, in the game's own look (see HackStyle): a row for every world with a card for each of its levels. A level that has been cleared (Progress) can be
## played again; the others are locked. The list scrolls, so there is room for any number of worlds.
##
##   var panel := LevelsPanel.open(self)
##   panel.chosen.connect(func(id: String) -> void: ...)

signal closed
## A cleared level was picked; the window closes itself.
signal chosen(id: String)

# LAYER: the canvas layer of the window: above the menus under it.
const LAYER := 40

# PANEL_SIZE: the window (px, in the 1280x720 reference screen). STRIP_HEIGHT: the hazard stripe. TITLE_SIZE / NUMBER_SIZE / NAME_SIZE / HINT_SIZE: font sizes.
const PANEL_SIZE := Vector2(1000.0, 600.0)
const STRIP_HEIGHT := 12.0
const TITLE_SIZE := 25
const NUMBER_SIZE := 26
const NAME_SIZE := 10
const HINT_SIZE := 12

# CARD_SIZE: a level's card; CARD_GAP: the space between cards; LOCK_SIZE: the padlock on a locked one; BACK_SIZE: the BACK button.
const CARD_SIZE := Vector2(172.0, 130.0)
const CARD_GAP := 12
const LOCK_SIZE := 40
const BACK_SIZE := Vector2(220.0, 54.0)

const CARD_COLOR := Color(0.2, 0.42, 0.7)
const LOCKED_COLOR := Color(0.15, 0.23, 0.36)
const BACK_COLOR := Color(0.2, 0.55, 0.9)

const TITLE_TEXT := "LEVELS"
const WORLD_TEXT := "WORLD %s"
const HINT_TEXT := "A LEVEL YOU HAVE CLEARED CAN BE PLAYED AGAIN."

var _buttons := {}      # level id -> its card
var _back: Button


## Show the window under `parent`.
static func open(parent: Node) -> LevelsPanel:
	var panel := LevelsPanel.new()
	parent.add_child(panel)
	return panel


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = PANEL_SIZE
	panel.add_theme_stylebox_override("panel", HackStyle.panel())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", CARD_GAP)
	panel.add_child(column)
	column.add_child(HazardStrip.make(STRIP_HEIGHT))
	column.add_child(_label(TITLE_TEXT, TITLE_SIZE, HackStyle.MINT))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var worlds := VBoxContainer.new()
	worlds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	worlds.add_theme_constant_override("separation", CARD_GAP)
	scroll.add_child(worlds)
	var rows := {}       # world number -> the row of its cards
	for id in LevelData.level_ids():
		var world := LevelData.stage_label(id).get_slice("-", 0)
		if not rows.has(world):
			worlds.add_child(_label(WORLD_TEXT % world, HINT_SIZE + 2, HackStyle.CYAN))
			var row := HFlowContainer.new()
			row.add_theme_constant_override("h_separation", CARD_GAP)
			row.add_theme_constant_override("v_separation", CARD_GAP)
			worlds.add_child(row)
			rows[world] = row
		(rows[world] as Control).add_child(_card(id))
	column.add_child(_label(HINT_TEXT, HINT_SIZE, Color(HackStyle.TEXT, 0.65)))
	_back = _button("BACK", BACK_COLOR, BACK_SIZE, close)
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_back)
	_back.grab_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and int(event.physical_keycode) == KeyBindings.CANCEL_KEY:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()


## A level's card: its number and name, or its number and a padlock while it has not been cleared.
func _card(id: String) -> Button:
	var cleared := Progress.is_cleared(id)
	var button := _button("", CARD_COLOR if cleared else LOCKED_COLOR, CARD_SIZE, func() -> void:
		chosen.emit(id)
		queue_free())
	button.disabled = not cleared
	button.mouse_filter = Control.MOUSE_FILTER_PASS      # (a finger dragged over a card scrolls the list)
	var inside := VBoxContainer.new()
	inside.set_anchors_preset(Control.PRESET_FULL_RECT)
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.add_child(_label(LevelData.stage_label(id), NUMBER_SIZE, HackStyle.TEXT if cleared else Color(HackStyle.TEXT, 0.45)))
	if cleared:
		var name_label := _label(LevelData.title(id), NAME_SIZE, HackStyle.MINT)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		inside.add_child(name_label)
	else:
		var lock := TextureRect.new()
		lock.texture = AssetPaths.ui("icon_lock")
		lock.custom_minimum_size = Vector2(LOCK_SIZE, LOCK_SIZE)
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		inside.add_child(lock)
	button.add_child(inside)
	_buttons[id] = button
	return button


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	HackStyle.style_text(label, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, color: Color, min_size: Vector2, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	HackStyle.style_button(button, color)
	button.pressed.connect(func() -> void:
		Sfx.play(get_tree(), Sfx.CLICK)
		on_press.call())
	return button
