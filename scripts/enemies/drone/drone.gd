class_name Drone
extends CharacterBody2D
## A searcher drone: it hovers back and forth around its home spot in the air, shining a searchlight below that goes off and on at a fixed interval. At each end of its beat it
## glances to either side before it turns back. While it searches its lamps are orange and blink slowly. When the player comes into the light (or hits it), the lamps turn red
## and blink fast: it starts to charge its laser at once, on the move, chasing them until it holds itself level with their head a little way off (close enough to be hit), and fires
## after CHARGE_TIME; and it hops up or down out of the way of a throw it sees coming (not more often than DODGE_COOLDOWN). It gives up when the player gets far away or stays out of sight, and flies home to search again. Its four skins (see DroneSkin) behave alike.
## Its position is the middle of its body.
##
## Like the AI Bro it is in the "enemies" group (hurtbox(), take_hit()), sleeps when far from the player (set_active()) and drops Tokens when it is destroyed. It flies, so
## pits do not harm it.

signal defeated
signal fired

# HEALTH: the drone's health in hit points: 15, three quarters of an AI Bro's (20): a thrown object (10) leaves it hanging on, a second destroys it (an absolute number, not a share: change it here and in the registry).
const HEALTH := 15

# LASER_DAMAGE: the hit points one laser hit takes. Higher: it hurts more.
const LASER_DAMAGE := 10

# BODY_SIZE: the drone's size and hit box (px): as wide as an AI Bro, half its height.
const BODY_SIZE := Vector2(76, 54)

# PATROL_RADIUS: how far (px) either side of its home it hovers; it turns sooner at a wall. PATROL_SPEED / CHASE_SPEED: flying speed (px per second); keep the chase slower than
# the player's Player.SPEED, so they can get away or close in. ACCELERATION: how fast it speeds up and slows down (px per second, every second).
const PATROL_RADIUS := 160.0
const PATROL_SPEED := 70.0
const CHASE_SPEED := 230.0
const ACCELERATION := 700.0

# BOB_HEIGHT / BOB_RATE: the gentle rise and fall while it hovers (px, radians per second). TILT: how far (radians) it leans into its movement at full chase speed.
const BOB_HEIGHT := 5.0
const BOB_RATE := 2.6
const TILT := 0.16

# LOOK_TIME: seconds of each glance (one to either side) before it turns back. LOOK_TURRET: how far (radians) the searchlight swings with the glance.
const LOOK_TIME := 0.55
const LOOK_TURRET := 0.32

# LIGHT_ON_TIME / LIGHT_OFF_TIME: seconds the searchlight is on, then off. While it is off the player can slip past under it.
const LIGHT_ON_TIME := 2.0
const LIGHT_OFF_TIME := 1.0

# DETECT_MARGIN: how close (px) to the light counts as being seen.
const DETECT_MARGIN := 10.0

# STANDOFF: how far (px, sideways) from the player it holds itself while attacking: near enough to be hit by a thrown object. STANDOFF_SLACK: how far off that spot it may be
# before it bothers to move.
const STANDOFF := 150.0
const STANDOFF_SLACK := 16.0

# HEAD_HEIGHT: where the middle of the hero's head is drawn, as a share of their body height above their feet: the drone comes level with it.
const HEAD_HEIGHT := 0.58

# LASER_RANGE: how far (px) the laser reaches from the muzzle (about five tiles). It charges as soon as the player is within it, still flying.
const LASER_RANGE := 340.0

# CHARGE_TIME: seconds the laser charges before it fires. AIM_LOCK_TIME: how far into the charge the turret stops following the player, so that a quick player can dodge.
# FIRE_TIME: seconds it holds still as it fires. COOLDOWN: seconds before it can charge again.
const CHARGE_TIME := 0.5
const AIM_LOCK_TIME := 0.35
const FIRE_TIME := LaserShot.LIFE
const COOLDOWN := 1.4

# BURN_DEPTH: how far (px) past the edge of the player's hit box the beam reaches when it strikes them, so that it ends on the figure and not in the air just outside it.
const BURN_DEPTH := 18.0

# DODGE_SPEED / DODGE_TIME: the hop out of a shot's way: how fast (px per second) and for how long (seconds). DODGE_COOLDOWN: seconds before it can hop again, so a second throw
# soon after the first lands. DODGE_LOOKAHEAD: how far ahead (seconds) it sees a shot coming; DODGE_STEPS: how many points of the shot's path it looks at in that time.
# DODGE_MARGIN: how far (px) round its hit box a shot's path still counts as coming at it.
const DODGE_SPEED := 380.0
const DODGE_TIME := 0.2
# DODGE_CARRY: the share of the hop's speed it keeps when the hop ends (0: stops dead, 1: drifts on a long way).
const DODGE_CARRY := 0.25
const DODGE_COOLDOWN := 3.0
const DODGE_LOOKAHEAD := 0.27
const DODGE_STEPS := 6
const DODGE_MARGIN := 18.0

