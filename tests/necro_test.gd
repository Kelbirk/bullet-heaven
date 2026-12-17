extends SceneTree
## M12b checks for the necromancer skill (docs/design.md, M12b): dead enemies leave corpses
## (never the boss) that expire; RAISE raises the newest corpse in range, up to count allies,
## waits without banking casts, and allies keep their enemy body with the skill's damage and
## lifetime; allies chase enemies, follow the player when none are left, trade hits on contact
## at their intervals and die at 0 HP; enemies go for a nearer ally; the skill starts unlocked;
## in a run, ally kills count and drop XP, dead allies drop nothing, and a restart clears them.
## A type with raised_frames rises walking that loop, facing its goal, each ally at its own point
## in the loop; one without stays a circle. One whose loop has a rise animation plays it first,
## turning to its goal but not moving or hitting, then walks from the loop's first frame.
## Also times a step with 150 enemies and a full set of allies.
## Run: godot --headless --path . --script tests/necro_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_ENEMY_ID: StringName = &"test_enemy"
const RAISE_ID: StringName = &"raise_dead"
## A raised loop for the look check (the bandits' zombie).
const ZOMBIE_FRAMES_PATH: String = "res://data/enemies/sprites/bandit_zombie_walk.tres"
## A rise animation name the zombie's frames lack, for the look check without a rise.
const NO_RISE: StringName = &"no_rise"
const TOUGH_HP: float = 1000.0
const WEAK_CONTACT: float = 1.0
const DEADLY_CONTACT: float = 1000.0
const TOLERANCE: float = 0.01
## A little past a timer, so float drift cannot leave it a hair above zero.
const PAST: float = 0.01
const RAISE_AREA: float = 180.0
const NEAR: Vector2 = Vector2(50.0, 0.0)
const NEARER_NEWER: Vector2 = Vector2(0.0, 50.0)
const FAR: Vector2 = Vector2(500.0, 0.0)
const CAST_COUNT: int = 3
const CAST_COOLDOWN: float = 1.0
## Movement checks: one step of WALK_TIME, then long enough to arrive.
const WALK_TIME: float = 0.5
const ARRIVE_TIME: float = 10.0
const ENEMY_AWAY: Vector2 = Vector2(200.0, 0.0)
const STRAY: Vector2 = Vector2(300.0, 0.0)
## Aggro check positions.
const AGGRO_PLAYER: Vector2 = Vector2(0.0, -300.0)
const AGGRO_DECOY: Vector2 = Vector2(150.0, 0.0)
const AGGRO_TIME: float = 0.1
## Run check: a kill just beside the player, and a few steps for the ally to win its fight.
const BESIDE: Vector2 = Vector2(40.0, 0.0)
const FIGHT_FRAMES: int = 20
## Timing: 150 enemies (the ceiling) in a ring, a full set of allies, average step time.
const PERF_ENEMIES: int = 150
const PERF_ALLIES: int = 8
const PERF_RING: float = 300.0
const PERF_ALLY_RING: float = 40.0
const PERF_FRAMES: int = 120
const PERF_BUDGET_MS: float = 8.0
const SAFE_SECONDS: float = 1000.0
const USEC_PER_MSEC: float = 1000.0


func _initialize() -> void:
	var t := TestUtils.new("necro")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	var raise: WeaponData = ContentDB.weapon(RAISE_ID)
	var enemy: EnemyData = ContentDB.enemy(TEST_ENEMY_ID)
	t.check(raise != null and raise.kind == WeaponData.Kind.RAISE, "raise_dead loads as RAISE")
	t.check(enemy != null, "test_enemy loads")
	if raise != null and enemy != null:
		var data: WeaponData = raise.duplicate() as WeaponData
		data.area = RAISE_AREA
		_check_corpses(t, enemy)
		_check_raise(t, data, enemy)
		_check_cast(t, data, enemy)
		_check_lifetime(t, data, enemy)
		_check_fight(t, data, enemy)
		_check_moves(t, data, enemy)
		_check_look(t, data, enemy)
		_check_rise(t, data, enemy)
		_check_aggro(t, enemy)
		_check_unlock(t)
		var game: Game = t.load_game(self)
		if game != null:
			await process_frame  # let _ready run before stepping
			_check_run(t, game, enemy)
			_check_timing(t, game, raise, enemy)
	t.finish(self)


