class_name GateData
extends Resource
## One gate: a timed wave schedule, then a boss (docs/design.md, "Gates"). Gates in data/gates/
## appear in the hub's gate select; tests/data/ gates never do.

@export var id: StringName
## e.g. "E-Rank Gate: The Hollow Cellar"; shown before the reveal.
@export var fantasy_name: String
## Shown after the reveal.
@export var real_name: String
## E, D, C, B, A or S.
@export var rank: StringName = &"E"
## Seconds before the boss spawns. Waves keep their own start and end times, before and after.
@export var duration: float = 600.0
@export var waves: Array[WaveData] = []
## An EnemyData id.
@export var boss_id: StringName
## The run always ends in defeat (Act 3; not played before then).
@export var scripted_loss: bool = false
## Scene played after a scripted loss.
@export var loss_chapter: StringName
@export var reward_stat_points: int = 3
## Weapon unlocked on first clear, or empty.
@export var reward_skill_id: StringName
## Story scene played over the hub before the run while unseen, or empty.
@export var intro_chapter: StringName
## Story scene played in the hub after the first clear (once), or empty.
@export var outro_chapter: StringName
## The ground the run is played on (data/maps/), or null for the plain grid.
@export var map: ArenaMap
## Gate that must be cleared first, or empty.
@export var requires: StringName
