extends SceneTree
## The graphics quality tiers: the table (ULTRA is the full look and every lower tier costs less), the tier a device's specs call for, the judge of frame times and the watchdog that lowers the tier,
## the setting and its file, the button in the settings window, and what a tier changes (the particles of an effect, the props, the pulse and the pictures of a background). Exits non-zero on failure.
## Run: godot_console --headless --fixed-fps 60 --path . --script res://tools/tests/engine/quality_test.gd

# SETTINGS_FILE: a file of the test's own, so the player's settings are never touched.
const SETTINGS_FILE := "user://quality_test_settings.cfg"

# SLOW_MS / FAST_MS: frame lengths well over and well under FrameJudge.SLOW_FRAME_MS.
const SLOW_MS := 40.0
const FAST_MS := 16.0

var ok := true


func _check(name: String, cond: bool, detail := "") -> void:
	print(("PASS  " if cond else "FAIL  "), name, "  ", detail)
	if not cond:
		ok = false


func _initialize() -> void:
	_main()


func _main() -> void:
	Settings.file = SETTINGS_FILE
	Settings.forget()
	await process_frame
	_table()
	_device_profile()
	_frame_judge()
	_settings()
	_watchdog()
	_particles()
	await _background()
	await _button()
	QualityTiers.set_current(QualityTiers.DEFAULT_TIER)
	Settings.forget()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_FILE))
	print("ALL PASS" if ok else "SOME FAILED")
	quit(0 if ok else 1)


## The table: four tiers, lowest first; ULTRA is the full look; no tier costs more than the one above it.
func _table() -> void:
	var tiers := QualityTiers.tiers()
	_check("there are four tiers, the lowest first", tiers == [&"low", &"medium", &"high", &"ultra"], str(tiers))
	var complete := true
	for tier in tiers:
		for key in ["label", "prop_share", "led_pulse", "background_variants", "particle_scale"]:
			complete = complete and (QualityTiers.value_for(tier, key) != null)
	_check("every tier says every value", complete)
	_check("ULTRA is the full look (every prop, the pulse, every picture, every particle)", QualityTiers.value_for(&"ultra", "prop_share") == 1.0 and QualityTiers.value_for(&"ultra", "led_pulse") == true
			and QualityTiers.value_for(&"ultra", "background_variants") == LevelBackground.MAX_VARIANTS and QualityTiers.value_for(&"ultra", "particle_scale") == 1.0)
	var steady := true
	for i in range(1, tiers.size()):
		for key in ["prop_share", "background_variants", "particle_scale"]:
			steady = steady and float(QualityTiers.value_for(tiers[i], key)) >= float(QualityTiers.value_for(tiers[i - 1], key))
	_check("a lower tier never costs more than the one above it", steady)
	_check("the default tier, and the tier of a headless run, is ULTRA", QualityTiers.current == &"ultra" and QualityTiers.DEFAULT_TIER == &"ultra")
	_check("lower() goes one step down and stops at the lowest", QualityTiers.lower(&"ultra") == &"high" and QualityTiers.lower(&"medium") == &"low" and QualityTiers.lower(&"low") == &"low")
	_check("a tier is known by its id only", QualityTiers.has_tier(&"high") and not QualityTiers.has_tier(&"auto") and not QualityTiers.has_tier(&"extreme"))


## What the specs of a few devices call for.
func _device_profile() -> void:
	var cases := [
		["a gaming PC", {"cores": 16, "memory_mb": 32768, "gpu": &"discrete", "platform": &"desktop"}, &"ultra"],
		["a laptop with a built-in card", {"cores": 8, "memory_mb": 16384, "gpu": &"integrated", "platform": &"desktop"}, &"high"],
		["the same laptop in a browser", {"cores": 8, "memory_mb": 8192, "gpu": &"unknown", "platform": &"web"}, &"medium"],
		["a middle phone", {"cores": 8, "memory_mb": 6144, "gpu": &"integrated", "platform": &"mobile"}, &"medium"],
		["a cheap phone", {"cores": 4, "memory_mb": 3072, "gpu": &"integrated", "platform": &"mobile"}, &"low"],
		["a browser that tells nothing", {"cores": 4, "memory_mb": 0, "gpu": &"unknown", "platform": &"web"}, &"low"],
		["nothing known at all", {}, &"low"],
	]
	for entry: Array in cases:
		var tier := DeviceProfile.tier_for(entry[1])
		_check("%s gets %s" % [entry[0], entry[2]], tier == entry[2], str(tier))
	var specs := DeviceProfile.detect()
	_check("this device's specs can be read and give a tier", specs.has("cores") and int(specs["cores"]) >= 1 and QualityTiers.has_tier(DeviceProfile.tier_for(specs)), str(specs))


