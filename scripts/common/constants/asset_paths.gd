class_name AssetPaths
extends RefCounted
## Where the game's pictures, sounds and data live, and one cached way to load them. No other script writes a "res://" path: add the folder or
## file here and load it through these helpers. (How the folders are organised: docs/project-layout.md.)

# ---- folders
#
# The pictures and sounds are all under ASSETS, grouped as  assets/<category>/<feature>/...  (the levels' data is not art: it is in LEVELS, below). What does not belong to one level
# (the tiles, machines, door, pit hazards, effects, power-ups, vehicles and the interface) is in assets/common/<feature>/; a level's own art is in assets/levels/<id>/.
const ASSETS := "res://assets/"
const COMMON := ASSETS + "common/"                      # art that does not belong to one level: used by every level, and by the title screen and the shop
const EFFECTS := COMMON + "effects/"                    # generic effects any vehicle, enemy or boss can use: explosion, smoke, fire, sparks, glows
const POWERUP_BOX := COMMON + "powerups/box/"           # the power-up box and its break frames
const MECH := COMMON + "vehicles/mech/"                 # the mech's own parts, its damage layers and its missile
const BUZZSAW := COMMON + "buzzsaw/"                    # the buzzsaw hazard's blade and floor slot (see Buzzsaw)
const FLAME_JET := COMMON + "flame_jet/"                # the flame of the flamethrower hose (see FlameJet)
const DRONES := COMMON + "drones/"                      # the searcher drones, a folder per skin (see DroneSkin)
const BOSS_SALTMAN := ASSETS + "bosses/saltman/"        # the boss's layers
const BOSS_SPRAY := BOSS_SALTMAN + "spray/"             # what the boss shoots: RAM stick, CPU, chipset
const UI_ICONS := COMMON + "ui/icons/"                  # icons of the puzzle window
const CAPTCHA := COMMON + "ui/captcha/"                 # the captcha minigame's pictures, riddles and credits
const CHARACTERS := ASSETS + "characters/"                # one folder per art style (see SpriteLibrary.CHARACTER_STYLES), then one per character
const HERO_LAYERS := CHARACTERS + "saboteur/player/"        # the hero's parts, a folder per part (head/, torso/, ...) holding one picture per pose (see OutfitComposer)
const PROJECTILES := ASSETS + "projectiles/pixel_art/"
const ENERGY_BLAST := ASSETS + "projectiles/energy_blast/"     # the martial-arts energy blast in flight and its burst (see HomingBlast)
const MUSIC := ASSETS + "audio/music/"
const SFX := ASSETS + "audio/sfx/"                      # the short sound effects (see Sfx)
const TITLE_LOGO := COMMON + "ui/title/logo.png"        # the title screen's logo

# Level art, shared by all levels (in assets/common/) and one background per level (assets/levels/<id>/background/).
const LEVEL_ART := ASSETS + "levels/"
const TILES_BASE := COMMON + "tiles/kenney_industrial/"      # the original tile art (the fallback)
const TILES_THEMED := COMMON + "tiles/data_center/"          # the themed tile art (preferred when a tile has one)
const MACHINES := COMMON + "machines/data_center/"
const PIT_HAZARDS := COMMON + "pit_hazards/"
const DOOR := COMMON + "door/"                                # the exit door's frame, corridor and leaf (see ExitDoor)

# Level data (not art): levels/<world>/<id>/<world>_<stage>_<title>.sablevel.json, and the tile registry every level shares.
const LEVELS := "res://levels/"
const LEVELS_COMMON := LEVELS + "common/"

# ---- files
const TILE_REGISTRY := LEVELS_COMMON + "tile_registry.json"
const CAPTCHA_MANIFEST := CAPTCHA + "manifest.json"
const MUSIC_LEVEL := MUSIC + "the_mountain_retro_game.mp3"
const MUSIC_BOSS := MUSIC + "ihatetuesdays_boss_fight.mp3"
const PROFANITY_WORDLIST := ASSETS + "data/profanity/wordlist.json"     # the words a name may not contain (from the better_profanity package; see ProfanityFilter)
const MAIN_SCENE := "res://scenes/main.tscn"                      # the game itself: a level
const TITLE_SCENE := "res://scenes/title.tscn"                    # the title screen (what the game starts on)
const DEFOCUS_SHADER := "res://scripts/ui/title/defocus.gdshader"        # puts a picture out of focus (the title screen's distant backdrop)
const PART_FLASH_SHADER := "res://scripts/vehicle/part_flash.gdshader"       # turns a picture white (the mech parts at the flash)

static var _textures := {}


## A picture, loaded once and kept.
static func texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]


## A picture from assets/common/effects/ by name ("spark", "smoke_2").
static func effect(name: String) -> Texture2D:
	return texture(EFFECTS + name + ".png")


## The frame `index` (0-based) of an effect whose pictures are numbered from 1 ("explosion_1" ...).
static func effect_frame(name: String, index: int) -> Texture2D:
	return effect("%s_%d" % [name, index + 1])


## A picture of the energy blast by name ("blast_fly_1", "blast_hit_3").
static func energy_blast(name: String) -> Texture2D:
	return texture(ENERGY_BLAST + name + ".png")


## A picture from the mech's folder by name ("body", "link", "flame_2").
static func mech(name: String) -> Texture2D:
	return texture(MECH + name + ".png")


## A picture of the searcher drone's skin `skin` by name ("body", "barrel", "rotor_1").
static func drone(skin: String, name: String) -> Texture2D:
	return texture(DRONES + skin + "/" + name + ".png")


## A picture of the buzzsaw by name ("blade", "slot").
static func buzzsaw(name: String) -> Texture2D:
	return texture(BUZZSAW + name + ".png")


## The flame of the flamethrower hose, frame `index` (1-based: flame_jet_1 ...).
static func flame_jet(index: int) -> Texture2D:
	return texture("%sflame_jet_%d.png" % [FLAME_JET, index])


## Where a flame jet meets a surface: frame `index` (1-based: flame_splash_1 ...).
static func flame_splash(index: int) -> Texture2D:
	return texture("%sflame_splash_%d.png" % [FLAME_JET, index])


## An icon of the puzzle window by name ("icon_firewall", "icon_lock", "icon_unlocked").
static func ui(name: String) -> Texture2D:
	return texture(UI_ICONS + name + ".png")


## A picture of the exit door by name ("door_frame", "door_inside", "door_leaf").
static func door(name: String) -> Texture2D:
	return texture(DOOR + name + ".png")


## A picture from the power-up box's folder by name ("box_base", "box_break_3").
static func powerup(name: String) -> Texture2D:
	return texture(POWERUP_BOX + name + ".png")


## A picture of what the boss shoots, by name ("cpu", "ram_stick", "chipset").
static func boss_spray(name: String) -> Texture2D:
	return texture(BOSS_SPRAY + name + ".png")
