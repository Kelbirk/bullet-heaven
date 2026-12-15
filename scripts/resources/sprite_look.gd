class_name SpriteLook
extends Resource
## A picture for something otherwise drawn as a circle: a shot (WeaponData.look,
## EnemyData.shot_look), an orbiting body or a pulse's blast. It is an animation from a
## SpriteFrames, drawn at SpriteLoop.ART_SCALE times scale and, if it turns, pointed along its
## motion. A looping animation repeats; one that does not loop plays once from the moment the
## shot is fired and then holds its last frame.

@export var sprite_frames: SpriteFrames
@export var animation: StringName = &"default"
## Size as a multiple of SpriteLoop.ART_SCALE.
@export var scale: float = 1.0
## The way the art points, in degrees clockwise from right (a blade whose tip is up-right: -45).
@export var heading_deg: float = 0.0
## Turn the picture so it points along its motion; false keeps it upright (a tornado).
@export var turns: bool = true

## Frame end times, worked out on first use (SpriteLoop.frame_ends()).
var _ends: PackedFloat32Array = []
var _checked: bool = false
var _loops: bool = true


## The frame shown time seconds after the look started, or null if it cannot play.
func texture_at(time: float) -> Texture2D:
	if not _checked:
		_checked = true
		_ends = SpriteLoop.frame_ends(sprite_frames, animation)
		_loops = not _ends.is_empty() and sprite_frames.get_animation_loop(animation)
	if _ends.is_empty():
		return null
	var frame: int = _ends.size() - 1
	if _loops or time < _ends[frame]:
		frame = SpriteLoop.frame_at(_ends, time)
	return sprite_frames.get_frame_texture(animation, frame)


## Draws the look on canvas centered at pos, pointed along direction if it turns, time seconds
## into its animation, at its scale or, if width > 0, with its frame that many px wide. Returns
## false (drawing nothing) if it cannot play.
func draw(canvas: CanvasItem, pos: Vector2, direction: Vector2, time: float,
		tint: Color = Color.WHITE, width: float = 0.0) -> bool:
	var texture: Texture2D = texture_at(time)
	if texture == null:
		return false
	var angle: float = direction.angle() - deg_to_rad(heading_deg) if turns else 0.0
	var size: float = SpriteLoop.ART_SCALE * scale
	if width > 0.0:
		size = width / texture.get_width()
	canvas.draw_set_transform(pos, angle, Vector2.ONE * size)
	canvas.draw_texture(texture, -texture.get_size() * 0.5, tint)
	canvas.draw_set_transform(Vector2.ZERO)
	return true
