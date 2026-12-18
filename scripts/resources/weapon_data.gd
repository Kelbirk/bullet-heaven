class_name WeaponData
extends Resource
## One weapon, a "skill" in the story (docs/design.md, "Data format"). One .tres per weapon
## in data/weapons/. weapon_system.gd says how each Kind uses the fields.

enum Kind { PROJECTILE, ORBIT, PULSE, RAISE, CHAIN, STRIKE }

@export var id: StringName
## The skill's name before the reveal.
@export var fantasy_name: String
## The implant function it really is.
@export var real_name: String
## E to S, shown in the status window.
@export var skill_rank: StringName = &"E"
@export var kind: Kind = Kind.PROJECTILE
@export var damage: float = 5.0
## Seconds between shots, pulses or raises. ORBIT: seconds before a body hits the same enemy again.
@export var cooldown: float = 1.0
## Projectiles per shot, orbiting bodies, RAISE: most allies alive at once, CHAIN: enemies one
## bolt strikes, STRIKE: strikes per cast.
@export var count: int = 1
## PROJECTILE: px/s. ORBIT: degrees/s.
@export var speed: float = 300.0
## PROJECTILE: seconds alive. PULSE and CHAIN: seconds the effect shows. RAISE: seconds an ally
## lasts. STRIKE: seconds from a strike appearing to it landing.
@export var lifetime: float = 1.5
## Size of one projectile or orbiting body.
@export var radius: float = 6.0
## ORBIT: orbit distance. PULSE and STRIKE: blast radius. RAISE: how far from the player a
## corpse can rise. Scaled by Intellect.
@export var area: float = 0.0
## CHAIN: how far a bolt reaches from the player to its first enemy, and from each enemy to the
## next. STRIKE: how far from the player a strike's target may stand.
@export var reach: float = 0.0
## Extra enemies a shot passes through.
@export var pierce: int = 0
@export var color: Color = Color.WHITE
## Unlocked in every save, old and new, without clearing a gate (MetaState applies it on load).
@export var starts_unlocked: bool = false
## Drawn in place of the circle: a PROJECTILE's shot, each ORBIT body, the tornadoes a PULSE
## throws out to its blast radius, each leg of a CHAIN's bolt or a STRIKE's fall. Null keeps the
## circles and lines.
@export var look: SpriteLook
