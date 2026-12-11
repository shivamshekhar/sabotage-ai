class_name AIBro
extends CharacterBody2D
## The first enemy: an "AI Bro" (a zombie sprite). It paces back and forth around its home spot and never
## steps off a ledge. When the player comes close and the Bro is facing them, it chases: it climbs steps
## and ledges by jumping and hops over small gaps, but stops at any real drop (so it never walks into a
## deadly pit). Close up it hits the player (damage and a flinch). Thrown objects (Projectile) hurt it.
## Origin is at the feet, like the player.
##
## Cost per Bro is kept small so a level can hold many: the sensing (a couple of ray casts) runs only
## THINK_INTERVAL seconds apart, not every frame; Level puts Bros that are far from the player to sleep
## (see set_active()); and a dead Bro is removed from the tree and freed, leaving nothing behind.

signal defeated

# HEALTH: a Bro's health, in hit points.
# Higher: tougher Bros (more thrown objects to beat one). Lower: they fold quickly.
const HEALTH := 20

# CONTACT_DAMAGE: the hit points one hit from a Bro takes.
# Higher: Bros hurt more. The player is also invulnerable for Player.INVULN_TIME after any hit.
const CONTACT_DAMAGE := 10

# PATROL_SPEED / CHASE_SPEED: walking speed while pacing and while chasing, in pixels per second.
# Keep CHASE_SPEED below the player's Player.SPEED so the player can outrun a Bro.
const PATROL_SPEED := 90.0
const CHASE_SPEED := 170.0

# WALK_ACCELERATION: how fast (px per second, every second) a Bro speeds up and slows down on the ground. Higher: it starts and stops sharply; lower: it slides a longer way before it
# stops (it stops v * v / (2 * WALK_ACCELERATION) px after it decides to: 8 px from CHASE_SPEED).
const WALK_ACCELERATION := 1800.0

# JUMP_VELOCITY: upward speed of a Bro's jump (negative = up, like Player.JUMP_VELOCITY).
#     jump height = JUMP_VELOCITY^2 / (2 * GRAVITY)
# A Bro only jumps at obstacles lower than that height. Higher: it climbs taller steps.
const JUMP_VELOCITY := -720.0

# JUMP_COOLDOWN: seconds after a jump before the next one is allowed, so a Bro can't bounce up a wall.
const JUMP_COOLDOWN := 0.45

# PATROL_RADIUS: how far in pixels the Bro paces either side of its home spot (it also turns at any
# ledge edge or wall sooner). Higher: a longer beat. Lower: it shuffles on the spot.
const PATROL_RADIUS := 160.0

# SIGHT_RANGE: how far in pixels (horizontally) the Bro can notice the player, and only when it is
# facing them. SIGHT_HEIGHT: how far above or below its feet the player may be and still be noticed.
# Higher SIGHT_RANGE: it spots you from further away. Higher SIGHT_HEIGHT: it also sees you on nearby
# platforms.
const SIGHT_RANGE := 280.0
const SIGHT_HEIGHT := 150.0

# LOSE_RANGE: once chasing, the Bro gives up when the player is further than this many pixels away
# (or more than SIGHT_HEIGHT * 2 above or below), then walks back home. It should be larger than
# SIGHT_RANGE so a chase doesn't flicker on and off at the edge of sight.
const LOSE_RANGE := 420.0

# BITE_LINGER: seconds a Bro goes on biting (the picture of it chomping, see CharacterPoses "bite") after the player was last within its reach, so that it does not flicker between biting and
# standing while the player is only just in reach. A Bro on top of the player bites; the hit itself (CONTACT_DAMAGE) is made every hit_cooldown seconds as before.
const BITE_LINGER := 0.35

# HIT_RANGE: how close in pixels (horizontally, and within SIGHT_HEIGHT / 2 vertically) the player
# must be for the Bro to strike.
const HIT_RANGE := 75.0

