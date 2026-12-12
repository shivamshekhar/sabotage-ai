class_name Main
extends Node2D
## Entry point: wires input, level, player, camera, touch controls and the win banner.
## Set env var PREVIEW=1 to render a zoomed-out view of the whole level.

# TOUCH_SIDE_PADDING: on phones only, how far in pixels the camera may scroll past each end
# of the level. The level draws that much decorative wall beyond its edges
# (Level.side_padding) and the camera limits are widened by the same amount:
#     limit_left = -padding,   limit_right = world width + padding
# Without it the camera stops at the level edge, which can leave the player hidden behind
# the D-pad at the start or the buttons at the end. It must be at least the D-pad's right
# edge plus its grab padding plus half the player's width (see TouchControls: MARGIN,
# DPAD_RADIUS, DPAD_GRAB_PADDING and Player.BODY_SIZE).
# Higher: more empty wall visible at the level's ends. Lower: the player can disappear
# behind the controls. tools/tests/ui/hud_clearance_test.gd checks this.
const TOUCH_SIDE_PADDING := 400

# ARRIVAL_FLASH_TIME: seconds the white of the title screen's flash takes to clear away when the first level starts.
const ARRIVAL_FLASH_TIME := 0.9


var _level_id := ""

# fight: the boss fight, in a level that has a boss (null otherwise).
var fight: BossFight
var _level: Level

# _player: the player of this level (what is carried to the next level is read from it, see GameStats.save_player()).
var _player: Player


# STEP_WEIGHTS: how much of the loading bar each kind of step is (the time it takes, in ms, on a PC: measured with LOAD_TIMING=1, see LoadSequence): all the steps of a name together; the pieces of
# building a level by their names (Level.build_steps()), then putting the player and the interface together, making the hero's poses and getting the effects ready.
const STEP_WEIGHTS := {
	"background pictures": 85.0, "background": 20.0, "edges": 1.0, "tiles": 120.0, "colliders": 6.0, "ledges": 1.0, "falling ledges": 6.0, "barriers": 1.0, "ladders": 3.0,
	"laser gates": 1.0, "terminals": 2.0, "pits": 18.0, "health pickups": 5.0, "batched tiles": 2.0, "assemble": 7.0, "poses": 165.0, "effects": 35.0,
}

## Make the next Main take the whole time a real game takes (a loading screen, the work done a piece at a time) even in a headless run (the tests of the loading screen).
static var load_in_frames := false

var _loading: LoadSequence
var _watchdog: FrameWatchdog


func _ready() -> void:
	InputSetup.register()
	_watchdog = FrameWatchdog.new()                                 # (lowers the graphics quality if the game runs slowly on this device)
	add_child(_watchdog)
	_level_id = _chosen_level_id()
	var boss_name := BossFight.boss_of(_level_id)
	MusicPlayer.ensure_playing(get_tree(), MusicPlayer.BOSS_TRACK if boss_name != "" else MusicPlayer.TRACK)

	# Everything the level needs is made in steps (see LoadSequence): behind a loading screen, a few at a time, so that no frame of the game is long and the first things the game draws are
	# already prepared; or all at once in a headless run (the tests), where there is nothing to show.
	var no_display := DisplayServer.get_name() == "headless"
	var immediate := no_display and not load_in_frames
	_loading = LoadSequence.new()
	_loading.immediate = immediate
	var screen: LoadingScreen = null
	if not immediate:
		screen = LoadingScreen.show_for(self, LevelData.stage_label(_level_id), LevelData.title(_level_id))
		_loading.progressed.connect(screen.set_progress)
		get_tree().paused = true                                  # (the game waits behind the loading screen: the player must not fall, the enemies must not walk)
		ScreenFlash.reveal_if_arriving(get_tree(), ARRIVAL_FLASH_TIME)    # (coming from the title screen's flash: clear away from white, to the loading screen)
	add_child(_loading)
	var level := Level.new()
	level.level_id = _level_id
	level.defer_build = true
	if TouchControls.should_show():
		# Let the camera scroll a little past each end so the player isn't hidden behind the
		# D-pad (left) or the buttons (right) near the level's edges.
		level.side_padding = TOUCH_SIDE_PADDING
	add_child(level)
	_level = level
	_loading.add_dictionaries(level.build_steps(), STEP_WEIGHTS)
	_loading.add("assemble", _assemble.bind(level, boss_name), STEP_WEIGHTS["assemble"])
	if not no_display:                                         # (nothing is drawn in a headless run: nothing to prepare, and the tests would wait for it)
		var worn := Wardrobe.outfit()
		_loading.add_jobs("poses", OutfitComposer.warm_up_jobs(worn), STEP_WEIGHTS["poses"])
		_loading.add_jobs("effects", EffectWarmUp.jobs(self), STEP_WEIGHTS["effects"])
	_loading.finished.connect(_on_loaded.bind(screen))
	_loading.start()


