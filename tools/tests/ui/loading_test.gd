extends SceneTree
## The loading of a level (LoadSequence, LoadingScreen, Main): the steps run in order and the bar fills to the end; in a headless run everything is done at once, in a real one a few steps a frame with
## a few frames more at the end; the loading screen follows the progress smoothly and fades away; and Main, loaded in frames, keeps the game paused behind the screen until the level is built, the
## player is in it and the effects are ready, and lets it go then. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/ui/loading_test.gd

# WAIT_CAP: the most frames to wait for something to happen. BURN_MS: how long (ms) a step of the test takes (so that several of them do not fit in one frame's budget).
const WAIT_CAP := 900
const BURN_MS := 5.0

var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _burn(ms: float) -> void:
	var start := Time.get_ticks_usec()
	while (Time.get_ticks_usec() - start) / 1000.0 < ms:
		pass


func _main() -> void:
	InputSetup.register()
	Wardrobe.file = "user://loading_test.cfg"
	Wardrobe.reset()
	await _sequence_immediately()
	await _sequence_in_frames()
	await _screen()
	await _main_in_frames()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


func _sequence_immediately() -> void:
	var sequence := LoadSequence.new()
	sequence.immediate = true
	root.add_child(sequence)
	var order: Array[int] = []
	var seen: Array[float] = []
	var finished := [0]
	sequence.progressed.connect(func(f: float) -> void: seen.append(f))
	sequence.finished.connect(func() -> void: finished[0] += 1)
	sequence.add("a", func() -> void: order.append(1), 1.0)
	sequence.add_jobs("b", [func() -> void: order.append(2), func() -> void: order.append(3)] as Array[Callable], 2.0)
	sequence.add_dictionaries([{"name": "c", "call": func() -> void: order.append(4)}, {"name": "c", "call": func() -> void: order.append(5)}] as Array[Dictionary], {"c": 4.0})
	_check("immediately: nothing is done before start", order.is_empty() and sequence.progress() == 0.0)
	sequence.start()
	_check("then every step is done, in order, before start returns", order == [1, 2, 3, 4, 5], str(order))
	var rising := true
	for i in range(1, seen.size()):
		rising = rising and seen[i] >= seen[i - 1]
	_check("the progress only rises, and ends at 1", rising and is_equal_approx(seen[-1], 1.0), str(seen))
	_check("the steps of a name share its weight (a = 1 of 7, b = 2 of 7, c = 4 of 7)", is_equal_approx(seen[0], 1.0 / 7.0) and is_equal_approx(seen[2], 3.0 / 7.0) and is_equal_approx(seen[3], 5.0 / 7.0), str(seen))
	_check("it says it is finished, once", finished[0] == 1)
	await process_frame


func _sequence_in_frames() -> void:
	var sequence := LoadSequence.new()
	root.add_child(sequence)
	var done := [0]
	var seen: Array[float] = []
	var finished_frame := [-1]
	var frame := [0]
	sequence.progressed.connect(func(f: float) -> void: seen.append(f))
	sequence.finished.connect(func() -> void: finished_frame[0] = frame[0])
	for i in 12:
		sequence.add("burn", func() -> void:
			_burn(BURN_MS)
			done[0] += 1)
	sequence.start()
	var steps_by_frame: Array[int] = []
	var finished_at := -1
	for i in WAIT_CAP:
		await process_frame
		frame[0] += 1
		steps_by_frame.append(done[0])
		if finished_frame[0] >= 0:
			finished_at = finished_frame[0]
			break
	_check("in frames: it waits a frame or two before the first step (so the loading screen is shown first)", steps_by_frame[0] == 0)
	_check("and does only a few steps in a frame (the work is spread over frames)", steps_by_frame.size() > 4 and steps_by_frame.count(0) < steps_by_frame.size() / 2.0 and steps_by_frame.max() == 12, str(steps_by_frame))
	var last_step_frame := steps_by_frame.find(12) + 1
	_check("and finishes only after the frames in which what was made is drawn for the first time", finished_at - last_step_frame >= LoadSequence.SETTLE_FRAMES, "%d frames after the last step" % (finished_at - last_step_frame))
	var rising := true
	for i in range(1, seen.size()):
		rising = rising and seen[i] >= seen[i - 1]
	_check("the progress rises step by step to 1", rising and seen.size() >= 12 and is_equal_approx(seen[-1], 1.0), "%d reports" % seen.size())


func _screen() -> void:
	var screen := LoadingScreen.show_for(root, "1-2", "COOLING PLANT")
	await process_frame
	screen.set_progress(1.0)
	await process_frame
	_check("the loading screen's bar follows the progress smoothly (it is not full in one frame)", screen.shown() > 0.0 and screen.shown() < 0.5, "%.3f" % screen.shown())
	var frames := 0
	while screen.shown() < 1.0 and frames < WAIT_CAP:
		await process_frame
		frames += 1
	_check("and fills up", is_equal_approx(screen.shown(), 1.0), "%d frames" % frames)
	screen.fade_out()
	var gone := false
	for i in WAIT_CAP:
		await process_frame
		if not is_instance_valid(screen):
			gone = true
			break
	_check("it clears away by itself when told to", gone)


## Main, loaded in frames as a real game does (with the warm-ups left out: nothing is drawn here): paused behind the loading screen until the level is built and the player is in it.
func _main_in_frames() -> void:
	TestArena.use()
	Main.load_in_frames = true
	var main: Node = load(AssetPaths.MAIN_SCENE).instantiate()
	root.add_child(main)
	var shown := get_nodes_in_group(Groups.PLAYER).is_empty()
	var screens := root.find_children("*", "LoadingScreen", true, false)
	_check("at the start the game is paused behind a loading screen, and the player is not made yet", paused and screens.size() == 1 and shown, "paused %s, %d screens" % [paused, screens.size()])
	var level: Level
	for n in main.get_children():
		if n is Level:
			level = n
	_check("and the level is not built yet (it is built a piece at a time)", level != null and level.get_child_count() < 20, "%d children" % (level.get_child_count() if level != null else -1))
	var shown_values: Array[float] = []
	var frames := 0
	while paused and frames < WAIT_CAP:
		await process_frame
		frames += 1
		if screens.size() == 1 and is_instance_valid(screens[0]):
			shown_values.append((screens[0] as LoadingScreen).shown())
	var rising := true
	for i in range(1, shown_values.size()):
		rising = rising and shown_values[i] >= shown_values[i - 1]
	_check("the game is let go once it is ready (%d frames)" % frames, not paused and frames > LoadSequence.SETTLE_FRAMES, "%d frames" % frames)
	_check("the bar only went up while it loaded", rising and shown_values.size() > 5)
	var player := get_first_node_in_group(Groups.PLAYER) as Player
	_check("the player is in the level, at its start, and the level is built", player != null and level.spawn != Vector2.ZERO and level.get_child_count() > 20, "%d children" % level.get_child_count())
	for i in 40:
		await process_frame
	_check("the loading screen has cleared away", root.find_children("*", "LoadingScreen", true, false).is_empty())
	Main.load_in_frames = false
	main.queue_free()
	await process_frame
