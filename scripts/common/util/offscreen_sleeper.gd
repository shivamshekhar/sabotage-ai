class_name OffscreenSleeper
extends Node
## Puts things to sleep while they are far from the screen: a node that is asleep does not run its _process or _physics_process (a live screen, a pulsing light, a laser field that
## nobody can see need not be redrawn sixty times a second). Every CHECK_INTERVAL seconds, and at once when the view has jumped, it looks at what the camera shows, and wakes the things that are near it (with a margin, so they
## are awake before they are seen) and sends the others to sleep. Put one in a level and watch() what can sleep.
##
##   var sleeper := OffscreenSleeper.new()
##   add_child(sleeper)
##   sleeper.watch(screen, Rect2(screen.position, screen.size))      # its area in world pixels

# CHECK_INTERVAL: seconds between two looks at the screen. Larger: less work, but a thing wakes up later than it comes into view (the margin covers it). Smaller: more checks.
const CHECK_INTERVAL := 0.25

# JUMP: how far (px) the view may move before it is looked at again at once, whatever the clock says (the camera gliding back after a respawn is far faster than play).
# Keep it well under MARGIN.
const JUMP := 160.0

# MARGIN: how far (px) outside the screen a thing's area may be and still be awake. It must cover what the camera moves in a CHECK_INTERVAL.
const MARGIN := 320.0

var _watched: Array[Dictionary] = []     # {"node", "area", "awake", "follows": whether the area moves with the node}
var _clock := 0.0
var _looked_at := Vector2.INF            # the middle of the view at the last look


## Look after `node`: it sleeps while `area` (world pixels) is further than MARGIN from the screen. It starts awake.
func watch(node: Node, area: Rect2) -> void:
	_watched.append({"node": node, "area": area, "awake": true, "follows": false})


## The same for a thing that may move (a token that was pulled along): its area is `size` px round wherever it is at each look.
func watch_moving(node: Node2D, size: Vector2) -> void:
	_watched.append({"node": node, "area": Rect2(-size / 2.0, size), "awake": true, "follows": true})


## How many of the watched things are asleep now.
func sleeping_count() -> int:
	var count := 0
	for entry in _watched:
		if not entry["awake"]:
			count += 1
	return count


## Wake everything and stop looking (for a test, or anything that needs all the watched things running whatever the camera shows).
func wake_all() -> void:
	set_process(false)
	_forget_gone()
	for entry in _watched:
		entry["awake"] = true
		(entry["node"] as Node).process_mode = Node.PROCESS_MODE_INHERIT


## Do a look at the screen now (it is also done every CHECK_INTERVAL).
func check() -> void:
	if get_viewport() == null:
		return
	_clock = 0.0
	var screen := _view()
	_looked_at = screen.get_center()
	screen = screen.grow(MARGIN)
	_forget_gone()
	for entry in _watched:
		var node: Node = entry["node"]
		var area: Rect2 = entry["area"]
		if entry["follows"]:
			area.position += (node as Node2D).global_position
		var awake := screen.intersects(area)
		if awake != entry["awake"]:
			entry["awake"] = awake
			node.process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED


## Drop the things that are no more (a box that broke, a token that was picked up).
func _forget_gone() -> void:
	_watched = _watched.filter(func(entry: Dictionary) -> bool: return is_instance_valid(entry["node"]))


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= CHECK_INTERVAL or _view().get_center().distance_to(_looked_at) > JUMP:
		check()


## What the camera shows, in world pixels.
func _view() -> Rect2:
	var viewport := get_viewport()
	return viewport.get_canvas_transform().affine_inverse() * viewport.get_visible_rect()
