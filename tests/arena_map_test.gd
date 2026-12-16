extends SceneTree
## Gate maps (docs/design.md, "Gate maps"): blob tile masks, the seeded wrapping layers, the
## baked picture, the scattered pictures, and a run drawing its gate's map in place of the grid.
## Run: godot --headless --path . --script tests/arena_map_test.gd

const MAP_PATH: String = "res://data/maps/bandit_camp.tres"
const MAP_GATE_ID: StringName = &"bandit_camp_e"
const PLAIN_GATE_PATH: String = "res://tests/data/test_gate.tres"
const CANONICAL_MASK_COUNT: int = 47
const RUN_FRAMES: int = 30


func _initialize() -> void:
	var t := TestUtils.new("arena_map")
	var map: ArenaMap = load(MAP_PATH) as ArenaMap
	t.check(map != null, "the bandit camp map loads")
	if map != null:
		t.check(map.problems().is_empty(), "the bandit camp map has no problems: %s" % [map.problems()])
		_check_masks(t)
		_check_layout(t, map)
		_check_bake(t, map)
		_check_scatter(t, map)
	await _check_run(t)
	t.finish(self)


func _check_masks(t: TestUtils) -> void:
	t.check(BlobTiles.all_masks().size() == CANONICAL_MASK_COUNT, "there are 47 canonical masks")
	t.check(BlobTiles.canonical(BlobTiles.NE) == 0, "a corner alone does not count")
	t.check(BlobTiles.canonical(BlobTiles.N | BlobTiles.E | BlobTiles.NE) == 7, "a corner with both sides counts")
	# A 3x3 patch with terrain only at the middle row's west and east edges, which touch by wrapping.
	var grid: PackedByteArray = [0, 0, 0, 1, 0, 1, 0, 0, 0]
	t.check(ArenaMapBaker.mask_at(grid, 3, 3, 2, 1) == BlobTiles.E, "an east-edge cell sees the west edge east of it")
	t.check(ArenaMapBaker.mask_at(grid, 3, 3, 0, 1) == BlobTiles.W, "a west-edge cell sees the east edge west of it")
	t.check(ArenaMapBaker.mask_at(grid, 3, 3, 1, 0) == 0, "terrain only on the diagonals does not count")


func _check_layout(t: TestUtils, map: ArenaMap) -> void:
	var layers: Array[PackedByteArray] = ArenaMapBaker.layer_cells(map)
	t.check(layers.size() == map.layers.size(), "cells for every layer")
	t.check(layers[0].size() == map.columns * map.rows, "a cell per tile")
	t.check(layers == ArenaMapBaker.layer_cells(map), "the same seed makes the same ground")
	var other: ArenaMap = map.duplicate() as ArenaMap
	other.layout_seed = map.layout_seed + 1
	t.check(layers != ArenaMapBaker.layer_cells(other), "another seed makes other ground")
	var ground: PackedByteArray = ArenaMapBaker.grounds(map, layers)
	for level: int in map.layers.size() + 1:
		t.check(ground.count(level) > 0, "some cells have ground %d" % level)
	var outside: int = 0
	for top: int in range(1, layers.size()):
		for row: int in map.rows:
			for column: int in map.columns:
				if ArenaMapBaker.cell(layers[top], map.columns, map.rows, column, row) == ArenaMapBaker.TERRAIN \
						and ArenaMapBaker.mask_at(layers[top - 1], map.columns, map.rows, column, row) != BlobTiles.ALL_NEIGHBOURS:
					outside += 1
	t.check(outside == 0, "a later layer only lies where the one before surrounds it (%d cells do not)" % outside)


func _check_bake(t: TestUtils, map: ArenaMap) -> void:
	var layers: Array[PackedByteArray] = ArenaMapBaker.layer_cells(map)
	var ts: int = map.tile_size()
	var texture: ImageTexture = ArenaMapBaker.bake(map, layers)
	t.check(Vector2i(texture.get_size()) == Vector2i(map.columns, map.rows) * ts,
		"the picture is the whole patch at the sheets' pixel size")
	var image: Image = texture.get_image()
	var sheets: Array[Image] = []
	for layer: MapLayer in map.layers:
		var sheet: Image = layer.tiles.texture.get_image()
		sheet.convert(Image.FORMAT_RGBA8)
		sheets.append(sheet)
	var ground: PackedByteArray = ArenaMapBaker.grounds(map, layers)
	var checked: int = 0
	var matched: int = 0
	for row: int in map.rows:
		for column: int in map.columns:
			var top: int = maxi(ground[row * map.columns + column] - 1, 0)
			var kit: BlobTiles = map.layers[top].tiles
			var mask: int = BlobTiles.BASE_SLOT
			if ground[row * map.columns + column] > 0:
				mask = ArenaMapBaker.mask_at(layers[top], map.columns, map.rows, column, row)
			var slots: PackedInt32Array = kit.slots_for(mask)
			if slots.is_empty():
				continue  # built from quarters
			checked += 1
			var tile: Image = image.get_region(Rect2i(Vector2i(column, row) * ts, Vector2i.ONE * ts))
			for slot: int in slots:
				if tile.get_data() == sheets[top].get_region(kit.slot_rect(slot)).get_data():
					matched += 1
					break
	t.check(checked > 0 and matched == checked,
		"every cell shows its top layer's tile for its mask (%d of %d)" % [matched, checked])


