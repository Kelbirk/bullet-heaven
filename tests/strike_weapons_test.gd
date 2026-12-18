extends SceneTree
## CHAIN and STRIKE weapons: a chain bolt strikes the nearest enemy in reach, then jumps to the
## nearest enemy in reach of the last one that it has not struck, up to count, skipping the dead
## and stopping when nothing is in reach; it waits, ready, with no enemy in reach and shows for
## lifetime. A strike falls on a random enemy in reach, lands lifetime later where that enemy
## stood, hitting every enemy within area of the spot, and stays on screen while its look plays
## out after the impact frame; it waits with no enemy in reach. In a run, kills by both count.
## Run: godot --headless --path . --script tests/strike_weapons_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_ENEMY_ID: StringName = &"test_enemy"
const CHAIN_ID: StringName = &"chain_lightning"
const STRIKE_ID: StringName = &"heavens_hammer"
const TOUGH_HP: float = 1000.0
const TOLERANCE: float = 0.001
## Chain check: reach 100, three enemies struck at most, enemies along the x axis.
const CHAIN_REACH: float = 100.0
const CHAIN_COUNT: int = 3
const FIRST: Vector2 = Vector2(90.0, 0.0)
const SECOND: Vector2 = Vector2(150.0, 0.0)      # 60 from FIRST
const DEAD: Vector2 = Vector2(120.0, 10.0)       # nearer FIRST than SECOND, but dead
const THIRD: Vector2 = Vector2(240.0, 0.0)       # 90 from SECOND
const FOURTH: Vector2 = Vector2(300.0, 0.0)      # past count
const OUT_OF_REACH: Vector2 = Vector2(-150.0, 0.0)
## Strike check: lands after 0.51 s (clear of a step boundary); blast of 40 px; reach 200.
const STRIKE_LIFETIME: float = 0.51
const STRIKE_AREA: float = 40.0
const STRIKE_REACH: float = 200.0
const TARGET: Vector2 = Vector2(100.0, 0.0)
const NEIGHBOUR: Vector2 = Vector2(130.0, 0.0)   # within the blast of TARGET
const BYSTANDER: Vector2 = Vector2(100.0, 80.0)  # in reach, outside the blast
## Run check: enemies in a ring the real weapons reach, clear of the player.
const RUN_ENEMIES: int = 3
const RUN_RING: float = 60.0
const RUN_FRAMES: int = 90


func _initialize() -> void:
	var t := TestUtils.new("strike_weapons")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	var chain: WeaponData = ContentDB.weapon(CHAIN_ID)
	var strike: WeaponData = ContentDB.weapon(STRIKE_ID)
	var enemy: EnemyData = ContentDB.enemy(TEST_ENEMY_ID)
	t.check(chain != null and chain.kind == WeaponData.Kind.CHAIN, "chain_lightning loads as CHAIN")
	t.check(strike != null and strike.kind == WeaponData.Kind.STRIKE, "heavens_hammer loads as STRIKE")
	t.check(enemy != null, "test_enemy loads")
	if chain != null and strike != null and enemy != null:
		var tough: EnemyData = enemy.duplicate() as EnemyData
		tough.max_hp = TOUGH_HP
		_check_chain(t, chain, tough)
		_check_chain_waits(t, chain, tough)
		_check_strike(t, strike, tough)
		_check_strike_look(t, strike)
		_check_cards(t)
		var game: Game = t.load_game(self)
		if game != null:
			await process_frame  # let _ready run before stepping
			_check_run(t, game, enemy)
	t.finish(self)


## A run state that owns only the weapon with this id, its stats replaced by data.
func _armed(id: StringName, data: WeaponData) -> RunState:
	var state: RunState = RunState.new()
	state.remove_all_weapons()
	state.add_weapon(id)
	state.weapon_stats[id] = data
	return state


## One Fire step then one Collide step, as game.gd runs them.
func _tick(system: WeaponSystem, state: RunState, enemies: EnemyManager,
		projectiles: ProjectileManager) -> void:
	system.fire(TestUtils.STEP, state, Vector2.ZERO, Vector2.RIGHT, enemies, projectiles)
	system.strike(state, Vector2.ZERO, enemies)


