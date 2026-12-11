class_name Level
extends Node2D
## Builds a playable level (sprites, colliders, hazards, ladders, exit) from a
## LevelData ASCII map, using the individual Kenney sprites via SpriteLibrary.

signal goal_reached

# MAP BASICS.

# T: size of one map tile in pixels (tiles are square). The art, the colliders, the player's
# size and the jump physics are all designed around it. The pixel position of map cell
# (column c, row r) is (c * T, r * T). Changing it only makes sense together with all the
# art (the Kenney tiles are drawn at a fixed size) and the jump limits in README.md.
const T := 70

# START_MARK: the character in a level map that marks where the hero starts (the tile is empty air).
const START_MARK := "P"

# SOLID: the map characters that are solid, i.e. get a collider and block the player: ground
# '#', metal crate 'X', orange crate 'O', and '@' for a solid block of a kind that has an entry in
# assets/data/tile_registry.json (TileRegistry.physics_rows() puts it in the map). _build_solid_colliders() merges
# neighbouring solid cells into large rectangles. A new kind of solid block needs no code: it is a registry entry with
# `"behavior": "solid"` and a sprite. Ledges '=' and ladder decks are NOT listed: they are one-way and built separately.
const SOLID := "#XO@"

# MACHINES (GPU racks, supercomputers... placed from map letters).

# MACHINES: map letter -> which sprite to draw and its size in tiles ("w" wide, "h" tall).
# The letter marks the machine's BOTTOM-LEFT tile; it grows to the right and up, and the
# cells it covers must be '.' in the map. In _build_machine() the sprite is placed at
# (c * T, (r + 1 - h) * T) so its bottom edge sits on the floor line of that row.
# To add a machine: generate "<name>.png" (plus _leds_a, _leds_b and _shadow) with
# tools/art/generate_machines.py, add an entry here, then use its letter in the map. The
# sprite's pixel size must equal (w * T, h * T) or it won't line up with the grid.
const MACHINES := {
	"G": {"sprite": "machine_gpu_rack", "w": 2, "h": 3},
	"S": {"sprite": "machine_supercomputer", "w": 3, "h": 3},
	"M": {"sprite": "machine_monitoring_station", "w": 4, "h": 3},
	"R": {"sprite": "machine_server_tower", "w": 1, "h": 3},
	"L": {"sprite": "machine_lock_terminal", "w": 2, "h": 3},
}

# MACHINE_TINT: colour multiplied over each machine sprite. White leaves it unchanged, lower
# values darken it and uneven channels tint it. Machines are kept bright so they stand out
# against the dimmed background.
const MACHINE_TINT := Color.WHITE

# BACKDROP_PROP_TINT: colour multiplied over the machines that are only scenery (GPU racks, supercomputers, monitoring stations,
# server towers), so they sit a little behind the things you can stand on or use: slightly darker and cooler, but still clearly
# visible and not part of the wall. The lock terminal (which you use) keeps MACHINE_TINT. White: no difference.
const BACKDROP_PROP_TINT := Color(0.8, 0.85, 0.95)

# FOREGROUND_SHADOW_COLOR / FOREGROUND_SHADOW_OFFSET: the soft dark copy drawn behind the ground edges, ledges and blocks you can
# stand on, shifted down and to the right, so they read as nearer than the scenery behind them. Alpha 0: no shadow.
const FOREGROUND_SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.34)
const FOREGROUND_SHADOW_OFFSET := Vector2(5.0, 8.0)

# MACHINE_SHADOW_PAD: extra transparent border, in pixels, around each *_shadow.png so its
# blur isn't clipped. It must match the pad used by tools/art/generate_machines.py; the
# shadow sprite is shifted back by this amount so it lines up with the machine.
const MACHINE_SHADOW_PAD := 20

# MACHINE_SHADOW_OFFSET: how far the shadow is shifted from the machine, in pixels (x right,
# y down). A positive offset casts it down and to the right.
# Larger: a longer, more detached shadow (the machine looks further from the wall).
# Zero: the shadow sits directly behind the machine.
const MACHINE_SHADOW_OFFSET := Vector2(10, 6)

# MACHINE_BLINK_PERIOD: seconds for one full on-off cycle of a machine's LEDs and screens.
# Each machine has two LED layers that run half a period apart, so about half the lights
# are on at any moment.
# Smaller: frantic blinking. Larger: calm, slow pulsing.
const MACHINE_BLINK_PERIOD := 1.7

# MACHINE_BLINK_LOW: opacity of an LED layer at its dimmest (its brightest is full opacity).
# 0 = the LEDs switch fully off, 1 = no blinking at all.
const MACHINE_BLINK_LOW := 0.25

# FAN_SPIN_MIN: slowest fan rotation speed, in radians per second. A machine's fans (for
# example the GPU rack's) are separate blade sprites (Spinner) turned every frame while near the screen:
#     rotation += speed * delta
# Each fan gets its own speed between FAN_SPIN_MIN and FAN_SPIN_MAX (spread by its position in
# the level), so they never look synchronised. One full turn is TAU radians, so
#     turns per second = speed / TAU
# Higher: faster fans. Very fast spinning can look like it stops or runs backwards (the
# "wagon wheel" effect, because the blades repeat around the circle), so don't go too high.
const FAN_SPIN_MIN := 5.0

# FAN_SPIN_MAX: fastest fan rotation speed, in radians per second (see FAN_SPIN_MIN).
# Keep it at or above FAN_SPIN_MIN. Setting both equal makes every fan spin at the same speed.
const FAN_SPIN_MAX := 9.0

# SCREEN_KINDS: which live display each monitor of a machine shows, keyed by the monitor's position
# name ("left", "center", "right") from tools/art/generate_machines.py, which also supplies the
# screen rectangles (see MachineScreens). The machine image itself has blank screens; the game draws
# on them every frame (see MonitorScreen for what each kind does). Swap the values to rearrange which
# screen shows what.
const SCREEN_KINDS := {
	"left": MonitorScreen.Kind.GRAPH,
	"center": MonitorScreen.Kind.TERMINAL,
	"right": MonitorScreen.Kind.SCOPE,
	"lock": MonitorScreen.Kind.LOCK,
	"bars": MonitorScreen.Kind.BARS,
}

# SIRENS AND LAMPS (map letters 'i' and 'l'): a soft additive halo on the lamp that pulses.
# See _add_light(). The halo's opacity goes GLOW_MIN -> GLOW_MAX -> GLOW_MIN once per
# LIGHT_PERIOD, while the lamp sprite itself goes LAMP_DIM -> white -> LAMP_DIM in step.

# SIREN_LENS: where the glowing part sits inside a siren sprite, in pixels from the
# sprite's top-left corner. The halo is centred there. It was measured from the sprite; if
# you swap the art, re-measure it or the glow will float beside the lamp.
const SIREN_LENS := Vector2(35, 46)

