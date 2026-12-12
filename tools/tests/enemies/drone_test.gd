extends SceneTree
## The searcher drone: four skins built from a level's letters and put together from parts, a patrol that glances both ways before turning, a searchlight that goes off and
## on (and walls stop it), orange lamps until it sees someone and red after, the laser charged at once and on the move (which can be dodged), the chase to head height at a
## distance, the hop out of a throw's way, that every light attack and every heavy attack can reach it there, three quarters of an AI Bro's health, and that it gives up and flies home. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/enemies/drone_test.gd

# WAIT_CAP: the most frames to wait for something to happen before the check fails.
const WAIT_CAP := 600

# WALL_STAY_CAP: the most frames (about 3 seconds) a drone may stay at a wall in a row: it glances both ways (about 1.1 seconds) and turns.
const WALL_STAY_CAP := 200

# HOVER: the height (px, up is negative) the drones of these tests search at, above the floor at y = 0.
const HOVER := -300.0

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
		await physics_frame


## Wait until `done` says so (at most WAIT_CAP frames); true if it did.
func _until(done: Callable) -> bool:
	for i in WAIT_CAP:
		if done.call():
			return true
		await physics_frame
	return false


func _solid(rect_in_world: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = rect_in_world.size
	shape.shape = rect
	body.position = rect_in_world.get_center()
	body.add_child(shape)
	world.add_child(body)


## A wide floor at y = 0 and the hero on it at `player_x`, facing right.
func _make_world(player_x: float) -> void:
	world = Node2D.new()
	root.add_child(world)
	_solid(Rect2(-3000, 0, 6000, 600))
	player = Player.new()
	player.position = Vector2(player_x, 0.0)
	player.spawn = player.position
	world.add_child(player)
	player._facing = 1


func _drop_world() -> void:
	world.queue_free()
	await _wait(3)


func _drone(at: Vector2, skin := "saucer", values := {}) -> Drone:
	var drone := Drone.new()
	drone.skin_id = skin
	drone.position = at
	drone.configure(values)
	world.add_child(drone)
	return drone


func _main() -> void:
	InputSetup.register()
	Wardrobe.file = "user://drone_test.cfg"
	Wardrobe.reset()
	await _wait(2)
	await _skins()
	await _from_a_level()
	await _searching()
	await _at_a_wall()
	await _spotting()
	await _attacking()
	await _dodging()
	await _reaching_it()
	await _heavy_attacks()
	await _dying_and_losing()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


func _skins() -> void:
	var bad: Array[String] = []
	for ch: String in DroneSkin.CHARS:
		var skin := DroneSkin.of(DroneSkin.CHARS[ch])
		var parts := ["body", "lamps_orange", "lamps_red", "eye_orange", "eye_red", "barrel", "joint", "icon"]
		for frame in DroneSkin.ANIMATION_FRAMES:
			if not skin.rotors.is_empty():
				parts.append("rotor_%d" % (frame + 1))
			if not skin.flames.is_empty():
				parts.append("flame_%d" % (frame + 1))
		for part: String in parts:
			if skin.texture(part) == null:
				bad.append("%s/%s" % [skin.id, part])
		var kind := TileRegistry.kind_for_char(ch)
		if str((kind.get("sprite", {}) as Dictionary).get("drone", "")) != skin.id or EditorCatalog.get_instance().texture(kind) == null:
			bad.append("%s: registry or editor picture" % ch)
	_check("four skins, each with all its pictures, a letter in the tile registry and a picture in the editor", DroneSkin.CHARS.size() == 4 and bad.is_empty(), str(bad))
	_check("a drone is as wide as an AI Bro and half as tall as one is drawn", is_equal_approx(Drone.BODY_SIZE.x, 76.0) and is_equal_approx(Drone.BODY_SIZE.y, 54.0))
	_check("and three quarters of an AI Bro's health (15 hit points to the Bro's 20)", Drone.starting_health() == 15 and Drone.starting_health() * 4 == AIBro.starting_health() * 3, str(Drone.starting_health()))


## The letters of a level's map become drones, with the values the level gives them.
func _from_a_level() -> void:
	var loaded := LevelFile.load_file(TestArena.FILE)
	var data: Dictionary = (loaded["data"] as Dictionary).duplicate(true)
	var column := 12
	for ch: String in DroneSkin.CHARS:
		var row: String = data["tiles"][8]
		data["tiles"][8] = row.substr(0, column) + ch + row.substr(column + 1)
		column += 4
	(data["objects"] as Dictionary)["12,8"] = {"type": "drone_saucer", "name": "Lookout", "props": {"patrol_radius": 40.0}}
	LevelData.use_file(data, TestArena.FILE.get_base_dir())
	var level := Level.new()
	level.level_id = LevelData.FILE_ID
	root.add_child(level)
	await _wait(3)
	var found := {}
	var named: Drone = null
	for e in get_nodes_in_group(Groups.ENEMIES):
		if e is Drone:
			found[(e as Drone).skin_id] = true
			if (e as Drone).display_name == "Lookout":
				named = e
	_check("a level's letters put drones of each skin in it", found.size() == 4, str(found.keys()))
	_check("with the name and the values the level gives", named != null and named.patrol_radius == 40.0)
	level.queue_free()
	await _wait(3)


func _searching() -> void:
	_make_world(-2000.0)
	var drone := _drone(Vector2(0, HOVER), "quad", {"patrol_radius": 90.0})
	await _wait(2)
	var left := 0.0
	var right := 0.0
	var looked := {}
	var turns := 0
	var lit := {true: 0, false: 0}
	var blinked := {true: false, false: false}
	var before := drone._dir
	for i in 900:
		await physics_frame
		left = minf(left, drone.global_position.x)
		right = maxf(right, drone.global_position.x)
		lit[drone.visual.cone.is_on()] += 1
		blinked[drone.visual.lamps_lit()] = true
		if drone.state == Drone.State.LOOK:
			looked[signf(drone.visual._look_wanted)] = true
		if drone._dir != before:
			turns += 1
			before = drone._dir
	_check("it hovers back and forth about its home", left < -70.0 and right > 70.0 and left > -130.0 and right < 130.0 and turns >= 2, "%.0f..%.0f, %d turns" % [left, right, turns])
	_check("and looks to both sides before it turns back", looked.has(1.0) and looked.has(-1.0), str(looked.keys()))
	var share := float(lit[true]) / float(lit[true] + lit[false])
	_check("its searchlight goes off and on at a fixed interval", share > 0.55 and share < 0.78, "on %.0f%% of the time" % (share * 100.0))
	_check("its lamps are orange and blink while it searches", not drone.visual.is_alert() and blinked[true] and blinked[false])
	var skin := DroneSkin.of(drone.skin_id)
	var halos := drone.visual._halos.get_children()
	_check("every lamp and the lens give off an orange light that goes on and off with the lamps",
			halos.size() == skin.lamps.size() and not skin.lamps.is_empty() and (halos[0] as Sprite2D).modulate == DroneVisual.SEARCH_GLOW
			and drone.visual._eye_halo.modulate == DroneVisual.SEARCH_GLOW and drone.visual._halos.visible == drone.visual.lamps_lit(), "%d lamps" % halos.size())
	_drop_world()
	await _wait(3)


## A drone whose beat reaches a wall (as in the foundry, beside a tall block) glances both ways, turns and flies back along the wall: it does not stand there looking about for ever
## (it did: the wall it rested against counted as a wall in its way after it had turned).
func _at_a_wall() -> void:
	_make_world(-2000.0)
	_solid(Rect2(-560, -350, 560, 350))                  # a tall block with its right face at x = 0, the floor at its foot
	var drone := _drone(Vector2(175.0, -245.0), "saucer")       # (at its default beat: its left end is inside the block)
	await _wait(2)
	var rightmost := -INF
	var stay := 0                      # how many frames in a row it has been at the wall
	var longest := 0
	for i in 900:
		await physics_frame
		rightmost = maxf(rightmost, drone.global_position.x)
		stay = stay + 1 if drone.global_position.x < Drone.BODY_SIZE.x / 2.0 + 2.0 else 0
		longest = maxi(longest, stay)
	_check("a drone that reaches a wall turns back and flies on along it (it is not at the wall for ever)", longest < WALL_STAY_CAP and rightmost > 100.0, "longest stay %d frames, furthest %.0f" % [longest, rightmost])
	_drop_world()
	await _wait(3)


func _spotting() -> void:
	_make_world(-2000.0)
	var drone := _drone(Vector2(0, HOVER), "orb", {"patrol_radius": 0.0, "light_on_time": 0.5, "light_off_time": 30.0})
	drone._light_clock = 1.0                    # (in the dark part of the interval)
	await _wait(3)
	player.global_position = Vector2(0, 0)
	player.reset_physics_interpolation()
	await _wait(40)
	_check("someone under it while the light is off is not seen", not drone.is_alarmed() and not drone.visual.cone.is_on())
	player.global_position = Vector2(-500, 0)
	drone._light_clock = 0.0
	await _wait(3)
	_check("someone to the side of the light is not seen", not drone.is_alarmed() and drone.visual.cone.is_on())
	var roof := Rect2(-200, HOVER + 90.0, 400, 30)
	_solid(roof)
	drone._light_clock = 0.0
	player.global_position = Vector2(0, 0)
	await _wait(20)
	_check("a floor between them stops the light", not drone.is_alarmed())
	_drop_world()
	await _wait(3)

	_make_world(-2000.0)
	drone = _drone(Vector2(0, HOVER), "wing", {"patrol_radius": 0.0, "light_on_time": 30.0})
	drone._light_clock = 0.0
	await _wait(3)
	player.global_position = Vector2(10, 0)
	var seen := await _until(func() -> bool: return drone.is_alarmed())
	_check("walking into the light, the player is spotted", seen)
	await _wait(3)
	var changes := 0
	var was := drone.visual.lamps_lit()
	for i in 60:
		await physics_frame
		if drone.visual.lamps_lit() != was:
			changes += 1
			was = drone.visual.lamps_lit()
	_check("and the light round them turns red", (drone.visual._halos.get_child(0) as Sprite2D).modulate == DroneVisual.ALERT_GLOW and drone.visual._eye_halo.modulate == DroneVisual.ALERT_GLOW)
	_check("then its lamps are red and blink fast, and the searchlight is out", drone.visual.is_alert() and changes >= 6 and not drone.visual.cone.is_on(), "%d changes in a second" % changes)
	_drop_world()
	await _wait(3)


func _attacking() -> void:
	_make_world(0.0)
	var drone := _drone(Vector2(260, HOVER), "saucer", {"patrol_radius": 0.0})
	await _wait(3)
	drone._spot()
	var from := drone.global_position
	var charging := await _until(func() -> bool: return drone.state == Drone.State.CHARGE)
	var health := player.health
	var frames := 0
	while drone.state == Drone.State.CHARGE and frames < WAIT_CAP:
		await physics_frame
		frames += 1
	_check("it charges for half a second", charging and absi(frames - roundi(Drone.CHARGE_TIME * 60.0)) <= 2, "%d frames" % frames)
	_check("and keeps flying while it does", drone.global_position.distance_to(from) > 40.0, "%.0f px" % drone.global_position.distance_to(from))
	_check("and the laser it fires takes health", player.health == health - Drone.laser_damage(), "%d -> %d" % [health, player.health])
	var muzzle := drone.visual.muzzle()
	_check("its turret points down at an angle, at the player", muzzle.x < -4.0 and drone.visual.turret_angle() > PI / 2.0, "%.2f rad" % drone.visual.turret_angle())
	var shot: LaserShot = drone.visual.get_children().filter(func(n: Node) -> bool: return n is LaserShot).front()
	health = player.health
	var burns := shot.get_children().filter(func(n: Node) -> bool: return n is LaserImpact)
	_check("where it strikes the player it burns, and it reaches into their figure", burns.size() == 1 and player.body_box().grow(-6.0).has_point(shot.end_position()),
			"%s in %s" % [shot.end_position(), player.body_box()])
	var before_move := shot.end_position()
	player.global_position.x -= 40.0
	player.reset_physics_interpolation()
	await _wait(3)
	_check("the end of the beam and the burn stay on the player as they are knocked about", absf(shot.end_position().x - before_move.x + 40.0) < 20.0
			and (burns[0] as LaserImpact).global_position.distance_to(shot.end_position()) < 1.0, "%s -> %s" % [before_move, shot.end_position()])
	await _wait(roundi(LaserShot.HOLD * 60.0) - 6)
	_check("the beam stays at full strength long enough to be seen", is_instance_valid(shot) and is_equal_approx(shot.strength(), 1.0) and LaserShot.LIFE >= 0.5)
	await _wait(roundi(LaserShot.FADE * 60.0) + 8)
	_check("then it fades away, and the light that lingered did no more harm", not is_instance_valid(shot) and player.health == health, "%d -> %d" % [health, player.health])

	var head := player.global_position.y - Player.BODY_SIZE.y * Drone.HEAD_HEIGHT
	await _until(func() -> bool: return absf(drone.global_position.y - head) <= Drone.STANDOFF_SLACK)      # (it holds still while the beam is seen, then flies on)
	var side := drone.global_position.x - player.global_position.x
	_check("it chases to the height of the player's head, a little way off", absf(drone.global_position.y - head) <= Drone.STANDOFF_SLACK + 2.0 and side > 100.0 and side < 200.0,
			"%.0f px to the side, %.0f from head height" % [side, drone.global_position.y - head])

	# the aim is locked before the shot, so moving away dodges it
	await _until(func() -> bool: return drone.state == Drone.State.CHARGE and drone._timer > Drone.AIM_LOCK_TIME)
	health = player.health
	player.global_position.x -= 320.0
	player.reset_physics_interpolation()
	await _until(func() -> bool: return drone.state != Drone.State.CHARGE)
	_check("moving away once the aim is locked dodges the shot", player.health == health)
	_drop_world()
	await _wait(3)

	# spotted within range it starts to charge at once, wherever it is
	_make_world(0.0)
	drone = _drone(Vector2(180, -260), "orb", {"patrol_radius": 0.0})
	await _wait(3)
	drone._spot()
	await _wait(2)
	_check("it starts charging as soon as it spots someone in range", drone.state == Drone.State.CHARGE)
	_drop_world()
	await _wait(3)

	_make_world(0.0)
	drone = _drone(Vector2(460, -100), "quad", {"chase_speed": 0.0, "patrol_speed": 0.0})
	await _wait(3)
	drone._spot()
	await _wait(120)
	_check("its laser does not reach far: out of range it does not fire", drone.state == Drone.State.CHASE and player.health == player.max_health)
	_drop_world()
	await _wait(3)


## A throw it sees coming it hops out of, but not a second one soon after.
func _dodging() -> void:
	_make_world(0.0)
	var head := -Player.BODY_SIZE.y * Drone.HEAD_HEIGHT
	var drone := _drone(Vector2(Drone.STANDOFF, head), "saucer", {"patrol_radius": 0.0, "damage": 0, "health": 500})
	await _wait(3)
	drone._spot()
	var health := drone.health
	var shot := Bubble.launch(world, Vector2(-120.0, head), 1)
	var moved := [0.0]          # (in a list: a lambda cannot change a local number)
	var start := drone.global_position.y
	await _until(func() -> bool:
		moved[0] = maxf(moved[0], absf(drone.global_position.y - start))
		return not is_instance_valid(shot) or shot.position_after(0.0) == Vector2.INF or shot.global_position.x > drone.global_position.x + 80.0)
	_check("it hops out of the way of a shot it sees coming", drone.health == health and moved[0] > 40.0, "moved %.0f px" % moved[0])
	Bubble.launch(world, Vector2(drone.global_position.x - 90.0, drone.global_position.y), 1)
	var hit := await _until(func() -> bool: return drone.health < health)
	_check("but not a second one soon after", hit)
	_drop_world()
	await _wait(3)

	_make_world(0.0)
	drone = _drone(Vector2(0, HOVER), "quad", {"patrol_radius": 0.0, "light_on_time": 0.1, "light_off_time": 100.0, "health": 500})
	drone._light_clock = 50.0
	await _wait(3)
	var calm := drone.global_position.y
	Bubble.launch(world, Vector2(-120.0, HOVER), 1)
	await _until(func() -> bool: return drone.health < drone.max_health)
	_check("a drone that has seen nobody does not dodge", drone.health < drone.max_health and is_equal_approx(drone.global_position.y, calm))
	_drop_world()
	await _wait(3)


## Every light attack, thrown from where the drone holds itself, can hit it.
func _reaching_it() -> void:
	for torso: StringName in [&"t_shirt", &"shinobi_vest", &"leather_vest", &"smock", &"martial_gi", &"aloha_shirt"]:
		Wardrobe.reset()
		Wardrobe.change(&"torso", torso)
		_make_world(0.0)
		var head := -Player.BODY_SIZE.y * Drone.HEAD_HEIGHT
		var drone := _drone(Vector2(Drone.STANDOFF, head), "saucer", {"health": 500})
		await _wait(3)
		drone.set_active(false)                  # held where it attacks from
		player.attack_light()
		var hit := await _until(func() -> bool: return drone.health < drone.max_health)
		_check("the light attack of the %s reaches it where it attacks from" % torso, hit)
		_drop_world()
		await _wait(3)
	Wardrobe.reset()


## Every kind of heavy attack, held against a drone that is flying and attacking, hurts it: the EMP gun's bolt, the ninja's and the energy wave.
func _heavy_attacks() -> void:
	for torso: StringName in [&"t_shirt", &"shinobi_vest", &"martial_gi"]:
		Wardrobe.reset()
		Wardrobe.change(&"torso", torso)
		_make_world(0.0)
		var drone := _drone(Vector2(260, HOVER), "saucer", {"health": 500, "damage": 0, "patrol_radius": 0.0})
		await _wait(3)
		drone._spot()
		var head := -Player.BODY_SIZE.y * Drone.HEAD_HEIGHT
		await _until(func() -> bool: return absf(drone.global_position.y - head) <= Drone.STANDOFF_SLACK)
		Input.action_press(InputActions.ATTACK_HEAVY)
		var hit := await _until(func() -> bool: return drone.health < drone.max_health)
		Input.action_release(InputActions.ATTACK_HEAVY)
		_check("the heavy attack of the %s hurts a drone that is attacking" % torso, hit, "drone %.0f px above the floor" % -drone.global_position.y)
		_drop_world()
		await _wait(3)
	Wardrobe.reset()


func _dying_and_losing() -> void:
	_make_world(0.0)
	var drone := _drone(Vector2(200, -100), "orb", {"health": 500})
	await _wait(3)
	drone.take_hit(Projectile.DAMAGE, 0.0)
	_check("a hit alarms it", drone.is_alarmed() and drone.health == drone.max_health - Projectile.DAMAGE)
	var score := GameStats.score
	var tokens := get_nodes_in_group(Groups.TOKENS).size()
	var weak := _drone(Vector2(200, -300), "wing")           # (its own health: 15)
	await _wait(3)
	weak.take_hit(Projectile.DAMAGE, 0.0)
	await _wait(3)
	_check("one thrown object does not destroy a drone (15 hit points): 5 are left", is_instance_valid(weak) and weak.health == Drone.starting_health() - Projectile.DAMAGE, str(weak.health))
	weak.take_hit(Projectile.DAMAGE, 0.0)
	await _wait(3)
	_check("a second one destroys it", not is_instance_valid(weak))
	_check("it scores and drops Tokens, like a Bro", GameStats.score == score + GameStats.KILL_SCORE and get_nodes_in_group(Groups.TOKENS).size() == tokens + Drone.TOKENS)

	var other := _drone(Vector2(200, -300), "wing", {"patrol_radius": 0.0, "health": 500})
	await _wait(3)
	var home := other.global_position
	other._spot()
	await _wait(60)
	player.global_position.x = -1500.0
	player.reset_physics_interpolation()
	await _wait(5)
	_check("when the player is far away it gives up: orange again", not other.is_alarmed() and not other.visual.is_alert())
	var back := await _until(func() -> bool: return other.state != Drone.State.RETURN)
	_check("and flies home to search again", back and other.global_position.distance_to(home) < Drone.STANDOFF_SLACK * 3.0, "%.0f px from home" % other.global_position.distance_to(home))
	player.global_position = Vector2(0, 0)
	player.reset_physics_interpolation()
	other._spot()
	player.die("health")
	_check("the player respawning ends the chase", not other.is_alarmed())

	other.set_active(false)
	var at := other.global_position
	await _wait(60)
	_check("put to sleep it does nothing", other.global_position == at)
	_drop_world()
	await _wait(3)
