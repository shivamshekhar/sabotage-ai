extends SceneTree
## The player's EMP gun (the heavy attack on foot): it keeps firing for as long as the button is held, and uses the energy bar up very fast (1 s for a full bar); it drains
## 80 health a second, a little at a time, from the first enemy it touches, reaches 560 px, shows the gun in the hand and draws a held bolt of electricity; it stops when the button is let go or the energy runs
## out, hurts nothing out of reach, and does not fire in the mech (where the heavy attack is the missile). Played in the test arena (tools/tests/lib/test_arena.gd). Exits non-zero on
## failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/player/emp_test.gd

# DRY_WAIT_CAP: the most frames to wait for the bar to run dry. DRY_FRAMES: how long the check then watches (frames); the bar refills 10% a second, which is less than the gun needs to fire.
const DRY_WAIT_CAP := 300
const DRY_FRAMES := 20

# DRAIN_FRAMES: frames of firing over which the drain is measured (a third of a second).
const DRAIN_FRAMES := 20

# CHARGING_FRAMES: frames into the charge when the checks look at it (a little under half of it). CHARGE_DONE_FRAMES: the frames to wait after that so the charge is done and the attack has been firing a little.
const CHARGING_FRAMES := 8
const CHARGE_DONE_FRAMES := 40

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


## A Bro that stays where it is and has a lot of health, so the damage can be read off it.
func _target(main: Node, x: float) -> AIBro:
	var bro := AIBro.new()
	bro.configure({"sight_range": 1.0, "lose_range": 1.0, "sight_height": 1.0, "patrol_radius": 1.0}, "DUMMY")
	bro.base_health = 1000
	bro.position = Vector2(x, TestArena.FLOOR_Y)
	main.add_child(bro)
	return bro


func _arcs(main: Node) -> int:
	var count := 0
	for n in main.get_children():
		if n is ElectricArc:
			count += 1
	return count


func _waves(main: Node) -> int:
	var count := 0
	for n in main.get_children():
		if n is EnergyBeam:
			count += 1
	return count


## How many glows of `kind` are on screen now (the ball gathered between the hands, the fist's lightning).
func _glows(main: Node, kind: ChargeEffect.Kind) -> int:
	var count := 0
	for n in main.get_children():
		if n is ChargeEffect and (n as ChargeEffect).kind == kind and (n as ChargeEffect).is_held():
			count += 1
	return count


