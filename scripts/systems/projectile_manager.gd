class_name ProjectileManager
extends Node2D
## Every projectile as a row in parallel arrays, drawn in one _draw() (docs/design.md, "Core
## architecture"). Rows are removed by moving the last row into the gap.
## Player shots hit enemies (collide()); hostile shots, fired by RANGED enemies, hit the player
## and the player's allies (collide_hostile()) and are drawn with a ring so they read as danger.
## A shot fired with a SpriteLook (the hero's wind slash, an archer's arrow) is drawn as that
## picture, pointed along its flight and animated from the moment it was fired, instead.

## Hard cap on live projectiles; shots past it are dropped.
const MAX_PROJECTILES: int = 512
## The ring around a hostile shot.
const HOSTILE_RING_COLOR: Color = Color(1.0, 1.0, 1.0, 0.9)
const HOSTILE_RING_WIDTH: float = 1.5
const RING_SEGMENTS: int = 12

var positions: PackedVector2Array = []
var velocities: PackedVector2Array = []
var damage: PackedFloat32Array = []
var radius: PackedFloat32Array = []
## Seconds left before the projectile disappears.
var life_left: PackedFloat32Array = []
## Seconds the projectile had to live when fired, so its look's animation can start at 0.
var life_total: PackedFloat32Array = []
## Further enemies it may still hit after the next one; below 0 it is spent.
var pierce_left: PackedInt32Array = []
var colors: PackedColorArray = []
## Enemy uids each projectile has hit, so a piercing shot hits each enemy once.
var hit_uids: Array[PackedInt32Array] = []
## 1 for an enemy's shot, 0 for the player's.
var hostile: PackedByteArray = []
## How each projectile is drawn, or null for a circle.
var looks: Array[SpriteLook] = []


func count() -> int:
	return positions.size()


## Adds one projectile, an enemy's if is_hostile, drawn as look if given. Returns false if the cap
## is reached.
func spawn(pos: Vector2, velocity: Vector2, amount: float, size: float, lifetime: float,
		pierce: int, color: Color, is_hostile: bool = false, look: SpriteLook = null) -> bool:
	if count() >= MAX_PROJECTILES:
		return false
	positions.append(pos)
	velocities.append(velocity)
	damage.append(amount)
	radius.append(size)
	life_left.append(lifetime)
	life_total.append(lifetime)
	pierce_left.append(pierce)
	colors.append(color)
	hit_uids.append(PackedInt32Array())
	hostile.append(1 if is_hostile else 0)
	looks.append(look)
	return true


## Removes a row by moving the last row into its place.
func remove(index: int) -> void:
	var last: int = count() - 1
	positions[index] = positions[last]
	velocities[index] = velocities[last]
	damage[index] = damage[last]
	radius[index] = radius[last]
	life_left[index] = life_left[last]
	life_total[index] = life_total[last]
	pierce_left[index] = pierce_left[last]
	colors[index] = colors[last]
	hit_uids[index] = hit_uids[last]
	hostile[index] = hostile[last]
	looks[index] = looks[last]
	positions.resize(last)
	velocities.resize(last)
	damage.resize(last)
	radius.resize(last)
	life_left.resize(last)
	life_total.resize(last)
	pierce_left.resize(last)
	colors.resize(last)
	hit_uids.resize(last)
	hostile.resize(last)
	looks.resize(last)


func clear() -> void:
	positions.clear()
	velocities.clear()
	damage.clear()
	radius.clear()
	life_left.clear()
	life_total.clear()
	pierce_left.clear()
	colors.clear()
	hit_uids.clear()
	hostile.clear()
	looks.clear()


## Move step: advances every projectile and drops the ones whose lifetime ran out.
func step(delta: float) -> void:
	for i: int in range(count() - 1, -1, -1):
		positions[i] += velocities[i] * delta
		life_left[i] -= delta
		if life_left[i] <= 0.0:
			remove(i)


## Collide step: each player projectile damages the living enemies it overlaps, once per
## enemy, until its pierce is used up. Enemies are not removed here (see
## EnemyManager.remove_dead()).
func collide(enemies: EnemyManager) -> void:
	for p: int in range(count() - 1, -1, -1):
		if hostile[p] == 0 and _hit_enemies(p, enemies):
			remove(p)


## Collide step for hostile shots: each one that overlaps the player's circle is spent and its
## damage counted; else one that overlaps a living ally hurts that ally and is spent. Returns
## the damage that reached the player (RunState.take_damage() decides whether it lands). While
## the player is dodging (dashing), shots pass over them and only allies can be hit.
func collide_hostile(player_pos: Vector2, player_radius: float, allies: AllyManager,
		dodging: bool = false) -> float:
	var total: float = 0.0
	for p: int in range(count() - 1, -1, -1):
		if hostile[p] == 0:
			continue
		var reach: float = radius[p] + player_radius
		if not dodging and positions[p].distance_squared_to(player_pos) < reach * reach:
			total += damage[p]
			remove(p)
			continue
		var ally: int = allies.touching(positions[p], radius[p])
		if ally >= 0:
			allies.hurt(ally, damage[p])
			remove(p)
	return total


## Hostile shots in flight.
func hostile_count() -> int:
	return hostile.count(1)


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
		var look: SpriteLook = looks[i]
		if look != null and look.draw(self, positions[i], velocities[i],
				life_total[i] - life_left[i]):
			continue
		draw_circle(positions[i], radius[i], colors[i])
		if hostile[i] == 1:
			draw_arc(positions[i], radius[i], 0.0, TAU, RING_SEGMENTS, HOSTILE_RING_COLOR,
				HOSTILE_RING_WIDTH)
