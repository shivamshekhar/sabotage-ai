class_name PlayerProfile
extends RefCounted
## The player's profile: the name they give their hero (shown over the hero in the game). It is kept between runs in a file (user://profile.cfg). There is no name until the player gives one: the
## title screen asks when they first start the game (see NameDialog), and the settings window's PROFILE changes it.
##
## A name is at most MAX_LENGTH characters: letters, digits, spaces, "_" and "-" (the game's font has no others), at least one letter or digit, and nothing a swear word (see ProfanityFilter).
##
## A headless run (the automated tests) never reads or writes the player's own file, so a test always starts with no name.

# DEFAULT_FILE: where the profile is kept. `file` is the one in use (a test points it somewhere else).
const DEFAULT_FILE := "user://profile.cfg"

const SECTION := "profile"
const KEY_NAME := "name"

# MAX_LENGTH: the most characters a name may have. ALLOWED_PUNCTUATION: the characters besides letters, digits and the space that a name may have.
const MAX_LENGTH := 10
const ALLOWED_PUNCTUATION := "_-"

# The reasons a name is refused (what the screen says).
const ERROR_EMPTY := "TYPE A NAME."
const ERROR_LONG := "AT MOST %d CHARACTERS."
const ERROR_CHARACTERS := "LETTERS, NUMBERS, SPACES, _ AND - ONLY."
const ERROR_RUDE := "THAT NAME IS NOT ALLOWED."

static var file := DEFAULT_FILE

## Goes up every time the name changes: what shows it can tell.
static var version := 0

static var _name := ""
static var _loaded := false


## True if the player has given their hero a name.
static func has_name() -> bool:
	_ensure_loaded()
	return _name != ""


## The hero's name as the player typed it ("" if they have not named it).
static func hero_name() -> String:
	_ensure_loaded()
	return _name


## The text to show for the hero: the name in capitals (the game's lettering), or `fallback` if there is no name.
static func display_name(fallback: String) -> String:
	_ensure_loaded()
	return _name.to_upper() if _name != "" else fallback


## Why `candidate` is not a good name (a sentence for the screen), or "" if it is. Spaces at the ends do not count.
static func problem_with(candidate: String) -> String:
	var text := candidate.strip_edges()
	if text == "":
		return ERROR_EMPTY
	if text.length() > MAX_LENGTH:
		return ERROR_LONG % MAX_LENGTH
	var has_letter := false
	for character in text:
		var is_letter := (character >= "a" and character <= "z") or (character >= "A" and character <= "Z") or (character >= "0" and character <= "9")
		has_letter = has_letter or is_letter
		if not is_letter and character != " " and not ALLOWED_PUNCTUATION.contains(character):
			return ERROR_CHARACTERS
	if not has_letter:
		return ERROR_EMPTY
	if ProfanityFilter.contains(text):
		return ERROR_RUDE
	return ""


## Give the hero this name. False (nothing changes) if it is not a good name.
static func give_name(candidate: String) -> bool:
	_ensure_loaded()
	if problem_with(candidate) != "":
		return false
	_name = candidate.strip_edges()
	version += 1
	save()
	return true


## Forget the name, without touching the file: for tests.
static func forget() -> void:
	_loaded = true
	_name = ""
	version += 1


## Write the profile to its file (a headless run with the default file does not).
static func save() -> void:
	if file == DEFAULT_FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, KEY_NAME, _name)
	cfg.save(file)


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if file == DEFAULT_FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	if cfg.load(file) != OK:
		return
	var saved := str(cfg.get_value(SECTION, KEY_NAME, ""))
	if problem_with(saved) == "":                # (a name that is not good, from an edited file, is not used)
		_name = saved.strip_edges()
