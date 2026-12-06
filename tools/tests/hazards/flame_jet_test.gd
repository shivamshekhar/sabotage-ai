extends SceneTree
## The flamethrower hose (FlameJet, the "flame_jet" tile): the registry has it with its values for the editor, a level builds one where its tile is, it goes through off, warn and on again
## and again, three jets burn only while it is on, a player in a jet catches fire (and loses health) and one beside it does not, a start offset moves it on, and a turned one shoots the other way.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/hazards/flame_jet_test.gd

# COLUMN: where the hose of this test stands in the arena (on the flat floor, with room round it). CLEARED: how many columns either side are emptied first.
const COLUMN := 33
const CLEARED := 7

# ON / OFF: the times set for the hose of the test (short, so the test is quick). WAIT_CAP: the most frames to wait for something to happen.
# ROOFED: how many columns left of the first hose a second one stands, with a block three tiles above it, so that its jets meet it.
const ROOFED := 4
const ROOF_ROWS := 3
const ON := 1.0
const OFF := 1.0
const WAIT_CAP := 600

var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## Wait (up to WAIT_CAP frames) until the hose is in `phase`.
func _until(jet: FlameJet, phase: FlameJet.Phase) -> void:
	var waited := 0
	while jet.phase != phase and waited < WAIT_CAP:
		await physics_frame
		waited += 1


