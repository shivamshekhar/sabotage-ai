extends SceneTree
## The debug options exist only in a debug build: the rule for what a debug build is (the flag file, or a run from the editor), that a production build gives every option its normal value and
## cannot change it, that the release workflows and the export script keep release builds production, and that each option works (unlock outfits, infinite health and energy, damage taken,
## one-hit kills, speeds, tokens), the settings window's DEBUG OPTIONS button and the debug window (a row for every option in a scrolling list). Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/ui/debug_mode_test.gd

# ACTION_TOKENS: the tokens the first token action adds (DebugOptions.PARAMS says).
const WAIT_CAP := 200

var ok := true
var world: Node2D
var player: Player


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
	Wardrobe.file = "user://debug_test_outfit.cfg"
	Wardrobe.forget()
	Wallet.forget()
	DebugOptions.forget()
	await _wait(2)
	_rule()
	_production()
	_kept()
	_build_guards()
	await _effects()
	await _windows()
	DebugOptions.forget()
	Engine.time_scale = 1.0
	Wallet.forget()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


func _rule() -> void:
	_check("a run from the editor or the engine's own program is a debug run", DebugMode.available_for(true, ""))
	_check("an exported build with the flag file {\"debug\": true} is a debug build", DebugMode.available_for(false, '{"debug": true}'))
	_check("an exported build without the file is a production build", not DebugMode.available_for(false, ""))
	_check("so is one whose file says false, is empty of the key, or is broken", not DebugMode.available_for(false, '{"debug": false}') and not DebugMode.available_for(false, "{}")
			and not DebugMode.available_for(false, "debug") and not DebugMode.available_for(false, '{"debug": "yes"}') and not DebugMode.available_for(false, "[true]"))
	_check("the flag file is not in the project (only an export in progress makes it)", not FileAccess.file_exists(DebugMode.DEBUG_FLAG_FILE))


func _kept() -> void:
	DebugOptions.file = "user://debug_options_test.cfg"
	DebugOptions.reset()
	DebugOptions.set_value(&"infinite_health", true)
	DebugOptions.set_value(&"player_speed", 1.5)
	DebugOptions.set_value(&"game_speed", 2.0)
	DebugOptions._values.clear()                           # (a new run of the game: nothing is in memory, the file has the options)
	DebugOptions._loaded = false
	Engine.time_scale = 1.0
	_check("the options are kept between runs: what was switched on is still on", DebugOptions.infinite_health() and is_equal_approx(DebugOptions.player_speed(), 1.5) and is_equal_approx(float(DebugOptions.value(&"game_speed")), 2.0))
	_check("and the speed of the game is put back as it was", is_equal_approx(Engine.time_scale, 2.0), str(Engine.time_scale))
	DebugOptions._values.clear()
	DebugOptions._loaded = false
	DebugMode.force_production = true
	_check("in a production build the file is not read: the options are normal", not DebugOptions.infinite_health() and is_equal_approx(DebugOptions.player_speed(), 1.0))
	DebugMode.force_production = false
	DebugOptions.reset()
	DebugOptions._values.clear()
	DebugOptions._loaded = false
	_check("resetting is kept too", not DebugOptions.infinite_health() and is_equal_approx(DebugOptions.player_speed(), 1.0))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://debug_options_test.cfg"))
	DebugOptions.file = DebugOptions.DEFAULT_FILE
	DebugOptions.forget()


func _production() -> void:
	DebugOptions.set_value(&"infinite_health", true)
	DebugOptions.set_value(&"player_speed", 2.0)
	DebugOptions.set_value(&"unlock_outfits", true)
	_check("in a debug build an option can be set", DebugOptions.infinite_health() and is_equal_approx(DebugOptions.player_speed(), 2.0) and Wallet.owns(&"rocker"))
	DebugMode.force_production = true
	_check("in a production build every option has its normal value, whatever was set", not DebugOptions.infinite_health() and is_equal_approx(DebugOptions.player_speed(), 1.0)
			and not DebugOptions.unlock_outfits() and not Wallet.owns(&"rocker") and is_equal_approx(DebugOptions.damage_taken(), 1.0))
	DebugOptions.set_value(&"infinite_energy", true)
	DebugOptions.run_action(&"add_tokens_100")
	_check("and nothing can be set or done there", not DebugOptions.infinite_energy() and Wallet.tokens == 0)
	DebugMode.force_production = false
	DebugOptions.forget()


## The files that keep a release build production.
func _build_guards() -> void:
	var ignore := FileAccess.get_file_as_string("res://.gitignore")
	_check("the flag file is git-ignored (it can never be committed)", ignore.contains("debug_build.json"))
	for workflow in ["android-release.yml", "pages.yml"]:
		var text := FileAccess.get_file_as_string("res://.github/workflows/%s" % workflow)
		_check("the release workflow %s checks that there is no debug flag file before it exports" % workflow, text.contains("debug_build.json") and text.contains("exit 1"))
	var script := FileAccess.get_file_as_string("res://tools/export_preset.sh")
	_check("the export script removes a stale flag file and makes one only for DEBUG_BUILD=1", script.contains('rm -f "$DEBUG_FLAG"') and script.contains("DEBUG_BUILD") and script.contains("trap"))
	_check("no workflow sets DEBUG_BUILD", not FileAccess.get_file_as_string("res://.github/workflows/android-release.yml").contains("DEBUG_BUILD")
			and not FileAccess.get_file_as_string("res://.github/workflows/pages.yml").contains("DEBUG_BUILD") and not FileAccess.get_file_as_string("res://.github/workflows/ci.yml").contains("DEBUG_BUILD"))


