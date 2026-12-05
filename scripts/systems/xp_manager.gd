class_name XpManager
extends Node2D
## Every XP gem as a row in parallel arrays, drawn in one _draw() (docs/design.md, "Core
## architecture"). Rows are removed by moving the last row into the gap.
## Collect step (docs/design.md, "Game loop", step 7): a gem that comes within the pickup radius
## is magnetized and flies to the player from then on, even if the player moves away.

## Hard cap on gems; past it, a new drop's value goes to the nearest existing gem.
const MAX_GEMS: int = 400
## Pixels per second a magnetized gem flies; faster than the player, so it always catches up.
const PULL_SPEED: float = 400.0
## A magnetized gem this close to the player's center is collected.
const COLLECT_DISTANCE: float = 14.0
## Half the diagonal of the gem's diamond, in pixels.
const GEM_SIZE: float = 5.0
const GEM_COLOR: Color = Color(0.35, 0.95, 0.6)

var positions: PackedVector2Array = []
## XP each gem is worth.
var values: PackedInt32Array = []
## 1 once the gem has come within the pickup radius, else 0.
var magnetized: PackedByteArray = []


func count() -> int:
	return positions.size()


## Total XP held by every gem on the ground.
func total_value() -> int:
	var total: int = 0
	for v: int in values:
		total += v
	return total


## Drops a gem worth value at pos. At the cap, value is added to the gem nearest pos instead.
func drop(pos: Vector2, value: int) -> void:
	if value <= 0:
		return
	if count() >= MAX_GEMS:
		values[_nearest(pos)] += value
		return
	positions.append(pos)
	values.append(value)
	magnetized.append(0)


## Removes a row by moving the last row into its place.
func remove(index: int) -> void:
	var last: int = count() - 1
	positions[index] = positions[last]
	values[index] = values[last]
	magnetized[index] = magnetized[last]
	positions.resize(last)
	values.resize(last)
	magnetized.resize(last)


func clear() -> void:
	positions.clear()
	values.clear()
	magnetized.clear()


## Collect step: magnetizes gems within pickup_radius of target, moves magnetized gems toward
## it, and removes the ones that reach it. Returns the XP they were worth.
func collect(delta: float, target: Vector2, pickup_radius: float) -> int:
	var picked: int = 0
	var radius_sq: float = pickup_radius * pickup_radius
	for i: int in range(count() - 1, -1, -1):
		if magnetized[i] == 0:
			if positions[i].distance_squared_to(target) > radius_sq:
				continue
			magnetized[i] = 1
		positions[i] = positions[i].move_toward(target, PULL_SPEED * delta)
		if positions[i].distance_squared_to(target) <= COLLECT_DISTANCE * COLLECT_DISTANCE:
			picked += values[i]
			remove(i)
	return picked


func _nearest(pos: Vector2) -> int:
	var best: int = 0
	var best_sq: float = INF
	for i: int in count():
		var dist_sq: float = positions[i].distance_squared_to(pos)
		if dist_sq < best_sq:
			best = i
			best_sq = dist_sq
	return best


func _draw() -> void:
	for i: int in count():
		var p: Vector2 = positions[i]
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0.0, -GEM_SIZE), p + Vector2(GEM_SIZE, 0.0),
			p + Vector2(0.0, GEM_SIZE), p + Vector2(-GEM_SIZE, 0.0),
		]), GEM_COLOR)
