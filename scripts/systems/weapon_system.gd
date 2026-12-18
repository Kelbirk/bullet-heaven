class_name WeaponSystem
extends RefCounted
## Fire step (docs/design.md, "Game loop", step 4): ticks each owned weapon and asks the
## projectile manager for new shots, turns orbits and sets off pulses. Collide step (step 5):
## strike() lands orbit and pulse damage. Cooldowns, angles and each weapon's effective stats
## (upgrades applied) live in RunState, so there is no per-weapon upgrade code.
##   PROJECTILE: count shots every cooldown, aimed at the nearest enemy (projectile_manager.gd).
##   ORBIT: count bodies circle the player at area px, turning speed degrees/s. A body hits an
##     enemy it overlaps; the same weapon hits that enemy again only after cooldown.
##   PULSE: every cooldown, hits every enemy within area px; the blast shows for lifetime.
##   RAISE: every cooldown, raises the newest corpse within area px as an ally, while fewer than
##     count are alive (ally_manager.gd). With nothing to raise it waits, ready, without banking
##     extra casts.
##   CHAIN: every cooldown, a bolt strikes the nearest enemy within reach of the player, then
##     jumps on to the nearest enemy within reach of the last one it struck and not yet struck,
##     until it has struck count; it shows for lifetime. With no enemy in reach it waits, ready.
##   STRIKE: every cooldown, count strikes fall on different enemies picked at random within
##     reach of the player, and land lifetime later where each enemy stood, hitting every enemy
##     within area px of that spot. With no enemy in reach it waits, ready.

## Angle in radians between neighbouring shots when a weapon fires several at once.
const SPREAD_ANGLE: float = 0.2
## STRIKE without a look: seconds it stays on screen after it lands.
const STRIKE_FADE_TIME: float = 0.3
## Kinds that wait, ready, when they have nothing to cast at, instead of banking casts.
const WAITING_KINDS: Array[WeaponData.Kind] = [
	WeaponData.Kind.RAISE, WeaponData.Kind.CHAIN, WeaponData.Kind.STRIKE,
]


func fire(delta: float, state: RunState, origin: Vector2, facing: Vector2,
		enemies: EnemyManager, projectiles: ProjectileManager, allies: AllyManager = null) -> void:
	state.pulses_due.clear()
	state.chains_due.clear()
	_age_strikes(state, delta)
	for w: int in state.weapons.size():
		var data: WeaponData = state.weapon_stats.get(state.weapons[w], null)
		if data == null:
			continue  # validate_data.gd reports unknown ids
		match data.kind:
			WeaponData.Kind.ORBIT:
				state.orbit_angles[w] = wrapf(state.orbit_angles[w] + deg_to_rad(data.speed) * delta,
					0.0, TAU)
				_tick_rehit(state.orbit_rehit[w], delta)
				continue
			WeaponData.Kind.PULSE:
				state.pulse_show_left[w] = maxf(0.0, state.pulse_show_left[w] - delta)
			WeaponData.Kind.CHAIN:
				state.chain_show_left[w] = maxf(0.0, state.chain_show_left[w] - delta)
		state.weapon_cooldowns[w] -= delta
		if state.weapon_cooldowns[w] > 0.0:
			continue
		var cast: bool = true
		match data.kind:
			WeaponData.Kind.RAISE:
				cast = allies != null and allies.raise(data, origin)
			WeaponData.Kind.CHAIN:
				cast = enemies.nearest(origin, data.reach) >= 0
				if cast:
					state.chains_due.append(w)
			WeaponData.Kind.STRIKE:
				cast = _cast_strikes(data, w, state, origin, enemies)
		if data.kind in WAITING_KINDS:
			state.weapon_cooldowns[w] = data.cooldown if cast else 0.0
			continue
		state.weapon_cooldowns[w] += data.cooldown
		if data.kind == WeaponData.Kind.PULSE:
			state.pulse_show_left[w] = data.lifetime
			state.pulses_due.append(w)
		else:
			shoot(data, aim(data, origin, facing, enemies), origin, projectiles)


## Collide step: orbit bodies, this step's pulses and chain bolts, and the strikes that landed
## damage the living enemies they reach. Enemies are not removed here (see
## EnemyManager.remove_dead()).
func strike(state: RunState, origin: Vector2, enemies: EnemyManager) -> void:
	for w: int in state.weapons.size():
		var data: WeaponData = state.weapon_stats.get(state.weapons[w], null)
		if data != null and data.kind == WeaponData.Kind.ORBIT:
			for body: Vector2 in orbit_points(data, state.orbit_angles[w], origin):
				_orbit_hit(data, body, state.orbit_rehit[w], enemies)
	for w: int in state.pulses_due:
		var data: WeaponData = state.weapon_stats[state.weapons[w]]
		pulse(data, origin, enemies)
	for w: int in state.chains_due:
		var data: WeaponData = state.weapon_stats[state.weapons[w]]
		state.chain_points[w] = chain(data, origin, enemies)
		state.chain_show_left[w] = data.lifetime
	for r: int in state.strikes_due:
		var data: WeaponData = state.weapon_stats[state.weapons[state.strike_slots[r]]]
		pulse(data, state.strike_positions[r], enemies)


## Unit direction toward the nearest living enemy the shot can reach, else facing.
static func aim(data: WeaponData, origin: Vector2, facing: Vector2,
		enemies: EnemyManager) -> Vector2:
	var target: int = enemies.nearest(origin, data.speed * data.lifetime)
	if target < 0:
		return facing
	var offset: Vector2 = enemies.positions[target] - origin
	return facing if offset.is_zero_approx() else offset.normalized()


