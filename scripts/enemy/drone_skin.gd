class_name DroneSkin
extends RefCounted
## One look of the searcher drone (assets/common/drones/<skin>/, made by tools/art/generate_drones.py): its pictures and where its moving parts go (meta.json, in game pixels
## from the middle of the drone). All skins behave alike (see Drone). A level marks which one stands where with the map character (CHARS).

# CHARS: the map character of each skin, as in the tile registry (levels/common/tile_registry.json).
const CHARS := {"D": "saucer", "Q": "quad", "U": "orb", "Y": "wing"}

# ANIMATION_FRAMES: how many pictures the spinning rotor and the thruster flame have.
const ANIMATION_FRAMES := 3

var id := ""
var pivot := Vector2.ZERO          # the middle of the turret's ball joint
var barrel_length := 0.0           # from the pivot to the muzzle
var eye := Vector2.ZERO            # the middle of the lens' socket
var eye_travel := 0.0              # how far the lens slides to either side
var eye_radius := 0.0
var lamps: Array[Vector3] = []      # each warning lamp: x, y of its middle and z its radius
var rotors: Array[Vector2] = []
var flames: Array[Vector2] = []
var asset_scale := 2.0             # picture pixels per game pixel

static var _loaded := {}


## The skin called `skin_id` (read once).
static func of(skin_id: String) -> DroneSkin:
	if not _loaded.has(skin_id):
		var skin := DroneSkin.new()
		skin.id = skin_id
		var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AssetPaths.DRONES + skin_id + "/meta.json"))
		skin.pivot = _point(meta["pivot"])
		skin.eye = _point(meta["eye"])
		skin.barrel_length = float(meta["barrel_length"])
		skin.eye_travel = float(meta["eye_travel"])
		skin.asset_scale = float(meta["asset_scale"])
		skin.eye_radius = float(meta["eye_radius"])
		for p in meta["lamps"]:
			skin.lamps.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
		for p in meta["rotors"]:
			skin.rotors.append(_point(p))
		for p in meta["flames"]:
			skin.flames.append(_point(p))
		_loaded[skin_id] = skin
	return _loaded[skin_id]


## A picture of this skin by name ("body", "barrel", "rotor_1").
func texture(picture: String) -> Texture2D:
	return AssetPaths.drone(id, picture)


## A sprite of the picture `picture` at its size in the game.
func sprite(picture: String) -> Sprite2D:
	return Sprites.make(texture(picture), 1.0 / asset_scale)


static func _point(v: Array) -> Vector2:
	return Vector2(float(v[0]), float(v[1]))