# STRIKE_HEIGHT: how tall (px) the Bro's strike box is, measured up from its feet: it hits at the level of its legs and body, so a player whose body is entirely above this
# (feet more than STRIKE_HEIGHT above the Bro's feet) is over it and safe. A full jump rises 144 px. Lower: a lower jump clears it. See strike_box().
const STRIKE_HEIGHT := 60.0

# HIT_COOLDOWN: seconds between a Bro's strikes. Higher: slower attacker.
const HIT_COOLDOWN := 0.9

# EDGE_PROBE: how far ahead in pixels the Bro looks for floor. DROP_LIMIT: how far below its feet that floor
# may be for it to count as ground (a step down is fine, a deeper drop is a ledge). No ground ahead
# means a patrolling Bro turns round and a chasing one stops (or jumps, see GAP_JUMP_REACH).
const EDGE_PROBE := 50.0
const DROP_LIMIT := 90.0

# GAP_JUMP_REACH: while chasing, if the ground ahead ends, the Bro jumps only when there is floor this far
# ahead (in pixels) to land on. It must be less than a jump can carry at CHASE_SPEED:
#     jump carry = CHASE_SPEED * 2 * |JUMP_VELOCITY| / GRAVITY
# so only narrow gaps are hopped; a deadly pit is far too wide, and the Bro stops at its edge instead.
const GAP_JUMP_REACH := 115.0

# SEPARATION_RADIUS: Bros closer than this many pixels to each other (horizontally, and within a body height
# vertically) push each other apart so a crowd never piles up into one sprite. SEPARATION_SPEED is how fast,
# in pixels per second, a Bro drifts away from each close neighbour. Higher radius: a looser crowd. Higher
# speed: they spring apart harder (keep it well below CHASE_SPEED).
const SEPARATION_RADIUS := 72.0
const SEPARATION_SPEED := 110.0

# MIN_GAP: the closest two Bros on the same level may stand, in pixels. The gentle push above can be cancelled out when several Bros
# crowd together, so as a last resort the Bro with the higher id is moved sideways just far enough to restore this gap.
const MIN_GAP := 26.0

# STANDOFF_MIN / STANDOFF_MAX: each chasing Bro stops a random distance (a fraction of HIT_RANGE, between
# these two) in front of the player, so several chasers line up at different spots instead of all
# standing on the same pixel.
const STANDOFF_MIN := 0.25
const STANDOFF_MAX := 0.8

# WALL_PROBE: how far ahead in pixels the Bro looks for a wall or step blocking its way.
const WALL_PROBE := 30.0

# THINK_INTERVAL: seconds between the Bro's sensing steps (ground ahead, wall ahead, where the player is).
# Movement still updates every frame from the latest result. Higher: cheaper, but slower to react.
# Lower: sharper reactions, more ray casts per second.
const THINK_INTERVAL := 0.1

# GRAVITY: downward acceleration, in pixels per second squared (same feel as the player's).
const GRAVITY := 2000.0

# BODY_SIZE: the Bro's hitbox in pixels (feet at the node's origin).
const BODY_SIZE := Vector2(56, 120)

# DISPLAY_NAME: the name shown above the Bro's health bar.
const DISPLAY_NAME := "AI Bro"

# BAR_OFFSET: where the health bar sits relative to the feet (negative y = above).
const BAR_OFFSET := Vector2(0, -140)

# HURT_KNOCKBACK: sideways speed in pixels per second when a thrown object lands, away from it (only
# if there is ground to be pushed onto: a Bro is never knocked off a ledge).
const HURT_KNOCKBACK := 220.0

# HURT_TIME / HURT_BLINK_TIME: seconds it flinches, and blinks, when it is hurt.
const HURT_TIME := 0.25
const HURT_BLINK_TIME := 0.3

enum State { PATROL, CHASE, RETURN }

var max_health := 0
var health := 0

