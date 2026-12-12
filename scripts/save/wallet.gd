class_name Wallet
extends RefCounted
## The player's Tokens (the currency of the game, see Token) and what they have bought in the shop (see ShopPanel), kept between runs in a file (user://wallet.cfg). Tokens are picked up in
## the levels (add()) and spent in the shop (buy()); everything that shows them asks `tokens`, and `version` goes up whenever anything changes, so a screen that shows them can tell.
##
## A headless run (the automated tests) never reads or writes the player's own file, so a test always starts with nothing: no tokens, nothing bought.

# DEFAULT_FILE: where the wallet is kept. `file` is the one in use (a test points it somewhere else).
const DEFAULT_FILE := "user://wallet.cfg"

const SECTION := "wallet"
const KEY_TOKENS := "tokens"
const KEY_OWNED := "owned"
const KEY_COLLECTED := "collected"

static var file := DEFAULT_FILE

## How many Tokens the player has.
static var tokens := 0

## How many Tokens have been picked up in the levels in all, for ever (spending them in the shop does not lower it): every GameStats.COINS_PER_LIFE of them gives a life.
static var collected := 0

## The ids of what has been bought (an outfit's id: see WardrobeCatalog.OUTFITS).
static var owned: Array[StringName] = []

## Goes up every time the tokens or what is owned change.
static var version := 0

static var _loaded := false


## Put `count` Tokens in the wallet.
static func add(count: int) -> void:
	_ensure_loaded()
	if count <= 0:
		return
	tokens += count
	_changed()


## Tokens picked up in a level: they go in the wallet and are counted in `collected` (see GameStats.coin_collected(), which gives the lives they earn).
static func collect(count: int) -> void:
	_ensure_loaded()
	if count <= 0:
		return
	collected += count
	add(count)


## True if the wallet holds at least `price` Tokens.
static func can_afford(price: int) -> bool:
	_ensure_loaded()
	return tokens >= price


## True if `id` has been bought (or the debug option that unlocks every outfit is on: see DebugOptions).
static func owns(id: StringName) -> bool:
	_ensure_loaded()
	return owned.has(id) or DebugOptions.unlock_outfits()          # (the debug option: every outfit is unlocked)


## Buy `id` for `price` Tokens. False (nothing changes) if it is already bought or the wallet holds less than `price`.
static func buy(id: StringName, price: int) -> bool:
	_ensure_loaded()
	if owned.has(id) or tokens < price:
		return false
	tokens -= price
	owned.append(id)
	_changed()
	return true


## Own `id` without paying (what a test needs, and what a gift or a reward would use).
static func grant(id: StringName) -> void:
	_ensure_loaded()
	if not owned.has(id):
		owned.append(id)
		_changed()


## Forget everything, without touching the file: for tests.
static func forget() -> void:
	_loaded = true
	tokens = 0
	collected = 0
	owned = []
	version += 1


static func _changed() -> void:
	version += 1
	save()


## Write the wallet to its file (a headless run with the default file does not).
static func save() -> void:
	if file == DEFAULT_FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, KEY_TOKENS, tokens)
	cfg.set_value(SECTION, KEY_COLLECTED, collected)
	cfg.set_value(SECTION, KEY_OWNED, owned)
	cfg.save(file)


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if file == DEFAULT_FILE and DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	if cfg.load(file) != OK:
		return
	tokens = maxi(0, int(cfg.get_value(SECTION, KEY_TOKENS, 0)))
	collected = maxi(tokens, int(cfg.get_value(SECTION, KEY_COLLECTED, tokens)))       # (a wallet from before lives were counted: what it holds counts)
	for id in cfg.get_value(SECTION, KEY_OWNED, []):
		owned.append(StringName(str(id)))
