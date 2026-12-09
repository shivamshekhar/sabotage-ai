extends SceneTree
## Every unlock puzzle: it can be solved, a mistake does not solve it, it restarts, it fits in the popup,
## and the popup picks a different one each time. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/ui/minigame_test.gd

# MAX_PANEL_HEIGHT: the tallest the popup window may become, in the game's 720-pixel-high reference screen.
# A puzzle that needs more would run off the screen.
const MAX_PANEL_HEIGHT := 700.0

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
	await _wait(2)
	_check("there are several puzzles to choose from", HackPopup.GAME_NAMES.size() >= 8, str(HackPopup.GAME_NAMES.size()))

	for game_name in HackPopup.GAME_NAMES:
		HackPopup.force_game = game_name
		var popup := HackPopup.open(root, "1", "random")
		await _wait(4)
		var game: Minigame = popup.game
		_check("%s: has instructions" % game_name, game.instructions != "")
		var panel := popup.get_child(1).get_child(0) as Control
		_check("%s: fits in the popup on screen" % game_name, panel.size.y <= MAX_PANEL_HEIGHT, "panel %.0f px tall" % panel.size.y)
		var done := [false]
		game.solved.connect(func() -> void: done[0] = true)

		await game.auto_fail()
		await _wait(int(Minigame.RETRY_DELAY * 60.0) + 20)
		_check("%s: a mistake does not solve it" % game_name, not done[0])
		await game.auto_solve()
		var waited := 0
		while not done[0] and waited < 900:
			await _wait(1)
			waited += 1
		_check("%s: it can be solved" % game_name, done[0], "%d frames" % waited)
		popup.close_popup()
		await _wait(3)

	await _color_timer()

	# Each computer is given a puzzle at random the first time it is used.
	HackPopup.force_game = ""
	GameStats.reset()
	var seen := {}
	var last := ""
	var repeats := 0
	for i in 40:
		var popup := HackPopup.open(root, "computer %d" % i, "random")
		if popup.game_name == last:
			repeats += 1
		last = popup.game_name
		seen[popup.game_name] = true
		popup.close_popup()
		await _wait(1)
	_check("a computer used for the first time gets a random puzzle (%d of %d seen on 40 computers)" % [seen.size(), HackPopup.random_pool().size()], seen.size() >= 6, str(seen.keys()))
	_check("never the same puzzle twice in a row", repeats == 0, "%d repeats" % repeats)
	_check("resting puzzles are never picked at random", not seen.has("captcha"), str(seen.keys()))
	await _same_computer()

	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


## The colour puzzle runs against the clock: a round that is not answered in time starts the puzzle over.
func _color_timer() -> void:
	HackPopup.force_game = "color_word"
	var popup := HackPopup.open(root, "1", "random")
	await _wait(4)
	var game := popup.game as ColorWordGame
	_check("the colour puzzle shows a timer bar that is running", game._bar.visible and game._clock_left > 0.0 and is_equal_approx(game._clock_total, ColorWordGame.TIME_LIMIT))
	game._right.pressed.emit()
	await _wait(2)
	_check("a right pick starts the bar full again for the next round", game._round_no == 1 and game._clock_left > ColorWordGame.TIME_LIMIT - 0.5)
	game._clock_left = 0.01
	await _wait(3)
	_check("running out of time says so and stops the round", game._status.text == ColorWordGame.SLOW_MESSAGE and game._over, game._status.text)
	await _wait(int(Minigame.RETRY_DELAY * 60.0) + 20)
	_check("and the puzzle starts over from its first round, with a full bar", game._round_no == 0 and not game._over and game._clock_left > ColorWordGame.TIME_LIMIT - 0.5)
	popup.close_popup()
	await _wait(2)
	var quick := ColorWordGame.new()
	quick.params = {"time_limit": 9.0}
	root.add_child(quick)
	await _wait(2)
	_check("a level can set the seconds of a round", is_equal_approx(quick._clock_total, 9.0))
	quick.queue_free()
	await _wait(2)


## Leaving a computer's puzzle and using it again brings back the same one, from the beginning, until a new run starts.
func _same_computer() -> void:
	GameStats.reset()
	var first := HackPopup.open(root, "7", "random")
	var kept := first.game_name
	first.close_popup()
	await _wait(1)
	var other := HackPopup.open(root, "8", "random")
	other.close_popup()
	await _wait(1)
	var same := true
	for i in 12:
		var again := HackPopup.open(root, "7", "random")
		same = same and again.game_name == kept
		again.close_popup()
		await _wait(1)
	_check("closing a computer's puzzle and using it again brings back the same puzzle", same, kept)
	_check("each computer keeps its own", GameStats.terminal_games.size() == 2, str(GameStats.terminal_games))
	GameStats.reset()
	_check("a new run forgets them: the computers pick anew", GameStats.terminal_games.is_empty())
