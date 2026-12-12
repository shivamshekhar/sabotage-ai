class_name Groups
extends RefCounted
## The names of the node groups the game uses to find things (get_nodes_in_group). Use these instead of writing the name as a string.

const PLAYER := &"player"
const ENEMIES := &"enemies"            # everything a thrown object, a missile or a laser can hurt: it has hurtbox() and take_hit()
const PITS := &"pits"
const PROJECTILES := &"projectiles"    # thrown objects in flight
const PLAYER_SHOTS := &"player_shots"  # every light attack of the player: it has position_after(), so that an enemy can dodge it
const LANDED_PROJECTILES := &"landed_projectiles"
const BOSS_BULLETS := &"boss_bullets"
const POWERUP_BOXES := &"powerup_boxes"
const TOKENS := &"tokens"                  # Tokens lying in the level (see Token)
const QUALITY_AWARE := &"quality_aware"    # what changes with the graphics quality tier: it has apply_quality(), called when the tier changes (see QualityTiers)
const HEALTH_PICKUPS := &"health_pickups"  # the health pickups lying in the level (see HealthPickup)
const SCORE_POPUPS := &"score_popups"    # the "+100" texts floating up