func _main() -> void:
	InputSetup.register()
	Wallet.forget()
	Loadout.forget()
	await _wait(2)
	TestArena.use()
	var main: Node = load(AssetPaths.MAIN_SCENE).instantiate()
	root.add_child(main)
	await _wait(5)
	LevelData.selected_id = ""
	var player: Player = null
	for p in get_nodes_in_group(Groups.PLAYER):
		player = p
	player.global_position = Vector2(TestArena.FLAT_X, TestArena.FLOOR_Y)
	player._facing = 1
	await _wait(30)

	_check("the numbers: 80 damage a second, a full bar lasts 1 s", is_equal_approx(EmpGun.DAMAGE_PER_SECOND, 80.0) and is_equal_approx(EmpGun.TIME, 1.0))
	_check("the gun is put away to begin with", not player.visuals().gun_shown())
	player.energy.fill()

	var near := _target(main, player.global_position.x + 400.0)
	await _wait(10)
	var health := near.health
	var energy := player.energy.level
	Input.action_press(InputActions.ATTACK_HEAVY)
	await _wait(CHARGING_FRAMES)
	_check("the lightning first charges: it crackles at the gun, nothing is fired and no energy is used", _glows(main, ChargeEffect.Kind.BLADE) == 1 and _arcs(main) == 0 and near.health == health and is_equal_approx(player.energy.level, energy))
	await _hit_again(near, health, CHARGE_DONE_FRAMES)
	var first := health - near.health
	_check("then it starts to lose health, a little at a time", first > 0 and first <= CHARGE_DONE_FRAMES * 2, "%d -> %d" % [health, near.health])
	_check("a bolt of electricity is drawn, and it is one bolt", _arcs(main) == 1, str(_arcs(main)))
	_check("the gun is in the hand", player.visuals().gun_shown())
	var muzzle := player.visuals().gun_muzzle()
	_check("its muzzle is in front of the player, at about chest height", muzzle.x > player.global_position.x + 40.0 and muzzle.y < player.global_position.y - 40.0 and muzzle.y > player.global_position.y - 130.0, str(muzzle - player.global_position))
	var before := near.health
	for i in DRAIN_FRAMES:
		await physics_frame
	var drained := before - near.health
	_check("and goes on losing it gradually while the button is held", absi(drained - roundi(EmpGun.DAMAGE_PER_SECOND * DRAIN_FRAMES / 60.0)) <= 2, "%d in %d frames" % [drained, DRAIN_FRAMES])
	_check("it is still one bolt (not a new one for each hit)", _arcs(main) == 1, str(_arcs(main)))
	_check("it uses the energy fast: 1 / 1.0 of the bar a second", player.energy.level < energy - 0.3, "%.2f -> %.2f" % [energy, player.energy.level])

	# it runs dry: the bar is used up in 1 s and the firing stops (until it has refilled a little)
	var waited := 0
	while not player.energy.is_dry() and waited < DRY_WAIT_CAP:         # (as long as the bar takes to run dry, not a fixed number of frames)
		await process_frame
		waited += 1
	await process_frame
	_check("it stops when the energy is used up", not player._emp_firing and player.energy.is_dry())
	var in_all := health - near.health
	_check("a full bar drains about 80 health in all", absi(in_all - roundi(EmpGun.DAMAGE_PER_SECOND * EmpGun.TIME)) <= 4, str(in_all))
	var after_dry := near.health
	await _wait(DRY_FRAMES)
	_check("and the enemy takes no more damage while it is dry", near.health == after_dry)
	Input.action_release(InputActions.ATTACK_HEAVY)
	await _wait(int((ElectricArc.FADE_TIME + ElectricArc.TAIL) * 60.0) + 20)
	_check("letting go ends the bolt", _arcs(main) == 0, str(_arcs(main)))
	await _wait(int(EmpGun.POSE_TIME * 60.0) + 10)
	_check("the gun is put away", not player.visuals().gun_shown())

	# out of reach
	player.energy.fill()
	var far := _target(main, player.global_position.x + EmpGun.RANGE + 200.0)
	near.global_position.x = player.global_position.x - 400.0
	await _wait(10)
	var far_health := far.health
	Input.action_press(InputActions.ATTACK_HEAVY)
	await _wait(40)
	Input.action_release(InputActions.ATTACK_HEAVY)
	_check("an enemy beyond its reach is not hurt", far.health == far_health)
	await _wait(int((ElectricArc.FADE_TIME + ElectricArc.TAIL) * 60.0) + 20)

	# the energy wave, bought and equipped (no gun): a ball of energy forms between the hands, whatever is worn
	Wardrobe.change(&"torso", &"martial_gi")
	_check("an outfit alone does not give the wave", not HeavyAttack.is_wave(HeavyAttack.current()) and not Loadout.equip_heavy(&"energy_wave"))
	Wardrobe.reset()
	Wallet.grant(&"energy_wave")
	Loadout.equip_heavy(&"energy_wave")
	player.energy.fill()
	var wave_target := _target(main, player.global_position.x + 400.0)
	await _wait(10)
	var wave_health := wave_target.health
	Input.action_press(InputActions.ATTACK_HEAVY)
	await _wait(CHARGING_FRAMES)
	_check("the energy wave first charges: a glowing ball forms, nothing is fired yet and no energy is used", _glows(main, ChargeEffect.Kind.BALL) == 1 and _waves(main) == 0 and wave_target.health == wave_health and is_equal_approx(player.energy.level, 1.0),
			"%d glows, %d waves, energy %.2f" % [_glows(main, ChargeEffect.Kind.BALL), _waves(main), player.energy.level])
	_check("and the arm is out while it charges, with no gun", player.visuals().gun_shown() and player._emp_firing)
	await _wait(CHARGE_DONE_FRAMES)
	_check("then the attack is an energy wave, one of them and no lightning", _waves(main) == 1 and _arcs(main) == 0, "%d waves, %d bolts" % [_waves(main), _arcs(main)])
	var wave_taken := wave_health - wave_target.health          # (one hit, or two if the check was a little late: what matters is that each hit is the bolt's 40)
	_check("the wave drains health just the same, not all at once", wave_taken > 0 and wave_taken < roundi(EmpGun.DAMAGE_PER_SECOND), "%d -> %d" % [wave_health, wave_target.health])
	_check("the ball stays in the hands while it fires", _glows(main, ChargeEffect.Kind.BALL) == 1)
	Input.action_release(InputActions.ATTACK_HEAVY)
	await _wait(int((EnergyBeam.FADE_TIME + EnergyBeam.TAIL) * 60.0) + 20)
	_check("letting go ends the wave and the glow", _waves(main) == 0 and _glows(main, ChargeEffect.Kind.BALL) == 0, "%d waves, %d glows" % [_waves(main), _glows(main, ChargeEffect.Kind.BALL)])
	# letting go before the charge is full fires nothing and costs nothing
	player.energy.fill()
	var energy_before := player.energy.level
	Input.action_press(InputActions.ATTACK_HEAVY)
	await _wait(CHARGING_FRAMES)
	Input.action_release(InputActions.ATTACK_HEAVY)
	await _wait(int(ChargeEffect.FADE_TIME * 60.0) + 15)
	_check("letting go before the charge is full fires nothing and costs nothing", _waves(main) == 0 and is_equal_approx(player.energy.level, energy_before) and _glows(main, ChargeEffect.Kind.BALL) == 0)

	# in the shinobi vest the fist glows and crackles (a lightning blade), then the same bolt flies, with no gun in the hand
	Loadout.forget()
	Wardrobe.change(&"torso", &"shinobi_vest")
	player.energy.fill()
	wave_target.queue_free()                    # (two enemies on the same spot: the stream would hit either)
	var blade_target := _target(main, player.global_position.x + 400.0)
	await _wait(10)
	var blade_health := blade_target.health
	Input.action_press(InputActions.ATTACK_HEAVY)
	await _wait(CHARGING_FRAMES)
	_check("the ninja's fist glows while it charges, and nothing is fired yet", _glows(main, ChargeEffect.Kind.BLADE) == 1 and _arcs(main) == 0 and blade_target.health == blade_health)
	_check("and the EMP gun is not in the hand (the picture of the pose has no gun)", OutfitComposer.part_image(Wardrobe.outfit(), "shoot", &"gun") == null)
	await _wait(CHARGE_DONE_FRAMES)
	await _hit_again(blade_target, blade_health, CHARGE_DONE_FRAMES)       # (the first hit lands as soon as the bolt rests on it: as long as that takes)
	var blade_taken := blade_health - blade_target.health
	_check("then the same bolt of lightning is fired, and drains health", _arcs(main) == 1 and blade_taken > 0 and blade_taken < roundi(EmpGun.DAMAGE_PER_SECOND), "%d bolts, %d -> %d" % [_arcs(main), blade_health, blade_target.health])
	Input.action_release(InputActions.ATTACK_HEAVY)
	await _wait(int((ElectricArc.FADE_TIME + ElectricArc.TAIL) * 60.0) + 20)
	_check("letting go ends the bolt and the glow", _arcs(main) == 0 and _glows(main, ChargeEffect.Kind.BLADE) == 0)
	Wardrobe.reset()
	await _wait(int(EmpGun.POSE_TIME * 60.0) + 10)

	# in the mech the heavy attack is the missile: no EMP fire, the player's own energy is untouched
	player.energy.fill()
	player.board_mech()
	await _wait(30)
	Input.action_press(InputActions.ATTACK_HEAVY)
	await _wait(30)
	Input.action_release(InputActions.ATTACK_HEAVY)
	_check("in the mech the EMP gun does not fire (the player's own energy is untouched)", is_equal_approx(player.energy.level, 1.0) and not player.visuals().gun_shown() and _arcs(main) == 0)

	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


## Wait up to `frames` for the enemy's health to drop below `from_health`: true if it did.
func _hit_again(enemy: AIBro, from_health: int, frames: int) -> bool:
	var waited := 0
	while enemy.health >= from_health and waited < frames:
		await process_frame
		waited += 1
	return enemy.health < from_health
