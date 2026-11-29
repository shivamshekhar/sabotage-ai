class_name TestBossArena
extends RefCounted
## The boss stage as the tests play it: a file of their own (a frozen copy of the RAM SALTMAN arena), so the game's boss level can be redesigned without breaking them.
## Do not edit it to follow the game's level.
##
##   TestBossArena.use()                  # the next Main plays it; LevelData.map(LevelData.FILE_ID) is its map

const FILE := "res://tools/tests/fixtures/boss_arena.sablevel.json"


## Make the boss arena the level the next Main plays.
static func use() -> void:
	var loaded := LevelFile.load_file(FILE)
	LevelData.use_file(loaded["data"], FILE.get_base_dir())
	LevelData.selected_id = LevelData.FILE_ID