# LAMP_LENS: the same measurement for the pole-mounted lamps (their lit part is near the
# top of the sprite).
const LAMP_LENS := Vector2(35, 24)

# LIGHT_ORANGE, LIGHT_BLUE: halo colours for sirens (they alternate by map column).
# Halos use additive blending, so bright colours add light and black adds nothing.
const LIGHT_ORANGE := Color(1.0, 0.54, 0.14)

# LIGHT_BLUE: the second siren colour (see LIGHT_ORANGE).
const LIGHT_BLUE := Color(0.23, 0.62, 1.0)

# LIGHT_GREEN: halo colour for the pole lamps.
const LIGHT_GREEN := Color(0.18, 0.9, 0.42)

# LIGHT_PERIOD: seconds for one full pulse (up and down).
# Smaller: faster, more alarm-like. Larger: slow and calm. Each light starts at its own
# phase (derived from its map column), so a row of them doesn't pulse in unison.
const LIGHT_PERIOD := 2.4

# GLOW_MIN: halo opacity at its dimmest (0 = invisible, 1 = fully opaque).
const GLOW_MIN := 0.12

# GLOW_MAX: halo opacity at its brightest. Raise it for a stronger bloom, lower it for a
# subtler one. Keep it above GLOW_MIN or there is no pulse.
const GLOW_MAX := 0.85

# LAMP_DIM: brightness of the lamp sprite itself at the dim point, as a colour multiplier
# (1 = no change, lower = darker). Lower: a bigger on/off contrast between lit and unlit.
const LAMP_DIM := 0.5


## The player's and the terrain's values for this level (from a level file; empty for the built-in levels). Main applies them to
## the player with Player.apply_tuning().
var player_tuning := {}
var terrain_tuning := {}

## Which level to build (see LevelData.ids()). Set it before adding the Level to the tree.
var level_id := LevelData.DEFAULT_ID
var world_w := 0
var world_h := 0
var spawn := Vector2.ZERO
## Extra decorative wall (px) drawn beyond the left and right edges, with no collision. The
## camera may scroll that far past the level, so near either end the player can be shown
## clear of the phone controls in the screen corners. Set before adding the level to the tree.
var side_padding := 0
## Ladder columns in world space (from the top tile down to the floor); the Player climbs these.
var ladders: Array[Rect2] = []

## Emitted when the player uses a computer whose laser is still on. game names the puzzle (see HackPopup).
signal hack_requested(laser_id: String, game: String)

# ENEMY_ACTIVE_RANGE: enemies further than this many pixels from the player are put to sleep (no thinking,
# no physics: see AIBro.set_active()) and wake up when the player comes within it. Keep it comfortably
# bigger than half the screen width so a Bro is never seen asleep. Higher: more Bros awake at once (more
# cost). Lower: they freeze earlier and may be caught mid-air by a player who closes in quickly.
const ENEMY_ACTIVE_RANGE := 1500.0

# PIT_ACTIVE_BUFFER: pits (their glow, bubbles, gas and creatures) are only awake while they are on screen or within this many pixels
# of the edge of the screen, in every direction, so one is already active just before you reach it. All others are silent: hidden and
# doing no work (see PitHazard.set_active()). Higher: more pits awake at once (more cost); lower: they start closer to the screen.
const PIT_ACTIVE_BUFFER := 700.0

# ENEMY_TICK: seconds between checks of which enemies should be asleep. Higher: cheaper, slower to wake.
const ENEMY_TICK := 0.25

# TERMINAL_REACH: how far in pixels around a computer the player can stand and still use it.
# Higher: usable from further away. Lower: the player must stand right in front of it.
const TERMINAL_REACH := 40.0

var _enemy_clock := 0.0
var _pits: Array[PitHazard] = []
var _player_node: Node2D
var _lasers := {}      # id -> LaserField
var _screens_at := {}  # Vector2i(column, row of a machine's letter) -> its MonitorScreens
var _rotations := {}                   # Vector2i(column, row) -> degrees: the turned tiles (see LevelFile.turn())
var _batch := SpriteBatch.new()       # the still tiles, drawn with a few nodes (see SpriteBatch); made at the end of _ready()
var sleeper := OffscreenSleeper.new() # puts everything that only animates (screens, lights, fans, saws, boxes, tokens, laser fields) to sleep while far from the camera

# GLOW_SLEEP_REACH: a pulsing light is kept awake while its glow (this many times its diameter, for the halo) is near the screen.
const GLOW_SLEEP_REACH := 3.0
var _lock_screens := {}   # laser id -> the gate computer's MonitorScreens
var _terminals: Array[Dictionary] = []   # {"rect": Rect2 (where to stand), "laser": id, "game": String, "hint": Label}
var _map: Array[String] = []    # the physics view of the level (see TileRegistry.physics_rows())
var _kinds: Array[String] = []  # the level as stored: one character per tile, including kinds the game has no built-in character for
var _data := {}   # the level file's data (player/terrain values, named objects, minigames); empty for the test level
var _goal_fired := false
var _fan_count := 0                      # the fans made so far (each gets its own speed and starting angle from its number)
var _glow_tex: GradientTexture2D
var _glow_mat: CanvasItemMaterial


# TILE_ROWS_PER_STEP: how many rows of the map are built in one step of the loading (the tiles are the longest part of building a level: a few rows at a time, so that the loading bar keeps moving).
const TILE_ROWS_PER_STEP := 2

var _kept: Array[Resource] = []       # pictures read in advance (the loading reads them one at a time, and this keeps them until the level uses them)


## Set before adding the level to the tree: `_ready()` then only reads the level's data, and the caller runs build_steps() to build it (see there).
var defer_build := false


func _ready() -> void:
	child_entered_tree.connect(_watch_token)
	LevelData.gravity_scale = 1.0
	LevelData.current_id = level_id
	_data = LevelData.data_for(level_id)   # empty for the test level
	if not _data.is_empty():
		player_tuning = _data.get("player", {})
		terrain_tuning = _data.get("terrain", {})
		LevelData.gravity_scale = float(terrain_tuning.get("gravity_scale", 1.0))
	_kinds = LevelData.map(level_id)             # every tile as the registry knows it
	_map = TileRegistry.physics_rows(_kinds)     # what each tile does (solid, one-way, ladder, hazard...): the rest of this class reads this
	_rotations = LevelData.rotations(level_id)
	var cols := _map[0].length()
	for r in _map.size():
		if _map[r].length() != cols:
			push_error("Level row %d has length %d, expected %d" % [r, _map[r].length(), cols])
	world_w = cols * T
	world_h = _map.size() * T

	add_child(sleeper)
	if not defer_build:
		for step in build_steps():
			(step["call"] as Callable).call()


# HEALTH_PICKUPS: the least and the most health pickups put in a level at random places (see place_health_pickups()). HAZARD_CLEARANCE / ENEMY_CLEARANCE / START_CLEARANCE: how many tiles away from a
# hazard (a deadly pit, spikes, a buzzsaw, a flame jet, a laser gate), from an enemy and from where the player starts and the exit door a pickup must be.
const HEALTH_PICKUPS := Vector2i(4, 5)
const HAZARD_CLEARANCE := 3
const ENEMY_CLEARANCE := 3
const START_CLEARANCE := 4

