extends SceneTree
## M13 checks for enemy behaviors (docs/design.md, EnemyData): a CHARGER stands still through its
## wind-up, then dashes along the line it locked, and recovers on cooldown; a RANGED enemy holds
## its distance and fires a telegraphed hostile shot; hostile shots hit the player and allies but
## never enemies; a TANK is not pushed by separation; and in a run, a shot lowers the player's HP.
## Run: godot --headless --path . --script tests/behavior_test.gd

const TOLERANCE: float = 0.5
## A loop runs at most this many steps before a check gives up.
const MAX_FRAMES: int = 600
## Long enough for any walk below to arrive.
const SETTLE_TIME: float = 10.0
const NEVER: float = 1.0e6
const SAFE_SECONDS: float = 1000.0

const CHARGE_RANGE: float = 100.0
const CHARGE_SPEED: float = 400.0
const CHARGE_WIND_UP: float = 0.5
const CHARGE_START: Vector2 = Vector2(90.0, 0.0)
## Where the target moves during the wind-up, off the locked line.
const CHARGE_DODGE: Vector2 = Vector2(0.0, 100.0)
const FAR_START: Vector2 = Vector2(300.0, 0.0)

const BURST_COUNT: int = 8
const BURST_SPEED: float = 240.0
const BURST_DAMAGE: float = 8.0
const SHOT_RANGE: float = 200.0
const SHOT_SPEED: float = 300.0
const SHOT_DAMAGE: float = 7.0
const SHOT_WIND_UP: float = 0.3
const TOO_FAR: Vector2 = Vector2(400.0, 0.0)
const TOO_NEAR: Vector2 = Vector2(100.0, 0.0)
const IN_BAND: Vector2 = Vector2(180.0, 0.0)
const SHORT_TIME: float = 0.5

const TANK_OVERLAP: Vector2 = Vector2(5.0, 0.0)
const ALLY_SPOT: Vector2 = Vector2(0.0, 300.0)
const ENEMY_SPOT: Vector2 = Vector2(0.0, -300.0)
const ALLY_HP: float = 50.0
const RUN_SHOOTER_SPOT: Vector2 = Vector2(150.0, 0.0)


func _initialize() -> void:
	var t := TestUtils.new("behavior")
	ContentDB.ensure_loaded()
	_check_charger(t)
	_check_charger_burst(t)
	_check_ranged_distance(t)
	_check_ranged_shot(t)
	_check_hostile_hits(t)
	_check_tank(t)
	var game: Game = t.load_game(self)
	if game != null:
		await process_frame  # let _ready run before stepping
		_check_run_shot(t, game)
		game.queue_free()
		await process_frame
	t.finish(self)


func _enemy(behavior: EnemyData.Behavior) -> EnemyData:
	var data: EnemyData = EnemyData.new()
	data.id = StringName("test_%d" % behavior)
	data.behavior = behavior
	data.attack_cooldown = 1.0
	data.speed = 50.0
	data.radius = 10.0
	return data


func _charger() -> EnemyData:
	var data: EnemyData = _enemy(EnemyData.Behavior.CHARGER)
	data.attack_range = CHARGE_RANGE
	data.attack_speed = CHARGE_SPEED
	data.telegraph_time = CHARGE_WIND_UP
	return data


func _shooter() -> EnemyData:
	var data: EnemyData = _enemy(EnemyData.Behavior.RANGED)
	data.attack_range = SHOT_RANGE
	data.attack_speed = SHOT_SPEED
	data.attack_damage = SHOT_DAMAGE
	data.telegraph_time = SHOT_WIND_UP
	return data


## Steps one enemy manager until row 0 leaves this state; returns the steps taken.
func _step_while(enemies: EnemyManager, state: int, target: Vector2,
		shots: ProjectileManager = null) -> int:
	var frames: int = 0
	while enemies.state[0] == state and frames < MAX_FRAMES:
		enemies.step(TestUtils.STEP, target, [], shots)
		frames += 1
	return frames