## The judge: steady fast frames are never too slow; slow ones are, once a window has gone by; hiccups and the settling time do not count.
func _frame_judge() -> void:
	var judge := FrameJudge.new()
	var verdicts := 0
	for i in 3000:
		verdicts += 1 if judge.feed(FAST_MS) else 0
	_check("fast frames (about 60 a second) are never too slow", verdicts == 0)
	judge = FrameJudge.new()
	var first := -1
	var seconds := 0.0
	for i in 1000:
		seconds += SLOW_MS / 1000.0
		if judge.feed(SLOW_MS):
			first = i
			break
	_check("slow frames are too slow, but not before the start-up has settled and a window has gone by", first >= 0 and seconds >= FrameJudge.SETTLE_SECONDS + FrameJudge.WINDOW_SECONDS - 0.05, "%.1f s" % seconds)
	var again := 0
	for i in 1000:
		again += 1 if judge.feed(SLOW_MS) else 0
	_check("and again for every window after it", again >= 3, str(again))
	judge = FrameJudge.new()
	verdicts = 0
	for i in 3000:
		verdicts += 1 if judge.feed(FrameJudge.HICCUP_MS + 50.0) else 0
	_check("a hiccup (a level loading, a pause) is not play and is never counted", verdicts == 0)
	judge = FrameJudge.new()
	verdicts = 0
	for i in 4000:
		verdicts += 1 if judge.feed(SLOW_MS if i % 10 == 0 else FAST_MS) else 0
	_check("one slow frame in ten is not too slow", verdicts == 0)
	judge = FrameJudge.new()
	verdicts = 0
	for i in 4000:
		verdicts += 1 if judge.feed(SLOW_MS if i % 3 == 0 else FAST_MS) else 0
	_check("one in three is", verdicts > 0, str(verdicts))
	judge = FrameJudge.new()
	for i in 400:
		judge.feed(FAST_MS)
	judge.settle()
	verdicts = 0
	for i in int(FrameJudge.SETTLE_SECONDS * 1000.0 / SLOW_MS) - 2:
		verdicts += 1 if judge.feed(SLOW_MS) else 0
	_check("settle() (a level has started) makes the next seconds not count", verdicts == 0)


## The setting: it is kept in its file, a wrong value is ignored, and AUTO uses what was settled.
func _settings() -> void:
	Settings.set_graphics(&"low")
	_check("the setting can be a tier", Settings.graphics == &"low")
	Settings.set_graphics(&"extreme")
	_check("anything else is ignored", Settings.graphics == &"low")
	Settings.set_auto_tier(&"medium")
	Settings.forget()
	_check("forget() puts the defaults back (AUTO, nothing settled)", Settings.graphics == QualityTiers.AUTO and Settings.auto_tier == &"")
	Settings.ensure_loaded()
	_check("both are read back from the file", Settings.graphics == &"low" and Settings.auto_tier == &"medium", "%s %s" % [Settings.graphics, Settings.auto_tier])
	_check("a tier is used as it is, AUTO is what was settled, else the device's tier", QualityTiers.resolve(&"high", &"medium") == &"high" and QualityTiers.resolve(QualityTiers.AUTO, &"medium") == &"medium"
			and QualityTiers.has_tier(QualityTiers.resolve(QualityTiers.AUTO, &"")))
	QualityTiers.configure(&"low", &"")
	_check("a headless run is ULTRA whatever the setting (the tests see the full look)", QualityTiers.current == &"ultra")
	Settings.forget()


