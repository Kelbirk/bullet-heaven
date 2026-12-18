class_name RunState
extends RefCounted
## All data of one gate run (docs/design.md, "Defaults to tune"). game.gd makes a fresh one
## in start_run(), so nothing leaks from one run into the next.

## Max HP before permanent stats (Vitality).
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
## Distance in pixels at which XP gems start flying to the player, before Perception.
const BASE_PICKUP_RADIUS: float = 80.0
## HP restored per second before Vitality and upgrades.
const BASE_REGEN: float = 0.0
## Chance per hit to crit before upgrades; crits themselves arrive in M14.
const BASE_CRIT_CHANCE: float = 0.0
const BASE_XP_GAIN: float = 1.0
## boss_uid before the boss spawns.
const NO_BOSS: int = -1
## Fixed seed for upgrade offers, so runs (and tests) repeat exactly.
const UPGRADE_SEED: int = 1
## Fixed seed for where STRIKE weapons land, so runs (and tests) repeat exactly.
const STRIKE_SEED: int = 1
## Base value of every player stat an upgrade can target (StatCalc.PLAYER_STATS).
const PLAYER_BASES: Dictionary[StringName, float] = {
	&"move_speed": BASE_MOVE_SPEED, &"max_hp": BASE_MAX_HP, &"regen": BASE_REGEN,
	&"pickup_radius": BASE_PICKUP_RADIUS, &"crit_chance": BASE_CRIT_CHANCE,
	&"xp_gain": BASE_XP_GAIN,
}

## Seconds since the run started.
var run_time: float = 0.0
## Number of simulation steps taken.
var frame: int = 0
var max_hp: float = BASE_MAX_HP
var hp: float = BASE_MAX_HP
var move_speed: float = BASE_MOVE_SPEED
## HP restored per second while alive.
var regen: float = BASE_REGEN
var crit_chance: float = BASE_CRIT_CHANCE
var spawn_seed: int = SPAWN_SEED
## Seconds of invulnerability left.
var invuln_left: float = 0.0
## Owned weapon ids, in the order they were gained.
var weapons: Array[StringName] = []
## Seconds until each owned weapon fires next; parallel to weapons. ORBIT weapons do not use it.
var weapon_cooldowns: PackedFloat32Array = []
## ORBIT: angle of the first body in radians; parallel to weapons.
var orbit_angles: PackedFloat32Array = []
## ORBIT: enemy uid → seconds until this weapon's bodies may hit it again; parallel to weapons.
var orbit_rehit: Array[Dictionary] = []
## PULSE: seconds the last blast stays on screen; parallel to weapons.
var pulse_show_left: PackedFloat32Array = []
## PULSE: weapon slots that went off in this step's Fire step; their damage lands in Collide.
var pulses_due: PackedInt32Array = []
## CHAIN: the last bolt's points (the player's position, then each enemy struck) and the
## seconds it still shows; parallel to weapons.
var chain_points: Array[PackedVector2Array] = []
var chain_show_left: PackedFloat32Array = []
## CHAIN: weapon slots that cast in this step's Fire step; their bolts strike in Collide.
var chains_due: PackedInt32Array = []
## STRIKE: one row per strike on screen: where it lands, seconds since it appeared, and the
## slot of the weapon that cast it.
var strike_positions: PackedVector2Array = []
var strike_ages: PackedFloat32Array = []
var strike_slots: PackedInt32Array = []
## STRIKE: rows that landed in this step's Fire step; their damage lands in Collide.
var strikes_due: PackedInt32Array = []
## Picks the enemies STRIKE weapons fall on.
var strike_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Each owned weapon's effective stats (a copy of its WeaponData with upgrades applied),
## rebuilt by refresh_stats() whenever an upgrade is picked.
var weapon_stats: Dictionary[StringName, WeaponData] = {}
## Times each upgrade has been picked this run, by upgrade id.
var upgrade_stacks: Dictionary[StringName, int] = {}
## Draws the upgrade offers.
var upgrade_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## In-run level; resets every run.
var level: int = START_LEVEL
## XP toward the next level. A float, because xp_gain may scale gem values.
var xp: float = 0.0
## Multiplier on every XP pickup (Intellect and upgrades raise it later).
var xp_gain: float = BASE_XP_GAIN
var pickup_radius: float = BASE_PICKUP_RADIUS
## Levels gained but not yet spent on an upgrade card.
var pending_level_ups: int = 0
## Enemies killed this run.
var kills: int = 0
## Set when the run is over; game.gd stops stepping the simulation.
var ended: bool = false
## Why the run ended: one of GateRewards' RESULT_ ids. Empty while running.
var result: StringName = &""
## Permanent stat points this run earned, set when it ends.
var reward_points: int = 0
## Set when the run ends: whether it was the gate's first clear, the skill it unlocked (or
## empty) and whether the protagonist's rank rose.
var first_clear: bool = false
var unlocked_skill: StringName = &""
var ranked_up: bool = false
## The gate's boss: whether it has spawned, and its EnemyManager uid (-1 before it spawns).
var boss_spawned: bool = false
var boss_uid: int = NO_BOSS
## Permanent stats (stat name → value), copied at run start; a run never writes back to them.
var stats: Dictionary[StringName, int] = {}
## Unlocked skill ids, copied at run start: only these appear as grants_weapon cards.
var unlocked_skills: Array[StringName] = []


