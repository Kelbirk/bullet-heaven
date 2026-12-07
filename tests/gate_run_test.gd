extends SceneTree
## M13's scripted full run (docs/design.md, milestone 6): plays the bandit camp gate for its
## whole duration and a stretch of the boss fight with scripted movement, an invulnerable player
## and the first card picked at every level-up. Checks that every wave's enemy type appears and
## stays under its cap, that the screen stays under the enemy ceiling, that chargers and
## shooters wind up, that hostile shots fly, and that the boss spawns when the duration is up.
## Prints the average step time.
## Run: godot --headless --path . --script tests/gate_run_test.gd

const GATE_ID: StringName = &"bandit_camp_e"
## Seconds played past the gate's duration, into the boss fight.
const BOSS_FIGHT_SECONDS: float = 30.0
## The performance ceiling on enemies alive at once (docs/design.md, "Goals and scope").
const ENEMY_CEILING: int = 150
## Scripted movement: walks a square, turning every LEG_SECONDS.
const LEG_SECONDS: float = 3.0
const LEGS: Array[StringName] = [&"move_right", &"move_down", &"move_left", &"move_up"]
const SAFE_SECONDS: float = 1.0e6
const USEC_PER_MSEC: float = 1000.0


func _initialize() -> void:
	var t := TestUtils.new("gate_run")
	ContentDB.ensure_loaded()
	var gate: GateData = ContentDB.gate(GATE_ID)
	t.check(gate != null, "the bandit camp gate loads")
	var game: Game = t.load_game(self)
	if game != null and gate != null:
		await process_frame  # let _ready run before stepping
		_check_full_run(t, game, gate)
		TestUtils.release_all()
		game.queue_free()
		await process_frame
	t.finish(self)


func _check_full_run(t: TestUtils, game: Game, gate: GateData) -> void:
	game.use_gate(gate)
	game.start_run()
	game.run_state.invuln_left = SAFE_SECONDS
	var caps: Dictionary[StringName, int] = _caps(gate)
	var peaks: Dictionary[StringName, int] = {}
	var wind_ups: Dictionary[EnemyData.Behavior, bool] = {}
	var peak_total: int = 0
	var saw_shot: bool = false
	var boss_time: float = -1.0
	var frames: int = ceili((gate.duration + BOSS_FIGHT_SECONDS) / TestUtils.STEP)
	var started: int = Time.get_ticks_usec()
	for frame: int in frames:
		_steer(frame)
		if game.choosing_upgrade:
			game.choose_upgrade(game.offered[0].id)
		game.step(TestUtils.STEP)
		if game.run_state.ended:
			break
		if boss_time < 0.0 and game.run_state.boss_spawned:
			boss_time = game.run_state.run_time
		peak_total = maxi(peak_total, game.enemies.count())
		saw_shot = saw_shot or game.projectiles.hostile_count() > 0
		for id: StringName in caps:
			peaks[id] = maxi(peaks.get(id, 0), game.enemies.count_of(id))
		for i: int in game.enemies.count():
			if game.enemies.state[i] == EnemyBehaviors.State.WIND_UP:
				wind_ups[game.enemies.data_at(i).behavior] = true
	var elapsed_ms: float = (Time.get_ticks_usec() - started) / USEC_PER_MSEC
	print("gate_run: %d steps, %.3f ms per step, peak %d enemies, %d kills, Lv.%d" % [
		game.run_state.frame, elapsed_ms / maxi(game.run_state.frame, 1), peak_total,
		game.run_state.kills, game.run_state.level])
	t.check(game.run_state.run_time >= gate.duration, "the run reaches the gate's duration")
	t.check(game.run_state.result != GateRewards.RESULT_DEATH, "the invulnerable player never dies")
	t.check(boss_time >= gate.duration and boss_time < gate.duration + TestUtils.STEP * 2.0,
		"the boss spawns when the duration is up (at %.2f s)" % boss_time)
	for id: StringName in caps:
		t.check(peaks.get(id, 0) > 0, "%s appears" % id)
		t.check(peaks.get(id, 0) <= caps[id], "%s stays under its cap (peak %d of %d)"
			% [id, peaks.get(id, 0), caps[id]])
	t.check(peak_total <= ENEMY_CEILING, "at most %d enemies at once (peak %d)"
		% [ENEMY_CEILING, peak_total])
	t.check(wind_ups.has(EnemyData.Behavior.CHARGER), "chargers wind up their dashes")
	t.check(wind_ups.has(EnemyData.Behavior.RANGED), "shooters wind up their shots")
	t.check(saw_shot, "hostile shots fly")


## Each enemy type's cap: its largest wave max_alive, plus one for the boss.
func _caps(gate: GateData) -> Dictionary[StringName, int]:
	var caps: Dictionary[StringName, int] = {}
	for wave: WaveData in gate.waves:
		caps[wave.enemy_id] = maxi(caps.get(wave.enemy_id, 0), wave.peak_cap())
	caps[gate.boss_id] = caps.get(gate.boss_id, 0) + 1
	return caps


## Holds the movement key for this frame's leg of the square.
func _steer(frame: int) -> void:
	var leg: int = floori(frame * TestUtils.STEP / LEG_SECONDS) % LEGS.size()
	for k: int in LEGS.size():
		if k == leg:
			Input.action_press(LEGS[k])
		else:
			Input.action_release(LEGS[k])