## The watchdog lowers the tier one step at a time, only on AUTO, never below the lowest.
func _watchdog() -> void:
	var dog := FrameWatchdog.new()
	root.add_child(dog)
	Settings.forget()
	QualityTiers.set_current(&"high")
	dog._lower()
	_check("too slow: one tier down, remembered for the next start", QualityTiers.current == &"medium" and Settings.auto_tier == &"medium", "%s %s" % [QualityTiers.current, Settings.auto_tier])
	dog._lower()
	dog._lower()
	_check("and down to the lowest, no further", QualityTiers.current == &"low" and Settings.auto_tier == &"low")
	Settings.graphics = &"high"
	QualityTiers.set_current(&"high")
	dog._lower()
	_check("a tier the player chose is left as it is", QualityTiers.current == &"high")
	dog.queue_free()
	Settings.forget()
	QualityTiers.set_current(&"ultra")


## A tier makes fewer particles (never none).
func _particles() -> void:
	var preset := ParticlePreset.new()
	preset.amount = 20
	_check("ULTRA makes every particle", _built(preset) == 20)
	QualityTiers.set_current(&"low")
	var low := _built(preset)
	_check("LOW makes a share of them", low == roundi(20.0 * float(QualityTiers.value("particle_scale"))) and low < 20, str(low))
	preset.amount = 1
	_check("but never none", _built(preset) == 1)
	QualityTiers.set_current(&"ultra")


## How many particles the effect of `preset` has.
func _built(preset: ParticlePreset) -> int:
	var particles := preset.build()
	var amount := particles.amount
	particles.free()
	return amount


## A background follows the tier at once (the props and the pulse) and by the next level (the pictures).
func _background() -> void:
	var dir := LevelData.art_dir("level_01_02") + LevelData.BACKGROUND_FOLDER + "/"
	var background := LevelBackground.new()
	background.dir = dir
	root.add_child(background)
	await process_frame
	var all := background.prop_count()
	_check("ULTRA runs every prop and pulses the LEDs", all > 10 and background.led_pulse_running(), str(all))
	QualityTiers.set_current(&"medium")
	var share := float(QualityTiers.value("prop_share"))
	_check("MEDIUM runs its share of the props", background.prop_count() == int(floor(all * share)) or absi(background.prop_count() - roundi(all * share)) <= 1, "%d of %d" % [background.prop_count(), all])
	_check("and the LEDs stand still", not background.led_pulse_running())
	QualityTiers.set_current(&"low")
	_check("LOW runs none", background.prop_count() == 0)
	_check("and has one picture of each layer, where ULTRA has all that the folder holds", LevelBackground.variants_in(dir) == 1)
	QualityTiers.set_current(&"ultra")
	_check("back to ULTRA: every prop and the pulse again", background.prop_count() == all and background.led_pulse_running() and LevelBackground.variants_in(dir) == 3)
	background.queue_free()
	await process_frame


## The button in the settings window goes AUTO, ULTRA, HIGH, MEDIUM, LOW and round again.
func _button() -> void:
	Settings.forget()
	var panel := SettingsPanel.open(root, false)
	await process_frame
	var button: Button
	for node in panel.find_children("QualityButton", "Button", true, false):
		button = node
	_check("the settings window has the quality button, on AUTO", button != null and button.text.begins_with("AUTO"), button.text if button != null else "none")
	var seen: Array[String] = []
	for i in 5:
		button.pressed.emit()
		seen.append(button.text)
	_check("each press goes one step: ULTRA, HIGH, MEDIUM, LOW, then AUTO again", seen[0] == "ULTRA" and seen[1] == "HIGH" and seen[2] == "MEDIUM" and seen[3] == "LOW" and seen[4].begins_with("AUTO"), str(seen))
	_check("and the setting follows it", Settings.graphics == QualityTiers.AUTO)
	panel.queue_free()
	await process_frame
