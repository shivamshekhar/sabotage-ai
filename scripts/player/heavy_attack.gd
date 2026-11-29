class_name HeavyAttack
extends RefCounted
## What the player's heavy attack on foot does, which depends on the TORSO the hero wears (so an outfit made piece by piece follows its torso, like the light attack: see LightAttack). Every torso
## has an entry in BY_TORSO; a torso with none fires the EMP gun at once (a bolt of lightning from a gun in the hand).
##
##   var attack := HeavyAttack.for_torso(Wardrobe.outfit().style(&"torso"))
##   if attack["charge"] > 0.0: ...      # the hero gathers energy for that many seconds first

# Beam: what the held attack fires: a thin BOLT of lightning, or a wide WAVE of energy (a kamehameha).
enum Beam { BOLT, WAVE }

# CHARGE_TIME: seconds the hero holds the button and gathers energy before the attack is fired: the glow forms in the hand, and letting go before then fires nothing (and costs nothing).
const CHARGE_TIME := 0.6

# DEFAULT: the heavy attack of a torso that has none of its own: the EMP gun, no charging. The keys of every attack: "beam" (see Beam), "charge" (seconds), "gun" (the EMP gun is in the hand:
# false shows the empty fist or hands) and, if it has one, "glow" (the ChargeEffect.Kind gathered in the hand while charging and firing).
const DEFAULT := {"beam": Beam.BOLT, "charge": 0.0, "gun": true}

# BY_TORSO: the heavy attack of a torso style. The martial-arts gi gathers a ball of energy between both hands and fires a wave; the shinobi vest makes a hand glow and crackle (a lightning
# blade) and fires the bolt of lightning from it, with no gun.
const BY_TORSO := {
	&"martial_gi": {"beam": Beam.WAVE, "charge": CHARGE_TIME, "gun": false, "glow": ChargeEffect.Kind.BALL},
	&"shinobi_vest": {"beam": Beam.BOLT, "charge": CHARGE_TIME, "gun": false, "glow": ChargeEffect.Kind.BLADE},
}


## The heavy attack for a torso style (see BY_TORSO).
static func for_torso(torso_style: StringName) -> Dictionary:
	return BY_TORSO.get(torso_style, DEFAULT)


## The heavy attack of the outfit being worn.
static func current() -> Dictionary:
	return for_torso(Wardrobe.outfit().style(&"torso"))


## True if `attack` fires the wide wave of energy and not the thin bolt.
static func is_wave(attack: Dictionary) -> bool:
	return attack["beam"] == Beam.WAVE
