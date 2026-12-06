extends SceneTree
## Turned tiles (spikes, buzzsaws, crates, decor): the level file keeps the turn, the game draws and hurts that way, the level solver follows, and the editor and the CLI
## can turn them (and keep the turn through moves, paints and undo). Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/levels/rotation_test.gd

# SAW / SPIKE: the columns of the arena that this test puts a hanging buzzsaw and spikes on the side of a tile in. CLEARED: columns emptied either side of the saw.
const SAW := 33
const SPIKE := 36
const CLEARED := 7

# TEMP_FILE: the level file the command-line checks write.
const TEMP_FILE := "user://rotation_test.sablevel.json"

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
	_file()
	_solver()
	await _game()
	await _editor()
	_command_line()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


func _file() -> void:
	var turnable := ["^", "v", "Z", "X", "O", "c", "g", "l"]
	var fixed := ["#", "=", "H", "A", "P", "E", "B", "L", "1", "."]
	_check("spikes, saws, crates and decor can be turned; ground, ledges, ladders, pits and actors cannot",
			turnable.all(func(ch: String) -> bool: return TileRegistry.is_rotatable(ch)) and fixed.all(func(ch: String) -> bool: return not TileRegistry.is_rotatable(ch)))
	var data := LevelFile.new_level(30, 16)
	LevelFile.turn(data, 4, 5, 180)
	LevelFile.turn(data, 6, 5, -90)
	_check("a turn is stored as 90, 180 or 270", LevelFile.rotation_at(data, 4, 5) == 180 and LevelFile.rotation_at(data, 6, 5) == 270 and LevelFile.rotations(data).size() == 2)
	var again: Dictionary = LevelFile.parse(LevelFile.to_text(data))["data"]
	_check("and survives saving and loading", LevelFile.rotations(again) == LevelFile.rotations(data), str(LevelFile.rotations(again)))
	LevelFile.turn(data, 4, 5, 360)
	_check("a whole turn puts the tile upright, with nothing stored", LevelFile.rotation_at(data, 4, 5) == 0 and not (data["objects"] as Dictionary).has("4,5"))


## A turned hazard sits on another side of its tile.
func _solver() -> void:
	var rows: Array[String] = ["......", "..Z...", "..Z...", "..Z...", "..Z...", "######"]
	var solver := LevelSolver.new(rows, {Vector2i(2, 2): 90, Vector2i(2, 3): 180, Vector2i(2, 4): 270})
	var codes := [solver._hazard_grid[1 * 6 + 2], solver._hazard_grid[2 * 6 + 2], solver._hazard_grid[3 * 6 + 2], solver._hazard_grid[4 * 6 + 2]]
	_check("the solver moves the hazard round: floor, left side, ceiling, right side", codes == [1, 4, 2, 5], str(codes))


## The arena with a saw hanging at the height of the hero's head, and spikes turned on their side.
func _game() -> void:
	var arena: Dictionary = (LevelFile.load_file(TestArena.FILE)["data"] as Dictionary).duplicate(true)
	var floor_row := TestArena.FLOOR_ROW
	var high := floor_row - 1
	for r in [high, floor_row]:
		var line: String = arena["tiles"][r]
		arena["tiles"][r] = line.substr(0, SAW - CLEARED) + ".".repeat(CLEARED * 2 + 1) + line.substr(SAW + CLEARED + 1)
	var upper: String = arena["tiles"][high]
	arena["tiles"][high] = upper.substr(0, SAW) + "Z" + upper.substr(SAW + 1, SPIKE - SAW - 1) + "^" + upper.substr(SPIKE + 1)
	arena["objects"] = {}
	LevelFile.turn(arena, SAW, high, 180)
	LevelFile.turn(arena, SPIKE, high, 90)
	LevelData.use_file(arena, TestArena.FILE.get_base_dir())
	var level := Level.new()
	level.level_id = LevelData.FILE_ID
	root.add_child(level)
	await _wait(3)
	var saw: Buzzsaw = null
	var spikes: SpikeTrap = null
	for n in level.find_children("*", "", true, false):
		if n is Buzzsaw and absf((n as Buzzsaw).hurt_rect().get_center().x - (SAW + 0.5) * Level.T) < 40.0:
			saw = n
		elif n is SpikeTrap and not n is Buzzsaw and absf((n as SpikeTrap).hurt_rect().get_center().x - (SPIKE + 0.5) * Level.T) < 40.0:
			spikes = n
	var saw_box := saw.hurt_rect() if saw != null else Rect2()
	var spike_box := spikes.hurt_rect() if spikes != null else Rect2()
	_check("a buzzsaw turned 180 hurts from the top of its tile", saw != null and absf(saw_box.position.y - high * Level.T) < 1.0 and saw_box.end.y < high * Level.T + 45.0, str(saw_box))
	_check("spikes turned 90 hurt from the left side of theirs", spikes != null and absf(spike_box.position.x - SPIKE * Level.T) < 1.0 and spike_box.end.x < SPIKE * Level.T + 45.0, str(spike_box))
	var player := Player.new()
	player.position = Vector2((SAW - 3) * Level.T, TestArena.FLOOR_Y)
	player.spawn = player.position
	root.add_child(player)
	await _wait(20)
	player.global_position = Vector2((SAW + 0.5) * Level.T, TestArena.FLOOR_Y)
	player.reset_physics_interpolation()
	await _wait(6)
	_check("standing under the hanging saw, its blade reaches the hero's head", player.health == player.max_health - Player.hazard_damage(), str(player.health))
	level.queue_free()
	player.queue_free()
	await _wait(3)


