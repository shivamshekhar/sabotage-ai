extends SceneTree
## The bolt of lightning hits what it is drawn on: none of its lines strays further than ElectricArc.MAX_STRAY from its straight way, a hit box that a line meets is reported (the nearest
## first) and the line ends there, a box out of its reach never is, and walls stop every line. Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/player/bolt_test.gd

# STRIKES: how many different paths each check looks at. SEED: so that every run strikes the same ones.
const STRIKES := 300
const SEED := 11

# FROM / TO: the ends of the bolt of these checks (px). BOX: the size of the hit boxes (a drone's). MARGIN: how far round a box a line still hits.
const FROM := Vector2(0, -300)
const TO := Vector2(500, -300)
const BOX := Vector2(76, 54)
const MARGIN := 8.0

# SLACK: px of rounding allowed.
const SLACK := 0.5

var ok := true
var world: Node2D
var arc: ElectricArc


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## A hit box with its middle `ahead` px along the bolt and `up` px above it.
func _box(ahead: float, up: float) -> Rect2:
	return Rect2(FROM + Vector2(ahead, -up) - BOX / 2.0, BOX)


## The furthest a point of any line of the bolt now is: sideways from its straight way, and onward from its start.
func _extent() -> Vector2:
	var most := Vector2.ZERO
	for line in arc.lines():
		for point in line:
			most = Vector2(maxf(most.x, point.x - FROM.x), maxf(most.y, absf(point.y - FROM.y)))
	return most


## Strike a new path and aim it through `boxes`; returns what it touches.
func _strike(boxes: Array[Rect2]) -> int:
	arc._strike()
	return arc.aim_through(FROM, TO, boxes, MARGIN, [])


func _main() -> void:
	seed(SEED)
	await _wait(2)
	world = Node2D.new()
	root.add_child(world)
	arc = ElectricArc.hold(world, FROM, TO, false)
	await _wait(2)

	var stray := 0.0
	var forks := 0
	for i in STRIKES:
		_strike([])
		stray = maxf(stray, _extent().y)
		forks = maxi(forks, arc.lines().size() - 1)
	_check("it is a jagged bolt with forks, none of it further than MAX_STRAY from its straight way", forks == ElectricArc.BRANCHES and stray <= ElectricArc.MAX_STRAY + SLACK and stray > ElectricArc.MAX_STRAY * 0.6,
			"%d forks, %.1f px" % [forks, stray])

	var out_of_reach := BOX.y / 2.0 + MARGIN + ElectricArc.MAX_STRAY + 1.0
	var in_the_way := 0
	var beyond := 0
	var near := _box(250.0, 0.0)
	var boxes: Array[Rect2] = [_box(400.0, 0.0), near]
	for i in STRIKES:
		if _strike(boxes) == 1:
			in_the_way += 1
		var high: Array[Rect2] = [_box(250.0, out_of_reach), _box(250.0, -out_of_reach)]
		if _strike(high) != -1:
			beyond += 1
	_check("a box on its way is hit, and of two the nearer one", in_the_way > STRIKES * 0.9, "%d of %d strikes" % [in_the_way, STRIKES])
	_check("a box beyond its stray is never hit, above or below", beyond == 0, "%d hits" % beyond)

	# a box too tall for the bolt itself to miss: it ends on it
	var tall := near.grow_individual(0.0, ElectricArc.MAX_STRAY, 0.0, ElectricArc.MAX_STRAY)
	var past_it := 0
	for i in STRIKES:
		_strike([tall])
		var main_line := arc.lines()[0]
		if main_line[main_line.size() - 1].x > tall.position.x + SLACK:
			past_it += 1
	_check("and the bolt ends there", past_it == 0, "%d of %d went on" % [past_it, STRIKES])

	# a post across the upper half of the bolt's way: every line stops at it, the lower ones pass under
	var post := StaticBody2D.new()
	post.collision_layer = PhysicsLayers.WORLD
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40, 200)
	shape.shape = rect
	post.position = Vector2(300, FROM.y - 100.0)
	post.add_child(shape)
	world.add_child(post)
	await _wait(3)
	var face := post.position.x - rect.size.x / 2.0
	var inside := 0
	var stopped := 0
	var wall_box := Rect2(post.position - rect.size / 2.0, rect.size).grow(-SLACK)
	for i in STRIKES:
		_strike([])
		for line in arc.lines():
			for point in line:
				if wall_box.has_point(point):
					inside += 1
		var main_line := arc.lines()[0]
		if absf(main_line[main_line.size() - 1].x - face) < 1.0:
			stopped += 1
	_check("a wall stops it: no line goes into it, and a bolt that meets it ends on its face", inside == 0 and stopped > 0, "%d points inside, %d of %d stopped" % [inside, stopped, STRIKES])

	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)