func _main() -> void:
	InputSetup.register()
	await _wait(2)
	var kind := TileRegistry.kind_for_key("flame_jet")
	var catalog := EditorCatalog.get_instance()
	var defaults := {}
	for prop: Dictionary in catalog.props_for_type("flame_jet"):
		defaults[prop["key"]] = prop["default"]
	_check("the registry has the hose among the hazards, turnable, with a picture for the editor", str(kind.get("group", "")) == "Hazards" and TileRegistry.is_rotatable(str(kind["char"])) and catalog.texture(kind) != null)
	_check("and the editor offers its times, with the game's defaults", is_equal_approx(defaults.get("on_time", -1.0), FlameJet.ON_TIME) and is_equal_approx(defaults.get("off_time", -1.0), FlameJet.OFF_TIME) and defaults.has("delay"), str(defaults))

	# the editor shows the burning and off times of a hose (2 s each by default), keeps the ones that are changed, and does not keep one that is set back to its default
	var doc := EditorDocument.new()
	doc.new_level(40, 20)
	doc.place(10, 10, str(kind["char"]))
	_check("in the level editor a hose's times are 2 seconds each to begin with", is_equal_approx(float(doc.get_prop(10, 10, "on_time")), 2.0) and is_equal_approx(float(doc.get_prop(10, 10, "off_time")), 2.0), "%s / %s" % [doc.get_prop(10, 10, "on_time"), doc.get_prop(10, 10, "off_time")])
	doc.set_prop(10, 10, "on_time", 4.5)
	doc.set_prop(10, 10, "off_time", 0.5)
	var stored: Dictionary = doc.object_entry(10, 10).get("props", {})
	_check("and can be set, one by one, and are kept in the level", is_equal_approx(float(doc.get_prop(10, 10, "on_time")), 4.5) and is_equal_approx(float(stored.get("off_time", -1.0)), 0.5), str(stored))
	doc.set_prop(10, 10, "on_time", 2.0)
	_check("a time put back to the default is not kept", not (doc.object_entry(10, 10).get("props", {}) as Dictionary).has("on_time"))

	var data: Dictionary = (LevelFile.load_file(TestArena.FILE)["data"] as Dictionary).duplicate(true)
	var row := TestArena.FLOOR_ROW
	var line: String = data["tiles"][row]
	data["tiles"][row] = line.substr(0, COLUMN - CLEARED) + ".".repeat(CLEARED) + str(kind["char"]) + ".".repeat(CLEARED) + line.substr(COLUMN + CLEARED + 1)
	data["objects"]["%d,%d" % [COLUMN, row]] = {"type": "flame_jet", "name": "", "props": {"on_time": ON, "off_time": OFF}}
	var roofed_line: String = data["tiles"][row]
	data["tiles"][row] = roofed_line.substr(0, COLUMN - ROOFED) + str(kind["char"]) + roofed_line.substr(COLUMN - ROOFED + 1)
	var roof_row := row - ROOF_ROWS
	var roof_line: String = data["tiles"][roof_row]
	data["tiles"][roof_row] = roof_line.substr(0, COLUMN - ROOFED) + "#" + roof_line.substr(COLUMN - ROOFED + 1)
	LevelData.use_file(data, TestArena.FILE.get_base_dir())
	var level := Level.new()
	level.level_id = LevelData.FILE_ID
	root.add_child(level)
	await _wait(3)
	level.sleeper.wake_all()
	var jets := level.get_children().filter(func(n: Node) -> bool: return n is FlameJet)
	jets.sort_custom(func(a: FlameJet, b: FlameJet) -> bool: return a.transform.origin.x > b.transform.origin.x)      # (the one in the open first, the one under the block second)
	_check("the tiles put two hoses in the level, the first with the times set for it", jets.size() == 2 and is_equal_approx((jets[0] as FlameJet).on_time, ON) and is_equal_approx((jets[0] as FlameJet).off_time, OFF), str(jets.size()))
	var jet: FlameJet = jets[0]
	var roofed: FlameJet = jets[1]
	var floor_y := float((row + 1) * Level.T)

	# a jet stops at what is in its way
	var room := float(ROOF_ROWS - 1) * Level.T + FlameJet.NOZZLE_Y          # (from the outlets to the underside of the block)
	_check("a jet in the open reaches its full length", jet.lengths.all(func(l: float) -> bool: return is_equal_approx(l, FlameJet.FLAME_LENGTH)), str(jet.lengths))
	_check("a jet that meets a block stops at it", roofed.lengths.all(func(l: float) -> bool: return absf(l - room) <= FlameJet.MEASURE_STEP), "%s, room %.0f" % [roofed.lengths, room])
	_check("and burns only as far", roofed.jet_rects()[0].size.y < jet.jet_rects()[0].size.y and absf(roofed.jet_rects()[0].size.y - roofed.lengths[0] * FlameJet.HURT_SHARE) < 1.0)

	# it goes off, warn, on, off, ...
	var seen: Array[int] = []
	for i in roundi((OFF + FlameJet.WARN_TIME + ON) * 2.2 * 60.0):
		await physics_frame
		if seen.is_empty() or seen[-1] != int(jet.phase):
			seen.append(int(jet.phase))
	_check("it is off, then warns, then burns, and again and again", seen.size() >= 5 and seen.slice(0, 5).map(func(p: int) -> int: return p % 3).size() == 5 and seen[seen.size() - 1] != seen[seen.size() - 2], str(seen))
	var order_ok := true
	for i in range(1, seen.size()):
		order_ok = order_ok and seen[i] == (seen[i - 1] + 1) % 3
	_check("always in that order", order_ok, str(seen))

	# three jets, a player in one burns only while they are on
	_check("three jets, one for each outlet", jet.jet_rects().size() == 3 and jet.jet_rects().all(func(r: Rect2) -> bool: return r.size.y > r.size.x * 4.0))
	var player := Player.new()
	player.position = Vector2((COLUMN + 0.5) * Level.T + (FlameJet.JET_X[0] - FlameJet.TILE / 2.0), floor_y)
	player.spawn = Vector2(2.0 * Level.T, floor_y)
	root.add_child(player)
	await _wait(20)
	await _until(jet, FlameJet.Phase.ON)       # (a whole off time, from its start: wait for the jets first)
	await _until(jet, FlameJet.Phase.OFF)
	player._clear_status()      # (the flames before may have set the player alight, and burning goes on after them)
	await _wait(10)
	_check("a player standing in a jet while the hose is off is not burning", not player.is_burning() and jet.phase == FlameJet.Phase.OFF, "burning %s, phase %d at %.2f" % [player.is_burning(), jet.phase, jet.phase_time])
	await _until(jet, FlameJet.Phase.WARN)
	await _wait(10)
	_check("nor while it only warns", not player.is_burning())
	var start_health := player.health
	await _until(jet, FlameJet.Phase.ON)
	await _wait(8)
	_check("but once the jets burn, they hurt at once", player.health == start_health - FlameJet.HIT_DAMAGE, "%d -> %d" % [start_health, player.health])
	_check("and set the player alight", player.is_burning())
	var health := player.health
	await _wait(int(DamageOverTime.TICK_TIME * 60.0) + 20)
	_check("and burning costs health", player.health < health, "%d -> %d" % [health, player.health])
	player.global_position = Vector2((COLUMN + 0.5) * Level.T + 3.0 * Level.T, floor_y)
	player.velocity = Vector2.ZERO
	player._clear_status()
	await _until(jet, FlameJet.Phase.OFF)
	await _until(jet, FlameJet.Phase.ON)
	await _wait(10)
	_check("a player beside the hose does not burn", not player.is_burning())

	# the picture follows the phase
	await _until(jet, FlameJet.Phase.OFF)
	await _wait(3)
	_check("there is no flame to see while it is off", not jet.look.flames.any(func(f: Sprite2D) -> bool: return f.visible))
	await _until(jet, FlameJet.Phase.ON)
	await _wait(12)
	_check("and a flame, at about its full length, while it burns", jet.look.flames.all(func(f: Sprite2D) -> bool: return f.visible and f.scale.y > 1.0 - 2.0 * FlameJet.FLICKER and f.texture != null))

	# a jet that meets a block ends there, and the flame rolls out along it
	await _until(roofed, FlameJet.Phase.ON)
	await _wait(12)
	var ends := roofed.look.flames.all(func(f: Sprite2D) -> bool: return is_equal_approx(f.region_rect.size.y, roofed.lengths[0]))
	_check("the picture of a jet that meets a block is cut to the room it has", ends, str(roofed.look.flames[0].region_rect))
	_check("and the flame rolls out along the block, but not along nothing", roofed.look.splashes.all(func(s: Sprite2D) -> bool: return s.visible) and not jet.look.splashes.any(func(s: Sprite2D) -> bool: return s.visible and jet.phase == FlameJet.Phase.ON))

	# a start offset moves it on, and a turned one shoots the other way
	var later := FlameJet.new(2, 3)
	later.configure({"on_time": ON, "off_time": OFF, "delay": OFF})
	level.add_child(later)
	await physics_frame
	_check("a start offset puts it on in its cycle: one that starts after its off time warns at once", later.phase == FlameJet.Phase.WARN, str(later.phase))
	var turned: Array[FlameJet] = [FlameJet.new(4, 6), FlameJet.new(4, 6, 180), FlameJet.new(4, 6, 90)]
	var up := turned[0].jet_rects()[0]
	var down := turned[1].jet_rects()[0]
	var right := turned[2].jet_rects()[0]
	for spare in turned:
		spare.free()
	var cell := Rect2(4 * Level.T, 6 * Level.T, Level.T, Level.T)
	_check("a hose on a floor shoots up, one on a ceiling down, one on a wall sideways", up.get_center().y < cell.position.y and down.get_center().y > cell.end.y and right.get_center().x > cell.end.x and absf(right.size.x) > absf(right.size.y), "%s %s %s" % [up, down, right])
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)
