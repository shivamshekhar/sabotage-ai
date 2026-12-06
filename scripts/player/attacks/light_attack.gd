class_name LightAttack
extends RefCounted
## What the player's light attack does. It has nothing to do with the outfit: the player throws everyday objects until they buy another attack in the shop (ShopPanel, GADGETS) and
## equip it (CUSTOMIZE, ATTACKS; kept by Loadout). Every attack has an entry in ATTACKS.
##
##   var attack := LightAttack.equipped()
##   var shot := LightAttack.fire(parent, attack, hand, facing, velocity, range_scale)

enum Kind { THROWN, HOMING_BLAST, BUBBLE }

# EVERYDAY: what the attack every player has throws: the objects of the original game, guitars and a palette.
const EVERYDAY: Array[String] = [
	"mona_lisa", "starry_night", "great_wave", "pearl_earring", "the_scream", "vitruvian_man", "cat_photo", "paintbrush", "pencil", "book", "vinyl_record", "film_camera",
	"guitars", "palette",
]

# DEFAULT_ID: the attack every player has, free.
const DEFAULT_ID := &"everyday"

# PRICE: what each other attack costs in the shop, in Tokens.
const PRICE := 500

# BLAST_ENERGY_SHARE: the share of a throw's energy (Player.THROW_ENERGY_COST) that an energy blast costs: half. "energy_share" in ATTACKS is that share for an attack (1 when it has none).
const BLAST_ENERGY_SHARE := 0.5

# BUBBLE_COOLDOWN_SHARE: the toy gun's wait before the next press, as a share of a throw's (Player.throw_cooldown): lower fires faster.
const BUBBLE_COOLDOWN_SHARE := 0.8

# ATTACKS: every light attack, in the order the shop and the CUSTOMIZE window list them: "label" and "price" (Tokens; 0: free), "kind" (see Kind), for a thrown attack "objects" (the names
# in SpriteLibrary.PROJECTILES, or the name of a group of them, of which one is picked), "toy_gun": true if the hero holds the toy gun in the throwing poses (see holds_toy_gun()),
# "energy_share" and "cooldown_share" (see above; 1 when it has none). The ids are what the Wallet keeps, so none may be an outfit's id.
const ATTACKS := {
	DEFAULT_ID: {"label": "EVERYDAY", "price": 0, "kind": Kind.THROWN, "objects": EVERYDAY},
	&"energy_blast": {"label": "ENERGY BLAST", "price": PRICE, "kind": Kind.HOMING_BLAST, "energy_share": BLAST_ENERGY_SHARE},
	&"shuriken": {"label": "SHURIKEN", "price": PRICE, "kind": Kind.THROWN, "objects": ["shuriken"]},
	&"bubble_gun": {"label": "BUBBLE GUN", "price": PRICE, "kind": Kind.BUBBLE, "toy_gun": true, "cooldown_share": BUBBLE_COOLDOWN_SHARE},
}


## The attack `id` (see ATTACKS); an unknown id gives the everyday one.
static func by_id(id: StringName) -> Dictionary:
	return ATTACKS.get(id, ATTACKS[DEFAULT_ID])


## The attack the player has equipped.
static func equipped() -> Dictionary:
	return by_id(Loadout.attack())


## The attacks the shop sells.
static func shop_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in ATTACKS:
		if int(ATTACKS[id]["price"]) > 0:
			ids.append(id)
	return ids


## The picture that stands for the attack `id` in the shop and in CUSTOMIZE.
static func icon(id: StringName) -> Texture2D:
	var attack := by_id(id)
	match attack["kind"]:
		Kind.HOMING_BLAST:
			return AssetPaths.energy_blast("blast_fly_1")
		Kind.BUBBLE:
			return SpriteLibrary.projectile("bubble")
	var first: String = (attack["objects"] as Array)[0]
	return SpriteLibrary.projectile(first)


## The share of the energy bar one shot of `attack` uses: a throw's cost (Player.THROW_ENERGY_COST) times the attack's "energy_share".
static func energy_cost(attack: Dictionary) -> float:
	return Player.THROW_ENERGY_COST * float(attack.get("energy_share", 1.0))


## True if the equipped attack is blown from the toy gun, which the hero then holds in the throwing poses (OutfitComposer shows the gun part there only then).
static func holds_toy_gun() -> bool:
	return bool(equipped().get("toy_gun", false))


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
