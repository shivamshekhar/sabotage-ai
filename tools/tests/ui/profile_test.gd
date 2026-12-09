extends SceneTree
## The hero's name: the profanity filter (the better_profanity package's word list: swear words, spellings with digits, a word inside a longer name, and innocent words that must pass), the rules
## for a name (at most 10 characters, the characters the font has, nothing rude), how it is kept in a file, the dialog that asks for it (the text box, the refusals, the last "are you sure?"),
## the PROFILE window of the settings, and the name over the hero. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/ui/profile_test.gd

# TEST_FILE: where the profile is kept in this test (never the player's own file).
const TEST_FILE := "user://profile_test.cfg"

# BAD_NAMES: names that must be refused as rude. GOOD_NAMES: names that must be allowed (Indian first names among them, and innocent words that only contain a rude one).
const BAD_NAMES: Array[String] = ["fuck", "FUCK", "Fuck You", "f_u_c_k", "f-u-c-k", "sh1t", "a55hole", "xxfuckxx", "fuckyou", "b1tch", "n1gger", "nigger", "faggot", "c0ck", "pussy", "whore", "slut", "cunt", "bastard", "Madarchod", "behen chod", "b3henchod", "Chutiya", "Gandu", "gaand", "Bhosadi", "lund", "Harami", "RANDI", "ch0d", "xxchutiyaxx"]
const GOOD_NAMES: Array[String] = ["Arjun", "Rohan", "Kiran", "Dev", "Neel", "Veer", "Anu", "Zoya", "Priya", "Shivam", "Aarav", "Ananya", "Hello", "Grape", "Classy", "Analyst", "Therapist", "Hero", "Ninja", "Player 1", "x_y-z", "Dev 2", "Gandhi", "Chaudhary", "Choudhary", "Chowdhury", "Randhir", "Sandeep", "Chandan", "Chirag", "Bhagat", "Nandini", "Lakshmi", "Pakistan", "Chutney"]

var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _main() -> void:
	InputSetup.register()
	PlayerProfile.forget()
	await _wait(2)
	_filter()
	_rules()
	await _dialog()
	await _profile_window()
	await _name_over_hero()
	PlayerProfile.forget()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


func _filter() -> void:
	var missed: Array[String] = []
	for bad in BAD_NAMES:
		if not ProfanityFilter.contains(bad):
			missed.append(bad)
	_check("the filter catches swear words (English and Hindi), with capitals, digits, separators and inside a longer name", missed.is_empty(), str(missed))
	var wrongly: Array[String] = []
	for good in GOOD_NAMES:
		if ProfanityFilter.contains(good):
			wrongly.append(good)
	_check("and lets Indian names (Gandhi, Chaudhary, Randhir...) and innocent words (Hello, Grape, Classy) through", wrongly.is_empty(), str(wrongly))
	_check("it reads the word list that came with the better_profanity package", FileAccess.file_exists(AssetPaths.PROFANITY_WORDLIST) and FileAccess.file_exists("res://assets/data/profanity/LICENSE.txt"))


func _rules() -> void:
	_check("a name is at most %d characters" % PlayerProfile.MAX_LENGTH, PlayerProfile.problem_with("Abcdefghij") == "" and PlayerProfile.problem_with("Abcdefghijk") != "")
	_check("an empty name, or one of only spaces or punctuation, is refused", PlayerProfile.problem_with("") != "" and PlayerProfile.problem_with("   ") != "" and PlayerProfile.problem_with("--") != "")
	_check("a character the font does not have is refused", PlayerProfile.problem_with("a!b") != "" and PlayerProfile.problem_with("a@b") != "" and PlayerProfile.problem_with("आर्यन") != "")
	_check("a rude name is refused with its own reason", PlayerProfile.problem_with("sh1t") == PlayerProfile.ERROR_RUDE)
	_check("good names are allowed", GOOD_NAMES.all(func(n: String) -> bool: return PlayerProfile.problem_with(n) == ""))
	PlayerProfile.forget()
	_check("there is no name until one is given", not PlayerProfile.has_name() and PlayerProfile.display_name("SABOTEUR") == "SABOTEUR")
	_check("a rude name is not kept", not PlayerProfile.give_name("fuck") and not PlayerProfile.has_name())
	var version := PlayerProfile.version
	_check("a good name is kept, trimmed", PlayerProfile.give_name("  Arjun ") and PlayerProfile.hero_name() == "Arjun" and PlayerProfile.version > version)
	_check("and is shown in capitals", PlayerProfile.display_name("X") == "ARJUN")
	PlayerProfile.file = TEST_FILE
	PlayerProfile.save()
	PlayerProfile._loaded = false
	PlayerProfile._name = ""
	_check("the name is kept in a file and read again", PlayerProfile.hero_name() == "Arjun")
	var cfg := ConfigFile.new()
	cfg.set_value(PlayerProfile.SECTION, PlayerProfile.KEY_NAME, "shit")
	cfg.save(TEST_FILE)
	PlayerProfile._loaded = false
	PlayerProfile._name = ""
	_check("a rude name in an edited file is not used", not PlayerProfile.has_name())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	PlayerProfile.file = PlayerProfile.DEFAULT_FILE
	PlayerProfile.forget()


