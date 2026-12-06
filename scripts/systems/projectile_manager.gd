class_name ProjectileManager
extends Node2D
## Every player projectile as a row in parallel arrays, drawn in one _draw() (docs/design.md,
## "Core architecture"). Rows are removed by moving the last row into the gap.
## Hostile shots (M13) will go through here too, with a flag.

## Hard cap on live projectiles; shots past it are dropped.
const MAX_PROJECTILES: int = 512

var positions: PackedVector2Array = []
var velocities: PackedVector2Array = []
var damage: PackedFloat32Array = []
var radius: PackedFloat32Array = []
## Seconds left before the projectile disappears.
var life_left: PackedFloat32Array = []
## Further enemies it may still hit after the next one; below 0 it is spent.
var pierce_left: PackedInt32Array = []
var colors: PackedColorArray = []
## Enemy uids each projectile has hit, so a piercing shot hits each enemy once.
var hit_uids: Array[PackedInt32Array] = []


func count() -> int:
	return positions.size()


## Adds one projectile. Returns false if the cap is reached.
func spawn(pos: Vector2, velocity: Vector2, amount: float, size: float, lifetime: float,
		pierce: int, color: Color) -> bool:
	if count() >= MAX_PROJECTILES:
		return false
	positions.append(pos)
	velocities.append(velocity)
	damage.append(amount)
	radius.append(size)
	life_left.append(lifetime)
	pierce_left.append(pierce)
	colors.append(color)
	hit_uids.append(PackedInt32Array())
	return true


## Removes a row by moving the last row into its place.
func remove(index: int) -> void:
	var last: int = count() - 1
	positions[index] = positions[last]
	velocities[index] = velocities[last]
	damage[index] = damage[last]
	radius[index] = radius[last]
	life_left[index] = life_left[last]
	pierce_left[index] = pierce_left[last]
	colors[index] = colors[last]
	hit_uids[index] = hit_uids[last]
	positions.resize(last)
	velocities.resize(last)
	damage.resize(last)
	radius.resize(last)
	life_left.resize(last)
	pierce_left.resize(last)
	colors.resize(last)
	hit_uids.resize(last)


func clear() -> void:
	positions.clear()
	velocities.clear()
	damage.clear()
	radius.clear()
	life_left.clear()
	pierce_left.clear()
	colors.clear()
	hit_uids.clear()


## Move step: advances every projectile and drops the ones whose lifetime ran out.
func step(delta: float) -> void:
	for i: int in range(count() - 1, -1, -1):
		positions[i] += velocities[i] * delta
		life_left[i] -= delta
		if life_left[i] <= 0.0:
			remove(i)


## Collide step: each projectile damages the living enemies it overlaps, once per enemy,
## until its pierce is used up. Enemies are not removed here (see EnemyManager.remove_dead()).
func collide(enemies: EnemyManager) -> void:
	for p: int in range(count() - 1, -1, -1):
		if _hit_enemies(p, enemies):
			remove(p)


## Returns true when projectile p is spent.
func _hit_enemies(p: int, enemies: EnemyManager) -> bool:
	for i: int in enemies.candidates(positions[p], radius[p]):
		if not enemies.is_alive(i) or hit_uids[p].has(enemies.uids[i]):
			continue
		var reach: float = radius[p] + enemies.data_at(i).radius
		if positions[p].distance_squared_to(enemies.positions[i]) >= reach * reach:
			continue
		enemies.damage(i, damage[p])
		hit_uids[p].append(enemies.uids[i])
		pierce_left[p] -= 1
		if pierce_left[p] < 0:
			return true
	return false


func _draw() -> void:
	for i: int in count():
		draw_circle(positions[i], radius[i], colors[i])
