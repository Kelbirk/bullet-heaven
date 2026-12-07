extends SceneTree
## M9 checks for gates (docs/design.md, "Gates" and "Defaults to tune"): the boss spawns when the
## gate's duration is up and the waves keep spawning; killing it clears the gate. A first clear saves the
## gate's points, the cleared gate, its skill and the rank; a repeat clear gives 1 point, a death
## 1 and leaving through the pause menu 0. Locked gates, the pause menu and the results panel.
## A save that cleared a gate before it had a skill reward gets the skill on load.
## Run: godot --headless --path . --script tests/gate_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_GATE_ID: StringName = &"test_gate"
const LOCKED_GATE_ID: StringName = &"test_gate_locked"
## Invulnerability for runs that must not die: longer than any run here.
const SAFE_SECONDS: float = 1000.0
## Steps run after the boss spawns, to see that the waves keep spawning.
const AFTER_BOSS_FRAMES: int = 120
## Damage that kills any test enemy outright.
const KILL_DAMAGE: float = 1.0e6


func _initialize() -> void:
	var t := TestUtils.new("gate")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	var gate: GateData = ContentDB.gate(TEST_GATE_ID)
	t.check(gate != null, "the test gate loads")
	t.check(not ContentDB.campaign_gate_ids.has(TEST_GATE_ID), "test gates are not campaign gates")
	t.check(not ContentDB.campaign_gates().is_empty()
		and ContentDB.campaign_gates()[0].duration > 0.0, "the first campaign gate has a duration")
	var game: Game = t.load_game(self)
	if game != null and gate != null:
		await process_frame  # let _ready run before stepping
		t.check(game.gate == Meta.state.selected_gate(), "a run plays the selected gate")
		game.use_gate(gate)
		_check_boss_spawn(t, game)
		_check_first_clear(t, game)
		_check_repeat_clear(t, game)
		_check_death(t, game)
		await _check_pause(t, game)
		_check_leave(t, game)
	_check_reward_on_load(t)
	t.finish(self)


## A fresh run of the game's gate that cannot die or shoot, so only the test changes HP.
func _safe_run(game: Game) -> void:
	game.start_run()
	TestUtils.disarm(game)
	game.run_state.invuln_left = SAFE_SECONDS


## Steps until the boss spawns (at most the gate's duration plus one step).
func _step_to_boss(game: Game) -> void:
	var limit: int = ceili(game.gate.duration / TestUtils.STEP) + 1
	for i: int in limit:
		if game.run_state.boss_spawned:
			return
		game.step(TestUtils.STEP)


func _boss_row(game: Game) -> int:
	return game.enemies.uids.find(game.run_state.boss_uid)


## Kills the boss and steps once, which should clear the gate.
func _kill_boss(game: Game) -> void:
	var row: int = _boss_row(game)
	if row >= 0:
		game.enemies.damage(row, KILL_DAMAGE)
	game.step(TestUtils.STEP)


func _check_boss_spawn(t: TestUtils, game: Game) -> void:
	_safe_run(game)
	TestUtils.step_game(game, ceili(game.gate.duration / TestUtils.STEP) - 2)
	t.check(not game.run_state.boss_spawned, "no boss before the gate's duration is up")
	t.check(game.enemies.count_of(&"test_enemy") > 0, "the gate's waves spawn its enemies")
	_step_to_boss(game)
	t.check(game.run_state.boss_spawned and _boss_row(game) >= 0, "the boss spawns when the duration is up")
	t.check(game.enemies.count_of(game.gate.boss_id) == 1, "exactly one boss spawns")
	t.check(game.messages.queue.shown().has(SystemMessages.text(&"boss_spawn")), "the boss spawn is announced")
	var time_before: float = game.run_state.run_time
	for i: int in game.enemies.count():  # clear the minions, so new spawns are not held by the cap
		if i != _boss_row(game):
			game.enemies.damage(i, KILL_DAMAGE)
	game.step(TestUtils.STEP)
	t.check(game.enemies.count_of(&"test_enemy") == 0, "the minions are gone")
	TestUtils.step_game(game, AFTER_BOSS_FRAMES)
	t.check(game.enemies.count_of(&"test_enemy") > 0, "the waves keep spawning after the boss spawns")
	t.check(game.enemies.count_of(game.gate.boss_id) == 1, "the boss spawns only once")
	t.check(game.run_state.run_time > time_before and not game.run_state.ended, "the timer keeps counting")


func _check_first_clear(t: TestUtils, game: Game) -> void:
	var locked: GateData = ContentDB.gate(LOCKED_GATE_ID)
	t.check(not Meta.state.is_gate_available(locked), "a gate whose required gate is not cleared is locked")
	t.check(Meta.state.is_gate_available(game.gate), "a gate that requires nothing is open")
	var points_before: int = Meta.state.unspent_points()
	_safe_run(game)
	_step_to_boss(game)
	_kill_boss(game)
	var s: RunState = game.run_state
	t.check(s.ended and s.result == GateRewards.RESULT_CLEAR, "killing the boss clears the gate")
	t.check(s.first_clear and s.reward_points == game.gate.reward_stat_points,
		"a first clear earns the gate's stat points")
	t.check(Meta.state.unspent_points() == points_before + game.gate.reward_stat_points, "the points are awarded")
	t.check(Meta.state.is_cleared(TEST_GATE_ID), "the gate is recorded as cleared")
	t.check(Meta.state.unlocked_skills().has(game.gate.reward_skill_id), "the gate's skill is unlocked")
	t.check(Meta.state.rank() == String(game.gate.rank) and s.ranked_up, "the rank rises to the gate's rank")
	t.check(Meta.state.is_gate_available(locked), "clearing a gate opens the gates that require it")
	var on_disk: Dictionary = SaveSystem.read(TestUtils.TEST_SAVE_PATH)
	t.check(on_disk["stat_points_unspent"] == points_before + game.gate.reward_stat_points
		and on_disk["cleared_gates"].has(String(TEST_GATE_ID))
		and on_disk["unlocked_skills"].has(String(game.gate.reward_skill_id))
		and on_disk["rank"] == String(game.gate.rank), "the clear and its rewards are saved")
	var panel: ResultsPanel = game.results_panel
	t.check(panel.visible and panel.title_label.text == SystemMessages.text(&"results_clear"),
		"the results panel shows the clear")
	t.check(panel.skill_label.visible, "the results panel shows the unlocked skill")
	var shown: Array[String] = game.messages.queue.shown()
	t.check(shown.has(SystemMessages.text(&"gate_cleared", { "points": s.reward_points })),
		"the clear is announced")
	t.check(shown.has(SystemMessages.text(&"rank_up", { "rank": Meta.state.rank() })), "the rank-up is announced")


