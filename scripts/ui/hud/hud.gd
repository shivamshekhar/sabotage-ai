class_name Hud
extends CanvasLayer
## The heads-up display along the top of the screen: the score on the left, the level number ("WORLD 1-1", numbered like Super Mario Bros, see LevelData.stage_label()) on the
## right and, in the top-right corner, the menu button that pauses the game (PauseButton, PauseMenu; Esc does the same on a PC). More can be added to the row later. It FLOATS over the game: no bar or panel
## behind it. To stay readable on any background every letter has a thick dark outline and a soft drop shadow. It has a canvas layer of
## its own, so the camera (and its zoom) cannot move or squash it. It sits above the vignette and below the touch controls, banners
## and puzzle windows.

# LAYER: the canvas layer it is drawn on (the vignette is 5, the touch controls 10, banners 19 and 20, puzzle windows 30).
const LAYER := 8

# CAPTION_SIZE / VALUE_SIZE: the font sizes of the small label ("SCORE") and of the number under it.
const CAPTION_SIZE := 12
const VALUE_SIZE := 12

# SIDE_MARGIN / TOP_MARGIN: the space in pixels between the screen's edges and the items.
const SIDE_MARGIN := 32
const TOP_MARGIN := 14

# OUTLINE_SIZE: the thickness in pixels of the dark outline around every letter. SHADOW_OFFSET: how far the soft shadow falls.
const OUTLINE_SIZE := 6
const SHADOW_OFFSET := Vector2(2, 3)

const TEXT := Color(1, 1, 1)
const CAPTION := Color(0.55, 1.0, 0.78)
const OUTLINE := Color(0.02, 0.03, 0.06, 0.95)
const SHADOW := Color(0, 0, 0, 0.7)

# TOKEN_ICON: the size (px) of the token's picture in the counter. TOKEN_GAP: the space between the score and the counter. TOKEN_COLOR: the colour of the number.
const TOKEN_ICON := 40.0
const TOKEN_GAP := 40.0
const TOKEN_COLOR := Color(0.5, 1.0, 0.65)

# LIVES_ICON: the size (px) of the hero's icon in the lives counter. LIVES_COLOR: the colour of the number.
const LIVES_ICON := 32.0
const LIVES_COLOR := Color(1.0, 0.86, 0.45)

# BUTTON_GAP: the space (px) between the level number and the menu button.
const BUTTON_GAP := 22

var _score_label: Label
var _tokens_label: Label
var _shown_tokens := -1
var _lives_label: Label
var _shown_lives := -1
var _lives_icon: TextureRect
var _lives_outfit := -1
var _stage_label: Label
var _shown_score := -1
var _pending_stage := ""


## Add a HUD under `parent` showing the level number `stage`.
static func add_to(parent: Node, stage: String) -> Hud:
	var hud := Hud.new()
	hud.name = "Hud"
	parent.add_child(hud)
	hud.set_stage(stage)
	return hud


func _init() -> void:
	layer = LAYER


func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_left", SIDE_MARGIN)
	margin.add_theme_constant_override("margin_right", SIDE_MARGIN)
	margin.add_theme_constant_override("margin_top", TOP_MARGIN)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	_score_label = _item(row, "SCORE:", "000000", HORIZONTAL_ALIGNMENT_LEFT)
	var token_gap := Control.new()
	token_gap.custom_minimum_size = Vector2(TOKEN_GAP, 0.0)
	token_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(token_gap)
	_tokens_label = _token_counter(row)
	var lives_gap := Control.new()
	lives_gap.custom_minimum_size = Vector2(TOKEN_GAP, 0.0)
	lives_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lives_gap)
	_lives_label = _lives_counter(row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	_stage_label = _item(row, "WORLD:", "1-1", HORIZONTAL_ALIGNMENT_RIGHT)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(BUTTON_GAP, 0.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	var menu_button := PauseButton.new()
	menu_button.name = "MenuButton"
	menu_button.pressed.connect(func() -> void: PauseMenu.open(get_parent()))
	row.add_child(menu_button)
	refresh()


## The Token counter: the token's picture and how many the player has (in the Wallet). Returns the number's label.
func _token_counter(row: HBoxContainer) -> Label:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var icon := TextureRect.new()
	icon.name = "TokenIcon"
	icon.texture = SpriteLibrary.tile("token")
	icon.custom_minimum_size = Vector2(TOKEN_ICON, TOKEN_ICON)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(icon)
	var count := _label("0", VALUE_SIZE, TOKEN_COLOR, HORIZONTAL_ALIGNMENT_LEFT)
	line.add_child(count)
	return count


## The lives counter: the hero's head (pixelated) and "x" and how many lives the player has (GameStats.lives, the one being played included). Returns the number's label.
func _lives_counter(row: HBoxContainer) -> Label:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	_lives_icon = TextureRect.new()
	_lives_icon.name = "LivesIcon"
	_lives_icon.texture = LifeIcon.texture()
	_lives_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST       # (the blocks of the icon show: it is a pixel picture)
	_lives_icon.custom_minimum_size = Vector2(LIVES_ICON, LIVES_ICON)
	_lives_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lives_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lives_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(_lives_icon)
	var count := _label("x 4", VALUE_SIZE, LIVES_COLOR, HORIZONTAL_ALIGNMENT_LEFT)
	line.add_child(count)
	return count


## One item of the row: the caption and the value side by side on one line, in the same size. Returns the value's label.
func _item(row: HBoxContainer, caption: String, value: String, align: HorizontalAlignment) -> Label:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	line.add_child(_label(caption, CAPTION_SIZE, CAPTION, align))
	var big := _label(value, VALUE_SIZE, TEXT, align)
	line.add_child(big)
	return big


func _label(text: String, size: int, color: Color, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", OUTLINE_SIZE)
	l.add_theme_color_override("font_shadow_color", SHADOW)
	l.add_theme_constant_override("shadow_offset_x", int(SHADOW_OFFSET.x))
	l.add_theme_constant_override("shadow_offset_y", int(SHADOW_OFFSET.y))
	l.add_theme_constant_override("shadow_outline_size", OUTLINE_SIZE)
	return l


func set_stage(stage: String) -> void:
	if _stage_label != null:
		_stage_label.text = stage
	else:
		_pending_stage = stage


## Show the current score and level number.
func refresh() -> void:
	if _pending_stage != "":
		_stage_label.text = _pending_stage
	_shown_score = GameStats.score
	_score_label.text = "%06d" % _shown_score
	_shown_tokens = Wallet.tokens
	_tokens_label.text = str(_shown_tokens)
	_shown_lives = GameStats.lives
	_lives_label.text = "x %d" % _shown_lives
	if _lives_outfit != Wardrobe.version:
		_lives_outfit = Wardrobe.version
		_lives_icon.texture = LifeIcon.texture()                 # (the hero's head as dressed now)


func _process(_delta: float) -> void:
	if _shown_score != GameStats.score or _shown_tokens != Wallet.tokens or _shown_lives != GameStats.lives:
		refresh()


## Esc opens the pause menu (while the game is running; a puzzle window that is open has paused it and takes the Esc itself).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and int(event.physical_keycode) == KeyBindings.CANCEL_KEY:
		if PauseMenu.open(get_parent()) != null:
			get_viewport().set_input_as_handled()
