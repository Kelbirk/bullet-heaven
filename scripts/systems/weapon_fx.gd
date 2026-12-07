class_name WeaponFx
extends Node2D
## Draws the run's ORBIT bodies and PULSE blasts in one _draw() (docs/design.md, "Core
## architecture"). Holds no state of its own: game.gd hands it the RunState and the player's
## position before each redraw. Projectiles draw themselves (projectile_manager.gd).

## Segments of a pulse ring, and its line width in pixels.
const RING_SEGMENTS: int = 48
const RING_WIDTH: float = 3.0
## Opacity of a pulse's fill at the moment it goes off; it fades out with the ring.
const PULSE_FILL_ALPHA: float = 0.2

var state: RunState
var origin: Vector2 = Vector2.ZERO


func _draw() -> void:
	if state == null:
		return
	for w: int in state.weapons.size():
		var data: WeaponData = state.weapon_stats.get(state.weapons[w], null)
		if data == null:
			continue
		match data.kind:
			WeaponData.Kind.ORBIT:
				for body: Vector2 in WeaponSystem.orbit_points(data, state.orbit_angles[w], origin):
					draw_circle(body, data.radius, data.color)
			WeaponData.Kind.PULSE:
				_draw_pulse(data, state.pulse_show_left[w])


func _draw_pulse(data: WeaponData, show_left: float) -> void:
	if show_left <= 0.0:
		return
	var fade: float = show_left / data.lifetime
	var fill: Color = data.color
	fill.a *= PULSE_FILL_ALPHA * fade
	draw_circle(origin, data.area, fill)
	var ring: Color = data.color
	ring.a *= fade
	draw_arc(origin, data.area, 0.0, TAU, RING_SEGMENTS, ring, RING_WIDTH)
