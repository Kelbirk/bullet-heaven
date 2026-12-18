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
## A STRIKE's look: the frame on which the strike lands (the hammer meeting the ground). The
## frames before it are stretched or squeezed to fill the weapon's lifetime.
@export var impact_frame: int = 0

## Frame end times, worked out on first use (SpriteLoop.frame_ends()).
var _ends: PackedFloat32Array = []
var _checked: bool = false
var _loops: bool = true


## The frame shown time seconds after the look started, or null if it cannot play.
func texture_at(time: float) -> Texture2D:
	_check()
	if _ends.is_empty():
		return null
	var frame: int = _ends.size() - 1
	if _loops or time < _ends[frame]:
		frame = SpriteLoop.frame_at(_ends, time)
	return sprite_frames.get_frame_texture(animation, frame)


## Seconds the animation takes once through; 0 if it cannot play.
func length() -> float:
	_check()
	return 0.0 if _ends.is_empty() else _ends[_ends.size() - 1]


## Seconds into the animation at which frame starts (clamped to the frames it has).
func start_of(frame: int) -> float:
	_check()
	if frame <= 0 or _ends.is_empty():
		return 0.0
	return _ends[mini(frame, _ends.size()) - 1]


func _check() -> void:
	if _checked:
		return
	_checked = true
	_ends = SpriteLoop.frame_ends(sprite_frames, animation)
	_loops = not _ends.is_empty() and sprite_frames.get_animation_loop(animation)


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


## Draws the look stretched from one point to another (a leg of a chain bolt): its frame's width
## spans the distance and its height is drawn at its scale. Returns false if it cannot play.
func draw_between(canvas: CanvasItem, from: Vector2, to: Vector2, time: float,
		tint: Color = Color.WHITE) -> bool:
	var texture: Texture2D = texture_at(time)
	if texture == null or from.is_equal_approx(to):
		return false
	var stretch: Vector2 = Vector2(from.distance_to(to) / texture.get_width(),
		SpriteLoop.ART_SCALE * scale)
	canvas.draw_set_transform((from + to) * 0.5, (to - from).angle(), stretch)
	canvas.draw_texture(texture, -texture.get_size() * 0.5, tint)
	canvas.draw_set_transform(Vector2.ZERO)
	return true