# TURRET_RISE: how far (radians) above level the turret can aim; below it, any angle.
const TURRET_RISE := 0.35

# TURRET_SPEED: how fast (radians per second) the turret turns.
const TURRET_SPEED := 8.0

# LOSE_RANGE: the player further than this (px) is lost at once. LOSE_TIME: seconds out of sight (behind a wall) before it gives up.
const LOSE_RANGE := 520.0
const LOSE_TIME := 3.0

# STUCK_TIME: seconds of flying home without getting any nearer before it makes where it is its new home.
const STUCK_TIME := 1.5

# HURT_KNOCKBACK: the speed (px per second) a hit pushes it away at.
const HURT_KNOCKBACK := 260.0

# SEPARATION_RADIUS / SEPARATION_SPEED: drones closer than this (px) drift apart at up to this speed, so they never fly as one.
const SEPARATION_RADIUS := 90.0
const SEPARATION_SPEED := 90.0

# EXPLOSION_STRENGTH: the size of the blast when it is destroyed. TOKENS: how many Tokens it drops.
const EXPLOSION_STRENGTH := 0.4
const TOKENS := Token.PER_BRO

# SCORE_LIFT: how far (px) above the drone the points float up from.
const SCORE_LIFT := 50.0

# DISPLAY_NAME: the name above its health bar. BAR_OFFSET: where the bar sits, from the middle of the drone.
const DISPLAY_NAME := "Searcher Drone"
const BAR_OFFSET := Vector2(0, -48)

# SOUND_VOLUME: how loud (decibels against the file) its alarm and its laser are.
const SOUND_VOLUME := -6.0

# DOWN: the turret's angle when it points straight down.
const DOWN := PI / 2.0

enum State { PATROL, LOOK, CHASE, CHARGE, FIRE, RETURN }

var skin_id := "saucer"
var max_health := 0
var health := 0
var state := State.PATROL
var display_name := DISPLAY_NAME

# The values below start as the constants above and may be changed for one drone by a level file (see configure()).
var base_health := HEALTH
var damage := LASER_DAMAGE
var patrol_radius := PATROL_RADIUS
var patrol_speed := PATROL_SPEED
var chase_speed := CHASE_SPEED
var light_on_time := LIGHT_ON_TIME
var light_off_time := LIGHT_OFF_TIME
var laser_range := LASER_RANGE

var visual: DroneVisual

var _home := Vector2.ZERO
var _dir := 1
var _timer := 0.0              # time spent in the current glance, charge or shot
var _cooldown := 0.0
var _aim := PI / 2.0           # where in the world the turret points while it attacks
var _dodging := 0.0            # seconds of the hop left
var _dodge_dir := 0.0          # -1 up, 1 down
var _dodge_cooldown := 0.0
var _light_clock := 0.0
var _unseen := 0.0
var _stuck := 0.0
var _home_distance := INF
var _bob_clock := 0.0
var _bar: HealthBar
var _player: Player
var _dead := false
var _active := true


## Maximum health in health points (see HEALTH).
static func starting_health() -> int:
	return HEALTH


## What one laser hit takes, in health points (see LASER_DAMAGE).
static func laser_damage() -> int:
	return LASER_DAMAGE


## Change this drone's values from a level file entry: `values` uses the keys of its tile registry entry.
func configure(values: Dictionary, label: String = "") -> void:
	if label != "":
		display_name = label
	base_health = int(values.get("health", base_health))
	damage = int(values.get("damage", damage))
	patrol_radius = float(values.get("patrol_radius", patrol_radius))
	patrol_speed = float(values.get("patrol_speed", patrol_speed))
	chase_speed = float(values.get("chase_speed", chase_speed))
	light_on_time = float(values.get("light_on_time", light_on_time))
	light_off_time = float(values.get("light_off_time", light_off_time))
	laser_range = float(values.get("laser_range", laser_range))


func _ready() -> void:
	max_health = maxi(1, base_health)
	health = max_health
	_home = global_position
	_dir = 1 if randf() < 0.5 else -1
	_light_clock = randf() * (light_on_time + light_off_time)    # drones do not all blink as one
	_bob_clock = randf() * TAU
	name = "Drone"
	z_index = 2
	add_to_group(Groups.ENEMIES)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = PhysicsLayers.ENEMY
	collision_mask = PhysicsLayers.WORLD
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = BODY_SIZE
	shape.shape = rect
	add_child(shape)
	visual = DroneVisual.new()
	add_child(visual)
	visual.setup(DroneSkin.of(skin_id))
	_bar = HealthBar.new()
	_bar.position = BAR_OFFSET
	_bar.set_title(display_name)
	_bar.z_index = 12
	add_child(_bar)
	_bar.set_ratio(1.0)


