class_name ImageBounds
extends RefCounted
## Where the picture in an image really is: the box round the pixels that are drawn solidly. Image.get_used_rect() counts every pixel that is not fully clear, so one nearly clear
## pixel of an outline's soft edge makes the box bigger than what can be seen.

# SOLID_ALPHA: how opaque (0 to 1) a pixel must be to count as drawn. Lower: faint edge pixels count; higher: only the firm ones.
const SOLID_ALPHA := 0.25


## The box round the pixels of `image` that are at least SOLID_ALPHA opaque (px of the image; an empty box if there are none).
static func solid_rect(image: Image) -> Rect2i:
	var low := Vector2i(image.get_width(), image.get_height())
	var high := Vector2i(-1, -1)
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a >= SOLID_ALPHA:
				low = Vector2i(mini(low.x, x), mini(low.y, y))
				high = Vector2i(maxi(high.x, x), maxi(high.y, y))
	if high.x < 0:
		return Rect2i()
	return Rect2i(low, high - low + Vector2i.ONE)