func _check_chain(t: TestUtils, chain: WeaponData, tough: EnemyData) -> void:
	var data: WeaponData = chain.duplicate() as WeaponData
	data.reach = CHAIN_REACH
	data.count = CHAIN_COUNT
	var state: RunState = _armed(CHAIN_ID, data)
	var enemies: EnemyManager = EnemyManager.new()
	var projectiles: ProjectileManager = ProjectileManager.new()
	for pos: Vector2 in [FIRST, SECOND, DEAD, THIRD, FOURTH, OUT_OF_REACH]:
		enemies.spawn(tough, pos)
	enemies.damage(2, TOUGH_HP)  # dead, not yet removed
	_tick(WeaponSystem.new(), state, enemies, projectiles)
	var struck: float = TOUGH_HP - data.damage
	t.check_near(enemies.hp[0], struck, TOLERANCE, "a chain strikes the nearest enemy in reach first")
	t.check_near(enemies.hp[1], struck, TOLERANCE, "a chain jumps to the nearest living enemy in reach")
	t.check_near(enemies.hp[3], struck, TOLERANCE, "a chain jumps again from the last enemy it struck")
	t.check(enemies.hp[4] == TOUGH_HP, "a chain strikes at most count enemies")
	t.check(enemies.hp[5] == TOUGH_HP, "a chain misses an enemy out of reach")
	t.check(enemies.hp[2] == 0.0, "a chain skips a dead enemy")
	t.check(state.chain_points[0] == PackedVector2Array([Vector2.ZERO, FIRST, SECOND, THIRD]),
		"a chain's points run from the player through each enemy struck")
	t.check_near(state.chain_show_left[0], data.lifetime, TOLERANCE, "a chain bolt shows for lifetime")
	t.check(projectiles.count() == 0, "a chain fires no projectiles")
	# Two lone enemies in reach of each other: a chain never strikes one twice.
	var pair: EnemyManager = EnemyManager.new()
	pair.spawn(tough, FIRST)
	pair.spawn(tough, SECOND)
	t.check(WeaponSystem.chain(data, Vector2.ZERO, pair).size() == 3,
		"a chain stops when no enemy it has not struck is in reach")
	t.check_near(pair.hp[0], TOUGH_HP - data.damage, TOLERANCE, "a chain strikes each enemy once")
	enemies.free()
	pair.free()
	projectiles.free()


func _check_chain_waits(t: TestUtils, chain: WeaponData, tough: EnemyData) -> void:
	var data: WeaponData = chain.duplicate() as WeaponData
	data.reach = CHAIN_REACH
	var state: RunState = _armed(CHAIN_ID, data)
	var enemies: EnemyManager = EnemyManager.new()
	var projectiles: ProjectileManager = ProjectileManager.new()
	var system: WeaponSystem = WeaponSystem.new()
	enemies.spawn(tough, OUT_OF_REACH)
	_tick(system, state, enemies, projectiles)
	t.check(state.weapon_cooldowns[0] <= 0.0 and state.chain_show_left[0] == 0.0,
		"a chain with no enemy in reach waits, ready")
	enemies.positions[0] = FIRST
	_tick(system, state, enemies, projectiles)
	t.check_near(enemies.hp[0], TOUGH_HP - data.damage, TOLERANCE,
		"a waiting chain strikes as soon as an enemy comes in reach")
	t.check_near(state.weapon_cooldowns[0], data.cooldown, TOLERANCE, "then it waits its cooldown")
	enemies.free()
	projectiles.free()


func _check_strike(t: TestUtils, strike: WeaponData, tough: EnemyData) -> void:
	var data: WeaponData = strike.duplicate() as WeaponData
	data.lifetime = STRIKE_LIFETIME
	data.area = STRIKE_AREA
	data.reach = STRIKE_REACH
	data.count = 1
	var state: RunState = _armed(STRIKE_ID, data)
	var enemies: EnemyManager = EnemyManager.new()
	var projectiles: ProjectileManager = ProjectileManager.new()
	var system: WeaponSystem = WeaponSystem.new()
	_tick(system, state, enemies, projectiles)
	t.check(state.strike_ages.is_empty() and state.weapon_cooldowns[0] <= 0.0,
		"a strike with no enemy in reach waits, ready")
	enemies.spawn(tough, TARGET)
	_tick(system, state, enemies, projectiles)
	t.check(state.strike_positions == PackedVector2Array([TARGET]),
		"a strike falls on an enemy in reach")
	t.check(enemies.hp[0] == TOUGH_HP, "a strike does not land at once")
	enemies.positions[0] = NEIGHBOUR  # it walks on, but stays inside the blast
	enemies.spawn(tough, BYSTANDER)
	var frames_to_land: int = ceili(STRIKE_LIFETIME / TestUtils.STEP)
	for i: int in frames_to_land - 1:
		_tick(system, state, enemies, projectiles)
	t.check(enemies.hp[0] == TOUGH_HP, "a strike has not landed before its lifetime")
	_tick(system, state, enemies, projectiles)
	t.check_near(enemies.hp[0], TOUGH_HP - data.damage, TOLERANCE,
		"a strike lands after lifetime, hitting enemies in its blast")
	t.check(enemies.hp[1] == TOUGH_HP, "a strike misses an enemy outside its blast")
	t.check(state.strike_positions.size() == 1, "a landed strike stays on screen while its look plays")
	var linger: float = WeaponSystem.strike_show_time(data) - STRIKE_LIFETIME
	for i: int in ceili(linger / TestUtils.STEP) + 1:
		_tick(system, state, enemies, projectiles)
	t.check(state.strike_ages.is_empty() or state.strike_ages[0] < STRIKE_LIFETIME,
		"a strike is gone once its look has played out")
	t.check(projectiles.count() == 0, "a strike fires no projectiles")
	# Several strikes fall on different enemies.
	var volley: WeaponData = data.duplicate() as WeaponData
	volley.count = 2
	var spread: RunState = _armed(STRIKE_ID, volley)
	var crowd: EnemyManager = EnemyManager.new()
	crowd.spawn(tough, TARGET)
	crowd.spawn(tough, BYSTANDER)
	_tick(system, spread, crowd, projectiles)
	t.check(spread.strike_positions.size() == 2
		and spread.strike_positions[0] != spread.strike_positions[1],
		"count strikes fall on different enemies")
	enemies.free()
	crowd.free()
	projectiles.free()


