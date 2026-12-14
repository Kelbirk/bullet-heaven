class_name ArenaGrid
extends Node2D
## Background grid for the unbounded arena, drawn in code so movement reads.
## Draws only the lines inside the camera's view; game.gd sets view_center each step.

const GRID_SPACING: float = 64.0
const LINE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.08)
const LINE_WIDTH: float = 1.0
const BACKGROUND_COLOR: Color = Color(0.07, 0.07, 0.1)

## World position at the center of the view (the camera's position).
var view_center: Vector2 = Vector2.ZERO
## False draws only the background (the hub hides the lines under its map).
var show_lines: bool = true


func _draw() -> void:
	var size: Vector2 = get_viewport_rect().size
	var rect: Rect2 = Rect2(view_center - size * 0.5, size)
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
