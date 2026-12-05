class_name RunState
extends RefCounted
## All data of one gate run (docs/design.md, "Defaults to tune"). game.gd makes a fresh one
## in start_run(), so nothing leaks from one run into the next.

## Max HP before permanent stats (Vitality arrives in M7).
const BASE_MAX_HP: float = 50.0
## Seconds of invulnerability after contact damage.
const INVULN_TIME: float = 0.5
## Pixels per second at full stick or key input.
const BASE_MOVE_SPEED: float = 200.0
## Fixed seed so runs (and tests) repeat exactly.
const SPAWN_SEED: int = 1
## Every run starts with this weapon only (docs/design.md, "Data format").
const START_WEAPON_ID: StringName = &"magic_bolt"
## Remaining invulnerability below this counts as none, so float drift cannot add a frame.
const TIME_EPSILON: float = 0.0001
## In-run level at the start of every run.
const START_LEVEL: int = 1
## XP needed for the next level is XP_BASE + XP_PER_LEVEL × level (docs/design.md, "Defaults to tune").
const XP_BASE: int = 5
const XP_PER_LEVEL: int = 4
## Distance in pixels at which XP gems start flying to the player (Perception arrives in M7).
const BASE_PICKUP_RADIUS: float = 80.0

## Seconds since the run started.
var run_time: float = 0.0
## Number of simulation steps taken.
var frame: int = 0
var max_hp: float = BASE_MAX_HP
var hp: float = BASE_MAX_HP
var move_speed: float = BASE_MOVE_SPEED
var spawn_seed: int = SPAWN_SEED
## Seconds of invulnerability left.
var invuln_left: float = 0.0
## Owned weapon ids, in the order they were gained.
var weapons: Array[StringName] = []
## Seconds until each owned weapon fires next; parallel to weapons.
var weapon_cooldowns: PackedFloat32Array = []
## In-run level; resets every run.
var level: int = START_LEVEL
## XP toward the next level. A float, because xp_gain may scale gem values.
var xp: float = 0.0
## Multiplier on every XP pickup (Intellect and upgrades raise it later).
var xp_gain: float = 1.0
var pickup_radius: float = BASE_PICKUP_RADIUS
## Levels gained but not yet spent on an upgrade card (the menu arrives in M6).
var pending_level_ups: int = 0
## Enemies killed this run.
var kills: int = 0
## Set when the run is over; game.gd stops stepping the simulation.
var ended: bool = false
## Why the run ended, e.g. &"death". Empty while running.
var result: StringName = &""


func _init() -> void:
	add_weapon(START_WEAPON_ID)


## Adds a weapon to the run, ready to fire on the next step.
func add_weapon(id: StringName) -> void:
	weapons.append(id)
	weapon_cooldowns.append(0.0)


func is_invulnerable() -> bool:
	return invuln_left > TIME_EPSILON


func is_dead() -> bool:
	return hp <= 0.0


## Applies contact damage unless invulnerable or ended, then starts the invulnerability
## window. HP never drops below 0. Returns true if the hit landed.
func take_damage(amount: float) -> bool:
	if ended or amount <= 0.0 or is_invulnerable():
		return false
	hp = maxf(0.0, hp - amount)
	invuln_left = INVULN_TIME
	return true


## XP needed to go from the current level to the next.
func xp_to_next() -> int:
	return XP_BASE + XP_PER_LEVEL * level


## Adds picked-up XP, scaled by xp_gain. Overflow carries into the next level, so one large
## pickup can gain several levels. Returns how many levels were gained.
func add_xp(amount: float) -> int:
	if ended or amount <= 0.0:
		return 0
	xp += amount * xp_gain
	var gained: int = 0
	while xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		gained += 1
	pending_level_ups += gained
	return gained


## Counts down the invulnerability window.
func tick(delta: float) -> void:
	invuln_left = maxf(0.0, invuln_left - delta)
