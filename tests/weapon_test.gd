extends SceneTree
## M4 checks: the starting weapon fires on its cooldown, aims at the nearest enemy (else the
## facing direction), projectiles expire, pierce, one hit per enemy, a kill in the same step
## as a later query, and a scripted run that kills at least MIN_KILLS enemies.
## Run: godot --headless --path . --script tests/weapon_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_ENEMY_ID: StringName = &"test_enemy"
## Scripted run: the player stands still while test enemies spawn around it.
const RUN_SECONDS: int = 30
const RUN_SPAWNS_PER_SECOND: float = 1.0
const RUN_MAX_ALIVE: int = 20
## About half the 23 kills measured when this test was written, so tuning the starting
## weapon a little does not break it.
const MIN_KILLS: int = 12
## Firing window for the cadence check; shorter than the bolt's lifetime, and not a
## multiple of its cooldown, so no shot falls on a float boundary.
const CADENCE_SECONDS: float = 1.0
## Enough HP that no shot in the pierce checks kills.
const TOUGH_HP: float = 1000.0
const LINE_SPACING: float = 40.0
const LINE_SIZE: int = 3
const SHOT_DAMAGE: float = 1.0
const SHOT_RADIUS: float = 4.0
const SHOT_SPEED: float = 300.0
const SLOW_SPEED: float = 10.0
const SHOT_LIFETIME: float = 2.0
const PIERCE_FRAMES: int = 60
const FAN_COUNT: int = 3
const FAR: Vector2 = Vector2(5000.0, 0.0)


func _initialize() -> void:
	var t := TestUtils.new("weapon")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	var bolt: WeaponData = ContentDB.weapon(RunState.START_WEAPON_ID)
	var data: EnemyData = ContentDB.enemy(TEST_ENEMY_ID)
	t.check(bolt != null, "ContentDB finds the starting weapon by id")
	t.check(ContentDB.weapon(&"no_such_weapon") == null, "ContentDB returns null for unknown weapon ids")
	t.check(data != null, "test_enemy loads")
	if bolt != null and data != null:
		_check_aim(t, bolt, data)
		_check_fan(t, bolt)
		_check_lifetime(t, bolt)
		_check_pierce(t, data)
		_check_one_hit_per_enemy(t, data)
		_check_stale_hash(t, data)
		var game: Game = t.load_game(self)
		if game != null:
			await process_frame  # let _ready run before stepping
			_check_cadence(t, game, bolt)
			_check_same_step_kill(t, game, data)
			_check_kill_run(t, game)
	t.finish(self)


func _check_aim(t: TestUtils, bolt: WeaponData, data: EnemyData) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	var facing: Vector2 = Vector2.UP
	t.check(WeaponSystem.aim(bolt, Vector2.ZERO, facing, enemies) == facing,
		"with no enemies a shot goes the facing way")
	enemies.spawn(data, FAR)
	t.check(WeaponSystem.aim(bolt, Vector2.ZERO, facing, enemies) == facing,
		"an enemy out of range is ignored")
	enemies.spawn(data, Vector2(100.0, 100.0))
	enemies.spawn(data, Vector2(-200.0, 0.0))
	t.check(WeaponSystem.aim(bolt, Vector2.ZERO, facing, enemies).is_equal_approx(Vector2.ONE.normalized()),
		"a shot aims at the nearest enemy")
	enemies.damage(1, data.max_hp)
	t.check(WeaponSystem.aim(bolt, Vector2.ZERO, facing, enemies).is_equal_approx(Vector2.LEFT),
		"a dead enemy is not a target")
	enemies.free()


func _check_fan(t: TestUtils, bolt: WeaponData) -> void:
	var fan: WeaponData = bolt.duplicate() as WeaponData
	fan.count = FAN_COUNT
	var projectiles: ProjectileManager = ProjectileManager.new()
	WeaponSystem.shoot(fan, Vector2.RIGHT, Vector2.ZERO, projectiles)
	t.check(projectiles.count() == FAN_COUNT, "count projectiles per shot")
	t.check(projectiles.count() == FAN_COUNT
		and projectiles.velocities[1].normalized().is_equal_approx(Vector2.RIGHT)
		and is_equal_approx(projectiles.velocities[0].angle_to(projectiles.velocities[2]),
			WeaponSystem.SPREAD_ANGLE * (FAN_COUNT - 1)),
		"the shots fan out evenly around the aim")
	projectiles.free()


