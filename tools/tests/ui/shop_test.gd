extends SceneTree
## Tokens and the shop: the Wallet (add, spend, buy once, keep in a file), the Tokens (a defeated AI Bro drops them, they fall to the ground and are picked up by touching, a token tile in
## a level makes one, the HUD counts them), the shop (its categories, a card for every outfit, bought ones dimmed with a green tick, buying asks first) and the wardrobe (only what has been
## bought is offered: the outfit arrows, the single pieces, the random outfit, a saved outfit that was not bought). Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/ui/shop_test.gd

# TEST_FILE: where the wallet is kept in this test (never the player's own file).
const TEST_FILE := "user://shop_test_wallet.cfg"

# WAIT_CAP: the most frames to wait for something to happen before the check fails. SHUFFLES: how many random outfits are made.
const WAIT_CAP := 400
const SHUFFLES := 60
# SPARE: tokens the shopper has beyond the price of the tropical outfit.
const SPARE := 30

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


## A world with a wide floor at y = 0 and the hero standing on it.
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


func _drop_world() -> void:
	world.queue_free()
	await _wait(3)


func _main() -> void:
	InputSetup.register()
	Wardrobe.file = "user://shop_test_outfit.cfg"
	Wardrobe.forget()
	Wallet.forget()
	await _wait(2)
	_wallet()
	_locks()
	await _tokens()
	await _level_token()
	await _shop()
	_title_menu()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


func _wallet() -> void:
	Wallet.forget()
	_check("a new wallet is empty", Wallet.tokens == 0 and Wallet.owned.is_empty())
	Wallet.add(120)
	Wallet.add(0)
	Wallet.add(-5)
	_check("tokens are added (nothing for zero or a negative number)", Wallet.tokens == 120, str(Wallet.tokens))
	_check("a price is affordable when the wallet holds that much", Wallet.can_afford(120) and not Wallet.can_afford(121))
	_check("an outfit that costs more than the wallet holds is not bought", not Wallet.buy(&"martial_arts", 250) and Wallet.tokens == 120 and not Wallet.owns(&"martial_arts"))
	_check("one that can be paid for is bought, and the tokens are spent", Wallet.buy(&"painter", 100) and Wallet.tokens == 20 and Wallet.owns(&"painter"))
	Wallet.add(500)
	_check("an outfit is bought once only", not Wallet.buy(&"painter", 100) and Wallet.tokens == 520)
	var version := Wallet.version
	Wallet.add(1)
	_check("every change raises the version (what shows the tokens looks again)", Wallet.version > version)
	Wallet.file = TEST_FILE
	Wallet.save()
	Wallet.tokens = 0
	Wallet.owned = []
	Wallet._loaded = false
	var painter_kept := Wallet.owns(&"painter")             # (asking reads the file)
	_check("the wallet is kept in a file and read again", Wallet.tokens == 521 and painter_kept and Wallet.owned.size() == 1, "%d tokens, %s" % [Wallet.tokens, Wallet.owned])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	Wallet.file = Wallet.DEFAULT_FILE
	Wallet.forget()
	var prices := WardrobeCatalog.shop_outfits().map(func(o: Dictionary) -> StringName: return o["id"])
	_check("the shop sells the martial gi, painter, rocker, tropical and ninja outfits, not the original", prices == [&"martial_arts", &"painter", &"rocker", &"tropical", &"masked_ninja"], str(prices))
	_check("every outfit has a price and the original is free", WardrobeCatalog.shop_outfits().all(func(o: Dictionary) -> bool: return WardrobeCatalog.price(o["id"]) > 0) and WardrobeCatalog.price(&"original") == 0)