func _check_repeat_clear(t: TestUtils, game: Game) -> void:
	var points_before: int = Meta.state.unspent_points()
	var skills_before: int = Meta.state.unlocked_skills().size()
	game.results_panel.restart_button.pressed.emit()
	t.check(game.gate.id == TEST_GATE_ID and not game.run_state.ended, "Restart replays the same gate")
	game.run_state.invuln_left = SAFE_SECONDS
	TestUtils.disarm(game)
	_step_to_boss(game)
	_kill_boss(game)
	var s: RunState = game.run_state
	t.check(s.result == GateRewards.RESULT_CLEAR and not s.first_clear, "a second clear is a repeat clear")
	t.check(s.reward_points == GateRewards.REPEAT_CLEAR_POINTS
		and Meta.state.unspent_points() == points_before + GateRewards.REPEAT_CLEAR_POINTS,
		"a repeat clear earns 1 stat point")
	t.check(s.unlocked_skill == &"" and Meta.state.unlocked_skills().size() == skills_before
		and not s.ranked_up, "a repeat clear unlocks nothing")
	t.check(not game.results_panel.skill_label.visible, "the results panel shows no skill")


func _check_death(t: TestUtils, game: Game) -> void:
	var points_before: int = Meta.state.unspent_points()
	game.start_run()
	TestUtils.disarm(game)
	game.run_state.hp = 1.0
	game.enemies.spawn(ContentDB.enemy(&"test_enemy"), game.player.position)
	game.step(TestUtils.STEP)
	t.check(game.run_state.result == GateRewards.RESULT_DEATH, "dying fails the gate")
	t.check(Meta.state.unspent_points() == points_before + GateRewards.DEATH_POINTS, "a death earns 1 stat point")
	t.check(game.results_panel.title_label.text == SystemMessages.text(&"results_defeat"),
		"the results panel shows the defeat")


func _check_pause(t: TestUtils, game: Game) -> void:
	_safe_run(game)
	var action: InputEventAction = InputEventAction.new()
	action.action = PauseMenu.PAUSE_ACTION
	action.pressed = true
	Input.parse_input_event(action)
	await process_frame
	t.check(game.paused_by_menu and paused and game.pause_menu.visible, "the pause action opens the pause menu")
	var frame: int = game.run_state.frame
	game.step(TestUtils.STEP)
	t.check(game.run_state.frame == frame, "the run does not step while paused")
	game.pause_menu.resume_button.pressed.emit()
	t.check(not game.paused_by_menu and not paused and not game.pause_menu.visible, "Resume closes the menu")
	game.toggle_pause()
	game.toggle_pause()
	t.check(not game.paused_by_menu and not paused, "the pause action closes an open menu")
	game.gems.drop(game.player.position, game.run_state.xp_to_next())
	game.step(TestUtils.STEP)
	game.toggle_pause()
	t.check(game.choosing_upgrade and not game.paused_by_menu, "the pause menu does not open over the upgrade menu")
	game.choose_upgrade(game.offered[0].id)


func _check_leave(t: TestUtils, game: Game) -> void:
	var points_before: int = Meta.state.unspent_points()
	_safe_run(game)
	game.toggle_pause()
	game.pause_menu.leave_button.pressed.emit()
	var s: RunState = game.run_state
	t.check(s.ended and s.result == GateRewards.RESULT_LEAVE, "Leave Gate ends the run as a leave")
	t.check(not paused and not game.pause_menu.visible, "leaving unpauses and closes the menu")
	t.check(s.reward_points == 0 and Meta.state.unspent_points() == points_before, "leaving earns nothing")
	t.check(game.results_panel.visible
		and game.results_panel.title_label.text == SystemMessages.text(&"results_left"),
		"the results panel shows the leave")
	game.toggle_pause()
	t.check(not game.paused_by_menu, "the pause menu does not open once the run has ended")


## A save from an older build: the first campaign gate is cleared but its skill is missing.
## Loading it unlocks the skill, and saving keeps it.
func _check_reward_on_load(t: TestUtils) -> void:
	var gate: GateData = ContentDB.campaign_gates()[0]
	t.check(gate.reward_skill_id != &"", "the first campaign gate rewards a skill (needed below)")
	var old: Dictionary = SaveSystem.defaults()
	old["cleared_gates"] = [String(gate.id)]
	SaveSystem.write(old, Meta.state.save_path)
	Meta.state.load_save()
	t.check(Meta.state.unlocked_skills().has(gate.reward_skill_id),
		"loading a save with a cleared gate unlocks that gate's skill")
	Meta.state.save()
	t.check(SaveSystem.read(Meta.state.save_path)["unlocked_skills"].has(String(gate.reward_skill_id)),
		"the unlock is kept on the next save")
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)