func _check_strike_look(t: TestUtils, strike: WeaponData) -> void:
	var look: SpriteLook = strike.look
	t.check(look != null and look.length() > 0.0, "the hammer has a look that plays")
	if look == null:
		return
	t.check(look.impact_frame > 0 and look.start_of(look.impact_frame) < look.length(),
		"the hammer's impact frame is inside its animation")
	t.check_near(WeaponSystem.strike_show_time(strike),
		strike.lifetime + look.length() - look.start_of(look.impact_frame), TOLERANCE,
		"a strike shows for its fall, then the rest of its look")


func _check_cards(t: TestUtils) -> void:
	for id: StringName in [&"chain_unlock", &"hammer_unlock"]:
		t.check(ContentDB.upgrade(id) != null, "%s exists" % id)
	var state: RunState = RunState.new({}, [RunState.START_WEAPON_ID, CHAIN_ID])
	UpgradeManager.apply(state, ContentDB.upgrade(&"chain_unlock"))
	t.check(state.weapons.has(CHAIN_ID) and state.chain_points.size() == state.weapons.size()
		and state.chain_show_left.size() == state.weapons.size(),
		"picking the chain card adds the weapon with its chain state")
	var reach_card: UpgradeData = ContentDB.upgrade(&"chain_reach")
	t.check(reach_card != null and reach_card.stat == &"reach", "chain_reach upgrades reach")
	if reach_card != null:
		var stacks: Dictionary[StringName, int] = { reach_card.id: 1 }
		var chain: WeaponData = ContentDB.weapon(CHAIN_ID)
		t.check_near(StatCalc.weapon_stats(chain, stacks).reach, chain.reach + reach_card.amount,
			TOLERANCE, "a reach upgrade adds to the chain's reach")


func _check_run(t: TestUtils, game: Game, enemy: EnemyData) -> void:
	TestUtils.release_all()
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)
	game.run_state.add_weapon(CHAIN_ID)
	game.run_state.add_weapon(STRIKE_ID)
	var chain: WeaponData = game.run_state.weapon_stats[CHAIN_ID]
	t.check(chain.damage >= enemy.max_hp and chain.count >= RUN_ENEMIES and chain.reach > RUN_RING * 2.0,
		"the chain kills every test enemy in the ring (needed below)")
	for k: int in RUN_ENEMIES:
		game.enemies.spawn(enemy, game.player.position + Vector2.RIGHT.rotated(TAU * k / RUN_ENEMIES) * RUN_RING)
	game.step(TestUtils.STEP)
	t.check(game.run_state.kills == RUN_ENEMIES and game.enemies.count() == 0,
		"enemies killed by a chain are removed and counted in the same step")
	t.check(game.gems.total_value() == RUN_ENEMIES * enemy.xp_value, "each chain kill drops its XP")
	TestUtils.step_game(game, RUN_FRAMES)
	t.check(game.run_state.strike_ages.size() <= 1, "with nothing to hit, no strikes pile up")
	game.start_run()
	t.check(game.run_state.strike_ages.is_empty() and game.run_state.weapons == [RunState.START_WEAPON_ID],
		"a restart clears the strikes and the extra weapons")
