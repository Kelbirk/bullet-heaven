extends SceneTree
## Performance benchmark (docs/design.md, "Testing"): plays main.tscn at the performance ceiling,
## 150 enemies and 100 projectiles, topped back up before every step, and fails if the average
## or 99th-percentile step time, or the average frame time, goes over its budget.
## The hero has every weapon, never dies and takes the first upgrade offered, and walks a square
## so the crowd and camera move. Kills, gems, corpses, allies and archer shots all happen, so
## every system in the step runs. A second pass at STRESS_FACTOR times the ceiling checks how the
## cost grows: about linear is healthy, and MAX_GROWTH catches a system that turned quadratic
## (say, one that lost its spatial hash) long before it would break an absolute budget.
## Frame time is one engine frame: step(), the managers' _draw() calls and the engine's own
## work. Headless there is no GPU, so it measures building the draw commands, not raster cost.
## Budgets are for this dev machine and leave about 4x headroom inside a 60 FPS frame for a
## mid-range laptop and its GPU.
## Run: godot --headless --path . --script tests/bench.gd (tests/run_all.sh runs it last and shows
## its numbers).

## Enemy types the crowd is drawn from, evenly (the boss is left out).
const ENEMY_IDS: Array[StringName] = [&"bandit_thug", &"bandit_cutthroat", &"bandit_archer",
	&"bandit_brute"]
## Weapons added to the starting one.
const EXTRA_WEAPON_IDS: Array[StringName] = [&"orbit_blades", &"arcane_pulse", &"raise_dead",
	&"chain_lightning", &"heavens_hammer"]
const TARGET_ENEMIES: int = 150
const TARGET_PROJECTILES: int = 100
const STRESS_FACTOR: int = 2
const WARMUP_FRAMES: int = 120
const MEASURE_FRAMES: int = 600
const SEED: int = 1
## The first crowd stands in a disc this wide around the hero, on screen; top-ups arrive on the
## spawn ring like the spawner's.
const FILL_RADIUS: float = 340.0
## Topped-up shots: player bolts fanned out from the hero by the golden angle.
const SHOT_SPEED: float = 300.0
const SHOT_DAMAGE: float = 4.0
const SHOT_RADIUS: float = 4.0
const SHOT_LIFETIME: float = 1.5
const SHOT_COLOR: Color = Color(0.6, 0.8, 1.0, 1.0)
const GOLDEN_ANGLE: float = 2.39996
## The hero walks each side of the square for this many frames.
const SIDE_FRAMES: int = 90
const WALK: Array[StringName] = [&"move_right", &"move_down", &"move_left", &"move_up"]
## Budgets in milliseconds; a 60 FPS frame is 16.7 ms.
const STEP_AVG_BUDGET_MS: float = 2.5
const STEP_P99_BUDGET_MS: float = 5.0
const FRAME_AVG_BUDGET_MS: float = 4.0
## Most the average step or frame may grow from the ceiling to the stress pass. Linear growth
## measures 2.0-2.2x at STRESS_FACTOR 2; one per-enemy loop over every enemy measured 2.8x.
const MAX_GROWTH: float = 2.5
const P99: float = 0.99
const USEC_PER_MS: float = 1000.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _types: Array[EnemyData] = []
var _shots_fired: int = 0


func _initialize() -> void:
	var t := TestUtils.new("bench")
	TestUtils.skip_opening()
	# Headless, Godot sleeps about 7 ms a frame since nothing is drawn to a screen; that would hide
	# the frame cost.
	OS.low_processor_usage_mode_sleep_usec = 0
	_rng.seed = SEED
	for id: StringName in ENEMY_IDS:
		var data: EnemyData = ContentDB.enemy(id)
		t.check(data != null, "enemy %s exists" % id)
		if data != null:
			_types.append(data)
	var game: Game = t.load_game(self)
	if game == null or _types.is_empty():
		t.finish(self)
		return
	await process_frame
	_start(game)
	var seen: Dictionary[StringName, bool] = {}
	var ceiling: Dictionary = await _measure(game, TARGET_ENEMIES, TARGET_PROJECTILES, seen)
	_report("ceiling", TARGET_ENEMIES, TARGET_PROJECTILES, ceiling)
	t.check(ceiling.step_avg <= STEP_AVG_BUDGET_MS, "average step %.2f ms is within %.2f ms"
		% [ceiling.step_avg, STEP_AVG_BUDGET_MS])
	t.check(ceiling.step_p99 <= STEP_P99_BUDGET_MS, "99th-percentile step %.2f ms is within %.2f ms"
		% [ceiling.step_p99, STEP_P99_BUDGET_MS])
	t.check(ceiling.frame_avg <= FRAME_AVG_BUDGET_MS, "average frame %.2f ms is within %.2f ms"
		% [ceiling.frame_avg, FRAME_AVG_BUDGET_MS])
	for what: StringName in [&"kills", &"gems", &"allies", &"hostile shots", &"level-ups"]:
		t.check(seen.has(what), "the benchmark exercised %s" % what)
	_start(game)
	var stress: Dictionary = await _measure(game, TARGET_ENEMIES * STRESS_FACTOR,
		TARGET_PROJECTILES * STRESS_FACTOR, seen)
	_report("stress x%d" % STRESS_FACTOR, TARGET_ENEMIES * STRESS_FACTOR,
		TARGET_PROJECTILES * STRESS_FACTOR, stress)
	var step_growth: float = stress.step_avg / ceiling.step_avg
	var frame_growth: float = stress.frame_avg / ceiling.frame_avg
	print("bench: stress / ceiling step %.1fx, frame %.1fx (load %dx)"
		% [step_growth, frame_growth, STRESS_FACTOR])
	t.check(step_growth <= MAX_GROWTH, "step time grows %.2fx for %dx the load, within %.1fx"
		% [step_growth, STRESS_FACTOR, MAX_GROWTH])
	t.check(frame_growth <= MAX_GROWTH, "frame time grows %.2fx for %dx the load, within %.1fx"
		% [frame_growth, STRESS_FACTOR, MAX_GROWTH])
	TestUtils.release_all()
	t.finish(self)


