extends SceneTree
## M12 checks: orbit bodies sit evenly at area and turn at speed degrees/s, hit what they touch
## and the same enemy again only after cooldown; a pulse goes off every cooldown, hits every
## living enemy within area and nothing past it, and shows for lifetime; Intellect and area
## upgrades scale area; grants_weapon cards need the skill unlocked and add a working weapon;
## the bandit camp unlocks the orbit skill; in a run, a pulse kill is counted and drops XP.
## Run: godot --headless --path . --script tests/weapon_kinds_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_ENEMY_ID: StringName = &"test_enemy"
const ORBIT_ID: StringName = &"orbit_blades"
const PULSE_ID: StringName = &"arcane_pulse"
const ORBIT_CARD_ID: StringName = &"orbit_unlock"
const PULSE_CARD_ID: StringName = &"pulse_unlock"
const ORBIT_AREA_CARD_ID: StringName = &"orbit_area"
const BANDIT_CAMP_ID: StringName = &"bandit_camp_e"
const TOUGH_HP: float = 1000.0
const TOLERANCE: float = 0.001
## Geometry check: three bodies at 50 px.
const RING_COUNT: int = 3
const RING_AREA: float = 50.0
## Rotation check: 90 degrees/s for half a second turns 45 degrees.
const TURN_SPEED: float = 90.0
const TURN_TIME: float = 0.5
## Re-hit check: a nearly still body over an enemy, half a second between hits.
const CREEP_SPEED: float = 1.0
const REHIT_COOLDOWN: float = 0.5
const FRAMES_BEFORE_REHIT: int = 25
const FRAMES_AFTER_REHIT: int = 40
## Pulse check: area 100, every second, shown for 0.3 s.
const PULSE_AREA: float = 100.0
const PULSE_COOLDOWN: float = 1.0
const PULSE_LIFETIME: float = 0.3
const PULSE_FRAMES: int = 70
const INSIDE: Vector2 = Vector2(80.0, 0.0)
const EDGE: Vector2 = Vector2(105.0, 0.0)   # center past area, body still inside it
const OUTSIDE: Vector2 = Vector2(120.0, 0.0)
const INTELLECT_POINTS: int = 5
const AREA_CARD_STACKS: int = 2
## Run check: enemies in a ring inside the real pulse's area, clear of the player.
const RUN_ENEMIES: int = 4
const RUN_RING: float = 60.0


func _initialize() -> void:
	var t := TestUtils.new("weapon_kinds")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	var orbit: WeaponData = ContentDB.weapon(ORBIT_ID)
	var pulse: WeaponData = ContentDB.weapon(PULSE_ID)
	var enemy: EnemyData = ContentDB.enemy(TEST_ENEMY_ID)
	t.check(orbit != null and orbit.kind == WeaponData.Kind.ORBIT, "orbit_blades loads as ORBIT")
	t.check(pulse != null and pulse.kind == WeaponData.Kind.PULSE, "arcane_pulse loads as PULSE")
	t.check(enemy != null, "test_enemy loads")
	if orbit != null and pulse != null and enemy != null:
		var tough: EnemyData = enemy.duplicate() as EnemyData
		tough.max_hp = TOUGH_HP
		_check_orbit_geometry(t, orbit)
		_check_orbit_turn(t, orbit)
		_check_orbit_rehit(t, orbit, tough)
		_check_pulse(t, pulse, tough)
		_check_area_scaling(t, orbit)
		_check_cards(t)
		var game: Game = t.load_game(self)
		if game != null:
			await process_frame  # let _ready run before stepping
			_check_run(t, game, pulse, enemy)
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


func _check_orbit_geometry(t: TestUtils, orbit: WeaponData) -> void:
	var ring: WeaponData = orbit.duplicate() as WeaponData
	ring.count = RING_COUNT
	ring.area = RING_AREA
	var origin: Vector2 = Vector2(10.0, 20.0)
	var points: PackedVector2Array = WeaponSystem.orbit_points(ring, 0.0, origin)
	t.check(points.size() == RING_COUNT, "an orbit has count bodies")
	t.check(points[0].is_equal_approx(origin + Vector2(RING_AREA, 0.0)), "the first body sits at the angle")
	var even: bool = true
	for k: int in points.size():
		var next: Vector2 = points[(k + 1) % points.size()] - origin
		even = even and is_equal_approx((points[k] - origin).length(), RING_AREA) \
			and is_equal_approx(absf((points[k] - origin).angle_to(next)), TAU / RING_COUNT)
	t.check(even, "orbit bodies sit evenly spaced at area around the origin")


