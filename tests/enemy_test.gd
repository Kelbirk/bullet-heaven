extends SceneTree
## M2 checks: ContentDB lookup, spawning outside the view, caps, closing in, separation,
## recycling onto the spawn ring, swap-remove and the spatial hash. Waves that ramp up their
## spawn rate and cap over time. Sprite enemies: walk frames, phase offsets, facing and the
## attack pose. Enemies unseen from behind hide on the side the hero turns away from.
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
## Ramp check: a 100 s wave from 1/s and 4 alive to 3/s and 20 alive.
const RAMP_END: float = 100.0
const RAMP_RATE: Vector2 = Vector2(1.0, 3.0)
const RAMP_CAP: Vector2i = Vector2i(4, 20)
## Fast enough to fill the cap within the frames the cap check runs.
const RAMP_FILL_RATE: float = 60.0
const RAMP_FILL_FRAMES: int = 120
## Sprite check: an enemy starts here and walks toward targets left of, then straight above, it
## (stepping 1.5 frames, clear of a frame boundary).
const SPRITE_START: Vector2 = Vector2(500.0, 0.0)
const TARGET_LEFT: Vector2 = Vector2(0.0, 0.0)
const TARGET_ABOVE_OFFSET: Vector2 = Vector2(0.0, -300.0)
## How far either side of the viewer the unseen-from-behind check places enemies.
const SIDE_OFFSET: float = 100.0
## Fade time given to the sneak in the fade check, in seconds.
const FADE_TIME: float = 1.0


func _initialize() -> void:
	var t := TestUtils.new("enemy")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	var data: EnemyData = ContentDB.enemy(TEST_ENEMY_ID)
	t.check(data != null, "ContentDB finds test_enemy by id")
	t.check(ContentDB.enemy(&"no_such_enemy") == null, "ContentDB returns null for unknown ids")
	t.check(ContentDB.enemy(TestUtils.BASIC_ENEMY_ID) != null, "the basic enemy exists")
	if data != null:
		_check_spawn_and_cap(t)
		_check_close_in(t)
		_check_separation(t, data)
		_check_recycle(t, data)
		_check_remove(t, data)
	_check_hash(t)
	_check_ramp(t)
	if data != null:
		_check_sprites(t, data)
	_check_attack_pose(t)
	_check_unseen_from_behind(t)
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


func _check_ramp(t: TestUtils) -> void:
	var wave: WaveData = _wave(RAMP_RATE.x, RAMP_CAP.x)[0]
	wave.end_time = RAMP_END
	t.check(wave.rate_at(RAMP_END * 0.5) == RAMP_RATE.x and wave.cap_at(RAMP_END) == RAMP_CAP.x,
		"a wave with no end values does not ramp")
	wave.end_spawns_per_second = RAMP_RATE.y
	wave.end_max_alive = RAMP_CAP.y
	t.check_near(wave.rate_at(0.0), RAMP_RATE.x, 0.001, "a ramp starts at spawns_per_second")
	t.check_near(wave.rate_at(RAMP_END * 0.5), (RAMP_RATE.x + RAMP_RATE.y) * 0.5, 0.001,
		"halfway through, the rate is halfway up")
	t.check_near(wave.rate_at(RAMP_END), RAMP_RATE.y, 0.001, "it ends at end_spawns_per_second")
	t.check(wave.cap_at(0.0) == RAMP_CAP.x and wave.cap_at(RAMP_END) == RAMP_CAP.y
		and wave.cap_at(RAMP_END * 0.5) == (RAMP_CAP.x + RAMP_CAP.y) / 2,
		"the cap ramps from max_alive to end_max_alive")
	t.check(wave.peak_cap() == RAMP_CAP.y, "peak_cap is the larger cap")
	wave.spawns_per_second = RAMP_FILL_RATE
	wave.end_spawns_per_second = RAMP_FILL_RATE
	var schedule: Array[WaveData] = [wave]
	for run_time: float in [0.0, RAMP_END * 0.5]:
		var enemies: EnemyManager = EnemyManager.new()
		var spawner: Spawner = Spawner.new(schedule, SEED)
		for i: int in RAMP_FILL_FRAMES:
			spawner.update(TestUtils.STEP, run_time, Vector2.ZERO, VIEW_SIZE, enemies)
		t.check(enemies.count() == wave.cap_at(run_time),
			"the spawner fills the cap of the moment (%d at %.0f s)" % [wave.cap_at(run_time), run_time])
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


## The basic enemy walks its sprite loop, faces its goal and keeps the facing when the goal is
## straight above; neighbours are at different points in the loop; spriteless types draw circles.
func _check_sprites(t: TestUtils, plain: EnemyData) -> void:
	var basic: EnemyData = ContentDB.enemy(TestUtils.BASIC_ENEMY_ID)
	t.check(basic.sprite_frames != null, "the basic enemy has a walk animation")
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(basic, SPRITE_START)
	enemies.spawn(basic, SPRITE_START)
	enemies.spawn(plain, SPRITE_START)
	t.check(enemies.frame_texture(2) == null, "a type without sprite_frames has no frame")
	t.check(enemies.frame_texture(0) != enemies.frame_texture(1), "neighbours start at different frames")
	var first: Texture2D = enemies.frame_texture(0)
	var frame_time: float = 1.5 / basic.sprite_frames.get_animation_speed(basic.animation)
	t.check(enemies.facing_left[0] == 0, "a new enemy faces right")
	enemies.step(frame_time, TARGET_LEFT)
	t.check(enemies.frame_texture(0) != first, "stepping moves the walk loop on")
	t.check(enemies.facing_left[0] == 1, "an enemy faces a goal on its left")
	enemies.step(TestUtils.STEP, enemies.positions[0] + TARGET_ABOVE_OFFSET)
	t.check(enemies.facing_left[0] == 1, "a goal straight above keeps the facing")
	enemies.remove(0)
	t.check(enemies.facing_left.size() == enemies.count(), "remove shrinks the facing array")
	enemies.free()


