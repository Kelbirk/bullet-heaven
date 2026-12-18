class_name Game
extends Node2D
## Gate run root. Owns the fixed per-frame order (docs/design.md, "Game loop and systems").
## Tests call step() directly with a fixed delta instead of waiting on _physics_process.
## All run data lives in run_state; start_run() replaces it, so a restart starts clean.

## Emitted on every HP change and at run start, for the player's health bar.
signal health_changed(hp: float, max_hp: float)
## Emitted once when a run ends; state.result says why (GateRewards.RESULT_CLEAR, _DEATH, _LEAVE).
signal run_ended(state: RunState)
## Emitted on every XP change and at run start, for the HUD.
signal xp_changed(xp: float, needed: int, level: int)
## Emitted once per level gained, with the level reached. No System message: the upgrade menu
## already says so.
signal leveled_up(level: int)

## Project setting: run-clock seconds per real second in play, a testing aid (1 is normal).
## It speeds up the run timer and the wave schedule only, not movement or attacks; tests call
## step() directly, which always runs at 1.
const CLOCK_SCALE_SETTING: String = "game/debug/clock_scale"

var run_state: RunState
## The gate this run plays (use_gate()); Restart replays it.
var gate: GateData
## Wave schedule used by start_run(): the gate's waves. Tests may set it, then call start_run().
var schedule: Array[WaveData] = []
## Replaceable by tests before stepping, to run their own schedule.
var spawner: Spawner
var weapons: WeaponSystem = WeaponSystem.new()
## True while the upgrade menu is open; the tree is paused and step() does nothing.
var choosing_upgrade: bool = false
## The upgrades the open menu offers.
var offered: Array[UpgradeData] = []
## True while the pause menu is open; the tree is paused and step() does nothing.
var paused_by_menu: bool = false

@onready var grid: ArenaGrid = $ArenaGrid
@onready var gems: XpManager = $XpManager
@onready var enemies: EnemyManager = $EnemyManager
@onready var projectiles: ProjectileManager = $ProjectileManager
@onready var weapon_fx: WeaponFx = $WeaponFx
@onready var allies: AllyManager = $AllyManager
@onready var player: Player = $Player
@onready var camera: Camera2D = $Camera2D
@onready var hud: Hud = $HUD
@onready var results_panel: ResultsPanel = $ResultsPanel
@onready var upgrade_menu: UpgradeMenu = $UpgradeMenu
@onready var messages: MessagePanel = $MessagePanel
@onready var pause_menu: PauseMenu = $PauseMenu


func _ready() -> void:
	ContentDB.ensure_loaded()
	health_changed.connect(player.set_health)
	xp_changed.connect(hud.set_xp)
	run_ended.connect(results_panel.show_result)
	results_panel.restart_requested.connect(start_run)
	results_panel.hub_requested.connect(Meta.state.go_to_hub)
	upgrade_menu.picked.connect(choose_upgrade)
	pause_menu.toggle_requested.connect(toggle_pause)
	pause_menu.resume_requested.connect(resume)
	pause_menu.leave_requested.connect(leave_gate)
	var selected: GateData = Meta.state.selected_gate()
	if selected == null:
		push_error("Game: no gate to play (%s)" % Meta.state.current_gate)
		selected = GateData.new()
	use_gate(selected)
	start_run()


## Plays this gate from the next start_run(): its waves become the schedule.
func use_gate(next: GateData) -> void:
	gate = next
	schedule = next.waves
	grid.use_map(next.map)


func _physics_process(delta: float) -> void:
	step(delta, ProjectSettings.get_setting(CLOCK_SCALE_SETTING, 1.0))


## Starts a run from scratch: a fresh RunState with a copy of the permanent stats, no enemies,
## projectiles or gems, the player back at the origin.
func start_run() -> void:
	run_state = RunState.new(Meta.state.stats_snapshot(), Meta.state.unlocked_skills())
	spawner = Spawner.new(schedule, run_state.spawn_seed)
	enemies.clear()
	allies.clear()
	projectiles.clear()
	gems.clear()
	player.reset()
	camera.position = player.position.round()
	results_panel.hide()
	messages.clear()
	_close_upgrade_menu()
	resume()
	health_changed.emit(run_state.hp, run_state.max_hp)
	_emit_xp()
	_render()


## Advances the run by one fixed step. Systems are called here in order as they are added.
## Does nothing once the run has ended or while the upgrade or pause menu is open (tests call
## step() directly, so pausing the tree alone would not stop them).
## clock_scale speeds up the run clock and the waves (see CLOCK_SCALE_SETTING).
func step(delta: float, clock_scale: float = 1.0) -> void:
	if run_state.ended or choosing_upgrade or paused_by_menu:
		return
	var clock_delta: float = delta * clock_scale
	run_state.run_time += clock_delta
	run_state.frame += 1
	# 1. Input (a dash, if one is under way, moves the player instead)
	player.read_input(run_state.move_speed, true, delta)
	# 2. Spawn (the boss once the gate's duration is up; the waves go on by their own times)
	if not run_state.boss_spawned and run_state.run_time >= gate.duration:
		_spawn_boss()
	spawner.update(clock_delta, run_state.run_time, player.position, get_viewport_rect().size, enemies)
	# 3. Move
	player.move(delta)
	enemies.viewer_x = player.position.x
	enemies.viewer_faces_left = player.faces_left()
	enemies.step(delta, player.position, allies.positions, projectiles)
	allies.step(delta, player.position, enemies)
	projectiles.step(delta)
	camera.position = player.position.round()  # whole pixels keep the map's pixel art unsmoothed
	# 4. Fire
	weapons.fire(delta, run_state, player.position, player.facing, enemies, projectiles, allies)
	# 5. Collide (weapon damage lands here; dead enemies stay until Resolve)
	weapons.strike(run_state, player.position, enemies)
	projectiles.collide(enemies)
	allies.fight(enemies)
	# A dashing player is not hit: enemies pass through and hostile shots fly on.
	var dodging: bool = player.is_dashing()
	var contact: float = 0.0 if dodging else enemies.touching_damage(player.position, Player.RADIUS)
	contact += projectiles.collide_hostile(player.position, Player.RADIUS, allies, dodging)
	# 6. Resolve (kills first, so a run that ends this step reports them)
	run_state.kills += enemies.remove_dead()
	allies.add_corpses(enemies, run_state.boss_uid)
	allies.remove_dead()
	_drop_gems()
	if run_state.boss_uid != RunState.NO_BOSS and enemies.death_uids.has(run_state.boss_uid):
		_end_run(GateRewards.RESULT_CLEAR)
	_resolve_contact(delta, contact)
	# 7. Collect and 8. Level-up
	_collect(delta)
	_offer_upgrades()
	# 9. Render
	_render()


