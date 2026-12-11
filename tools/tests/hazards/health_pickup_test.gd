extends SceneTree
## The health pickup: a token-like coin that gives back 20 health points (a fifth of a full bar, an absolute number) to a player who is hurt, is ignored by one with a full bar, and is put in
## every level at 4 or 5 random places that are on a floor and clear of hazards, enemies and the start. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/hazards/health_pickup_test.gd

var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _main() -> void:
	InputSetup.register()
	Wardrobe.file = "user://health_pickup_test.cfg"
	Wardrobe.reset()
	await process_frame
	_the_coin()
	await _using_it()
	await _placing_it()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


func _the_coin() -> void:
	_check("it gives back 20 health points: a fifth of a full bar (an absolute number)", HealthPickup.HEAL == 20 and HealthPickup.HEAL * 5 == Player.MAX_HEALTH)
	_check("it is made of a picture of its own, a coin like the token's", SpriteLibrary.tile("health_pickup") != null and SpriteLibrary.tile("health_pickup") != SpriteLibrary.tile("token"))
	var kind := TileRegistry.kind_for_key("health_pickup")
	_check("the level editor can place one by hand (a registry kind with its picture)", not kind.is_empty() and str(kind.get("behavior", "")) == "health_pickup" and EditorCatalog.get_instance().texture(kind) != null)


func _world() -> Dictionary:
	var world := Node2D.new()
	root.add_child(world)
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = PhysicsLayers.WORLD
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4000.0, 200.0)
	shape.shape = rect
	floor_body.position = Vector2(0.0, 100.0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player := Player.new()
	world.add_child(player)
	return {"world": world, "player": player}


## Picked up by a hurt player (and only then), healed up to the full bar at most.
func _using_it() -> void:
	var made := _world()
	var world: Node2D = made["world"]
	var player: Player = made["player"]
	await process_frame
	await process_frame
	var spot := player.position + Vector2(0.0, -30.0)
	var pickup := HealthPickup.lie_at(world, spot)
	await process_frame
	_check("it is not money: not in the group of the tokens, but in its own", not pickup.is_in_group(Groups.TOKENS) and pickup.is_in_group(Groups.HEALTH_PICKUPS))
	var wallet := Wallet.tokens
	for i in 30:
		await physics_frame
	_check("a player with a full bar walks past it: it stays and is not drawn in", is_instance_valid(pickup) and pickup.position.distance_to(spot) < 20.0 and player.health == player.max_health)
	player.health = 50
	player.health_changed.emit(50, player.max_health)
	var popups := get_nodes_in_group(Groups.SCORE_POPUPS).size()
	var shown := false
	for i in 90:
		await physics_frame
		shown = shown or get_nodes_in_group(Groups.SCORE_POPUPS).size() > popups
	_check("a hurt player gets 20 points back", player.health == 70, str(player.health))
	_check("and the pickup is gone, with a +20 HP floating up (it did not go in the wallet)", not is_instance_valid(pickup) and shown and Wallet.tokens == wallet)
	player.health = 90
	var second := HealthPickup.lie_at(world, player.position + Vector2(0.0, -30.0))
	for i in 90:
		await physics_frame
	_check("it never fills the bar past the top", player.health == player.max_health and not is_instance_valid(second), str(player.health))
	_check("a dead player is not healed", player.heal(20) == 0 or player.health == player.max_health)
	player.die("health")
	_check("(and one that is dead cannot use it)", player.heal(20) == 0 and player.health == 0)
	world.queue_free()
	await process_frame


func _placing_it() -> void:
	var report := []
	for id in LevelData.level_ids():
		Level.pickup_seed = 11
		var level := Level.new()
		level.level_id = id
		root.add_child(level)
		await process_frame
		var pickups := get_nodes_in_group(Groups.HEALTH_PICKUPS)
		var positions := []
		var bad := []
		var blocked := level._tiles_to_keep_clear_of()
		var sections := {}
		for p in pickups:
			var cell := Vector2i(floori(p.position.x / Level.T), floori(p.position.y / Level.T))
			positions.append(p.position)
			sections[cell.x * 5 / level._map[0].length()] = true
			if not level._is_pickup_spot(cell.x, cell.y) or blocked.has(cell):
				bad.append(str(cell))
		var count_ok := pickups.size() >= Level.HEALTH_PICKUPS.x and pickups.size() <= Level.HEALTH_PICKUPS.y
		report.append("%s: %d" % [id, pickups.size()])
		_check("%s: 4 or 5 health pickups, each on a floor and clear of hazards, enemies and the start" % id, count_ok and bad.is_empty(), "%d, bad %s" % [pickups.size(), bad])
		_check("%s: spread along the level (at most one in each fifth of it)" % id, sections.size() == pickups.size(), str(sections.keys()))
		level.queue_free()
		await process_frame
		await process_frame
		Level.pickup_seed = 11
		var again := Level.new()
		again.level_id = id
		root.add_child(again)
		await process_frame
		var same := get_nodes_in_group(Groups.HEALTH_PICKUPS).size() == positions.size()
		for p in get_nodes_in_group(Groups.HEALTH_PICKUPS):
			same = same and positions.has(p.position)
		_check("%s: the same seed puts them at the same places" % id, same)
		again.queue_free()
		await process_frame
		await process_frame
	Level.pickup_seed = -1
	_check("(the levels checked: %s)" % ", ".join(report), true)