## Kills an enemy of this type at each position, in order, leaving its corpse in allies.
func _corpses(allies: AllyManager, type: EnemyData, at: Array[Vector2]) -> void:
	for pos: Vector2 in at:
		var enemies: EnemyManager = EnemyManager.new()
		enemies.damage(enemies.spawn(type, pos), type.max_hp)
		enemies.remove_dead()
		allies.add_corpses(enemies, RunState.NO_BOSS)
		enemies.free()


## An AllyManager with one ally raised from a type corpse at pos.
func _one_ally(data: WeaponData, type: EnemyData, pos: Vector2) -> AllyManager:
	var allies: AllyManager = AllyManager.new()
	_corpses(allies, type, [pos])
	allies.raise(data, pos)
	return allies


func _check_corpses(t: TestUtils, enemy: EnemyData) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	var allies: AllyManager = AllyManager.new()
	for k: int in 3:
		enemies.spawn(enemy, Vector2(k * 100.0, 0.0))
	var boss_uid: int = enemies.uids[1]
	for k: int in 3:
		enemies.damage(k, enemy.max_hp)
	enemies.remove_dead()
	t.check(enemies.death_types.size() == 3 and enemies.death_types[0] == enemy,
		"remove_dead records each dead enemy's type")
	allies.add_corpses(enemies, boss_uid)
	t.check(allies.corpse_count() == 2, "every dead enemy leaves a corpse, except the boss")
	allies.step(AllyManager.CORPSE_LIFETIME - PAST, Vector2.ZERO, enemies)
	t.check(allies.corpse_count() == 2, "a corpse lasts its lifetime")
	allies.step(PAST * 2.0, Vector2.ZERO, enemies)
	t.check(allies.corpse_count() == 0, "a corpse expires after its lifetime")
	enemies.free()
	allies.free()


func _check_raise(t: TestUtils, data: WeaponData, enemy: EnemyData) -> void:
	var allies: AllyManager = AllyManager.new()
	_corpses(allies, enemy, [NEAR, NEARER_NEWER, FAR])
	t.check(allies.raise(data, Vector2.ZERO) and allies.count() == 1, "a corpse in range rises")
	t.check(allies.positions[0] == NEARER_NEWER, "the newest corpse in range rises first")
	t.check(allies.hp[0] == enemy.max_hp and allies.types[0] == enemy, "an ally keeps its enemy type's body")
	t.check(allies.damage[0] == data.damage and allies.life_left[0] == data.lifetime,
		"an ally hits for the skill's damage and lasts its lifetime")
	t.check(allies.colors[0] != enemy.color, "an ally is tinted")
	t.check(allies.raise(data, Vector2.ZERO) and allies.positions[1] == NEAR, "the next corpse in range rises")
	t.check(data.count == 2 and not allies.raise(data, Vector2.ZERO), "no more than count allies rise")
	var more: WeaponData = data.duplicate() as WeaponData
	more.count = CAST_COUNT
	t.check(not allies.raise(more, Vector2.ZERO) and allies.corpse_count() == 1,
		"a corpse out of range does not rise")
	allies.free()


