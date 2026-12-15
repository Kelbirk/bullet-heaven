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

## Angle in radians between neighbouring shots when a weapon fires several at once.
const SPREAD_ANGLE: float = 0.2


func fire(delta: float, state: RunState, origin: Vector2, facing: Vector2,
		enemies: EnemyManager, projectiles: ProjectileManager, allies: AllyManager = null) -> void:
	state.pulses_due.clear()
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
		state.weapon_cooldowns[w] -= delta
		if state.weapon_cooldowns[w] > 0.0:
			continue
		if data.kind == WeaponData.Kind.RAISE:
			var raised: bool = allies != null and allies.raise(data, origin)
			state.weapon_cooldowns[w] = data.cooldown if raised else 0.0
			continue
		state.weapon_cooldowns[w] += data.cooldown
		if data.kind == WeaponData.Kind.PULSE:
			state.pulse_show_left[w] = data.lifetime
			state.pulses_due.append(w)
		else:
			shoot(data, aim(data, origin, facing, enemies), origin, projectiles)


## Collide step: orbit bodies and this step's pulses damage the living enemies they reach.
## Enemies are not removed here (see EnemyManager.remove_dead()).
func strike(state: RunState, origin: Vector2, enemies: EnemyManager) -> void:
	for w: int in state.weapons.size():
		var data: WeaponData = state.weapon_stats.get(state.weapons[w], null)
		if data != null and data.kind == WeaponData.Kind.ORBIT:
			for body: Vector2 in orbit_points(data, state.orbit_angles[w], origin):
				_orbit_hit(data, body, state.orbit_rehit[w], enemies)
	for w: int in state.pulses_due:
		var data: WeaponData = state.weapon_stats[state.weapons[w]]
		pulse(data, origin, enemies)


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


## Counts down every wait in rehit and forgets the ones that ran out.
static func _tick_rehit(rehit: Dictionary, delta: float) -> void:
	for uid: int in rehit.keys():
		var left: float = rehit[uid] - delta
		if left <= 0.0:
			rehit.erase(uid)
		else:
			rehit[uid] = left