func _locks() -> void:
	Wallet.forget()
	Wardrobe.forget()
	_check("an outfit that has not been bought is not available, the original always is", not WardrobeCatalog.outfit_available(&"rocker", Wallet.owns) and WardrobeCatalog.outfit_available(&"original", Wallet.owns))
	_check("a piece that only comes with an outfit is locked until it is bought", not WardrobeCatalog.style_unlocked(&"torso", &"smock", Wallet.owns) and not WardrobeCatalog.style_unlocked(&"hair", &"mohawk", Wallet.owns))
	_check("the original pieces, the empty style and the pieces of no outfit are free", WardrobeCatalog.style_unlocked(&"torso", &"t_shirt", Wallet.owns) and WardrobeCatalog.style_unlocked(&"hair", WardrobeCatalog.NO_PART, Wallet.owns)
			and WardrobeCatalog.style_unlocked(&"hair", &"crop", Wallet.owns) and WardrobeCatalog.style_unlocked(&"torso", &"tank", Wallet.owns))
	Wardrobe.step_preset(1)
	_check("the outfit arrows stay on the original look while nothing is bought", Wardrobe.outfit().preset_id() == &"original", str(Wardrobe.outfit().preset_id()))
	Wallet.grant(&"rocker")
	Wardrobe.step_preset(1)
	_check("a bought outfit is the next one, the ones in between that were not bought are skipped", Wardrobe.outfit().preset_id() == &"rocker", str(Wardrobe.outfit().preset_id()))
	Wardrobe.step_preset(-1)
	_check("and the arrow back goes round to the original", Wardrobe.outfit().preset_id() == &"original", str(Wardrobe.outfit().preset_id()))
	_check("a piece of a bought outfit is free to pick", WardrobeCatalog.style_unlocked(&"hair", &"mohawk", Wallet.owns) and not WardrobeCatalog.style_unlocked(&"hair", &"beret", Wallet.owns))
	var seen_locked := false
	for i in WardrobeCatalog.styles(&"torso").size() + 1:
		Wardrobe.step_style(&"torso", 1)
		seen_locked = seen_locked or not WardrobeCatalog.style_unlocked(&"torso", Wardrobe.outfit().style(&"torso"), Wallet.owns)
	_check("stepping through the torsos never lands on one that was not bought", not seen_locked)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var shuffled_locked := false
	for i in SHUFFLES:
		Wardrobe.shuffle(rng)
		for slot in WardrobeCatalog.SLOTS:
			shuffled_locked = shuffled_locked or not WardrobeCatalog.style_unlocked(slot, Wardrobe.outfit().style(slot), Wallet.owns)
	_check("a random outfit is made of pieces that may be worn", not shuffled_locked)
	# an outfit saved before it was bought is not worn
	Wardrobe.file = "user://shop_test_outfit.cfg"
	Wardrobe.wear(&"masked_ninja")
	Wardrobe.save()
	Wardrobe._loaded = false
	Wardrobe._outfit = null
	_check("a saved outfit that has not been bought is not worn when the game starts", Wardrobe.outfit().style(&"torso") == &"t_shirt" and Wardrobe.outfit().style(&"hair") == &"quiff", str(Wardrobe.outfit().style(&"torso")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://shop_test_outfit.cfg"))
	Wardrobe.forget()
	Wallet.forget()


func _tokens() -> void:
	Wallet.forget()
	_make_world()
	await _wait(3)
	var token_at := player.global_position + Vector2(400.0, -200.0)
	Token.drop(world, token_at, Token.PER_BRO)
	_check("a drop makes the Tokens of a defeated Bro", get_nodes_in_group(Groups.TOKENS).size() == Token.PER_BRO, str(get_nodes_in_group(Groups.TOKENS).size()))
	var waited := 0
	var resting := false
	while not resting and waited < WAIT_CAP:
		await process_frame
		waited += 1
		resting = get_nodes_in_group(Groups.TOKENS).all(func(t: Token) -> bool: return not t._falling)
	var heights: Array[float] = []
	for t: Token in get_nodes_in_group(Groups.TOKENS):
		heights.append(t.global_position.y)
	_check("they fall and come to rest just above the ground", resting and heights.all(func(y: float) -> bool: return y < 0.0 and y > -Token.REST_ABOVE * 3.0), str(heights))
	_check("and nothing is picked up while the player is far away", Wallet.tokens == 0)
	var nearest: Token = get_nodes_in_group(Groups.TOKENS)[0]
	player.global_position = Vector2(nearest.global_position.x, 0.0)
	waited = 0
	while Wallet.tokens == 0 and waited < WAIT_CAP:
		await process_frame
		waited += 1
	_check("the player picks one up by touching it: it goes into the wallet", Wallet.tokens >= Token.VALUE and get_nodes_in_group(Groups.TOKENS).size() < Token.PER_BRO, "%d tokens" % Wallet.tokens)
	waited = 0
	while not get_nodes_in_group(Groups.TOKENS).is_empty() and waited < WAIT_CAP * 3:
		var next: Token = get_nodes_in_group(Groups.TOKENS)[0]              # (the player walks to each token that lies further off than the pull reaches)
		player.global_position = Vector2(next.global_position.x, 0.0)
		await process_frame
		waited += 1
	_check("every token is picked up, one after the other", Wallet.tokens == Token.PER_BRO and get_nodes_in_group(Groups.TOKENS).is_empty(), "%d tokens" % Wallet.tokens)
	_check("a Bro that is defeated drops them: an AI Bro's death makes PER_BRO tokens", await _bro_drop())
	await _drop_world()
	Wallet.forget()


## Defeat an AI Bro in the world and say whether it dropped Token.PER_BRO tokens.
func _bro_drop() -> bool:
	for token in get_nodes_in_group(Groups.TOKENS):
		token.queue_free()
	player.global_position = Vector2(-2500.0, 0.0)
	var bro := AIBro.new()
	bro.position = Vector2(0.0, 0.0)
	world.add_child(bro)
	await _wait(3)
	bro.take_hit(bro.max_health)
	await _wait(3)
	return get_nodes_in_group(Groups.TOKENS).size() == Token.PER_BRO


func _level_token() -> void:
	var kind := TileRegistry.kind_for_key("token")
	_check("a token is a tile kind of the registry, with a picture, so the level editor offers it", not kind.is_empty() and kind["behavior"] == "token" and SpriteLibrary.tile("token") != null)
	var lv := LevelFile.new_level(30, 14)
	var tiles: Array = lv["tiles"]
	var row10: String = tiles[10]
	tiles[10] = row10.substr(0, 8) + str(kind["char"]) + row10.substr(9)
	lv["meta"] = {"id": "token_level", "title": "TOKENS", "next": ""}
	var path := ProjectSettings.globalize_path("user://token_level.sablevel.json")
	LevelFile.save_file(path, lv)
	OS.set_environment("LEVEL_FILE", path)
	var main: Node = load(AssetPaths.MAIN_SCENE).instantiate()
	root.add_child(main)
	await _wait(10)
	var found: Array[Token] = []
	for n in main.find_children("*", "Token", true, false):
		found.append(n)
	_check("a token tile makes a Token in the level, in the middle of its tile", found.size() == 1 and found[0]._home.is_equal_approx(Vector2(8.5 * Level.T, 10.5 * Level.T)), str(found.size()))
	var hud: Hud = null
	for n in main.get_children():
		if n is Hud:
			hud = n
	Wallet.add(7)
	await _wait(3)
	_check("the HUD counts the player's tokens", hud != null and hud._tokens_label.text == str(Wallet.tokens), str(hud._tokens_label.text) if hud != null else "no HUD")
	main.queue_free()
	await _wait(5)
	OS.set_environment("LEVEL_FILE", "")
	LevelData.file_data = {}
	DirAccess.remove_absolute(path)
	Wallet.forget()


func _shop() -> void:
	Wallet.forget()
	# enough for the tropical outfit and the cheaper rocker one, not for the dearer two (taken from the catalog, so that prices can be changed)
	var money := WardrobeCatalog.price(&"tropical") + SPARE
	var left := money - WardrobeCatalog.price(&"rocker")
	Wallet.add(money)
	Wallet.grant(&"painter")
	var shop := ShopPanel.open(root)
	await _wait(3)
	var buttons := shop.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text in ["GADGETS", "VEHICLES", "WARDROBE"])
	_check("the shop has the categories gadgets, vehicles and wardrobe", buttons.size() == 3, str(buttons.size()))
	_check("the number of tokens the player has is shown at the top right", shop._count.text == str(money) and shop._count.get_global_rect().position.x > 800.0, "%s at %s" % [shop._count.text, shop._count.get_global_rect().position])
	var buys := shop.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "BUY")
	_check("the wardrobe sells a card for every outfit that is not bought: a BUY button each", buys.size() == WardrobeCatalog.shop_outfits().size() - 1, str(buys.size()))
	var ticks := shop.find_children("*", "GreenTick", true, false)
	_check("the one that was bought has a green tick and no BUY button", ticks.size() == 1)
	var dimmed := ticks[0].get_parent() as TextureRect
	_check("and its picture is dimmed", dimmed != null and dimmed.self_modulate.a < 1.0)
	var affordable := buys.filter(func(b: Button) -> bool: return not b.disabled)
	_check("an outfit that costs more than the player has cannot be bought (its button is off)", affordable.size() == 2 and buys.size() == 4, "%d of %d" % [affordable.size(), buys.size()])
	_ask(shop, &"rocker")
	await _wait(3)
	_check("buying asks first, and nothing is spent yet", shop._question != null and Wallet.tokens == money and not Wallet.owns(&"rocker"))
	shop._question.cancel()
	await _wait(3)
	_check("cancelling spends nothing", Wallet.tokens == money and not Wallet.owns(&"rocker") and shop._question == null)
	_ask(shop, &"rocker")
	await _wait(3)
	shop._question.confirm()
	await _wait(5)
	_check("saying yes buys it: the tokens are taken and the count is updated", Wallet.owns(&"rocker") and Wallet.tokens == left and shop._count.text == str(left), "%d tokens, shows %s" % [Wallet.tokens, shop._count.text])
	_check("and its card is now dimmed with a tick, next to the painter's", shop.find_children("*", "GreenTick", true, false).size() == 2)
	Wallet.add(500)
	shop._show_category(&"gadgets")
	await _wait(2)
	var names := func() -> Array: return shop.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	var labels: Array = names.call()
	_check("the gadgets open on the light attacks: energy blast, shuriken, bubble gun", ["ENERGY BLAST", "SHURIKEN", "BUBBLE GUN"].all(func(s: String) -> bool: return labels.has(s)) and not labels.has("ENERGY WAVE"))
	_check("with a tab for each kind of attack and how many it sells", (shop._tab_buttons[AttackShelf.LIGHT] as Button).text == "LIGHT 3" and (shop._tab_buttons[AttackShelf.HEAVY] as Button).text == "HEAVY 1")
	var before := Wallet.tokens
	shop._ask_to_buy(&"shuriken", "SHURIKEN", LightAttack.PRICE)
	await _wait(3)
	shop._question.confirm()
	await _wait(5)
	_check("an attack is bought for its price and can then be equipped", Wallet.tokens == before - LightAttack.PRICE and Loadout.usable(&"shuriken") and not Loadout.usable(&"bubble_gun"))
	shop._filter.pressed.emit()
	await _wait(2)
	labels = names.call()
	_check("what is owned can be hidden", not labels.has("SHURIKEN") and labels.has("BUBBLE GUN"))
	shop.show_kind(AttackShelf.HEAVY)
	await _wait(2)
	labels = names.call()
	_check("the heavy tab sells the energy wave", labels.has("ENERGY WAVE") and not labels.has("BUBBLE GUN"))
	shop._show_category(&"vehicles")
	await _wait(2)
	_check("vehicles sell nothing yet and say so", shop.find_children("*", "GreenTick", true, false).is_empty() and shop.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("COMING SOON")))
	var window: PanelContainer = shop.find_children("*", "PanelContainer", true, false)[0]
	var widths: Array[float] = []
	for entry: Dictionary in ShopPanel.CATEGORIES:
		shop._show_category(entry["id"])
		await _wait(3)
		widths.append(window.size.x)
	_check("the window has the same width in every category", widths.all(func(w: float) -> bool: return is_equal_approx(w, widths[0])) and is_equal_approx(widths[0], ShopPanel.PANEL_WIDTH), str(widths))
	_check("and says nothing about where tokens come from", not shop.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("DROPPED")))
	shop.close()
	await _wait(3)
	Wallet.forget()


func _ask(shop: ShopPanel, id: StringName) -> void:
	shop._ask_to_buy(id, str(WardrobeCatalog.outfit_preset(id)["label"]), WardrobeCatalog.price(id))


func _title_menu() -> void:
	var ids := TitleMenu.ENTRIES.map(func(e: Dictionary) -> StringName: return e["id"])
	_check("the main menu has the shop and the wardrobe, and no gadgets or vehicles of its own", ids.has(&"shop") and ids.has(&"wardrobe") and not ids.has(&"gadgets") and not ids.has(&"vehicles"), str(ids))
