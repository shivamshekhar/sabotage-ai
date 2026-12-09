extends SceneTree
## The buzzsaw (map letter Z): a level's letter puts one in it, it spins and throws sparks now and then, it hurts like spikes (and no more), a jump clears it, the level
## solver counts it as a hazard and the editor has its picture. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/hazards/buzzsaw_test.gd

# COLUMN: where the saw of this test stands in the arena. CLEARED: how many columns either side of it are emptied first, so that nothing else is in reach.
const COLUMN := 33
const CLEARED := 7

var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _main() -> void:
	InputSetup.register()
	await _wait(2)
	var kind := TileRegistry.kind_for_key("buzzsaw")
	_check("the registry has the buzzsaw among the hazards, with a picture for the editor", str(kind.get("char", "")) == "Z" and str(kind.get("group", "")) == "Hazards" and EditorCatalog.get_instance().texture(kind) != null)

	var data: Dictionary = (LevelFile.load_file(TestArena.FILE)["data"] as Dictionary).duplicate(true)
	var row := TestArena.FLOOR_ROW
	var line: String = data["tiles"][row]
	data["tiles"][row] = line.substr(0, COLUMN - CLEARED) + ".".repeat(CLEARED) + "Z" + ".".repeat(CLEARED) + line.substr(COLUMN + CLEARED + 1)
	LevelData.use_file(data, TestArena.FILE.get_base_dir())
	var level := Level.new()
	level.level_id = LevelData.FILE_ID
	root.add_child(level)
	await _wait(3)
	level.sleeper.wake_all()
	var saws := level.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Buzzsaw)
	_check("the letter puts a buzzsaw in the level", saws.size() == 1, str(saws.size()))
	var saw: Buzzsaw = saws[0]
	var turned := saw.blade.angle
	await process_frame
	await process_frame
	_check("its blade spins", not is_equal_approx(saw.blade.angle, turned))
	var bursts := 0
	var gaps := {}
	var last := 0
	var waiting := saw.blade.wait
	for i in 600:
		await process_frame
		if saw.blade.wait > waiting:
			bursts += 1
			gaps[i - last] = true
			last = i
		waiting = saw.blade.wait
	_check("it throws sparks now and then, not at a fixed beat", bursts >= 4 and gaps.size() >= 3, "%d bursts, %d different gaps" % [bursts, gaps.size()])

	var player := Player.new()
	var floor_y := float((row + 1) * Level.T)
	player.position = Vector2((COLUMN - 4) * Level.T, floor_y)
	player.spawn = player.position
	root.add_child(player)
	await _wait(20)
	_check("standing away from it costs nothing", player.health == player.max_health)
	player.global_position = Vector2((COLUMN + 0.5) * Level.T, floor_y)
	player.reset_physics_interpolation()
	await _wait(6)
	_check("standing in it takes what spikes take", player.health == player.max_health - Player.hazard_damage(), "%d" % player.health)
	var solver := LevelSolver.new(LevelData.map(LevelData.FILE_ID))
	_check("the level solver counts it as a floor hazard", solver._hazard_grid[row * solver.cols + COLUMN] == 1)

	# a jump from beside it clears it
	player.health = player.max_health
	player.global_position = Vector2((COLUMN - 1.4) * Level.T, floor_y)
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	await _wait(90)
	var health := player.health
	Input.action_press(InputActions.MOVE_RIGHT)
	Input.action_press(InputActions.JUMP)
	await _wait(45)
	Input.action_release(InputActions.JUMP)
	Input.action_release(InputActions.MOVE_RIGHT)
	_check("and a running jump clears it", player.global_position.x > (COLUMN + 1) * Level.T and player.health == health, "x=%.0f, health %d -> %d" % [player.global_position.x, health, player.health])
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)
