extends SceneTree
## The falling ledge (FallingLedge): what it looks like, that it holds and then falls under a player who stands on it, that it is back only when the player dies, that it is
## built and understood by the level, the solver and the editor, and that nothing but a gate computer makes a checkpoint.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/hazards/falling_ledge_test.gd

# COLUMN / ROW_ABOVE: where in the arena the ledge is put: its first column (flat floor under it) and how many tiles above the floor row. WIDTH: its tiles.
const COLUMN := 20
const ROW_ABOVE := 3
const WIDTH := 3
# SLOW: the delay (seconds) given to the last tile.
const SLOW := 2.0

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


func _stand(player: Player, at: Vector2) -> void:
	player.global_position = at
	player.velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	await _wait(8)


func _main() -> void:
	InputSetup.register()
	await _wait(2)
	var kind := TileRegistry.kind_for_key("ledge_falling")
	_check("the registry has it among the terrain, with a picture for the editor", str(kind.get("group", "")) == "Terrain" and EditorCatalog.get_instance().texture(kind) != null)
	_check("and the checkpoint beacon is gone", TileRegistry.kind_for_key("checkpoint").is_empty() and TileRegistry.kind_for_char("K").is_empty())

	var data: Dictionary = (LevelFile.load_file(TestArena.FILE)["data"] as Dictionary).duplicate(true)
	var row := TestArena.FLOOR_ROW - ROW_ABOVE
	var line: String = data["tiles"][row]
	data["tiles"][row] = line.substr(0, COLUMN) + str(kind["char"]).repeat(WIDTH) + line.substr(COLUMN + WIDTH)
	# the last tile has a delay of its own, as set in the level editor
	data["objects"]["%d,%d" % [COLUMN + 2, row]] = {"type": "ledge_falling", "name": "", "props": {"fall_delay": SLOW}}
	LevelData.use_file(data, TestArena.FILE.get_base_dir())
	var level := Level.new()
	level.level_id = LevelData.FILE_ID
	root.add_child(level)
	await _wait(3)
	var ledges := level.get_children().filter(func(n: Node) -> bool: return n is FallingLedge)
	_check("each of its tiles is a ledge of its own", ledges.size() == WIDTH and ledges.all(func(l: FallingLedge) -> bool: return l.rect().size.x == Level.T), str(ledges.size()))
	var ledge: FallingLedge = ledges[1]   # the middle one, which the test stands on
	var solver := LevelSolver.new(LevelData.map(LevelData.FILE_ID))
	_check("the level solver counts it as a ledge to stand on", solver._oneway_grid[row * solver.cols + COLUMN] == 1)

	var editor_default: float = EditorCatalog.default_of(EditorCatalog.get_instance().props_for_type("ledge_falling"), "fall_delay")
	_check("the editor offers its delay, with the game's default", is_equal_approx(editor_default, FallingLedge.FALL_DELAY), str(editor_default))
	_check("and it can still be painted in rows", not EditorCatalog.get_instance().is_single(EditorCatalog.get_instance().entry_for_type("ledge_falling")))
	_check("a tile takes the delay set for it", (ledges[2] as FallingLedge).fall_delay == SLOW and ledge.fall_delay == FallingLedge.FALL_DELAY)

	level.sleeper.wake_all()
	var reds := 0
	var was := false
	var spat := false
	for i in 600:
		await process_frame
		reds += int(ledge.look.is_red() and not was)
		was = ledge.look.is_red()
		spat = spat or ledge.look._sparks.emitting
	_check("its light flickers red now and then", reds >= 3 and reds < 60, "%d flickers in 600 frames" % reds)
	_check("and it throws sparks", spat)

	var player := Player.new()
	var floor_y := float((TestArena.FLOOR_ROW + 1) * Level.T)
	var top := float(row * Level.T)
	var on_it := Vector2((COLUMN + 1.5) * Level.T, top)
	var home := Vector2((COLUMN - 4) * Level.T, floor_y)
	player.position = home
	player.spawn = home
	root.add_child(player)
	await _wait(20)
	await _stand(player, Vector2(on_it.x, floor_y))
	_check("walking under it does not set it off", not ledge.is_triggered())
	await _stand(player, on_it)
	_check("standing on it does, and it holds the player for now", ledge.is_triggered() and not ledge.has_fallen() and absf(player.global_position.y - top) < 2.0, "y=%.0f" % player.global_position.y)
	await _wait(roundi((FallingLedge.FALL_DELAY - 0.15) * 60.0))
	_check("it is still there shortly before the time is up, shaking its warning", not ledge.has_fallen() and ledge.look.urgent and absf(player.global_position.y - top) < 2.0)
	await _wait(90)
	_check("then it falls, and the player with nothing under them drops to the floor", ledge.has_fallen() and absf(player.global_position.y - floor_y) < 2.0, "y=%.0f" % player.global_position.y)
	await _wait(roundi(FallingLedge.FALL_TIME * 60.0) + 5)
	_check("it is gone", not ledge.visible)
	_check("alone: its neighbours, never stood on, stay", [ledges[0], ledges[2]].all(func(l: FallingLedge) -> bool: return l.visible and not l.is_triggered()))
	await _wait(900)
	_check("and stays gone for as long as the player lives", not ledge.visible and ledge.has_fallen())

	player.die("health")
	await _wait(5)
	_check("dying brings it back, whole", ledge.visible and not ledge.has_fallen() and not ledge.is_triggered() and ledge.modulate.a == 1.0 and ledge.rect().position == ledge.position)
	await _stand(player, on_it)
	_check("to be stood on again", ledge.is_triggered() and absf(player.global_position.y - top) < 2.0, "y=%.0f" % player.global_position.y)

	await _stand(player, home)
	await _wait(roundi(FallingLedge.FALL_DELAY * 60.0))
	_check("once set off it falls even if the player has stepped off", ledge.has_fallen())
	var slow: FallingLedge = ledges[2]
	player.die("health")
	await _wait(5)
	await _stand(player, Vector2((COLUMN + 2.8) * Level.T, top))
	await _wait(roundi((SLOW - 0.5) * 60.0))
	_check("a slower tile holds longer", slow.is_triggered() and not slow.has_fallen())
	await _wait(60)
	_check("and then falls too", slow.has_fallen())
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)
