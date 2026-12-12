extends SceneTree
## M3 checks: contact damage once per invulnerability window, every touching enemy counts,
## no damage just out of reach, health bar, death ends the run once and freezes it, and
## restart gives a fresh RunState.
## Run: godot --headless --path . --script tests/damage_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_ENEMY_ID: StringName = &"test_enemy"
## Steps in one invulnerability window at the fixed step.
const WINDOW_FRAMES: int = roundi(RunState.INVULN_TIME / TestUtils.STEP)
## Continuous contact long enough for several windows (but not death).
const CONTACT_FRAMES: int = 180
const CROWD_SIZE: int = 3
## Starting HP for the death check: two hits from one test enemy, the second overshooting 0.
const LOW_HP: float = 7.0
const DEATH_MAX_FRAMES: int = 600
const FROZEN_FRAMES: int = 60
## Distance past (or short of) the combined radii in the reach checks.
const REACH_SLACK: float = 0.5

var health_events: Array[float] = []
var ended_events: Array[RunState] = []


func _initialize() -> void:
	var t := TestUtils.new("damage")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	var data: EnemyData = ContentDB.enemy(TEST_ENEMY_ID)
	t.check(data != null, "test_enemy loads")
	_check_run_state(t)
	if data != null:
		_check_reach(t, data)
		var game: Game = t.load_game(self)
		if game != null:
			await process_frame  # let _ready run before stepping
			game.health_changed.connect(func(hp: float, _max_hp: float) -> void: health_events.append(hp))
			game.run_ended.connect(func(state: RunState) -> void: ended_events.append(state))
			_check_window(t, game, data)
			_check_crowd(t, game, data)
			_check_death(t, game, data)
			_check_restart(t, game)
	t.finish(self)


## A run with no waves or weapons and the player standing still at the origin.
func _fresh(game: Game) -> void:
	TestUtils.release_all()
	health_events.clear()
	ended_events.clear()
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)


func _check_run_state(t: TestUtils) -> void:
	var state: RunState = RunState.new()
	t.check(state.hp == 50.0 and state.max_hp == 50.0, "a run starts at 50 max HP")
	t.check(state.take_damage(10.0), "a first hit lands")
	t.check(not state.take_damage(10.0), "a second hit inside the window is ignored")
	t.check(state.hp == 40.0, "only the first hit lowered HP")
	state.tick(RunState.INVULN_TIME)
	t.check(state.take_damage(100.0) and state.hp == 0.0, "after the window a hit lands; HP stops at 0")


func _check_reach(t: TestUtils, data: EnemyData) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	var reach: float = Player.RADIUS + data.radius
	enemies.spawn(data, Vector2(reach + REACH_SLACK, 0.0))
	enemies.step(0.0, Vector2.ZERO)  # zero delta: nothing moves, the hash is rebuilt
	t.check(enemies.touching_damage(Vector2.ZERO, Player.RADIUS) == 0.0,
		"an enemy just beyond the combined radii does no damage")
	enemies.positions[0] = Vector2(0.0, reach - REACH_SLACK)
	enemies.step(0.0, Vector2.ZERO)
	t.check(enemies.touching_damage(Vector2.ZERO, Player.RADIUS) == data.contact_damage,
		"an enemy just inside the combined radii does its contact_damage")
	enemies.free()


func _check_window(t: TestUtils, game: Game, data: EnemyData) -> void:
	_fresh(game)
	t.check(health_events.size() == 1 and health_events[0] == RunState.BASE_MAX_HP,
		"start_run reports full health")
	health_events.clear()
	game.enemies.spawn(data, game.player.position)
	var hit_frames: Array[int] = []
	var last_hp: float = game.run_state.hp
	var right_amount: bool = true
	for f: int in CONTACT_FRAMES:
		game.step(TestUtils.STEP)
		if game.run_state.hp < last_hp:
			hit_frames.append(f)
			right_amount = right_amount and is_equal_approx(last_hp - game.run_state.hp, data.contact_damage)
			last_hp = game.run_state.hp
	var expected_hits: int = ceili(float(CONTACT_FRAMES) / WINDOW_FRAMES)
	t.check(hit_frames.size() == expected_hits,
		"constant contact hits once per window (%d hits, expected %d)" % [hit_frames.size(), expected_hits])
	t.check(not hit_frames.is_empty() and hit_frames[0] == 0, "the first touch hits at once")
	var even: bool = true
	for i: int in range(1, hit_frames.size()):
		even = even and hit_frames[i] - hit_frames[i - 1] == WINDOW_FRAMES
	t.check(even, "hits are exactly one window apart (frames %s)" % [hit_frames])
	t.check(right_amount, "each hit takes the enemy's contact_damage")
	t.check(health_events.size() == hit_frames.size(), "health_changed fires once per hit")
	var bar: HealthBar = game.player.health_bar
	t.check(bar.hp == game.run_state.hp and bar.max_hp == game.run_state.max_hp,
		"the health bar follows HP")
	t.check_near(bar.fraction(), game.run_state.hp / game.run_state.max_hp, 0.0001,
		"the bar fills by the share of HP left")
	t.check(bar.width == Player.RADIUS * 2.0, "the health bar is as wide as the player")
	t.check(bar.position.y > Player.RADIUS, "the health bar sits under the player")


