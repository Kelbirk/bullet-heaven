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
## RANGED: projectile damage.
@export var attack_damage: float = 5.0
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

@export_group("Sprite")
## A looping walk animation (data/enemies/sprites/*.tres), drawn centered on the enemy at
## SpriteLoop.ART_SCALE and mirrored to face its target (sheets face right). Without one the enemy is
## drawn as a circle of radius in color.
@export var sprite_frames: SpriteFrames
@export var animation: StringName = &"walk"
