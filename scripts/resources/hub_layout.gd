class_name HubLayout
extends Resource
## Where things stand in the walkable hub (docs/design.md, "The hub"): its bounds, a position
## per campaign gate and the characters, and optionally a tiled floor with props and the walls the
## player cannot cross. Data, so placing a gate or a character needs no code; the Act 4 field base can
## be a second layout.

const WALL_TILE: String = "#"
const FLOOR_TILE: String = "."

## The walkable area; the player starts a session at its center.
@export var bounds: Rect2 = Rect2(-800.0, -500.0, 1600.0, 1000.0)
## Gate ids, in the same order as gate_positions.
@export var gate_ids: Array[StringName] = []
@export var gate_positions: PackedVector2Array = []
## The portal every gate loops (data/hub/gate_portal.tres), drawn at SpriteLoop.ART_SCALE, or
## null to draw gates as rank-colored circles.
@export var gate_frames: SpriteFrames
@export var gate_animation: StringName = &"idle"
@export var npcs: Array[HubNpc] = []

@export_group("Map")
## A tiled floor (tile_rows over tiles), or none for a plain floor over the background grid.
## Each row is a string, one character per tile: WALL_TILE, FLOOR_TILE, anything else is empty
## (the background shows). HubMap bakes it, with the props, into one picture drawn under
## everything, centered on map_center, each tile pixel tile_scale world pixels.
@export var tiles: HubTiles
@export var tile_rows: PackedStringArray = []
@export var tile_scale: int = 1
@export var map_center: Vector2 = Vector2.ZERO
@export var props: Array[HubProp] = []
## Where the player's feet may stand: on floor tiles (with a grid), inside a floor rect (with
## floors) and outside every wall rect and solid prop, each kept a body's radius from the
## player's feet. Rects are in world space; floors that join must overlap by more than twice
## that radius.
@export var floors: Array[Rect2] = []
@export var walls: Array[Rect2] = []
## Pixels from the player's position (the sprite's center) down to their feet, where floors and
## walls are tested, so a wall stops the feet rather than the waist.
@export var foot_offset: float = 0.0


## Where a gate stands, or null if this layout does not place it.
func gate_position(gate_id: StringName) -> Variant:
	var i: int = gate_ids.find(gate_id)
	return gate_positions[i] if i >= 0 and i < gate_positions.size() else null


## The gate portal's frame time seconds into its loop, or null without gate_frames.
func gate_texture(time: float) -> Texture2D:
	if gate_frames == null:
		return null
	var frame: int = SpriteLoop.frame_at(SpriteLoop.frame_ends(gate_frames, gate_animation), time)
	return gate_frames.get_frame_texture(gate_animation, frame)


## Whether a body of this radius at pos has its feet on the floor and clear of every wall.
func is_walkable(pos: Vector2, radius: float) -> bool:
	var feet: Vector2 = pos + Vector2.DOWN * foot_offset
	for wall: Rect2 in walls:
		if wall.grow(radius).has_point(feet):
			return false
	for prop: HubProp in props:
		if prop.solid.has_area() and solid_rect(prop).grow(radius).has_point(feet):
			return false
	if has_map():
		for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2.ONE]:
			if tile_at(feet + corner * radius) != FLOOR_TILE:
				return false
	if floors.is_empty():
		return true
	for floor_rect: Rect2 in floors:
		if floor_rect.grow(-radius).has_point(feet):
			return true
	return false


## Where a body of this radius moving from from toward to ends up: to if it is walkable, else
## the move along one axis that is (so it slides along walls), else from. A body already off the
## floor moves freely, so it is never stuck.
func slide(from: Vector2, to: Vector2, radius: float) -> Vector2:
	if is_walkable(to, radius) or not is_walkable(from, radius):
		return to
	for candidate: Vector2 in [Vector2(to.x, from.y), Vector2(from.x, to.y)]:
		if is_walkable(candidate, radius):
			return candidate
	return from


## Whether the layout has a tiled floor to draw (else a plain rect over the grid).
func has_map() -> bool:
	return tiles != null and not tile_rows.is_empty()


## The widest row's length, in tiles.
func tile_columns() -> int:
	var widest: int = 0
	for row: String in tile_rows:
		widest = maxi(widest, row.length())
	return widest


## World pixels per tile.
func tile_world_size() -> float:
	return float(tiles.tile_size * tile_scale)


## The world position of the grid's top-left corner.
func map_origin() -> Vector2:
	return map_center - Vector2(tile_columns(), tile_rows.size()) * tile_world_size() * 0.5


## The tile at (column, row), or "" outside the grid.
func tile(column: int, row: int) -> String:
	if row < 0 or row >= tile_rows.size() or column < 0 or column >= tile_rows[row].length():
		return ""
	return tile_rows[row][column]


## The tile under a world position, or "" outside the grid.
func tile_at(pos: Vector2) -> String:
	var cell: Vector2 = ((pos - map_origin()) / tile_world_size()).floor()
	return tile(int(cell.x), int(cell.y))


## Where a prop's picture covers the world.
func prop_rect(prop: HubProp) -> Rect2:
	var size: Vector2 = Vector2(prop.art_size()) * prop.draw_scale(tile_scale)
	return Rect2(prop.position - size * 0.5, size)


## Where a prop's solid part covers the world (mirrored with the picture).
func solid_rect(prop: HubProp) -> Rect2:
	var part: Rect2i = prop.solid
	if prop.flip_h:
		part.position.x = prop.art_size().x - part.end.x
	var scale: float = prop.draw_scale(tile_scale)
	return Rect2(prop_rect(prop).position + Vector2(part.position) * scale, Vector2(part.size) * scale)
