class_name QualityTiers
extends RefCounted
## The graphics quality tiers: LOW, MEDIUM, HIGH and ULTRA, and what each one changes (assets/data/quality_tiers.json). Ultra is the full look; a lower tier takes some cost off every frame, for a
## weak phone or a slow browser: fewer moving props in the backgrounds, no pulsing LEDs, fewer background pictures, fewer particles. The tier in use is `current`; things that depend on it read
## value(key) when they are made, and what is already on screen follows when the tier changes (it has apply_quality() and is in Groups.QUALITY_AWARE).
##
## Which tier is used: the player's choice (Settings.graphics) or, when that is AUTO, the one the device's specs call for (DeviceProfile), lowered by FrameWatchdog if the game turns out to be
## slow on it. A headless run (the automated tests) is always ULTRA, so the tests see the full look.
##
##   var share: float = QualityTiers.value("prop_share")
##   QualityTiers.set_current(QualityTiers.lower(QualityTiers.current))

# AUTO: the setting that lets the game choose. It is not a tier.
const AUTO := &"auto"

# DEFAULT_TIER: the tier used until one is chosen (and always in a headless run): the full look.
const DEFAULT_TIER := &"ultra"

static var current: StringName = DEFAULT_TIER
static var _table: Dictionary = {}


## The tiers, from the lowest to the highest.
static func tiers() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: String in _data()["order"]:
		out.append(StringName(id))
	return out


static func has_tier(id: StringName) -> bool:
	return (_data()["tiers"] as Dictionary).has(String(id))


## The name the player sees ("HIGH").
static func label(id: StringName) -> String:
	return str(value_for(id, "label"))


## One value of the tier in use (see the file for what the keys are).
static func value(key: String) -> Variant:
	return value_for(current, key)


static func value_for(id: StringName, key: String) -> Variant:
	return ((_data()["tiers"] as Dictionary)[String(id)] as Dictionary)[key]


## The tier one step below `id` (the lowest stays where it is).
static func lower(id: StringName) -> StringName:
	var all := tiers()
	return all[maxi(0, all.find(id) - 1)]


## The tier the game should use for `setting` (a tier, or AUTO): a tier is used as it is; AUTO is `saved_auto` (what an earlier run decided) or, with none, what the device's specs call for.
static func resolve(setting: StringName, saved_auto: StringName) -> StringName:
	if has_tier(setting):
		return setting
	if has_tier(saved_auto):
		return saved_auto
	return DeviceProfile.tier_for(DeviceProfile.detect())


## Use the tier for `setting` (see resolve()). A headless run keeps the default.
static func configure(setting: StringName, saved_auto: StringName) -> void:
	set_current(DEFAULT_TIER if DisplayServer.get_name() == "headless" else resolve(setting, saved_auto))


## Use the tier `id` from now on, and tell what depends on it.
static func set_current(id: StringName) -> void:
	if not has_tier(id):
		return
	current = id
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.call_group(Groups.QUALITY_AWARE, "apply_quality")


static func _data() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(AssetPaths.QUALITY_TIERS)) as Dictionary
	return _table
