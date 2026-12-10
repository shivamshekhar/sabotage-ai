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
	await _where_the_layers_draw_them()
	await _drawn_once_and_where_the_engine_puts_it()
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
			var pictures: Array[String] = []
			if str(spec.get("kind", "")) == "linkage":          # (made of parts, each with its picture)
				for part: Dictionary in spec.get("parts", []):
					pictures.append(str(part.get("picture", "")))
			elif str(spec.get("kind", "")) != "rise":
				pictures.append(str(spec.get("picture", "")))
			for picture in pictures:
				if not ResourceLoader.exists(dir + LevelBackground.PROPS_FOLDER + "/" + picture + ".png"):
					problems.append("%s: no picture %s" % [label, picture])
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
		{"name": "d", "kind": "scroll", "picture": "belt_0_0", "width": 200, "speed": 100.0},
		{"name": "e", "kind": "pulse", "picture": "lamp_0_0", "low": 0.2, "high": 1.0, "period": 1.0, "grow": 0.2},
		{"name": "f", "kind": "rise", "amount": 5, "lifetime": 1.0},
		{"name": "g", "kind": "sweep", "picture": "lamp_0_0", "speed": 4.0, "additive": true},
		{"name": "h", "kind": "sweep", "picture": "lamp_0_0", "range": [0, 150], "period": 1.5, "pivot": [-10, 0], "dim": 1.0},
		{"name": "i", "kind": "linkage", "joints": [[0, 0], [40, 60]], "parts": [{"link": [0, 1], "length": 72, "picture": "lamp_0_0"}, {"joint": 1, "picture": "lamp_0_0"}], "range": [0, 180], "period": 1.5},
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
	var swung := [false, false, true]                               # an arm swung to and fro: out to one side, out to the other, and never fading
	var link_thick := true                                          # a linkage turned round: its links get shorter but never thinner (nothing goes paper thin end-on)
	var link_lengths: Array[float] = []
	var faded := true                                              # a beam of light that is nearly end-on has faded out
	var flipped := [false, false]                                   # a sweeping beam is seen on both sides of its lamp, and shortens in between
	for i in 90:
		await process_frame
		changed[0] = changed[0] or not is_equal_approx(props[0]._sprite.rotation, before[0])
		changed[1] = changed[1] or not is_equal_approx(props[1].rotation, before[1])
		changed[2] = changed[2] or not is_equal_approx(props[2].position.x, before[2])
		changed[3] = changed[3] or not is_equal_approx(props[3]._sprite.region_rect.position.x, before[3])
		changed[4] = changed[4] or not is_equal_approx(props[4]._sprite.modulate.a, before[4])
		faded = faded and (absf(props[6]._sprite.scale.x) > 0.1 or props[6]._sprite.modulate.a < 0.5)
		flipped[0] = flipped[0] or props[6]._sprite.scale.x > 0.9
		flipped[1] = flipped[1] or props[6]._sprite.scale.x < -0.9
		var link := props[8]._parts[0]["sprite"] as Sprite2D
		link_thick = link_thick and is_equal_approx(link.scale.y, 1.0)
		link_lengths.append(link.scale.x)
		swung[0] = swung[0] or props[7]._sprite.scale.x > 0.95
		swung[1] = swung[1] or props[7]._sprite.scale.x < -0.7
		swung[2] = swung[2] and is_equal_approx(props[7]._sprite.modulate.a, 1.0)
	_check("spin, sway, slide, scroll and pulse props move", changed.all(func(v: bool) -> bool: return v), str(changed))
	_check("a sweep prop swings its beam out to both sides of the lamp", flipped.all(func(v: bool) -> bool: return v), str(flipped))
	_check("and a beam of light fades out as it points at or away from the viewer (no bright thin line)", faded)
	_check("a sweep with a range swings to and fro about its pivot without fading", swung.all(func(v: bool) -> bool: return v), str(swung))
	_check("a linkage (a robot arm) turns with its links shorter but never thinner", link_thick and link_lengths.min() < 0.95 and link_lengths.min() > 0.5 and link_lengths.max() > 0.98, "%.2f to %.2f" % [link_lengths.min(), link_lengths.max()])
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
	var near_corner := (target.area.get_center() - size / 2.0) / scroll       # the top-left of the view that has the prop in the middle of it
	root.canvas_transform = Transform2D(0.0, -near_corner)
	hall.check_props()
	_check("a prop near the camera is awake", target.process_mode != Node.PROCESS_MODE_DISABLED)
	root.canvas_transform = Transform2D(0.0, -(near_corner + Vector2(FAR / scroll, 0.0)))
	hall.check_props()
	_check("and asleep when the camera is far from it", target.process_mode == Node.PROCESS_MODE_DISABLED, "%d of %d awake" % [hall.awake_prop_count(), hall.prop_count()])
	var at: Vector2 = target.position
	for i in 30:
		await process_frame
	_check("an asleep prop keeps still", target.position == at)
	root.canvas_transform = Transform2D(0.0, -(near_corner + Vector2(hall.TILE_W * 3.0 / scroll, 0.0)))
	hall.check_props()
	_check("a prop is awake near any repeat of its pictures (the layer repeats every three pictures)", target.process_mode != Node.PROCESS_MODE_DISABLED)
	root.canvas_transform = Transform2D.IDENTITY
	hall.queue_free()


