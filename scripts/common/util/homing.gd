class_name Homing
extends RefCounted
## Steering towards an enemy, for everything that chases (the mech's missile, the martial-arts energy blast): find the nearest enemy that is ahead, and turn towards it at a limited
## rate, so the shot curves in and can be dodged or outrun, instead of snapping onto its target.
##
##   var target: Variant = Homing.nearest_enemy(get_tree(), global_position, velocity.angle(), 520.0, 0.3)
##   if target != null:
##       heading = Homing.steer(heading, global_position, target, 2.2, delta)


## The middle of the nearest enemy within `reach` pixels of `from` that is ahead of `heading` (radians): the cosine of the angle between the heading and the way to it must be
## above `cone` (1 = only dead ahead, 0 = anything in front, -1 = all round). Null if there is none. An enemy that cannot be hurt now (its hit box is empty) is skipped.
static func nearest_enemy(tree: SceneTree, from: Vector2, heading: float, reach: float, cone: float) -> Variant:
	var best: Variant = null
	var best_d := reach
	var direction := Vector2.from_angle(heading)
	for e in tree.get_nodes_in_group(Groups.ENEMIES):
		var box: Rect2 = e.hurtbox()
		if box.size == Vector2.ZERO:
			continue
		var c := box.get_center()
		var d := from.distance_to(c)
		if d < best_d and (c - from).normalized().dot(direction) > cone:
			best_d = d
			best = c
	return best


## `heading` (radians) turned towards `target` by at most `turn_rate` radians a second over `delta` seconds.
static func steer(heading: float, from: Vector2, target: Vector2, turn_rate: float, delta: float) -> float:
	var step := turn_rate * delta
	return heading + clampf(angle_difference(heading, (target - from).angle()), -step, step)
