class_name EnemyData
extends Resource
## One enemy type (docs/design.md, "Data format"). One .tres per type in data/enemies/.
## Behaviors live in enemy_behaviors.gd.

enum Behavior { CHASE, CHARGER, RANGED, TANK }

@export var id: StringName
@export var behavior: Behavior = Behavior.CHASE
## CHARGER: dash trigger distance. RANGED: preferred distance.
@export var attack_range: float = 0.0
## Seconds between dashes or shots.
@export var attack_cooldown: float = 2.0
## Wind-up shown before a dash or shot.
@export var telegraph_time: float = 0.6
## CHARGER: dash speed. RANGED: projectile speed.
@export var attack_speed: float = 300.0
## RANGED: projectile damage. CHARGER: each burst shot's damage.
@export var attack_damage: float = 5.0
## CHARGER: hostile shots fired in an even ring when a dash ends (the chief's arrows), the first
## along the dash; 0 for none. Drawn as shot_look.
@export var burst_count: int = 0
## CHARGER: the burst shots' speed in pixels per second.
@export var burst_speed: float = 220.0
## Shown before the reveal, e.g. "Bandit Cutthroat".
@export var fantasy_name: String
## Shown after the reveal.
@export var real_name: String
@export var max_hp: float = 10.0
## Pixels per second.
@export var speed: float = 60.0
@export var contact_damage: float = 5.0
## Collision and draw radius in pixels.
@export var radius: float = 10.0
@export var xp_value: int = 1
## Fantasy look.
@export var color: Color = Color.RED
## Real look, used after the reveal.
@export var real_color: Color = Color.GRAY
## True for scripted-loss champions.
@export var unkillable: bool = false
## Drawn only on the side the hero faces: hidden while behind the hero (it still moves, hits and
## can be hit).
@export var unseen_from_behind: bool = false
## Seconds an unseen_from_behind enemy takes to fade fully out or in.
@export var fade_time: float = 1.0

@export_group("Sprite")
## A looping walk animation (data/enemies/sprites/*.tres), drawn centered on the enemy at
## SpriteLoop.ART_SCALE and mirrored to face its target (sheets face right). Without one the enemy is
## drawn as a circle of radius in color.
@export var sprite_frames: SpriteFrames
@export var animation: StringName = &"walk"
## Shown instead of the walk during a wind-up and the attack after it, if sprite_frames has it.
@export var attack_animation: StringName = &"attack"
## The loop this type walks with once raised as an ally (data/enemies/sprites/*_zombie_walk.tres),
## drawn like the walk. Without one the ally is a circle tinted toward the skill's color.
@export var raised_frames: SpriteFrames
@export var raised_animation: StringName = &"walk"
## Played once in raised_frames as the ally rises, if raised_frames has it; the ally holds still
## and does not hit until it ends, then walks from the first frame of its raised loop.
@export var rise_animation: StringName = &"rise"
## A RANGED type's shot or a CHARGER's burst shots (arrows), drawn pointed along the flight. Without one the
## shot is a circle in color with a white ring.
@export var shot_look: SpriteLook

## SpriteLoop.frame_ends() of the walk, attack, raised and rise animations, worked out on first use.
var _walk_ends: PackedFloat32Array = []
var _attack_ends: PackedFloat32Array = []
var _raised_ends: PackedFloat32Array = []
var _rise_ends: PackedFloat32Array = []
var _ends_ready: bool = false


## The sprite frame shown time seconds into its loop: the attack loop while attacking (when there
## is one), else the walk. Null without sprite_frames or a playable walk.
func frame_texture(time: float, attacking: bool) -> Texture2D:
	_ready_ends()
	if _walk_ends.is_empty():
		return null
	if attacking and not _attack_ends.is_empty():
		return sprite_frames.get_frame_texture(attack_animation, SpriteLoop.frame_at(_attack_ends, time))
	return sprite_frames.get_frame_texture(animation, SpriteLoop.frame_at(_walk_ends, time))


## Seconds the rise animation lasts: 0 without a raised loop or a playable rise_animation.
func rise_time() -> float:
	_ready_ends()
	if _raised_ends.is_empty() or _rise_ends.is_empty():
		return 0.0
	return _rise_ends[_rise_ends.size() - 1]


## The rise animation's frame time seconds in (its last frame from then on), or null without one.
func rise_texture(time: float) -> Texture2D:
	if rise_time() <= 0.0:
		return null
	return raised_frames.get_frame_texture(rise_animation, SpriteLoop.frame_once(_rise_ends, time))


## The raised loop's frame time seconds in, or null without raised_frames or a playable loop.
func raised_texture(time: float) -> Texture2D:
	_ready_ends()
	if _raised_ends.is_empty():
		return null
	return raised_frames.get_frame_texture(raised_animation, SpriteLoop.frame_at(_raised_ends, time))


func _ready_ends() -> void:
	if _ends_ready:
		return
	_walk_ends = SpriteLoop.frame_ends(sprite_frames, animation)
	_attack_ends = SpriteLoop.frame_ends(sprite_frames, attack_animation)
	_raised_ends = SpriteLoop.frame_ends(raised_frames, raised_animation)
	_rise_ends = SpriteLoop.frame_ends(raised_frames, rise_animation)
	_ends_ready = true
