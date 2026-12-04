class_name EmpGun
extends RefCounted
## The player's heavy attack on foot (in the mech the heavy attack is the missile): while the button is held it keeps firing a stream straight ahead from the muzzle (a bolt of lightning,
## ElectricArc, from the EMP gun; or the equipped attack: see HeavyAttack). The energy wave is fired from a ball gathered between the hands (EnergyBeam); in the shinobi vest the bolt leaves a glowing, crackling
## fist, with no gun. Each first gathers energy for HeavyAttack.CHARGE_TIME seconds with the button held (ChargeEffect), and letting go before that fires nothing and costs nothing. Firing uses the energy bar up very fast. The stream reaches RANGE pixels, stops at a wall, and drains the health of the first enemy it touches,
## DAMAGE_PER_SECOND hit points a second, a little at a time, for as long as it touches (take_drain()). The bolt hits with the very lines that are drawn (ElectricArc.aim_through()); the wave with its straight middle, as wide as it looks. The player owns one and calls work() every physics step.
##
##   var _emp := EmpGun.new()
##   firing = _emp.work(self, button_held, delta)

# TIME: seconds of firing a full energy bar lasts (the gun uses the bar for as long as the button is held; compare the mech's laser, 4 s). Lower: it runs dry sooner. It was 1.5 s; 1.0 s
# is 50% more energy used for the same firing.
const TIME := 1.0

# DAMAGE_PER_SECOND: the hit points a second the stream takes off the enemy it touches (a thrown object does Projectile.DAMAGE = 10 at once, the mech's laser 20, a missile 80). A full
# energy bar fires for TIME seconds. Higher: enemies melt faster.
const DAMAGE_PER_SECOND := 80.0

# CLING_TIME: seconds the drain goes on after the stream last touched the enemy, while it is still being fired: the bolt strikes a new path all the time and one may miss by a little.
const CLING_TIME := 0.15

# RANGE: how far the stream reaches, in pixels. A wall in the way shortens it. Higher: it hits enemies further off.
const RANGE := 560.0

# HIT_MARGIN: how far round an enemy's hit box a line of the bolt still hits, in pixels (the lines are thin and glow round about; this makes it forgiving). The energy wave is as wide as it
# looks (EnergyBeam.HALF_WIDTH).
const HIT_MARGIN := 8.0

# FIST_GLOW_BACK: how far (px) behind the front of the fist the middle of the glow of a glowing fist (the lightning blade) is.
const FIST_GLOW_BACK := 4.0

# POSE_TIME: seconds the gun stays in the player's hand and the arm stays out after the last moment of firing.
const POSE_TIME := 0.25

# CHARGE_MIN_ENERGY: the share of the bar that must be left to start charging (a charge that cannot be fired is not started).
const CHARGE_MIN_ENERGY := 0.15

var _beam: HeldEffect            # the stream on screen while the gun fires (lightning, or the energy wave)
var _victim: Node = null         # the enemy being drained
var _cling := 0.0               # seconds the drain of it goes on without another touch
var _dose := PointAccumulator.new()
var _charge := 0.0              # seconds the button has been held for the attack that gathers energy first
var _glow: ChargeEffect          # the glow gathered in the hand while charging and firing
var _spent := false             # the bar ran dry while firing: the button must be let go before it charges again


