class_name DustPuff
extends Node2D
## A low puff of dust thrown up where something heavy lands on the floor (a body hitting the ground). It plays once and frees itself.
##
##   DustPuff.at(level_node, point)       # point: where it lands (world), the floor line

# PUFFS: how many dust clouds. More: a thicker puff.
const PUFFS := 7

# LIFE: seconds a cloud lives (it grows and fades in that time). Longer: a lingering cloud.
const LIFE := 0.7

# SPREAD: degrees either side of straight up the clouds fly (wide: they roll out along the floor more than they rise). 90 = flat along the floor both ways.
const SPREAD := 85.0

# SPEED: the slowest and the fastest cloud (px a second). Higher: it spreads wider.
const SPEED := Vector2(25.0, 85.0)

# SIZE: the smallest and the biggest cloud's size at birth, as a fraction of the picture, and GROWTH: what it is multiplied by from birth to the end of its life.
const SIZE := Vector2(0.18, 0.34)
const GROWTH := Vector2(0.6, 1.9)

# DRIFT: the pull on the clouds (px a second, per second): a little upwards, so they float up as they thin out.
const DRIFT := Vector2(0.0, -25.0)

# VARIANTS: how many smoke pictures there are to choose from (smoke_1 ...).
const VARIANTS := 3

# TINT: the colour of the dust at its thickest and the opacity it has then (it fades to nothing; the dust of a metal floor is grey-brown).
const TINT := Color(0.72, 0.68, 0.62, 0.55)


## A puff at `point` (world px) as a child of `parent`.
static func at(parent: Node, point: Vector2) -> DustPuff:
	var puff := DustPuff.new()
	parent.add_child(puff)
	puff.global_position = point
	puff.reset_physics_interpolation()
	puff._build()
	return puff


func _build() -> void:
	var dust := ParticlePreset.new()
	dust.texture = AssetPaths.effect("smoke_%d" % (randi() % VARIANTS + 1))
	dust.amount = PUFFS
	dust.lifetime = LIFE
	dust.explosiveness = 0.9
	dust.spread = SPREAD
	dust.speed_min = SPEED.x
	dust.speed_max = SPEED.y
	dust.gravity = DRIFT
	dust.scale_min = SIZE.x
	dust.scale_max = SIZE.y
	dust.grow = ParticlePreset.grow_curve(GROWTH.x, GROWTH.y)
	dust.random_angle = true
	dust.colors = ParticlePreset.fade_gradient([Color(TINT, 0.0), TINT, Color(TINT, 0.0)], [0.0, 0.2, 1.0])
	add_child(dust.build())
	get_tree().create_timer(LIFE * 1.2).timeout.connect(queue_free)