## Where a prop really is on the screen is decided by the engine's Parallax2D, not by LevelBackground: for a camera in many places, every prop that is on the screen (on any repeat of its layer) must be awake
## (a prop that was seen standing still until the player came near was caused by working out the wrong place). The camera is a real Camera2D, the places are spread over a level in both directions.
func _where_the_layers_draw_them() -> void:
	for id in ["level_01_01", "level_01_02", "level_01_03", "level_01_04"]:
		await _where_one_level_draws_them(id)


func _where_one_level_draws_them(id: String) -> void:
	var world := Node2D.new()
	root.add_child(world)
	var camera := Camera2D.new()
	world.add_child(camera)
	camera.make_current()
	var hall := LevelBackground.new()
	hall.dir = LevelData.background_dir(id)
	world.add_child(hall)
	await process_frame
	var size := get_root().get_visible_rect().size
	var repeat := Vector2(LevelBackground.TILE_W * LevelBackground.variants_in(hall.dir), LevelBackground.TILE_H)
	var seen := 0
	var asleep_but_seen := []
	for x in [0.0, 700.0, 1600.0, 2500.0, 4100.0, 5300.0]:
		for y in [300.0, 1000.0]:
			camera.global_position = Vector2(x, y)
			for i in 3:
				await process_frame
			hall.check_props()
			var view := root.get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, size)
			for prop in hall._props:
				var offset: Vector2 = prop.global_position - view.get_center()
				offset = Vector2(wrapf(offset.x, -repeat.x / 2.0, repeat.x / 2.0), wrapf(offset.y, -repeat.y / 2.0, repeat.y / 2.0))
				if absf(offset.x) < size.x / 2.0 and absf(offset.y) < size.y / 2.0:
					seen += 1
					if prop.process_mode == Node.PROCESS_MODE_DISABLED:
						asleep_but_seen.append("%s at camera %s" % [prop.name_in_file, camera.global_position])
	_check("%s: every prop the camera really shows is awake (the engine's own placement of the layers)" % id, seen > 20 and asleep_but_seen.is_empty(), "%d seen, %s" % [seen, asleep_but_seen.slice(0, 3)])
	world.queue_free()


## Performance and placement: a prop is drawn once (its layer does not repeat, the prop stands at the repeat nearest the camera), a prop that sleeps is hidden, and where a prop stands is where the
## engine's own Parallax2D puts that spot of the layer (a mark made on the layer's own node must be where the prop's layer puts the same spot, a repeat of the layer apart at most).
func _drawn_once_and_where_the_engine_puts_it() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var camera := Camera2D.new()
	world.add_child(camera)
	camera.make_current()
	var hall := LevelBackground.new()
	hall.dir = LevelData.background_dir("level_01_03")
	world.add_child(hall)
	await process_frame
	var repeats := false
	for prop in hall._props:
		var layer := prop.get_parent() as Parallax2D
		repeats = repeats or layer.repeat_size != Vector2.ZERO
	_check("props are drawn once: none is in a layer that repeats", not repeats and hall.prop_count() > 0)
	var repeat := Vector2(LevelBackground.TILE_W * LevelBackground.variants_in(hall.dir), LevelBackground.TILE_H)
	var worst := 0.0
	var checked := 0
	var hidden_asleep := true
	for position in [Vector2(0, 300), Vector2(1700, 900), Vector2(5200, 1200)]:
		camera.global_position = position
		for i in 4:
			await process_frame
		hall.check_props()
		for layer_name: String in hall._prop_layers:
			var mark := Node2D.new()
			mark.position = Vector2(300, 250)
			(hall._layers[layer_name] as Parallax2D).add_child(mark)
			var twin := Node2D.new()
			twin.position = Vector2(300, 250)
			(hall._prop_layers[layer_name] as Parallax2D).add_child(twin)
			await process_frame
			var gap := twin.global_position - mark.global_position
			gap = Vector2(wrapf(gap.x, -repeat.x / 2.0, repeat.x / 2.0), wrapf(gap.y, -repeat.y / 2.0, repeat.y / 2.0))
			worst = maxf(worst, gap.length())
			checked += 1
			mark.queue_free()
			twin.queue_free()
		for prop in hall._props:
			hidden_asleep = hidden_asleep and (prop.process_mode != Node.PROCESS_MODE_DISABLED or not prop.visible)
	_check("a prop's layer puts a spot of the layer where the engine's own layer does (to within a pixel, any repeat)", worst < 1.0 and checked >= 6, "%.2f px, %d layers checked" % [worst, checked])
	_check("a prop that sleeps is hidden (it costs the renderer nothing)", hidden_asleep)
	world.queue_free()
