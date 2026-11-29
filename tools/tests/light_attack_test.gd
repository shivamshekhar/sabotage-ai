extends SceneTree
## The light attack follows the torso the hero wears: a thrown object (everyday, shuriken, guitar..., paintings...), the homing energy blast (half a thrown object's damage, curves
## in on an enemy like the mech's missile) or the soap bubble (drifts straight, floats up after its range and pops, never falls), and an outfit made piece by piece follows its torso.
## The toy gun is in the throwing poses of the outfit that blows bubbles, and only there. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/light_attack_test.gd

# WAIT_CAP: the most frames to wait for something to happen (a shot to arrive, a bubble to pop) before the check fails.
const WAIT_CAP := 400

# PICKS: how many objects are picked for the check that every pick is one the torso throws.
const PICKS := 60

# NOZZLE_MARGIN: how far (px) from the toy gun's nozzle a bubble may be when the check looks: it has flown a frame or two since it was blown.
const NOZZLE_MARGIN := 14.0

# HIGH_ENEMY_Y: how high above the hero's feet (px) the enemy that a blast must curve up to is: out of reach of a shot that flies straight.
const HIGH_ENEMY_Y := -200.0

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
		await process_frame


## A world with a wide floor at y = 0 and the hero standing on it, facing right, with a full energy bar.
func _make_world() -> void:
	world = Node2D.new()
	root.add_child(world)
	var body := StaticBody2D.new()
	body.collision_layer = PhysicsLayers.WORLD
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(6000, 600)
	shape.shape = rect
	body.position = Vector2(0, 300)
	body.add_child(shape)
	world.add_child(body)
	player = Player.new()
	player.position = Vector2(-1000.0, 0.0)
	player.spawn = player.position
	world.add_child(player)
	player._facing = 1


## An enemy that stands still at `at` (its feet).
func _bro(at: Vector2) -> AIBro:
	var b := AIBro.new()
	b.position = at
	world.add_child(b)
	b.set_physics_process(false)
	return b


func _drop_world() -> void:
	world.queue_free()
	await _wait(3)


## Wear `torso` (the rest of the outfit as it is) and throw once; returns the shot that was made (null if none in time).
func _shoot_with(torso: StringName) -> Node2D:
	Wardrobe.reset()
	Wardrobe.change(&"torso", torso)
	var made: Array[Node2D] = []
	player.threw.connect(func(shot: Node2D) -> void: made.append(shot))
	player.attack_light()
	var waited := 0
	while made.is_empty() and waited < WAIT_CAP:
		await process_frame
		waited += 1
	return null if made.is_empty() else made[0]


