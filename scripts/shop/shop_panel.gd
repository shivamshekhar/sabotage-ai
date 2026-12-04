class_name ShopPanel
extends CanvasLayer
## The shop, in the game's own look (see HackStyle): what the player spends their Tokens on. A column of categories down the left (GADGETS, VEHICLES, WARDROBE) and what a category sells
## on the right; the number of Tokens the player has is at the top right. GADGETS sells light and heavy attacks (see AttackShelf): a tab for each, a grid that scrolls, what can
## still be bought first (cheapest first), and a switch that hides what is owned; WARDROBE sells
## outfits (see WardrobeCatalog.OUTFITS). Each has a card with its picture (an outfit: the hero wearing it), its price and a BUY button that asks first (ConfirmDialog). What is bought stays on its card, dimmed, with a green tick, and is in CUSTOMIZE from then on.
## Vehicles are a place for what the game will sell later.
##
##   var shop := ShopPanel.open(self)
##   shop.closed.connect(on_closed)

signal closed

# LAYER: the canvas layer of the window: above the menus under it, below a question it asks (ConfirmDialog.LAYER).
const LAYER := 40

# PANEL_WIDTH / PANEL_HEIGHT: the window's size in pixels, in the game's 1280x720 reference screen.
const PANEL_WIDTH := 1120.0
const PANEL_HEIGHT := 600.0

# PANEL_MARGIN: the space inside the window's edge (HackStyle.panel()). GOODS_WIDTH: the width of the area that shows what a category sells: the window's width less its margins, the
# column of categories and the gap beside it. It never changes.
const PANEL_MARGIN := 22.0
const CATEGORY_GAP := 20.0

# STRIP_HEIGHT: the hazard stripe along the top. TITLE_ICON: the size of the shop's picture in the title row. TITLE_SIZE / ROW_SIZE / HINT_SIZE / COUNT_SIZE: font sizes.
const STRIP_HEIGHT := 12.0
const TITLE_ICON := Vector2(56.0, 56.0)
const TITLE_SIZE := 25
const ROW_SIZE := 16
const HINT_SIZE := 12
const COUNT_SIZE := 22

# TOKEN_ICON: the size of the token's picture beside a number. TOKEN_COLOR: the colour of the numbers of Tokens; SHORT_COLOR: a price the player cannot pay yet.
const TOKEN_ICON := Vector2(36.0, 36.0)
const TOKEN_COLOR := Color(0.5, 1.0, 0.65)
const SHORT_COLOR := Color(1.0, 0.45, 0.4)

# CATEGORY_BUTTON: the size of a category button. CATEGORY_COLOR / CATEGORY_ACTIVE_COLOR: a category at rest / the one that is open.
const CATEGORY_BUTTON := Vector2(200.0, 62.0)
const CATEGORY_COLOR := Color(0.15, 0.23, 0.36)
const CATEGORY_ACTIVE_COLOR := Color(0.2, 0.5, 0.85)

# CATEGORIES: the categories from top to bottom: the id, the name, its icon (a picture in assets/common/ui/icons/) and the text shown instead of goods when it sells nothing yet ("" for the
# one that sells something).
const CATEGORIES := [
	{"id": &"gadgets", "label": "GADGETS", "icon": "icon_gadgets", "empty": ""},
	{"id": &"vehicles", "label": "VEHICLES", "icon": "icon_vehicles", "empty": "NEW VEHICLES ARE COMING SOON."},
	{"id": &"wardrobe", "label": "WARDROBE", "icon": "icon_wardrobe", "empty": ""},
]

# The bar over the gadgets: a tab for each kind of attack (its name and how many are sold) and the switch that hides what is owned. TAB_SIZE / FILTER_SIZE: their sizes.
const TAB_TEXT := "%s %d"
const HIDE_TEXT := "HIDE OWNED"
const SHOW_TEXT := "SHOW OWNED"
const NOTHING_TEXT := "YOU OWN THEM ALL."
const TAB_SIZE := Vector2(180.0, 40.0)
const FILTER_SIZE := Vector2(200.0, 40.0)

