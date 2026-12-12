class_name FrameJudge
extends RefCounted
## Decides from the lengths of frames whether the game runs too slowly on this device: it looks at WINDOW_SECONDS of play (after SETTLE_SECONDS of letting things start up) and says yes when
## SLOW_SHARE of the frames took longer than SLOW_FRAME_MS. It is only arithmetic on the numbers it is given (FrameWatchdog gives it the real ones), so it can be tested without a window.
##
##   var judge := FrameJudge.new()
##   if judge.feed(frame_ms):
##       lower_the_quality()

# SLOW_FRAME_MS: a frame longer than this counts as slow (24 ms is about 40 frames a second; the game aims at 60). Lower: judged slow sooner.
const SLOW_FRAME_MS := 24.0

# SLOW_SHARE: the share of the frames of a window that must be slow for the verdict "too slow". Higher: more patient.
const SLOW_SHARE := 0.2

# WINDOW_SECONDS: how long play is watched before each verdict. SETTLE_SECONDS: how long after settle() (a level has just started: the first frames are always slow) nothing is counted.
const WINDOW_SECONDS := 6.0
const SETTLE_SECONDS := 4.0

# HICCUP_MS: a frame longer than this is not play (a level loading, a tab left and come back, a pause) and is left out.
const HICCUP_MS := 250.0

var _settle_left := SETTLE_SECONDS * 1000.0
var _window_left := WINDOW_SECONDS * 1000.0
var _frames := 0
var _slow := 0


## Start letting things settle again (a level has just started).
func settle() -> void:
	_settle_left = SETTLE_SECONDS * 1000.0
	_reset_window()


## One frame of `frame_ms` milliseconds. True at the end of a window in which the game was too slow (and the next window starts).
func feed(frame_ms: float) -> bool:
	if frame_ms >= HICCUP_MS:
		return false
	if _settle_left > 0.0:
		_settle_left -= frame_ms
		return false
	_frames += 1
	_slow += 1 if frame_ms > SLOW_FRAME_MS else 0
	_window_left -= frame_ms
	if _window_left > 0.0:
		return false
	var too_slow := _frames > 0 and float(_slow) / float(_frames) >= SLOW_SHARE
	_reset_window()
	return too_slow


func _reset_window() -> void:
	_window_left = WINDOW_SECONDS * 1000.0
	_frames = 0
	_slow = 0
