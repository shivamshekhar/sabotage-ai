class_name PlayerShot
extends Node2D
## What the player's light attacks that are not thrown objects have in common (the homing energy blast, the soap bubble): they fly in a line from the hand, hurt the first enemy on
## their way and stop at a wall. This class does that testing, straight along each step of the flight (not through the physics engine), so a fast shot cannot slip through an
## enemy; a shot decides what its own hit and its end look like.

# HIT_MARGIN: how far round an enemy's hit box (px) a pass still counts as a hit. Higher: more forgiving.
const HIT_MARGIN := 10.0


## The first enemy whose hit box the line from `from` to `to` passes through (the nearest one), or null. An enemy that cannot be hurt now (an empty hit box) is skipped.
func enemy_on_the_way(from: Vector2, to: Vector2) -> Node:
	var found: Node = null
	var nearest := INF
	for e in get_tree().get_nodes_in_group(Groups.ENEMIES):
		var box: Rect2 = e.hurtbox()
		if box.size == Vector2.ZERO:
			continue
		var entry := Geom.segment_entry(from, to, box.grow(HIT_MARGIN))
		if entry >= 0.0 and entry < nearest:
			nearest = entry
			found = e
	return found


## What the line from `from` to `to` runs into in the world (a wall, a floor, a crate): the ray's result (empty if nothing). The player who fired is not in the way.
func wall_on_the_way(from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, PhysicsLayers.WORLD)
	var own: Array[RID] = []
	for p in get_tree().get_nodes_in_group(Groups.PLAYER):
		own.append((p as CollisionObject2D).get_rid())
	query.exclude = own
	return get_world_2d().direct_space_state.intersect_ray(query)