func _check_orbit_turn(t: TestUtils, orbit: WeaponData) -> void:
	var data: WeaponData = orbit.duplicate() as WeaponData
	data.speed = TURN_SPEED
	var state: RunState = _armed(ORBIT_ID, data)
	var enemies: EnemyManager = EnemyManager.new()
	var projectiles: ProjectileManager = ProjectileManager.new()
	WeaponSystem.new().fire(TURN_TIME, state, Vector2.ZERO, Vector2.RIGHT, enemies, projectiles)
	t.check_near(state.orbit_angles[0], deg_to_rad(TURN_SPEED * TURN_TIME), TOLERANCE,
		"an orbit turns speed degrees per second")
	t.check(projectiles.count() == 0, "an orbit fires no projectiles")
	enemies.free()
	projectiles.free()


func _check_orbit_rehit(t: TestUtils, orbit: WeaponData, tough: EnemyData) -> void:
	var data: WeaponData = orbit.duplicate() as WeaponData
	data.count = 1
	data.speed = CREEP_SPEED
	data.cooldown = REHIT_COOLDOWN
	var state: RunState = _armed(ORBIT_ID, data)
	var enemies: EnemyManager = EnemyManager.new()
	var projectiles: ProjectileManager = ProjectileManager.new()
	var system: WeaponSystem = WeaponSystem.new()
	enemies.spawn(tough, Vector2(data.area, 0.0))   # under the body
	enemies.spawn(tough, Vector2(-data.area, 0.0))  # where no body is
	_tick(system, state, enemies, projectiles)
	t.check_near(enemies.hp[0], TOUGH_HP - data.damage, TOLERANCE, "an orbit body hits the enemy it touches")
	t.check(enemies.hp[1] == TOUGH_HP, "an orbit body misses an enemy it does not touch")
	for i: int in FRAMES_BEFORE_REHIT:
		_tick(system, state, enemies, projectiles)
	t.check_near(enemies.hp[0], TOUGH_HP - data.damage, TOLERANCE,
		"an orbit does not hit the same enemy again before its cooldown")
	for i: int in FRAMES_AFTER_REHIT - FRAMES_BEFORE_REHIT:
		_tick(system, state, enemies, projectiles)
	t.check_near(enemies.hp[0], TOUGH_HP - 2.0 * data.damage, TOLERANCE,
		"an orbit hits the same enemy again once its cooldown has passed")
	enemies.free()
	projectiles.free()


func _check_pulse(t: TestUtils, pulse: WeaponData, tough: EnemyData) -> void:
	var data: WeaponData = pulse.duplicate() as WeaponData
	data.area = PULSE_AREA
	data.cooldown = PULSE_COOLDOWN
	data.lifetime = PULSE_LIFETIME
	var state: RunState = _armed(PULSE_ID, data)
	var enemies: EnemyManager = EnemyManager.new()
	var projectiles: ProjectileManager = ProjectileManager.new()
	var system: WeaponSystem = WeaponSystem.new()
	for pos: Vector2 in [INSIDE, EDGE, OUTSIDE, INSIDE]:
		enemies.spawn(tough, pos)
	enemies.damage(3, TOUGH_HP)  # dead, not yet removed
	_tick(system, state, enemies, projectiles)
	t.check_near(enemies.hp[0], TOUGH_HP - data.damage, TOLERANCE, "a pulse goes off on the first step")
	t.check_near(enemies.hp[1], TOUGH_HP - data.damage, TOLERANCE,
		"a pulse hits an enemy whose body reaches into its area")
	t.check(enemies.hp[2] == TOUGH_HP, "a pulse misses an enemy outside its area")
	t.check(enemies.hp[3] == 0.0, "a pulse skips a dead enemy")
	t.check_near(state.pulse_show_left[0], PULSE_LIFETIME, TOLERANCE, "a pulse shows for lifetime")
	t.check(projectiles.count() == 0, "a pulse fires no projectiles")
	for i: int in PULSE_FRAMES - 1:
		_tick(system, state, enemies, projectiles)
	var expected: int = floori((PULSE_FRAMES - 1) * TestUtils.STEP / PULSE_COOLDOWN) + 1
	t.check_near(enemies.hp[0], TOUGH_HP - expected * data.damage, TOLERANCE,
		"a pulse goes off once per cooldown (%d in %d frames)" % [expected, PULSE_FRAMES])
	t.check(state.pulse_show_left[0] < PULSE_LIFETIME, "the blast fades between pulses")
	enemies.free()
	projectiles.free()