func _dialog() -> void:
	var dialog := NameDialog.open(root)
	var events: Array[String] = []
	dialog.named.connect(func(n: String) -> void: events.append("named " + n))
	dialog.cancelled.connect(func() -> void: events.append("cancelled"))
	await _wait(3)
	_check("the dialog has a text box for at most %d characters, and the system keyboard on a phone" % PlayerProfile.MAX_LENGTH, dialog._box.max_length == PlayerProfile.MAX_LENGTH and dialog._box.virtual_keyboard_enabled)
	dialog._box.text = "ABCDEFGHIJKLMNO"
	_check("more characters than that cannot be typed", dialog._box.text.length() <= PlayerProfile.MAX_LENGTH, dialog._box.text)
	dialog._box.text = ""
	dialog._on_text_changed("")
	_check("with nothing in the box OK is off", dialog._ok.disabled)
	dialog._box.text = "sh1t"
	dialog._on_text_changed("sh1t")
	_check("a rude name is refused as it is typed: OK is off and the reason is shown", dialog._ok.disabled and dialog._message.text == PlayerProfile.ERROR_RUDE, dialog._message.text)
	dialog._try_to_accept()
	await _wait(2)
	_check("and pressing OK anyway asks nothing and names nothing", dialog._question == null and events.is_empty())
	dialog._box.text = "Arjun"
	dialog._on_text_changed("Arjun")
	_check("a good name turns OK on", not dialog._ok.disabled and dialog._message.text == "")
	dialog._try_to_accept()
	await _wait(3)
	_check("OK then asks 'are you sure?' with the name, and the name is not given yet", dialog._question != null and events.is_empty())
	dialog._question.cancel()
	await _wait(3)
	_check("saying no goes back to the box with the name still in it", dialog._question == null and dialog._box.text == "Arjun" and events.is_empty() and not dialog._done)
	dialog._try_to_accept()
	await _wait(3)
	dialog._question.confirm()
	await _wait(3)
	_check("saying yes gives the name, once", events == ["named Arjun"], str(events))
	var second := NameDialog.open(root)
	var more: Array[String] = []
	second.cancelled.connect(func() -> void: more.append("cancelled"))
	second.named.connect(func(n: String) -> void: more.append("named " + n))
	await _wait(3)
	second.cancel()
	await _wait(3)
	_check("cancelling gives no name", more == ["cancelled"])


func _profile_window() -> void:
	PlayerProfile.forget()
	var settings := SettingsPanel.open(root, false)
	await _wait(3)
	var buttons := settings.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "PROFILE")
	_check("the settings window has a PROFILE button", buttons.size() == 1)
	(buttons[0] as Button).pressed.emit()
	await _wait(3)
	var panels := settings.find_children("*", "ProfilePanel", true, false)
	_check("it opens the profile window, which says there is no name yet", panels.size() == 1 and (panels[0] as ProfilePanel)._name_label.text == ProfilePanel.NO_NAME_TEXT)
	var panel: ProfilePanel = panels[0]
	panel._change()
	await _wait(3)
	panel._dialog._box.text = "Kiran"
	panel._dialog._on_text_changed("Kiran")
	panel._dialog._try_to_accept()
	await _wait(3)
	panel._dialog._question.confirm()
	await _wait(3)
	_check("changing the name asks the same dialog, and the new name is kept and shown", PlayerProfile.hero_name() == "Kiran" and panel._name_label.text == "KIRAN", panel._name_label.text)
	panel._change()
	await _wait(3)
	_check("the dialog starts with the name that is there to change", panel._dialog._box.text == "Kiran")
	panel._dialog.cancel()
	await _wait(3)
	panel.close()
	settings._close()
	await _wait(3)


func _name_over_hero() -> void:
	PlayerProfile.forget()
	var world := Node2D.new()
	root.add_child(world)
	var unnamed := Player.new()
	world.add_child(unnamed)
	await _wait(2)
	_check("until the hero is named, the name over them is the default", unnamed.display_name == Player.DEFAULT_NAME)
	PlayerProfile.give_name("Zoya")
	await _wait(3)
	_check("a name given later (in the settings, during a level) appears over the hero", unnamed.display_name == "ZOYA", unnamed.display_name)
	var later := Player.new()
	world.add_child(later)
	later.apply_tuning({"name": "LEVELNAME"})
	await _wait(2)
	_check("and wins over a name a level file sets", later.display_name == "ZOYA", later.display_name)
	world.queue_free()
	await _wait(3)
