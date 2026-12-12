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
## An idle animation sheet of equal frames, left to right then top to bottom. Without one the
## character is drawn as a circle in their characters.json color.
@export var sprite_sheet: Texture2D
@export var frame_size: Vector2i = Vector2i(256, 256)
@export var frame_count: int = 1
@export var frames_per_second: float = 6.0
## Mirror the art (sheets face right), e.g. to face the middle of the hub.
@export var flip_h: bool = false


## The frame shown time seconds into the idle loop.
func frame_at(time: float) -> int:
	return int(time * frames_per_second) % maxi(frame_count, 1)


## Where frame sits in sprite_sheet.
func frame_region(frame: int) -> Rect2:
	var columns: int = maxi(sprite_sheet.get_width() / frame_size.x, 1)
	return Rect2(Vector2(frame % columns, frame / columns) * Vector2(frame_size), Vector2(frame_size))