func _check_scatter(t: TestUtils, map: ArenaMap) -> void:
	var ground: PackedByteArray = ArenaMapBaker.grounds(map, ArenaMapBaker.layer_cells(map))
	var placed: Array[ArenaScatter.Placement] = ArenaScatter.place(map, ground)
	var again: Array[ArenaScatter.Placement] = ArenaScatter.place(map, ground)
	var same: bool = again.size() == placed.size()
	for i: int in mini(again.size(), placed.size()):
		same = same and again[i].position == placed[i].position and again[i].texture == placed[i].texture
	t.check(same, "the same seed places the same pictures")
	var cluster: MapCluster = map.clusters[0]
	var period: Vector2 = map.period()
	var centers: Array[Vector2] = []
	var sorted: bool = true
	var on_ground: bool = true
	var spaced: bool = true
	var near: bool = true
	var centered: bool = true
	var tile: float = map.tile_world_size()
	for i: int in placed.size():
		var p: ArenaScatter.Placement = placed[i]
		var piece: MapScatter = _piece_of(cluster, p.texture)
		if not centers.has(p.cluster_center):
			centers.append(p.cluster_center)
		sorted = sorted and (i == 0 or placed[i - 1].position.y <= p.position.y)
		for corner: Vector2 in [p.position - p.size * 0.5, p.position + p.size * 0.5 - Vector2.ONE]:
			var at: Vector2i = Vector2i((corner / tile).floor())
			on_ground = on_ground and piece.grounds.has(ArenaMapBaker.cell(ground, map.columns, map.rows, at.x, at.y))
		near = near and ArenaScatter.wrapped_offset(p.position, p.cluster_center, period).length() <= cluster.radius + 1.0
		for j: int in i:
			var gap: float = ArenaScatter.wrapped_offset(p.position, placed[j].position, period).length()
			spaced = spaced and gap >= minf(piece.spacing, _piece_of(cluster, placed[j].texture).spacing)
	for center: Vector2 in centers:
		var has_fire: bool = false
		for p: ArenaScatter.Placement in placed:
			has_fire = has_fire or (p.position == center and cluster.pieces[0].textures.has(p.texture))
		centered = centered and has_fire
	var apart: bool = true
	for i: int in centers.size():
		for j: int in i:
			apart = apart and ArenaScatter.wrapped_offset(centers[i], centers[j], period).length() >= cluster.spacing
	t.check(centers.size() > cluster.count * 0.5, "most camps find a place (%d of %d)" % [centers.size(), cluster.count])
	t.check(placed.size() > centers.size() * 2, "camps hold several pictures (%d in %d camps)" % [placed.size(), centers.size()])
	t.check(centered, "every camp has its fire at its center")
	t.check(near, "every picture stands within its camp's radius")
	t.check(apart, "camps keep their spacing, leaving open ground between them")
	t.check(sorted, "pictures are drawn top to bottom")
	t.check(on_ground, "every picture stands on its grounds")
	t.check(spaced, "pictures keep their spacing, across the patch's edges too")


func _piece_of(cluster: MapCluster, texture: Texture2D) -> MapScatter:
	for piece: MapScatter in cluster.pieces:
		if piece.textures.has(texture):
			return piece
	return null


func _check_run(t: TestUtils) -> void:
	Meta.state.current_gate = MAP_GATE_ID
	var game: Game = t.load_game(self)
	if game == null:
		return
	await process_frame
	t.check(game.gate.map != null and game.grid.floor_texture != null, "the bandit camp run draws its map")
	t.check(game.grid.floor_scale == game.gate.map.tile_scale, "the map is drawn at its tile_scale")
	t.check(not game.grid.placements.is_empty(), "the run scatters the map's pictures")
	var baked: Texture2D = game.grid.floor_texture
	game.start_run()
	t.check(game.grid.floor_texture == baked, "a restart keeps the baked map")
	TestUtils.disarm(game)
	TestUtils.step_game(game, RUN_FRAMES)
	await process_frame  # draws the floor once
	game.use_gate(load(PLAIN_GATE_PATH) as GateData)
	t.check(game.grid.floor_texture == null and game.grid.placements.is_empty(), "a gate without a map draws the grid")
	game.queue_free()
