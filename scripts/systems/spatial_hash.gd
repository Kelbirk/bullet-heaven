class_name SpatialHash
extends RefCounted
## Uniform grid of entity indexes for neighbor queries (docs/design.md, "Game loop", step 5).
## Rebuilt every step: clear(count), then insert() each index. Each cell is a linked list
## through _next, so inserting never copies arrays.

## Default cell edge in pixels.
const DEFAULT_CELL_SIZE: float = 64.0
const NONE: int = -1

var cell_size: float
## First index in each occupied cell.
var _heads: Dictionary[Vector2i, int] = {}
## Next index in the same cell, or NONE.
var _next: PackedInt32Array = []


func _init(size: float = DEFAULT_CELL_SIZE) -> void:
	cell_size = size


## Empties the grid and makes room for indexes 0..capacity-1.
func clear(capacity: int) -> void:
	_heads.clear()
	_next.resize(capacity)


func insert(index: int, pos: Vector2) -> void:
	var key: Vector2i = cell_of(pos)
	_next[index] = _heads.get(key, NONE)
	_heads[key] = index


## Indexes in every cell touched by the square around pos. Callers do the exact distance check.
func query(pos: Vector2, radius: float) -> PackedInt32Array:
	var found: PackedInt32Array = []
	var low: Vector2i = cell_of(pos - Vector2(radius, radius))
	var high: Vector2i = cell_of(pos + Vector2(radius, radius))
	for cy: int in range(low.y, high.y + 1):
		for cx: int in range(low.x, high.x + 1):
			var index: int = _heads.get(Vector2i(cx, cy), NONE)
			while index != NONE:
				found.append(index)
				index = _next[index]
	return found


func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / cell_size), floori(pos.y / cell_size))
