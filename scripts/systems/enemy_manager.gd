class_name EnemyManager
extends Node2D
## Every living enemy as a row in parallel arrays, drawn in one _draw() (docs/design.md,
## "Core architecture"). Rows are removed by moving the last row into the gap, so row
## indexes are only stable until the next removal; uids are stable for an enemy's whole life.
## The spatial hash is rebuilt at the end of step(); spawn() and remove() mark it stale, and
## the next query rebuilds it, so a query never sees moved or missing rows.
## Projectile hits lower hp during the Collide step, but dead rows stay (and are skipped by
## queries) until remove_dead() in the Resolve step.

## Fraction of an overlap resolved per second; light, so crowds stay soft-edged.
const SEPARATION_RATE: float = 30.0
## Below this distance two enemies count as coincident and get a fixed push direction.
const COINCIDENT_EPSILON: float = 0.001
## Golden angle in radians: spreads the push directions of coincident pairs.
const COINCIDENT_ANGLE_STEP: float = 2.39996

## Enemy types seen so far; type_index points into this.
var defs: Array[EnemyData] = []
var type_index: PackedInt32Array = []
var positions: PackedVector2Array = []
var hp: PackedFloat32Array = []
## Stable id per enemy, never reused within a run.
var uids: PackedInt32Array = []
## Where each enemy removed by the last remove_dead() died, and the xp_value it drops.
var death_positions: PackedVector2Array = []
var death_xp: PackedInt32Array = []
## The uid and type of each enemy removed by the last remove_dead().
var death_uids: PackedInt32Array = []
var death_types: Array[EnemyData] = []

var _def_lookup: Dictionary[StringName, int] = {}
var _alive_by_id: Dictionary[StringName, int] = {}
var _max_radius: float = 0.0
var _hash: SpatialHash = SpatialHash.new()
var _hash_stale: bool = false
var _next_uid: int = 0


func count() -> int:
	return positions.size()


## Living enemies of the type with this id.
func count_of(id: StringName) -> int:
	return _alive_by_id.get(id, 0)


func data_at(index: int) -> EnemyData:
	return defs[type_index[index]]


## Adds one enemy at full HP. Returns its row index.
func spawn(data: EnemyData, pos: Vector2) -> int:
	type_index.append(_def_index(data))
	positions.append(pos)
	hp.append(data.max_hp)
	uids.append(_next_uid)
	_next_uid += 1
	_hash_stale = true
	_alive_by_id[data.id] = count_of(data.id) + 1
	return count() - 1


## Removes a row by moving the last row into its place.
func remove(index: int) -> void:
	var id: StringName = data_at(index).id
	_alive_by_id[id] = count_of(id) - 1
	var last: int = count() - 1
	type_index[index] = type_index[last]
	positions[index] = positions[last]
	hp[index] = hp[last]
	uids[index] = uids[last]
	type_index.resize(last)
	positions.resize(last)
	hp.resize(last)
	uids.resize(last)
	_hash_stale = true


func clear() -> void:
	type_index.clear()
	positions.clear()
	hp.clear()
	uids.clear()
	death_positions.clear()
	death_xp.clear()
	death_uids.clear()
	death_types.clear()
	_alive_by_id.clear()
	_hash.clear(0)
	_hash_stale = false


## Move step: each enemy runs its behavior toward target (the player) or toward the nearest of
## decoys (the player's allies) if one is nearer, then overlapping enemies push apart.
func step(delta: float, target: Vector2, decoys: PackedVector2Array = []) -> void:
	for i: int in count():
		var goal: Vector2 = target
		var best_sq: float = positions[i].distance_squared_to(target)
		for decoy: Vector2 in decoys:
			var dist_sq: float = positions[i].distance_squared_to(decoy)
			if dist_sq < best_sq:
				goal = decoy
				best_sq = dist_sq
		positions[i] = EnemyBehaviors.move(data_at(i), positions[i], goal, delta)
	_rebuild_hash()
	_separate(delta)
	_rebuild_hash()


func is_alive(index: int) -> bool:
	return hp[index] > 0.0


## Lowers an enemy's HP. It stays in the arrays until remove_dead().
func damage(index: int, amount: float) -> void:
	hp[index] -= amount


## Resolve step: removes every enemy at 0 HP and records where each died in death_positions,
## death_xp, death_uids and death_types. Returns how many died.
func remove_dead() -> int:
	death_positions.clear()
	death_xp.clear()
	death_uids.clear()
	death_types.clear()
	# Highest index first: the row moved into each gap is then always a living one.
	for i: int in range(count() - 1, -1, -1):
		if not is_alive(i):
			death_positions.append(positions[i])
			death_xp.append(data_at(i).xp_value)
			death_uids.append(uids[i])
			death_types.append(data_at(i))
			remove(i)
	return death_positions.size()


## Rows that may overlap a circle of the given radius at pos (hash cells, no distance check).
func candidates(pos: Vector2, radius: float) -> PackedInt32Array:
	_ensure_hash()
	return _hash.query(pos, radius + _max_radius)


## Row of the living enemy nearest to pos within max_dist, or -1 if there is none.
func nearest(pos: Vector2, max_dist: float) -> int:
	var best: int = -1
	var best_sq: float = max_dist * max_dist
	for i: int in count():
		var dist_sq: float = positions[i].distance_squared_to(pos)
		if is_alive(i) and dist_sq <= best_sq:
			best = i
			best_sq = dist_sq
	return best


## Collide step: total contact_damage of every living enemy overlapping the circle at pos.
func touching_damage(pos: Vector2, radius: float) -> float:
	var total: float = 0.0
	for i: int in candidates(pos, radius):
		if not is_alive(i):
			continue
		var data: EnemyData = data_at(i)
		var reach: float = radius + data.radius
		if positions[i].distance_squared_to(pos) < reach * reach:
			total += data.contact_damage
	return total


func _ensure_hash() -> void:
	if _hash_stale:
		_rebuild_hash()


func _rebuild_hash() -> void:
	_hash_stale = false
	var n: int = count()
	_hash.clear(n)
	for i: int in n:
		_hash.insert(i, positions[i])


## Pushes overlapping enemies apart. Expects the hash to hold the current positions.
func _separate(delta: float) -> void:
	var n: int = count()
	var strength: float = minf(1.0, SEPARATION_RATE * delta) * 0.5  # each side takes half
	var push: PackedVector2Array = []
	push.resize(n)
	for i: int in n:
		var radius_i: float = data_at(i).radius
		for j: int in _hash.query(positions[i], radius_i + _max_radius):
			if j <= i:
				continue
			var offset: Vector2 = positions[i] - positions[j]
			var min_dist: float = radius_i + data_at(j).radius
			var dist: float = offset.length()
			if dist >= min_dist:
				continue
			var dir: Vector2 = offset / dist if dist > COINCIDENT_EPSILON \
				else Vector2.RIGHT.rotated(i * COINCIDENT_ANGLE_STEP)
			var shove: Vector2 = dir * (min_dist - dist) * strength
			push[i] += shove
			push[j] -= shove
	for i: int in n:
		positions[i] += push[i]


func _def_index(data: EnemyData) -> int:
	if _def_lookup.has(data.id):
		return _def_lookup[data.id]
	defs.append(data)
	_def_lookup[data.id] = defs.size() - 1
	_max_radius = maxf(_max_radius, data.radius)
	return defs.size() - 1


func _draw() -> void:
	for i: int in count():
		var data: EnemyData = data_at(i)
		draw_circle(positions[i], data.radius, data.color)