# An attack's card is lower than an outfit's, so that two rows show at once. COMPACT_CARD: its size; COMPACT_PICTURE: of its picture; COMPACT_BUY: of its button; COMPACT_TICK: of the
# tick; COMPACT_TOKEN: of the token beside its price; COMPACT_GAP: the space between its lines.
const COMPACT_CARD := Vector2(156.0, 168.0)
const COMPACT_PICTURE := Vector2(136.0, 52.0)
const COMPACT_BUY := Vector2(120.0, 34.0)
const COMPACT_TICK := Vector2(30.0, 30.0)
const COMPACT_TOKEN := Vector2(24.0, 24.0)
const COMPACT_GAP := 3

# CATEGORY_ICON: the width of a category button's icon.
const CATEGORY_ICON := 40

const GOODS_WIDTH := PANEL_WIDTH - 2.0 * PANEL_MARGIN - CATEGORY_BUTTON.x - CATEGORY_GAP

# OPENING_CATEGORY: the category that is open when the shop opens.
const OPENING_CATEGORY := &"wardrobe"

# CARD_SIZE: the size of an outfit's card. CARD_COLUMNS: how many cards are in a row. CARD_GAP: the space between two cards. PORTRAIT_SIZE: the size of the hero's picture on a card.
# OWNED_DIM: how dim (0 to 1) a bought outfit's card is. TICK_SIZE: the size of the green tick on it.
const CARD_SIZE := Vector2(156.0, 252.0)
const CARD_COLUMNS := 5
const CARD_GAP := 10
const PORTRAIT_SIZE := Vector2(136.0, 112.0)
const OWNED_DIM := 0.5
const TICK_SIZE := Vector2(40.0, 40.0)

# CARD_LABEL_SIZE: the font size of an outfit's name on its card.
const CARD_LABEL_SIZE := 11

# BUY_BUTTON: the size of a BUY button. BUY_COLOR / BACK_COLOR: the buttons' colours. BACK_BUTTON: the size of the BACK button.
const BUY_BUTTON := Vector2(120.0, 40.0)
const BUY_COLOR := Color(0.2, 0.55, 0.9)
const BUY_CONFIRM_COLOR := Color(0.18, 0.6, 0.3)
const BACK_COLOR := Color(0.2, 0.55, 0.9)
const BACK_BUTTON := Vector2(220.0, 54.0)

# The words on the screen.
const BOUGHT_TEXT := "BOUGHT"
const ASK_TITLE := "BUY %s?"
const ASK_HINT := "%d TOKENS WILL BE DEDUCTED."
const ASK_BUTTON := "YES, BUY IT"

var _category := OPENING_CATEGORY
var _goods: VBoxContainer
var _scroll: ScrollContainer
var _bar: HBoxContainer          # the tabs and the filter of the gadgets
var _kind := AttackShelf.LIGHT
var _hide_owned := false
var _tab_buttons := {}           # attack kind -> its tab
var _filter: Button
var _scrolled_category: StringName
var _count: Label
var _category_buttons := {}
var _shown_version := -1
var _question: ConfirmDialog
var _back: Button


## Show the shop under `parent`, with `category` (an id of CATEGORIES) open, and among the gadgets the tab of the attack `kind`.
static func open(parent: Node, category := OPENING_CATEGORY, kind := AttackShelf.LIGHT) -> ShopPanel:
	var panel := ShopPanel.new()
	panel._category = category
	panel._kind = kind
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
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, PANEL_HEIGHT)
	panel.add_theme_stylebox_override("panel", HackStyle.panel())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(HazardStrip.make(STRIP_HEIGHT))
	column.add_child(_header())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", int(CATEGORY_GAP))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	body.add_child(_categories())
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", CARD_GAP)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	_bar = _attack_bar()
	right.add_child(_bar)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(GOODS_WIDTH, 0.0)       # (the width of the goods is fixed, so the window does not change width from one category to the next)
	_scroll.size_flags_horizontal = Control.SIZE_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(_scroll)
	_goods = VBoxContainer.new()
	_goods.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_goods)
	_back = _button("BACK", BACK_COLOR, BACK_BUTTON, close)
	_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_back)
	_show_category(_category)
	_back.grab_focus()


func _input(event: InputEvent) -> void:
	if _question != null:
		return
	if event is InputEventKey and event.pressed and not event.echo and int(event.physical_keycode) == KeyBindings.CANCEL_KEY:
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	if _shown_version != Wallet.version:
		_shown_version = Wallet.version
		_count.text = str(Wallet.tokens)
		_show_category(_category)


