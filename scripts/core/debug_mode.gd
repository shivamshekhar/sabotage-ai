class_name DebugMode
extends RefCounted
## Whether this is a DEBUG build: only a debug build has the debug options (DebugOptions: unlock every outfit, infinite health, ...), which the settings window reaches through a DEBUG OPTIONS
## button. A production build never has them: the release builds on GitHub (the APK, the web page) are always production.
##
## How a build becomes a debug build: the file DEBUG_FLAG_FILE ({"debug": true}) is in it. Nothing in the repository makes that file (it is git-ignored, and the GitHub workflows check it is not there);
## tools/export_preset.sh makes it for the length of one export when it is run with the environment variable DEBUG_BUILD=1, and removes it again (and removes a stale one, when the
## variable is not set). Running the project from the Godot editor or with the engine's own program (godot --path .) is a debug run too, so developers have the options. A running game
## never looks at an environment variable: a player cannot switch the options on.
##
##   if DebugMode.available(): add_debug_button()

# DEBUG_FLAG_FILE: the file that makes an exported build a debug build; DEBUG_KEY: the key in it that must be true. ENV_BUILD_VARIABLE: the environment variable tools/export_preset.sh reads.
const DEBUG_FLAG_FILE := "res://debug_build.json"
const DEBUG_KEY := "debug"
const ENV_BUILD_VARIABLE := "DEBUG_BUILD"

## True makes available() say no whatever the build is (a test pretends to be a production build).
static var force_production := false


## True if the debug options exist in this build.
static func available() -> bool:
	if force_production:
		return false
	var flag_text := FileAccess.get_file_as_string(DEBUG_FLAG_FILE) if FileAccess.file_exists(DEBUG_FLAG_FILE) else ""
	return available_for(OS.has_feature("editor"), flag_text)


## The rule: debug when run from the editor / the engine's own program (`in_editor`), or when the flag file's text (`flag_text`; empty if there is no such file) says {"debug": true}.
## Anything else, an empty or broken file included, is production.
static func available_for(in_editor: bool, flag_text: String) -> bool:
	if in_editor:
		return true
	var json := JSON.new()                              # (not JSON.parse_string: a broken file must not print an error, it is just not a debug build)
	if flag_text == "" or json.parse(flag_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return false
	return is_same((json.data as Dictionary).get(DEBUG_KEY, false), true)
