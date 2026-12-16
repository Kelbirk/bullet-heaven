class_name ArenaMapBaker
extends RefCounted
## Generates an ArenaMap's terrain cells and bakes them into one picture (docs/design.md, "Gate
## maps"). Each layer's cells start as terrain at random (its terrain_fill), then its
## smoothing_passes rounds of a majority rule grow them into patches; every count wraps at the
## edges, so the picture tiles seamlessly. A later layer only takes cells whose own tile and all
## eight neighbours hold the layer before it, so its edges always meet that terrain (moss never
## touches dirt). A cell shows its top layer's tile for its neighbour mask in that layer (a random
## variant where there are several, or quarters of other tiles where there is none); a cell with
## no layer shows the first layer's base. The picture is at the sheets' own pixel size: ArenaGrid
## enlarges it by tile_scale when drawing.

## The smallest patch whose wrapped neighbours are all different cells.
const MIN_SIZE: int = 3
## A cell with more terrain neighbours than this becomes terrain, with fewer becomes base, and
## with exactly this many stays as it is.
const MAJORITY: int = 4
const TERRAIN: int = 1
const BASE: int = 0
## Neighbour offsets in the order of BlobTiles' bits (N, NE, E, SE, S, SW, W, NW).
const NEIGHBOURS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
]


## Each layer's cells, row by row: TERRAIN or BASE. The same map always gives the same cells.
static func layer_cells(map: ArenaMap) -> Array[PackedByteArray]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = map.layout_seed
	var result: Array[PackedByteArray] = []
	var open: PackedByteArray = []
	open.resize(map.columns * map.rows)
	open.fill(TERRAIN)
	for layer: MapLayer in map.layers:
		var grid: PackedByteArray = []
		grid.resize(open.size())
		for i: int in grid.size():
			grid[i] = TERRAIN if open[i] == TERRAIN and rng.randf() < layer.terrain_fill else BASE
		for pass_index: int in layer.smoothing_passes:
			grid = _smoothed(grid, map.columns, map.rows, open)
		result.append(grid)
		open = _inset(grid, map.columns, map.rows)
	return result


## Each cell's ground: 0 for the bare base, else 1 + the index of the top layer holding it.
static func grounds(map: ArenaMap, layers: Array[PackedByteArray]) -> PackedByteArray:
	var result: PackedByteArray = []
	result.resize(map.columns * map.rows)
	for layer: int in layers.size():
		for i: int in result.size():
			if layers[layer][i] == TERRAIN:
				result[i] = layer + 1
	return result


## The cell at (column, row), wrapping at the edges.
static func cell(grid: PackedByteArray, columns: int, rows: int, column: int, row: int) -> int:
	return grid[posmod(row, rows) * columns + posmod(column, columns)]


## The canonical neighbour mask (BlobTiles bits) of the cell at (column, row), wrapping.
static func mask_at(grid: PackedByteArray, columns: int, rows: int, column: int, row: int) -> int:
	var mask: int = 0
	for i: int in NEIGHBOURS.size():
		var at: Vector2i = Vector2i(column, row) + NEIGHBOURS[i]
		if cell(grid, columns, rows, at.x, at.y) == TERRAIN:
			mask |= 1 << i
	return BlobTiles.canonical(mask)


## The ground as a picture at the sheets' pixel size, a whole patch that repeats seamlessly.
static func bake(map: ArenaMap, layers: Array[PackedByteArray]) -> ImageTexture:
	var sheets: Array[Image] = []
	for layer: MapLayer in map.layers:
		sheets.append(_sheet_image(layer.tiles))
	var ts: int = map.tile_size()
	var image: Image = Image.create_empty(map.columns * ts, map.rows * ts, false, Image.FORMAT_RGBA8)
	var ground: PackedByteArray = grounds(map, layers)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = map.layout_seed
	var base_slots: PackedInt32Array = map.layers[0].tiles.slots_for(BlobTiles.BASE_SLOT)
	for row: int in map.rows:
		for column: int in map.columns:
			var at: Vector2i = Vector2i(column, row) * ts
			var top: int = ground[row * map.columns + column] - 1
			if top < 0:
				_blit_slot(map.layers[0].tiles, sheets[0], image, _pick(base_slots, rng), at)
				continue
			var kit: BlobTiles = map.layers[top].tiles
			var mask: int = mask_at(layers[top], map.columns, map.rows, column, row)
			var slots: PackedInt32Array = kit.slots_for(mask)
			if slots.is_empty():
				_blit_quarters(kit, sheets[top], image, mask, at)
			else:
				_blit_slot(kit, sheets[top], image, _pick(slots, rng), at)
	return ImageTexture.create_from_image(image)


## One round of the majority rule over every open cell, wrapping; closed cells stay base.
static func _smoothed(grid: PackedByteArray, columns: int, rows: int, open: PackedByteArray) -> PackedByteArray:
	var next: PackedByteArray = grid.duplicate()
	for row: int in rows:
		for column: int in columns:
			var i: int = row * columns + column
			var count: int = 0
			for offset: Vector2i in NEIGHBOURS:
				count += cell(grid, columns, rows, column + offset.x, row + offset.y)
			if open[i] == BASE or count < MAJORITY:
				next[i] = BASE
			elif count > MAJORITY:
				next[i] = TERRAIN
	return next


## The terrain cells whose eight neighbours are terrain too: where the next layer may lie.
static func _inset(grid: PackedByteArray, columns: int, rows: int) -> PackedByteArray:
	var result: PackedByteArray = grid.duplicate()
	for row: int in rows:
		for column: int in columns:
			if mask_at(grid, columns, rows, column, row) != BlobTiles.ALL_NEIGHBOURS:
				result[row * columns + column] = BASE
	return result


static func _sheet_image(kit: BlobTiles) -> Image:
	var sheet: Image = kit.texture.get_image().duplicate() as Image  # may be the texture's own copy
	if sheet.is_compressed():
		sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	return sheet


static func _pick(slots: PackedInt32Array, rng: RandomNumberGenerator) -> int:
	return slots[0] if slots.size() == 1 else slots[rng.randi_range(0, slots.size() - 1)]


static func _blit_slot(kit: BlobTiles, sheet: Image, image: Image, slot: int, at: Vector2i) -> void:
	image.blit_rect(sheet, kit.slot_rect(slot), at)


## A shape the sheet lacks, built a quarter at a time from tiles whose quarter matches.
static func _blit_quarters(kit: BlobTiles, sheet: Image, image: Image, mask: int, at: Vector2i) -> void:
	var half: Vector2i = Vector2i.ONE * kit.tile_size / 2
	for quarter: int in BlobTiles.QUARTER_BITS.size():
		var offset: Vector2i = BlobTiles.QUARTER_CORNERS[quarter] * half
		var from: Rect2i = kit.slot_rect(kit.quarter_slot(mask, quarter))
		image.blit_rect(sheet, Rect2i(from.position + offset, half), at + offset)