# The values below start as the constants above and may be changed for one Bro by a level file (see configure()).
var base_health := HEALTH
var damage := CONTACT_DAMAGE
var patrol_speed := PATROL_SPEED
var chase_speed := CHASE_SPEED
var jump_speed := JUMP_VELOCITY
var patrol_radius := PATROL_RADIUS
var sight_range := SIGHT_RANGE
var sight_height := SIGHT_HEIGHT
var lose_range := LOSE_RANGE
var hit_range := HIT_RANGE
var hit_cooldown := HIT_COOLDOWN
## The name shown above the health bar.
var display_name := DISPLAY_NAME
var state := State.PATROL

var _home_x := 0.0
var _dir := 1
var _hit_timer := 0.0
var _hurt_timer := 0.0
var _bite_timer := 0.0          # seconds the Bro goes on biting after the player was last within its reach (see BITE_LINGER)
var _jump_timer := 0.0
var _think_timer := 0.0
var _visuals: PlayerSprite
var _bar: HealthBar
var _dead := false
var _active := true
var _player: Player
var _ground_ahead := true     # sensing results, refreshed every THINK_INTERVAL
var _wall_ahead := false
var _can_climb := false
var _can_hop_gap := false
var _sees_player := false
var _lost_player := false
var _player_above := false
var _standoff := 0.5          # this Bro's own stopping distance, as a fraction of HIT_RANGE
var _separation := 0.0        # -1 to 1: which way, and how strongly, close neighbours push this Bro


## Contact damage in health points (see CONTACT_DAMAGE).
static func contact_damage() -> int:
	return CONTACT_DAMAGE


## Maximum health in health points (see HEALTH).
static func starting_health() -> int:
	return HEALTH


## Change this Bro's values from a level file entry: `values` uses the keys of the catalog entry "ai_bro".
func configure(values: Dictionary, label: String = "") -> void:
	if label != "":
		display_name = label
	base_health = int(values.get("health", base_health))
	damage = int(values.get("damage", damage))
	patrol_speed = float(values.get("patrol_speed", patrol_speed))
	chase_speed = float(values.get("chase_speed", chase_speed))
	jump_speed = float(values.get("jump_velocity", jump_speed))
	patrol_radius = float(values.get("patrol_radius", patrol_radius))
	sight_range = float(values.get("sight_range", sight_range))
	sight_height = float(values.get("sight_height", sight_height))
	lose_range = float(values.get("lose_range", lose_range))
	hit_range = float(values.get("hit_range", hit_range))
	hit_cooldown = float(values.get("hit_cooldown", hit_cooldown))


func _ready() -> void:
	max_health = maxi(1, base_health)
	health = max_health
	_home_x = global_position.x
	_dir = 1 if randf() < 0.5 else -1
	_think_timer = randf() * THINK_INTERVAL   # spread the sensing of many Bros over different frames
	_standoff = randf_range(STANDOFF_MIN, STANDOFF_MAX)
	name = "AIBro"
	z_index = 1
	add_to_group(Groups.ENEMIES)
	collision_layer = PhysicsLayers.ENEMY
	collision_mask = PhysicsLayers.FLOOR
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = BODY_SIZE
	shape.shape = rect
	shape.position = Vector2(0, -BODY_SIZE.y / 2.0)
	add_child(shape)
	_visuals = PlayerSprite.new()
	_visuals.character = "zombie"
	add_child(_visuals)
	_bar = HealthBar.new()
	_bar.position = BAR_OFFSET
	_bar.set_title(display_name)
	_bar.z_index = 12     # (above a vehicle the player may be in, so the name and the health stay readable)
	add_child(_bar)
	_bar.set_ratio(1.0)


## The Bro's hit box in world coordinates (what thrown objects are tested against).
func hurtbox() -> Rect2:
	return Rect2(global_position + Vector2(-BODY_SIZE.x / 2.0, -BODY_SIZE.y), BODY_SIZE)


