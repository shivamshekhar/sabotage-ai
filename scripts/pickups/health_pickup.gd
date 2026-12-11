class_name HealthPickup
extends Token
## A health pickup: a coin like the Token (round, spinning, drawn in by the player when near) but red with a white cross (tools/art/generate_health_pickup.py). Touching it gives the player HEAL
## health points back. It is only wanted by a player who is hurt: one with a full bar walks past it (and it is not drawn in), so it is still there when they need it. Level puts HEALTH_PICKUPS
## of them in every level at random places (Level.place_health_pickups()), and a level designer can put one by hand (the "health_pickup" tile).
##
##   HealthPickup.lie_at(level, Vector2(700, 500))

# HEAL: the health points one gives back: 20, which is a fifth of a full bar (Player.MAX_HEALTH is 100). An absolute number, like every hit and every cost: change it here.
const HEAL := 20

# POPUP_COLOR: the colour of the "+20 HP" that floats up. RED_RIM / RED_RIDGE: the colours of the coin's rim and its milled edge when it turns (the Token's are green).
const HEALTH_POPUP_COLOR := Color(1.0, 0.55, 0.62)
const RED_RIM := Color(0.64, 0.14, 0.27)
const RED_RIDGE := Color(0.46, 0.07, 0.18)


## Put a health pickup that lies where it is, bobbing, at the world position `at` (the middle of the coin).
static func lie_at(parent: Node, at: Vector2) -> HealthPickup:
	var pickup := HealthPickup.new()
	pickup.position = at
	parent.add_child(pickup)
	return pickup


func _init() -> void:
	texture_name = "health_pickup"
	rim_color = RED_RIM
	ridge_color = RED_RIDGE


func _ready() -> void:
	super._ready()
	remove_from_group(Groups.TOKENS)             # (it is not money)
	add_to_group(Groups.HEALTH_PICKUPS)


func _wants(player: Player) -> bool:
	return player.health > 0 and player.health < player.max_health


func _collect(player: Player) -> void:
	if player.heal(HEAL) == 0:
		return                                       # (it was wanted a moment ago: the player was healed by something else in between)
	_collected = true
	remove_from_group(Groups.HEALTH_PICKUPS)
	ScorePopups.add_text("+%d HP" % HEAL, player.global_position + LIFE_POPUP_OFFSET, HEALTH_POPUP_COLOR)
	Sfx.play(get_tree(), Sfx.CONFIRM)
	queue_free()