## Set to a number (0 or more) to make the random places of the health pickups the same every time (the tests); -1 makes them different each time a level is played.
static var pickup_seed := -1


## Put HEALTH_PICKUPS.x to HEALTH_PICKUPS.y health pickups (see HealthPickup) in the level, each at a random spot on a floor: the level is cut into as many equal parts along its length as there
## are pickups and one is put in each (so they are spread out, not bunched), at a spot with a floor under it and room above it, a flat stretch of at least two tiles, and clear of hazards,
## enemies, the start and the exit (HAZARD_CLEARANCE, ENEMY_CLEARANCE, START_CLEARANCE). Returns where they were put (the middle of each coin).
func place_health_pickups() -> Array[Vector2]:
	var placed: Array[Vector2] = []
	if DisplayServer.get_name() == "headless" and pickup_seed < 0:
		return placed              # (a headless run is the tests: a pickup at a random place would heal a hurt player in a test that is about something else; they set pickup_seed)
	var rng := RandomNumberGenerator.new()
	if pickup_seed >= 0:
		rng.seed = pickup_seed
	else:
		rng.randomize()
	var count := rng.randi_range(HEALTH_PICKUPS.x, HEALTH_PICKUPS.y)
	var blocked := _tiles_to_keep_clear_of()
	var spots: Array[Vector2i] = []
	for r in range(1, _map.size() - 1):
		for c in range(1, _map[r].length() - 1):
			if _is_pickup_spot(c, r) and not blocked.has(Vector2i(c, r)):
				spots.append(Vector2i(c, r))
	var cols := _map[0].length()
	for part in count:
		var from := cols * part / count
		var to := cols * (part + 1) / count
		var here := spots.filter(func(cell: Vector2i) -> bool: return cell.x >= from and cell.x < to)
		if here.is_empty():
			continue
		var cell: Vector2i = here[rng.randi_range(0, here.size() - 1)]
		var at := Vector2((cell.x + 0.5) * T, (cell.y + 0.5) * T)
		HealthPickup.lie_at(self, at)
		placed.append(at)
	return placed


## A spot a health pickup may lie at: an empty tile with a floor under it (a block or a ledge) and an empty tile over it, and the floor goes on at the side (not a lone pillar).
func _is_pickup_spot(c: int, r: int) -> bool:
	if _cell(c, r) != "." or _cell(c, r - 1) != ".":
		return false
	var floor_here := _is_solid(c, r + 1) or _cell(c, r + 1) == "="
	var floor_beside := _is_solid(c + 1, r + 1) or _cell(c + 1, r + 1) == "=" or _is_solid(c - 1, r + 1) or _cell(c - 1, r + 1) == "="
	return floor_here and floor_beside


## Every tile a health pickup must not be on: those within HAZARD_CLEARANCE tiles of a hazard (a deadly pit, spikes, a buzzsaw, a flame jet, a laser gate), within ENEMY_CLEARANCE of an enemy or
## the exit, and within START_CLEARANCE of where the player starts (the last two only if `with_enemies_and_start`: a respawn is not kept from the start). A set of tiles (a Dictionary with a true for each).
func _tiles_to_keep_clear_of(with_enemies_and_start := true) -> Dictionary:
	var pits := {}
	for kind in SpriteLibrary.PIT_KINDS:
		pits[SpriteLibrary.PIT_KINDS[kind]] = true
	var blocked := {}
	for r in _map.size():
		for c in _map[r].length():
			var ch := _map[r][c]
			var kind := TileRegistry.kind_for_char(_kinds[r][c]) if _kinds[r][c] != ch else {}
			if "^vZ".contains(ch) or pits.has(ch) or (ch >= "1" and ch <= "9") or str(kind.get("behavior", "")) == "flame_jet":
				_block_around(blocked, c, r, HAZARD_CLEARANCE)
			elif with_enemies_and_start and (ch == "B" or ch == "E" or DroneSkin.CHARS.has(ch)):
				_block_around(blocked, c, r, ENEMY_CLEARANCE)
	if with_enemies_and_start:
		_block_around(blocked, floori(spawn.x / T), floori(spawn.y / T) - 1, START_CLEARANCE)
	return blocked


## Mark the tiles less than `clearance` tiles from (c, r) (a square round it) in `blocked`.
func _block_around(blocked: Dictionary, c: int, r: int, clearance: int) -> void:
	for dr in range(1 - clearance, clearance):
		for dc in range(1 - clearance, clearance):
			blocked[Vector2i(c + dc, r + dr)] = true


# RESPAWN_FLOOR_REACH: how many rows below where the player died a floor is looked for (they died on the ground or a little above it; further down they were in the air over a drop).
const RESPAWN_FLOOR_REACH := 3

## Where the player stands up again after dying at `point` (the feet) from `cause` ("pit" for a deadly pit, else "health" or "fall"): where they died, if that is a safe spot (on a floor, clear of
## hazards and enemies, see HAZARD_CLEARANCE and ENEMY_CLEARANCE); if not (they fell into a pit, died in the air over a drop, or next to what killed them) the nearest safe spot to the left of it
## (safe_spot_left_of()). The level's start if there is none.
func respawn_point(cause: String, point: Vector2) -> Vector2:
	var hazards := _tiles_to_keep_clear_of(false)
	if cause != "pit":
		var column := floori(point.x / T)
		var death_row := floori((point.y - 1.0) / T)
		for row in range(death_row, death_row + RESPAWN_FLOOR_REACH + 1):
			if _is_safe_spot(column, row, hazards):
				return Vector2(point.x, point.y if row == death_row else float((row + 1) * T))
	return safe_spot_left_of(point, hazards)


## The nearest safe spot to the left of `point` (looking at each column in turn, the row nearest to point's), then (if there is none) to the right, or the start if there is none at all: a spot with
## a floor under it and room above it, clear of hazards (`hazards`, from _tiles_to_keep_clear_of(false), made if it is not given) and of the enemies there are now.
func safe_spot_left_of(point: Vector2, hazards: Dictionary = {}) -> Vector2:
	if hazards.is_empty():
		hazards = _tiles_to_keep_clear_of(false)
	var column := floori(point.x / T)
	var row := floori((point.y - 1.0) / T)
	var cols := _map[0].length()
	for c in range(mini(column, cols - 1), -1, -1):
		var best := -1
		for r in range(1, _map.size() - 1):
			if _is_safe_spot(c, r, hazards) and (best < 0 or absi(r - row) < absi(best - row)):
				best = r
		if best >= 0:
			return Vector2((c + 0.5) * T, (best + 1) * T)
	for c in range(column + 1, cols):                         # (nothing to the left: the nearest one to the right)
		for r in range(1, _map.size() - 1):
			if _is_safe_spot(c, r, hazards):
				return Vector2((c + 0.5) * T, (r + 1) * T)
	return spawn


