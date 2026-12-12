class_name DeviceProfile
extends RefCounted
## What the device can do, as a quality tier: detect() reads its specs and tier_for() turns them into a tier (QualityTiers) by giving points for the processor cores, the memory and the graphics
## card and taking some off for a browser or a phone (no threads, a throttled processor). The specs are a guess: a browser hides most of them and a phone that is hot slows down, so the game
## also watches its own frame times (FrameWatchdog) and lowers the tier when it is slow.
##
##   var tier := DeviceProfile.tier_for(DeviceProfile.detect())
##   DeviceProfile.tier_for({"cores": 8, "memory_mb": 16384, "gpu": &"integrated", "platform": &"desktop"})    # &"high"

# CORE_POINTS / MEMORY_POINTS: points for the processor cores and the memory (MB): [at least this many, points], the first that fits. More cores or memory: a higher tier.
const CORE_POINTS: Array[Vector2i] = [Vector2i(12, 3), Vector2i(8, 2), Vector2i(4, 1)]
const MEMORY_POINTS: Array[Vector2i] = [Vector2i(16000, 3), Vector2i(8000, 2), Vector2i(4000, 1)]

# MEMORY_UNKNOWN_MB: what is assumed when the memory cannot be read (a browser may not say): a modest device.
const MEMORY_UNKNOWN_MB := 4096

# GPU_POINTS: points for the kind of graphics card: a separate one, one built into the processor, or one that is not known (a browser hides it: assumed to be built in).
const GPU_DISCRETE := &"discrete"
const GPU_INTEGRATED := &"integrated"
const GPU_UNKNOWN := &"unknown"
const GPU_POINTS := {&"discrete": 3, &"integrated": 1, &"unknown": 1}

# PLATFORM_PENALTY: points taken off on a platform that runs the game with less: a browser (no threads) and a phone (a processor that slows down when it is hot).
const PLATFORM_WEB := &"web"
const PLATFORM_MOBILE := &"mobile"
const PLATFORM_DESKTOP := &"desktop"
const PLATFORM_PENALTY := {&"web": 1, &"mobile": 1, &"desktop": 0}

# TIER_MIN_SCORE: the points a tier needs, from the highest down: the first that the score reaches. Less than the lowest of them is LOW.
const TIER_MIN_SCORE := [[&"ultra", 7], [&"high", 5], [&"medium", 3]]

# BYTES_PER_MB: for the memory the operating system reports in bytes.
const BYTES_PER_MB := 1048576


## The specs of this device: {"cores": int, "memory_mb": int (0 if not known), "gpu": &"discrete" | &"integrated" | &"unknown", "platform": &"web" | &"mobile" | &"desktop"}.
static func detect() -> Dictionary:
	var specs := {"cores": OS.get_processor_count(), "memory_mb": 0, "gpu": GPU_UNKNOWN, "platform": PLATFORM_DESKTOP}
	if OS.has_feature("web"):
		specs["platform"] = PLATFORM_WEB
		specs["cores"] = maxi(1, int(JavaScriptBridge.eval("navigator.hardwareConcurrency || 1")))
		specs["memory_mb"] = int(float(JavaScriptBridge.eval("navigator.deviceMemory || 0")) * 1024.0)       # (a browser reports at most 8 GB)
		return specs
	if OS.has_feature("mobile"):
		specs["platform"] = PLATFORM_MOBILE
	var physical := int(OS.get_memory_info().get("physical", -1))
	specs["memory_mb"] = maxi(0, physical) / BYTES_PER_MB
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			specs["gpu"] = GPU_DISCRETE
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
			specs["gpu"] = GPU_INTEGRATED
	return specs


## The tier the specs (see detect()) call for.
static func tier_for(specs: Dictionary) -> StringName:
	var memory := int(specs.get("memory_mb", 0))
	var score := _points(CORE_POINTS, int(specs.get("cores", 1)))
	score += _points(MEMORY_POINTS, memory if memory > 0 else MEMORY_UNKNOWN_MB)
	score += int(GPU_POINTS.get(specs.get("gpu", GPU_UNKNOWN), GPU_POINTS[GPU_UNKNOWN]))
	score -= int(PLATFORM_PENALTY.get(specs.get("platform", PLATFORM_DESKTOP), 0))
	for entry: Array in TIER_MIN_SCORE:
		if score >= int(entry[1]):
			return entry[0]
	return QualityTiers.tiers()[0]


## The points a value earns in a [at least, points] list.
static func _points(table: Array[Vector2i], amount: int) -> int:
	for entry in table:
		if amount >= entry.x:
			return entry.y
	return 0
