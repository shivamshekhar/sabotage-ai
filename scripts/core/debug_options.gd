class_name DebugOptions
extends RefCounted
## The debug options: things a tester switches on to try the game quickly (every outfit unlocked, infinite health, enemies that die in one hit, a faster hero, tokens for the shop...). They exist
## only in a debug build (see DebugMode); in a production build every accessor gives the normal value whatever was set. They are listed in PARAMS, and the debug window (DebugPanel) builds
## its rows from that list, so a new option is one entry there and one accessor here. They are kept between runs in a file (user://debug_options.cfg), only in a debug build, so a tester does not
## switch them on again every time; a headless run (the automated tests) never reads or writes the default file.
##
##   if DebugOptions.infinite_health():
##       return false

# Kind: a TOGGLE (on or off), a SLIDER (a number between "min" and "max" in steps of "step") or an ACTION (a button that does something once).
enum Kind { TOGGLE, SLIDER, ACTION }

# PARAMS: every option, in the order the window lists them: "id", the "label" it shows, its "kind" and, for a toggle or a slider, its "default" (the normal value), for a slider also "min",
# "max" and "step", and for an action the "amount" it uses if it has one.
const PARAMS := [
	{"id": &"unlock_outfits", "label": "UNLOCK ALL SHOP ITEMS", "kind": Kind.TOGGLE, "default": false},
	{"id": &"infinite_health", "label": "INFINITE HEALTH", "kind": Kind.TOGGLE, "default": false},
	{"id": &"infinite_energy", "label": "INFINITE ENERGY", "kind": Kind.TOGGLE, "default": false},
	{"id": &"one_hit_kills", "label": "ONE-HIT KILLS", "kind": Kind.TOGGLE, "default": false},
	{"id": &"damage_taken", "label": "DAMAGE TAKEN", "kind": Kind.SLIDER, "default": 1.0, "min": 0.0, "max": 3.0, "step": 0.25},
	{"id": &"player_speed", "label": "PLAYER SPEED", "kind": Kind.SLIDER, "default": 1.0, "min": 0.5, "max": 3.0, "step": 0.25},
	{"id": &"game_speed", "label": "GAME SPEED", "kind": Kind.SLIDER, "default": 1.0, "min": 0.25, "max": 3.0, "step": 0.25},
	{"id": &"add_tokens_100", "label": "ADD 100 TOKENS", "kind": Kind.ACTION, "amount": 100},
	{"id": &"add_tokens_1000", "label": "ADD 1000 TOKENS", "kind": Kind.ACTION, "amount": 1000},
	{"id": &"reset_wallet", "label": "EMPTY THE WALLET (TOKENS AND PURCHASES)", "kind": Kind.ACTION},
	{"id": &"reset_options", "label": "RESET ALL OPTIONS", "kind": Kind.ACTION},
]

# DEFAULT_FILE: where the options are kept. `file` is the one in use (a test points it somewhere else). SECTION: the section of the file.
const DEFAULT_FILE := "user://debug_options.cfg"
const SECTION := "options"

static var file := DEFAULT_FILE

static var _values := {}
static var _loaded := false


## The value of an option (what the toggle or slider says), or its normal value if this is not a debug build.
static func value(id: StringName) -> Variant:
	var param := param_for(id)
	if param.is_empty() or param["kind"] == Kind.ACTION:
		return null
	if not DebugMode.available():
		return param["default"]
	_ensure_loaded()
	return _values.get(id, param["default"])


## Set an option (clamped to a slider's range). Nothing happens in a production build.
static func set_value(id: StringName, new_value: Variant) -> void:
	var param := param_for(id)
	if param.is_empty() or param["kind"] == Kind.ACTION or not DebugMode.available():
		return
	if param["kind"] == Kind.SLIDER:
		new_value = clampf(float(new_value), float(param["min"]), float(param["max"]))
	_ensure_loaded()
	_values[id] = new_value
	_apply(id)
	save()


## Do an action (add tokens, empty the wallet, reset the options). Nothing happens in a production build.
static func run_action(id: StringName) -> void:
	if not DebugMode.available():
		return
	var param := param_for(id)
	match id:
		&"add_tokens_100", &"add_tokens_1000":
			Wallet.add(int(param["amount"]))
		&"reset_wallet":
			Wallet.forget()
			Wallet.save()
		&"reset_options":
			reset()


## Every option back to normal.
static func reset() -> void:
	_loaded = true
	_values.clear()
	for param: Dictionary in PARAMS:
		if param["kind"] != Kind.ACTION:
			_apply(param["id"])
	save()


## Write the options to their file (nothing in a production build, nor in a headless run with the default file).
static func save() -> void:
	if not DebugMode.available() or (file == DEFAULT_FILE and DisplayServer.get_name() == "headless"):
		return
	var cfg := ConfigFile.new()
	for id: StringName in _values:
		cfg.set_value(SECTION, String(id), _values[id])
	cfg.save(file)


## Forget what was read and every option, without touching the file: for tests.
static func forget() -> void:
	_loaded = true
	_values.clear()
	Engine.time_scale = 1.0


## Read the file, once (a debug build only), and put what it says to work (the speed of the game).
static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if file == DEFAULT_FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	if cfg.load(file) != OK:
		return
	for param: Dictionary in PARAMS:
		if param["kind"] == Kind.ACTION or not cfg.has_section_key(SECTION, String(param["id"])):
			continue
		var saved: Variant = cfg.get_value(SECTION, String(param["id"]))
		_values[param["id"]] = clampf(float(saved), float(param["min"]), float(param["max"])) if param["kind"] == Kind.SLIDER else bool(saved)
		_apply(param["id"])


## The entry of an option in PARAMS (empty if there is none).
static func param_for(id: StringName) -> Dictionary:
	for param: Dictionary in PARAMS:
		if param["id"] == id:
			return param
	return {}


static func unlock_outfits() -> bool:
	return bool(value(&"unlock_outfits"))


static func infinite_health() -> bool:
	return bool(value(&"infinite_health"))


static func infinite_energy() -> bool:
	return bool(value(&"infinite_energy"))


static func one_hit_kills() -> bool:
	return bool(value(&"one_hit_kills"))


## What the damage the player takes is multiplied by (1 = normal, 0 = none).
static func damage_taken() -> float:
	return float(value(&"damage_taken"))


## What the player's running speed is multiplied by.
static func player_speed() -> float:
	return float(value(&"player_speed"))


## An option that has an effect of its own when it is set: the speed of the whole game.
static func _apply(id: StringName) -> void:
	if id == &"game_speed":
		Engine.time_scale = float(value(&"game_speed"))