## The drone's hit box in world coordinates (what thrown objects are tested against).
func hurtbox() -> Rect2:
	return Rect2(visual.global_position - BODY_SIZE / 2.0, BODY_SIZE)


## Wake or put to sleep (Level does this for enemies far from the player).
func set_active(value: bool) -> void:
	if value == _active or _dead:
		return
	_active = value
	set_physics_process(value)
	visual.process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	if not value:
		velocity = Vector2.ZERO


## True once it has spotted the player and until it gives up.
func is_alarmed() -> bool:
	return state == State.CHASE or state == State.CHARGE or state == State.FIRE


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_find_player()
	_cooldown = maxf(0.0, _cooldown - delta)
	_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)
	if is_alarmed():
		_watch_player(delta)

	var wanted := Vector2.ZERO
	match state:
		State.PATROL:
			wanted = _patrol()
		State.LOOK:
			_glance(delta)
		State.CHASE:
			wanted = _chase()
		State.CHARGE:
			wanted = _chase()                 # it keeps coming while the laser charges
			_charge(delta)
		State.FIRE:
			_cool_after_shot(delta)
		State.RETURN:
			wanted = _return_home(delta)

	wanted += _separation()
	velocity = velocity.move_toward(wanted, ACCELERATION * delta)
	if state == State.CHASE or state == State.CHARGE:
		_look_out()
	if state == State.FIRE:
		velocity = Vector2.ZERO               # still for the instant of the shot, so that the beam stays where it was aimed
	elif _dodging > 0.0:
		_dodging -= delta
		velocity.y = _dodge_dir * DODGE_SPEED
		if _dodging <= 0.0:
			velocity.y *= DODGE_CARRY         # it checks itself at the end of the hop, instead of drifting on
	move_and_slide()
	_hover(delta)
	_search_light(delta)


func _find_player() -> void:
	if _player != null and is_instance_valid(_player):
		return
	_player = get_tree().get_first_node_in_group(Groups.PLAYER) as Player
	if _player != null:
		add_collision_exception_with(_player)       # it flies past the player; only its laser hurts
		_player.died.connect(func(_cause: String) -> void: _give_up())


# ---------- searching ----------

func _patrol() -> Vector2:
	var past := absf(global_position.x - _home.x) >= patrol_radius and signf(global_position.x - _home.x) == float(_dir)
	# (a wall only ends the beat if it is in the way: one it rests against after turning away from it is not, or the drone would glance and turn on the spot for ever)
	var blocked := is_on_wall() and get_wall_normal().x * float(_dir) < 0.0
	if past or blocked:
		state = State.LOOK
		_timer = 0.0
		return Vector2.ZERO
	visual.look(_dir * 0.4)
	visual.aim_turret(move_toward(visual.turret_angle(), DOWN, TURRET_SPEED * get_physics_process_delta_time()))
	return Vector2(_dir * patrol_speed, (_home.y - global_position.y) * 2.0)


## At the end of the beat: a look one way (the way it was going), a look the other, then it turns back.
func _glance(delta: float) -> void:
	_timer += delta
	var side := float(_dir) if _timer < LOOK_TIME else -float(_dir)
	visual.look(side)
	visual.aim_turret(move_toward(visual.turret_angle(), DOWN - side * LOOK_TURRET, TURRET_SPEED * 0.3 * delta))
	if _timer >= LOOK_TIME * 2.0:
		_dir = -_dir
		state = State.PATROL


## The searchlight blinks off and on while it searches, and anyone it falls on is spotted.
func _search_light(delta: float) -> void:
	if is_alarmed():
		visual.cone.switch_off()
		return
	_light_clock += delta
	if fposmod(_light_clock, light_on_time + light_off_time) >= light_on_time:
		visual.cone.switch_off()
		return
	var ignore: Array[RID] = []
	if _player != null:
		ignore.append(_player.get_rid())
	visual.cone.shine(visual.to_global(visual.muzzle()), visual.turret_angle() + visual.rotation, ignore)
	if _player != null and visual.cone.touches(_player.body_box().grow(DETECT_MARGIN)):
		_spot()