## Close the shop.
func close() -> void:
	closed.emit()
	queue_free()


## The title row: the shop's picture and name on the left, the Tokens the player has on the right.
func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var icon := TextureRect.new()
	icon.texture = AssetPaths.ui("icon_shop")
	icon.custom_minimum_size = TITLE_ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	row.add_child(_label("SHOP", TITLE_SIZE, HackStyle.ORANGE))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var wallet := HBoxContainer.new()
	wallet.add_theme_constant_override("separation", 10)
	wallet.add_child(_token_icon())
	_count = _label(str(Wallet.tokens), COUNT_SIZE, TOKEN_COLOR)
	wallet.add_child(_count)
	row.add_child(wallet)
	return row


func _categories() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	for entry: Dictionary in CATEGORIES:
		var id: StringName = entry["id"]
		var button := _button(str(entry["label"]), CATEGORY_COLOR, CATEGORY_BUTTON, func() -> void: _show_category(id))
		button.icon = AssetPaths.ui(str(entry["icon"]))
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("icon_max_width", CATEGORY_ICON)
		button.add_theme_constant_override("h_separation", 12)
		column.add_child(button)
		_category_buttons[id] = button
	return column


## Open a category: its button lights up and its goods are shown (or the note that it sells nothing yet).
func _show_category(id: StringName) -> void:
	_category = id
	_bar.visible = id == &"gadgets"
	for key: StringName in _category_buttons:
		HackStyle.style_button(_category_buttons[key], CATEGORY_ACTIVE_COLOR if key == id else CATEGORY_COLOR)
	for child in _goods.get_children():
		_goods.remove_child(child)
		child.queue_free()
	var empty := ""
	_scroll.scroll_vertical = 0 if _scrolled_category != id else _scroll.scroll_vertical
	_scrolled_category = id
	for entry: Dictionary in CATEGORIES:
		if entry["id"] == id:
			empty = str(entry["empty"])
	if empty != "":
		var note := _label(empty, ROW_SIZE, Color(HackStyle.TEXT, 0.7))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(400.0, 0.0)
		note.size_flags_vertical = Control.SIZE_EXPAND_FILL
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_goods.add_child(note)
		return
	if id == &"gadgets":
		_show_attacks()
		return
	var grid := _grid()
	for outfit: Dictionary in WardrobeCatalog.shop_outfits():
		var worn := Outfit.new()
		worn.wear(outfit["id"])
		var picture := OutfitComposer.texture(worn, CharacterPoses.standing(CharacterPoses.CHARACTER_HERO))
		grid.add_child(_card(outfit["id"], str(outfit["label"]), WardrobeCatalog.price(outfit["id"]), picture))


## The bar over the gadgets.
func _attack_bar() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", CARD_GAP)
	for entry: Dictionary in AttackShelf.KINDS:
		var kind: StringName = entry["id"]
		_tab_buttons[kind] = _button("", CATEGORY_COLOR, TAB_SIZE, func() -> void: show_kind(kind))
		row.add_child(_tab_buttons[kind])
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_filter = _button(HIDE_TEXT, CATEGORY_COLOR, FILTER_SIZE, func() -> void:
		_hide_owned = not _hide_owned
		_scroll.scroll_vertical = 0
		_show_category(_category))
	row.add_child(_filter)
	return row


## Open the gadgets' tab of the attack `kind`.
func show_kind(kind: StringName) -> void:
	_kind = kind
	_scroll.scroll_vertical = 0
	_show_category(_category)


## The attacks of `kind` that are for sale (the free ones are not).
func _for_sale(kind: StringName) -> Array[Dictionary]:
	return AttackShelf.items(kind).filter(func(item: Dictionary) -> bool: return item["price"] > 0)


