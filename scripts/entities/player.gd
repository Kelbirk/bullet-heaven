class_name Player
extends Node2D
## The protagonist: a code-drawn circle moved by the move_* input actions.
## No physics body; collision is distance checks on RADIUS (docs/design.md, "Scenes").
## game.gd calls read_input() and move() from step(), in that order.

## Pixels per second at full stick or key input. Moves to RunState in M3.
const BASE_MOVE_SPEED: float = 200.0
## Collision and draw radius in pixels.
const RADIUS: float = 12.0
const BODY_COLOR: Color = Color(0.35, 0.75, 1.0)
const FACING_COLOR: Color = Color(1.0, 1.0, 1.0)
const FACING_LINE_WIDTH: float = 3.0
## Facing line length as a multiple of RADIUS.
const FACING_LINE_SCALE: float = 1.6

## Current movement in pixels per second, set by read_input().
var velocity: Vector2 = Vector2.ZERO
## Unit vector of the last non-zero movement direction.
var facing: Vector2 = Vector2.RIGHT


## Input step: reads the move actions and sets velocity. Diagonals are capped at full speed.
func read_input() -> void:
	var direction: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	velocity = direction * BASE_MOVE_SPEED
	if not direction.is_zero_approx():
		facing = direction.normalized()


## Move step: advances the position by the current velocity.
func move(delta: float) -> void:
	position += velocity * delta


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, BODY_COLOR)
	draw_line(Vector2.ZERO, facing * RADIUS * FACING_LINE_SCALE, FACING_COLOR, FACING_LINE_WIDTH)