func _resolve_contact(delta: float, contact: float) -> void:
	if run_state.tick(delta):
		health_changed.emit(run_state.hp, run_state.max_hp)
	if not run_state.take_damage(contact):
		return
	health_changed.emit(run_state.hp, run_state.max_hp)
	if run_state.is_dead():
		_end_run(GateRewards.RESULT_DEATH)


func _spawn_boss() -> void:
	run_state.boss_spawned = true
	var boss: EnemyData = ContentDB.enemy(gate.boss_id)
	if boss == null:
		push_error("Game: unknown boss id %s" % gate.boss_id)
		return
	var radius: float = Spawner.spawn_radius(get_viewport_rect().size)
	var row: int = enemies.spawn(boss, spawner.ring_point(player.position, radius))
	run_state.boss_uid = enemies.uids[row]
	messages.post(&"boss_spawn")


## The pause action (pause menu): opens the menu, or closes it if open. Does nothing once the
## run has ended or while the upgrade menu is open.
func toggle_pause() -> void:
	if paused_by_menu:
		resume()
	elif not run_state.ended and not choosing_upgrade:
		paused_by_menu = true
		get_tree().paused = true
		pause_menu.open()


## Closes the pause menu and resumes the run.
func resume() -> void:
	if paused_by_menu:
		get_tree().paused = false
	paused_by_menu = false
	pause_menu.close()


## Leave Gate (pause menu): ends the run as a leave, which awards nothing.
func leave_gate() -> void:
	resume()
	if not run_state.ended:
		_end_run(GateRewards.RESULT_LEAVE)


func _drop_gems() -> void:
	for i: int in enemies.death_positions.size():
		gems.drop(enemies.death_positions[i], enemies.death_xp[i])


## Collect step: gems fly to the player and their XP is added. Level-up step: one leveled_up
## per level gained. Skipped once the run has ended, so a dying player gains nothing.
func _collect(delta: float) -> void:
	if run_state.ended:
		return
	var picked: int = gems.collect(delta, player.position, run_state.pickup_radius)
	if picked == 0:
		return
	var gained: int = run_state.add_xp(picked)
	_emit_xp()
	for i: int in gained:
		leveled_up.emit(run_state.level - gained + 1 + i)


## Applies the offered upgrade with this id (the menu's picked signal, or a test), spends one
## pending level-up, then opens the menu for the next one or resumes the run.
func choose_upgrade(id: StringName) -> void:
	if not choosing_upgrade:
		return
	for upgrade: UpgradeData in offered:
		if upgrade.id == id:
			UpgradeManager.apply(run_state, upgrade)
			run_state.pending_level_ups -= 1
			health_changed.emit(run_state.hp, run_state.max_hp)
			_offer_upgrades()
			return
	push_error("Game: upgrade %s was not offered" % id)


## Level-up step: opens the menu (pausing the tree) for the next pending level-up. A level-up
## with nothing eligible heals instead, with no menu. Closes the menu when none are left.
func _offer_upgrades() -> void:
	while run_state.pending_level_ups > 0 and not run_state.ended:
		offered = UpgradeManager.offers(run_state)
		if not offered.is_empty():
			choosing_upgrade = true
			get_tree().paused = true
			upgrade_menu.open(offered, run_state.upgrade_stacks)
			return
		run_state.pending_level_ups -= 1
		UpgradeManager.apply_fallback(run_state)
		health_changed.emit(run_state.hp, run_state.max_hp)
	if choosing_upgrade:
		_close_upgrade_menu()


func _close_upgrade_menu() -> void:
	if choosing_upgrade:
		get_tree().paused = false
	choosing_upgrade = false
	offered = []
	upgrade_menu.close()


func _emit_xp() -> void:
	xp_changed.emit(run_state.xp, run_state.xp_to_next(), run_state.level)


func _end_run(result: StringName) -> void:
	run_state.ended = true
	player.stand_still()
	run_state.result = result
	run_state.invuln_left = 0.0
	GateRewards.settle(run_state, gate)
	for message: Array in GateRewards.messages(run_state):
		messages.post(message[0], message[1])
	run_ended.emit(run_state)


func _render() -> void:
	player.show_invulnerability(run_state.invuln_left if run_state.is_invulnerable() else 0.0)
	grid.view_center = camera.position
	hud.set_time(run_state.run_time)
	grid.queue_redraw()
	gems.queue_redraw()
	enemies.queue_redraw()
	allies.queue_redraw()
	projectiles.queue_redraw()
	weapon_fx.state = run_state
	weapon_fx.origin = player.position
	weapon_fx.queue_redraw()

