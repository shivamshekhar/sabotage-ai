class_name FrameWatchdog
extends Node
## Watches how long the game's frames take and lowers the graphics quality one tier (QualityTiers) when they are too long (FrameJudge), so a slow device settles on a tier it can run
## smoothly. It acts only when the player's setting is AUTO, never goes below the lowest tier, and remembers the result (Settings.auto_tier) so that the next start begins there.
## Call settle() when a level starts: the first seconds of a level are slow on every device. It does nothing in a headless run.
##
##   add_child(FrameWatchdog.new())

var _judge := FrameJudge.new()
var _last_usec := 0


func _ready() -> void:
	set_process(DisplayServer.get_name() != "headless")


## A level has just started: do not count the first seconds.
func settle() -> void:
	_judge.settle()
	_last_usec = 0


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := float(now - _last_usec) / 1000.0 if _last_usec > 0 else 0.0
	_last_usec = now
	if frame_ms > 0.0 and _judge.feed(frame_ms):
		_lower()


## One tier down, if the player has left the choice to the game.
func _lower() -> void:
	if Settings.graphics != QualityTiers.AUTO:
		return
	var below := QualityTiers.lower(QualityTiers.current)
	if below == QualityTiers.current:
		return
	Settings.set_auto_tier(below)
	QualityTiers.set_current(below)