func _check_lifetime(t: TestUtils, bolt: WeaponData) -> void:
	var projectiles: ProjectileManager = ProjectileManager.new()
	WeaponSystem.shoot(bolt, Vector2.RIGHT, Vector2.ZERO, projectiles)
	var frames: int = floori(bolt.lifetime / TestUtils.STEP)
	for f: int in frames - 1:
		projectiles.step(TestUtils.STEP)
	t.check(projectiles.count() == 1, "a projectile lives for its lifetime")
	t.check_near(projectiles.positions[0].x, bolt.speed * (frames - 1) * TestUtils.STEP, 0.01,
		"a projectile moves at its speed")
	projectiles.step(TestUtils.STEP)
	projectiles.step(TestUtils.STEP)
	t.check(projectiles.count() == 0, "a projectile disappears after its lifetime")
	projectiles.free()


## A line of tough enemies along +x, shot from the origin. Returns how many were hit.
func _shoot_line(data: EnemyData, pierce: int) -> int:
	var tough: EnemyData = data.duplicate() as EnemyData
	tough.max_hp = TOUGH_HP
	var enemies: EnemyManager = EnemyManager.new()
	var projectiles: ProjectileManager = ProjectileManager.new()
	for i: int in LINE_SIZE:
		enemies.spawn(tough, Vector2(LINE_SPACING * (i + 1), 0.0))
	projectiles.spawn(Vector2.ZERO, Vector2.RIGHT * SHOT_SPEED, SHOT_DAMAGE, SHOT_RADIUS,
		SHOT_LIFETIME, pierce, Color.WHITE)
	for f: int in PIERCE_FRAMES:
		projectiles.step(TestUtils.STEP)
		projectiles.collide(enemies)
	var hit: int = 0
	for i: int in enemies.count():
		if enemies.hp[i] < TOUGH_HP:
			hit += 1
	var spent: bool = projectiles.count() == 0
	enemies.free()
	projectiles.free()
	return hit if spent or pierce >= LINE_SIZE else -1


func _check_pierce(t: TestUtils, data: EnemyData) -> void:
	t.check(_shoot_line(data, 0) == 1, "pierce 0: a shot hits one enemy, then is gone")
	t.check(_shoot_line(data, 1) == 2, "pierce 1: a shot hits two enemies, then is gone")
	t.check(_shoot_line(data, LINE_SIZE) == LINE_SIZE, "a high pierce passes through the whole line")


func _check_one_hit_per_enemy(t: TestUtils, data: EnemyData) -> void:
	var tough: EnemyData = data.duplicate() as EnemyData
	tough.max_hp = TOUGH_HP
	var enemies: EnemyManager = EnemyManager.new()
	var projectiles: ProjectileManager = ProjectileManager.new()
	enemies.spawn(tough, Vector2.ZERO)
	projectiles.spawn(Vector2.ZERO, Vector2.RIGHT * SLOW_SPEED, SHOT_DAMAGE, SHOT_RADIUS,
		SHOT_LIFETIME, LINE_SIZE, Color.WHITE)
	for f: int in PIERCE_FRAMES:  # overlaps the enemy the whole time
		projectiles.step(TestUtils.STEP)
		projectiles.collide(enemies)
	t.check(enemies.hp[0] == TOUGH_HP - SHOT_DAMAGE,
		"a piercing shot that stays inside an enemy hits it once")
	enemies.free()
	projectiles.free()


