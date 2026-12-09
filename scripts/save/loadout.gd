class_name Loadout
extends RefCounted
## What the player has equipped besides their clothes: the light attack (see LightAttack) and the heavy one (HeavyAttack), kept between runs in a file (user://loadout.cfg).
##
## A headless run (the automated tests) never reads or writes the player's own file, so a test always starts with the free attacks.

# DEFAULT_FILE: where it is kept. `file` is the one in use (a test points it somewhere else).
const DEFAULT_FILE := "user://loadout.cfg"

const SECTION := "loadout"
const KEY_ATTACK := "light_attack"
const KEY_HEAVY := "heavy_attack"

static var file := DEFAULT_FILE

static var _attack := LightAttack.DEFAULT_ID
static var _heavy := HeavyAttack.DEFAULT_ID
static var _loaded := false


## The id of the equipped light attack. One that is not owned (any more) counts as the everyday one.
static func attack() -> StringName:
	_ensure_loaded()
	return _attack if usable(_attack) else LightAttack.DEFAULT_ID


## The id of the equipped heavy attack. One that is not owned (any more) counts as the lightning.
static func heavy() -> StringName:
	_ensure_loaded()
	return _heavy if usable_heavy(_heavy) else HeavyAttack.DEFAULT_ID


## True if the light attack `id` may be equipped: it is free, or has been bought.
static func usable(id: StringName) -> bool:
	return _may_use(LightAttack.ATTACKS, id)


## The same for the heavy attack `id`.
static func usable_heavy(id: StringName) -> bool:
	return _may_use(HeavyAttack.ATTACKS, id)


static func _may_use(attacks: Dictionary, id: StringName) -> bool:
	return attacks.has(id) and (int(attacks[id]["price"]) == 0 or Wallet.owns(id))


## Equip the light attack `id`. False (nothing changes) if there is none or it has not been bought.
static func equip_attack(id: StringName) -> bool:
	_ensure_loaded()
	if not usable(id):
		return false
	_attack = id
	Wardrobe.version += 1     # (the hero's pictures are made again: the toy gun comes and goes with its attack)
	_save()
	return true


## Equip the heavy attack `id`. False (nothing changes) if there is none or it has not been bought.
static func equip_heavy(id: StringName) -> bool:
	_ensure_loaded()
	if not usable_heavy(id):
		return false
	_heavy = id
	Wardrobe.version += 1     # (the shooting pose changes with it)
	_save()
	return true


## Forget what was read and equipped, without touching the file: for tests.
static func forget() -> void:
	_loaded = true
	_attack = LightAttack.DEFAULT_ID
	_heavy = HeavyAttack.DEFAULT_ID
	Wardrobe.version += 1


static func _save() -> void:
	if file == DEFAULT_FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, KEY_ATTACK, _attack)
	cfg.set_value(SECTION, KEY_HEAVY, _heavy)
	cfg.save(file)


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if file == DEFAULT_FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	if cfg.load(file) == OK:
		_attack = StringName(str(cfg.get_value(SECTION, KEY_ATTACK, LightAttack.DEFAULT_ID)))
		_heavy = StringName(str(cfg.get_value(SECTION, KEY_HEAVY, HeavyAttack.DEFAULT_ID)))
