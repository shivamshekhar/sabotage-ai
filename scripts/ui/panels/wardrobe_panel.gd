class_name WardrobePanel
extends CanvasLayer
## The CUSTOMIZE window, in the game's own look (see HackStyle): the hero as they are dressed now, in a box on the left (standing, walking, jumping or firing the EMP gun, as the
## buttons under it say), and on the right a page for each tab (TABS). ATTACKS has a tab for the light and one for the heavy attacks (see AttackShelf): a grid, that scrolls, of those
## owned, the equipped one lit, and a button to the shop (shop_requested) while there is more of that kind to buy; VEHICLES is a place for what is to come.
## CLOTHING has a row for every slot of the WardrobeCatalog: arrows that go through its styles and a swatch for each of its colours. Every change is
## worn and kept at once (see Wardrobe). RANDOM makes up an outfit, ORIGINAL puts the first one back.
##
##   var panel := WardrobePanel.open(self)
##   panel.closed.connect(on_closed)

signal closed
## The player asks for the shop, to buy attacks of `kind` (see AttackShelf); the window closes itself.
signal shop_requested(kind: StringName)

# LAYER: the canvas layer of the window: above the menus under it.
const LAYER := 40

# PANEL_WIDTH: the window's width in pixels, in the game's 1280x720 reference screen. Its height follows its content.
const PANEL_WIDTH := 1215.0

# STRIP_HEIGHT: the hazard stripe along the top. HEADER_ICON: the size of the icon in the title row. TITLE_SIZE / ROW_SIZE / HINT_SIZE: font sizes.
const STRIP_HEIGHT := 12.0
const HEADER_ICON := Vector2(56.0, 56.0)
const TITLE_SIZE := 25
const ROW_SIZE := 14
const HINT_SIZE := 11

# PREVIEW_SIZE: the size of the box the hero is shown in (px); PREVIEW_SCALE: how many times bigger than in the game they are drawn; PREVIEW_FEET: where their feet are in the
# box (from the top left); PREVIEW_COLOR: the box's colour.
const PREVIEW_SIZE := Vector2(300.0, 400.0)
const PREVIEW_SCALE := 2.8
const PREVIEW_FEET := Vector2(150.0, 372.0)
const PREVIEW_COLOR := Color(0.05, 0.07, 0.12, 0.9)

# PREVIEW_STATES: the buttons under the hero: what they say and the state of the sprite they show (see PlayerSprite.update_pose()).
const PREVIEW_STATES := [
	{"label": "STAND", "state": &"idle"},
	{"label": "WALK", "state": &"walk"},
	{"label": "JUMP", "state": &"jump"},
	{"label": "SHOOT", "state": &"shoot"},
]

# TABS: the pages, left to right: the id and the name on its button.
const TABS := [
	{"id": &"clothing", "label": "CLOTHING"},
	{"id": &"attacks", "label": "ATTACKS"},
	{"id": &"vehicles", "label": "VEHICLES"},
]
const TAB_SIZE := Vector2(180.0, 42.0)

# PAGE_SIZE: the room every page has, so the window keeps its size from one tab to the next.
const PAGE_SIZE := Vector2(850.0, 400.0)

# An attack's card: ATTACK_CARD its size, ATTACK_ICON of its picture, EQUIP_SIZE of its button. ATTACK_COLUMNS cards are in a row, CARD_GAP apart. KIND_SIZE: a tab of a kind of attack.
const ATTACK_ICON := Vector2(136.0, 52.0)
const ATTACK_CARD := Vector2(156.0, 140.0)
const ATTACK_COLUMNS := 5
const CARD_GAP := 10
const KIND_SIZE := Vector2(160.0, 40.0)
const CARD_FONT := 11
const EQUIP_SIZE := Vector2(130.0, 36.0)

# What an attack's button says: it may be equipped, or it is. SHOP_TEXT: the button that goes to the shop.
const EQUIP_TEXT := "EQUIP"
const EQUIPPED_TEXT := "EQUIPPED"
const SHOP_TEXT := "BUY IN SHOP"
const VEHICLES_TEXT := "NEW VEHICLES ARE COMING SOON."

