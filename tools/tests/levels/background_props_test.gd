extends SceneTree
## The moving things of a level's background (BackgroundProp, props/props.json): every level's list is valid (known kinds, pictures that load, a layer and a picture of that layer to stand on), the
## background builds a prop for each entry, each kind of motion really moves, and a prop sleeps while the camera is far from it and wakes when it is near. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/levels/background_props_test.gd

# WAIT_CAP: the most frames to wait for something to happen. FAR: how far (px, on the layer) from a prop the camera is put to make it sleep (half of the repeat of three pictures, so no repeat of it is near).
const WAIT_CAP := 300
const FAR := 1920.0

var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _main() -> void:
	_every_list()
	await _building_and_moving()
	await _sleeping()
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


## The props.json of every level: only things BackgroundProp knows, with pictures, on layers and pictures that exist.
func _every_list() -> void:
	var problems := []
	var with_props := 0
	for id in LevelData.level_ids():
		var dir := LevelData.background_dir(id)
		var path := dir + LevelBackground.PROPS_FOLDER + "/" + LevelBackground.PROPS_FILE
		if not FileAccess.file_exists(path):
			continue
		with_props += 1
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var entries: Array = (parsed as Dictionary).get("props", []) if typeof(parsed) == TYPE_DICTIONARY else []
		if entries.is_empty():
			problems.append("%s: no props" % id)
		var variants := LevelBackground.variants_in(dir)
		for spec: Dictionary in entries:
			var label := "%s/%s" % [id, spec.get("name", "?")]
			if not BackgroundProp.KIND_NAMES.has(str(spec.get("kind", ""))):
				problems.append("%s: kind %s" % [label, spec.get("kind", "")])
			if not ["far", "mid", "cables"].has(str(spec.get("layer", ""))) or int(spec.get("variant", 0)) >= variants:
				problems.append("%s: layer or variant" % label)
			if str(spec.get("kind", "")) != "rise" and not ResourceLoader.exists(dir + LevelBackground.PROPS_FOLDER + "/" + str(spec.get("picture", "")) + ".png"):
				problems.append("%s: no picture" % label)
	_check("every level's props.json lists valid props (kinds, layers, pictures)", problems.is_empty() and with_props >= 4, "%d levels have props %s" % [with_props, problems.slice(0, 5)])
	_check("the particle picture the rise props use exists", ResourceLoader.exists(AssetPaths.effect_path(BackgroundProp.PARTICLE_TEXTURE)))


func _hall(id: String) -> LevelBackground:
	var hall := LevelBackground.new()
	hall.dir = LevelData.background_dir(id)
	root.add_child(hall)
	await process_frame
	return hall


## A background builds a prop for each entry of its list, and each kind of motion moves: spin turns, sway swings, a slide travels, frames change, a scroll runs, a pulse breathes.
func _building_and_moving() -> void:
	var counts := {}
	for id in ["level_01_01", "level_01_02", "level_01_03", "level_01_04"]:
		var hall := await _hall(id)
		var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(hall.dir + "props/props.json"))
		counts[id] = [hall.prop_count(), (parsed["props"] as Array).size()]
		hall.queue_free()
	_check("each background builds a prop for every entry of its list", counts.values().all(func(c: Array) -> bool: return c[0] == c[1] and c[0] > 0), str(counts))
	var specs := [
		{"name": "a", "kind": "spin", "picture": "lamp_0_0", "speed": 2.0},
		{"name": "b", "kind": "sway", "picture": "lamp_0_0", "angle": 10.0, "period": 2.0, "pivot": [0, -40]},
		{"name": "c", "kind": "slide", "picture": "lamp_0_0", "by": [200, 0], "period": 4.0},
		{"name": "d", "kind": "scroll", "picture": "belt_0", "width": 200, "speed": 100.0},
		{"name": "e", "kind": "pulse", "picture": "lamp_0_0", "low": 0.2, "high": 1.0, "period": 1.0, "grow": 0.2},
		{"name": "f", "kind": "rise", "amount": 5, "lifetime": 1.0},
	]
	var props: Array[BackgroundProp] = []
	var holder := Node2D.new()
	root.add_child(holder)
	for spec: Dictionary in specs:
		var prop := BackgroundProp.new()
		var good := prop.setup(spec, "res://assets/levels/level_01_03/background/props/")
		if not good:
			_check("prop %s is built" % spec["name"], false)
		holder.add_child(prop)
		props.append(prop)
	var before: Array = [props[0]._sprite.rotation, props[1].rotation, props[2].position.x, props[3]._sprite.region_rect.position.x, props[4]._sprite.modulate.a]
	var changed := [false, false, false, false, false]
	for i in 90:
		await process_frame
		changed[0] = changed[0] or not is_equal_approx(props[0]._sprite.rotation, before[0])
		changed[1] = changed[1] or not is_equal_approx(props[1].rotation, before[1])
		changed[2] = changed[2] or not is_equal_approx(props[2].position.x, before[2])
		changed[3] = changed[3] or not is_equal_approx(props[3]._sprite.region_rect.position.x, before[3])
		changed[4] = changed[4] or not is_equal_approx(props[4]._sprite.modulate.a, before[4])
	_check("spin, sway, slide, scroll and pulse props move", changed.all(func(v: bool) -> bool: return v), str(changed))
	_check("a rise prop makes particles", props[5]._particles != null and props[5]._particles.emitting)
	var home: float = props[2]._home.x
	_check("a sliding prop travels within its `by` and no further", props[2].position.x >= home - 0.1 and props[2].position.x <= home + 200.1)
	holder.queue_free()


## A prop is awake while the camera is near it (on its layer, any repeat of it) and asleep otherwise; an asleep prop does not move.
func _sleeping() -> void:
	var hall := await _hall("level_01_03")
	var target: BackgroundProp = null
	for prop in hall._props:
		if prop.name_in_file == "ladle_0":
			target = prop
	_check("the foundry has its ladle", target != null)
	if target == null:
		return
	var scroll: float = (hall._layers[target.layer] as Parallax2D).scroll_scale.x
	var size := get_root().get_visible_rect().size
	var near_center := target.area.get_center() / scroll            # the camera's middle that puts the prop at the middle of the view
	root.canvas_transform = Transform2D(0.0, size / 2.0 - near_center)
	hall.check_props()
	_check("a prop near the camera is awake", target.process_mode != Node.PROCESS_MODE_DISABLED)
	root.canvas_transform = Transform2D(0.0, size / 2.0 - (near_center + Vector2(FAR / scroll, 0.0)))
	hall.check_props()
	_check("and asleep when the camera is far from it", target.process_mode == Node.PROCESS_MODE_DISABLED, "%d of %d awake" % [hall.awake_prop_count(), hall.prop_count()])
	var at: Vector2 = target.position
	for i in 30:
		await process_frame
	_check("an asleep prop keeps still", target.position == at)
	root.canvas_transform = Transform2D(0.0, size / 2.0 - (near_center + Vector2(hall.TILE_W * 3.0 / scroll, 0.0)))
	hall.check_props()
	_check("a prop is awake near any repeat of its pictures (the layer repeats every three pictures)", target.process_mode != Node.PROCESS_MODE_DISABLED)
	root.canvas_transform = Transform2D.IDENTITY
	hall.queue_free()