## The stale-hash case: a kill moves the last row into the gap before a later query.
func _check_stale_hash(t: TestUtils, data: EnemyData) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(data, Vector2(500.0, 0.0))  # row 0: killed
	enemies.spawn(data, FAR)                  # row 1
	enemies.spawn(data, Vector2.ZERO)         # row 2: touches the player, moves to row 0
	enemies.step(0.0, Vector2.ZERO)  # zero delta: nothing moves, the hash is built
	var survivor: int = enemies.uids[2]
	enemies.damage(0, data.max_hp)
	t.check(enemies.touching_damage(Vector2(500.0, 0.0), Player.RADIUS) == 0.0,
		"a dead enemy does no contact damage before it is removed")
	t.check(enemies.remove_dead() == 1 and enemies.count() == 2, "remove_dead removes only the dead")
	t.check(enemies.uids[0] == survivor, "the last row moved into the gap, keeping its uid")
	t.check(enemies.touching_damage(Vector2.ZERO, Player.RADIUS) == data.contact_damage,
		"a query after a kill finds the moved enemy")
	t.check(enemies.touching_damage(Vector2(500.0, 0.0), Player.RADIUS) == 0.0,
		"a query after a kill finds nothing where the dead enemy was")
	enemies.remove(0)
	t.check(enemies.touching_damage(Vector2.ZERO, Player.RADIUS) == 0.0,
		"a query after remove() does not see the removed row")
	enemies.free()


## A run with no waves and the player standing still at the origin, facing right.
func _fresh(game: Game) -> void:
	TestUtils.release_all()
	game.schedule = []
	game.start_run()


func _check_cadence(t: TestUtils, game: Game, bolt: WeaponData) -> void:
	_fresh(game)
	t.check(game.run_state.weapons == [RunState.START_WEAPON_ID], "a run starts with the starting weapon")
	game.step(TestUtils.STEP)
	t.check(game.projectiles.count() == bolt.count, "the weapon fires on the first step")
	t.check(game.projectiles.count() > 0
		and game.projectiles.velocities[0].normalized().is_equal_approx(game.player.facing),
		"with no enemies it fires the facing way")
	t.check(CADENCE_SECONDS < bolt.lifetime, "every shot of the cadence window is still alive")
	var frames: int = roundi(CADENCE_SECONDS / TestUtils.STEP)
	TestUtils.step_game(game, frames - 1)
	# The first shot is in frame 1, then one per cooldown.
	var expected: int = (floori((frames - 1) * TestUtils.STEP / bolt.cooldown) + 1) * bolt.count
	t.check(game.projectiles.count() == expected,
		"it fires once per cooldown (%d shots, expected %d)" % [game.projectiles.count(), expected])


func _check_same_step_kill(t: TestUtils, game: Game, data: EnemyData) -> void:
	_fresh(game)
	t.check(ContentDB.weapon(RunState.START_WEAPON_ID).damage >= data.max_hp,
		"the starting weapon kills test_enemy in one hit (needed below)")
	game.enemies.spawn(data, game.player.position)
	game.step(TestUtils.STEP)
	t.check(game.run_state.kills == 1 and game.enemies.count() == 0,
		"an enemy shot dead is removed and counted in the same step")
	t.check(game.run_state.hp == game.run_state.max_hp,
		"an enemy killed in the step it touches the player does no contact damage")


func _check_kill_run(t: TestUtils, game: Game) -> void:
	var wave: WaveData = WaveData.new()
	wave.start_time = 0.0
	wave.end_time = RUN_SECONDS
	wave.enemy_id = TEST_ENEMY_ID
	wave.spawns_per_second = RUN_SPAWNS_PER_SECOND
	wave.max_alive = RUN_MAX_ALIVE
	TestUtils.release_all()
	game.schedule = [wave]
	game.start_run()
	TestUtils.step_game(game, RUN_SECONDS * roundi(1.0 / TestUtils.STEP))
	print("weapon: scripted run killed %d, HP %s" % [game.run_state.kills, game.run_state.hp])
	t.check(game.run_state.kills >= MIN_KILLS,
		"a %d s scripted run kills at least %d enemies (%d)" % [RUN_SECONDS, MIN_KILLS, game.run_state.kills])
	t.check(not game.run_state.ended, "the player survives the scripted run")
	# The player stands still, so most gems lie beyond the pickup radius; none may be lost.
	var xp_each: int = ContentDB.enemy(TEST_ENEMY_ID).xp_value
	print("weapon: scripted run left %d gems, XP %s" % [game.gems.count(), game.run_state.xp])
	t.check(game.gems.total_value() + roundi(game.run_state.xp) == game.run_state.kills * xp_each,
		"every kill in the scripted run drops its XP as a gem")
