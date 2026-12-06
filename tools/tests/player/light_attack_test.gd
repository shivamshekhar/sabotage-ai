extends SceneTree
## The light attack follows the torso the hero wears: a thrown object (everyday, shuriken, guitar..., paintings...), the homing energy blast (half a thrown object's damage, curves
## in on an enemy like the mech's missile) or the soap bubble (drifts straight, floats up after its range and pops, never falls), and an outfit made piece by piece follows its torso.
## The toy gun is in the throwing poses of the outfit that blows bubbles, and only there. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/player/light_attack_test.gd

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
func _shoot_with(attack: StringName) -> Node2D:
	Loadout.equip_attack(attack)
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
	Loadout.file = "user://light_attack_test_loadout.cfg"
	await _wait(2)

	# ---- the attacks there are, and equipping them
	Wallet.forget()
	Loadout.forget()
	_check("a new player has the everyday attack, and the others cannot be equipped", Loadout.attack() == LightAttack.DEFAULT_ID and not Loadout.equip_attack(&"shuriken") and Loadout.attack() == LightAttack.DEFAULT_ID)
	_check("the shop sells the energy blast, the shuriken and the bubble gun, 500 each", LightAttack.shop_ids() == ([&"energy_blast", &"shuriken", &"bubble_gun"] as Array[StringName])
			and LightAttack.shop_ids().all(func(id: StringName) -> bool: return LightAttack.by_id(id)["price"] == 500))
	_check("no attack shares its id with an outfit", LightAttack.shop_ids().all(func(id: StringName) -> bool: return WardrobeCatalog.outfit_preset(id).is_empty()))
	Wardrobe.wear(&"masked_ninja")
	_check("an outfit does not change the attack", Loadout.attack() == LightAttack.DEFAULT_ID)
	Wardrobe.reset()
	seed(7)
	var everyday: Array[String] = []
	for entry: String in LightAttack.EVERYDAY:
		everyday.append_array([entry] if SpriteLibrary.PROJECTILES.has(entry) else SpriteLibrary.projectiles_in(entry))
	var strays: Array[String] = []
	for i in PICKS:
		var picked := LightAttack.pick_object(LightAttack.equipped())
		if not everyday.has(picked):
			strays.append(picked)
	_check("the everyday attack throws everyday things", strays.is_empty(), str(strays))
	_check("an energy blast costs half the energy of a throw, the other attacks the full cost", is_equal_approx(LightAttack.energy_cost(LightAttack.by_id(&"energy_blast")), Player.THROW_ENERGY_COST * 0.5)
			and is_equal_approx(LightAttack.energy_cost(LightAttack.by_id(&"shuriken")), Player.THROW_ENERGY_COST))
	_check("a blast does half of what a thrown object does", HomingBlast.DAMAGE == Projectile.DAMAGE / 2 and HomingBlast.DAMAGE > 0, str(HomingBlast.DAMAGE))
	_check("the toy gun may be fired again sooner than a throw", LightAttack.by_id(&"bubble_gun")["cooldown_share"] < 1.0)
	for id in LightAttack.shop_ids():
		Wallet.grant(id)

	# ---- the shot that is made follows the torso, also for an outfit put together by hand
	_make_world()
	await _wait(3)
	var shot := await _shoot_with(&"shuriken")
	_check("the shuriken attack throws a shuriken", shot is Projectile and (shot as Projectile).object_name == "shuriken")
	_check("which whirls much faster than other thrown things", shot is Projectile and (shot as Projectile).spin_speed() >= Projectile.SPIN_SPEED * 3.0)
	await _wait(30)
	player.energy.set_level(1.0)
	var level_before := player.energy.level
	var other := await _shoot_with(&"energy_blast")
	_check("the energy blast attack fires an energy blast", other is HomingBlast)
	_check("and the shot took that energy from the bar", is_equal_approx(player.energy.level, level_before - LightAttack.energy_cost(LightAttack.by_id(&"energy_blast"))), "%.3f" % player.energy.level)
	var fist := player.visuals().fist_front(1)
	_check("and the blast leaves the fist", other.global_position.distance_to(fist) < NOZZLE_MARGIN, "%.1f px from it" % other.global_position.distance_to(fist))
	await _wait(30)
	var bubble := await _shoot_with(&"bubble_gun")
	_check("the bubble gun blows a bubble", bubble is Bubble)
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
	var homing := await _shoot_with(&"energy_blast")
	waited = 0
	while is_instance_valid(homing) and waited < WAIT_CAP:
		await process_frame
		waited += 1
	_check("an energy blast curves up and hits an enemy above its path", high.health == high.max_health - HomingBlast.DAMAGE, "%d of %d" % [high.health, high.max_health])
	await _drop_world()

	_make_world()
	await _wait(3)
	var near := _bro(Vector2(player.global_position.x + 260.0, player.global_position.y))
	var blown := await _shoot_with(&"bubble_gun")
	waited = 0
	while is_instance_valid(blown) and waited < WAIT_CAP:
		await process_frame
		waited += 1
	_check("a bubble hurts the enemy it meets like a thrown object does", near.health == near.max_health - Bubble.DAMAGE, "%d of %d" % [near.health, near.max_health])
	await _drop_world()

	# ---- the toy gun is in the hand while throwing, with the bubble gun equipped only
	Wardrobe.reset()
	var plain := Wardrobe.outfit().copy()
	Loadout.equip_attack(&"shuriken")
	var absent := true
	for pose in OutfitComposer.TOY_GUN_POSES:
		absent = absent and OutfitComposer.part_image(plain, pose, &"gun") == null
	var without := OutfitComposer.texture(plain, "action2")
	Loadout.equip_attack(&"bubble_gun")
	var seen := true
	for pose in OutfitComposer.TOY_GUN_POSES:
		seen = seen and OutfitComposer.part_image(plain, pose, &"gun") != null
	_check("with the bubble gun the hero holds a toy gun in both throwing poses, whatever is worn", seen)
	_check("without it there is no gun in the throwing poses", absent)
	_check("and the kept picture of the throw follows", OutfitComposer.texture(plain, "action2") != without)
	Loadout.forget()
	Wallet.forget()
	Wardrobe.reset()
	Wardrobe.forget()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)
