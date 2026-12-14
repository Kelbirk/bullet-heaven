class_name EnemyManager
extends Node2D
## Every living enemy as a row in parallel arrays, drawn in one _draw() (docs/design.md,
## "Core architecture"). Rows are removed by moving the last row into the gap, so row
## indexes are only stable until the next removal; uids are stable for an enemy's whole life.
## The spatial hash is rebuilt at the end of step(); spawn() and remove() mark it stale, and
## the next query rebuilds it, so a query never sees moved or missing rows.
## Projectile hits lower hp during the Collide step, but dead rows stay (and are skipped by
## queries) until remove_dead() in the Resolve step.
## Behaviors (enemy_behaviors.gd) keep their attack state in rows here; a TANK is never pushed
## by separation, and an enemy winding up an attack flashes and shows its aim line.
## Types with sprite_frames draw that walk loop facing their goal, each enemy at its own point in
## the loop so crowds do not march in step, sorted top to bottom so lower sprites overlap; a type
## with an attack animation shows it during a wind-up and the attack after it. A type that is
## unseen_from_behind fades out over its fade_time while it is behind the viewer (the hero), and
## back in once it is ahead again.

## Fraction of an overlap resolved per second; light, so crowds stay soft-edged.
const SEPARATION_RATE: float = 30.0
## Below this distance two enemies count as coincident and get a fixed push direction.
const COINCIDENT_EPSILON: float = 0.001
## Golden angle in radians: spreads the push directions of coincident pairs.
const COINCIDENT_ANGLE_STEP: float = 2.39996
## Wind-up look: the body blinks to this color every FLASH_PERIOD seconds, and a line of
## LINE_WIDTH in LINE_COLOR shows where the dash or shot will go.
const FLASH_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
const FLASH_PERIOD: float = 0.1
const LINE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.35)
const LINE_WIDTH: float = 2.0
## A sprite winding up blinks to this brightness instead of FLASH_COLOR.
const SPRITE_FLASH_MODULATE: Color = Color(2.5, 2.5, 2.5, 1.0)
## Seconds between the loop starts of successive uids.
const ANIM_PHASE_STEP: float = 0.618034
## A goal closer than this horizontally keeps the facing, so enemies straight above do not flicker.
const FACING_DEADZONE: float = 2.0

## Enemy types seen so far; type_index points into this.
var defs: Array[EnemyData] = []
var type_index: PackedInt32Array = []
var positions: PackedVector2Array = []
var hp: PackedFloat32Array = []
## Stable id per enemy, never reused within a run.
var uids: PackedInt32Array = []
## Attack state per row (EnemyBehaviors.State), seconds left in a wind-up or dash, seconds until
## the next attack may start, and the direction locked when the wind-up began.
var state: PackedByteArray = []
var state_left: PackedFloat32Array = []
var attack_wait: PackedFloat32Array = []
var aim: PackedVector2Array = []
## 1 when the row's sprite is mirrored to face left.
var facing_left: PackedByteArray = []
## Opacity per row, 0 to 1: below 1 only for an unseen_from_behind type fading (see is_hidden()).
var visibility: PackedFloat32Array = []
## The hero's x and facing, set by game.gd before each step (see is_hidden()).
var viewer_x: float = 0.0
var viewer_faces_left: bool = false
## Seconds of walk animation so far; step() moves it on.
var anim_time: float = 0.0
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
	state.append(EnemyBehaviors.State.WALK)
	state_left.append(0.0)
	attack_wait.append(data.attack_cooldown)
	aim.append(Vector2.RIGHT)
	facing_left.append(0)
	visibility.append(1.0)
	if is_hidden(count() - 1):
		visibility[count() - 1] = 0.0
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
	state[index] = state[last]
	state_left[index] = state_left[last]
	attack_wait[index] = attack_wait[last]
	aim[index] = aim[last]
	facing_left[index] = facing_left[last]
	visibility[index] = visibility[last]
	type_index.resize(last)
	positions.resize(last)
	hp.resize(last)
	uids.resize(last)
	state.resize(last)
	state_left.resize(last)
	attack_wait.resize(last)
	aim.resize(last)
	facing_left.resize(last)
	visibility.resize(last)
	_hash_stale = true


func clear() -> void:
	type_index.clear()
	positions.clear()
	hp.clear()
	uids.clear()
	state.clear()
	state_left.clear()
	attack_wait.clear()
	aim.clear()
	facing_left.clear()
	visibility.clear()
	death_positions.clear()
	death_xp.clear()
	death_uids.clear()
	death_types.clear()
	_alive_by_id.clear()
	_hash.clear(0)
	_hash_stale = false