## permanent_stats: stat name → value, from Meta.state.stats_snapshot(). Copied, so later changes
## to the dictionary passed in never reach this run. Empty means every stat at its start value.
## skills: unlocked skill ids, from Meta.state.unlocked_skills(); also copied.
func _init(permanent_stats: Dictionary[StringName, int] = {},
		skills: Array[StringName] = []) -> void:
	stats = permanent_stats.duplicate()
	unlocked_skills = skills.duplicate()
	ContentDB.ensure_loaded()
	upgrade_rng.seed = UPGRADE_SEED
	strike_rng.seed = STRIKE_SEED
	add_weapon(START_WEAPON_ID)


## Adds a weapon to the run, ready to fire on the next step.
func add_weapon(id: StringName) -> void:
	weapons.append(id)
	weapon_cooldowns.append(0.0)
	orbit_angles.append(0.0)
	orbit_rehit.append({})
	pulse_show_left.append(0.0)
	chain_points.append(PackedVector2Array())
	chain_show_left.append(0.0)
	refresh_stats()


## Takes every weapon away from the run (tests of enemies or damage that must not be shot).
func remove_all_weapons() -> void:
	weapons.clear()
	weapon_cooldowns.clear()
	orbit_angles.clear()
	orbit_rehit.clear()
	pulse_show_left.clear()
	pulses_due.clear()
	chain_points.clear()
	chain_show_left.clear()
	chains_due.clear()
	strike_positions.clear()
	strike_ages.clear()
	strike_slots.clear()
	strikes_due.clear()
	weapon_stats.clear()


## Times the upgrade with this id has been picked this run.
func stacks_of(id: StringName) -> int:
	return upgrade_stacks.get(id, 0)


## Recomputes every player stat and every owned weapon's stats from base values, permanent stats
## and the picked upgrades. A higher max HP also heals by the amount it went up.
func refresh_stats() -> void:
	for stat: StringName in PLAYER_BASES:
		var base: float = StatCalc.permanent_base(PLAYER_BASES[stat], stat, stats)
		var value: float = StatCalc.effective(base, StatCalc.PLAYER_TARGET, stat, upgrade_stacks)
		if stat == &"max_hp":
			hp = minf(value, hp + maxf(0.0, value - max_hp))
		set(stat, value)
	weapon_stats.clear()
	for id: StringName in weapons:
		var data: WeaponData = ContentDB.weapon(id)
		if data != null:  # validate_data.gd reports unknown ids
			weapon_stats[id] = StatCalc.weapon_stats(data, upgrade_stacks, stats)


## Restores HP up to max_hp. Does nothing once the run has ended.
func heal(amount: float) -> void:
	if ended or amount <= 0.0:
		return
	hp = minf(max_hp, hp + amount)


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


## Counts down the invulnerability window and applies regen. Returns true if HP changed.
func tick(delta: float) -> bool:
	invuln_left = maxf(0.0, invuln_left - delta)
	var before: float = hp
	if not is_dead():
		heal(regen * delta)
	return hp != before