func _spot() -> void:
	if is_alarmed() or _dead:
		return
	state = State.CHASE
	_unseen = 0.0
	_aim = visual.turret_angle() + visual.rotation
	visual.set_alert(true)
	visual.cone.switch_off()
	Sfx.play(get_tree(), Sfx.DRONE_ALERT, SOUND_VOLUME)


func _give_up() -> void:
	if not is_alarmed():
		return
	state = State.RETURN
	_stuck = 0.0
	_home_distance = INF
	visual.set_alert(false)
	visual.set_charge(0.0)


func _return_home(delta: float) -> Vector2:
	var way := _home - global_position
	if way.length() < STANDOFF_SLACK:
		state = State.PATROL
		return Vector2.ZERO
	if way.length() < _home_distance - 1.0:
		_home_distance = way.length()
		_stuck = 0.0
	else:
		_stuck += delta
		if _stuck > STUCK_TIME:
			_home = global_position          # something is in the way: search from here
			state = State.PATROL
	if absf(way.x) > 4.0:
		_dir = 1 if way.x > 0.0 else -1
	visual.look(_dir * 0.4)
	visual.aim_turret(move_toward(visual.turret_angle(), DOWN, TURRET_SPEED * delta))
	return way.normalized() * minf(patrol_speed * 2.0, way.length() * 3.0)


# ---------- attacking ----------

## Where on the player the laser is aimed: the middle of their body.
func _target() -> Vector2:
	return _player.body_box().get_center()


## The turret's pivot in the world.
func _pivot() -> Vector2:
	return visual.to_global(DroneSkin.of(skin_id).pivot)


## The angle the turret takes to point at `at`, kept within what it can reach: from -TURRET_RISE round underneath to PI + TURRET_RISE, so that it always turns below the drone.
func _angle_to(at: Vector2) -> float:
	var angle := (at - _pivot()).angle()
	if angle < -DOWN:
		return minf(angle + TAU, PI + TURRET_RISE)          # up and to the left
	return maxf(angle, -TURRET_RISE)


