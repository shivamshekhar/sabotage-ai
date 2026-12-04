class_name AttackShelf
extends RefCounted
## The two kinds of attack, seen the same way: what the shop's gadgets and CUSTOMIZE's attacks list (a tab for each kind) and do. A new attack in LightAttack or HeavyAttack shows up in
## both without a change to either screen.

const LIGHT := &"light"
const HEAVY := &"heavy"

# KINDS: the kinds, in the order of their tabs: the id and the name on its tab.
const KINDS := [
	{"id": LIGHT, "label": "LIGHT"},
	{"id": HEAVY, "label": "HEAVY"},
]


## Every attack of `kind`, in catalog order: {"id", "label", "price" (0: free), "icon"}.
static func items(kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var attacks: Dictionary = HeavyAttack.ATTACKS if kind == HEAVY else LightAttack.ATTACKS
	for id: StringName in attacks:
		var icon := HeavyAttack.icon(id) if kind == HEAVY else LightAttack.icon(id)
		out.append({"id": id, "label": str(attacks[id]["label"]), "price": int(attacks[id]["price"]), "icon": icon})
	return out


## The id of the equipped attack of `kind`.
static func equipped(kind: StringName) -> StringName:
	return Loadout.heavy() if kind == HEAVY else Loadout.attack()


## True if the attack may be equipped: it is free, or has been bought.
static func usable(kind: StringName, id: StringName) -> bool:
	return Loadout.usable_heavy(id) if kind == HEAVY else Loadout.usable(id)


## Equip the attack. False (nothing changes) if it may not be.
static func equip(kind: StringName, id: StringName) -> bool:
	return Loadout.equip_heavy(id) if kind == HEAVY else Loadout.equip_attack(id)