## Fires data.count projectiles from origin, fanned around direction.
static func shoot(data: WeaponData, direction: Vector2, origin: Vector2,
		projectiles: ProjectileManager) -> void:
	var middle: float = (data.count - 1) * 0.5
	for k: int in data.count:
		var velocity: Vector2 = direction.rotated((k - middle) * SPREAD_ANGLE) * data.speed
		projectiles.spawn(origin, velocity, data.damage, data.radius, data.lifetime,
			data.pierce, data.color, false, data.look)


## Centers of an orbit weapon's data.count bodies, evenly spaced at data.area around origin,
## the first at angle (radians).
static func orbit_points(data: WeaponData, angle: float, origin: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for k: int in data.count:
		points.append(origin + Vector2.RIGHT.rotated(angle + TAU * k / data.count) * data.area)
	return points


## A chain bolt from origin: strikes the nearest living enemy within data.reach, then from each
## enemy struck the nearest living one within data.reach it has not struck, up to data.count.
## Returns origin followed by where each enemy struck stood.
static func chain(data: WeaponData, origin: Vector2, enemies: EnemyManager) -> PackedVector2Array:
	var points: PackedVector2Array = [origin]
	var struck: PackedInt32Array = []
	var from: Vector2 = origin
	for k: int in data.count:
		var best: int = -1
		var best_sq: float = data.reach * data.reach
		for i: int in enemies.candidates(from, data.reach):
			var dist_sq: float = enemies.positions[i].distance_squared_to(from)
			if dist_sq <= best_sq and enemies.is_alive(i) and not struck.has(i):
				best = i
				best_sq = dist_sq
		if best < 0:
			break
		enemies.damage(best, data.damage)
		struck.append(best)
		from = enemies.positions[best]
		points.append(from)
	return points


## Seconds a STRIKE stays on screen: its lifetime to land, then the rest of its look after the
## impact frame (or STRIKE_FADE_TIME without one).
static func strike_show_time(data: WeaponData) -> float:
	if data.look == null or data.look.length() <= 0.0:
		return data.lifetime + STRIKE_FADE_TIME
	return data.lifetime + data.look.length() - data.look.start_of(data.look.impact_frame)


## Damages every living enemy whose body reaches within data.area of origin. Returns how many.
static func pulse(data: WeaponData, origin: Vector2, enemies: EnemyManager) -> int:
	var hits: int = 0
	for i: int in enemies.candidates(origin, data.area):
		if not enemies.is_alive(i):
			continue
		var reach: float = data.area + enemies.data_at(i).radius
		if origin.distance_squared_to(enemies.positions[i]) <= reach * reach:
			enemies.damage(i, data.damage)
			hits += 1
	return hits


## One orbit body hits the living enemies it overlaps that are not waiting to be hit again.
static func _orbit_hit(data: WeaponData, body: Vector2, rehit: Dictionary,
		enemies: EnemyManager) -> void:
	for i: int in enemies.candidates(body, data.radius):
		if not enemies.is_alive(i) or rehit.has(enemies.uids[i]):
			continue
		var reach: float = data.radius + enemies.data_at(i).radius
		if body.distance_squared_to(enemies.positions[i]) < reach * reach:
			enemies.damage(i, data.damage)
			rehit[enemies.uids[i]] = data.cooldown


## Starts up to data.count strikes of weapon slot w on different living enemies picked at random
## within data.reach of origin. Returns false (starting none) if no enemy is in reach.
static func _cast_strikes(data: WeaponData, w: int, state: RunState, origin: Vector2,
		enemies: EnemyManager) -> bool:
	var targets: PackedInt32Array = []
	var reach_sq: float = data.reach * data.reach
	for i: int in enemies.candidates(origin, data.reach):
		if enemies.is_alive(i) and enemies.positions[i].distance_squared_to(origin) <= reach_sq:
			targets.append(i)
	if targets.is_empty():
		return false
	targets.sort()  # hash order is not stable; sorted rows keep runs repeatable
	for k: int in mini(data.count, targets.size()):
		var pick: int = state.strike_rng.randi_range(k, targets.size() - 1)
		var chosen: int = targets[pick]
		targets[pick] = targets[k]
		state.strike_positions.append(enemies.positions[chosen])
		state.strike_ages.append(0.0)
		state.strike_slots.append(w)
	return true


## Ages every strike: drops those done showing, and lists in strikes_due those that land in this
## step (their age passes their weapon's lifetime).
static func _age_strikes(state: RunState, delta: float) -> void:
	state.strikes_due.clear()
	for r: int in range(state.strike_ages.size() - 1, -1, -1):
		var data: WeaponData = state.weapon_stats.get(state.weapons[state.strike_slots[r]], null)
		if data == null or state.strike_ages[r] + delta > strike_show_time(data):
			state.strike_positions.remove_at(r)
			state.strike_ages.remove_at(r)
			state.strike_slots.remove_at(r)
	for r: int in state.strike_ages.size():
		var data: WeaponData = state.weapon_stats[state.weapons[state.strike_slots[r]]]
		var before: float = state.strike_ages[r]
		state.strike_ages[r] = before + delta
		if before < data.lifetime and before + delta >= data.lifetime:
			state.strikes_due.append(r)


## Counts down every wait in rehit and forgets the ones that ran out.
static func _tick_rehit(rehit: Dictionary, delta: float) -> void:
	for uid: int in rehit.keys():
		var left: float = rehit[uid] - delta
		if left <= 0.0:
			rehit.erase(uid)
		else:
			rehit[uid] = left