func _check_crowd(t: TestUtils, game: Game, data: EnemyData) -> void:
	_fresh(game)
	for i: int in CROWD_SIZE:
		game.enemies.spawn(data, game.player.position)
	game.step(TestUtils.STEP)
	var per_hit: float = data.contact_damage * CROWD_SIZE
	t.check_near(game.run_state.max_hp - game.run_state.hp, per_hit, 0.001,
		"every touching enemy's contact_damage counts")
	t.check(game.run_state.is_invulnerable(), "the player is invulnerable after a hit")
	var min_alpha: float = 1.0
	for f: int in WINDOW_FRAMES - 1:
		game.step(TestUtils.STEP)
		min_alpha = minf(min_alpha, game.player.animation.modulate.a)
		t.check(game.player.health_bar.modulate.a == 1.0 and game.player.modulate.a == 1.0,
			"the health bar does not blink")
	t.check(min_alpha < 1.0, "the player blinks while invulnerable")
	t.check_near(game.run_state.max_hp - game.run_state.hp, per_hit, 0.001,
		"a crowd still hits only once per window")
	game.step(TestUtils.STEP)
	t.check_near(game.run_state.max_hp - game.run_state.hp, per_hit * 2.0, 0.001,
		"the crowd hits again when the window ends")


func _check_death(t: TestUtils, game: Game, data: EnemyData) -> void:
	_fresh(game)
	game.run_state.hp = LOW_HP
	game.enemies.spawn(data, game.player.position)
	var frames: int = 0
	while not game.run_state.ended and frames < DEATH_MAX_FRAMES:
		game.step(TestUtils.STEP)
		frames += 1
	t.check(game.run_state.ended, "the run ends at 0 HP")
	t.check(game.run_state.hp == 0.0, "HP stops at 0, not below")
	t.check(game.run_state.result == GateRewards.RESULT_DEATH, "the result is death")
	t.check(ended_events.size() == 1 and ended_events[0] == game.run_state,
		"run_ended fires once with the run's state")
	t.check(game.results_panel.visible, "the results panel shows on death")
	var time: float = game.run_state.run_time
	var frame: int = game.run_state.frame
	var where: PackedVector2Array = game.enemies.positions.duplicate()
	TestUtils.step_game(game, FROZEN_FRAMES)
	t.check(game.run_state.run_time == time and game.run_state.frame == frame,
		"the timer stops after death")
	t.check(game.enemies.positions == where, "enemies stop after death")
	t.check(ended_events.size() == 1, "run_ended does not fire again")


func _check_restart(t: TestUtils, game: Game) -> void:
	var old: RunState = game.run_state
	game.player.position = Vector2(100.0, 50.0)
	health_events.clear()
	game.results_panel.restart_button.pressed.emit()
	var state: RunState = game.run_state
	t.check(state != old, "restart makes a new RunState")
	t.check(state.hp == state.max_hp and state.max_hp == RunState.BASE_MAX_HP, "restart is at full HP")
	t.check(state.run_time == 0.0 and state.frame == 0 and not state.ended
		and not state.is_invulnerable(), "restart resets time, frame and run status")
	t.check(game.enemies.count() == 0, "restart clears the enemies")
	t.check(game.projectiles.count() == 0, "restart clears the projectiles")
	t.check(state.weapons == [RunState.START_WEAPON_ID] and state.kills == 0,
		"restart starts with only the starting weapon and no kills")
	t.check(game.player.position == Vector2.ZERO and game.camera.position == Vector2.ZERO,
		"restart puts the player and camera at the origin")
	t.check(not game.results_panel.visible, "restart hides the results panel")
	t.check(health_events.size() == 1 and health_events[0] == RunState.BASE_MAX_HP
		and game.player.health_bar.hp == state.hp, "restart refills the health bar")
	t.check(game.player.animation.modulate.a == 1.0, "restart leaves the player fully visible")
	TestUtils.step_game(game, 1)
	t.check(state.frame == 1, "the new run steps")