func _check_cast(t: TestUtils, data: WeaponData, enemy: EnemyData) -> void:
	var cast: WeaponData = data.duplicate() as WeaponData
	cast.count = CAST_COUNT
	cast.cooldown = CAST_COOLDOWN
	var state: RunState = RunState.new()
	state.remove_all_weapons()
	state.add_weapon(RAISE_ID)
	state.weapon_stats[RAISE_ID] = cast
	var enemies: EnemyManager = EnemyManager.new()
	var projectiles: ProjectileManager = ProjectileManager.new()
	var allies: AllyManager = AllyManager.new()
	var system: WeaponSystem = WeaponSystem.new()
	for i: int in 3:
		system.fire(CAST_COOLDOWN, state, Vector2.ZERO, Vector2.RIGHT, enemies, projectiles, allies)
	t.check(allies.count() == 0 and state.weapon_cooldowns[0] == 0.0,
		"with no corpse the skill waits, ready, without banking casts")
	_corpses(allies, enemy, [NEAR, NEAR, NEAR])
	system.fire(TestUtils.STEP, state, Vector2.ZERO, Vector2.RIGHT, enemies, projectiles, allies)
	t.check(allies.count() == 1, "a waiting skill raises as soon as there is a corpse")
	system.fire(TestUtils.STEP, state, Vector2.ZERO, Vector2.RIGHT, enemies, projectiles, allies)
	t.check(allies.count() == 1, "the next raise waits for the cooldown")
	system.fire(CAST_COOLDOWN, state, Vector2.ZERO, Vector2.RIGHT, enemies, projectiles, allies)
	t.check(allies.count() == 2, "the skill raises again after its cooldown")
	t.check(projectiles.count() == 0, "raising fires no projectiles")
	enemies.free()
	projectiles.free()
	allies.free()


func _check_lifetime(t: TestUtils, data: WeaponData, enemy: EnemyData) -> void:
	var allies: AllyManager = _one_ally(data, enemy, NEAR)
	var enemies: EnemyManager = EnemyManager.new()
	allies.step(data.lifetime - PAST, Vector2.ZERO, enemies)
	t.check(allies.remove_dead() == 0, "an ally lasts its lifetime")
	allies.step(PAST * 2.0, Vector2.ZERO, enemies)
	t.check(allies.remove_dead() == 1 and allies.count() == 0, "an ally fades after its lifetime")
	enemies.free()
	allies.free()


func _check_fight(t: TestUtils, data: WeaponData, enemy: EnemyData) -> void:
	var tough: EnemyData = enemy.duplicate() as EnemyData
	tough.max_hp = TOUGH_HP
	tough.contact_damage = WEAK_CONTACT
	var allies: AllyManager = _one_ally(data, enemy, Vector2.ZERO)
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(tough, Vector2(enemy.radius, 0.0))
	allies.fight(enemies)
	t.check_near(enemies.hp[0], TOUGH_HP - data.damage, TOLERANCE, "an ally hits an enemy it touches")
	t.check_near(allies.hp[0], enemy.max_hp - WEAK_CONTACT, TOLERANCE, "an enemy hits an ally it touches")
	allies.fight(enemies)
	t.check_near(enemies.hp[0], TOUGH_HP - data.damage, TOLERANCE, "an ally waits between hits")
	t.check_near(allies.hp[0], enemy.max_hp - WEAK_CONTACT, TOLERANCE, "an ally cannot be hurt again at once")
	allies.step(maxf(AllyManager.ATTACK_INTERVAL, AllyManager.INVULN_TIME) + PAST, Vector2.ZERO, enemies)
	allies.fight(enemies)
	t.check_near(enemies.hp[0], TOUGH_HP - 2.0 * data.damage, TOLERANCE, "an ally hits again after its interval")
	t.check_near(allies.hp[0], enemy.max_hp - 2.0 * WEAK_CONTACT, TOLERANCE, "an ally is hurt again after its window")
	tough.contact_damage = DEADLY_CONTACT
	allies.step(AllyManager.INVULN_TIME + PAST, Vector2.ZERO, enemies)
	allies.fight(enemies)
	t.check(allies.remove_dead() == 1 and allies.count() == 0, "an ally at 0 HP is removed")
	enemies.free()
	allies.free()


func _check_moves(t: TestUtils, data: WeaponData, enemy: EnemyData) -> void:
	var allies: AllyManager = _one_ally(data, enemy, Vector2.ZERO)
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(enemy, ENEMY_AWAY)
	allies.step(WALK_TIME, Vector2.ZERO, enemies)
	t.check_near(allies.positions[0].x, enemy.speed * WALK_TIME, TOLERANCE, "an ally walks toward the nearest enemy")
	t.check(allies.facing_left[0] == 0, "an ally faces the enemy it walks to")
	allies.step(ARRIVE_TIME, Vector2.ZERO, enemies)
	var hold: float = 2.0 * enemy.radius * AllyManager.HOLD_FRACTION
	t.check_near(allies.positions[0].distance_to(ENEMY_AWAY), hold, TOLERANCE, "an ally stops in contact")
	enemies.clear()
	allies.positions[0] = STRAY
	allies.step(ARRIVE_TIME, Vector2.ZERO, enemies)
	t.check_near(allies.positions[0].length(), AllyManager.FOLLOW_DISTANCE, TOLERANCE,
		"with no enemy left an ally walks back to the player")
	t.check(allies.facing_left[0] == 1, "an ally walking back to the player faces it")
	enemies.free()
	allies.free()