# LABEL_WIDTH: the width of the slot's name; STYLE_WIDTH: of its style's name between the arrows; ARROW_SIZE: of an arrow button; SWATCH_SIZE: of a colour's swatch.
const LABEL_WIDTH := 110.0
const STYLE_WIDTH := 190.0
const ARROW_SIZE := Vector2(46.0, 46.0)
const SWATCH_SIZE := Vector2(30.0, 30.0)

# SWATCH_BORDER: the width of a swatch's border; SWATCH_SELECTED_COLOR / SWATCH_COLOR: the border of the colour worn now / of the others.
const SWATCH_BORDER := 4
const SWATCH_SELECTED_COLOR := Color(1.0, 1.0, 1.0)
const SWATCH_COLOR := Color(0.07, 0.09, 0.14)

# BOTTOM_BUTTON_SIZE: the size of the buttons along the bottom; ARROW_COLOR / STATE_COLOR / STATE_SELECTED_COLOR / BACK_COLOR / RESET_COLOR: their colours.
const BOTTOM_BUTTON_SIZE := Vector2(220.0, 54.0)
const STATE_BUTTON_SIZE := Vector2(70.0, 40.0)
const ARROW_COLOR := Color(0.17, 0.32, 0.52)
const STATE_COLOR := Color(0.17, 0.32, 0.52)
const STATE_SELECTED_COLOR := Color(0.85, 0.5, 0.12)
const BACK_COLOR := Color(0.2, 0.55, 0.9)
const RESET_COLOR := Color(0.55, 0.3, 0.2)

const ATTACKS_HINT := "ATTACKS ARE SOLD IN THE SHOP, UNDER GADGETS. WHAT IS EQUIPPED IS KEPT."

const HINT := "PICK A WHOLE OUTFIT, OR A STYLE FOR EACH PIECE, AND A COLOUR WITH THE SWATCHES. WHAT YOU WEAR IS KEPT."

# OUTFIT_LABEL: the name of the row that picks a whole outfit; CUSTOM_OUTFIT: what it says when the hero wears a mix of the player's own.
const OUTFIT_LABEL := "OUTFIT"
const CUSTOM_OUTFIT := "CUSTOM"

var _sprite: PlayerSprite
var _state: StringName = &"idle"
var _style_labels := {}       # slot -> the label between its arrows
var _outfit_label: Label      # the name of the outfit worn (the label between the arrows of the OUTFIT row)
var _swatches := {}           # slot -> {colour id -> its button}
var _state_buttons := {}      # state -> its button
var _back: Button
var _tab: StringName = &"clothing"
var _tab_buttons := {}        # tab id -> its button
var _pages := {}              # tab id -> its page
var _attack_buttons := {}     # attack id -> its button, for the open kind
var _kind := AttackShelf.LIGHT
var _kind_buttons := {}       # attack kind -> its tab
var _attack_grid: GridContainer
var _shop_button: Button
var _clothing_only: Array[Control] = []    # what is shown with the CLOTHING page only
var _hint_label: Label


## Show the window under `parent`.
static func open(parent: Node) -> WardrobePanel:
	var panel := WardrobePanel.new()
	parent.add_child(panel)
	return panel


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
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
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(HazardStrip.make(STRIP_HEIGHT))
	column.add_child(_header())
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 28)
	middle.add_child(_preview_column())
	var pages := {&"clothing": _slot_column(), &"attacks": _attack_column(), &"vehicles": _vehicle_column()}
	for id: StringName in pages:
		var page: Control = pages[id]
		page.custom_minimum_size = PAGE_SIZE
		middle.add_child(page)
		_pages[id] = page
	column.add_child(middle)
	_hint_label = _hint(HINT)
	column.add_child(_hint_label)
	column.add_child(_bottom_row())
	show_tab(_tab)
	_back.grab_focus()


func _process(delta: float) -> void:
	_sprite.update_pose(_state, 1, delta)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and int(event.physical_keycode) == KeyBindings.CANCEL_KEY:
		get_viewport().set_input_as_handled()
		_close()


