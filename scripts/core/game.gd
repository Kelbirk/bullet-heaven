class_name Game
extends Node2D
## Gate run root. Owns the fixed per-frame order (docs/design.md, "Game loop and systems").
## Tests call step() directly with a fixed delta instead of waiting on _physics_process.

## Placeholder wave schedule until gates arrive in M9 (then it comes from GateData.waves).
const PLACEHOLDER_ENEMY_ID: StringName = &"bandit_thug"
const PLACEHOLDER_SPAWNS_PER_SECOND: float = 1.0
const PLACEHOLDER_MAX_ALIVE: int = 40
const PLACEHOLDER_WAVE_END: float = 600.0
## Fixed seed so runs (and tests) repeat exactly. Moves to RunState in M3.
const SPAWN_SEED: int = 1

## Seconds since the run started.
var run_time: float = 0.0
## Number of simulation steps taken.
var frame: int = 0
## Replaceable by tests before stepping, to run their own schedule.
var spawner: Spawner

@onready var grid: ArenaGrid = $ArenaGrid
@onready var enemies: EnemyManager = $EnemyManager
@onready var player: Player = $Player
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	ContentDB.ensure_loaded()
	spawner = Spawner.new(placeholder_waves(), SPAWN_SEED)


func _physics_process(delta: float) -> void:
	step(delta)


## Advances the run by one fixed step. Systems are called here in order as they are added.
func step(delta: float) -> void:
	run_time += delta
	frame += 1
	# 1. Input
	player.read_input()
	# 2. Spawn
	spawner.update(delta, run_time, player.position, get_viewport_rect().size, enemies)
	# 3. Move
	player.move(delta)
	enemies.step(delta, player.position)
	camera.position = player.position
	# 9. Render
	grid.view_center = camera.position
	grid.queue_redraw()
	enemies.queue_redraw()
	player.queue_redraw()


static func placeholder_waves() -> Array[WaveData]:
	var wave: WaveData = WaveData.new()
	wave.start_time = 0.0
	wave.end_time = PLACEHOLDER_WAVE_END
	wave.enemy_id = PLACEHOLDER_ENEMY_ID
	wave.spawns_per_second = PLACEHOLDER_SPAWNS_PER_SECOND
	wave.max_alive = PLACEHOLDER_MAX_ALIVE
	return [wave]