func _check_look(t: TestUtils, data: WeaponData, enemy: EnemyData) -> void:
	var allies: AllyManager = _one_ally(data, enemy, Vector2.ZERO)
	t.check(allies.frame_texture(0) == null, "a type without raised_frames rises as a circle")
	allies.free()
	var zombie: EnemyData = enemy.duplicate() as EnemyData
	zombie.raised_frames = load(ZOMBIE_FRAMES_PATH) as SpriteFrames
	zombie.rise_animation = NO_RISE
	allies = _one_ally(data, zombie, Vector2.ZERO)
	_corpses(allies, zombie, [NEAR])
	allies.raise(data, Vector2.ZERO)
	t.check(allies.count() == 2, "two zombies rise")
	t.check(allies.frame_texture(0) == zombie.raised_frames.get_frame_texture(zombie.raised_animation, 0),
		"a type with raised_frames rises walking that loop")
	t.check(allies.anim_phase[0] != allies.anim_phase[1], "each ally starts at its own point in the loop")
	allies.free()


func _check_rise(t: TestUtils, data: WeaponData, enemy: EnemyData) -> void:
	var tough: EnemyData = enemy.duplicate() as EnemyData
	tough.max_hp = TOUGH_HP
	tough.contact_damage = WEAK_CONTACT
	var zombie: EnemyData = enemy.duplicate() as EnemyData
	zombie.raised_frames = load(ZOMBIE_FRAMES_PATH) as SpriteFrames
	var rise: float = zombie.rise_time()
	t.check(rise > 0.0, "the bandits' zombie has a rise animation")
	var allies: AllyManager = _one_ally(data, zombie, Vector2.ZERO)
	var frames: SpriteFrames = zombie.raised_frames
	t.check(allies.frame_texture(0) == frames.get_frame_texture(zombie.rise_animation, 0),
		"a zombie rises from its rise animation's first frame")
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(tough, -ENEMY_AWAY)
	allies.step(rise * 0.5, Vector2.ZERO, enemies)
	t.check(allies.positions[0] == Vector2.ZERO, "a rising ally does not move")
	t.check(allies.facing_left[0] == 1, "a rising ally turns to its goal")
	enemies.positions[0] = Vector2(-zombie.radius, 0.0)
	allies.fight(enemies)
	t.check_near(enemies.hp[0], TOUGH_HP, TOLERANCE, "a rising ally does not hit")
	t.check_near(allies.hp[0], zombie.max_hp - WEAK_CONTACT, TOLERANCE, "a rising ally can be hurt")
	var last: int = frames.get_frame_count(zombie.rise_animation) - 1
	t.check(zombie.rise_texture(rise * 2.0) == frames.get_frame_texture(zombie.rise_animation, last),
		"the rise holds its last frame")
	allies.step(rise * 0.5 + PAST, Vector2.ZERO, enemies)
	t.check(allies.frame_texture(0) == frames.get_frame_texture(zombie.raised_animation, 0),
		"after the rise the ally walks from its loop's first frame")
	allies.fight(enemies)
	t.check_near(enemies.hp[0], TOUGH_HP - data.damage, TOLERANCE, "after the rise the ally hits")
	enemies.free()
	allies.free()


func _check_aggro(t: TestUtils, enemy: EnemyData) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(enemy, Vector2(100.0, 0.0))    # nearer the ally
	enemies.spawn(enemy, Vector2(0.0, -200.0))   # nearer the player
	var decoys: PackedVector2Array = [AGGRO_DECOY]
	enemies.step(AGGRO_TIME, AGGRO_PLAYER, decoys)
	t.check(enemies.positions[0].x > 100.0 and is_zero_approx(enemies.positions[0].y),
		"an enemy nearer an ally goes for the ally")
	t.check(enemies.positions[1].y < -200.0 and is_zero_approx(enemies.positions[1].x),
		"an enemy nearer the player goes for the player")
	enemies.free()


