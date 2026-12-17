class_name AllyManager
extends Node2D
## The player's raised dead (docs/design.md, M12b): fresh corpses and the allies raised from
## them, each a row in parallel arrays, drawn in one _draw() (docs/design.md, "Core
## architecture"). Rows are removed by moving the last row into the gap.
## An ally keeps its enemy type's HP, speed and size, tinted toward the skill's color, hits for
## the skill's damage, chases the nearest enemy (or follows the player when there is none) and
## fades after the skill's lifetime. Enemies hit allies on contact; a dead ally drops nothing.
## A type with raised_frames (the bandits' zombies) is drawn as that loop instead, like an enemy's
## walk: facing its goal, each ally at its own point in the loop, sorted top to bottom. If the
## loop's SpriteFrames also has the type's rise_animation, the ally first plays that once where its
## corpse lay, turning to face its goal but not moving or hitting (it can still be hurt), then
## walks from the loop's first frame.

## Seconds a corpse can still be raised, and the most kept (the oldest goes first).
const CORPSE_LIFETIME: float = 4.0
const MAX_CORPSES: int = 64
## Seconds between an ally's hits.
const ATTACK_INTERVAL: float = 0.5
## Seconds an ally cannot be hurt after contact damage, as for the player.
const INVULN_TIME: float = 0.5
## How far an ally's color moves from its enemy type's color toward the skill's.
const TINT_WEIGHT: float = 0.6
## An ally stops this fraction of the way into touching distance, so it stays in contact.
const HOLD_FRACTION: float = 0.9
## With no enemy alive, allies walk back to within this distance of the player.
const FOLLOW_DISTANCE: float = 60.0
## Allies fade out over their last seconds.
const FADE_TIME: float = 1.0
## Corpse look: a smaller, faint circle in the enemy's color.
const CORPSE_SCALE: float = 0.7
const CORPSE_ALPHA: float = 0.3
## Width of the ring drawn around each ally in the skill's color.
const RING_WIDTH: float = 2.0
const RING_SEGMENTS: int = 24

var types: Array[EnemyData] = []
var positions: PackedVector2Array = []
var hp: PackedFloat32Array = []
## Seconds before the ally fades away.
var life_left: PackedFloat32Array = []
## Damage per hit, the skill's damage when the ally rose.
var damage: PackedFloat32Array = []
## Seconds until the ally can hit again, and until it can be hurt again.
var attack_wait: PackedFloat32Array = []
var invuln_left: PackedFloat32Array = []
var colors: PackedColorArray = []
var ring_colors: PackedColorArray = []
## 1 when the row's sprite is mirrored to face left.
var facing_left: PackedByteArray = []
## Seconds of the row's rise animation still to play; 0 once it walks.
var rise_left: PackedFloat32Array = []
## Seconds the row's raised loop is offset by, so allies do not shamble in step.
var anim_phase: PackedFloat32Array = []
## Seconds of raised animation so far; step() moves it on.
var anim_time: float = 0.0
## Allies raised so far, which spaces out their anim_phase.
var _raised: int = 0

var corpse_types: Array[EnemyData] = []
var corpse_positions: PackedVector2Array = []
## Seconds before the corpse can no longer be raised.
var corpse_left: PackedFloat32Array = []


func count() -> int:
	return positions.size()


func corpse_count() -> int:
	return corpse_positions.size()


func clear() -> void:
	types.clear()
	positions.clear()
	hp.clear()
	life_left.clear()
	damage.clear()
	attack_wait.clear()
	invuln_left.clear()
	colors.clear()
	ring_colors.clear()
	facing_left.clear()
	rise_left.clear()
	anim_phase.clear()
	corpse_types.clear()
	corpse_positions.clear()
	corpse_left.clear()


## Resolve step: a corpse for each enemy the last EnemyManager.remove_dead() removed, except
## the one with skip_uid (the gate boss never rises).
func add_corpses(enemies: EnemyManager, skip_uid: int) -> void:
	for i: int in enemies.death_uids.size():
		if enemies.death_uids[i] == skip_uid:
			continue
		if corpse_count() >= MAX_CORPSES:
			_remove_corpse(0)
		corpse_types.append(enemies.death_types[i])
		corpse_positions.append(enemies.death_positions[i])
		corpse_left.append(CORPSE_LIFETIME)