## Wake or put to sleep. A sleeping Bro does no thinking and no physics at all (Level does this for Bros
## far from the player, so only nearby ones cost anything).
func set_active(value: bool) -> void:
	if value == _active or _dead:
		return
	_active = value
	set_physics_process(value)
	if not value:
		velocity = Vector2.ZERO


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_hit_timer = maxf(0.0, _hit_timer - delta)
	_hurt_timer = maxf(0.0, _hurt_timer - delta)
	_bite_timer = maxf(0.0, _bite_timer - delta)
	_jump_timer = maxf(0.0, _jump_timer - delta)
	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = THINK_INTERVAL
		_sense()

	match state:
		State.PATROL:
			_patrol()
		State.CHASE:
			_chase()
		State.RETURN:
			_return_home()

	if not is_on_floor():
		velocity.y += GRAVITY * LevelData.gravity_scale * delta
	move_and_slide()

	_keep_gap()
	if _player != null and _in_reach(_player):
		_bite_timer = BITE_LINGER
		if _hit_timer <= 0.0:
			_strike(_player)
	if global_position.y > 20000.0:
		_die()

	var pose := &"idle"
	if _hurt_timer > 0.0:
		pose = &"hurt"
	elif _bite_timer > 0.0 and is_on_floor():
		pose = &"bite"
	elif not is_on_floor():
		pose = &"fall"
	elif absf(velocity.x) > 20.0:
		pose = &"walk"
	_visuals.update_pose(pose, _dir, delta)


# ---------- sensing (every THINK_INTERVAL) ----------

func _sense() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(Groups.PLAYER) as Player
		if _player != null:
			add_collision_exception_with(_player)   # the player and the Bro walk through each other; it hurts by touch
	_sees_player = false
	_lost_player = true
	_player_above = false
	if _player != null:
		var dx := _player.global_position.x - global_position.x
		var dy := _player.global_position.y - global_position.y
		_sees_player = absf(dx) <= sight_range and absf(dy) <= sight_height and signf(dx) == float(_dir)
		_lost_player = absf(dx) > lose_range or absf(dy) > sight_height * 2.0
		# the player is on a ledge above: the Bro hops up to them. Not while they are only in the air (jumping over it): it would leap up and strike them in mid-jump
		_player_above = dy < -60.0 and absf(dx) < hit_range * 2.0 and _player.is_on_floor()
	if state == State.PATROL and _sees_player:
		state = State.CHASE
	elif state == State.CHASE and _lost_player:
		state = State.RETURN
	elif state == State.RETURN and _sees_player:
		state = State.CHASE
	_separation = _neighbour_push()
	if _separation != 0.0 and is_on_floor() and not _floor_ahead(1 if _separation > 0.0 else -1, EDGE_PROBE, DROP_LIMIT):
		_separation = 0.0   # never pushed off a ledge by a neighbour
	# Sensing ahead is only needed while walking on the floor.
	if is_on_floor():
		var heading := _dir
		if state == State.CHASE and _player != null:
			heading = 1 if _player.global_position.x > global_position.x else -1
		_wall_ahead = _blocked_at(heading, 20.0)
		_ground_ahead = _wall_ahead or _floor_ahead(heading, EDGE_PROBE, DROP_LIMIT)   # a wall ahead is not a ledge
		_can_climb = _wall_ahead and not _blocked_at(heading, jump_speed * jump_speed / (2.0 * GRAVITY) - 10.0)
		_can_hop_gap = not _ground_ahead and _floor_ahead(heading, GAP_JUMP_REACH, DROP_LIMIT)


## Step sideways, if needed, so no other Bro on the same level is closer than MIN_GAP (only the Bro with the higher id moves, so a pair
## is never moved twice). It never walks into a wall or off a ledge to do it.
func _keep_gap() -> void:
	for other in get_tree().get_nodes_in_group(Groups.ENEMIES):
		if other == self or not other is AIBro or other.get_instance_id() > get_instance_id():
			continue
		var dx: float = global_position.x - other.global_position.x
		if absf(dx) >= MIN_GAP or absf(global_position.y - other.global_position.y) >= BODY_SIZE.y / 2.0:
			continue
		var away := 1 if dx >= 0.0 else -1
		if not _floor_ahead(away, MIN_GAP, DROP_LIMIT):
			away = -away     # not off a ledge: the other way
		move_and_collide(Vector2(away * (MIN_GAP - absf(dx)), 0.0))


