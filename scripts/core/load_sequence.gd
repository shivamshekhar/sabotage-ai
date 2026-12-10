class_name LoadSequence
extends Node
## The work of starting a level, done in small steps behind a loading screen so that the game itself never has to stop for it: building the level, making the hero's poses, drawing every effect
## once, reading the sounds. Each step has a weight (how much of the bar it is), and the bar (progress()) moves as they are done.
##
## Two ways to run, the same steps in the same order:
##   immediate  all of them at once, inside start() (a headless run: the tests, the tools; there is nothing to show and nothing to wait for)
##   in frames  as many steps as fit in BUDGET_MS in each frame, so the loading screen keeps moving, then SETTLE_FRAMES frames more in which what was made is drawn for the first time (under the
##              loading screen: the graphics card prepares what it draws, which is what makes the first frames of a game stutter) before `finished`.
##
##   var load := LoadSequence.new()
##   load.add("level", build_level)
##   load.add_jobs("poses", pose_jobs, 3.0)             # many small jobs that share a weight
##   add_child(load)
##   load.progressed.connect(bar.set_progress)
##   load.finished.connect(show_game)
##   load.start()

## Emitted after each step with how much is done (0 to 1).
signal progressed(fraction: float)
## Emitted once, when everything is done (and has been drawn).
signal finished

# BUDGET_MS: the time (ms) the steps of a frame may take before the next frame is begun (a step is never cut: one that takes longer makes its frame longer, which is why a step is a small piece
# of the work). Higher: loads in fewer frames but the bar moves less often.
const BUDGET_MS := 12.0

# SETTLE_FRAMES: how many frames the finished level is drawn under the loading screen before the game starts, for the graphics card to prepare everything it draws.
const SETTLE_FRAMES := 8

# START_DELAY_FRAMES: frames to wait before the first step, so that the loading screen is on the screen before a long step holds the game up.
const START_DELAY_FRAMES := 2

# TIMING_VARIABLE: the environment variable that makes a run print how long each step took (LOAD_TIMING=1), to see where the time goes and to set the weights.
const TIMING_VARIABLE := "LOAD_TIMING"

var immediate := false
var timings: Dictionary = {}           # step name -> milliseconds it took (summed over steps of the same name)
var slowest: Dictionary = {}           # step name -> milliseconds the longest single step of that name took (a step that is long makes a frame of the loading long)

var _steps: Array[Dictionary] = []     # {"name", "call", "weight"}
var _total := 0.0
var _done := 0.0
var _delay := START_DELAY_FRAMES
var _settle := SETTLE_FRAMES
var _started := false
var _finished := false


## Add a step, to be done after the ones added before it. `weight` is its share of the bar (the weights are relative: 2 is twice as much as 1).
func add(step_name: String, call: Callable, weight := 1.0) -> void:
	_steps.append({"name": step_name, "call": call, "weight": weight})
	_total += weight


## Add `jobs` (callables) as steps that share `weight` between them.
func add_jobs(step_name: String, jobs: Array[Callable], weight: float) -> void:
	for job in jobs:
		add(step_name, job, weight / float(jobs.size()))


## Add the steps of a Level (see Level.build_steps()): each is {"name", "call"}; `weights` gives the weight of all the steps of a name together (1 for a name that is not in it), shared
## between the steps that have it.
func add_dictionaries(steps: Array[Dictionary], weights: Dictionary) -> void:
	var counts := {}
	for step in steps:
		counts[step["name"]] = int(counts.get(step["name"], 0)) + 1
	for step in steps:
		add(str(step["name"]), step["call"], float(weights.get(step["name"], 1.0)) / float(counts[step["name"]]))


## How much is done, 0 to 1.
func progress() -> float:
	return 1.0 if _total <= 0.0 else clampf(_done / _total, 0.0, 1.0)


func is_finished() -> bool:
	return _finished


## Begin. Immediately: everything is done before this returns. In frames: it is done by the frames that follow.
func start() -> void:
	_started = true
	process_mode = Node.PROCESS_MODE_ALWAYS             # (the loading screen pauses the game: this must go on)
	if immediate:
		while not _steps.is_empty():
			_do_next()
		_finish()
	else:
		set_process(true)


func _ready() -> void:
	set_process(false)


func _process(_delta: float) -> void:
	if not _started or _finished:
		return
	if _delay > 0:
		_delay -= 1
		return
	var start := Time.get_ticks_usec()
	while not _steps.is_empty():
		_do_next()
		if (Time.get_ticks_usec() - start) / 1000.0 >= BUDGET_MS:
			return
	if _settle > 0:
		_settle -= 1
		return
	_finish()


func _do_next() -> void:
	var step: Dictionary = _steps.pop_front()
	var began := Time.get_ticks_usec()
	(step["call"] as Callable).call()
	var took := (Time.get_ticks_usec() - began) / 1000.0
	timings[step["name"]] = float(timings.get(step["name"], 0.0)) + took
	slowest[step["name"]] = maxf(float(slowest.get(step["name"], 0.0)), took)
	_done += float(step["weight"])
	progressed.emit(progress())


func _finish() -> void:
	if _finished:
		return
	_finished = true
	progressed.emit(1.0)
	if OS.get_environment(TIMING_VARIABLE) != "":
		var total := 0.0
		for key in timings:
			total += float(timings[key])
			print("LOAD %-20s %7.1f ms (longest step %5.1f ms)" % [key, timings[key], slowest[key]])
		print("LOAD %-20s %7.1f ms" % ["total", total])
	finished.emit()
	queue_free()