func _effects() -> void:
	world = Node2D.new()
	root.add_child(world)
	var body := StaticBody2D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(6000, 600)
	shape.shape = rect
	body.position = Vector2(0, 300)
	body.add_child(shape)
	world.add_child(body)
	player = Player.new()
	player.position = Vector2(-1000.0, 0.0)
	player.spawn = player.position
	world.add_child(player)
	await _wait(3)
	var health := player.health
	player._invuln_timer = 0.0
	DebugOptions.set_value(&"infinite_health", true)
	_check("infinite health: a hit does nothing", not player.take_damage(10) and player.health == health)
	DebugOptions.set_value(&"infinite_health", false)
	DebugOptions.set_value(&"damage_taken", 2.0)
	player.take_damage(5)
	_check("damage taken x2: a hit of 5 takes 10", player.health == health - 10, str(player.health))
	player._invuln_timer = 0.0
	DebugOptions.set_value(&"damage_taken", 0.0)
	_check("damage taken x0: nothing is taken", not player.take_damage(5) and player.health == health - 10)
	DebugOptions.set_value(&"damage_taken", 1.0)
	player.energy.set_level(0.2)
	DebugOptions.set_value(&"infinite_energy", true)
	await _wait(3)
	_check("infinite energy: the bar fills at once", is_equal_approx(player.energy.level, 1.0), "%.2f" % player.energy.level)
	DebugOptions.set_value(&"infinite_energy", false)
	var bro := AIBro.new()
	bro.position = Vector2(600.0, 0.0)
	world.add_child(bro)
	await _wait(3)
	DebugOptions.set_value(&"one_hit_kills", true)
	bro.take_hit(1)
	await _wait(3)
	_check("one-hit kills: a Bro that is hit for 1 is defeated", bro.health == 0, str(bro.health))
	DebugOptions.set_value(&"one_hit_kills", false)
	DebugOptions.set_value(&"game_speed", 2.0)
	_check("game speed changes the speed of the whole game", is_equal_approx(Engine.time_scale, 2.0))
	DebugOptions.set_value(&"game_speed", 99.0)
	_check("a slider keeps to its range", is_equal_approx(float(DebugOptions.value(&"game_speed")), 3.0) and is_equal_approx(Engine.time_scale, 3.0))
	DebugOptions.reset()
	_check("resetting puts the game's speed and every option back", is_equal_approx(Engine.time_scale, 1.0) and not DebugOptions.infinite_health() and is_equal_approx(DebugOptions.player_speed(), 1.0))
	world.queue_free()
	await _wait(3)
	Wallet.forget()
	DebugOptions.run_action(&"add_tokens_100")
	DebugOptions.run_action(&"add_tokens_1000")
	_check("the token actions add tokens to the wallet", Wallet.tokens == 1100, str(Wallet.tokens))
	DebugOptions.run_action(&"reset_wallet")
	_check("and one empties the wallet", Wallet.tokens == 0 and Wallet.owned.is_empty())
	DebugOptions.set_value(&"unlock_outfits", true)
	_check("unlock all outfits: every outfit counts as bought and its pieces can be worn", Wallet.owns(&"martial_arts") and WardrobeCatalog.style_unlocked(&"torso", &"shinobi_vest", Wallet.owns))
	DebugOptions.forget()


func _windows() -> void:
	var settings := SettingsPanel.open(root, false)
	await _wait(3)
	var buttons := settings.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "DEBUG OPTIONS")
	_check("in a debug build the settings window has a DEBUG OPTIONS button", buttons.size() == 1)
	settings._close()
	await _wait(3)
	DebugMode.force_production = true
	var plain := SettingsPanel.open(root, false)
	await _wait(3)
	_check("in a production build it has none", plain.find_children("*", "Button", true, false).all(func(b: Button) -> bool: return b.text != "DEBUG OPTIONS"))
	plain._close()
	await _wait(3)
	DebugMode.force_production = false
	var panel := DebugPanel.open(root)
	await _wait(3)
	var scrolls := panel.find_children("*", "ScrollContainer", true, false)
	_check("the debug window lists the options in a scrolling list", scrolls.size() == 1)
	var rows := (scrolls[0] as ScrollContainer).get_child(0).get_child_count()
	_check("with a row for every option", rows == DebugOptions.PARAMS.size(), "%d rows, %d options" % [rows, DebugOptions.PARAMS.size()])
	var toggles := panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "OFF")
	_check("a toggle says OFF, and pressing it turns the option on", toggles.size() == 4)
	(toggles[1] as Button).pressed.emit()
	await _wait(2)
	_check("(the second toggle is infinite health)", DebugOptions.infinite_health() and (toggles[1] as Button).text == "ON")
	_check("opening the window leaves the game at normal speed (1x)", is_equal_approx(Engine.time_scale, 1.0) and is_equal_approx(float(DebugOptions.value(&"game_speed")), 1.0))
	var sliders := panel.find_children("*", "HSlider", true, false)
	_check("sliders are there for the numbers", sliders.size() == 3)
	(sliders[1] as HSlider).value = 2.0
	_check("moving a slider sets the option", is_equal_approx(DebugOptions.player_speed(), 2.0), str(DebugOptions.player_speed()))
	panel.close()
	await _wait(3)
	DebugOptions.forget()