func _check_charger(t: TestUtils) -> void:
	var data: EnemyData = _charger()
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(data, FAR_START)
	enemies.step(TestUtils.STEP, Vector2.ZERO)
	t.check(enemies.state[0] == EnemyBehaviors.State.WALK, "a charger out of range walks")
	t.check_near(enemies.positions[0].x, FAR_START.x - data.speed * TestUtils.STEP, TOLERANCE,
		"it walks at its speed")
	enemies.positions[0] = CHARGE_START
	enemies.attack_wait[0] = 0.0
	enemies.step(TestUtils.STEP, Vector2.ZERO)
	t.check(enemies.state[0] == EnemyBehaviors.State.WIND_UP, "in range and ready, it winds up")
	var frames: int = _step_while(enemies, EnemyBehaviors.State.WIND_UP, CHARGE_DODGE)
	t.check_near(frames * TestUtils.STEP, CHARGE_WIND_UP, TestUtils.STEP * 2.0,
		"the wind-up lasts telegraph_time")
	t.check(enemies.positions[0] == CHARGE_START, "it stands still while winding up")
	t.check(enemies.state[0] == EnemyBehaviors.State.ATTACK, "then it dashes")
	frames = _step_while(enemies, EnemyBehaviors.State.ATTACK, CHARGE_DODGE)
	var dash: float = CHARGE_RANGE * EnemyBehaviors.DASH_REACH
	t.check_near(enemies.positions[0].x, CHARGE_START.x - dash, TOLERANCE,
		"the dash covers DASH_REACH times attack_range")
	t.check_near(enemies.positions[0].y, 0.0, TOLERANCE, "the dash keeps the line locked at wind-up")
	t.check_near(frames * TestUtils.STEP, dash / CHARGE_SPEED, TestUtils.STEP * 2.0,
		"the dash moves at attack_speed")
	t.check(enemies.state[0] == EnemyBehaviors.State.WALK
		and is_equal_approx(enemies.attack_wait[0], data.attack_cooldown),
		"after the dash it walks again, on cooldown")
	enemies.free()


func _check_charger_burst(t: TestUtils) -> void:
	var data: EnemyData = _charger()
	data.burst_count = BURST_COUNT
	data.burst_speed = BURST_SPEED
	data.attack_damage = BURST_DAMAGE
	var enemies: EnemyManager = EnemyManager.new()
	var shots: ProjectileManager = ProjectileManager.new()
	enemies.spawn(data, CHARGE_START)
	enemies.attack_wait[0] = 0.0
	enemies.step(TestUtils.STEP, Vector2.ZERO, [], shots)
	_step_while(enemies, EnemyBehaviors.State.WIND_UP, CHARGE_DODGE, shots)
	t.check(shots.count() == 0, "a bursting charger fires nothing before its dash ends")
	_step_while(enemies, EnemyBehaviors.State.ATTACK, CHARGE_DODGE, shots)
	t.check(shots.count() == BURST_COUNT and shots.hostile_count() == BURST_COUNT,
		"as the dash ends it fires burst_count hostile shots")
	var even: bool = shots.count() == BURST_COUNT
	for n: int in shots.count():
		var expected: Vector2 = Vector2.LEFT.rotated(TAU * n / BURST_COUNT) * BURST_SPEED
		even = even and shots.velocities[n].is_equal_approx(expected)
		even = even and is_equal_approx(shots.damage[n], BURST_DAMAGE)
		even = even and shots.positions[n] == enemies.positions[0]
	t.check(even, "the shots leave from where the dash ended in an even ring at burst_speed, the first along the dash, each for attack_damage")
	enemies.free()
	shots.free()


func _check_ranged_distance(t: TestUtils) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(_shooter(), TOO_FAR)
	enemies.attack_wait[0] = NEVER
	enemies.step(SETTLE_TIME, Vector2.ZERO)
	t.check_near(enemies.positions[0].length(), SHOT_RANGE, TOLERANCE,
		"a ranged enemy walks in and stops at attack_range")
	enemies.positions[0] = TOO_NEAR
	enemies.step(SHORT_TIME, Vector2.ZERO)
	t.check(enemies.positions[0].x > TOO_NEAR.x, "too near, it backs away")
	enemies.positions[0] = IN_BAND
	enemies.step(SHORT_TIME, Vector2.ZERO)
	t.check(enemies.positions[0] == IN_BAND, "within its band, it holds still")
	enemies.free()


func _check_ranged_shot(t: TestUtils) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	var shots: ProjectileManager = ProjectileManager.new()
	enemies.spawn(_shooter(), IN_BAND)
	enemies.attack_wait[0] = 0.0
	enemies.step(TestUtils.STEP, Vector2.ZERO, [], shots)
	t.check(enemies.state[0] == EnemyBehaviors.State.WIND_UP and shots.count() == 0,
		"ready and in reach, it winds up before shooting")
	var frames: int = _step_while(enemies, EnemyBehaviors.State.WIND_UP, CHARGE_DODGE, shots)
	t.check_near(frames * TestUtils.STEP, SHOT_WIND_UP, TestUtils.STEP * 2.0,
		"the wind-up lasts telegraph_time")
	t.check(shots.count() == 1 and shots.hostile_count() == 1, "then it fires one hostile shot")
	if shots.count() == 1:
		t.check(shots.velocities[0].is_equal_approx(Vector2.LEFT * SHOT_SPEED),
			"the shot flies along the aim locked at wind-up, at attack_speed")
		t.check(is_equal_approx(shots.damage[0], SHOT_DAMAGE), "the shot carries attack_damage")
	t.check(enemies.positions[0] == IN_BAND, "it stands still while winding up")
	t.check(is_equal_approx(enemies.attack_wait[0], _shooter().attack_cooldown),
		"the next shot waits attack_cooldown")
	enemies.free()
	shots.free()