## Move step: each enemy runs its behavior toward target (the player) or toward the nearest of
## decoys (the player's allies) if one is nearer, then overlapping enemies push apart. Hostile
## shots go into shots (none are fired when it is null).
func step(delta: float, target: Vector2, decoys: PackedVector2Array = [],
		shots: ProjectileManager = null) -> void:
	anim_time += delta
	for i: int in count():
		var goal: Vector2 = target
		var best_sq: float = positions[i].distance_squared_to(target)
		for decoy: Vector2 in decoys:
			var dist_sq: float = positions[i].distance_squared_to(decoy)
			if dist_sq < best_sq:
				goal = decoy
				best_sq = dist_sq
		EnemyBehaviors.update(self, i, goal, delta, shots)
		var dx: float = goal.x - positions[i].x
		if absf(dx) > FACING_DEADZONE:
			facing_left[i] = 1 if dx < 0.0 else 0
		_fade(i, delta)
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


## Pushes overlapping enemies apart: each side takes half, except that a TANK takes none from
## a non-tank, which takes it all. Expects the hash to hold the current positions.
func _separate(delta: float) -> void:
	var n: int = count()
	var strength: float = minf(1.0, SEPARATION_RATE * delta)
	var push: PackedVector2Array = []
	push.resize(n)
	for i: int in n:
		var radius_i: float = data_at(i).radius
		var tank_i: bool = _is_tank(i)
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
			var share_i: float = 0.5
			if tank_i != _is_tank(j):
				share_i = 0.0 if tank_i else 1.0
			var shove: Vector2 = dir * (min_dist - dist) * strength
			push[i] += shove * share_i
			push[j] -= shove * (1.0 - share_i)
	for i: int in n:
		positions[i] += push[i]


func _is_tank(index: int) -> bool:
	return data_at(index).behavior == EnemyData.Behavior.TANK


func _def_index(data: EnemyData) -> int:
	if _def_lookup.has(data.id):
		return _def_lookup[data.id]
	defs.append(data)
	_def_lookup[data.id] = defs.size() - 1
	_max_radius = maxf(_max_radius, data.radius)
	return defs.size() - 1


## The sprite frame row index shows now (its attack pose during a wind-up or attack, if its type
## has one), or null if its type has no sprite.
func frame_texture(index: int) -> Texture2D:
	return data_at(index).frame_texture(anim_time + uids[index] * ANIM_PHASE_STEP,
		state[index] != EnemyBehaviors.State.WALK)


## True if row index is unseen_from_behind and behind the viewer, so it fades out.
func is_hidden(index: int) -> bool:
	var ahead: float = (positions[index].x - viewer_x) * (-1.0 if viewer_faces_left else 1.0)
	return data_at(index).unseen_from_behind and ahead < 0.0



## Moves an unseen_from_behind row's visibility toward 0 while hidden, else toward 1, at a rate
## that crosses the whole range in its fade_time.
func _fade(index: int, delta: float) -> void:
	var data: EnemyData = data_at(index)
	if not data.unseen_from_behind:
		return
	var goal: float = 0.0 if is_hidden(index) else 1.0
	var rate: float = INF if data.fade_time <= 0.0 else delta / data.fade_time
	visibility[index] = move_toward(visibility[index], goal, rate)


func _draw() -> void:
	var order: Array[int] = []
	order.assign(range(count()))
	order.sort_custom(func(a: int, b: int) -> bool: return positions[a].y < positions[b].y)
	for i: int in order:
		var alpha: float = visibility[i]
		if alpha <= 0.0:
			continue
		var data: EnemyData = data_at(i)
		var flashing: bool = false
		if state[i] == EnemyBehaviors.State.WIND_UP:
			var end: Vector2 = positions[i] + aim[i] * EnemyBehaviors.telegraph_length(data)
			draw_line(positions[i], end, Color(LINE_COLOR, LINE_COLOR.a * alpha), LINE_WIDTH)
			flashing = posmod(floori(state_left[i] / FLASH_PERIOD), 2) == 0
		var texture: Texture2D = frame_texture(i)
		if texture == null:
			draw_circle(positions[i], data.radius,
				Color(FLASH_COLOR if flashing else data.color, alpha))
			continue
		draw_set_transform(positions[i], 0.0,
			Vector2(-1.0 if facing_left[i] else 1.0, 1.0) * SpriteLoop.ART_SCALE)
		draw_texture(texture, -texture.get_size() * 0.5,
			Color(SPRITE_FLASH_MODULATE if flashing else Color.WHITE, alpha))
	draw_set_transform(Vector2.ZERO)
