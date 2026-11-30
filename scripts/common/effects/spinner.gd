class_name Spinner
extends Sprite2D
## A picture that turns round its middle at a steady speed, such as a fan's blades. It is a node of its own so that it can be put to sleep on its own (see OffscreenSleeper).

## Radians per second, clockwise.
var speed := 0.0


func _process(delta: float) -> void:
	rotation += speed * delta
