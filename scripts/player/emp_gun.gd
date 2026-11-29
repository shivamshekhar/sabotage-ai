class_name EmpGun
extends RefCounted
## The player's heavy attack on foot (in the mech the heavy attack is the missile): while the button is held it keeps firing a stream straight ahead from the muzzle (a bolt of lightning,
## ElectricArc, from the EMP gun; what the outfit's torso says: see HeavyAttack). The martial-arts gi fires a wide wave of energy from a ball gathered between the hands (EnergyBeam), the
## shinobi vest the bolt from a glowing, crackling fist, with no gun; both first gather energy for HeavyAttack.CHARGE_TIME seconds with the button held (ChargeEffect), and letting go
## before that fires nothing and costs nothing. Firing uses the energy bar up very fast. The stream reaches RANGE pixels, stops at a wall, and hurts the first enemy it rests on for DAMAGE hit points
## every HIT_INTERVAL seconds. The player owns one and calls work() every physics step.
##
##   var _emp := EmpGun.new()
##   firing = _emp.work(self, button_held, delta)

# TIME: seconds of firing a full energy bar lasts (the gun uses the bar for as long as the button is held; compare the mech's laser, 4 s). Lower: it runs dry sooner. It was 1.5 s; 1.0 s
# is 50% more energy used for the same firing.
const TIME := 1.0

# HIT_INTERVAL: seconds between the hits of a stream that rests on an enemy (the first hit is at once). It counts on while the gun is off, so tapping the button cannot
# hit more often. Higher: slower damage.
const HIT_INTERVAL := 0.6

# DAMAGE: the hit points a hit takes off an enemy (a thrown object does Projectile.DAMAGE = 10, the mech's laser 20, a missile 80).
const DAMAGE := 40

# RANGE: how far the stream reaches, in pixels. A wall in the way shortens it. Higher: it hits enemies further off.
const RANGE := 560.0

# HIT_MARGIN: how far round an enemy's hit box the stream still hits, in pixels (the stream is a thin line; this makes it forgiving). The energy wave is as wide as it looks
# (EnergyBeam.HALF_WIDTH).
const HIT_MARGIN := 8.0

# FIST_GLOW_BACK: how far (px) behind the front of the fist the middle of the glow of a glowing fist (the lightning blade) is.
const FIST_GLOW_BACK := 4.0

# POSE_TIME: seconds the gun stays in the player's hand and the arm stays out after the last moment of firing.
const POSE_TIME := 0.25

# CHARGE_MIN_ENERGY: the share of the bar that must be left to start charging (a charge that cannot be fired is not started).
const CHARGE_MIN_ENERGY := 0.15

var _beam: HeldEffect            # the stream on screen while the gun fires (lightning, or the energy wave)
var _hit_wait := 0.0            # seconds until the next hit may land
var _charge := 0.0              # seconds the button has been held for the attack that gathers energy first
var _glow: ChargeEffect          # the glow gathered in the hand while charging and firing
var _spent := false             # the bar ran dry while firing: the button must be let go before it charges again


## One physics step of `delta` seconds: if `wanted` (the button is held and nothing stops it) the attack charges (if it gathers energy first) and then fires for as long as the energy lasts,
## otherwise it is off. Returns whether it is on (charging or firing: the arm is out, nothing can be thrown).
func work(shooter: Player, wanted: bool, delta: float) -> bool:
	_hit_wait = maxf(0.0, _hit_wait - delta)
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
	var target: Node = null
	var nearest := INF
	for enemy in shooter.get_tree().get_nodes_in_group(Groups.ENEMIES):
		var box: Rect2 = enemy.hurtbox()
		if box.size == Vector2.ZERO:
			continue      # (a boss that cannot be hurt right now)
		var entry := Geom.segment_entry(muzzle, end, box.grow(EnergyBeam.HALF_WIDTH if wave else HIT_MARGIN))
		if entry >= 0.0 and entry < nearest:
			nearest = entry
			target = enemy
	if target != null:
		end = muzzle + (end - muzzle) * nearest
		if _hit_wait <= 0.0:
			_hit_wait = HIT_INTERVAL
			target.take_hit(DAMAGE, muzzle.x)
	var start := visuals.ball_centre(shooter.facing()) if wave else muzzle      # (the wave grows out of the middle of the ball of energy)
	if _beam == null or not is_instance_valid(_beam):
		_beam = EnergyBeam.hold(shooter.get_parent(), start, end, target != null) if wave else ElectricArc.hold(shooter.get_parent(), start, end, target != null)
	_beam.aim(start, end, target != null)
	return true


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
	_glow.follow(visuals.ball_centre(facing) if attack["glow"] == ChargeEffect.Kind.BALL else visuals.fist_front(facing) - Vector2(float(facing) * FIST_GLOW_BACK, 0.0), progress)


func _stop() -> void:
	if _beam != null and is_instance_valid(_beam):
		_beam.release()
	_beam = null
	if _glow != null and is_instance_valid(_glow):
		_glow.release()
	_glow = null
	_charge = 0.0