## True if a player may stand up at the tile (c, r): empty with room above, a floor under it (a block or a ledge), clear of `hazards` and of every enemy now alive (ENEMY_CLEARANCE tiles).
func _is_safe_spot(c: int, r: int, hazards: Dictionary) -> bool:
	if not _is_open(c, r) or not _is_open(c, r - 1) or hazards.has(Vector2i(c, r)):
		return false
	if not (_is_solid(c, r + 1) or _cell(c, r + 1) == "="):
		return false
	var middle := Vector2((c + 0.5) * T, (r + 0.5) * T)
	for enemy in get_tree().get_nodes_in_group(Groups.ENEMIES):
		if enemy is Node2D and absf((enemy as Node2D).global_position.x - middle.x) < ENEMY_CLEARANCE * T and absf((enemy as Node2D).global_position.y - middle.y) < ENEMY_CLEARANCE * T:
			return false
	return true


## The work of building the level, in the pieces it is done in: run them one after the other (in this order) before using the level. `_ready()` does it all at once unless `defer_build` is set, which
## is what Main does behind a loading screen, a piece at a time (see LoadSequence), so that building a level never makes a frame of the game long. Each piece has the name it is told by in the loading report.
func build_steps() -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	for path in LevelBackground.picture_paths(LevelData.background_dir(level_id)):        # (the pictures of the background are read one at a time: they are what takes longest)
		steps.append({"name": "background pictures", "call": func() -> void: _kept.append(load(path))})
	steps.append_array([
		{"name": "background", "call": _build_backdrop},
		{"name": "edges", "call": _build_side_padding},
	])
	for first in range(0, _map.size(), TILE_ROWS_PER_STEP):
		steps.append({"name": "tiles", "call": _build_tile_rows.bind(first, first + TILE_ROWS_PER_STEP)})
	steps.append_array([
		{"name": "colliders", "call": _build_solid_colliders},
		{"name": "ledges", "call": _build_ledges},
		{"name": "falling ledges", "call": _build_falling_ledges},
		{"name": "barriers", "call": _build_barriers},
		{"name": "ladders", "call": _build_ladders},
		{"name": "laser gates", "call": _build_lasers},
		{"name": "terminals", "call": _build_terminals},
		{"name": "pits", "call": _build_pits},
		{"name": "health pickups", "call": place_health_pickups},
		{"name": "batched tiles", "call": func() -> void: _batch.flush(self)},
	])
	return steps


# ---------- map helpers ----------

## True if the world point is inside a wall, a block or a ledge: what a jet of flame cannot pass (see FlameJet.measure()).
func blocks_flame(point: Vector2) -> bool:
	var cell := _cell(floori(point.x / T), floori(point.y / T))
	return SOLID.contains(cell) or cell == "="


func _cell(c: int, r: int) -> String:
	if r < 0 or r >= _map.size() or c < 0 or c >= _map[r].length():
		return "#"  # out of bounds counts as solid wall
	return _map[r][c]


## True if the tile (c, r) is empty air: nothing in it but, at most, the mark of where the hero starts.
func _is_open(c: int, r: int) -> bool:
	var cell := _cell(c, r)
	return cell == "." or cell == START_MARK


func _is_solid(c: int, r: int) -> bool:
	return SOLID.contains(_cell(c, r))


## Every token in the level sleeps while far off: those that lie in it from the start and those an enemy drops.
func _watch_token(node: Node) -> void:
	if node is Token:
		sleeper.watch_moving(node, Vector2.ONE * Token.RADIUS * 2.0)


## A still picture of a tile (it is not a node: SpriteBatch draws it with all the others that look the same).
func _place(sprite_name: String, c: int, r: int, z: int = 0, tint: Color = Color.WHITE) -> void:
	_batch.add(SpriteLibrary.tile(sprite_name), Vector2(c * T, r * T), z, tint, _turn(c, r))


