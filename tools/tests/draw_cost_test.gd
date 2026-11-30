extends SceneTree
## Things that keep redrawing must stay cheap on a phone (docs/performance.md): their scripts use none of the draw calls that build new geometry (see FlatShapes), a token
## that cannot be seen is not redrawn, and the touch controls are not redrawn by a thumb that stays on the same direction.

# REDRAWN_OFTEN: the scripts of the things that redraw again and again while the game is played.
const REDRAWN_OFTEN := [
	"res://scripts/shop/token.gd",
	"res://scripts/level/buzzsaw.gd",
	"res://scripts/level/monitor_screen.gd",
	"res://scripts/level/laser_field.gd",
	"res://scripts/common/effects/light_cone.gd",
	"res://scripts/boss/salt_shaker_boss.gd",
	"res://scripts/vehicle/mech_visual.gd",
]

# GEOMETRY_CALLS: the draw calls that make a new buffer on the graphics card each time ("draw_circle(" and the like, as a pattern).
const GEOMETRY_CALLS := "\\bdraw_(circle|arc|polygon|colored_polygon|polyline|polyline_colors|multiline|multiline_colors|mesh)\\("

# STEPS: how many physics steps a thing is watched for.
const STEPS := 20

var _failed := false


func _initialize() -> void:
	_main()


func _check(what: String, ok: bool, detail: String = "") -> void:
	_failed = _failed or not ok
	print("%s %s%s" % ["PASS" if ok else "FAIL", what, "" if detail == "" else "  (%s)" % detail])


func _steps() -> void:
	for i in STEPS:
		await physics_frame
		await process_frame


func _main() -> void:
	InputSetup.register()
	var calls := RegEx.create_from_string(GEOMETRY_CALLS)
	for path: String in REDRAWN_OFTEN:
		var found := calls.search_all(FileAccess.get_file_as_string(path)).map(func(m: RegExMatch) -> String: return m.get_string())
		_check("%s builds no geometry as it redraws" % path.get_file(), found.is_empty(), ", ".join(found))
	await _tokens()
	await _touch_pad()
	print("SOME FAILED" if _failed else "ALL PASS")
	quit(1 if _failed else 0)


func _tokens() -> void:
	var view := root.get_visible_rect().size
	var near := Token.place(root, view / 2.0)
	var far := Token.place(root, view / 2.0 + Vector2(view.x * 4.0, 0.0))
	await _steps()
	var drawn := {near: 0, far: 0}
	for token: Token in [near, far]:
		token.draw.connect(func() -> void: drawn[token] += 1)
	var rested := far.position
	await _steps()
	_check("a token on the screen is redrawn as it turns", near.is_seen() and drawn[near] >= STEPS / 2, "%d times" % drawn[near])
	_check("a token far off the screen is neither redrawn nor moved", not far.is_seen() and drawn[far] == 0 and far.position == rested, "%d times" % drawn[far])
	near.queue_free()
	far.queue_free()


func _touch_pad() -> void:
	var touch := TouchControls.new()
	root.add_child(touch)
	await _steps()
	var drawn := [0]
	touch._canvas.draw.connect(func() -> void: drawn[0] += 1)
	var middle := touch.dpad_center()
	var right := middle + Vector2(TouchControls.DPAD_RADIUS * 0.7, 0.0)
	touch._touch_down(0, right)
	await _steps()
	_check("pressing the D-pad redraws it", drawn[0] == 1 and Input.is_action_pressed(InputActions.MOVE_RIGHT), "%d times" % drawn[0])
	for i in STEPS:
		touch._touch_move(0, right + Vector2(0.0, float(i % 3)))
		await process_frame
	_check("a thumb sliding about on the same direction redraws nothing", drawn[0] == 1, "%d times" % drawn[0])
	touch._touch_move(0, middle - Vector2(TouchControls.DPAD_RADIUS * 0.7, 0.0))
	await _steps()
	_check("a new direction redraws it", drawn[0] == 2 and Input.is_action_pressed(InputActions.MOVE_LEFT), "%d times" % drawn[0])
	touch._touch_up(0)
	await _steps()
	_check("and so does letting go", drawn[0] == 3 and not Input.is_action_pressed(InputActions.MOVE_LEFT), "%d times" % drawn[0])
	touch._release_all()
	touch.queue_free()