## Which way close neighbours push this Bro: the sum of the directions away from each Bro within
## SEPARATION_RADIUS, limited to -1..1. Two Bros on exactly the same spot are split by their instance ids.
func _neighbour_push() -> float:
	var push := 0.0
	for other in get_tree().get_nodes_in_group(Groups.ENEMIES):
		if other == self or not other is AIBro:
			continue   # only other Bros crowd a Bro
		var dx: float = global_position.x - other.global_position.x
		if absf(dx) >= SEPARATION_RADIUS or absf(global_position.y - other.global_position.y) >= BODY_SIZE.y:
			continue
		var away := signf(dx)
		if away == 0.0:
			away = 1.0 if get_instance_id() > other.get_instance_id() else -1.0
		push += away * (1.0 - absf(dx) / SEPARATION_RADIUS * 0.3)
	return clampf(push, -1.0, 1.0)


# ---------- behaviour (every frame, from the latest sensing) ----------

func _patrol() -> void:
	if absf(global_position.x - _home_x) >= patrol_radius:
		_dir = -1 if global_position.x > _home_x else 1   # past the edge of the beat: head back
	elif is_on_wall() or _wall_ahead or not _ground_ahead:
		_dir = -_dir                                     # a ledge or a wall: turn round
		_wall_ahead = false
		_ground_ahead = true
	_walk(_dir * patrol_speed)


func _chase() -> void:
	if _player == null:
		state = State.RETURN
		return
	_dir = 1 if _player.global_position.x > global_position.x else -1
	var gap := absf(_player.global_position.x - global_position.x)
	if gap < hit_range * _standoff + _body_extra(_player):
		_walk(0.0)
		if _player_above and is_on_floor():
			_jump()   # the player is on a ledge above: try to hop up to them
		return
	if is_on_floor():
		if not _ground_ahead:
			if _can_hop_gap:
				_jump()
				_walk(_dir * chase_speed)
			else:
				_walk(0.0)   # a real drop (or a deadly pit): stop at the edge
			return
		if _wall_ahead:
			if _can_climb:
				_jump()
			else:
				_walk(0.0)   # too tall to climb
				return
	_walk(_dir * chase_speed)


func _return_home() -> void:
	if absf(global_position.x - _home_x) < patrol_radius * 0.5:
		state = State.PATROL
		return
	_dir = -1 if global_position.x > _home_x else 1
	if not _ground_ahead or _wall_ahead:
		state = State.PATROL
		_home_x = global_position.x   # can't get back: make this the new home
		return
	_walk(_dir * patrol_speed)


func _jump() -> void:
	if is_on_floor() and _jump_timer <= 0.0:
		velocity.y = jump_speed
		_jump_timer = JUMP_COOLDOWN


func _walk(speed: float) -> void:
	speed += _separation * SEPARATION_SPEED   # drift away from close neighbours
	velocity.x = move_toward(velocity.x, speed, WALK_ACCELERATION * get_physics_process_delta_time())


## The box the Bro strikes inside, in world pixels: STRIKE_HEIGHT tall from its feet, and wide enough that a normal player's body touches it when their middle is hit_range
## away (so the Bro still stops and strikes at the same distance, see _chase()).
func strike_box() -> Rect2:
	var half := maxf(0.0, hit_range - Player.BODY_SIZE.x / 2.0)
	return Rect2(global_position + Vector2(-half, -STRIKE_HEIGHT), Vector2(half * 2.0, STRIKE_HEIGHT))


## True if the Bro can strike the player now: their body box (a vehicle's is bigger) overlaps the Bro's strike box. It is the same test everywhere: a player who has jumped
## clear of the strike box (or is further away than its reach) is not hit.
func _in_reach(player: Player) -> bool:
	return strike_box().intersects(player.body_box())