## The picture of a tile as a node of its own, for the things that need one (a lamp has a glow of its own, a decor tile may have pulsing lights on it).
func _place_node(sprite_name: String, c: int, r: int, z: int = 0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = SpriteLibrary.tile(sprite_name)
	s.centered = false
	s.transform = _turn(c, r) * Transform2D(0.0, Vector2(c * T, r * T))
	s.z_index = z
	add_child(s)
	return s


## A solid thing you can stand on (ground edge, ledge, block): place it and give it a soft shadow on what is behind it.
func _place_solid(sprite_name: String, c: int, r: int) -> void:
	_place(sprite_name, c, r)
	if FOREGROUND_SHADOW_COLOR.a > 0.0:
		var shadow := Transform2D(0.0, FOREGROUND_SHADOW_OFFSET) * _turn(c, r) * Transform2D(0.0, -FOREGROUND_SHADOW_OFFSET)   # (turned with its tile)
		_batch.add(SpriteLibrary.tile(sprite_name), Vector2(c * T, r * T) + FOREGROUND_SHADOW_OFFSET, -1, FOREGROUND_SHADOW_COLOR, shadow)   # (over the scenery, under the solid tile and the player)


## A decor tile as a node (the siren and the lamp have lights on them, a decor tile of the registry may have pulsing ones).
func _decor(sprite_name: String, c: int, r: int, z: int = -5, tint: Color = Color(0.78, 0.82, 0.95)) -> Sprite2D:
	var s := _place_node(sprite_name, c, r, z)
	s.modulate = tint
	return s


## How far (degrees clockwise) the tile in cell (c, r) is turned, and the transform that turns a picture of it where it lies.
func _degrees(c: int, r: int) -> int:
	return int(_rotations.get(Vector2i(c, r), 0))


func _turn(c: int, r: int) -> Transform2D:
	var degrees := _degrees(c, r)
	return Transform2D.IDENTITY if degrees == 0 else Geom.turned_about(Vector2(c + 0.5, r + 0.5) * T, degrees)


## Pick <prefix>_start / _middle / _end (and _single when available) from neighbours.
func _run_name(prefix: String, ch: String, c: int, r: int, has_single: bool) -> String:
	var l := _cell(c - 1, r) == ch
	var rt := _cell(c + 1, r) == ch
	if l and rt:
		return prefix + "_middle"
	if rt:
		return prefix + "_start"
	if l:
		return prefix + "_end"
	return prefix + ("_single" if has_single else "_start")


## Ground, or the deck on top of a ladder (which continues the ground line).
func _joins_ground(c: int, r: int) -> bool:
	var ch := _cell(c, r)
	return ch == "#" or (ch == "H" and _cell(c, r - 1) != "H")


func _ground_name(c: int, r: int) -> String:
	if _cell(c, r - 1) == "#":
		return "ground_fill"
	var l := _joins_ground(c - 1, r)
	var rt := _joins_ground(c + 1, r)
	if l and rt:
		return "ground_middle"
	if rt:
		return "ground_start"
	if l:
		return "ground_end"
	return "ground_single"


# ---------- building ----------

## Build the tiles of the rows `first` up to (not including) `end` of the map.
func _build_tile_rows(first: int, end: int) -> void:
	for r in range(first, mini(end, _map.size())):
		for c in _map[r].length():
			match _map[r][c]:
				"#":
					var ground := _ground_name(c, r)
					if ground == "ground_fill":   # buried tiles: nothing behind them shows
						_place(ground, c, r)
					else:
						_place_solid(ground, c, r)
				"X": _place_solid("block_metal_x", c, r)
				"O": _place_solid("block_metal_orange", c, r)
				"=": _place_solid(_run_name("ledge", "=", c, r, true), c, r)
				"H": _place("ladder_top" if _cell(c, r - 1) != "H" else "ladder_middle", c, r, -2)
				"^":
					add_child(SpikeTrap.new(c, r, true, _degrees(c, r)))
				"v":
					add_child(SpikeTrap.new(c, r, false, _degrees(c, r)))
				"Z":
					var saw := Buzzsaw.new(c, r, _degrees(c, r))
					add_child(saw)
					sleeper.watch(saw.blade, Rect2(c * T, r * T, T, T))
				"k": _decor(_run_name("panel_controls", "k", c, r, false), c, r)
				"w": _decor(_run_name("panel_dark", "w", c, r, false), c, r)
				"r": _place(_run_name("rail_thin", "r", c, r, false), c, r, -4)
				"m": _decor("monitor_text", c, r)
				"t": _decor("monitor_tv_text", c, r)
				"g": _decor("gear_full", c, r, -6)
				"i":
					var orange := int(c / 2.0) % 2 == 0
					var siren := _decor("siren_orange" if orange else "siren_blue", c, r, -3, Color.WHITE)
					_add_light(siren, c, SIREN_LENS, LIGHT_ORANGE if orange else LIGHT_BLUE, 90.0)
				"l":
					var lamp := _decor("lamp_pole_green", c, r, -3, Color.WHITE)
					_add_light(lamp, c, LAMP_LENS, LIGHT_GREEN, 70.0)
				"c": _decor("canister_blue_vertical" if c % 2 == 0 else "canister_yellow_vertical", c, r, -3)
				"~": _place(_run_name("slime_floor", "~", c, r, true), c, r, -1)
				START_MARK: spawn = Vector2((c + 0.5) * T, (r + 1) * T)
				"E": _build_exit(c, r)
				"B": _spawn_bro(c, r)
				_:
					if DroneSkin.CHARS.has(_map[r][c]):
						_spawn_drone(c, r)
					elif MACHINES.has(_map[r][c]):
						_build_machine(MACHINES[_map[r][c]], c, r)
					elif TileRegistry.is_generic(_kinds[r][c]):
						_build_generic(TileRegistry.kind_for_char(_kinds[r][c]), c, r)


## A tile of a kind that is only an entry in the tile registry (no code of its own): `behavior` says what it is.
func _build_generic(kind: Dictionary, c: int, r: int) -> void:
	var sprite: Dictionary = kind.get("sprite", {})
	match str(kind.get("behavior", "")):
		"solid":   # a block to stand on: the collider comes from the '@' in the physics map
			_place_solid(str(sprite.get("tile", "")), c, r)
		"decor":   # a picture behind the player; the kind may set its depth (`z`) and `tint` (a [r, g, b] list)
			var tint := Color(0.78, 0.82, 0.95)
			if kind.has("tint"):
				var t: Array = kind["tint"]
				tint = Color(float(t[0]), float(t[1]), float(t[2]))
			var glows: Array = kind.get("glows", [])
			if glows.is_empty():
				_place(str(sprite.get("tile", "")), c, r, int(kind.get("z", -5)), tint)
				return
			var decor := _decor(str(sprite.get("tile", "")), c, r, int(kind.get("z", -5)), tint)
			for glow: Dictionary in glows:   # lights on the tile that glow and dim (a pit's warning sign has two, one bright while the other is dim)
				var colour: Array = glow["color"]
				var pulse := GlowPulse.make(Vector2(float(glow["at"][0]), float(glow["at"][1])), Color(float(colour[0]), float(colour[1]), float(colour[2])), float(glow["size"]), float(glow["phase"]))
				decor.add_child(pulse)
				var reach := float(glow["size"]) * GLOW_SLEEP_REACH
				sleeper.watch(pulse, Rect2(decor.transform * pulse.position - Vector2(reach, reach) / 2.0, Vector2(reach, reach)))
		"flame_jet":   # a flamethrower hose, on a floor, a ceiling or a wall (turned like spikes); its on and off times are set in the level editor
			var jet := FlameJet.new(c, r, _degrees(c, r))
			if not _data.is_empty():
				jet.configure(LevelFile.object_at(_data, c, r).get("props", {}))
			add_child(jet)
			jet.measure(blocks_flame)       # (a jet stops at a wall, a ledge or a ceiling in its way)
			sleeper.watch(jet.look, jet.reach())
		"falling_ledge":   # a ledge that gives way: built a whole row at a time (_build_falling_ledges())
			pass
		"barrier":   # an invisible wall: the collider comes from the '|' in the physics map; nothing is drawn
			pass
		"health_pickup":   # a health pickup put here by hand (the random ones are place_health_pickups())
			HealthPickup.lie_at(self, Vector2((c + 0.5) * T, (r + 0.5) * T))
		"token":     # a Token lying in the level (the player picks it up; see Token)
			Token.place(self, Vector2((c + 0.5) * T, (r + 0.5) * T))      # (watched by _watch_token())
		"powerup":   # a floating box: jump on it for a vehicle (not solid, so nothing in the physics map)
			var box := PowerUpBox.new()
			box.position = Vector2((c + 0.5) * T, (r + 0.5) * T)
			add_child(box)
			sleeper.watch(box, box.rect())
		"machine":   # a decor machine with a footprint, like the GPU rack
			var fp: Array = kind.get("footprint", [1, 1])
			_build_machine({"sprite": str(sprite.get("machine", "")), "w": int(fp[0]), "h": int(fp[1])}, c, r)


## Decorative wall tiles beyond the left and right edges (see side_padding). No colliders: the
## map's own edge walls are the real boundary.
func _build_side_padding() -> void:
	if side_padding <= 0:
		return
	var cols_extra := ceili(float(side_padding) / T)
	var map_cols := _map[0].length()
	for r in _map.size():
		for i in cols_extra:
			_place("ground_fill", -1 - i, r)
			_place("ground_fill", map_cols + i, r)


## Soft additive halo on a lamp, pulsing slowly. Each light starts at its own phase
## (from its column) so a row of them doesn't blink in unison.
func _add_light(lamp: Sprite2D, c: int, lens: Vector2, color: Color, radius: float) -> void:
	var glow := Sprite2D.new()
	glow.texture = _glow_texture()
	glow.material = _glow_material()
	glow.position = lamp.transform * lens
	glow.scale = Vector2.ONE * (radius * 2.0 / float(_glow_texture().width))
	glow.modulate = Color(color, GLOW_MIN)
	glow.z_index = -2  # above the lamp, below the player
	add_child(glow)
	lamp.modulate = Color(LAMP_DIM, LAMP_DIM, LAMP_DIM)
	# (the pulse belongs to the lamp, so it stops while the lamp sleeps, and the glow with it)
	sleeper.watch(lamp, Rect2(glow.position - Vector2(radius, radius), Vector2(radius, radius) * 2.0))
	_pulse_light(lamp, glow, color, fmod(c * 0.37, LIGHT_PERIOD))


func _pulse_light(lamp: Sprite2D, glow: Sprite2D, color: Color, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	var half := LIGHT_PERIOD / 2.0
	var tw := lamp.create_tween().set_loops()
	tw.set_trans(Tween.TRANS_SINE)
	tw.tween_property(glow, "modulate", Color(color, GLOW_MAX), half)
	tw.parallel().tween_property(lamp, "modulate", Color.WHITE, half)
	tw.tween_property(glow, "modulate", Color(color, GLOW_MIN), half)
	tw.parallel().tween_property(lamp, "modulate", Color(LAMP_DIM, LAMP_DIM, LAMP_DIM), half)


func _glow_texture() -> GradientTexture2D:
	if _glow_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		grad.colors = PackedColorArray([Color(1, 1, 1, 1.0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0)])
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = grad
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 128
		_glow_tex.height = 128
	return _glow_tex


func _glow_material() -> CanvasItemMaterial:
	if _glow_mat == null:
		_glow_mat = CanvasItemMaterial.new()
		_glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _glow_mat


## Place a machine so its bottom edge sits on the floor line of tile (c, r), growing
## right and up. Its LED/screen overlays blink in two alternating groups.
func _build_machine(def: Dictionary, c: int, r: int) -> void:
	var pos := Vector2(c * T, (r + 1 - int(def["h"])) * T)
	var sprite_name: String = def["sprite"]
	# Soft shadow cast onto the wall behind: separates the machine from the background.
	var shadow := Sprite2D.new()
	shadow.texture = SpriteLibrary.machine(sprite_name + "_shadow")
	shadow.centered = false
	shadow.position = pos - Vector2(MACHINE_SHADOW_PAD, MACHINE_SHADOW_PAD) + MACHINE_SHADOW_OFFSET
	shadow.z_index = -6
	add_child(shadow)
	var base := Sprite2D.new()
	base.texture = SpriteLibrary.machine(sprite_name)
	base.centered = false
	base.position = pos
	base.z_index = -5
	# Scenery machines sit slightly behind the things you can stand on; the terminal you use does not.
	var tint := MACHINE_TINT if sprite_name == MACHINES["L"]["sprite"] else MACHINE_TINT * BACKDROP_PROP_TINT
	base.modulate = tint
	add_child(base)
	# Machines with fans (positions come from the generator, see MachineFans) get a blade
	# sprite over each fan housing; _process() spins them.
	for centre in MachineFans.centres(sprite_name):
		_add_fan(pos + centre, tint)
	# Machines with monitors get a live display over each blank screen (rectangles come from the generator).
	var screens := MachineScreens.rects(sprite_name)
	for key in screens:
		var rect: Rect2 = screens[key]
		var screen := _add_screen(SCREEN_KINDS[key], pos + rect.position, rect.size, tint)
		sleeper.watch(screen, Rect2(pos + rect.position, rect.size))
		if not _screens_at.has(Vector2i(c, r)):
			_screens_at[Vector2i(c, r)] = []
		_screens_at[Vector2i(c, r)].append(screen)
	var half := MACHINE_BLINK_PERIOD / 2.0
	for i in 2:
		var leds := Sprite2D.new()
		leds.texture = SpriteLibrary.machine("%s_leds_%s" % [sprite_name, "ab"[i]])
		leds.centered = false
		leds.position = pos
		leds.z_index = -4
		leds.modulate = Color(tint, MACHINE_BLINK_LOW)
		add_child(leds)
		sleeper.watch(leds, Rect2(pos, leds.texture.get_size()))
		# Group B runs half a cycle behind A; each machine gets its own offset from its column.
		_blink_machine(leds, fmod(c * 0.29 + i * half, MACHINE_BLINK_PERIOD))


## One spinning fan: a blade sprite centred on `at`.
func _add_fan(at: Vector2, tint: Color) -> void:
	var blades := Spinner.new()
	blades.texture = SpriteLibrary.machine(MachineFans.FAN_SPRITE)
	blades.position = at
	blades.z_index = -4  # over the machine, under the player
	blades.modulate = tint
	# Vary speed and starting angle from the fan's index so neighbours never match.
	var spread := fmod(_fan_count * 0.381966, 1.0)
	_fan_count += 1
	blades.rotation = spread * TAU
	blades.speed = lerpf(FAN_SPIN_MIN, FAN_SPIN_MAX, spread)
	add_child(blades)
	var size := blades.texture.get_size()
	sleeper.watch(blades, Rect2(at - size / 2.0, size))


## One live monitor screen drawn over a blank screen in a machine image.
func _add_screen(screen_kind: MonitorScreen.Kind, at: Vector2, screen_size: Vector2, tint: Color) -> MonitorScreen:
	var screen := MonitorScreen.new()
	screen.position = at
	screen.z_index = -4  # over the machine, under the player
	screen.modulate = tint
	screen.setup(screen_kind, screen_size, hash(at))  # seeded by position so screens differ
	add_child(screen)
	return screen


func _process(delta: float) -> void:
	_update_terminal_hints()
	_enemy_clock += delta
	if _enemy_clock >= ENEMY_TICK:
		_enemy_clock = 0.0
		_wake_nearby_enemies()
		_wake_nearby_pits()


# ---------- lasers and computers ----------

## An AI Bro standing on the tile below the map marker "B".
func _spawn_bro(c: int, r: int) -> void:
	# A Bro needs flat ground to pace on; one placed where there is not enough is skipped (with a warning)
	if LevelData.bro_flat_span(_map, c, r) < LevelData.bro_min_flat_tiles():
		push_warning("AI Bro at (%d, %d) not spawned: it needs %d tiles of flat ground, %d tiles high" % [c, r, LevelData.bro_min_flat_tiles(), LevelData.bro_headroom_tiles()])
		return
	var bro := AIBro.new()
	if not _data.is_empty():
		var entry := LevelFile.object_at(_data, c, r)   # values and a name set in the level editor
		bro.configure(entry.get("props", {}), str(entry.get("name", "")))
	bro.position = Vector2((c + 0.5) * T, (r + 1) * T)
	add_child(bro)


## A searcher drone hovering in the middle of the tile of its marker (the letter says which skin, see DroneSkin.CHARS).
func _spawn_drone(c: int, r: int) -> void:
	var drone := Drone.new()
	drone.skin_id = DroneSkin.CHARS[_map[r][c]]
	if not _data.is_empty():
		var entry := LevelFile.object_at(_data, c, r)   # values and a name set in the level editor
		drone.configure(entry.get("props", {}), str(entry.get("name", "")))
	drone.position = Vector2((c + 0.5) * T, (r + 0.5) * T)
	add_child(drone)


## Deadly pits: every connected block of one liquid character (see SpriteLibrary.PIT_KINDS: A toxic waste,
## F lava, N nuclear waste, W piranha tank) becomes a PitHazard. Whoever falls in dies (PitHazard). Ordinary
## spikes are SpikeTrap and only hurt.
func _build_pits() -> void:
	var kinds := {}
	for kind in SpriteLibrary.PIT_KINDS:
		kinds[SpriteLibrary.PIT_KINDS[kind]] = kind
	var seen := {}
	for r in _map.size():
		for c in _map[r].length():
			var ch := _map[r][c]
			if not kinds.has(ch) or seen.has(Vector2i(c, r)):
				continue
			# the pit is a rectangle: extend right along the row, then down while the whole row matches
			var w := 1
			while c + w < _map[r].length() and _map[r][c + w] == ch:
				w += 1
			var h := 1
			while r + h < _map.size() and _row_is(ch, c, r + h, w):
				h += 1
			for yy in h:
				for xx in w:
					seen[Vector2i(c + xx, r + yy)] = true
			var tank_values := {}
			if not _data.is_empty():
				tank_values = LevelFile.object_at(_data, c, r).get("props", {})
			var pit := PitHazard.new(kinds[ch], Rect2(c * T, r * T, w * T, h * T), tank_values)
			_pits.append(pit)
			add_child(pit)
			for yy in h:   # the walls of the tank: whoever is in the pit is behind them, not drawn over them
				_cover_pit_wall(c - 1, r + yy)
				_cover_pit_wall(c + w, r + yy)
			for xx in range(-1, w + 1):   # and its floor (and the corners): nothing that dives, like a fireball's flame, shows below the liquid
				_cover_pit_wall(c + xx, r + h)


## A second copy of the solid tile beside or under a pit, drawn in front of the player and the creatures (at the liquid's depth,
## PitHazard.LIQUID_Z): the player's sprite is wider than their body, so someone who has fallen into a pit next to its edge would
## otherwise show their arms over the wall tile, and a creature leaping out (a fireball's long flame) would show past the floor of
## the pit. The copies are only beside the rows of the liquid and under it, so anyone standing on the ground is not covered.
func _cover_pit_wall(c: int, r: int) -> void:
	var tile := ""
	match _cell(c, r):
		"#":
			tile = _ground_name(c, r)
		"X":
			tile = "block_metal_x"
		"O":
			tile = "block_metal_orange"
	if tile != "":
		_place(tile, c, r, PitHazard.LIQUID_Z)


func _row_is(ch: String, c: int, r: int, w: int) -> bool:
	for xx in w:
		if _cell(c + xx, r) != ch:
			return false
	return true


## One LaserField per digit in the map (all cells of one id must form a single vertical run).
func _build_lasers() -> void:
	var spans := {}   # id -> [column, first row, last row]
	for r in _map.size():
		for c in _map[r].length():
			var ch := _map[r][c]
			if ch >= "1" and ch <= "9":
				if not spans.has(ch):
					spans[ch] = [c, r, r]
				else:
					spans[ch][2] = r
	for id in spans:
		var s: Array = spans[id]
		var field := LaserField.new()
		add_child(field)
		var area := Rect2(s[0] * T, s[1] * T, T, (s[2] - s[1] + 1) * T)
		field.setup(id, area)
		sleeper.watch(field, area)
		_lasers[id] = field


## The computers from LevelData.terminals(): the spot the player must stand on, a hint label, and the laser they run.
func _build_terminals() -> void:
	for t in LevelData.terminals(level_id):
		var letter := _cell(t["c"], t["r"])
		if not MACHINES.has(letter):
			push_error("Terminal at (%d, %d) is not on a machine letter" % [t["c"], t["r"]])
			continue
		var def: Dictionary = MACHINES[letter]
		var body := Rect2(t["c"] * T, (t["r"] + 1 - int(def["h"])) * T, int(def["w"]) * T, int(def["h"]) * T)
		var hint := Label.new()
		hint.text = KeyBindings.prompt(InputActions.INTERACT)
		hint.add_theme_font_size_override("font_size", 20)
		hint.add_theme_color_override("font_color", Color(0.6, 1.0, 0.7))
		hint.add_theme_color_override("font_outline_color", Color.BLACK)
		hint.add_theme_constant_override("outline_size", 8)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.size = Vector2(body.size.x, 40)
		hint.position = Vector2(body.position.x, body.position.y - 48)
		hint.z_index = 5
		hint.visible = false
		add_child(hint)
		_lock_screens[t["laser"]] = _screens_at.get(Vector2i(t["c"], t["r"]), [])
		_terminals.append({
			"rect": body.grow_individual(TERMINAL_REACH, 0, TERMINAL_REACH, 0),
			"laser": t["laser"], "game": t["game"], "hint": hint, "hint_home": hint.position,
		})


func _player_box(feet: Vector2) -> Rect2:
	return Rect2(feet.x - Player.BODY_SIZE.x / 2.0, feet.y - Player.BODY_SIZE.y, Player.BODY_SIZE.x, Player.BODY_SIZE.y)


## The player node (looked up once and kept).
func _player_ref() -> Node2D:
	if _player_node == null or not is_instance_valid(_player_node):
		_player_node = get_tree().get_first_node_in_group(Groups.PLAYER) as Node2D
	return _player_node


## Only enemies near the player are awake; the rest sleep (see ENEMY_ACTIVE_RANGE).
func _wake_nearby_enemies() -> void:
	var player := _player_ref()
	if player == null:
		return
	for e in get_tree().get_nodes_in_group(Groups.ENEMIES):
		if e is PitCreature:
			continue   # a pit's creatures sleep and wake with their pit (see _wake_nearby_pits)
		if e.has_meta("always_awake"):
			continue   # (the boss stage's bros come from far away and must keep moving)
		e.set_active(absf(e.global_position.x - player.global_position.x) <= ENEMY_ACTIVE_RANGE)


## Only pits on screen, or within PIT_ACTIVE_BUFFER pixels of it, are awake; the rest are silent until the player gets near.
func _wake_nearby_pits() -> void:
	if _pits.is_empty():
		return
	var viewport := get_viewport()
	var screen: Rect2 = viewport.get_canvas_transform().affine_inverse() * viewport.get_visible_rect()   # the screen, in world pixels
	var awake := screen.grow(PIT_ACTIVE_BUFFER)
	for pit in _pits:
		pit.set_active(awake.intersects(pit.liquid_rect()))


func _update_terminal_hints() -> void:
	if _terminals.is_empty():
		return
	var player := _player_ref()
	for t in _terminals:
		var near: bool = player != null and _player_box(player.global_position).intersects(t["rect"])
		t["hint"].visible = near and laser_is_on(t["laser"])
		# In a vehicle the prompt rides above the vehicle's energy bar (the usual spot is where the vehicle's body and bar are).
		var hint: Label = t["hint"]
		if hint.visible:
			hint.text = KeyBindings.prompt(InputActions.INTERACT)      # (the player may have changed the key in the settings)
		if near and player is Player and (player as Player).mech != null:
			hint.position = Vector2(player.global_position.x - hint.size.x / 2.0, player.global_position.y - Mech.SIZE_IN_PLAYERS * Player.BODY_SIZE.y - 68.0)
		else:
			hint.position = t["hint_home"]


## True if the field with this id exists and is on.
func laser_is_on(id: String) -> bool:
	return _lasers.has(id) and _lasers[id].on


## Switch a laser field on or off.
func set_laser(id: String, on: bool) -> void:
	if _lasers.has(id):
		_lasers[id].set_on(on)
	for screen in _lock_screens.get(id, []):
		screen.set_locked(on)


## The player beat the puzzle of the computer that runs the laser `id`: the field goes off.
func unlock_gate(id: String) -> void:
	set_laser(id, false)


## The player pressed "use" while standing at feet position `feet`. If that is in reach of a computer
## whose laser is still on, ask for its puzzle and return true.
func try_interact(feet: Vector2) -> bool:
	for t in _terminals:
		if _player_box(feet).intersects(t["rect"]) and laser_is_on(t["laser"]):
			hack_requested.emit(t["laser"], t["game"])
			return true
	return false


func _blink_machine(leds: Sprite2D, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	var half := MACHINE_BLINK_PERIOD / 2.0
	var tw := leds.create_tween().set_loops()        # (it stops while the LEDs sleep)
	tw.set_trans(Tween.TRANS_SINE)
	tw.tween_property(leds, "modulate:a", 1.0, half)
	tw.tween_property(leds, "modulate:a", MACHINE_BLINK_LOW, half)


## The exit: a door standing on the floor of the exit's tile, in the middle of it. The player walks into it and the level is finished (see ExitDoor).
func _build_exit(c: int, r: int) -> void:
	var door := ExitDoor.new()
	door.position = Vector2((c + 0.5) * T, (r + 1) * T)
	add_child(door)
	door.entered.connect(_on_goal)


func _on_goal() -> void:
	if not _goal_fired:
		_goal_fired = true
		goal_reached.emit()


func _make_area(rect: Rect2) -> Area2D:
	var area := Area2D.new()
	area.position = rect.get_center()
	var shape := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = rect.size
	shape.shape = rs
	area.add_child(shape)
	add_child(area)
	return area


func _add_solid(rect: Rect2, one_way: bool = false, layer: int = PhysicsLayers.WORLD) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.position = rect.get_center()
	var shape := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = rect.size
	shape.shape = rs
	shape.one_way_collision = one_way
	body.add_child(shape)
	add_child(body)


## Merge solid tiles into the fewest rectangles (greedy) to avoid seams.
func _build_solid_colliders() -> void:
	var used := {}
	var rows := _map.size()
	var cols := _map[0].length()
	for r in rows:
		for c in cols:
			if used.has(Vector2i(c, r)) or not _is_solid(c, r):
				continue
			var w := 1
			while c + w < cols and _is_solid(c + w, r) and not used.has(Vector2i(c + w, r)):
				w += 1
			var h := 1
			while r + h < rows and _row_free(c, r + h, w, used):
				h += 1
			for yy in h:
				for xx in w:
					used[Vector2i(c + xx, r + yy)] = true
			_add_solid(Rect2(c * T, r * T, w * T, h * T))


func _row_free(c: int, r: int, w: int, used: Dictionary) -> bool:
	for xx in w:
		if not _is_solid(c + xx, r) or used.has(Vector2i(c + xx, r)):
			return false
	return true


## Invisible walls ('|' in the physics map): a collider only the player is stopped by, and nothing to see. Tiles stacked in a column are
## one collider.
func _build_barriers() -> void:
	for c in _map[0].length():
		var r := 0
		while r < _map.size():
			if _map[r][c] == TileRegistry.BARRIER_CHAR:
				var top := r
				while r < _map.size() and _map[r][c] == TileRegistry.BARRIER_CHAR:
					r += 1
				_add_solid(Rect2(c * T, top * T, T, (r - top) * T), false, PhysicsLayers.BARRIER)
			else:
				r += 1


func _build_ledges() -> void:
	for r in _map.size():
		var c := 0
		while c < _map[r].length():
			if _map[r][c] == "=":
				var start := c
				while c < _map[r].length() and _map[r][c] == "=":
					c += 1
				_add_solid(Rect2(start * T, r * T, (c - start) * T, 14), true)
			else:
				c += 1


## Falling ledges: each tile is a FallingLedge of its own, drawn as the part of the row it is in.
func _build_falling_ledges() -> void:
	var ch := TileRegistry.FALLING_LEDGE_CHAR
	for r in _map.size():
		for c in _map[r].length():
			if _map[r][c] != ch:
				continue
			var before := c > 0 and _map[r][c - 1] == ch
			var after := c + 1 < _map[r].length() and _map[r][c + 1] == ch
			var part := "middle" if before and after else ("end" if before else ("start" if after else "single"))
			var ledge := FallingLedge.new(c, r, part)
			if not _data.is_empty():
				ledge.configure(LevelFile.object_at(_data, c, r).get("props", {}))
			add_child(ledge)
			sleeper.watch(ledge.look, ledge.rect())


func _build_ladders() -> void:
	for c in _map[0].length():
		var r := 0
		while r < _map.size():
			if _cell(c, r) == "H":
				var top := r
				while _cell(c, r) == "H":
					r += 1
				ladders.append(Rect2(c * T, top * T, T, (r - top) * T))
				# Deck on top of the ladder: stand on it, climb up through it from below.
				# Own physics layer so the climbing player can ignore it (to climb back down).
				_add_solid(Rect2(c * T, top * T, T, 12), true, PhysicsLayers.LADDER_DECK)
			else:
				r += 1


# ---------- backdrop ----------

func _build_backdrop() -> void:
	var backdrop := LevelBackground.new()
	backdrop.dir = LevelData.background_dir(level_id)
	add_child(backdrop)

	# Light tint over the parallax art so gameplay tiles stay readable.
	var bd := Node2D.new()
	bd.z_index = -20
	add_child(bd)
	bd.draw.connect(func() -> void:
		bd.draw_rect(Rect2(0, 0, world_w, world_h), Color(0.04, 0.06, 0.11, 0.30)))
	bd.queue_redraw()
