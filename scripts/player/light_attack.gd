class_name LightAttack
extends RefCounted
## What the player's light attack does, which depends on the TORSO the hero wears (so an outfit made by hand, piece by piece, follows its torso: a martial-arts gi fires energy, a
## shinobi vest throws stars, and so on). Every torso has an entry in BY_TORSO; a torso with none (the original t-shirt, the tank top, long sleeves) throws the everyday objects.
##
##   var attack := LightAttack.for_torso(Wardrobe.outfit().style(&"torso"))
##   var shot := LightAttack.fire(parent, attack, hand, facing, velocity, range_scale)

enum Kind { THROWN, HOMING_BLAST, BUBBLE }

# EVERYDAY: what an outfit with no light attack of its own throws: the objects of the original game.
const EVERYDAY: Array[String] = [
	"mona_lisa", "starry_night", "great_wave", "pearl_earring", "the_scream", "vitruvian_man", "cat_photo", "paintbrush", "pencil", "book", "vinyl_record", "film_camera",
]

# BLAST_ENERGY_SHARE: the share of a throw's energy (Player.THROW_ENERGY_COST) that an energy blast costs: half. "energy_share" in BY_TORSO is that share for an attack (1 when it has none).
const BLAST_ENERGY_SHARE := 0.5

# BY_TORSO: the light attack of a torso style: "kind" (see Kind), for a thrown attack "objects" (the names in SpriteLibrary.PROJECTILES, or the name of a group of them, of which one
# is picked: "paintings" is any of the paintings), and "toy_gun": true if the hero holds the toy gun in the throwing poses (see holds_toy_gun()).
const BY_TORSO := {
	&"martial_gi": {"kind": Kind.HOMING_BLAST, "energy_share": BLAST_ENERGY_SHARE},
	&"shinobi_vest": {"kind": Kind.THROWN, "objects": ["shuriken"]},
	&"leather_vest": {"kind": Kind.THROWN, "objects": ["guitars", "vinyl_record"]},
	&"smock": {"kind": Kind.THROWN, "objects": ["paintings", "paintbrush", "palette"]},
	&"aloha_shirt": {"kind": Kind.BUBBLE, "toy_gun": true},
}


## The light attack for a torso style (see BY_TORSO): a dictionary with at least "kind".
static func for_torso(torso_style: StringName) -> Dictionary:
	if BY_TORSO.has(torso_style):
		return BY_TORSO[torso_style]
	return {"kind": Kind.THROWN, "objects": EVERYDAY}


## The share of the energy bar one shot of `attack` uses: a throw's cost (Player.THROW_ENERGY_COST) times the attack's "energy_share".
static func energy_cost(attack: Dictionary) -> float:
	return Player.THROW_ENERGY_COST * float(attack.get("energy_share", 1.0))


## True if `outfit` holds the toy gun in the throwing poses (OutfitComposer shows the gun part there only then).
static func holds_toy_gun(outfit: Outfit) -> bool:
	return bool(for_torso(outfit.style(&"torso")).get("toy_gun", false))


## One object to throw for `attack`: a random one of its objects (a group name stands for any member of that group).
static func pick_object(attack: Dictionary) -> String:
	var entries: Array = attack["objects"]
	var entry: String = entries[randi() % entries.size()]
	if SpriteLibrary.PROJECTILES.has(entry):
		return entry
	var members := SpriteLibrary.projectiles_in(entry)
	return members[randi() % members.size()]


## Make the shot of `attack` at `from` (where it leaves the hero: the hand, or the toy gun's nozzle), going `facing` (1 right, -1 left) while the hero moves at `mover_velocity`; `range_scale` is how far it may go
## compared with normal (a burning hero throws shorter). Returns it (a Projectile, a HomingBlast or a Bubble).
static func fire(parent: Node, attack: Dictionary, from: Vector2, facing: int, mover_velocity: Vector2, range_scale: float) -> Node2D:
	match attack["kind"]:
		Kind.HOMING_BLAST:
			return HomingBlast.launch(parent, from, facing)
		Kind.BUBBLE:
			return Bubble.launch(parent, from, facing, range_scale)
	return Projectile.launch(parent, pick_object(attack), from, facing, mover_velocity, range_scale)
