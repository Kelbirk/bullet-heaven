class_name WaveData
extends Resource
## One entry of a gate's wave schedule (docs/design.md, "Data format").
## The spawner adds enemy_id at spawns_per_second while start_time <= run time < end_time.

## Seconds into the run.
@export var start_time: float
@export var end_time: float
@export var enemy_id: StringName
@export var spawns_per_second: float = 1.0
## Cap on living enemies of this type.
@export var max_alive: int = 40
