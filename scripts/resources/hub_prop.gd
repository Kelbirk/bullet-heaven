class_name HubProp
extends Resource
## A picture on a tiled hub's floor (docs/design.md, "The hub"): a throne, a window, a bookshelf.
## A still picture is baked into the map at the layout's tile_scale, like the tiles, in the order
## of the layout's props. A live prop is drawn by HubWorld every frame over the map instead, at
## SpriteLoop.ART_SCALE like the characters: one with sprite_frames (a brazier) loops, and a
## detailed one (a stained glass window drawn at the characters' resolution) stands still.

## The still picture; unused with sprite_frames.
@export var texture: Texture2D
## Draw texture live at SpriteLoop.ART_SCALE (art at the characters' resolution) instead of
## baking it at tile_scale.
@export var detailed: bool = false
## A looping animation (data/hub/*.tres), in place of texture.
@export var sprite_frames: SpriteFrames
@export var animation: StringName = &"idle"
## The world position of the picture's center.
@export var position: Vector2
@export var flip_h: bool = false
## A live prop's size as a multiple of SpriteLoop.ART_SCALE (a throne larger than the characters);
## a baked picture ignores it.
@export var live_scale: float = 1.0
## The part of the picture or frame (in its own pixels, before any flip) the player's feet cannot enter;
## an empty rect is walked over (a carpet, a window high on the wall).
@export var solid: Rect2i = Rect2i()

@export_group("Stretch")
## A size in the picture's pixels to stretch it to (0 keeps its own), each way keeping that many
## edge pixels and repeating the band between them, so the band should be a whole period of the
## picture's pattern (a long, wide carpet keeps its fringes and borders).
@export var stretch_height: int = 0
@export var stretch_top: int = 0
@export var stretch_bottom: int = 0
@export var stretch_width: int = 0
@export var stretch_left: int = 0
@export var stretch_right: int = 0


## Whether it loops an animation (drawn live) rather than being a still picture (baked).
func is_animated() -> bool:
	return sprite_frames != null


## Whether HubWorld draws it every frame (animated or detailed) rather than the map baking it.
func is_live() -> bool:
	return is_animated() or detailed


## World pixels per picture pixel: the layout's tile_scale for a baked picture, else
## SpriteLoop.ART_SCALE times live_scale.
func draw_scale(tile_scale: int) -> float:
	return SpriteLoop.ART_SCALE * live_scale if is_live() else float(tile_scale)


## The frame shown time seconds into the loop, or the still picture.
func frame_texture(time: float) -> Texture2D:
	if not is_animated():
		return texture
	var frame: int = SpriteLoop.frame_at(SpriteLoop.frame_ends(sprite_frames, animation), time)
	return sprite_frames.get_frame_texture(animation, frame)


## The picture's (or a frame's) size in its own pixels, stretched.
func art_size() -> Vector2i:
	if is_animated():
		return Vector2i(frame_texture(0.0).get_size())
	var size: Vector2i = Vector2i(texture.get_size())
	if stretch_width > 0:
		size.x = stretch_width
	if stretch_height > 0:
		size.y = stretch_height
	return size


## The picture as an image, stretched and flipped as it is drawn.
func art_image() -> Image:
	var image: Image = texture.get_image().duplicate() as Image  # may be the texture's own copy
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var size: Vector2i = art_size()
	image = _stretch(image, size.y, stretch_top, stretch_bottom, true)
	image = _stretch(image, size.x, stretch_left, stretch_right, false)
	if flip_h:
		image.flip_x()
	return image


## source stretched along one axis to length, keeping head and tail lines at its ends and
## repeating the lines between them.
static func _stretch(source: Image, length: int, head: int, tail: int, vertical: bool) -> Image:
	var axis: int = 1 if vertical else 0
	var source_size: Vector2i = source.get_size()
	var from_length: int = source_size[axis]
	if length == from_length:
		return source
	var size: Vector2i = source_size
	size[axis] = length
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var band: int = maxi(from_length - head - tail, 1)
	var line: Vector2i = Vector2i(source_size.x, 1) if vertical else Vector2i(1, source_size.y)
	for i: int in length:
		var from: int = i
		if i >= length - tail:
			from = from_length - (length - i)
		elif i >= head:
			from = head + (i - head) % band
		var src: Vector2i = Vector2i.ZERO
		src[axis] = from
		var dst: Vector2i = Vector2i.ZERO
		dst[axis] = i
		image.blit_rect(source, Rect2i(src, line), dst)
	return image
