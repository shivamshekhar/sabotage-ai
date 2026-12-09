extends SceneTree
## Things that keep redrawing must stay cheap on a phone (docs/performance.md): their scripts use none of the draw calls that build new geometry (see FlatShapes), a token
## that cannot be seen is not redrawn, and the touch controls are not redrawn by a thumb that stays on the same direction.

# REDRAWN_OFTEN: the scripts of the things that redraw again and again while the game is played.
const REDRAWN_OFTEN := [
	"res://scripts/pickups/token.gd",
	"res://scripts/hazards/buzzsaw.gd",
	"res://scripts/level/monitor_screen.gd",
	"res://scripts/hazards/laser_field.gd",
	"res://scripts/common/effects/light_cone.gd",
	"res://scripts/common/effects/electric_arc.gd",
	"res://scripts/common/effects/energy_beam.gd",
	"res://scripts/common/effects/glow_line.gd",
	"res://scripts/common/effects/laser_shot.gd",
	"res://scripts/common/effects/laser_impact.gd",
	"res://scripts/common/effects/charge_effect.gd",
	"res://scripts/bosses/saltman/salt_shaker_boss.gd",
	"res://scripts/vehicles/mech/mech_visual.gd",
	"res://scripts/vehicles/mech/laser_beam.gd",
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
	_glow_line()
	await _tokens()
	await _touch_pad()
	print("SOME FAILED" if _failed else "ALL PASS")
	quit(1 if _failed else 0)


## GlowLine adds its layers up into one picture of the line's cross-section: bright in the middle, nothing outside, and the colour and strength of the layers added together.
func _glow_line() -> void:
	var line := GlowLine.new([[20.0, Color(1, 0, 0, 0.25)], [4.0, Color(0, 0, 1, 0.5)]])
	var image := line.texture.get_image()
	var middle := image.get_pixel(0, image.get_height() / 2)
	var rim := image.get_pixel(0, 0)
	var shoulder := image.get_pixel(0, int(image.get_height() * (0.5 + 6.0 / line.width)))       # (6 px from the middle: inside the wide layer only)
	_check("a glow line is the layers added up in its middle", absf(middle.a - 0.5) < 0.01 and middle.b > middle.r, str(middle))
	_check("only the wide layer reaches the shoulder", absf(shoulder.a - 0.25) < 0.01 and shoulder.r > shoulder.b and shoulder.b < 0.01, str(shoulder))
	_check("and nothing is outside the line", rim.a == 0.0, str(rim))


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