func _main() -> void:
	InputSetup.register()
	Wardrobe.file = "user://light_attack_test.cfg"
	await _wait(2)

	# ---- which light attack goes with which torso
	var kinds := {&"martial_gi": LightAttack.Kind.HOMING_BLAST, &"shinobi_vest": LightAttack.Kind.THROWN, &"leather_vest": LightAttack.Kind.THROWN,
			&"smock": LightAttack.Kind.THROWN, &"aloha_shirt": LightAttack.Kind.BUBBLE, &"t_shirt": LightAttack.Kind.THROWN, &"sleeveless": LightAttack.Kind.THROWN}
	var wrong: Array[String] = []
	for torso: StringName in kinds:
		if LightAttack.for_torso(torso)["kind"] != kinds[torso]:
			wrong.append(str(torso))
	_check("every torso has the light attack it should", wrong.is_empty(), str(wrong))
	var every_object := true
	for torso: StringName in LightAttack.BY_TORSO:
		var attack := LightAttack.for_torso(torso)
		if attack["kind"] == LightAttack.Kind.THROWN:
			for i in PICKS:
				if not SpriteLibrary.PROJECTILES.has(LightAttack.pick_object(attack)):
					every_object = false
	_check("and what a torso throws is always an object that has a picture", every_object)
	seed(7)
	var allowed := {&"shinobi_vest": ["shuriken"], &"leather_vest": SpriteLibrary.projectiles_in("guitars") + ["vinyl_record"],
			&"smock": SpriteLibrary.projectiles_in("paintings") + ["paintbrush", "palette"]}
	var strays: Array[String] = []
	for torso: StringName in allowed:
		for i in PICKS:
			var picked := LightAttack.pick_object(LightAttack.for_torso(torso))
			if not allowed[torso].has(picked):
				strays.append("%s throws %s" % [torso, picked])
	_check("the ninja throws shuriken, the rocker guitars and discs, the painter paintings, brushes and palettes", strays.is_empty(), str(strays))
	var everyday_ok := true
	for i in PICKS:
		everyday_ok = everyday_ok and LightAttack.EVERYDAY.has(LightAttack.pick_object(LightAttack.for_torso(&"t_shirt")))
	_check("a torso with no attack of its own throws the everyday objects", everyday_ok)
	_check("an energy blast costs half the energy of a throw, the other attacks the full cost", is_equal_approx(LightAttack.energy_cost(LightAttack.for_torso(&"martial_gi")), Player.THROW_ENERGY_COST * 0.5)
			and is_equal_approx(LightAttack.energy_cost(LightAttack.for_torso(&"smock")), Player.THROW_ENERGY_COST))
	_check("a blast does half of what a thrown object does", HomingBlast.DAMAGE == Projectile.DAMAGE / 2 and HomingBlast.DAMAGE > 0, str(HomingBlast.DAMAGE))

	# ---- the shot that is made follows the torso, also for an outfit put together by hand
	_make_world()
	await _wait(3)
	var shot := await _shoot_with(&"shinobi_vest")
	_check("a shinobi vest throws a shuriken", shot is Projectile and (shot as Projectile).object_name == "shuriken")
	_check("which whirls much faster than other thrown things", shot is Projectile and (shot as Projectile).spin_speed() >= Projectile.SPIN_SPEED * 3.0)
	await _wait(30)
	player.energy.set_level(1.0)
	var level_before := player.energy.level
	var other := await _shoot_with(&"martial_gi")
	_check("a martial-arts gi, worn with the other pieces as they were, fires an energy blast", other is HomingBlast)
	_check("and the shot took that energy from the bar", is_equal_approx(player.energy.level, level_before - LightAttack.energy_cost(LightAttack.for_torso(&"martial_gi"))), "%.3f" % player.energy.level)
	var fist := player.visuals().fist_front(1)
	_check("and the blast leaves the fist", other.global_position.distance_to(fist) < NOZZLE_MARGIN, "%.1f px from it" % other.global_position.distance_to(fist))
	await _wait(30)
	var bubble := await _shoot_with(&"aloha_shirt")
	_check("an aloha shirt blows a bubble", bubble is Bubble)
	var nozzle := player.visuals().toy_gun_muzzle(1)
	_check("a bubble leaves the nozzle of the toy gun", bubble.global_position.distance_to(nozzle) < NOZZLE_MARGIN, "%.1f px from it" % bubble.global_position.distance_to(nozzle))
	var hand_y := bubble.global_position.y
	var start_x := bubble.global_position.x
	var floated_from := -1.0
	var waited := 0
	while not (bubble as Bubble).is_floating() and waited < WAIT_CAP:
		await process_frame
		waited += 1
	var drift := bubble.global_position.x - start_x
	_check("a bubble drifts about its range straight ahead", absf(drift - Bubble.RANGE) < Bubble.SPEED / 30.0, "%.0f px" % drift)
	_check("and keeps level with the hand while it does (a thrown object would have fallen)", absf(bubble.global_position.y - hand_y) <= Bubble.WOBBLE_SIZE * 2.0 + 1.0, "%.0f px off" % (bubble.global_position.y - hand_y))
	floated_from = bubble.global_position.y
	await _wait(20)
	_check("then it floats up", bubble.global_position.y < floated_from - 10.0, "%.0f px" % (floated_from - bubble.global_position.y))
	waited = 0
	while is_instance_valid(bubble) and waited < WAIT_CAP:
		await process_frame
		waited += 1
	_check("and pops after a while", not is_instance_valid(bubble))
	await _drop_world()

	# ---- a blast curves in on an enemy that a straight shot would miss; a bubble hurts what it meets
	_make_world()
	await _wait(3)
	var high := _bro(Vector2(player.global_position.x + 420.0, player.global_position.y + HIGH_ENEMY_Y))
	var homing := await _shoot_with(&"martial_gi")
	waited = 0
	while is_instance_valid(homing) and waited < WAIT_CAP:
		await process_frame
		waited += 1
	_check("an energy blast curves up and hits an enemy above its path", high.health == high.max_health - HomingBlast.DAMAGE, "%d of %d" % [high.health, high.max_health])
	await _drop_world()

	_make_world()
	await _wait(3)
	var near := _bro(Vector2(player.global_position.x + 260.0, player.global_position.y))
	var blown := await _shoot_with(&"aloha_shirt")
	waited = 0
	while is_instance_valid(blown) and waited < WAIT_CAP:
		await process_frame
		waited += 1
	_check("a bubble hurts the enemy it meets like a thrown object does", near.health == near.max_health - Bubble.DAMAGE, "%d of %d" % [near.health, near.max_health])
	await _drop_world()

	# ---- the toy gun is in the hand while throwing, for the outfit that blows bubbles only
	Wardrobe.reset()
	var plain := Wardrobe.outfit().copy()
	var aloha := plain.copy()
	aloha.set_style(&"torso", &"aloha_shirt")
	var seen := true
	var absent := true
	for pose in OutfitComposer.TOY_GUN_POSES:
		seen = seen and OutfitComposer.part_image(aloha, pose, &"gun") != null
		absent = absent and OutfitComposer.part_image(plain, pose, &"gun") == null
	_check("the aloha shirt holds a toy gun in both throwing poses", seen)
	_check("an outfit without bubbles has no gun in the throwing poses", absent)
	_check("and the shooting pose has its gun whatever is worn", OutfitComposer.part_image(plain, "shoot", &"gun") != null and OutfitComposer.part_image(aloha, "shoot", &"gun") != null)
	_check("the picture of the throw differs with the toy gun", OutfitComposer.compose(aloha, "action2").get_data() != OutfitComposer.compose(plain, "action2").get_data())
	Wardrobe.reset()
	Wardrobe.forget()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)
