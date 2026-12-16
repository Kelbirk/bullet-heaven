class_name ArenaScatter
extends RefCounted
## Places an ArenaMap's clusters of pictures (docs/design.md, "Gate maps"). Each MapCluster in
## order puts up to count clusters in the patch: a center at least its spacing from every other
## cluster's, where its first piece's first picture stands; then each piece's pictures at random
## spots within radius of that center. Every picture stands wholly on its piece's grounds and at
## least its spacing from every picture already placed. Distances are measured across the patch's
## wrapped edges, and the same map always gives the same places.

## Random spots tried per cluster center or picture before giving up on it (no room for it).
const TRIES: int = 40
## Offsets the scatter's seed from the ground's, so the two random streams differ.
const SEED_OFFSET: int = 7919


## One placed picture: its center in the patch (0 to period), its picture and world size, and the
## center of the cluster it belongs to.
class Placement:
	var position: Vector2
	var texture: Texture2D
	var size: Vector2
	var cluster_center: Vector2


## Every picture placed in map's patch, sorted top to bottom (the order to draw them).
static func place(map: ArenaMap, ground: PackedByteArray) -> Array[Placement]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = map.layout_seed + SEED_OFFSET
	var period: Vector2 = map.period()
	var placed: Array[Placement] = []
	var centers: PackedVector2Array = []
	for cluster: MapCluster in map.clusters:
		for n: int in cluster.count:
			_place_cluster(map, ground, cluster, rng, placed, centers)
	placed.sort_custom(func(a: Placement, b: Placement) -> bool: return a.position.y < b.position.y)
	return placed


## The wrapped offset from b to a, each axis within half a period.
static func wrapped_offset(a: Vector2, b: Vector2, period: Vector2) -> Vector2:
	var d: Vector2 = a - b
	return Vector2(wrapf(d.x, -period.x * 0.5, period.x * 0.5), wrapf(d.y, -period.y * 0.5, period.y * 0.5))


## One cluster: its center picture, then the rest around it. Skipped if no center fits.
static func _place_cluster(map: ArenaMap, ground: PackedByteArray, cluster: MapCluster,
		rng: RandomNumberGenerator, placed: Array[Placement], centers: PackedVector2Array) -> void:
	var period: Vector2 = map.period()
	var first: MapScatter = cluster.pieces[0]
	var texture: Texture2D = _variant(first, rng)
	var center: Vector2 = Vector2.INF
	for attempt: int in TRIES:
		var at: Vector2 = Vector2(rng.randf() * period.x, rng.randf() * period.y).round()
		if _far_from(centers, at, cluster.spacing, period) and _fits(map, ground, first, texture, at) \
				and _clear(placed, at, first.spacing, period):
			center = at
			break
	if center == Vector2.INF:
		return
	centers.append(center)
	placed.append(_placement(center, texture, first, center))
	for i: int in cluster.pieces.size():
		var piece: MapScatter = cluster.pieces[i]
		var count: int = rng.randi_range(piece.count_min, piece.count_max) - (1 if i == 0 else 0)
		for n: int in count:
			_place_near(map, ground, piece, center, cluster.radius, rng, placed)


## One picture of piece at a random spot within radius of center, if one fits.
static func _place_near(map: ArenaMap, ground: PackedByteArray, piece: MapScatter, center: Vector2,
		radius: float, rng: RandomNumberGenerator, placed: Array[Placement]) -> void:
	var period: Vector2 = map.period()
	var texture: Texture2D = _variant(piece, rng)
	for attempt: int in TRIES:
		var offset: Vector2 = Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf())
		var at: Vector2 = (center + offset).posmodv(period).round()
		if _fits(map, ground, piece, texture, at) and _clear(placed, at, piece.spacing, period):
			placed.append(_placement(at, texture, piece, center))
			return


static func _variant(piece: MapScatter, rng: RandomNumberGenerator) -> Texture2D:
	return piece.textures[rng.randi_range(0, piece.textures.size() - 1)]


static func _placement(at: Vector2, texture: Texture2D, piece: MapScatter, center: Vector2) -> Placement:
	var placement: Placement = Placement.new()
	placement.position = at
	placement.texture = texture
	placement.size = texture.get_size() * piece.scale
	placement.cluster_center = center
	return placement


## Whether every tile under the picture centered at at (wrapping) is one of piece's grounds.
static func _fits(map: ArenaMap, ground: PackedByteArray, piece: MapScatter, texture: Texture2D, at: Vector2) -> bool:
	var size: Vector2 = texture.get_size() * piece.scale
	var rect: Rect2 = Rect2(at - size * 0.5, size)
	var tile: float = map.tile_world_size()
	var first: Vector2i = Vector2i((rect.position / tile).floor())
	var last: Vector2i = Vector2i((rect.end / tile).ceil()) - Vector2i.ONE
	for row: int in range(first.y, last.y + 1):
		for column: int in range(first.x, last.x + 1):
			if not piece.grounds.has(ArenaMapBaker.cell(ground, map.columns, map.rows, column, row)):
				return false
	return true


static func _clear(placed: Array[Placement], at: Vector2, spacing: float, period: Vector2) -> bool:
	for other: Placement in placed:
		if wrapped_offset(at, other.position, period).length() < spacing:
			return false
	return true


static func _far_from(centers: PackedVector2Array, at: Vector2, spacing: float, period: Vector2) -> bool:
	for other: Vector2 in centers:
		if wrapped_offset(at, other, period).length() < spacing:
			return false
	return true
