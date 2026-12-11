extends SceneTree
## Lives: the game starts with 4 (the one being played and 3 to come), every death takes one, 1000 coins picked up in all give one more (with the hero's icon and a "+1" floating up above the
## player's head), the HUD shows them as the hero's pixelated head and a number, and with none left it is game over. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/player/lives_test.gd

var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _main() -> void:
	InputSetup.register()
	Wardrobe.file = "user://lives_test.cfg"
	Wardrobe.reset()
	await process_frame               # (the root is ready: popups can be put in it)
	_counting()
	_coins()
	await _icon_and_hud()
	await _game_over()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


func _counting() -> void:
	GameStats.reset()
	_check("a game starts with 4 lives (1 being played and 3 to come)", GameStats.lives == 4 and GameStats.START_LIVES == 4)
	_check("each death takes one and says whether one is left", GameStats.lose_life() and GameStats.lose_life() and GameStats.lose_life() and GameStats.lives == 1)
	_check("the last one lost is the end of the game", not GameStats.lose_life() and GameStats.lives == 0)
	_check("and the count never goes below none", not GameStats.lose_life() and GameStats.lives == 0)
	GameStats.reset()
	_check("a new game starts again with 4", GameStats.lives == 4)
	GameStats.lives = GameStats.MAX_LIVES
	_check("there is a most (a life is not given beyond it)", not GameStats.add_life() and GameStats.lives == GameStats.MAX_LIVES)
	GameStats.reset()


func _coins() -> void:
	Wallet.forget()
	GameStats.reset()
	GameStats.coin_collected(999)
	_check("999 coins picked up give no life", GameStats.lives == 4 and Wallet.collected == 999 and Wallet.tokens == 999)
	GameStats.coin_collected(1)
	_check("the thousandth gives one more", GameStats.lives == 5 and Wallet.collected == 1000)
	Wallet.tokens = 0                                            # (spending them does not take the life back, nor count again)
	GameStats.coin_collected(999)
	_check("the next thousand is counted from what was picked up, not from what is in the wallet", GameStats.lives == 5 and Wallet.collected == 1999)
	GameStats.coin_collected(1)
	_check("and gives the next life", GameStats.lives == 6)
	GameStats.coin_collected(2500)
	_check("2500 at once give two", GameStats.lives == 8 and Wallet.collected == 4500, str(GameStats.lives))
	var popups_before := get_nodes_in_group(Groups.SCORE_POPUPS).size()
	var at := Vector2(100.0, 200.0)
	GameStats.coin_collected(500, at)
	_check("a life won shows the hero's icon with a +1 floating up from where it is told", get_nodes_in_group(Groups.SCORE_POPUPS).size() == popups_before + 1 and GameStats.lives == 9, "%d lives" % GameStats.lives)
	Wallet.forget()
	GameStats.reset()


func _icon_and_hud() -> void:
	var icon := LifeIcon.texture()
	_check("the life icon is the whole hero as a tiny picture: LifeIcon.HEIGHT tall and narrower than tall", icon != null and icon.get_height() == LifeIcon.HEIGHT and icon.get_width() < icon.get_height(), "%dx%d" % [icon.get_width(), icon.get_height()])
	var pixels := icon.get_image()
	var opaque := 0
	var top_rows := 0
	var bottom_rows := 0
	for y in pixels.get_height():
		for x in pixels.get_width():
			if pixels.get_pixel(x, y).a > 0.5:
				opaque += 1
				top_rows += 1 if y < pixels.get_height() / 4 else 0
				bottom_rows += 1 if y >= pixels.get_height() * 3 / 4 else 0
	_check("and it shows a figure from head to feet (pixels in the top and bottom quarters)", opaque > icon.get_width() * icon.get_height() / 3 and top_rows > 0 and bottom_rows > 0, "%d pixels" % opaque)
	_check("it is made once, from the default outfit (not what is worn), so it is the same picture every time", LifeIcon.texture() == icon)
	var hud := Hud.add_to(root, "1-1")
	await process_frame
	var label: Label
	var rect: TextureRect
	for n in hud.find_children("*", "", true, false):
		if n.name == "LivesIcon":
			rect = n
	for n in hud.find_children("*", "Label", true, false):
		if (n as Label).text.begins_with("x "):
			label = n
	_check("the HUD shows the lives next to the score: the icon, drawn with the nearest-pixel filter (a pixel picture), and the number", rect != null and label != null and label.text == "x 4"
			and rect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, label.text if label != null else "no label")
	GameStats.lose_life()
	await process_frame
	await process_frame
	_check("it follows the count", label.text == "x 3")
	var score_label: Label
	for n in hud.find_children("*", "Label", true, false):
		if (n as Label).text == "000000":
			score_label = n
	_check("and is on the same row as the score, to the right of it", score_label != null and absf(label.global_position.y - score_label.global_position.y) < 24.0 and label.global_position.x > score_label.global_position.x)
	hud.queue_free()
	GameStats.reset()
	await process_frame


## With the last life gone the player's death is the end of the game: "GAME OVER" and then the title screen (the next game starts with 4 lives and no score).
func _game_over() -> void:
	TestArena.use()
	GameStats.reset()
	GameStats.lives = 1
	var main: Node = load(AssetPaths.MAIN_SCENE).instantiate()
	root.add_child(main)
	await process_frame
	var player: Player
	for n in main.get_children():
		if n is Player:
			player = n
	player.die("health")
	_check("the death of the last life leaves none", GameStats.lives == 0)
	var banner := false
	for i in int((Player.DEATH_DELAY + 0.5) * 60.0):
		await process_frame
		for layer in main.find_children("*", "Label", true, false):
			banner = banner or (layer as Label).text == "GAME OVER"
	_check("and shows GAME OVER once the player has lain there (no respawn)", banner and player.is_dead())
	main.queue_free()
	await process_frame
	GameStats.reset()
