class_name GameStats
extends RefCounted
## The player's running totals, shown on the HUD (see Hud), and what the player carries from one level to the next. They live for the whole
## session, so they carry over from level to level; the game starts them again from zero when it restarts from the first level.

# KILL_SCORE: points for defeating an ordinary enemy (an AI Bro). PIT_CREATURE_SCORE: points for destroying a creature of a deadly pit (a piranha, a puffer
# fish or an eel; the lava's fireball cannot be destroyed, so it scores nothing). BOSS_HIT_SCORE: points for each hit on a boss. BOSS_SCORE: points for
# defeating a boss. REPAIR_SCORE: points for opening a power-up box while already in a vehicle (the vehicle is also repaired and its energy filled).
const KILL_SCORE := 100
const PIT_CREATURE_SCORE := 50
const BOSS_HIT_SCORE := 100
const BOSS_SCORE := 2500
const REPAIR_SCORE := 500

# START_LIVES: how many lives a game starts with: the one being played and the rest to come (4 in all). The player loses one each time they die and the game is over when none is left.
# COINS_PER_LIFE: how many coins (Tokens) picked up in the levels give one more life, each time the total picked up passes a multiple of this (see coin_collected()). MAX_LIVES: the most lives at once.
const START_LIVES := 4
const COINS_PER_LIFE := 1000
const MAX_LIVES := 9

static var score := 0

## The lives the player has now, the one being played included (see START_LIVES). It carries over from level to level like the score.
static var lives := START_LIVES

# carried: what the player takes into the next level: {"health": int, "energy": float, "mech": bool, "mech_hits": int, "mech_energy": float}, empty = nothing yet
# (a new game). Saved when a level is finished (save_player()), applied when the next one starts (apply_to()).
static var carried := {}

# terminal_games: the puzzle each computer of this run was given ("<level id>:<laser id>" -> puzzle name), so that leaving a computer's puzzle and using it again brings back the same one.
static var terminal_games := {}


## Raise the score, at once, however the level is going (an enemy dying while the level is being finished still counts). With a world position `at` the
## points also float up from that spot as a small text of their own (see ScorePopups).
static func add_score(points: int, at: Vector2 = Vector2.INF) -> void:
	score += points
	if at != Vector2.INF:
		ScorePopups.add(points, at)


## One more life (up to MAX_LIVES), with the small "+1" and the hero's icon floating up from `at` (above the player's head) if a position is given. Returns true if it was given.
static func add_life(at: Vector2 = Vector2.INF) -> bool:
	if lives >= MAX_LIVES:
		return false
	lives += 1
	if at != Vector2.INF:
		ScorePopups.add_life(at)
	return true


## The player died: one life less. Returns true if there is still a life to play, false if that was the last one (the game is over).
static func lose_life() -> bool:
	lives = maxi(0, lives - 1)
	return lives > 0


## `count` coins (Tokens) were picked up in a level at `at`: they go in the Wallet, and each COINS_PER_LIFE of them in all gives a life (the "+1" floats up from `at`).
static func coin_collected(count: int, at: Vector2 = Vector2.INF) -> void:
	var before := Wallet.collected / COINS_PER_LIFE
	Wallet.collect(count)
	for i in Wallet.collected / COINS_PER_LIFE - before:
		add_life(at)


## The mech is gone (destroyed, or lost with the player's life): a level that is started again (the boss fight after a defeat) must not give it back.
static func lose_mech() -> void:
	if not carried.is_empty():
		carried["mech"] = false


## The puzzle of the computer that runs `laser` in the level `level_id`: the one it was given earlier in this run, or `choose` (called once) picks it now and it is remembered until the run ends.
static func terminal_game(level_id: String, laser: String, choose: Callable) -> String:
	var key := "%s:%s" % [level_id, laser]
	if not terminal_games.has(key):
		terminal_games[key] = str(choose.call())
	return terminal_games[key]


## A new game: no score, nothing carried (the game ends after the boss level, and when it starts again from the first level).
static func reset() -> void:
	score = 0
	lives = START_LIVES
	carried = {}
	terminal_games = {}


## Remember the player's state to carry into the next level: their health and the vehicle they are in, with its damage and energy, and the player's own energy.
static func save_player(player: Player) -> void:
	carried = {"health": player.health, "energy": player.energy.level, "mech": player.mech != null,
			"mech_hits": player.mech.hits if player.mech != null else 0, "mech_energy": player.mech.energy.level if player.mech != null else 1.0}


## Give a player who has just been created what was carried from the last level (nothing in a new game): the same health, and the vehicle in the
## same state, with its damage showing.
static func apply_to(player: Player) -> void:
	if carried.is_empty():
		return
	player.health = clampi(int(carried["health"]), 1, player.max_health)
	player.health_changed.emit(player.health, player.max_health)
	player.energy.set_level(float(carried["energy"]))
	if bool(carried["mech"]):
		player.board_mech(true)
		player.mech.set_state(int(carried["mech_hits"]), float(carried["mech_energy"]))
