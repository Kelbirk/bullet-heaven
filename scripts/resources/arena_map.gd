class_name ArenaMap
extends Resource
## A gate's ground (docs/design.md, "Gate maps"): a patch of layered BlobTiles terrain and
## scattered pictures generated from a seed. The patch wraps at its edges (a cell on the east
## edge neighbours the west edge), so repeating it covers the unbounded arena without seams, like
## a survivor-like's endless field. ArenaMapBaker builds the ground into one picture once;
## ArenaGrid repeats it, and the scattered pictures, around the camera.

## The terrains, bottom first; each lies inside the one before it.
@export var layers: Array[MapLayer] = []
## Groups of scattered pictures (the bandit camp's camps).
@export var clusters: Array[MapCluster] = []
## The patch's size in tiles before it repeats.
@export var columns: int = 32
@export var rows: int = 32
## World pixels per sheet pixel (whole, so the pixel art stays crisp).
@export var tile_scale: int = 2
## Seeds the random layout; the same seed always makes the same ground.
@export var layout_seed: int = 1


## Sheet pixels per tile (every layer's sheet shares it).
func tile_size() -> int:
	return layers[0].tiles.tile_size


## World pixels per tile.
func tile_world_size() -> int:
	return tile_size() * tile_scale


## The world size of the patch, the distance at which the ground repeats.
func period() -> Vector2:
	return Vector2(columns, rows) * tile_world_size()


## What is wrong with the map, if anything (validate_data and the map tests read this).
func problems() -> PackedStringArray:
	var found: PackedStringArray = []
	if layers.is_empty():
		found.append("needs at least one layer")
	for i: int in layers.size():
		var layer: MapLayer = layers[i]
		if layer == null or layer.tiles == null:
			found.append("layer %d needs tiles" % i)
			continue
		for problem: String in layer.tiles.problems():
			found.append("layer %d: %s" % [i, problem])
		if layer.tiles.tile_size != layers[0].tiles.tile_size:
			found.append("layer %d: tile_size differs from layer 0's" % i)
		if layer.smoothing_passes < 0:
			found.append("layer %d: smoothing_passes must be 0 or more" % i)
	for i: int in clusters.size():
		var cluster: MapCluster = clusters[i]
		if cluster == null or cluster.pieces.is_empty() or cluster.pieces.has(null):
			found.append("cluster %d needs pieces" % i)
			continue
		if cluster.count < 0 or cluster.spacing < 0.0 or cluster.radius < 0.0:
			found.append("cluster %d: count, spacing and radius must be 0 or more" % i)
		for j: int in cluster.pieces.size():
			for problem: String in _piece_problems(cluster.pieces[j]):
				found.append("cluster %d piece %d: %s" % [i, j, problem])
	if columns < ArenaMapBaker.MIN_SIZE or rows < ArenaMapBaker.MIN_SIZE:
		found.append("columns and rows must be at least %d" % ArenaMapBaker.MIN_SIZE)
	if tile_scale < 1:
		found.append("tile_scale must be at least 1")
	return found


func _piece_problems(piece: MapScatter) -> PackedStringArray:
	var found: PackedStringArray = []
	if piece.textures.is_empty() or piece.textures.has(null):
		found.append("needs textures")
	if piece.count_min < 0 or piece.count_max < piece.count_min:
		found.append("needs 0 <= count_min <= count_max")
	if piece.scale < 1 or piece.spacing < 0.0:
		found.append("scale must be at least 1 and spacing 0 or more")
	for ground: int in piece.grounds:
		if ground < 0 or ground > layers.size():
			found.append("ground %d is not 0 to %d" % [ground, layers.size()])
	return found
