class_name XpManager
extends Node2D
## Every XP gem as a row in parallel arrays, drawn in one _draw() (docs/design.md, "Core
## architecture"). Rows are removed by moving the last row into the gap.
## Collect step (docs/design.md, "Game loop", step 7): a gem that comes within the pickup radius
## is magnetized and flies to the player from then on, even if the player moves away.
## A gem's look shows its worth: bigger and a different color at each value tier.

## Hard cap on gems; past it, a new drop's value goes to the nearest existing gem.
const MAX_GEMS: int = 400
## Pixels per second a magnetized gem flies; faster than the player, so it always catches up.
const PULL_SPEED: float = 400.0
## A magnetized gem this close to the player's center is collected.
const COLLECT_DISTANCE: float = 14.0
## Gem tiers, lowest first: a gem worth at least TIER_MIN_VALUES[k] is drawn with half-diagonal
## TIER_SIZES[k] px in TIER_COLORS[k] (green, cyan, blue, gold).
const TIER_MIN_VALUES: PackedInt32Array = [1, 3, 8, 25]
const TIER_SIZES: PackedFloat32Array = [5.0, 6.5, 8.0, 10.0]
const TIER_COLORS: PackedColorArray = [
	Color(0.35, 0.95, 0.6), Color(0.3, 0.85, 0.95), Color(0.35, 0.5, 1.0), Color(1.0, 0.8, 0.25),
]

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


## Index into the TIER_ arrays for a gem worth value.
static func tier(value: int) -> int:
	var found: int = 0
	for k: int in TIER_MIN_VALUES.size():
		if value >= TIER_MIN_VALUES[k]:
			found = k
	return found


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
		var k: int = tier(values[i])
		var size: float = TIER_SIZES[k]
		draw_colored_polygon(PackedVector2Array([
			p + Vector2(0.0, -size), p + Vector2(size, 0.0),
			p + Vector2(0.0, size), p + Vector2(-size, 0.0),
		]), TIER_COLORS[k])
