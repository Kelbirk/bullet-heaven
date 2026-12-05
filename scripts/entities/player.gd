class_name Player
extends Node2D
## The protagonist: a code-drawn circle moved by the move_* input actions.
## No physics body; collision is distance checks on RADIUS (docs/design.md, "Scenes").
## game.gd calls read_input() and move() from step(), in that order. Run data such as move
## speed and invulnerability lives in RunState and is passed in. The HealthBar child sits just
## under the body, as wide as the character.

## Collision and draw radius in pixels.
const RADIUS: float = 12.0
const BODY_COLOR: Color = Color(0.35, 0.75, 1.0)
const FACING_COLOR: Color = Color(1.0, 1.0, 1.0)
const FACING_LINE_WIDTH: float = 3.0
## Facing line length as a multiple of RADIUS.
const FACING_LINE_SCALE: float = 1.6
## Seconds per on/off phase of the blink while invulnerable.
const BLINK_INTERVAL: float = 0.08
## Opacity during the "off" phase of the blink.
const BLINK_ALPHA: float = 0.25
## Gap in pixels between the bottom of the body and the health bar.
const HEALTH_BAR_GAP: float = 4.0

## Current movement in pixels per second, set by read_input().
var velocity: Vector2 = Vector2.ZERO
## Unit vector of the last non-zero movement direction.
var facing: Vector2 = Vector2.RIGHT

@onready var health_bar: HealthBar = $HealthBar


func _ready() -> void:
	health_bar.width = RADIUS * 2.0
	health_bar.position = Vector2(0.0, RADIUS + HEALTH_BAR_GAP)


## Back to the start of a run: at the origin, still, facing right, fully visible.
func reset() -> void:
	position = Vector2.ZERO
	velocity = Vector2.ZERO
	facing = Vector2.RIGHT
	self_modulate.a = 1.0


## Input step: reads the move actions and sets velocity. Diagonals are capped at move_speed.
func read_input(move_speed: float) -> void:
	var direction: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	velocity = direction * move_speed
	if not direction.is_zero_approx():
		facing = direction.normalized()


## Move step: advances the position by the current velocity.
func move(delta: float) -> void:
	position += velocity * delta


## Shows HP on the health bar; connected to game.gd's health_changed.
func set_health(hp: float, max_hp: float) -> void:
	health_bar.set_health(hp, max_hp)


## Blinks the body (not the health bar) while invulnerable_left > 0, so the damage window
## is visible.
func show_invulnerability(invulnerable_left: float) -> void:
	var off_phase: bool = invulnerable_left > 0.0 and int(invulnerable_left / BLINK_INTERVAL) % 2 == 1
	self_modulate.a = BLINK_ALPHA if off_phase else 1.0


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, BODY_COLOR)
	draw_line(Vector2.ZERO, facing * RADIUS * FACING_LINE_SCALE, FACING_COLOR, FACING_LINE_WIDTH)
