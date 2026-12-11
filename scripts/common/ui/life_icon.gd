class_name LifeIcon
extends RefCounted
## The picture that stands for a life: the hero's whole body, in the original (default) outfit whatever they wear now, shrunk to a tiny pixelated figure (the HUD's lives counter, the "+1"
## that floats up when a life is won). It is made from the hero's standing picture (OutfitComposer), cut to the figure and shrunk to HEIGHT px tall, and shown with the nearest-pixel filter
## so that the blocks show. It is made once.
##
##   $LivesIcon.texture = LifeIcon.texture()
##   $LivesIcon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

# HEIGHT: the icon's height (px); its width follows from the figure's shape. Larger: a finer figure (and a bigger counter). Smaller: blockier.
const HEIGHT := 16

# POSE: the pose the figure is taken from.
const POSE := "idle1"

static var _icon: ImageTexture      # the icon, made the first time it is asked for


## The icon: the whole hero in the default outfit, HEIGHT px tall.
static func texture() -> Texture2D:
	if _icon == null:
		_icon = _make(OutfitComposer.compose(Outfit.new(), POSE))
	return _icon


## The figure in the standing picture `figure` (an Image), cut out and shrunk to HEIGHT px tall.
static func _make(figure: Image) -> ImageTexture:
	var used := figure.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return ImageTexture.create_from_image(Image.create(1, HEIGHT, false, Image.FORMAT_RGBA8))
	var icon := figure.get_region(used)
	icon.resize(maxi(1, roundi(float(used.size.x) * HEIGHT / used.size.y)), HEIGHT, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(icon)