func _sees_player() -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, _target(), PhysicsLayers.WORLD)
	query.exclude = [_player.get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _watch_player(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_give_up()
		return
	_unseen = 0.0 if _sees_player() else _unseen + delta
	if global_position.distance_to(_target()) > LOSE_RANGE or _unseen > LOSE_TIME:
		_give_up()
		return
	visual.look(clampf((_target().x - global_position.x) / STANDOFF, -1.0, 1.0))


## The spot to attack from: level with the player's head, STANDOFF to the side the drone is already on.
func _attack_spot() -> Vector2:
	var side := signf(global_position.x - _player.global_position.x)
	if side == 0.0:
		side = -float(_player.facing())
	var head := _player.global_position.y - _player.body_box().size.y * HEAD_HEIGHT
	return Vector2(_player.global_position.x + side * (STANDOFF + _player.half_width() - Player.BODY_SIZE.x / 2.0), head)


func _chase() -> Vector2:
	if _player == null:
		return Vector2.ZERO
	var way := _attack_spot() - global_position
	if state == State.CHASE:
		_track(get_physics_process_delta_time())
		if _cooldown <= 0.0 and _sees_player() and _pivot().distance_to(_target()) <= laser_range * 0.95:
			state = State.CHARGE
			_timer = 0.0
	if _unseen > 0.0:
		way = _target() - global_position          # behind something: come closer
	if way.length() < STANDOFF_SLACK:
		return Vector2.ZERO
	return way.normalized() * minf(chase_speed, way.length() * 4.0)


## Turn the turret's aim towards the player.
func _track(delta: float) -> void:
	_aim = move_toward(_aim, _angle_to(_target()), TURRET_SPEED * delta)
	visual.aim_turret(_aim - visual.rotation)


# ---------- dodging ----------

## Hop out of the way if one of the player's shots is about to reach it.
func _look_out() -> void:
	if _dodge_cooldown > 0.0:
		return
	var box := hurtbox().grow(DODGE_MARGIN)
	for shot in get_tree().get_nodes_in_group(Groups.PLAYER_SHOTS):
		var from: Vector2 = shot.position_after(0.0)
		for step in range(1, DODGE_STEPS + 1):
			var to: Vector2 = shot.position_after(DODGE_LOOKAHEAD * step / DODGE_STEPS)
			if from == Vector2.INF or to == Vector2.INF:
				break
			var entry := Geom.segment_entry(from, to, box)
			if entry >= 0.0:
				_dodge(from.lerp(to, entry).y)
				return
			from = to


## Away from a shot that arrives at height `shot_y`: down from a high one, up from a low one, the other way if something is there.
func _dodge(shot_y: float) -> void:
	_dodge_dir = 1.0 if shot_y < visual.global_position.y else -1.0
	var hop := Vector2(0.0, _dodge_dir * DODGE_SPEED * DODGE_TIME)
	if test_move(global_transform, hop):
		_dodge_dir = -_dodge_dir
	_dodging = DODGE_TIME
	_dodge_cooldown = DODGE_COOLDOWN


## Follow the player with the turret for AIM_LOCK_TIME, then keep that aim (flying on) and fire when the charge is full.
func _charge(delta: float) -> void:
	_timer += delta
	if _timer < AIM_LOCK_TIME and _player != null:
		_track(delta)
	else:
		visual.aim_turret(_aim - visual.rotation)
	visual.set_charge(_timer / CHARGE_TIME)
	if _timer >= CHARGE_TIME:
		_fire()


func _fire() -> void:
	state = State.FIRE
	_timer = 0.0
	visual.set_charge(0.0)
	var from := visual.to_global(visual.muzzle())
	var to := from + Vector2.from_angle(visual.turret_angle() + visual.rotation) * laser_range
	var query := PhysicsRayQueryParameters2D.create(from, to, PhysicsLayers.WORLD)
	if _player != null:
		query.exclude = [_player.get_rid()]
	var wall := get_world_2d().direct_space_state.intersect_ray(query)
	if not wall.is_empty():
		to = wall["position"]
	var struck := false
	if _player != null:
		# (from the pivot: a player so close that the muzzle is already inside them is hit too)
		var entry := Geom.segment_entry(_pivot(), to, _player.body_box())
		if entry >= 0.0:
			to = _pivot().lerp(to, entry)
			to += (to - _pivot()).normalized() * BURN_DEPTH
			struck = true
	# (the shot is made before the damage is done: a hit that kills respawns the player at once)
	LaserShot.fire(visual, visual.muzzle(), visual.to_local(to), _player if struck else null)
	if struck:
		_player.take_damage(damage, global_position.x, true, Player.SOFT_KNOCKBACK)
	Sfx.play(get_tree(), Sfx.DRONE_LASER, SOUND_VOLUME)
	fired.emit()


func _cool_after_shot(delta: float) -> void:
	_timer += delta
	if _timer >= FIRE_TIME and state == State.FIRE:
		_cooldown = COOLDOWN
		state = State.CHASE


# ---------- flying ----------

## The bob of hovering and the lean into the movement (both are held as they are for the instant of a shot, so the beam stays true).
func _hover(delta: float) -> void:
	_bob_clock += delta * BOB_RATE
	if state == State.FIRE:
		return
	visual.position.y = sin(_bob_clock) * BOB_HEIGHT
	visual.rotation = move_toward(visual.rotation, clampf(velocity.x / CHASE_SPEED, -1.0, 1.0) * TILT, delta)


func _separation() -> Vector2:
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group(Groups.ENEMIES):
		if other == self or not other is Drone:
			continue
		var away: Vector2 = global_position - other.global_position
		if away.length() >= SEPARATION_RADIUS:
			continue
		if away == Vector2.ZERO:
			away = Vector2.RIGHT if get_instance_id() > other.get_instance_id() else Vector2.LEFT
		push += away.normalized() * (1.0 - away.length() / SEPARATION_RADIUS) * SEPARATION_SPEED
	return push


# ---------- being hurt ----------

## A hit (a thrown object, the laser, a missile). `damage` is how many hit points it takes; `from_x` is where it came from.
func take_hit(damage: int, from_x: float = NAN) -> void:
	if _dead or _lose(damage):
		return
	if not is_nan(from_x):
		velocity.x = HURT_KNOCKBACK * (1.0 if global_position.x > from_x else -1.0)
	_find_player()
	_spot()          # being hit gets its attention


## Health drained away a little at a time (a held stream). It is not pushed (a push every step would throw it out of the stream).
func take_drain(points: int, _from_x: float = NAN) -> void:
	if _dead or _lose(points):
		return
	_find_player()
	_spot()


## Take health off; true if that destroyed it.
func _lose(points: int) -> bool:
	if DebugOptions.one_hit_kills():
		points = max_health
	health = maxi(0, health - points)
	_bar.set_ratio(float(health) / max_health)
	visual.flash()
	if health > 0:
		return false
	GameStats.add_score(GameStats.KILL_SCORE, global_position - Vector2(0.0, SCORE_LIFT))
	_die()
	return true


func _die() -> void:
	_dead = true
	remove_from_group(Groups.ENEMIES)
	Explosion.spawn(get_parent(), visual.global_position, EXPLOSION_STRENGTH)
	Token.drop(get_parent(), global_position, TOKENS)
	defeated.emit()
	queue_free()