## A fresh run with no waves or boss, every weapon, the hero at the origin.
func _start(game: Game) -> void:
	game.schedule = []
	game.start_run()
	game.run_state.boss_spawned = true
	for id: StringName in EXTRA_WEAPON_IDS:
		game.run_state.add_weapon(id)
	_shots_fired = 0


## Warms up, then steps MEASURE_FRAMES frames at the given population. Returns step_avg,
## step_p99 and frame_avg in ms, and marks in seen which systems had work.
func _measure(game: Game, enemy_target: int, shot_target: int,
		seen: Dictionary[StringName, bool]) -> Dictionary:
	for i: int in enemy_target:
		var spot: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * FILL_RADIUS * sqrt(_rng.randf())
		game.enemies.spawn(_types[i % _types.size()], game.player.position + spot)
	var steps: PackedFloat64Array = []
	var frames: PackedFloat64Array = []
	var level: int = game.run_state.level
	var last_frame: int = Time.get_ticks_usec()
	for f: int in WARMUP_FRAMES + MEASURE_FRAMES:
		_walk(f)
		_top_up(game, enemy_target, shot_target)
		_keep_running(game)
		var before: int = Time.get_ticks_usec()
		game.step(TestUtils.STEP)
		var after: int = Time.get_ticks_usec()
		await process_frame  # the rest of this engine frame: every queued _draw() and the engine
		var now: int = Time.get_ticks_usec()
		if f >= WARMUP_FRAMES:
			steps.append((after - before) / USEC_PER_MS)
			frames.append((now - last_frame) / USEC_PER_MS)
		last_frame = now
		_note(game, seen, level)
	steps.sort()
	return {
		step_avg = _mean(steps),
		step_p99 = steps[ceili(steps.size() * P99) - 1],
		frame_avg = _mean(frames),
	}


func _walk(frame: int) -> void:
	TestUtils.release_all()
	TestUtils.hold([WALK[(frame / SIDE_FRAMES) % WALK.size()]])


## Brings enemies back up to enemy_target on the spawn ring and player shots up to shot_target.
func _top_up(game: Game, enemy_target: int, shot_target: int) -> void:
	var ring: float = Spawner.spawn_radius(game.get_viewport_rect().size)
	while game.enemies.count() < enemy_target:
		var type: EnemyData = _types[_rng.randi() % _types.size()]
		game.enemies.spawn(type, game.spawner.ring_point(game.player.position, ring))
	var mine: int = game.projectiles.count() - game.projectiles.hostile_count()
	for i: int in maxi(0, shot_target - mine):
		var direction: Vector2 = Vector2.from_angle(_shots_fired * GOLDEN_ANGLE)
		_shots_fired += 1
		game.projectiles.spawn(game.player.position, direction * SHOT_SPEED, SHOT_DAMAGE,
			SHOT_RADIUS, SHOT_LIFETIME, 0, SHOT_COLOR)


## The hero never dies, and a level-up takes the first card so step() keeps running.
func _keep_running(game: Game) -> void:
	game.run_state.hp = game.run_state.max_hp
	if game.choosing_upgrade and not game.offered.is_empty():
		game.choose_upgrade(game.offered[0].id)


func _note(game: Game, seen: Dictionary[StringName, bool], start_level: int) -> void:
	if game.run_state.kills > 0:
		seen[&"kills"] = true
	if game.gems.count() > 0:
		seen[&"gems"] = true
	if game.allies.count() > 0:
		seen[&"allies"] = true
	if game.projectiles.hostile_count() > 0:
		seen[&"hostile shots"] = true
	if game.run_state.level > start_level:
		seen[&"level-ups"] = true


func _report(label: String, enemies: int, shots: int, r: Dictionary) -> void:
	print("bench %s (%d enemies, %d shots): step avg %.2f ms, p99 %.2f ms; frame avg %.2f ms"
		% [label, enemies, shots, r.step_avg, r.step_p99, r.frame_avg])


func _mean(values: PackedFloat64Array) -> float:
	var total: float = 0.0
	for v: float in values:
		total += v
	return total / values.size()
