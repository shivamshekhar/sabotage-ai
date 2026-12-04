class_name HeavyAttack
extends RefCounted
## What the player's heavy (secondary) attack on foot does. Like the light attack (LightAttack) it is bought and equipped, not worn: the player has the lightning until they buy
## another in the shop (ShopPanel, GADGETS) and equip it (CUSTOMIZE, ATTACKS; kept by Loadout). Every attack has an entry in ATTACKS. Each gathers energy before it fires.
##
##   var attack := HeavyAttack.current()
##   if attack["charge"] > 0.0: ...      # the hero gathers energy for that many seconds first

# Beam: what the held attack fires: a thin BOLT of lightning, or a wide WAVE of energy (a kamehameha).
enum Beam { BOLT, WAVE }

# CHARGE_TIME: seconds the hero holds the button and gathers energy before the attack is fired: the glow forms in the hand, and letting go before then fires nothing (and costs nothing).
const CHARGE_TIME := 0.3

# DEFAULT_ID: the heavy attack every player has, free. PRICE: what each other one costs in the shop, in Tokens.
const DEFAULT_ID := &"lightning"
const PRICE := 500

# ATTACKS: every heavy attack, in the order the shop and CUSTOMIZE list them: "label", "price" (Tokens; 0: free), "beam" (see Beam), "charge" (seconds), "gun" (the EMP gun is in the
# hand: false shows the empty hands) and "glow" (the ChargeEffect.Kind gathered while charging and firing). The ids are what the Wallet keeps, so none may be an outfit's or a light
# attack's id.
const ATTACKS := {
	DEFAULT_ID: {"label": "LIGHTNING", "price": 0, "beam": Beam.BOLT, "charge": CHARGE_TIME, "gun": true, "glow": ChargeEffect.Kind.BLADE},
	&"energy_wave": {"label": "ENERGY WAVE", "price": PRICE, "beam": Beam.WAVE, "charge": CHARGE_TIME, "gun": false, "glow": ChargeEffect.Kind.BALL},
}

# FIST_TORSOS: the torsos that throw the lightning from the bare, crackling fist and not from the EMP gun. A matter of looks only: it hits the same.
const FIST_TORSOS: Array[StringName] = [&"shinobi_vest"]


## The attack `id` (see ATTACKS); an unknown id gives the lightning.
static func by_id(id: StringName) -> Dictionary:
	return ATTACKS.get(id, ATTACKS[DEFAULT_ID])


## The equipped attack as a hero in the torso `torso_style` does it.
static func for_torso(torso_style: StringName) -> Dictionary:
	var attack := by_id(Loadout.heavy())
	if attack["beam"] == Beam.BOLT and FIST_TORSOS.has(torso_style):
		attack = attack.duplicate()
		attack["gun"] = false
	return attack


## The equipped attack, in the outfit being worn.
static func current() -> Dictionary:
	return for_torso(Wardrobe.outfit().style(&"torso"))


## True if `attack` fires the wide wave of energy and not the thin bolt.
static func is_wave(attack: Dictionary) -> bool:
	return attack["beam"] == Beam.WAVE


## The attacks the shop sells.
static func shop_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in ATTACKS:
		if int(ATTACKS[id]["price"]) > 0:
			ids.append(id)
	return ids


## The picture that stands for the attack `id` in the shop and in CUSTOMIZE.
static func icon(id: StringName) -> Texture2D:
	return AssetPaths.energy_blast("blast_hit_1") if is_wave(by_id(id)) else AssetPaths.ui("icon_lightning")
