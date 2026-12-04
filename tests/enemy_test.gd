extends SceneTree
## M2 checks: ContentDB lookup, spawning outside the view, caps, closing in, separation,
## recycling onto the spawn ring, swap-remove and the spatial hash.
## Run: godot --headless --path . --script tests/enemy_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_ENEMY_ID: StringName = &"test_enemy"
const VIEW_SIZE: Vector2 = Vector2(1280.0, 720.0)
const SEED: int = 7
## Fast schedule so the cap is reached in a few seconds.
const CAP_SPAWNS_PER_SECOND: float = 20.0
const CAP_MAX_ALIVE: int = 25
const CAP_FRAMES: int = 600
const CLOSE_IN_SPAWNS: int = 10
const CLOSE_IN_SECONDS: int = 4
const SEPARATION_FRAMES: int = 30


func _initialize() -> void:
	var t := TestUtils.new("enemy")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	var data: EnemyData = ContentDB.enemy(TEST_ENEMY_ID)
	t.check(data != null, "ContentDB finds test_enemy by id")
	t.check(ContentDB.enemy(&"no_such_enemy") == null, "ContentDB returns null for unknown ids")
	t.check(ContentDB.enemy(Game.PLACEHOLDER_ENEMY_ID) != null, "the placeholder wave's enemy exists")
	if data != null:
		_check_spawn_and_cap(t)
		_check_close_in(t)
		_check_separation(t, data)
		_check_recycle(t, data)
		_check_remove(t, data)
	_check_hash(t)
	t.finish(self)


func _wave(spawns_per_second: float, max_alive: int) -> Array[WaveData]:
	var wave: WaveData = WaveData.new()
	wave.start_time = 0.0
	wave.end_time = 1000.0
	wave.enemy_id = TEST_ENEMY_ID
	wave.spawns_per_second = spawns_per_second
	wave.max_alive = max_alive
	return [wave]


func _check_spawn_and_cap(t: TestUtils) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	var spawner: Spawner = Spawner.new(_wave(CAP_SPAWNS_PER_SECOND, CAP_MAX_ALIVE), SEED)
	var view: Rect2 = Rect2(-VIEW_SIZE * 0.5, VIEW_SIZE)
	var peak: int = 0
	var all_outside: bool = true
	var run_time: float = 0.0
	for i: int in CAP_FRAMES:
		run_time += TestUtils.STEP
		var before: int = enemies.count()
		spawner.update(TestUtils.STEP, run_time, Vector2.ZERO, VIEW_SIZE, enemies)
		for k: int in range(before, enemies.count()):
			all_outside = all_outside and not view.has_point(enemies.positions[k])
		enemies.step(TestUtils.STEP, Vector2.ZERO)
		peak = maxi(peak, enemies.count())
	t.check(all_outside, "every enemy spawns outside the camera view")
	t.check(peak == CAP_MAX_ALIVE, "count reaches max_alive and never exceeds it (peak %d)" % peak)
	t.check(enemies.count_of(TEST_ENEMY_ID) == enemies.count(), "count_of tracks the living rows")
	enemies.free()


func _check_close_in(t: TestUtils) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	var spawner: Spawner = Spawner.new(_wave(CLOSE_IN_SPAWNS * 60.0, CLOSE_IN_SPAWNS), SEED)
	spawner.update(TestUtils.STEP, TestUtils.STEP, Vector2.ZERO, VIEW_SIZE, enemies)
	t.check(enemies.count() == CLOSE_IN_SPAWNS, "a burst wave spawns its max_alive at once")
	var last: float = _mean_distance(enemies)
	var shrinking: bool = true
	for s: int in CLOSE_IN_SECONDS:
		for f: int in 60:
			enemies.step(TestUtils.STEP, Vector2.ZERO)
		var now: float = _mean_distance(enemies)
		shrinking = shrinking and now < last
		last = now
	t.check(shrinking, "mean distance to a standing player shrinks every second")
	enemies.free()


func _mean_distance(enemies: EnemyManager) -> float:
	var total: float = 0.0
	for p: Vector2 in enemies.positions:
		total += p.length()
	return total / enemies.count()


func _check_separation(t: TestUtils, data: EnemyData) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	# Both chase a distant point, so chase moves them equally and only separation splits them.
	var target: Vector2 = Vector2(5000.0, 0.0)
	enemies.spawn(data, Vector2.ZERO)
	enemies.spawn(data, Vector2.ZERO)
	for f: int in SEPARATION_FRAMES:
		enemies.step(TestUtils.STEP, target)
	var gap: float = enemies.positions[0].distance_to(enemies.positions[1])
	t.check_near(gap, data.radius * 2.0, 1.0, "two enemies on one point separate to touching")
	enemies.free()


func _check_recycle(t: TestUtils, data: EnemyData) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	var spawner: Spawner = Spawner.new([], SEED)
	var center: Vector2 = Vector2(300.0, -200.0)
	var radius: float = Spawner.spawn_radius(VIEW_SIZE)
	enemies.spawn(data, center + Vector2(radius * 3.0, 0.0))
	enemies.spawn(data, center + Vector2(radius * 0.5, 0.0))
	spawner.update(TestUtils.STEP, 1.0, center, VIEW_SIZE, enemies)
	t.check_near(enemies.positions[0].distance_to(center), radius, 0.01,
		"an enemy left beyond the ring is moved back onto it")
	t.check(enemies.positions[1] == center + Vector2(radius * 0.5, 0.0),
		"an enemy inside the ring is left alone")
	enemies.free()


func _check_remove(t: TestUtils, data: EnemyData) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	for i: int in 3:
		enemies.spawn(data, Vector2(i, 0.0))
	enemies.hp[2] = 1.0
	enemies.remove(0)
	t.check(enemies.count() == 2 and enemies.hp.size() == 2 and enemies.type_index.size() == 2,
		"remove shrinks every array")
	t.check(enemies.positions[0] == Vector2(2.0, 0.0) and enemies.hp[0] == 1.0,
		"remove moves the last row into the gap")
	t.check(enemies.count_of(TEST_ENEMY_ID) == 2, "remove updates count_of")
	enemies.free()


func _check_hash(t: TestUtils) -> void:
	var hash: SpatialHash = SpatialHash.new()
	hash.clear(3)
	hash.insert(0, Vector2(10.0, 10.0))
	hash.insert(1, Vector2(-20.0, 30.0))
	hash.insert(2, Vector2(1000.0, 1000.0))
	var found: PackedInt32Array = hash.query(Vector2.ZERO, 40.0)
	t.check(0 in found and 1 in found, "hash query finds nearby indexes, across negative cells")
	t.check(not (2 in found), "hash query skips distant indexes")