# ---------------------------------------------------------------------------------------------------------------------------
# building the window
# ---------------------------------------------------------------------------------------------------------------------------
func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var icon := TextureRect.new()
	icon.texture = AssetPaths.ui("icon_wardrobe")
	icon.custom_minimum_size = HEADER_ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	row.add_child(_label("CUSTOMIZE", TITLE_SIZE, HackStyle.MINT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(_tab_row())      # (in the title row, so the window is no taller than the screen has room for)
	return row


func _label(text: String, size: int, color: Color = HackStyle.TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	HackStyle.style_text(label, color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _hint(text: String) -> Label:
	var label := _label(text, HINT_SIZE, Color(HackStyle.TEXT, 0.6))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(PANEL_WIDTH - 60.0, 0.0)
	return label


## The hero in a box, and the buttons that say how they stand.
func _preview_column() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	var box := Panel.new()
	box.custom_minimum_size = PREVIEW_SIZE
	box.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = PREVIEW_COLOR
	style.set_corner_radius_all(8)
	box.add_theme_stylebox_override("panel", style)
	var figure := Node2D.new()
	figure.position = PREVIEW_FEET
	figure.scale = Vector2(PREVIEW_SCALE, PREVIEW_SCALE)
	_sprite = PlayerSprite.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST      # (the flat blocky art stays crisp when it is drawn big)
	figure.add_child(_sprite)
	box.add_child(figure)
	column.add_child(box)
	var states := HBoxContainer.new()
	states.add_theme_constant_override("separation", 6)
	for entry: Dictionary in PREVIEW_STATES:
		var button := Button.new()
		button.text = entry["label"]
		button.custom_minimum_size = STATE_BUTTON_SIZE
		button.add_theme_font_size_override("font_size", HINT_SIZE)
		button.pressed.connect(_show_state.bind(entry["state"]))
		states.add_child(button)
		_state_buttons[entry["state"]] = button
	column.add_child(states)
	return column


## A row for every slot: its name, the arrows round its style's name, and the swatches of its colours.
func _slot_column() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.add_child(_outfit_row())
	for slot in WardrobeCatalog.SLOTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := _label(String(WardrobeCatalog.LABELS[slot]), ROW_SIZE, HackStyle.CYAN)
		name_label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
		row.add_child(name_label)
		row.add_child(_arrow("<", _step.bind(slot, -1)))
		var style_label := _label("", ROW_SIZE)
		style_label.custom_minimum_size = Vector2(STYLE_WIDTH, 0.0)
		style_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(style_label)
		_style_labels[slot] = style_label
		row.add_child(_arrow(">", _step.bind(slot, 1)))
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(14.0, 0.0)
		row.add_child(gap)
		_swatches[slot] = {}
		for entry: Dictionary in WardrobeCatalog.palette(slot):
			var swatch := Button.new()
			swatch.custom_minimum_size = SWATCH_SIZE
			swatch.tooltip_text = entry["label"]
			swatch.pressed.connect(_pick_color.bind(slot, entry["id"]))
			row.add_child(swatch)
			_swatches[slot][entry["id"]] = swatch
		column.add_child(row)
	return column


func _tab_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for entry: Dictionary in TABS:
		var button := Button.new()
		button.text = entry["label"]
		button.custom_minimum_size = TAB_SIZE
		button.add_theme_font_size_override("font_size", ROW_SIZE)
		button.pressed.connect(func() -> void:
			Sfx.play(get_tree(), Sfx.CLICK)
			show_tab(entry["id"]))
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
		_tab_buttons[entry["id"]] = button
	return row


## The page of the attacks: the tabs of the two kinds, the grid of what is owned (filled by _list_attacks()) and the way to the shop.
func _attack_column() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", CARD_GAP)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", CARD_GAP)
	for entry: Dictionary in AttackShelf.KINDS:
		var button := Button.new()
		button.text = entry["label"]
		button.custom_minimum_size = KIND_SIZE
		button.add_theme_font_size_override("font_size", ROW_SIZE)
		button.pressed.connect(func() -> void:
			Sfx.play(get_tree(), Sfx.CLICK)
			show_kind(entry["id"]))
		tabs.add_child(button)
		_kind_buttons[entry["id"]] = button
	column.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_attack_grid = GridContainer.new()
	_attack_grid.columns = ATTACK_COLUMNS
	_attack_grid.add_theme_constant_override("h_separation", CARD_GAP)
	_attack_grid.add_theme_constant_override("v_separation", CARD_GAP)
	scroll.add_child(_attack_grid)
	_shop_button = _button(SHOP_TEXT, BACK_COLOR)
	_shop_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_shop_button.pressed.connect(_go_to_shop)
	column.add_child(_shop_button)
	return column


## Open the attacks' tab of `kind`.
func show_kind(kind: StringName) -> void:
	_kind = kind
	_list_attacks()
	_refresh()


## Every attack of `kind` there is (a function of its own, so that a preview can fill the screen with many).
func _attacks(kind: StringName) -> Array[Dictionary]:
	return AttackShelf.items(kind)


## A card for every attack of the open kind that the player owns, and the way to the shop if there are more to be had.
func _list_attacks() -> void:
	for child in _attack_grid.get_children():
		_attack_grid.remove_child(child)
		child.queue_free()
	_attack_buttons.clear()
	var more := false
	for item in _attacks(_kind):
		if AttackShelf.usable(_kind, item["id"]):
			_attack_grid.add_child(_attack_card(item))
		else:
			more = true
	_shop_button.visible = more


## An attack's picture, its name and its button.
func _attack_card(item: Dictionary) -> Control:
	var id: StringName = item["id"]
	var card := PanelContainer.new()
	card.custom_minimum_size = ATTACK_CARD
	card.mouse_filter = Control.MOUSE_FILTER_PASS      # (a finger dragged over a card scrolls the grid)
	card.add_theme_stylebox_override("panel", HackStyle.inset(HackStyle.CYAN_DIM, 10))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var icon := TextureRect.new()
	icon.texture = item["icon"]
	icon.custom_minimum_size = ATTACK_ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	column.add_child(icon)
	var name_label := _label(item["label"], CARD_FONT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)
	var button := Button.new()
	button.custom_minimum_size = EQUIP_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", CARD_FONT)
	button.pressed.connect(_equip.bind(id))
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	column.add_child(button)
	_attack_buttons[id] = button
	return card


func _vehicle_column() -> Control:
	var note := _label(VEHICLES_TEXT, ROW_SIZE, Color(HackStyle.TEXT, 0.7))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return note


## Open a tab: its page is shown, and what belongs to clothing only goes with the CLOTHING page.
func show_tab(id: StringName) -> void:
	_tab = id
	if id == &"attacks":
		_list_attacks()      # (what is owned may have changed)
	for key: StringName in _pages:
		(_pages[key] as Control).visible = key == id
	for control in _clothing_only:
		control.visible = id == &"clothing"
	_hint_label.text = HINT if id == &"clothing" else (ATTACKS_HINT if id == &"attacks" else "")
	_refresh()


## The OUTFIT row: its arrows put on the next whole outfit (WardrobeCatalog.OUTFITS), and the label says which one is worn ("CUSTOM" for a mix of the player's own).
func _outfit_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name_label := _label(OUTFIT_LABEL, ROW_SIZE, HackStyle.CYAN)
	name_label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
	row.add_child(name_label)
	row.add_child(_arrow("<", _step_outfit.bind(-1)))
	_outfit_label = _label("", ROW_SIZE)
	_outfit_label.custom_minimum_size = Vector2(STYLE_WIDTH, 0.0)
	_outfit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_outfit_label)
	row.add_child(_arrow(">", _step_outfit.bind(1)))
	return row


## An arrow button that calls `action` when pressed.
func _arrow(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = ARROW_SIZE
	button.add_theme_font_size_override("font_size", ROW_SIZE + 4)
	HackStyle.style_button(button, ARROW_COLOR)
	button.pressed.connect(action)
	return button


func _bottom_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_END
	var random := _button("RANDOM", ARROW_COLOR)
	random.pressed.connect(func() -> void:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		Wardrobe.shuffle(rng)
		_refresh())
	row.add_child(random)
	_clothing_only.append(random)
	var original := _button("ORIGINAL", RESET_COLOR)
	original.pressed.connect(func() -> void:
		Wardrobe.reset()
		_refresh())
	row.add_child(original)
	_clothing_only.append(original)
	_back = _button("BACK", BACK_COLOR)
	_back.pressed.connect(_close)
	row.add_child(_back)
	return row


func _button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BOTTOM_BUTTON_SIZE
	button.add_theme_font_size_override("font_size", ROW_SIZE + 2)
	HackStyle.style_button(button, color)
	button.pressed.connect(func() -> void: Sfx.play(get_tree(), Sfx.CLICK))
	return button


# ---------------------------------------------------------------------------------------------------------------------------
# what the player does
# ---------------------------------------------------------------------------------------------------------------------------
func _step(slot: StringName, step: int) -> void:
	Sfx.play(get_tree(), Sfx.CLICK)
	Wardrobe.step_style(slot, step)
	_refresh()


func _equip(id: StringName) -> void:
	Sfx.play(get_tree(), Sfx.CLICK)
	AttackShelf.equip(_kind, id)
	_refresh()


func _step_outfit(step: int) -> void:
	Sfx.play(get_tree(), Sfx.CLICK)
	Wardrobe.step_preset(step)
	_refresh()


func _pick_color(slot: StringName, id: StringName) -> void:
	Sfx.play(get_tree(), Sfx.CLICK)
	Wardrobe.change(slot, &"", id)
	_refresh()


func _show_state(state: StringName) -> void:
	Sfx.play(get_tree(), Sfx.CLICK)
	_state = state
	_refresh()


## Show what is worn now: every slot's style, which swatch is the one worn, which way the hero is shown.
func _refresh() -> void:
	var outfit := Wardrobe.outfit()
	OutfitComposer.warm_up(self, outfit)       # (the other poses are made while the player looks at this one, so walking, jumping and shooting show at once)
	var preset := WardrobeCatalog.outfit_preset(outfit.preset_id())
	_outfit_label.text = String(preset["label"]) if not preset.is_empty() else CUSTOM_OUTFIT
	for slot in WardrobeCatalog.SLOTS:
		(_style_labels[slot] as Label).text = String(WardrobeCatalog.style_entry(slot, outfit.style(slot))["label"])
		var fixed := WardrobeCatalog.fixed_color(slot, outfit.style(slot)) != &""      # (a style with a colour of its own has no swatches)
		for id in _swatches[slot]:
			(_swatches[slot][id] as Button).visible = not fixed
			_style_swatch(_swatches[slot][id], WardrobeCatalog.color_entry(slot, id)["color"], id == outfit.color_id(slot))
	for tab: StringName in _tab_buttons:
		HackStyle.style_button(_tab_buttons[tab], STATE_SELECTED_COLOR if tab == _tab else STATE_COLOR)
	for kind: StringName in _kind_buttons:
		HackStyle.style_button(_kind_buttons[kind], STATE_SELECTED_COLOR if kind == _kind else STATE_COLOR)
	for id: StringName in _attack_buttons:
		_style_equip(_attack_buttons[id], AttackShelf.equipped(_kind) == id)
	for state in _state_buttons:
		HackStyle.style_button(_state_buttons[state], STATE_SELECTED_COLOR if state == _state else STATE_COLOR)


## An attack's button: equipped, or ready to be equipped.
func _style_equip(button: Button, worn: bool) -> void:
	button.text = EQUIPPED_TEXT if worn else EQUIP_TEXT
	HackStyle.style_button(button, STATE_SELECTED_COLOR if worn else STATE_COLOR)


## A swatch: a flat square of its colour, with a bright border when it is the one worn.
func _style_swatch(button: Button, color: Color, worn: bool) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = SWATCH_SELECTED_COLOR if worn else SWATCH_COLOR
	box.set_border_width_all(SWATCH_BORDER)
	box.set_corner_radius_all(6)
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, box)


func _go_to_shop() -> void:
	Sfx.play(get_tree(), Sfx.CLICK)
	shop_requested.emit(_kind)
	queue_free()


func _close() -> void:
	closed.emit()
	queue_free()
