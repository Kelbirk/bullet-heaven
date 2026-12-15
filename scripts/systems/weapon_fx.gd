class_name WeaponFx
extends Node2D
## Draws the run's ORBIT bodies and PULSE blasts in one _draw() (docs/design.md, "Core
## architecture"). Holds no state of its own: game.gd hands it the RunState and the player's
## position before each redraw. Projectiles draw themselves (projectile_manager.gd).
## A weapon with a look draws it instead of circles: each orbit body pointed along its path (the
## scimitars), and a pulse throws PULSE_LOOKS copies (the tornadoes) out from the player, sized
## from the blast radius (not the look's scale) so together they fill it, over the faint ring.

## Segments of a pulse ring, and its line width in pixels.
const RING_SEGMENTS: int = 48
const RING_WIDTH: float = 3.0
## Opacity of a pulse's fill at the moment it goes off; it fades out with the ring.
const PULSE_FILL_ALPHA: float = 0.2
## A pulse with a look: how many copies it throws out; the fraction of the blast radius their
## cloud covers at first (it grows to all of it); each copy's frame width as a multiple of the
## cloud's radius, with copies centered halfway out (the tornado art fills about 70% of its frame,
## so their outer edges meet the ring); the turn (radians) the ring of them makes on the way; how
## much the ring and fill fade behind them; and how fast they fade (1: over the whole blast;
## higher holds them longer).
const PULSE_LOOKS: int = 6
const PULSE_LOOK_START: float = 0.3
const PULSE_LOOK_WIDTH: float = 1.4
const PULSE_LOOK_SWIRL: float = 0.8
const PULSE_LOOK_RING_ALPHA: float = 0.35
const PULSE_LOOK_FADE: float = 2.5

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
				_draw_orbit(data, state.orbit_angles[w])
			WeaponData.Kind.PULSE:
				_draw_pulse(data, state.pulse_show_left[w])


func _draw_orbit(data: WeaponData, angle: float) -> void:
	var points: PackedVector2Array = WeaponSystem.orbit_points(data, angle, origin)
	var turn: float = PI * 0.5 * signf(data.speed)  # from the radius to the way the body moves
	for body: Vector2 in points:
		var heading: Vector2 = (body - origin).rotated(turn)
		if data.look == null or not data.look.draw(self, body, heading, state.run_time):
			draw_circle(body, data.radius, data.color)


func _draw_pulse(data: WeaponData, show_left: float) -> void:
	if show_left <= 0.0:
		return
	var fade: float = show_left / data.lifetime
	if data.look != null:
		fade *= PULSE_LOOK_RING_ALPHA
	var fill: Color = data.color
	fill.a *= PULSE_FILL_ALPHA * fade
	draw_circle(origin, data.area, fill)
	var ring: Color = data.color
	ring.a *= fade
	draw_arc(origin, data.area, 0.0, TAU, RING_SEGMENTS, ring, RING_WIDTH)
	if data.look != null:
		_draw_pulse_looks(data, show_left)


## The pulse's look thrown out from the player: a cloud of PULSE_LOOKS copies easing out from
## PULSE_LOOK_START of the blast radius to all of it, growing and turning as they go and fading
## at the end.
func _draw_pulse_looks(data: WeaponData, show_left: float) -> void:
	var shown: float = data.lifetime - show_left
	var progress: float = clampf(shown / data.lifetime, 0.0, 1.0)
	var spread: float = 1.0 - (1.0 - progress) * (1.0 - progress)
	var cloud: float = data.area * lerpf(PULSE_LOOK_START, 1.0, spread)
	var tint: Color = Color(Color.WHITE, minf(1.0, (1.0 - progress) * PULSE_LOOK_FADE))
	for k: int in PULSE_LOOKS:
		var angle: float = TAU * k / PULSE_LOOKS + spread * PULSE_LOOK_SWIRL
		var spot: Vector2 = origin + Vector2.RIGHT.rotated(angle) * cloud * 0.5
		data.look.draw(self, spot, Vector2.RIGHT, shown, tint, cloud * PULSE_LOOK_WIDTH)
