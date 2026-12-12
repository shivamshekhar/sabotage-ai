class_name FrameAnimation
extends Sprite2D
## Plays a list of pictures once, one after the other, at one spot in the world, and then removes itself: the burst at the end of a shot, a puff, a flash made of pictures.
##
##   FrameAnimation.play(get_parent(), frames, global_position, 14.0, 1.0, true)

# DEPTH: the z_index of the animation: over the things of the world.
const DEPTH := 4

var _frames: Array[Texture2D] = []
var _fps := 12.0
var _clock := 0.0


## Play `frames` at the world position `at` under `parent`, `fps` pictures a second, `scale_value` times their size, drawn additively (a glow) if `additive`.
static func play(parent: Node, frames: Array[Texture2D], at: Vector2, fps: float, scale_value := 1.0, additive := false) -> FrameAnimation:
	var a := FrameAnimation.new()
	a._frames = frames
	a._fps = fps
	a.texture = frames[0]
	a.scale = Vector2.ONE * scale_value
	a.texture_filter = Sprites.SMOOTH
	if additive:
		a.material = Blend.additive()
	a.z_index = DEPTH
	parent.add_child(a)
	a.global_position = at
	a.reset_physics_interpolation()           # (made in a physics step, then moved: without this it is drawn for one frame sliding in from the world corner, a white flash in the background)
	return a


func _process(delta: float) -> void:
	_clock += delta
	var index := int(_clock * _fps)
	if index >= _frames.size():
		queue_free()
		return
	texture = _frames[index]
