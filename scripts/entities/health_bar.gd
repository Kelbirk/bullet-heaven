class_name HealthBar
extends Node2D
## The player's health bar: a thin code-drawn bar in world space, a child of the Player so it
## follows the character. Player sets its width and position and forwards health_changed.

const BAR_HEIGHT: float = 4.0
const FILL_COLOR: Color = Color(0.85, 0.2, 0.25)
const BACK_COLOR: Color = Color(0.15, 0.1, 0.12, 0.85)

## Full bar width in pixels.
var width: float = 0.0
var hp: float = 0.0
var max_hp: float = 0.0


func set_health(new_hp: float, new_max_hp: float) -> void:
	hp = new_hp
	max_hp = new_max_hp
	queue_redraw()


## Filled share of the bar, 0 to 1.
func fraction() -> float:
	return clampf(hp / max_hp, 0.0, 1.0) if max_hp > 0.0 else 0.0


func _draw() -> void:
	var left: float = -width * 0.5
	draw_rect(Rect2(left, 0.0, width, BAR_HEIGHT), BACK_COLOR)
	draw_rect(Rect2(left, 0.0, width * fraction(), BAR_HEIGHT), FILL_COLOR)
