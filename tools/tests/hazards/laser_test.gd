extends SceneTree
## Laser force fields, computers and the puzzle popup, played in the test hall (TestHall). Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/hazards/laser_test.gd

# The test plays the hall's tunnel gate (laser 1) and its computer. Where they are is read from the map
# (see _find_gate_one()): near_x is a spot in front of the computer, feet_y the floor's feet y, and
# laser_left_edge the x of the left face of the gate's wall (LaserField.BEAM_WIDTH wide, centred in its column).
var near_x := 0.0
var feet_y := 0.0
var laser_left_edge := 0.0

var main: Node
var level: Level
var player: Player
var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _find_gate_one() -> void:
	var rows := LevelData.map(LevelData.FILE_ID)
	for t in LevelData.terminals(LevelData.FILE_ID):
		if t["laser"] == "1":
			near_x = (t["c"] + 1.0) * 70.0
			feet_y = (t["r"] + 1) * 70.0
	for r in rows.size():
		for c in rows[r].length():
			if rows[r][c] == "1":
				laser_left_edge = c * 70 + 35 - LaserField.BEAM_WIDTH / 2.0


func _initialize() -> void:
	TestHall.use()
	_find_gate_one()
	HackPopup.force_game = "sequence"   # the level asks for a random puzzle; this test plays the memory one
	main = load(AssetPaths.MAIN_SCENE).instantiate()
	root.add_child(main)
	_main()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "jump", "interact"]:
		Input.action_release(a)


func _tp(x: float, y: float) -> void:
	player.global_position = Vector2(x, y)
	player.velocity = Vector2.ZERO


func _main() -> void:
	await _wait(5)
	for n in main.get_children():
		if n is Player:
			player = n
		elif n is Level:
			level = n
	var asked: Array = []
	level.hack_requested.connect(func(id: String, g: String) -> void: asked.append([id, g]))

	# The laser is a wall.
	_check("laser 1 starts on", level.laser_is_on("1"))
	_tp(near_x, feet_y)
	await _wait(10)
	Input.action_press(InputActions.MOVE_RIGHT)
	await _wait(120)
	_release_all()
	var lock_screens: Array = level._lock_screens["1"]
	_check("the gate computer has exactly one live screen", lock_screens.size() == 1, str(lock_screens.size()))
	var lock_screen: MonitorScreen = lock_screens[0]
	_check("its screen shows locked while the laser is on", lock_screen.locked and lock_screen.lock_text() == MonitorScreen.LOCKED_TEXT)
	var lr := lock_screen.layout_rects()
	_check("the lock text fits the screen at a readable size",
		lock_screen.fitted_font_size(lock_screen.lock_text(), MonitorScreen.FONT_BODY, lr["label"].size.x, lr["label"].size.y) >= MonitorScreen.MIN_FONT_SIZE)
	_check("a laser that is on stops the player", player.global_position.x <= laser_left_edge - 30.0 + 1.0,
		"x=%.0f, wall face at %.0f" % [player.global_position.x, laser_left_edge])

	# Using the computer asks for its puzzle; using it from far away does nothing.
	_tp(near_x - 900.0, feet_y)
	_check("far from a computer, use does nothing", not level.try_interact(player.global_position))
	_tp(near_x, feet_y)
	await _wait(10)
	Input.action_press(InputActions.INTERACT)
	await _wait(3)
	_release_all()
	await _wait(3)
	_check("using the computer asks for its puzzle", asked == [["1", "random"]], str(asked))
	var popup: HackPopup = null
	for n in main.get_children():
		if n is HackPopup:
			popup = n
	_check("a popup opened and the game is paused", popup != null and paused)

	# Solve the memory puzzle.
	var game := popup.game as SequenceGame
	var waited := 0
	while not game.accepting() and waited < 600:
		await _wait(1)
		waited += 1
	_check("the sequence is shown, then accepts input", game.accepting())
	var wrong := (game.sequence()[0] + 1) % 4
	game.press(wrong)
	await _wait(5)
	_check("a wrong pad restarts the puzzle", not game.accepting())
	waited = 0
	while not game.accepting() and waited < 600:
		await _wait(1)
		waited += 1
	for i in game.sequence().duplicate():
		game.press(i)
	waited = 0
	while is_instance_valid(popup) and waited < 300:
		await _wait(1)
		waited += 1
	_check("solving the puzzle closes the popup and unpauses", not is_instance_valid(popup) or popup.is_queued_for_deletion())
	await _wait(5)
	_check("the game is running again", not paused)
	_check("the laser is off", not level.laser_is_on("1"))
	_check("and its computer's screen now shows access granted", not lock_screen.locked and lock_screen.lock_text() == MonitorScreen.UNLOCKED_TEXT)
	await _wait(40)

	# Now the player can walk through.
	for e in get_nodes_in_group(Groups.ENEMIES):   # the Bro beyond the gate would block the way (this test is about the laser)
		e.queue_free()
	await _wait(2)
	_tp(near_x + 90.0, feet_y)   # just short of the wall
	await _wait(10)
	Input.action_press(InputActions.MOVE_RIGHT)
	await _wait(30)
	_release_all()
	_check("with the laser off the player walks through", player.global_position.x > laser_left_edge + 20.0,
		"x=%.0f" % player.global_position.x)
	_check("a computer whose laser is off does nothing", not level.try_interact(Vector2(near_x, feet_y)))

	# A computer is no checkpoint any more: a player who dies stands up again where they died, with the gate still open.
	_tp(near_x + 400.0, feet_y)
	await _wait(5)
	var died_x := player.global_position.x
	player.die("health")
	await _wait(int((Player.DEATH_DELAY + Main.RESPAWN_TIME) * 60.0) + 40)
	_check("after dying the player stands up where they died, not at the computer", not player.is_dead() and absf(player.global_position.x - died_x) < Level.T * 3.0 and absf(player.global_position.x - near_x) > 200.0, "x=%.0f, died at %.0f" % [player.global_position.x, died_x])
	_check("the level was not started again: the gate is still open", is_instance_valid(level) and not level.laser_is_on("1"))

	# The timing puzzle on its own.
	var timing := TimingGame.new()
	root.add_child(timing)
	var done := [false]
	timing.solved.connect(func() -> void: done[0] = true)
	await _wait(2)
	timing.press()   # a miss: the marker is still at the far left, the zone never is
	await _wait(70)  # a miss restarts the puzzle after a short pause
	for i in TimingGame.HITS_NEEDED:
		timing.aim()
		timing.press()
	_check("aiming at the green zone three times solves the timing puzzle", done[0])

	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)
