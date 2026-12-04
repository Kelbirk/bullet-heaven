class_name Game
extends Node2D
## Gate run root. Owns the fixed per-frame order (docs/design.md, "Game loop and systems").
## Tests call step() directly with a fixed delta instead of waiting on _physics_process.
## All run data lives in run_state; start_run() replaces it, so a restart starts clean.

## Emitted on every HP change and at run start, for the HUD.
signal health_changed(hp: float, max_hp: float)
## Emitted once when a run ends; state.result says why (e.g. &"death").
signal run_ended(state: RunState)

## Placeholder wave schedule until gates arrive in M9 (then it comes from GateData.waves).
const PLACEHOLDER_ENEMY_ID: StringName = &"bandit_thug"
const PLACEHOLDER_SPAWNS_PER_SECOND: float = 1.0
const PLACEHOLDER_MAX_ALIVE: int = 40
const PLACEHOLDER_WAVE_END: float = 600.0
const RESULT_DEATH: StringName = &"death"

var run_state: RunState
## Wave schedule used by start_run(). Tests may set it, then call start_run().
var schedule: Array[WaveData] = []
## Replaceable by tests before stepping, to run their own schedule.
var spawner: Spawner
var weapons: WeaponSystem = WeaponSystem.new()

@onready var grid: ArenaGrid = $ArenaGrid
@onready var enemies: EnemyManager = $EnemyManager
@onready var projectiles: ProjectileManager = $ProjectileManager
@onready var player: Player = $Player
@onready var camera: Camera2D = $Camera2D
@onready var hud: Hud = $HUD
@onready var results_panel: ResultsPanel = $ResultsPanel


func _ready() -> void:
	ContentDB.ensure_loaded()
	health_changed.connect(hud.set_health)
	run_ended.connect(results_panel.show_result)
	results_panel.restart_requested.connect(start_run)
	schedule = placeholder_waves()
	start_run()


func _physics_process(delta: float) -> void:
	step(delta)


## Starts a run from scratch: a fresh RunState, no enemies or projectiles, the player back
## at the origin.
func start_run() -> void:
	run_state = RunState.new()
	spawner = Spawner.new(schedule, run_state.spawn_seed)
	enemies.clear()
	projectiles.clear()
	player.reset()
	camera.position = player.position
	results_panel.hide()
	health_changed.emit(run_state.hp, run_state.max_hp)
	_render()


## Advances the run by one fixed step. Systems are called here in order as they are added.
## Does nothing once the run has ended.
func step(delta: float) -> void:
	if run_state.ended:
		return
	run_state.run_time += delta
	run_state.frame += 1
	# 1. Input
	player.read_input(run_state.move_speed)
	# 2. Spawn
	spawner.update(delta, run_state.run_time, player.position, get_viewport_rect().size, enemies)
	# 3. Move
	player.move(delta)
	enemies.step(delta, player.position)
	projectiles.step(delta)
	camera.position = player.position
	# 4. Fire
	weapons.fire(delta, run_state, player.position, player.facing, enemies, projectiles)
	# 5. Collide (projectile damage lands here; dead enemies stay until Resolve)
	projectiles.collide(enemies)
	var contact: float = enemies.touching_damage(player.position, Player.RADIUS)
	# 6. Resolve (kills first, so a run that ends this step reports them)
	run_state.kills += enemies.remove_dead()
	_resolve_contact(delta, contact)
	# 9. Render
	_render()


func _resolve_contact(delta: float, contact: float) -> void:
	run_state.tick(delta)
	if not run_state.take_damage(contact):
		return
	health_changed.emit(run_state.hp, run_state.max_hp)
	if run_state.is_dead():
		_end_run(RESULT_DEATH)


func _end_run(result: StringName) -> void:
	run_state.ended = true
	run_state.result = result
	run_state.invuln_left = 0.0
	run_ended.emit(run_state)


func _render() -> void:
	player.show_invulnerability(run_state.invuln_left if run_state.is_invulnerable() else 0.0)
	grid.view_center = camera.position
	grid.queue_redraw()
	enemies.queue_redraw()
	projectiles.queue_redraw()
	player.queue_redraw()


static func placeholder_waves() -> Array[WaveData]:
	var wave: WaveData = WaveData.new()
	wave.start_time = 0.0
	wave.end_time = PLACEHOLDER_WAVE_END
	wave.enemy_id = PLACEHOLDER_ENEMY_ID
	wave.spawns_per_second = PLACEHOLDER_SPAWNS_PER_SECOND
	wave.max_alive = PLACEHOLDER_MAX_ALIVE
	return [wave]