## The grid of the open tab: what can still be bought, cheapest first, then (unless hidden) what is owned.
func _show_attacks() -> void:
	for entry: Dictionary in AttackShelf.KINDS:
		var kind: StringName = entry["id"]
		(_tab_buttons[kind] as Button).text = TAB_TEXT % [entry["label"], _for_sale(kind).size()]
		HackStyle.style_button(_tab_buttons[kind], CATEGORY_ACTIVE_COLOR if kind == _kind else CATEGORY_COLOR)
	_filter.text = SHOW_TEXT if _hide_owned else HIDE_TEXT
	var items := _for_sale(_kind)
	var wanted := items.filter(func(item: Dictionary) -> bool: return not Wallet.owns(item["id"]))
	wanted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["price"] < b["price"] if a["price"] != b["price"] else items.find(a) < items.find(b))      # (same price: catalog order)
	if not _hide_owned:
		wanted.append_array(items.filter(func(item: Dictionary) -> bool: return Wallet.owns(item["id"])))
	if wanted.is_empty():
		_goods.add_child(_label(NOTHING_TEXT, ROW_SIZE, Color(HackStyle.TEXT, 0.7)))
		return
	var grid := _grid()
	for item: Dictionary in wanted:
		grid.add_child(_card(item["id"], item["label"], item["price"], item["icon"], true))


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = CARD_COLUMNS
	grid.add_theme_constant_override("h_separation", CARD_GAP)
	grid.add_theme_constant_override("v_separation", CARD_GAP)
	_goods.add_child(grid)
	return grid


## The card of something for sale: its picture, its name, and its price with a BUY button, or (bought) dimmed with a green tick.
func _card(id: StringName, item_name: String, price: int, picture: Texture2D, compact := false) -> Control:
	var picture_size := COMPACT_PICTURE if compact else PORTRAIT_SIZE
	var tick_size := COMPACT_TICK if compact else TICK_SIZE
	var owned := Wallet.owns(id)
	var card := PanelContainer.new()
	card.custom_minimum_size = COMPACT_CARD if compact else CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_PASS      # (a finger dragged over a card scrolls the grid)
	card.add_theme_stylebox_override("panel", HackStyle.inset(HackStyle.CYAN_DIM, 10))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", COMPACT_GAP if compact else 8)
	card.add_child(column)
	var portrait := TextureRect.new()
	portrait.texture = picture
	portrait.custom_minimum_size = picture_size
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.self_modulate = Color(1, 1, 1, OWNED_DIM) if owned else Color.WHITE      # (what is bought is dimmed: the picture and the name, not the tick)
	column.add_child(portrait)
	column.add_child(_label(item_name, CARD_LABEL_SIZE, Color(HackStyle.TEXT, OWNED_DIM) if owned else HackStyle.TEXT))
	if owned:
		column.add_child(_label(BOUGHT_TEXT, CARD_LABEL_SIZE, TOKEN_COLOR))
		var tick := GreenTick.new()                       # (a child of the picture, which does not lay its children out: the tick sits in its corner)
		tick.size = tick_size
		tick.position = Vector2(picture_size.x - tick_size.x, 0.0)
		portrait.add_child(tick)
		return card
	var cost := HBoxContainer.new()
	cost.alignment = BoxContainer.ALIGNMENT_CENTER
	cost.add_theme_constant_override("separation", 8)
	var token := _token_icon()
	if compact:
		token.custom_minimum_size = COMPACT_TOKEN
	cost.add_child(token)
	cost.add_child(_label(str(price), ROW_SIZE, TOKEN_COLOR if Wallet.can_afford(price) else SHORT_COLOR))
	column.add_child(cost)
	var buy := _button("BUY", BUY_COLOR, COMPACT_BUY if compact else BUY_BUTTON, func() -> void: _ask_to_buy(id, item_name, price))
	buy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	buy.disabled = not Wallet.can_afford(price)
	buy.mouse_filter = Control.MOUSE_FILTER_PASS
	column.add_child(buy)
	return card


## "Buy it?": the Tokens are spent only if the player says yes.
func _ask_to_buy(id: StringName, item_name: String, price: int) -> void:
	if _question != null:
		return
	_question = ConfirmDialog.open(self, ASK_TITLE % item_name, ASK_HINT % price, ASK_BUTTON, BUY_CONFIRM_COLOR, true)
	_question.confirmed.connect(func() -> void:
		_question = null
		if Wallet.buy(id, price):
			Sfx.play(get_tree(), Sfx.CONFIRM))
	_question.cancelled.connect(func() -> void: _question = null)


func _token_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = SpriteLibrary.tile("token")
	icon.custom_minimum_size = TOKEN_ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	HackStyle.style_text(label, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
