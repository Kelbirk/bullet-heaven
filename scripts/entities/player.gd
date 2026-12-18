class_name Player
extends Node2D
## The protagonist: an animated sprite moved by the move_* input actions.
## No physics body; collision is distance checks on RADIUS (docs/design.md, "Scenes").
## game.gd calls read_input() and move() from step(), in that order. Run data such as move
## speed and invulnerability lives in RunState and is passed in. The HealthBar child sits just
## under the body, as wide as the character.

## Collision and draw radius in pixels.
const RADIUS: float = 12.0
## Seconds per on/off phase of the blink while invulnerable.
const BLINK_INTERVAL: float = 0.08
## Opacity during the "off" phase of the blink.
const BLINK_ALPHA: float = 0.25
## SpriteFrames animations in player.tscn.
const WALK_ANIMATION: StringName = &"Walking"
const IDLE_ANIMATION: StringName = &"Idle"
## Gap in pixels between the bottom of the body and the health bar.
const HEALTH_BAR_GAP: float = 4.0
## The dash (the dash action, in a gate run only): the Dash animation plays forward as the hero
## lunges, then backward as they recover. Their speed follows the animation, from still at its
## first frame to DASH_PEAK_SPEED (px/s) at its last, so the dash peaks at the turn. They cannot
## steer or be hit while dashing. DASH_COOLDOWN runs from one dash's start to the next.
const DASH_ANIMATION: StringName = &"Dash"
const DASH_OUT_TIME: float = 0.25
const DASH_BACK_TIME: float = 0.2
const DASH_PEAK_SPEED: float = 1100.0
const DASH_COOLDOWN: float = 1.2
const DASH_ACTION: StringName = &"dash"

## Current movement in pixels per second, set by read_input().
var velocity: Vector2 = Vector2.ZERO
## Unit vector of the last non-zero movement direction.
var facing: Vector2 = Vector2.RIGHT
## Seconds since the current dash began, or a negative number when not dashing.
var dash_time: float = -1.0
## Seconds until the next dash may begin.
var dash_cooldown_left: float = 0.0
## Unit direction of the current dash.
var dash_direction: Vector2 = Vector2.RIGHT
## Whether the dash action was held at the last read, so holding it dashes only once.
var _dash_held: bool = false

@onready var health_bar: HealthBar = $HealthBar
## Walks while moving, idles while still. The art faces right; flip_h mirrors it when moving left.
@onready var animation: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	health_bar.width = RADIUS * 2.0
	health_bar.position = Vector2(0.0, RADIUS + HEALTH_BAR_GAP)
	animation.scale = Vector2.ONE * SpriteLoop.ART_SCALE


## Back to the start of a run: at the origin, still, facing right, fully visible.
func reset() -> void:
	position = Vector2.ZERO
	velocity = Vector2.ZERO
	facing = Vector2.RIGHT
	animation.flip_h = false
	animation.play(IDLE_ANIMATION)
	animation.modulate.a = 1.0
	dash_time = -1.0
	dash_cooldown_left = 0.0
	_dash_held = false


## Input step: reads the move actions and sets velocity. Diagonals are capped at move_speed.
## With can_dash (a gate run, which passes its step's delta), a fresh press of the dash action
## starts a dash, and a dash under way sets velocity instead of the move actions.
func read_input(move_speed: float, can_dash: bool = false, delta: float = 0.0) -> void:
	var direction: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if can_dash and _read_dash(direction, delta):
		return
	velocity = direction * move_speed
	if not direction.is_zero_approx():
		animation.play(WALK_ANIMATION)
		facing = direction.normalized()
		# Pure up/down movement keeps the last left/right look.
		if not is_zero_approx(direction.x):
			animation.flip_h = direction.x < 0.0
	else:
		animation.play(IDLE_ANIMATION)


## Stops in place and idles, for when something else holds the player (a hub panel, the run's end).
func stand_still() -> void:
	velocity = Vector2.ZERO
	dash_time = -1.0
	animation.play(IDLE_ANIMATION)


## True while a dash is under way (the hero cannot be hit).
func is_dashing() -> bool:
	return dash_time >= 0.0


## Seconds a dash takes, out and back.
static func dash_length() -> float:
	return DASH_OUT_TIME + DASH_BACK_TIME


## Starts a dash on a fresh press, advances one under way, and shows its frame. Returns true
## while dashing (velocity is then the dash's).
func _read_dash(direction: Vector2, delta: float) -> bool:
	var pressed: bool = Input.is_action_pressed(DASH_ACTION)
	var fresh: bool = pressed and not _dash_held
	_dash_held = pressed
	dash_cooldown_left = maxf(0.0, dash_cooldown_left - delta)
	if is_dashing():
		dash_time += delta
		if dash_time >= dash_length():
			dash_time = -1.0
	elif fresh and dash_cooldown_left <= 0.0:
		dash_time = 0.0
		dash_cooldown_left = DASH_COOLDOWN
		dash_direction = facing if direction.is_zero_approx() else direction.normalized()
		facing = dash_direction
		if not is_zero_approx(dash_direction.x):
			animation.flip_h = dash_direction.x < 0.0
	if not is_dashing():
		return false
	var progress: float = dash_progress()
	velocity = dash_direction * DASH_PEAK_SPEED * progress
	var last: int = animation.sprite_frames.get_frame_count(DASH_ANIMATION) - 1
	animation.play(DASH_ANIMATION)
	animation.pause()
	animation.frame = clampi(roundi(progress * last), 0, last)
	return true


## How far through the dash's animation the hero is: 0 at its first frame, 1 at its last. It
## rises over DASH_OUT_TIME and falls back over DASH_BACK_TIME.
func dash_progress() -> float:
	if not is_dashing():
		return 0.0
	if dash_time < DASH_OUT_TIME:
		return dash_time / DASH_OUT_TIME
	return clampf(1.0 - (dash_time - DASH_OUT_TIME) / DASH_BACK_TIME, 0.0, 1.0)


## True while the sprite looks left (its last left/right movement was to the left).
func faces_left() -> bool:
	return animation.flip_h


## Move step: advances the position by the current velocity.
func move(delta: float) -> void:
	position += velocity * delta


## Shows HP on the health bar; connected to game.gd's health_changed.
func set_health(hp: float, max_hp: float) -> void:
	health_bar.set_health(hp, max_hp)


## Blinks the sprite (not the health bar) while invulnerable_left > 0, so the damage window
## is visible.
func show_invulnerability(invulnerable_left: float) -> void:
	var off_phase: bool = invulnerable_left > 0.0 and int(invulnerable_left / BLINK_INTERVAL) % 2 == 1
	animation.modulate.a = BLINK_ALPHA if off_phase else 1.0