## Raises the newest corpse within data.area of origin as an ally with data's damage, lifetime
## and tint, unless data.count allies are already alive. Returns true if one rose.
func raise(data: WeaponData, origin: Vector2) -> bool:
	if count() >= data.count:
		return false
	var reach_sq: float = data.area * data.area
	for c: int in range(corpse_count() - 1, -1, -1):
		if corpse_positions[c].distance_squared_to(origin) > reach_sq:
			continue
		var type: EnemyData = corpse_types[c]
		types.append(type)
		positions.append(corpse_positions[c])
		hp.append(type.max_hp)
		life_left.append(data.lifetime)
		damage.append(data.damage)
		attack_wait.append(0.0)
		invuln_left.append(0.0)
		colors.append(type.color.lerp(data.color, TINT_WEIGHT))
		ring_colors.append(data.color)
		facing_left.append(0)
		var rise: float = type.rise_time()
		rise_left.append(rise)
		# A riser walks from the loop's first frame, where its rise ends; allies raised at
		# different times are out of step already.
		anim_phase.append(-(anim_time + rise) if rise > 0.0 else _raised * EnemyManager.ANIM_PHASE_STEP)
		_raised += 1
		_remove_corpse(c)
		return true
	return false


## Move step: allies walk toward the nearest living enemy, stopping in contact, or back toward
## the player when no enemy is alive; their timers and the corpses' run down.
func step(delta: float, player_pos: Vector2, enemies: EnemyManager) -> void:
	anim_time += delta
	for i: int in count():
		life_left[i] -= delta
		attack_wait[i] = maxf(0.0, attack_wait[i] - delta)
		invuln_left[i] = maxf(0.0, invuln_left[i] - delta)
		var rising: bool = rise_left[i] > 0.0
		rise_left[i] = maxf(0.0, rise_left[i] - delta)
		var speed: float = 0.0 if rising else types[i].speed * delta
		var target: int = enemies.nearest(positions[i], INF)
		if target < 0:
			var home: Vector2 = player_pos + (positions[i] - player_pos).limit_length(FOLLOW_DISTANCE)
			_face(i, home)
			positions[i] = positions[i].move_toward(home, speed)
			continue
		var goal: Vector2 = enemies.positions[target]
		_face(i, goal)
		if rising:
			continue
		var hold: float = (types[i].radius + enemies.data_at(target).radius) * HOLD_FRACTION
		var offset: Vector2 = positions[i] - goal
		if offset.length() > hold:
			positions[i] = positions[i].move_toward(goal + offset.normalized() * hold, speed)
	for c: int in range(corpse_count() - 1, -1, -1):
		corpse_left[c] -= delta
		if corpse_left[c] <= 0.0:
			_remove_corpse(c)


## Collide step: each ally that is ready, and done rising, hits the nearest living enemy it touches, then takes
## the contact damage of every living enemy touching it unless it was hurt too recently.
## Nothing is removed here (see remove_dead()).
func fight(enemies: EnemyManager) -> void:
	for i: int in count():
		var radius: float = types[i].radius
		if attack_wait[i] <= 0.0 and rise_left[i] <= 0.0:
			var target: int = _touching_enemy(i, enemies)
			if target >= 0:
				enemies.damage(target, damage[i])
				attack_wait[i] = ATTACK_INTERVAL
		hurt(i, enemies.touching_damage(positions[i], radius))


## Hurts ally i unless the amount is 0 or it was hurt too recently (contact or a hostile shot).
## It stays in the arrays until remove_dead().
func hurt(i: int, amount: float) -> void:
	if amount > 0.0 and invuln_left[i] <= 0.0:
		hp[i] -= amount
		invuln_left[i] = INVULN_TIME


## Row of the first living ally overlapping the circle at pos, or -1.
func touching(pos: Vector2, radius: float) -> int:
	for i: int in count():
		var reach: float = radius + types[i].radius
		if hp[i] > 0.0 and positions[i].distance_squared_to(pos) < reach * reach:
			return i
	return -1


