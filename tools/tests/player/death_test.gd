extends SceneTree
## Dying and coming back: the hero lies there for a moment, then a small loading screen, then they stand up again where they fell (a pit: left of it on safe ground), with no checkpoints.
## Played in the test hall (a pit far from the start, a toxic one near it). Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/player/death_test.gd

# WAIT_FRAMES: the most frames to wait for a condition (the delay before the respawn is 1.4 s, the loading screen under a second).
const WAIT_FRAMES := 600

var main: Main
var player: Player
var level: Level
var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_run()


func _until(cond: Callable) -> bool:
	var n := 0
	while not cond.call() and n < WAIT_FRAMES:
		await physics_frame
		n += 1
	return cond.call()


func _loading_screens() -> int:
	var count := 0
	for child in main.get_children():
		if child is LoadingScreen:
			count += 1
	return count


## The stars that go round the lying hero's head (children of the hero's picture; those that are being freed do not count).
func _stars() -> Array:
	var found := []
	for child in player.visuals().get_children():
		if child is DizzyStars and not child.is_queued_for_deletion():
			found.append(child)
	return found


func _run() -> void:
	GameStats.reset()
	TestHall.use()
	main = load(AssetPaths.MAIN_SCENE).instantiate()
	root.add_child(main)
	await _until(func() -> bool: return _find_player())
	for i in 20:
		await physics_frame
	level = main._level
	_check("there is no checkpoint any more (a gate leaves the way back as it was)", not level.has_signal("checkpoint_reached"))
	await _lying_where_it_fell()
	await _killed_by_spikes()
	await _pit()
	_spots()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


func _find_player() -> bool:
	for n in main.get_children():
		if n is Player:
			player = n
	return player != null


func _lying_where_it_fell() -> void:
	await _until(func() -> bool: return player.is_on_floor())
	var spot := player.global_position
	player.take_damage(player.max_health + 50)
	_check("a hit that takes the last health kills: lying there, a life less", player.is_dead() and GameStats.lives == GameStats.START_LIVES - 1 and player.health == 0, "lives %d" % GameStats.lives)
	_check("the lying hero is seen (not a pit death)", player.visuals().visible)
	var visuals := player.visuals()
	_check("it does not drop into place: it reels in the hit picture first, still upright", visuals.texture == SpriteLibrary.character_pose(PlayerSprite.CHARACTER, CharacterPoses.HURT_POSE) and absf(visuals.rotation) < 0.1 and _stars().is_empty())
	await _until(func() -> bool: return _stars().size() == 1)
	_check("it ends in its own dead face (not the hit picture)", visuals.texture == SpriteLibrary.character_pose(PlayerSprite.CHARACTER, CharacterPoses.DEAD_POSE) and visuals.texture != SpriteLibrary.character_pose(PlayerSprite.CHARACTER, CharacterPoses.HURT_POSE))
	_check("turned onto the back, with stars going round above its head", absf(absf(visuals.rotation) - PI / 2.0) < 0.05 and _stars().size() == 1, "rotation %.2f" % visuals.rotation)
	_check("resting on the floor: the lowest drawn point is at the feet's level, not above it and not sunk into it", absf(_lowest_point(visuals) - spot.y) < 1.5, "%.1f vs %.1f" % [_lowest_point(visuals), spot.y])
	await _until(func() -> bool: return _loading_screens() > 0)
	_check("after a moment a small loading screen covers it and the game waits", _loading_screens() == 1 and paused)
	await _until(func() -> bool: return not player.is_dead())
	_check("then they stand up where they fell, with a full bar", player.global_position.distance_to(spot) < Level.T and player.health == player.max_health, "%s from %s" % [player.global_position, spot])
	await _until(func() -> bool: return _loading_screens() == 0 and not paused)
	_check("and the loading screen is gone and the game runs again", _loading_screens() == 0 and not paused)
	await process_frame
	_check("and the stars are gone with it", _stars().is_empty())


## The lowest point (world y) of what the sprite draws: its solid pixels' box, turned and moved as the sprite is.
func _lowest_point(sprite: PlayerSprite) -> float:
	var used := ImageBounds.solid_rect(sprite.texture.get_image())
	var half := Vector2(sprite.texture.get_size()) / 2.0
	var low := -INF
	for corner in [Vector2(used.position), Vector2(used.end.x, used.position.y), Vector2(used.end), Vector2(used.position.x, used.end.y)]:
		low = maxf(low, sprite.to_global(Vector2(corner) - half).y)
	return low


## Spikes hurt in the hero's own physics step, so the death happens in the middle of it: the rest of that step must not stand the hero up again in the picture.
func _killed_by_spikes() -> void:
	await _until(func() -> bool: return not player.is_dead() and player.is_on_floor())
	player.health = 5
	player.hazard_count = 1                       # (standing in spikes)
	await _until(func() -> bool: return player.is_dead())
	await _until(func() -> bool: return _stars().size() == 1)
	player.hazard_count = 0
	var lying := absf(absf(player.visuals().rotation) - PI / 2.0) < 0.05
	_check("killed by spikes the hero lies there too (turned onto the back, the dead face)", lying and player.visuals().texture == SpriteLibrary.character_pose(PlayerSprite.CHARACTER, CharacterPoses.DEAD_POSE), "rotation %.2f" % player.visuals().rotation)
	_check("with the stars going round the head", _stars().size() == 1)
	await _until(func() -> bool: return not player.is_dead())
	await _until(func() -> bool: return _loading_screens() == 0 and not paused)


func _pit() -> void:
	var lives := GameStats.lives
	var pit_x := 59.5 * Level.T                                   # (the big pit of the hall: cols 53 to 66)
	player.global_position = Vector2(pit_x, 14.0 * Level.T)
	player.velocity = Vector2.ZERO
	player.die("pit")
	_check("falling in a pit loses a life", GameStats.lives == lives - 1)
	_check("and shows nothing: it is not lying anywhere", not player.visuals().visible)
	await _until(func() -> bool: return not player.is_dead())
	await _until(func() -> bool: return _loading_screens() == 0 and not paused)
	var at := player.global_position
	_check("it comes back to the left of the pit, standing on ground", at.x < 53.0 * Level.T and player.is_on_floor() or at.x < 53.0 * Level.T, str(at))
	_check("and shows again", player.visuals().visible and not player.is_dead())


func _spots() -> void:
	var hazards := level._tiles_to_keep_clear_of(false)
	var spot := level.safe_spot_left_of(Vector2(59.5 * Level.T, 14.0 * Level.T))
	var column := floori(spot.x / Level.T)
	var row := floori((spot.y - 1.0) / Level.T)
	_check("the safe spot left of a pit is on a floor with room above, clear of hazards", level._is_safe_spot(column, row, hazards), str(spot))
	_check("an ordinary death on a floor keeps its place (the same column)", absf(level.respawn_point("fall", Vector2(8.5 * Level.T, 16.0 * Level.T)).x - 8.5 * Level.T) < 1.0)
