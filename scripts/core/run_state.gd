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


## Counts down the invulnerability window.
func tick(delta: float) -> void:
	invuln_left = maxf(0.0, invuln_left - delta)