func _editor() -> void:
	var doc := EditorDocument.new()
	doc.new_level(30, 16)
	doc.place(5, 8, "Z", 180)
	_check("painting with a turned brush turns the tile", LevelFile.rotation_at(doc.data, 5, 8) == 180)
	doc.select_rect(Rect2i(5, 8, 1, 1))
	doc.turn_selection(1)
	_check("a selected tile turns a quarter at a time", LevelFile.rotation_at(doc.data, 5, 8) == 270)
	doc.undo()
	_check("and undo turns it back", LevelFile.rotation_at(doc.data, 5, 8) == 180)
	doc.move_region(Rect2i(5, 8, 1, 1), Vector2i(3, -2), false)
	_check("moving a tile takes its turn with it", doc.get_cell(8, 6) == "Z" and LevelFile.rotation_at(doc.data, 8, 6) == 180 and LevelFile.rotation_at(doc.data, 5, 8) == 0)
	doc.place(8, 6, "X")
	_check("another tile painted over it starts upright", LevelFile.rotation_at(doc.data, 8, 6) == 0)
	doc.place(9, 6, "#")
	doc.select_rect(Rect2i(9, 6, 1, 1))
	_check("a tile that cannot be turned is left alone", doc.turn_selection(1) == 0 and LevelFile.rotation_at(doc.data, 9, 6) == 0)
	var canvas := EditorCanvas.new()
	canvas.doc = doc
	canvas.catalog = EditorCatalog.get_instance()
	root.add_child(canvas)
	canvas.set_armed(EditorCatalog.get_instance().entry_for_char("Z"))
	canvas.set_tool(EditorCanvas.Tool.PAINT)
	_check("the brush turns for a tile that can be", canvas.turn_brush(1) and canvas.brush_degrees() == 90)
	canvas.set_armed(EditorCatalog.get_instance().entry_for_char("#"))
	_check("and not for one that cannot", not canvas.turn_brush(1) and canvas.brush_degrees() == 0)
	canvas.queue_free()
	await process_frame


func _command_line() -> void:
	LevelCli.run(["new", TEMP_FILE, "--cols", "30", "--rows", "16"])
	LevelCli.run(["set-tile", TEMP_FILE, "6", "10", "Z"])
	var turned := LevelCli.run(["rotate", TEMP_FILE, "6", "10", "180"])
	_check("the command line turns a tile", turned["ok"] and LevelFile.rotation_at(LevelFile.load_file(TEMP_FILE)["data"], 6, 10) == 180, str(turned))
	_check("and refuses one that cannot be turned, or an odd angle", not LevelCli.run(["rotate", TEMP_FILE, "0", "0", "90"])["ok"] and not LevelCli.run(["rotate", TEMP_FILE, "6", "10", "45"])["ok"])
	LevelCli.run(["set-tile", TEMP_FILE, "6", "10", "."])
	_check("erasing it forgets the turn", LevelFile.rotations(LevelFile.load_file(TEMP_FILE)["data"]).is_empty())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_FILE))
