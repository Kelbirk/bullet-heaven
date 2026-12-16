class_name ArenaGrid
extends Node2D
## Background for the unbounded arena: the gate's map (docs/design.md, "Gate maps"), its ground
## and scattered pictures repeated around the camera, or without one a grid drawn in code so
## movement reads. Draws only what is inside the camera's view; game.gd sets view_center each step.

const GRID_SPACING: float = 64.0
const LINE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.08)
const LINE_WIDTH: float = 1.0
const BACKGROUND_COLOR: Color = Color(0.07, 0.07, 0.1)

## World position at the center of the view (the camera's position).
var view_center: Vector2 = Vector2.ZERO
## False draws only the background (the hub hides the lines under its map).
var show_lines: bool = true
## The baked map (ArenaMapBaker.bake()), drawn repeating in place of the grid, or null.
var floor_texture: Texture2D
## World pixels per floor_texture pixel.
var floor_scale: int = 1
## The map's scattered pictures in one patch, top to bottom; each repeats with the patch.
var placements: Array[ArenaScatter.Placement] = []
## The world distance at which the map repeats.
var period: Vector2 = Vector2.ZERO
var _map: ArenaMap


## Draws map's ground from now on (baked once per map), or the grid again with null.
func use_map(map: ArenaMap) -> void:
	if map == _map:
		return
	_map = map
	floor_texture = null
	floor_scale = 1
	placements = []
	if map != null:
		var layers: Array[PackedByteArray] = ArenaMapBaker.layer_cells(map)
		floor_texture = ArenaMapBaker.bake(map, layers)
		floor_scale = map.tile_scale
		placements = ArenaScatter.place(map, ArenaMapBaker.grounds(map, layers))
		period = map.period()
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func _draw() -> void:
	var size: Vector2 = get_viewport_rect().size
	var rect: Rect2 = Rect2(view_center - size * 0.5, size)
	if floor_texture != null:
		_draw_floor(rect)
		_draw_placements(rect)
		return
	draw_rect(rect, BACKGROUND_COLOR)
	if not show_lines:
		return
	var points: PackedVector2Array = visible_lines(rect, GRID_SPACING)
	if not points.is_empty():
		draw_multiline(points, LINE_COLOR, LINE_WIDTH)


## Endpoint pairs (for draw_multiline) of every grid line crossing rect, snapped to spacing.
static func visible_lines(rect: Rect2, spacing: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var x: float = ceilf(rect.position.x / spacing) * spacing
	while x <= rect.end.x:
		points.append(Vector2(x, rect.position.y))
		points.append(Vector2(x, rect.end.y))
		x += spacing
	var y: float = ceilf(rect.position.y / spacing) * spacing
	while y <= rect.end.y:
		points.append(Vector2(rect.position.x, y))
		points.append(Vector2(rect.end.x, y))
		y += spacing
	return points


## The map repeated over rect, its copies on whole multiples of its size so the ground stays put
## in the world as the view moves.
func _draw_floor(rect: Rect2) -> void:
	var patch: Vector2 = floor_texture.get_size()
	var view: Rect2 = Rect2(rect.position / floor_scale, rect.size / floor_scale)
	var start: Vector2 = (view.position / patch).floor() * patch
	var end: Vector2 = (view.end / patch).ceil() * patch
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * floor_scale)
	draw_texture_rect(floor_texture, Rect2(start, end - start), true)
	draw_set_transform(Vector2.ZERO)


## Every copy of each scattered picture that reaches into rect.
func _draw_placements(rect: Rect2) -> void:
	for placement: ArenaScatter.Placement in placements:
		var half: Vector2 = placement.size * 0.5
		var first: Vector2 = placement.position + ((rect.position - half - placement.position) / period).ceil() * period
		var x: float = first.x
		while x - half.x <= rect.end.x:
			var y: float = first.y
			while y - half.y <= rect.end.y:
				draw_texture_rect(placement.texture, Rect2(Vector2(x, y) - half, placement.size), false)
				y += period.y
			x += period.x
