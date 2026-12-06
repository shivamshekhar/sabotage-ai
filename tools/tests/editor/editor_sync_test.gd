extends SceneTree
## The level editor stays up to date with the game: everything the game can place is in the editor's palette and inspectors. Every tile kind has a
## picture, every kind shows in the palette, every minigame and every level-file "meta" key the game knows is in the catalog, and no tile picture is
## left out of the tile registry (tools/checks/sync_editor.py adds the missing ones). Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/editor/editor_sync_test.gd

# NEW_KIND: the key of the kind the --add-kind check adds (to a copy of the registry).
const NEW_KIND := "test_hazard"

var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _main() -> void:
	var catalog := EditorCatalog.get_instance()

	# every tile kind of the registry has a picture the editor can draw
	var no_picture := []
	for kind in TileRegistry.kinds():
		var sprite: Dictionary = kind.get("sprite", {})
		if sprite.has("tile") and SpriteLibrary.tile(str(sprite["tile"])) == null:
			no_picture.append(str(kind["key"]))
	_check("every tile kind in the registry has a picture", no_picture.is_empty(), str(no_picture))

	# every kind that is not drawn with the solids is drawn in the editor by its picture (EditorCanvas._draw_registry_kind): one without would show as a magenta placeholder, which is
	# how a thing that is in the level but cannot be seen in the editor (the power-up box once was) is caught
	var placeholders := []
	var drawn := 0
	for item in catalog.palette_items():
		var behavior := str(item.get("behavior", ""))
		if behavior == "" or behavior in EditorCanvas.DRAWN_WITH_SOLIDS or not item.has("key") or TileRegistry.kind_for_key(str(item["key"])).is_empty():
			continue
		drawn += 1
		if catalog.texture(item) == null:
			placeholders.append(str(item["key"]))
	_check("every kind of the registry has a picture the editor draws (no placeholder squares)", placeholders.is_empty() and drawn > 0, "%d kinds checked %s" % [drawn, placeholders])

	# every kind is offered by the palette (unless the registry marks it hidden)
	var offered := {}
	for item in catalog.palette_items():
		offered[str(item.get("key", ""))] = true
	var not_offered := []
	for kind in TileRegistry.kinds():
		if not bool(kind.get("hidden", false)) and not offered.has(str(kind["key"])):
			not_offered.append(str(kind["key"]))
	_check("every tile kind of the registry is in the editor's palette", not_offered.is_empty(), str(not_offered))

	# every minigame the game can pick is in the catalog
	var catalog_games := {}
	for m in catalog.minigame_kinds:
		catalog_games[str(m["kind"])] = true
	var missing_games := []
	for game in HackPopup.GAME_NAMES:
		if not catalog_games.has(game):
			missing_games.append(game)
	_check("every minigame is in the editor's catalog", missing_games.is_empty(), str(missing_games))

	# every level-file meta key the game reads can be edited
	var catalog_meta := {}
	for m in catalog.meta_props:
		catalog_meta[str(m["key"])] = true
	var missing_meta := []
	for key in LevelFile.META_KEYS:
		if not catalog_meta.has(key):
			missing_meta.append(key)
	_check("every level meta key the game reads is in the editor's inspector", missing_meta.is_empty(), str(missing_meta))

	# no tile picture is left out of the registry (needs Python; skipped without it)
	var output := []
	var code := OS.execute("python", [ProjectSettings.globalize_path("res://tools/checks/sync_editor.py"), "--check"], output)
	if code == -1:
		print("SKIP  no tile picture is left out of the registry  (python not found)")
	else:
		_check("no tile picture is left out of the tile registry (run python tools/checks/sync_editor.py to add them)", code == 0, "".join(output).strip_edges())

	_new_kind_command(catalog)

	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


## The way to bring a new hazard or object into the editor without editing JSON (and without an AI): `sync_editor.py --add-kind`. Run it on a copy of the registry, then the palette must
## offer the kind (with its picture and its settings) and a level file can hold it. (Needs Python; skipped without it.)
func _new_kind_command(catalog: EditorCatalog) -> void:
	var copy := ProjectSettings.globalize_path("user://sync_test_registry.json")
	DirAccess.copy_absolute(TileRegistry.PATH, copy)
	var output := []
	var code := OS.execute("python", [ProjectSettings.globalize_path("res://tools/checks/sync_editor.py"), "--registry", copy, "--add-kind", NEW_KIND, "--name", "Test hazard", "--group", "Hazards",
			"--behavior", "flame_jet", "--sprite-tile", "flame_hose", "--rotatable", "--prop", "speed|Speed|float|2.0|0.5|9|0.5"], output)
	if code == -1:
		print("SKIP  the --add-kind command  (python not found)")
		return
	var added: Variant = JSON.parse_string(FileAccess.get_file_as_string(copy))
	var kind: Dictionary = (added["kinds"] as Array).back() if typeof(added) == TYPE_DICTIONARY else {}
	_check("sync_editor.py --add-kind writes the new kind to the registry", code == 0 and str(kind.get("key", "")) == NEW_KIND, "".join(output).strip_edges())
	TileRegistry.add_kinds([kind])
	catalog.load_catalog(EditorCatalog.CATALOG_PATH)
	var item := {}
	for entry in catalog.palette_items():
		if str(entry.get("key", "")) == NEW_KIND:
			item = entry
	_check("and the editor then offers it as an object with its picture, its setting and rotation", not item.is_empty() and str(item.get("kind", "")) == "object" and catalog.texture(item) != null
			and (item.get("props", []) as Array).size() == 1 and bool(item.get("rotatable", false)), str(item))
	DirAccess.remove_absolute(copy)
