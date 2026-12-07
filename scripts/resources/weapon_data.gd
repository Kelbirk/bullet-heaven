class_name WeaponData
extends Resource
## One weapon, a "skill" in the story (docs/design.md, "Data format"). One .tres per weapon
## in data/weapons/. weapon_system.gd says how each Kind uses the fields.

enum Kind { PROJECTILE, ORBIT, PULSE }

@export var id: StringName
## The skill's name before the reveal.
@export var fantasy_name: String
## The implant function it really is.
@export var real_name: String
## E to S, shown in the status window.
@export var skill_rank: StringName = &"E"
@export var kind: Kind = Kind.PROJECTILE
@export var damage: float = 5.0
## Seconds between shots or pulses. ORBIT: seconds before a body hits the same enemy again.
@export var cooldown: float = 1.0
## Projectiles per shot, or orbiting bodies.
@export var count: int = 1
## PROJECTILE: px/s. ORBIT: degrees/s.
@export var speed: float = 300.0
## PROJECTILE: seconds alive. PULSE: seconds the effect shows.
@export var lifetime: float = 1.5
## Size of one projectile or orbiting body.
@export var radius: float = 6.0
## ORBIT: orbit distance. PULSE: blast radius. Scaled by Intellect.
@export var area: float = 0.0
## Extra enemies a shot passes through.
@export var pierce: int = 0
@export var color: Color = Color.WHITE