func _check_unlock(t: TestUtils) -> void:
	t.check(ContentDB.weapon(RAISE_ID).starts_unlocked, "raise_dead is marked starts_unlocked")
	t.check(Meta.state.unlocked_skills().has(RAISE_ID), "a starts_unlocked skill is unlocked in a fresh save")
	Meta.state.new_game()
	t.check(Meta.state.unlocked_skills().has(RAISE_ID), "and after New Game")
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)


func _check_run(t: TestUtils, game: Game, enemy: EnemyData) -> void:
	TestUtils.release_all()
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)
	game.run_state.add_weapon(RAISE_ID)
	game.run_state.invuln_left = SAFE_SECONDS
	var xp_each: int = enemy.xp_value
	game.enemies.damage(game.enemies.spawn(enemy, game.player.position + BESIDE), enemy.max_hp)
	game.step(TestUtils.STEP)
	t.check(game.run_state.kills == 1 and game.allies.corpse_count() == 1, "a kill in a run leaves a corpse")
	game.step(TestUtils.STEP)
	t.check(game.allies.count() == 1 and game.allies.corpse_count() == 0, "the next step raises it")
	t.check(ContentDB.weapon(RAISE_ID).damage >= enemy.max_hp, "an ally kills a test enemy in one hit (needed below)")
	game.enemies.spawn(enemy, game.allies.positions[0] + Vector2(enemy.radius, 0.0))
	TestUtils.step_game(game, FIGHT_FRAMES)
	t.check(game.run_state.kills == 2, "an ally's kill counts")
	t.check(game.gems.total_value() + roundi(game.run_state.xp) == game.run_state.kills * xp_each,
		"an ally's kill drops its XP")
	game.allies.hp[0] = 0.0
	game.step(TestUtils.STEP)
	t.check(game.allies.count() == 0, "a dead ally is removed in the run")
	t.check(game.gems.total_value() + roundi(game.run_state.xp) == game.run_state.kills * xp_each,
		"a dead ally drops no XP")
	game.start_run()
	t.check(game.allies.count() == 0 and game.allies.corpse_count() == 0, "a restart clears allies and corpses")


func _check_timing(t: TestUtils, game: Game, raise: WeaponData, enemy: EnemyData) -> void:
	TestUtils.release_all()
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)
	game.run_state.invuln_left = SAFE_SECONDS
	var tough: EnemyData = enemy.duplicate() as EnemyData
	tough.max_hp = TOUGH_HP
	for k: int in PERF_ENEMIES:
		game.enemies.spawn(tough, Vector2.RIGHT.rotated(TAU * k / PERF_ENEMIES) * PERF_RING)
	var many: WeaponData = raise.duplicate() as WeaponData
	many.count = PERF_ALLIES
	many.lifetime = SAFE_SECONDS
	var spots: Array[Vector2] = []
	for k: int in PERF_ALLIES:
		spots.append(Vector2.RIGHT.rotated(TAU * k / PERF_ALLIES) * PERF_ALLY_RING)
	_corpses(game.allies, tough, spots)
	for k: int in PERF_ALLIES:
		game.allies.raise(many, Vector2.ZERO)
	t.check(game.allies.count() == PERF_ALLIES, "the timing run has a full set of allies")
	var start: int = Time.get_ticks_usec()
	TestUtils.step_game(game, PERF_FRAMES)
	var avg_ms: float = (Time.get_ticks_usec() - start) / USEC_PER_MSEC / PERF_FRAMES
	print("necro: %d enemies, %d allies: %.3f ms per step" % [PERF_ENEMIES, game.allies.count(), avg_ms])
	t.check(avg_ms < PERF_BUDGET_MS, "a step with allies stays under %.1f ms (%.3f)" % [PERF_BUDGET_MS, avg_ms])
