class_name SpriteLoop
extends RefCounted
## Frame timing for a looping SpriteFrames animation drawn by hand in a _draw() (hub characters,
## enemies), where there is no AnimatedSprite2D to keep the clock. Also the scale every
## character sprite (hero, hub characters, enemies) is drawn at.

## The sheets' 256 px cells drawn at this fraction of their size.
const ART_SCALE: float = 0.5


## When each frame of the animation ends, in seconds from the loop's start, honoring the
## animation's speed and each frame's relative duration. Empty if it cannot play.
static func frame_ends(frames: SpriteFrames, animation: StringName) -> PackedFloat32Array:
	var ends: PackedFloat32Array = []
	if frames == null or not frames.has_animation(animation):
		return ends
	var speed: float = frames.get_animation_speed(animation)
	if speed <= 0.0:
		return ends
	var total: float = 0.0
	for i: int in frames.get_frame_count(animation):
		total += frames.get_frame_duration(animation, i) / speed
		ends.append(total)
	if total <= 0.0:
		ends.clear()
	return ends


## The frame shown time seconds into the loop, for ends from frame_ends(); 0 if ends is empty.
static func frame_at(ends: PackedFloat32Array, time: float) -> int:
	if ends.is_empty():
		return 0
	var left: float = fposmod(time, ends[ends.size() - 1])
	for i: int in ends.size():
		if left < ends[i]:
			return i
	return ends.size() - 1


## The frame shown time seconds into an animation played once, holding its last frame after it
## ends, for ends from frame_ends(); 0 if ends is empty.
static func frame_once(ends: PackedFloat32Array, time: float) -> int:
	for i: int in ends.size():
		if time < ends[i]:
			return i
	return maxi(0, ends.size() - 1)