## How much wider than the normal player the thing the Bro is after is, on each side (a vehicle's chassis): the Bro stops and strikes at the edge
## of the body, not in the middle of it.
func _body_extra(player: Player) -> float:
	return maxf(0.0, player.half_width() - Player.BODY_SIZE.x * 0.5)


## True if there is floor within `depth` pixels below the spot `ahead` pixels in front of the feet.
func _floor_ahead(dir: int, ahead: float, depth: float) -> bool:
	var from := global_position + Vector2(dir * ahead, -10.0)
	var to := from + Vector2(0.0, depth + 10.0)
	var query := PhysicsRayQueryParameters2D.create(from, to, PhysicsLayers.FLOOR)
	_ignore_player(query)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## True if solid ground (not a one-way ledge) blocks the way `height` pixels above the feet, WALL_PROBE ahead.
func _blocked_at(dir: int, height: float) -> bool:
	var from := global_position + Vector2(0.0, -height)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(dir * (BODY_SIZE.x / 2.0 + WALL_PROBE), 0.0), PhysicsLayers.WORLD)
	_ignore_player(query)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## The player shares the world layer, so sensing rays must not mistake them for a wall or floor.
func _ignore_player(query: PhysicsRayQueryParameters2D) -> void:
	if _player != null and is_instance_valid(_player):
		query.exclude = [_player.get_rid()]


func _strike(player: Player) -> void:
	_hit_timer = hit_cooldown
	_dir = 1 if player.global_position.x > global_position.x else -1
	player.take_damage(damage, global_position.x)   # the player may be invulnerable: then nothing happens


# ---------- being hurt ----------

## A hit (a thrown object, the laser, a missile). `damage` is how many hit points it takes; `from_x` is where it hit.
func take_hit(damage: int, from_x: float = NAN) -> void:
	if _dead:
		return
	_lose(damage)
	if not is_nan(from_x):
		var push := 1 if global_position.x > from_x else -1
		if _floor_ahead(push, EDGE_PROBE, DROP_LIMIT):   # never knocked off a ledge
			velocity.x = HURT_KNOCKBACK * push
	_flinch()
	_die_if_spent()


## Health drained away a little at a time (a held stream): it flinches now and then, and is not pushed (a push every step would throw it out of the stream).
func take_drain(points: int, _from_x: float = NAN) -> void:
	if _dead:
		return
	_lose(points)
	if _hurt_timer <= 0.0:
		_flinch()
	_die_if_spent()


## Take health off; being hurt gets its attention, even from behind.
func _lose(points: int) -> void:
	if DebugOptions.one_hit_kills():
		points = max_health
	health = maxi(0, health - points)
	_bar.set_ratio(float(health) / max_health)
	if state != State.CHASE:
		state = State.CHASE


func _flinch() -> void:
	_hurt_timer = HURT_TIME
	_visuals.flinch(_dir)
	_visuals.blink(HURT_BLINK_TIME)


func _die_if_spent() -> void:
	if health == 0:
		GameStats.add_score(GameStats.KILL_SCORE, global_position + Vector2(0.0, -150.0))   # (above its head)
		_die()


## Fell into a deadly pit (see PitHazard): all health is lost.
func fall_in_pit() -> void:
	health = 0
	_bar.set_ratio(0.0)
	_die()


## Remove the Bro: out of the "enemies" group and the physics world at once, then fade and free. Nothing
## else holds a reference to it, so it is garbage collected as soon as the node is freed.
func _die() -> void:
	if _dead:
		return
	_dead = true
	Token.drop(get_parent(), global_position - Vector2(0.0, BODY_SIZE.y / 2.0), Token.PER_BRO)       # (a defeated Bro drops Tokens)
	defeated.emit()
	remove_from_group(Groups.ENEMIES)
	collision_layer = 0
	collision_mask = 0
	set_physics_process(false)
	_player = null
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)