func _check_hostile_hits(t: TestUtils) -> void:
	var enemies: EnemyManager = EnemyManager.new()
	var shots: ProjectileManager = ProjectileManager.new()
	var allies: AllyManager = AllyManager.new()
	var victim: EnemyData = _enemy(EnemyData.Behavior.CHASE)
	victim.max_hp = ALLY_HP
	_raise_ally(enemies, allies, victim)
	enemies.spawn(victim, ENEMY_SPOT)
	shots.spawn(ENEMY_SPOT, Vector2.ZERO, SHOT_DAMAGE, EnemyBehaviors.SHOT_RADIUS, 1.0, 0,
		Color.WHITE, true)
	shots.collide(enemies)
	t.check(enemies.hp[0] == ALLY_HP and shots.count() == 1, "a hostile shot never hits an enemy")
	shots.clear()
	shots.spawn(Vector2.ZERO, Vector2.ZERO, SHOT_DAMAGE, EnemyBehaviors.SHOT_RADIUS, 1.0, 0,
		Color.WHITE, true)
	shots.spawn(Vector2.ZERO, Vector2.ZERO, SHOT_DAMAGE, EnemyBehaviors.SHOT_RADIUS, 1.0, 0,
		Color.WHITE)
	t.check_near(shots.collide_hostile(Vector2.ZERO, Player.RADIUS, allies), SHOT_DAMAGE, 0.001,
		"a hostile shot on the player counts its damage; the player's own shot does not")
	t.check(shots.count() == 1 and shots.hostile_count() == 0, "the hostile shot is spent")
	shots.clear()
	shots.spawn(ALLY_SPOT, Vector2.ZERO, SHOT_DAMAGE, EnemyBehaviors.SHOT_RADIUS, 1.0, 0,
		Color.WHITE, true)
	t.check(shots.collide_hostile(Vector2.ZERO, Player.RADIUS, allies) == 0.0,
		"a shot on an ally deals the player nothing")
	t.check(allies.count() == 1 and is_equal_approx(allies.hp[0], ALLY_HP - SHOT_DAMAGE),
		"a hostile shot hurts the ally it hits")
	t.check(shots.count() == 0, "and is spent")
	enemies.free()
	shots.free()
	allies.free()


## Leaves one ally of the given type at ALLY_SPOT.
func _raise_ally(enemies: EnemyManager, allies: AllyManager, type: EnemyData) -> void:
	enemies.spawn(type, ALLY_SPOT)
	enemies.damage(0, NEVER)
	enemies.remove_dead()
	allies.add_corpses(enemies, RunState.NO_BOSS)
	var skill: WeaponData = WeaponData.new()
	skill.count = 1
	skill.area = 1.0
	skill.lifetime = SAFE_SECONDS
	allies.raise(skill, ALLY_SPOT)


func _check_tank(t: TestUtils) -> void:
	var tank: EnemyData = _enemy(EnemyData.Behavior.TANK)
	var chaser: EnemyData = _enemy(EnemyData.Behavior.CHASE)
	var enemies: EnemyManager = EnemyManager.new()
	enemies.spawn(tank, Vector2.ZERO)
	enemies.spawn(chaser, TANK_OVERLAP)
	enemies.step(TestUtils.STEP, Vector2.ZERO)
	t.check(enemies.positions[0] == Vector2.ZERO, "separation never pushes a tank")
	t.check(enemies.positions[1].x > TANK_OVERLAP.x - chaser.speed * TestUtils.STEP,
		"the enemy it overlaps takes the whole push")
	enemies.clear()
	enemies.spawn(tank, Vector2.ZERO)
	enemies.spawn(tank, TANK_OVERLAP)
	enemies.step(TestUtils.STEP, Vector2.ZERO)
	t.check(enemies.positions[0].x < 0.0, "two tanks still push each other apart")
	enemies.free()


## In a run, a ranged enemy's shot reaches the player and lowers HP.
func _check_run_shot(t: TestUtils, game: Game) -> void:
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)
	game.enemies.spawn(_shooter(), RUN_SHOOTER_SPOT)
	game.enemies.attack_wait[0] = 0.0
	var saw_shot: bool = false
	for i: int in MAX_FRAMES:
		game.step(TestUtils.STEP)
		saw_shot = saw_shot or game.projectiles.hostile_count() > 0
		if game.run_state.hp < game.run_state.max_hp:
			break
	t.check(saw_shot, "the shooter fires in a run")
	t.check_near(game.run_state.max_hp - game.run_state.hp, SHOT_DAMAGE, 0.001,
		"its shot lowers the player's HP by attack_damage")