## The game is made: let it go (the loading screen clears away).
func _on_loaded(screen: LoadingScreen) -> void:
	_watchdog.settle()                                              # (the first seconds of a level are slow on every device: they do not count)
	if screen != null:
		get_tree().paused = false
		screen.fade_out()


## What is put together once the level is built: the interface, the player, the camera, the boss fight, and what connects them.
func _assemble(level: Level, boss_name: String) -> void:
	Hud.add_to(self, LevelData.stage_label(_level_id))

	var player := Player.new()
	_player = player
	player.apply_tuning(level.player_tuning, level.terrain_tuning)
	player.spawn = level.spawn
	player.ladders = level.ladders
	player.position = level.spawn
	# Debug aid: START="column,row" starts the player standing on that map tile (row = the tile the
	# feet are in), e.g. to look at a part of a big level. It also becomes the respawn point.
	var start_at := OS.get_environment("START").split(",")
	if start_at.size() == 2:
		player.position = Vector2((float(start_at[0]) + 0.5) * Level.T, (float(start_at[1]) + 1.0) * Level.T)
		player.spawn = player.position
	add_child(player)
	PerfOverlay.add_to(self)
	GameStats.apply_to(player)    # the health and the vehicle (in the state it was in) from the last level; nothing in a new game

	if boss_name != "":
		# A boss level: the fight has its own camera; beating the boss finishes the level.
		fight = BossFight.new()
		add_child(fight)
		fight.setup(level, player)
		fight.defeated.connect(_on_boss_defeated)
		add_child(Vignette.new())
		if TouchControls.should_show():
			add_child(TouchControls.new())
	else:
		_setup_camera(level, player)
	level.goal_reached.connect(_on_goal_reached)

	player.died.connect(_on_player_died)
	player.respawn_ready.connect(_on_respawn_ready)
	if get_tree().paused == false:
		ScreenFlash.reveal_if_arriving(get_tree(), ARRIVAL_FLASH_TIME)    # (headless: there is no loading screen to clear to)

	# Using a computer opens its puzzle; solving it switches the laser off.
	player.interacted.connect(func() -> void: level.try_interact(player.global_position))
	level.hack_requested.connect(func(laser_id: String, game: String) -> void:
		var popup := HackPopup.open(self, laser_id, game)
		popup.solved.connect(func(id: String) -> void: level.unlock_gate(id)))


## Which level to load, in this order: a level file given on the command line (`-- --level-file=path`) or in the environment
## variable LEVEL_FILE; the level chosen by finishing the previous one (LevelData.selected_id); the environment
## variable LEVEL (a folder name in levels/, such as "level_01_02", or "test" for the test level);
## otherwise the default level. An unknown value warns and falls back to the default.
func _chosen_level_id() -> String:
	var path := _level_file_path()
	if path != "":
		var loaded := LevelFile.load_file(path)
		if (loaded["data"] as Dictionary).is_empty():
			push_warning("Cannot play level file %s: %s" % [path, loaded["errors"]])
		else:
			for problem in loaded["errors"]:
				push_warning("Level file %s: %s" % [path, problem])
			LevelData.use_file(loaded["data"], path.get_base_dir())
			return LevelData.FILE_ID
	if LevelData.selected_id != "" and LevelData.has_level(LevelData.selected_id):
		return LevelData.selected_id
	var wanted := OS.get_environment("LEVEL")
	if wanted == "":
		return LevelData.DEFAULT_ID
	if not LevelData.has_level(wanted):
		push_warning("Unknown LEVEL '%s'; using level %s" % [wanted, LevelData.DEFAULT_ID])
		return LevelData.DEFAULT_ID
	return wanted


## The level file to play, if any: `--level-file=path` after `--` on the command line, or LEVEL_FILE.
func _level_file_path() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level-file="):
			return arg.trim_prefix("--level-file=")
	return OS.get_environment("LEVEL_FILE")


