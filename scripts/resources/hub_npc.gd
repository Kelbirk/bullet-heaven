class_name HubNpc
extends Resource
## A character standing in the hub (docs/design.md, "The hub"). Talking plays the last scene in
## scenes whose flag in scene_flags is set or empty (Meta.state.talk_scene()). A character that
## offers_status (the instructor) also offers the status window on their scene's last line.

## An id in data/story/characters.json.
@export var character_id: StringName
@export var position: Vector2
## Scene ids, oldest first.
@export var scenes: Array[StringName] = []
## Per scene: the story flag it needs, or empty. Same length as scenes.
@export var scene_flags: Array[StringName] = []
## Talking offers a Status Window button on the scene's last line; with no scene to say, talking
## opens the status window directly.
@export var offers_status: bool = false

@export_group("Sprite")
## A looping idle animation (data/hub/*_idle.tres), editable in the editor; frames may come from
## several sheets. Without one the character is drawn as a circle in their characters.json color.
@export var sprite_frames: SpriteFrames
@export var animation: StringName = &"idle"
## Mirror the art (sheets face right), e.g. to face the middle of the hub.
@export var flip_h: bool = false


## The frame shown time seconds into the loop, honoring the animation's speed and each frame's
## relative duration.
func frame_at(time: float) -> int:
	var count: int = sprite_frames.get_frame_count(animation)
	var total: float = 0.0
	for i: int in count:
		total += sprite_frames.get_frame_duration(animation, i)
	if count == 0 or total <= 0.0:
		return 0
	var left: float = fmod(time * sprite_frames.get_animation_speed(animation), total)
	for i: int in count:
		left -= sprite_frames.get_frame_duration(animation, i)
		if left < 0.0:
			return i
	return count - 1


func frame_texture(time: float) -> Texture2D:
	return sprite_frames.get_frame_texture(animation, frame_at(time))
