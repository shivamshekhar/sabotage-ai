class_name LifeIcon
extends RefCounted
## The picture that stands for a life: the hero's head, in the outfit they are wearing, as a small pixelated icon (the HUD's lives counter, the "+1" that floats up when a life is won). It is made
## from the hero's standing picture (OutfitComposer): the head and hair are cut out and shrunk to SIZE px, and drawn with the nearest-pixel filter so that the blocks show. A new outfit makes a new icon.
##
##   $LivesIcon.texture = LifeIcon.texture()
##   $LivesIcon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

# SIZE: the icon's size (px): it is a square. HEAD_SHARE: how much of the figure's height (from the top) is kept: the head and a little of the shoulders.
const SIZE := 16
const HEAD_SHARE := 0.46

# POSE: the pose the head is taken from.
const POSE := "idle1"

static var _cache := {}      # outfit signature -> the icon


## The icon for the outfit being worn now.
static func texture() -> Texture2D:
	var outfit := Wardrobe.outfit()
	var key := outfit.signature()
	if not _cache.has(key):
		_cache[key] = _make(OutfitComposer.compose(outfit, POSE))
	return _cache[key]


## The head cut out of the standing picture `figure` (an Image) and shrunk to SIZE x SIZE.
static func _make(figure: Image) -> ImageTexture:
	var used := figure.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return ImageTexture.create_from_image(Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8))
	var side := int(float(used.size.y) * HEAD_SHARE)
	var head := Rect2i(used.position.x + (used.size.x - side) / 2, used.position.y, side, side)
	var icon := Image.create(side, side, false, Image.FORMAT_RGBA8)
	icon.blit_rect(figure, head.intersection(Rect2i(Vector2i.ZERO, figure.get_size())), Vector2i.ZERO)
	icon.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(icon)
