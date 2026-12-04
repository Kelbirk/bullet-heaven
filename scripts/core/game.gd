class_name Game
extends Node2D
## Gate run root. Owns the fixed per-frame order (docs/design.md, "Game loop and systems").
## Tests call step() directly with a fixed delta instead of waiting on _physics_process.

## Seconds since the run started.
var run_time: float = 0.0
## Number of simulation steps taken.
var frame: int = 0


func _physics_process(delta: float) -> void:
	step(delta)


## Advances the run by one fixed step. Systems are called here in order as they are added.
func step(delta: float) -> void:
	run_time += delta
	frame += 1
