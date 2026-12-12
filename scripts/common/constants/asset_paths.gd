class_name AssetPaths
extends RefCounted
## Where the game's pictures, sounds and data live, and one cached way to load them. No other script writes a "res://" path: add the folder or
## file here and load it through these helpers. (How the folders are organised: docs/project-layout.md.)

# ---- folders
#
# The pictures and sounds are all under ASSETS, one folder for each KIND of thing (assets/<kind>/<name>/...: tiles, hazards, enemies, bosses, vehicles, powerups, ui, ...), the same kinds as
# the folders of scripts/. Only a level's own art (its background) is per level: assets/levels/<id>/. There is no "common" folder: a kind's folder is where its art lives, whichever
# levels use it. The levels' data is not art: it is in LEVELS, below. (How the folders are organised: docs/project-layout.md.)
const ASSETS := "res://assets/"
const EFFECTS := ASSETS + "effects/"                    # generic effects any vehicle, enemy or boss can use, a folder for each (see EFFECT_FOLDERS): explosion, smoke, sparks, glows, laser impact
const POWERUP_BOX := ASSETS + "powerups/box/"           # the power-up box and its break frames
const MECH := ASSETS + "vehicles/mech/"                 # the mech's own parts, its damage layers and its missile
const BUZZSAW := ASSETS + "hazards/buzzsaw/"            # the buzzsaw hazard's blade and floor slot (see Buzzsaw)
const FLAME_JET := ASSETS + "hazards/flame_jet/"        # the flame of the flamethrower hose (see FlameJet)
const PIT_HAZARDS := ASSETS + "hazards/pit/"            # the deadly pits: a folder per liquid, with its creatures (see PitHazard)
const DRONES := ASSETS + "enemies/drones/"              # the searcher drones, a folder per skin (see DroneSkin)
const BOSS_SALTMAN := ASSETS + "bosses/saltman/"        # the boss's layers
const BOSS_SPRAY := BOSS_SALTMAN + "spray/"             # what the boss shoots: RAM stick, CPU, chipset
const UI_ICONS := ASSETS + "ui/icons/"                  # icons of the puzzle window
const CAPTCHA := ASSETS + "ui/captcha/"                 # the captcha minigame's pictures, riddles and credits
const CHARACTERS := ASSETS + "characters/"                # one folder per art style (see SpriteLibrary.CHARACTER_STYLES), then one per character
const HERO_LAYERS := CHARACTERS + "saboteur/player/"        # the hero's parts, a folder per part (head/, torso/, ...) holding one picture per pose (see OutfitComposer)
const PROJECTILES := ASSETS + "projectiles/thrown/"     # the objects the hero throws, a folder per group (see SpriteLibrary.PROJECTILES)
const ENERGY_BLAST := ASSETS + "projectiles/energy_blast/"     # the martial-arts energy blast in flight and its burst (see HomingBlast)
const MUSIC := ASSETS + "audio/music/"
const SFX := ASSETS + "audio/sfx/"                      # the short sound effects (see Sfx)
const TITLE_LOGO := ASSETS + "ui/title/logo.png"        # the title screen's logo

# Level art: the tiles (the game's own set and the Kenney pack it falls back on), the machines and the exit door are shared by all levels; each level has its own background (assets/levels/<id>/background/).
const LEVEL_ART := ASSETS + "levels/"
const TILES_BASE := ASSETS + "tiles/kenney_industrial/"      # the Kenney pack's tile art (the fallback)
const TILES_THEMED := ASSETS + "tiles/game/"                 # the game's own tile art (preferred when a tile has one)
const MACHINES := ASSETS + "machines/"                       # the machines (a folder for each, with its LED and shadow pictures)
const DOOR := ASSETS + "doors/exit/"                         # the exit door's frame, corridor and leaf (see ExitDoor)

# Level data (not art): levels/<world>/<id>/<world>_<stage>_<title>.sablevel.json.
const LEVELS := "res://levels/"

# ---- files
const QUALITY_TIERS := ASSETS + "data/quality_tiers.json"      # the graphics quality tiers and what each one changes (see QualityTiers)
const TILE_REGISTRY := ASSETS + "data/tile_registry.json"      # every kind of tile the level editor offers and the game builds (see TileRegistry)
const CAPTCHA_MANIFEST := CAPTCHA + "manifest.json"
const MUSIC_LEVEL := MUSIC + "the_mountain_retro_game.mp3"
const MUSIC_BOSS := MUSIC + "ihatetuesdays_boss_fight.mp3"
const PROFANITY_WORDLIST := ASSETS + "data/profanity/wordlist.json"     # the words a name may not contain (from the better_profanity package; see ProfanityFilter)
const MAIN_SCENE := "res://scenes/main.tscn"                      # the game itself: a level
const TITLE_SCENE := "res://scenes/title.tscn"                    # the title screen (what the game starts on)
const DEFOCUS_SHADER := "res://scripts/ui/title/defocus.gdshader"        # puts a picture out of focus (the title screen's distant backdrop)
const PART_FLASH_SHADER := "res://scripts/vehicles/mech/part_flash.gdshader"       # turns a picture white (the mech parts at the flash)

static var _textures := {}


## A picture, loaded once and kept.
static func texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]


# EFFECT_FOLDERS: the folder of assets/effects/ each effect's pictures are in, by the name without its frame number ("smoke_2" is in smoke/). A new effect adds its name here
# (tools/art/art_lib.py has the same table for the generators; tools/tests/engine/assets_test.gd checks every file is in the folder this says).
const EFFECT_FOLDERS := {
	"explosion": "explosion", "smoke": "smoke", "laser_impact": "laser_impact",
	"spark": "sparks", "spark_blue": "sparks",
	"laser_orb": "glows", "missile_glow": "glows", "puff": "glows",
}


## The file of an effect picture by name ("spark", "smoke_2"). An unknown name is an error (it is not in EFFECT_FOLDERS).
static func effect_path(name: String) -> String:
	var base := name
	var without_number := name.rstrip("0123456789")
	if without_number != name and without_number.ends_with("_"):
		base = without_number.trim_suffix("_")          # ("smoke_2" -> "smoke")
	if not EFFECT_FOLDERS.has(base):
		push_error("AssetPaths: no folder for the effect '%s' (add it to EFFECT_FOLDERS)" % name)
		return ""
	return "%s%s/%s.png" % [EFFECTS, EFFECT_FOLDERS[base], name]


## A picture from assets/effects/ by name ("spark", "smoke_2").
static func effect(name: String) -> Texture2D:
	return texture(effect_path(name))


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
