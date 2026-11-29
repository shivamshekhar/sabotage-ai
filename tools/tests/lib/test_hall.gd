class_name TestHall
extends RefCounted
## A whole level for the tests that need more than the TestArena: several AI Bros far apart, deadly pits near the start and far from it, and a laser gate with its computer.
## It is a file of the tests' own (a frozen copy of an early SERVER HALL), so the game's levels can be redesigned freely without breaking them. Do not edit it to follow
## the game's levels.
##
##   TestHall.use()                       # the next Main plays the hall; LevelData.map(LevelData.FILE_ID) is its map

const FILE := "res://tools/tests/fixtures/hall.sablevel.json"


## Make the hall the level the next Main plays.
static func use() -> void:
	var loaded := LevelFile.load_file(FILE)
	LevelData.use_file(loaded["data"], FILE.get_base_dir())
	LevelData.selected_id = LevelData.FILE_ID