func _setup_camera(level: Level, player: Player) -> void:
	var cam := Camera2D.new()
	if OS.get_environment("PREVIEW") != "":
		cam.position = Vector2(level.world_w, level.world_h) / 2.0
		# Fit the whole level in the window (with a small margin).
		var view := Vector2(get_viewport().get_visible_rect().size)
		var fit := minf(view.x / level.world_w, view.y / level.world_h) * 0.95
		cam.zoom = Vector2(fit, fit)
		add_child(cam)
	else:
		cam.position_smoothing_enabled = true
		# Follow in the physics step, like the player it is attached to, so the two never drift apart by a
		# fraction of a pixel (the player's movement is interpolated; see project.godot, physics_interpolation).
		cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
		cam.limit_left = -level.side_padding
		cam.limit_top = 0
		cam.limit_right = level.world_w + level.side_padding
		cam.limit_bottom = level.world_h
		player.add_child(cam)
		add_child(Vignette.new())
		if TouchControls.should_show():  # phones only; hidden on PC
			add_child(TouchControls.new())
	cam.make_current()


# RESPAWN_TIME: seconds the small loading screen of a respawn takes to fill (the game waits behind it, then the player stands up). GAME_OVER_TIME: seconds the "GAME OVER" banner stays when the last
# life is lost, before the game goes back to the title screen.
const RESPAWN_TIME := 0.9
const GAME_OVER_TIME := 2.6

var _respawning := false


## The player died (they are lying on the ground, or fell into a pit): a life less. The respawn comes when they have lain there a moment (_on_respawn_ready()).
func _on_player_died(_cause: String) -> void:
	GameStats.lose_life()


## The player has lain there long enough: with a life left, a small loading screen and then they stand up again (where they died, or for a pit at the nearest safe spot to the left, see
## Level.respawn_point(); a boss fight starts again); with none left, GAME OVER and the title screen.
func _on_respawn_ready(cause: String, point: Vector2) -> void:
	if _respawning:
		return
	_respawning = true
	if GameStats.lives <= 0:
		await _game_over()
		return
	var screen := LoadingScreen.show_for(self, "TRY AGAIN", "LIVES: %d" % GameStats.lives, true)
	get_tree().paused = true                            # (the game waits behind the screen: nothing moves while the player is put back)
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(screen.set_progress, 0.0, 1.0, RESPAWN_TIME)
	await tween.finished
	_player.respawn_at(_level.respawn_point(cause, point))
	if fight != null:
		_restart_fight()
	get_tree().paused = false
	screen.fade_out()
	_respawning = false


## No life is left: GAME OVER on the screen for a moment, then a new game from the title screen (the score and the lives start again).
func _game_over() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 19
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var label := Label.new()
	label.text = "GAME OVER"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 36)
	label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 12)
	layer.add_child(label)
	add_child(layer)
	await get_tree().create_timer(GAME_OVER_TIME).timeout
	GameStats.reset()
	get_tree().change_scene_to_file(AssetPaths.TITLE_SCENE)


## A new boss fight in the same level: the old one (the boss, its Bros and bullets, its camera) is taken down first. The player has already stood up again, with a full bar.
func _restart_fight() -> void:
	fight.clear()
	fight = BossFight.new()
	add_child(fight)
	fight.setup(_level, _player)
	fight.defeated.connect(_on_boss_defeated)


# BOSS_DOWN_TIME: seconds the "boss defeated" message shows before the level is finished.
const BOSS_DOWN_TIME := 2.5

func _on_boss_defeated() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 19
	var label := Label.new()
	label.text = "BOSS DEFEATED\nRAM SALTMAN IS DOWN"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 36)
	label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 12)
	layer.add_child(label)
	add_child(layer)
	await get_tree().create_timer(BOSS_DOWN_TIME).timeout
	layer.queue_free()
	_on_goal_reached()


func _on_goal_reached() -> void:
	# Finishing a level loads the next one; after the last (or a level with no next) it starts again.
	Progress.clear(_level_id)      # (it can be played again from the title screen's LEVELS)
	var next := LevelData.next_id(_level_id)
	var again := next == ""
	if again:
		next = LevelData.DEFAULT_ID if LevelData.is_campaign(_level_id) else _level_id
	elif _player != null and is_instance_valid(_player):
		GameStats.save_player(_player)   # the health and the vehicle (with its damage and energy) go with the player into the next level
	var layer := CanvasLayer.new()
	layer.layer = 20
	var label := Label.new()
	label.text = "DATA CENTER OFFLINE\nLEVEL COMPLETE" if not again else "ALL DATA CENTERS OFFLINE\nTHE END (for now)"
	if not again:
		label.text += "\nNext: %s" % LevelData.title(next)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 36)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 12)
	layer.add_child(label)
	add_child(layer)
	await get_tree().create_timer(3.0).timeout
	if again:
		GameStats.reset()   # the game is over and starts again: the score, the health and the vehicle go too (points earned until now still counted)
	LevelData.selected_id = next
	get_tree().reload_current_scene()