## Resolve step: removes allies at 0 HP and allies whose lifetime ran out. Returns how many.
func remove_dead() -> int:
	var removed: int = 0
	for i: int in range(count() - 1, -1, -1):
		if hp[i] <= 0.0 or life_left[i] <= 0.0:
			remove(i)
			removed += 1
	return removed


## Removes an ally row by moving the last row into its place.
func remove(index: int) -> void:
	var last: int = count() - 1
	types[index] = types[last]
	positions[index] = positions[last]
	hp[index] = hp[last]
	life_left[index] = life_left[last]
	damage[index] = damage[last]
	attack_wait[index] = attack_wait[last]
	invuln_left[index] = invuln_left[last]
	colors[index] = colors[last]
	ring_colors[index] = ring_colors[last]
	facing_left[index] = facing_left[last]
	rise_left[index] = rise_left[last]
	anim_phase[index] = anim_phase[last]
	types.resize(last)
	positions.resize(last)
	hp.resize(last)
	life_left.resize(last)
	damage.resize(last)
	attack_wait.resize(last)
	invuln_left.resize(last)
	colors.resize(last)
	ring_colors.resize(last)
	facing_left.resize(last)
	rise_left.resize(last)
	anim_phase.resize(last)


## Ally i's current frame: its rise while rising, then its raised loop; null if its type has no
## raised loop (drawn as a circle).
func frame_texture(i: int) -> Texture2D:
	if rise_left[i] > 0.0:
		return types[i].rise_texture(types[i].rise_time() - rise_left[i])
	return types[i].raised_texture(anim_time + anim_phase[i])


## Turns ally i toward goal, keeping its facing while goal is nearly straight above or below.
func _face(i: int, goal: Vector2) -> void:
	var dx: float = goal.x - positions[i].x
	if absf(dx) > EnemyManager.FACING_DEADZONE:
		facing_left[i] = 1 if dx < 0.0 else 0


## Row of the nearest living enemy touching ally i, or -1.
func _touching_enemy(i: int, enemies: EnemyManager) -> int:
	var best: int = -1
	var best_sq: float = INF
	var radius: float = types[i].radius
	for e: int in enemies.candidates(positions[i], radius):
		if not enemies.is_alive(e):
			continue
		var reach: float = radius + enemies.data_at(e).radius
		var dist_sq: float = positions[i].distance_squared_to(enemies.positions[e])
		if dist_sq < reach * reach and dist_sq < best_sq:
			best = e
			best_sq = dist_sq
	return best


## Removes a corpse, keeping the rest in order (newest last), so raise() finds the newest.
func _remove_corpse(index: int) -> void:
	corpse_types.remove_at(index)
	corpse_positions.remove_at(index)
	corpse_left.remove_at(index)


func _draw() -> void:
	for c: int in corpse_count():
		var faint: Color = corpse_types[c].color
		faint.a *= CORPSE_ALPHA
		draw_circle(corpse_positions[c], corpse_types[c].radius * CORPSE_SCALE, faint)
	var order: Array[int] = []
	order.assign(range(count()))
	order.sort_custom(func(a: int, b: int) -> bool: return positions[a].y < positions[b].y)
	for i: int in order:
		var fade: float = clampf(life_left[i] / FADE_TIME, 0.0, 1.0)
		var texture: Texture2D = frame_texture(i)
		if texture != null:
			draw_set_transform(positions[i], 0.0,
				Vector2(-1.0 if facing_left[i] else 1.0, 1.0) * SpriteLoop.ART_SCALE)
			draw_texture(texture, -texture.get_size() * 0.5, Color(Color.WHITE, fade))
			draw_set_transform(Vector2.ZERO)
			continue
		var body: Color = colors[i]
		body.a *= fade
		var ring: Color = ring_colors[i]
		ring.a *= fade
		draw_circle(positions[i], types[i].radius, body)
		draw_arc(positions[i], types[i].radius, 0.0, TAU, RING_SEGMENTS, ring, RING_WIDTH)