## A type with an attack animation shows it through a wind-up and the attack, and walks again
## after; a type without one keeps walking while it attacks.
func _check_attack_pose(t: TestUtils) -> void:
	var walk: Texture2D = PlaceholderTexture2D.new()
	var pose: Texture2D = PlaceholderTexture2D.new()
	var posed: EnemyData = EnemyData.new()
	posed.id = &"posed"
	posed.sprite_frames = SpriteFrames.new()
	posed.sprite_frames.add_animation(posed.animation)
	posed.sprite_frames.add_frame(posed.animation, walk)
	posed.sprite_frames.add_animation(posed.attack_animation)
	posed.sprite_frames.add_frame(posed.attack_animation, pose)
	var unposed: EnemyData = EnemyData.new()
	unposed.id = &"unposed"
	unposed.sprite_frames = SpriteFrames.new()
	unposed.sprite_frames.add_animation(unposed.animation)
	unposed.sprite_frames.add_frame(unposed.animation, walk)
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(posed, SPRITE_START)
	enemies.spawn(unposed, SPRITE_START)
	t.check(enemies.frame_texture(0) == walk, "a walking enemy shows its walk")
	for state: EnemyBehaviors.State in [EnemyBehaviors.State.WIND_UP, EnemyBehaviors.State.ATTACK]:
		enemies.state[0] = state
		enemies.state[1] = state
		t.check(enemies.frame_texture(0) == pose, "state %d shows the attack pose" % state)
		t.check(enemies.frame_texture(1) == walk, "state %d without an attack pose walks" % state)
	enemies.state[0] = EnemyBehaviors.State.WALK
	t.check(enemies.frame_texture(0) == walk, "the walk comes back after the attack")
	enemies.free()


## An unseen_from_behind enemy hides only while it is on the side the viewer faces away from;
## other types always show.
func _check_unseen_from_behind(t: TestUtils) -> void:
	var sneak: EnemyData = EnemyData.new()
	sneak.id = &"sneak"
	sneak.unseen_from_behind = true
	var plain: EnemyData = EnemyData.new()
	plain.id = &"plain"
	var enemies: EnemyManager = EnemyManager.new()
	enemies.viewer_x = SPRITE_START.x
	var right: Vector2 = SPRITE_START + Vector2.RIGHT * SIDE_OFFSET
	var left: Vector2 = SPRITE_START + Vector2.LEFT * SIDE_OFFSET
	var sneak_right: int = enemies.spawn(sneak, right)
	var sneak_left: int = enemies.spawn(sneak, left)
	var plain_right: int = enemies.spawn(plain, right)
	var plain_left: int = enemies.spawn(plain, left)
	enemies.viewer_faces_left = false
	t.check(not enemies.is_hidden(sneak_right), "facing right shows a sneak to the right")
	t.check(enemies.is_hidden(sneak_left), "facing right hides a sneak to the left")
	enemies.viewer_faces_left = true
	t.check(enemies.is_hidden(sneak_right), "facing left hides a sneak to the right")
	t.check(not enemies.is_hidden(sneak_left), "facing left shows a sneak to the left")
	for row: int in [plain_right, plain_left]:
		for faces_left: bool in [false, true]:
			enemies.viewer_faces_left = faces_left
			t.check(not enemies.is_hidden(row), "a plain enemy always shows")
	enemies.positions[sneak_right].x = enemies.viewer_x
	t.check(not enemies.is_hidden(sneak_right), "a sneak level with the viewer shows")
	enemies.free()
	_check_fade(t, sneak)


## A sneak behind the viewer fades out over fade_time, then back in at the same rate, from
## wherever it had reached; one spawned behind starts unseen.
func _check_fade(t: TestUtils, sneak: EnemyData) -> void:
	sneak.speed = 0.0
	sneak.fade_time = FADE_TIME
	var enemies: EnemyManager = EnemyManager.new()
	enemies.viewer_x = SPRITE_START.x
	var target: Vector2 = SPRITE_START + Vector2.RIGHT * SIDE_OFFSET
	var row: int = enemies.spawn(sneak, target)
	t.check(is_equal_approx(enemies.visibility[row], 1.0), "a sneak spawned ahead starts seen")
	enemies.viewer_faces_left = true
	enemies.step(FADE_TIME * 0.5, target)
	t.check(is_equal_approx(enemies.visibility[row], 0.5), "half the fade time fades half out")
	enemies.viewer_faces_left = false
	enemies.step(FADE_TIME * 0.25, target)
	t.check(is_equal_approx(enemies.visibility[row], 0.75), "turning back fades in from there")
	enemies.viewer_faces_left = true
	enemies.step(FADE_TIME, target)
	t.check(is_zero_approx(enemies.visibility[row]), "a full fade time leaves it unseen")
	enemies.step(FADE_TIME, target)
	t.check(is_zero_approx(enemies.visibility[row]), "it stays unseen while behind")
	var behind: int = enemies.spawn(sneak, target)
	t.check(is_zero_approx(enemies.visibility[behind]), "a sneak spawned behind starts unseen")
	enemies.free()