func _check_area_scaling(t: TestUtils, orbit: WeaponData) -> void:
	var smart: Dictionary[StringName, int] = { &"intellect": StatCalc.STAT_START + INTELLECT_POINTS }
	var none: Dictionary[StringName, int] = {}
	t.check_near(StatCalc.weapon_stats(orbit, none, smart).area,
		orbit.area * (1.0 + StatCalc.INTELLECT_AREA_PER_POINT * INTELLECT_POINTS), TOLERANCE,
		"Intellect scales an orbit's area")
	var card: UpgradeData = ContentDB.upgrade(ORBIT_AREA_CARD_ID)
	t.check(card != null and card.target == ORBIT_ID and card.stat == &"area", "orbit_area targets the orbit's area")
	if card != null:
		var stacks: Dictionary[StringName, int] = { ORBIT_AREA_CARD_ID: AREA_CARD_STACKS }
		t.check_near(StatCalc.weapon_stats(orbit, stacks).area,
			orbit.area + card.amount * AREA_CARD_STACKS, TOLERANCE, "area upgrades add to the orbit distance")


func _check_cards(t: TestUtils) -> void:
	var unlocked: Array[StringName] = [RunState.START_WEAPON_ID, ORBIT_ID]
	var state: RunState = RunState.new({}, unlocked)
	t.check(UpgradeManager.is_eligible(state, ContentDB.upgrade(ORBIT_CARD_ID)),
		"the orbit card is offered once the orbit skill is unlocked")
	t.check(not UpgradeManager.is_eligible(state, ContentDB.upgrade(PULSE_CARD_ID)),
		"the pulse card is not offered while the pulse skill is locked")
	UpgradeManager.apply(state, ContentDB.upgrade(ORBIT_CARD_ID))
	t.check(state.weapons.has(ORBIT_ID) and state.orbit_angles.size() == state.weapons.size()
		and state.orbit_rehit.size() == state.weapons.size()
		and state.pulse_show_left.size() == state.weapons.size(),
		"picking the orbit card adds the weapon with its orbit state")
	var gate: GateData = ContentDB.gate(BANDIT_CAMP_ID)
	t.check(gate != null and gate.reward_skill_id == ORBIT_ID, "the bandit camp's first clear unlocks the orbit skill")


func _check_run(t: TestUtils, game: Game, pulse: WeaponData, enemy: EnemyData) -> void:
	TestUtils.release_all()
	game.schedule = []
	game.start_run()
	t.check(pulse.damage >= enemy.max_hp and pulse.area > RUN_RING, "the pulse kills test enemies in the ring (needed below)")
	TestUtils.disarm(game)
	game.run_state.add_weapon(PULSE_ID)
	for k: int in RUN_ENEMIES:
		game.enemies.spawn(enemy, game.player.position + Vector2.RIGHT.rotated(TAU * k / RUN_ENEMIES) * RUN_RING)
	game.step(TestUtils.STEP)
	t.check(game.run_state.kills == RUN_ENEMIES and game.enemies.count() == 0,
		"enemies killed by a pulse are removed and counted in the same step")
	t.check(game.gems.total_value() == RUN_ENEMIES * enemy.xp_value, "each pulse kill drops its XP")
	t.check(game.weapon_fx.state == game.run_state, "the weapon effects draw the current run")
	game.start_run()
	t.check(game.run_state.weapons == [RunState.START_WEAPON_ID], "a restart takes the extra weapons away")
