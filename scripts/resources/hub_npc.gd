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
