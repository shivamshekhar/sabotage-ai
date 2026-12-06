extends SceneTree
## Cleared levels (Progress) and the title screen's LEVELS window (LevelsPanel): only a cleared level can be played, finishing a level clears it, and what is cleared is kept in a file.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/ui/progress_test.gd

# TEST_FILE: where progress is kept in this test (never the player's own file).
const TEST_FILE := "user://progress_test.cfg"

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
	Progress.forget()
	await _wait(2)
	var ids := LevelData.level_ids()
	Progress.clear(LevelData.TEST_ID)
	_check("nothing is cleared at first, and the test level never counts", ids.all(func(id: String) -> bool: return not Progress.is_cleared(id)) and not Progress.is_cleared(LevelData.TEST_ID))

	var panel := LevelsPanel.open(root)
	await _wait(3)
	_check("the window has a card for every level, all locked", panel._buttons.size() == ids.size() and panel._buttons.values().all(func(b: Button) -> bool: return b.disabled), str(panel._buttons.size()))
	panel.close()
	await _wait(2)

	# finishing a level clears it
	LevelData.selected_id = ids[1]
	var main: Node = load(AssetPaths.MAIN_SCENE).instantiate()
	root.add_child(main)
	await _wait(5)
	main._on_goal_reached()
	_check("finishing a level clears it", Progress.is_cleared(ids[1]) and not Progress.is_cleared(ids[0]))
	main.queue_free()
	await _wait(3)

	panel = LevelsPanel.open(root)
	await _wait(3)
	var picked: Array[String] = []
	panel.chosen.connect(func(id: String) -> void: picked.append(id))
	var card: Button = panel._buttons[ids[1]]
	_check("then it, and only it, can be played", not card.disabled and (panel._buttons[ids[0]] as Button).disabled)
	card.pressed.emit()
	_check("picking it says which", picked == ([ids[1]] as Array[String]), str(picked))
	await _wait(2)

	# kept in a file
	Progress.forget()
	Progress.file = TEST_FILE
	Progress.clear(ids[0])
	Progress._cleared = []
	Progress._loaded = false
	_check("what is cleared is kept and read again", Progress.is_cleared(ids[0]))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	Progress.file = Progress.DEFAULT_FILE
	Progress.forget()
	LevelData.selected_id = ""
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)
