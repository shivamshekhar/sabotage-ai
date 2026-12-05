class_name Progress
extends RefCounted
## The levels the player has cleared, kept between runs in a file (user://progress.cfg). A cleared level can be played again from the title screen's LEVELS (LevelsPanel).
##
## A headless run (the automated tests) never reads or writes the player's own file, so a test always starts with nothing cleared.

# DEFAULT_FILE: where it is kept. `file` is the one in use (a test points it somewhere else).
const DEFAULT_FILE := "user://progress.cfg"

const SECTION := "progress"
const KEY_CLEARED := "cleared"

static var file := DEFAULT_FILE

static var _cleared: Array[String] = []
static var _loaded := false


## True if the level `id` has been finished at least once.
static func is_cleared(id: String) -> bool:
	_ensure_loaded()
	return _cleared.has(id)


## Remember that the level `id` has been finished (only the levels of the game count, not the test level or a level file).
static func clear(id: String) -> void:
	_ensure_loaded()
	if not LevelData.is_campaign(id) or _cleared.has(id):
		return
	_cleared.append(id)
	if file == DEFAULT_FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, KEY_CLEARED, _cleared)
	cfg.save(file)


## Forget what was read and cleared, without touching the file: for tests.
static func forget() -> void:
	_loaded = true
	_cleared = []


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if file == DEFAULT_FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	if cfg.load(file) == OK:
		_cleared.assign(cfg.get_value(SECTION, KEY_CLEARED, []))
