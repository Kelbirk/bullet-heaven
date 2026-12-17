class_name EnemyBehaviors
extends Object
## Per-behavior movement and attacks (docs/design.md, EnemyData). A new behavior is a new
## function here and a new EnemyData.Behavior value.
##   CHASE walks straight at its goal.
##   CHARGER walks until its goal is within attack_range, stops and flashes for telegraph_time,
##     then dashes along the line it locked when the wind-up began; one with a burst_count fires
##     that many hostile shots in an even ring as the dash ends.
##   RANGED holds about attack_range away and fires a telegraphed hostile shot, aimed when the
##     wind-up began, so the player can step out of the line.
##   TANK chases like CHASE; it differs only in separation (EnemyManager never pushes it).
## Attack state is per row in EnemyManager: state, state_left, attack_wait and aim.

enum State { WALK, WIND_UP, ATTACK }

## A charger's dash covers this multiple of its attack_range, so it carries past the spot the
## target stood on.
const DASH_REACH: float = 1.5
## A ranged enemy backs off when nearer than this fraction of its attack_range...
const RETREAT_FRACTION: float = 0.7
## ...and winds up a shot when within this multiple of it.
const FIRE_REACH: float = 1.25
## Hostile shot size and seconds alive.
const SHOT_RADIUS: float = 5.0
const SHOT_LIFETIME: float = 3.0


## Moves enemy row i for delta seconds toward goal by its behavior; a RANGED enemy's shot or a
## CHARGER's burst is added to shots (skipped when shots is null).
static func update(m: EnemyManager, i: int, goal: Vector2, delta: float,
		shots: ProjectileManager) -> void:
	var data: EnemyData = m.data_at(i)
	match data.behavior:
		EnemyData.Behavior.CHARGER:
			_charger(m, i, data, goal, delta, shots)
		EnemyData.Behavior.RANGED:
			_ranged(m, i, data, goal, delta, shots)
		_:
			m.positions[i] = chase(m.positions[i], goal, data.speed, delta)


## Walks straight at target, stopping on it rather than overshooting.
static func chase(pos: Vector2, target: Vector2, speed: float, delta: float) -> Vector2:
	return pos.move_toward(target, speed * delta)


## Seconds a charger's dash lasts.
static func dash_time(data: EnemyData) -> float:
	return data.attack_range * DASH_REACH / data.attack_speed


## Fires data.burst_count hostile shots from pos in an even ring, the first along aim.
static func burst(pos: Vector2, aim: Vector2, data: EnemyData, shots: ProjectileManager) -> void:
	for n: int in data.burst_count:
		var direction: Vector2 = aim.rotated(TAU * n / data.burst_count)
		shots.spawn(pos, direction * data.burst_speed, data.attack_damage, SHOT_RADIUS,
			SHOT_LIFETIME, 0, data.color, true, data.shot_look)


static func _charger(m: EnemyManager, i: int, data: EnemyData, goal: Vector2, delta: float,
		shots: ProjectileManager) -> void:
	match m.state[i]:
		State.WIND_UP:
			m.state_left[i] -= delta
			if m.state_left[i] <= 0.0:
				m.state[i] = State.ATTACK
				m.state_left[i] = dash_time(data)
		State.ATTACK:
			var moving: float = minf(delta, m.state_left[i])
			m.positions[i] += m.aim[i] * data.attack_speed * moving
			m.state_left[i] -= delta
			if m.state_left[i] <= 0.0:
				if shots != null:
					burst(m.positions[i], m.aim[i], data, shots)
				_recover(m, i, data)
		_:
			m.attack_wait[i] = maxf(0.0, m.attack_wait[i] - delta)
			var reach_sq: float = data.attack_range * data.attack_range
			if m.attack_wait[i] <= 0.0 and m.positions[i].distance_squared_to(goal) <= reach_sq:
				_wind_up(m, i, data, goal)
			else:
				m.positions[i] = chase(m.positions[i], goal, data.speed, delta)


static func _ranged(m: EnemyManager, i: int, data: EnemyData, goal: Vector2, delta: float,
		shots: ProjectileManager) -> void:
	var pos: Vector2 = m.positions[i]
	if m.state[i] == State.WIND_UP:
		m.state_left[i] -= delta
		if m.state_left[i] <= 0.0:
			if shots != null:
				shots.spawn(pos, m.aim[i] * data.attack_speed, data.attack_damage, SHOT_RADIUS,
					SHOT_LIFETIME, 0, data.color, true, data.shot_look)
			_recover(m, i, data)
		return
	m.attack_wait[i] = maxf(0.0, m.attack_wait[i] - delta)
	var dist: float = pos.distance_to(goal)
	if m.attack_wait[i] <= 0.0 and dist <= data.attack_range * FIRE_REACH:
		_wind_up(m, i, data, goal)
	elif dist > data.attack_range:
		m.positions[i] = pos.move_toward(goal, minf(data.speed * delta, dist - data.attack_range))
	elif dist < data.attack_range * RETREAT_FRACTION:
		m.positions[i] = pos - _direction(pos, goal) * data.speed * delta


## Starts a wind-up aimed at goal from where the enemy stands now.
static func _wind_up(m: EnemyManager, i: int, data: EnemyData, goal: Vector2) -> void:
	m.aim[i] = _direction(m.positions[i], goal)
	m.state[i] = State.WIND_UP
	m.state_left[i] = data.telegraph_time


## Back to walking, with the attack on cooldown.
static func _recover(m: EnemyManager, i: int, data: EnemyData) -> void:
	m.state[i] = State.WALK
	m.state_left[i] = 0.0
	m.attack_wait[i] = data.attack_cooldown


## Unit vector from pos toward goal (right when they coincide).
static func _direction(pos: Vector2, goal: Vector2) -> Vector2:
	var offset: Vector2 = goal - pos
	return Vector2.RIGHT if offset.is_zero_approx() else offset.normalized()
