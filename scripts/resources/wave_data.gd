class_name WaveData
extends Resource
## One entry of a gate's wave schedule (docs/design.md, "Data format").
## The spawner adds enemy_id while start_time <= run time < end_time. A wave can ramp up: its
## spawn rate and cap move linearly from spawns_per_second and max_alive at start_time to
## end_spawns_per_second and end_max_alive at end_time. An end value of 0 means no ramp.

## Seconds into the run.
@export var start_time: float
@export var end_time: float
@export var enemy_id: StringName
@export var spawns_per_second: float = 1.0
## Cap on living enemies of this type.
@export var max_alive: int = 40
## Spawn rate reached at end_time; 0 keeps spawns_per_second for the whole wave.
@export var end_spawns_per_second: float = 0.0
## Cap reached at end_time; 0 keeps max_alive for the whole wave.
@export var end_max_alive: int = 0


## Fraction of the wave elapsed at run_time, from 0 at start_time to 1 at end_time.
func progress(run_time: float) -> float:
	return clampf(inverse_lerp(start_time, end_time, run_time), 0.0, 1.0)


## Spawns per second at run_time.
func rate_at(run_time: float) -> float:
	if end_spawns_per_second <= 0.0:
		return spawns_per_second
	return lerpf(spawns_per_second, end_spawns_per_second, progress(run_time))


## Cap on living enemies of this type at run_time.
func cap_at(run_time: float) -> int:
	if end_max_alive <= 0:
		return max_alive
	return roundi(lerpf(max_alive, end_max_alive, progress(run_time)))


## The largest cap this wave ever has.
func peak_cap() -> int:
	return maxi(max_alive, end_max_alive)