## One physics step of `delta` seconds: if `wanted` (the button is held and nothing stops it) the attack charges (if it gathers energy first) and then fires for as long as the energy lasts,
## otherwise it is off. Returns whether it is on (charging or firing: the arm is out, nothing can be thrown).
func work(shooter: Player, wanted: bool, delta: float) -> bool:
	if not wanted:
		_spent = false
		_stop()
		return false
	if _spent:
		return false
	var attack := HeavyAttack.current()
	var visuals := shooter.visuals()
	visuals.set_gun(true, shooter.facing())
	var wave := HeavyAttack.is_wave(attack)
	var charge_time: float = attack["charge"]
	if _charge < charge_time:
		if _charge == 0.0 and shooter.energy.level < CHARGE_MIN_ENERGY:
			return false
		_charge += delta
		_gather(shooter, attack, _charge / charge_time)
		return true
	if not shooter.energy.drain(delta / TIME):
		_spent = true
		_stop()
		return false
	_gather(shooter, attack, 1.0)
	var muzzle := visuals.gun_muzzle() if attack["gun"] or wave else visuals.fist_front(shooter.facing())      # (a bolt leaves the gun, or the glowing fist when there is no gun)
	var end := muzzle + Vector2(float(shooter.facing()) * RANGE, 0.0)
	var wall := Mech.world_ray(shooter.get_world_2d(), muzzle, end, shooter.get_rid())
	if not wall.is_empty():
		end = wall["position"]
	var enemies: Array[Node] = []
	var boxes: Array[Rect2] = []
	for enemy in shooter.get_tree().get_nodes_in_group(Groups.ENEMIES):
		var box: Rect2 = enemy.hurtbox()
		if box.size != Vector2.ZERO:      # (zero: a boss that cannot be hurt right now)
			enemies.append(enemy)
			boxes.append(box)
	var struck := _wave_stream(shooter, muzzle, end, boxes) if wave else _bolt_stream(shooter, muzzle, end, boxes)
	if struck >= 0:
		_victim = enemies[struck]
		_cling = CLING_TIME
	_drain(muzzle.x, delta)
	return true


## One step of the drain of the enemy the stream last touched.
func _drain(from_x: float, delta: float) -> void:
	if _cling <= 0.0 or not is_instance_valid(_victim) or not _victim.is_in_group(Groups.ENEMIES):
		return
	_cling -= delta
	var points := _dose.take(DAMAGE_PER_SECOND * delta)
	if points > 0:
		_victim.take_drain(points, from_x)


## Keep the bolt of lightning on, from `muzzle` towards `end`. Returns which of `boxes` it touches first, or -1.
func _bolt_stream(shooter: Player, muzzle: Vector2, end: Vector2, boxes: Array[Rect2]) -> int:
	if _beam == null or not is_instance_valid(_beam):
		_beam = ElectricArc.hold(shooter.get_parent(), muzzle, end, false)
	var exclude: Array[RID] = [shooter.get_rid()]
	return (_beam as ElectricArc).aim_through(muzzle, end, boxes, HIT_MARGIN, exclude)


## Keep the wave of energy on: it stops at the first of `boxes` on its straight way. Returns which that is, or -1.
func _wave_stream(shooter: Player, muzzle: Vector2, end: Vector2, boxes: Array[Rect2]) -> int:
	var struck := -1
	var nearest := INF
	for i in boxes.size():
		var entry := Geom.segment_entry(muzzle, end, boxes[i].grow(EnergyBeam.HALF_WIDTH))
		if entry >= 0.0 and entry < nearest:
			nearest = entry
			struck = i
	if struck >= 0:
		end = muzzle + (end - muzzle) * nearest
	var start := shooter.visuals().ball_centre(shooter.facing())      # (the wave grows out of the middle of the ball of energy)
	if _beam == null or not is_instance_valid(_beam):
		_beam = EnergyBeam.hold(shooter.get_parent(), start, end, struck >= 0)
	_beam.aim(start, end, struck >= 0)
	return struck


## True while the stream is on screen and held.
func is_firing() -> bool:
	return _beam != null and is_instance_valid(_beam)


## Show the glow of the attack in the hand (if it has one), `progress` (0 to 1) of the way charged: a ball between the hands, or a crackling fist.
func _gather(shooter: Player, attack: Dictionary, progress: float) -> void:
	if not attack.has("glow"):
		return
	var visuals := shooter.visuals()
	var facing := shooter.facing()
	if _glow == null or not is_instance_valid(_glow) or not _glow.is_held():
		_glow = ChargeEffect.start(shooter.get_parent(), attack["glow"])
	var at := visuals.ball_centre(facing)
	if attack["glow"] != ChargeEffect.Kind.BALL:      # (the crackle: round the muzzle of the gun, or round the bare fist)
		at = visuals.gun_muzzle() if attack["gun"] else visuals.fist_front(facing) - Vector2(float(facing) * FIST_GLOW_BACK, 0.0)
	_glow.follow(at, progress)


func _stop() -> void:
	if _beam != null and is_instance_valid(_beam):
		_beam.release()
	_beam = null
	if _glow != null and is_instance_valid(_glow):
		_glow.release()
	_glow = null
	_charge = 0.0
	_victim = null
	_cling = 0.0
