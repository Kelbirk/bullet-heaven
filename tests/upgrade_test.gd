extends SceneTree
## M6 checks: effective stats ((base + ADD) × MULTIPLY, floors), weighted distinct offers that
## repeat for a seed, eligibility (max_stacks, unowned weapons, grants_weapon only for unlocked
## skills), injected XP opening the menu and pausing, a pick changing the stat it names, one
## menu per pending level, the heal when nothing is left to offer, regen, and a restart that clears it all.
## Run: godot --headless --path . --script tests/upgrade_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_UPGRADE_DIR: String = "res://tests/data/upgrades/"
const TEST_WEAPON_ID: StringName = &"test_weapon"
const GRANT_ID: StringName = &"test_grant_weapon"
const TEST_DAMAGE_ID: StringName = &"test_weapon_damage"
const BOLT_DAMAGE_ID: StringName = &"bolt_damage"
const BOLT_COOLDOWN_ID: StringName = &"bolt_cooldown"
const BOLT_COUNT_ID: StringName = &"bolt_count"
const MAX_HP_ID: StringName = &"max_hp"
const REGEN_ID: StringName = &"regen"
## Lv.1 needs 9 XP; Lv.1 → Lv.4 needs 9 + 13 + 17 = 39.
const ONE_LEVEL_XP: int = 9
const THREE_LEVELS_XP: int = 39
## Draws for the weighting check; a weight-10 entry among 10 + 1 + 1 should win ~83%.
const WEIGHT_DRAWS: int = 1200
const HEAVY_WEIGHT: float = 10.0
const MIN_HEAVY_SHARE: float = 0.7
## Offers drawn while checking that a maxed upgrade never comes back.
const OFFER_ROUNDS: int = 200
const REGEN_FRAMES: int = 60
const HURT: float = 20.0
const FAR: Vector2 = Vector2(5000.0, 0.0)


func _initialize() -> void:
	var t := TestUtils.new("upgrade")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	ContentDB.load_dir(TEST_UPGRADE_DIR)
	_check_stat_calc(t)
	_check_weighted(t)
	_check_eligibility(t)
	_check_max_stacks(t)
	var game: Game = t.load_game(self)
	if game != null:
		await process_frame  # let _ready run before stepping
		_check_menu_opens(t, game)
		_check_pick_changes_stat(t, game)
		_check_multi_level(t, game)
		_check_fallback_heal(t, game)
		_check_regen(t, game)
		_check_restart(t, game)
	t.finish(self)


func _check_stat_calc(t: TestUtils) -> void:
	var bolt: WeaponData = ContentDB.weapon(RunState.START_WEAPON_ID)
	var add: UpgradeData = ContentDB.upgrade(BOLT_DAMAGE_ID)
	var mul: UpgradeData = ContentDB.upgrade(BOLT_COOLDOWN_ID)
	var stacks: Dictionary[StringName, int] = {BOLT_DAMAGE_ID: 2, BOLT_COOLDOWN_ID: 3}
	t.check_near(StatCalc.effective(bolt.damage, bolt.id, &"damage", stacks),
		bolt.damage + 2.0 * add.amount, 0.0001, "ADD stacks add up")
	t.check_near(StatCalc.effective(bolt.cooldown, bolt.id, &"cooldown", stacks),
		bolt.cooldown * pow(mul.amount, 3.0), 0.0001, "MULTIPLY stacks multiply")
	t.check(StatCalc.effective(bolt.speed, bolt.id, &"speed", stacks) == bolt.speed,
		"upgrades for other stats change nothing")
	t.check(StatCalc.effective(bolt.damage, TEST_WEAPON_ID, &"damage", stacks) == bolt.damage,
		"upgrades for other targets change nothing")
	var many: Dictionary[StringName, int] = {BOLT_COOLDOWN_ID: 1000}
	t.check(StatCalc.effective(bolt.cooldown, bolt.id, &"cooldown", many) == StatCalc.FLOORS[&"cooldown"],
		"a stat never drops below its floor")
	var count_stacks: Dictionary[StringName, int] = {BOLT_COUNT_ID: 1}
	var stats: WeaponData = StatCalc.weapon_stats(bolt, count_stacks)
	t.check(stats.count == bolt.count + 1 and bolt.count == 1, "weapon_stats applies int stats")
	t.check(stats != bolt and stats.id == bolt.id, "weapon_stats returns a copy, not the original")


func _check_weighted(t: TestUtils) -> void:
	var pool: Array[UpgradeData] = []
	for i: int in 5:
		var u: UpgradeData = UpgradeData.new()
		u.id = StringName("w%d" % i)
		pool.append(u)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = RunState.UPGRADE_SEED
	var three: Array[UpgradeData] = UpgradeManager.pick_weighted(pool, 3, rng)
	var distinct: bool = three.size() == 3 and three[0] != three[1] and three[1] != three[2] \
		and three[0] != three[2]
	t.check(distinct, "three picks are three distinct upgrades")
	t.check(UpgradeManager.pick_weighted(pool.slice(0, 2), 3, rng).size() == 2,
		"a pool of 2 gives only 2 picks")
	t.check(UpgradeManager.pick_weighted([], 3, rng).is_empty(), "an empty pool gives no picks")
	var a: RandomNumberGenerator = RandomNumberGenerator.new()
	var b: RandomNumberGenerator = RandomNumberGenerator.new()
	a.seed = RunState.UPGRADE_SEED
	b.seed = RunState.UPGRADE_SEED
	t.check(UpgradeManager.pick_weighted(pool, 3, a) == UpgradeManager.pick_weighted(pool, 3, b),
		"the same seed gives the same picks")
	pool[0].weight = HEAVY_WEIGHT
	var small: Array[UpgradeData] = pool.slice(0, 3)
	var heavy: int = 0
	for i: int in WEIGHT_DRAWS:
		if UpgradeManager.pick_weighted(small, 1, rng)[0] == pool[0]:
			heavy += 1
	t.check(float(heavy) / WEIGHT_DRAWS >= MIN_HEAVY_SHARE,
		"a weight-10 upgrade is picked far more often than weight-1 ones (%d / %d)" % [heavy, WEIGHT_DRAWS])


func _check_eligibility(t: TestUtils) -> void:
	t.check(not GRANT_ID in _ids(UpgradeManager.eligible(RunState.new())),
		"a grants_weapon card for a skill that is not unlocked is not eligible")
	var unlocked: Array[StringName] = [RunState.START_WEAPON_ID, TEST_WEAPON_ID]
	var state: RunState = RunState.new({}, unlocked)
	var ids: Array[StringName] = _ids(UpgradeManager.eligible(state))
	t.check(BOLT_DAMAGE_ID in ids and MAX_HP_ID in ids, "owned-weapon and player upgrades are eligible")
	t.check(not TEST_DAMAGE_ID in ids, "an upgrade for a weapon the run lacks is not eligible")
	t.check(GRANT_ID in ids, "a grants_weapon card for an unlocked skill the run lacks is eligible")
	t.check(_ids(UpgradeManager.offers(RunState.new())) == _ids(UpgradeManager.offers(RunState.new())),
		"two fresh runs get the same first offer")
	UpgradeManager.apply(state, ContentDB.upgrade(GRANT_ID))
	t.check(state.weapons.has(TEST_WEAPON_ID) and state.weapon_stats.has(TEST_WEAPON_ID),
		"picking a grants_weapon card adds the weapon")
	ids = _ids(UpgradeManager.eligible(state))
	t.check(not GRANT_ID in ids, "the card for an owned weapon is no longer eligible")
	t.check(TEST_DAMAGE_ID in ids, "upgrades for the new weapon become eligible")


func _check_max_stacks(t: TestUtils) -> void:
	var state: RunState = RunState.new()
	var split: UpgradeData = ContentDB.upgrade(BOLT_COUNT_ID)
	for i: int in split.max_stacks:
		t.check(UpgradeManager.is_eligible(state, split), "eligible below max_stacks (%d)" % i)
		UpgradeManager.apply(state, split)
	t.check(state.stacks_of(BOLT_COUNT_ID) == split.max_stacks, "stacks count every pick")
	t.check(not UpgradeManager.is_eligible(state, split), "not eligible at max_stacks")
	var offered_again: bool = false
	for i: int in OFFER_ROUNDS:
		offered_again = offered_again or BOLT_COUNT_ID in _ids(UpgradeManager.offers(state))
	t.check(not offered_again, "an upgrade at max_stacks is never offered")
	var base: int = ContentDB.weapon(RunState.START_WEAPON_ID).count
	t.check(state.weapon_stats[RunState.START_WEAPON_ID].count == base + split.max_stacks,
		"the stat holds at max_stacks")


func _fresh(game: Game) -> void:
	TestUtils.release_all()
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)


## Drops a gem worth xp on the player and steps once, so it is collected this step.
func _inject_xp(game: Game, xp: int) -> void:
	game.gems.drop(game.player.position, xp)
	game.step(TestUtils.STEP)


func _check_menu_opens(t: TestUtils, game: Game) -> void:
	_fresh(game)
	t.check(not game.choosing_upgrade and not paused, "no menu at run start")
	_inject_xp(game, ONE_LEVEL_XP)
	t.check(game.choosing_upgrade and game.upgrade_menu.visible, "injected XP opens the upgrade menu")
	t.check(paused, "the menu pauses the tree")
	t.check(game.upgrade_menu.process_mode == Node.PROCESS_MODE_ALWAYS, "the menu works while paused")
	t.check(game.offered.size() == UpgradeManager.OFFER_COUNT
		and game.upgrade_menu.cards.size() == UpgradeManager.OFFER_COUNT,
		"the menu shows %d cards" % UpgradeManager.OFFER_COUNT)
	var frame: int = game.run_state.frame
	TestUtils.step_game(game, 10)
	t.check(game.run_state.frame == frame, "step() does nothing while the menu is open")
	game.upgrade_menu.cards[0].pressed.emit()
	t.check(not game.choosing_upgrade and not paused and not game.upgrade_menu.visible,
		"pressing a card closes the menu and resumes")
	t.check(game.run_state.pending_level_ups == 0 and game.run_state.upgrade_stacks.size() == 1,
		"the pick spends the pending level-up and adds one stack")


func _check_pick_changes_stat(t: TestUtils, game: Game) -> void:
	_fresh(game)
	var bolt: WeaponData = ContentDB.weapon(RunState.START_WEAPON_ID)
	var add: UpgradeData = ContentDB.upgrade(BOLT_DAMAGE_ID)
	var base_damage: float = bolt.damage
	game.run_state.add_weapon(bolt.id)  # _fresh() disarmed the run
	_inject_xp(game, ONE_LEVEL_XP)
	game.offered = [add]  # pin the offer so the test can name the card it picks
	game.choose_upgrade(BOLT_DAMAGE_ID)
	t.check_near(game.run_state.weapon_stats[bolt.id].damage, bolt.damage + add.amount, 0.0001,
		"the pick changes the weapon stat it names")
	t.check(bolt.damage == base_damage, "the WeaponData resource itself is untouched")
	game.projectiles.clear()  # the bolt already fired, unupgraded, in the injection step
	game.run_state.weapon_cooldowns[0] = 0.0
	game.player.position = FAR  # nothing to aim at
	game.step(TestUtils.STEP)
	t.check(game.projectiles.count() > 0
		and is_equal_approx(game.projectiles.damage[0], bolt.damage + add.amount),
		"fired projectiles carry the upgraded damage")
	var hp_up: UpgradeData = ContentDB.upgrade(MAX_HP_ID)
	game.run_state.hp -= HURT
	_inject_xp(game, game.run_state.xp_to_next())
	game.offered = [hp_up]
	game.choose_upgrade(MAX_HP_ID)
	t.check(game.run_state.max_hp == RunState.BASE_MAX_HP + hp_up.amount,
		"the pick changes the player stat it names")
	t.check_near(game.run_state.hp, RunState.BASE_MAX_HP - HURT + hp_up.amount, 0.0001,
		"raising max HP heals by the amount it went up")
	t.check(game.player.health_bar.max_hp == game.run_state.max_hp, "the health bar shows the new max HP")


func _check_multi_level(t: TestUtils, game: Game) -> void:
	_fresh(game)
	_inject_xp(game, THREE_LEVELS_XP)
	t.check(game.run_state.pending_level_ups == 3, "set-up: three levels at once")
	var opened: int = 0
	while game.choosing_upgrade and opened < 10:
		opened += 1
		t.check(paused, "the tree stays paused between menus (%d)" % opened)
		game.choose_upgrade(game.offered[0].id)
	t.check(opened == 3, "the menu opens once per pending level (%d)" % opened)
	t.check(not paused and game.run_state.pending_level_ups == 0, "the run resumes after the last pick")


func _check_fallback_heal(t: TestUtils, game: Game) -> void:
	_fresh(game)
	for upgrade: UpgradeData in ContentDB.upgrades.values():
		game.run_state.upgrade_stacks[upgrade.id] = upgrade.max_stacks
	game.run_state.refresh_stats()
	game.run_state.hp = 1.0
	t.check(UpgradeManager.offers(game.run_state).is_empty(), "set-up: nothing left to offer")
	_inject_xp(game, ONE_LEVEL_XP)
	t.check(not game.choosing_upgrade and not paused, "with nothing to offer no menu opens")
	t.check(game.run_state.pending_level_ups == 0, "the level-up is still spent")
	# The maxed regen upgrade also heals during that step.
	var regen_step: float = game.run_state.regen * TestUtils.STEP
	t.check_near(game.run_state.hp,
		1.0 + regen_step + game.run_state.max_hp * UpgradeManager.FALLBACK_HEAL_FRACTION, 0.0001,
		"it heals 20% of max HP instead")


func _check_regen(t: TestUtils, game: Game) -> void:
	_fresh(game)
	game.run_state.hp -= HURT
	TestUtils.step_game(game, REGEN_FRAMES)
	t.check(game.run_state.hp == RunState.BASE_MAX_HP - HURT, "no regen before upgrades")
	var regen: UpgradeData = ContentDB.upgrade(REGEN_ID)
	UpgradeManager.apply(game.run_state, regen)
	TestUtils.step_game(game, REGEN_FRAMES)
	t.check_near(game.run_state.hp, RunState.BASE_MAX_HP - HURT + regen.amount, 0.001,
		"regen restores its amount per second")
	t.check(game.player.health_bar.hp == game.run_state.hp, "the health bar follows regen")


func _check_restart(t: TestUtils, game: Game) -> void:
	_fresh(game)
	UpgradeManager.apply(game.run_state, ContentDB.upgrade(MAX_HP_ID))
	_inject_xp(game, ONE_LEVEL_XP)
	t.check(game.choosing_upgrade, "set-up: menu open with an upgrade applied")
	game.start_run()
	t.check(not game.choosing_upgrade and not paused and not game.upgrade_menu.visible,
		"a restart closes the menu and unpauses")
	t.check(game.run_state.upgrade_stacks.is_empty() and game.run_state.max_hp == RunState.BASE_MAX_HP,
		"a restart clears upgrades and stats")


func _ids(upgrades: Array[UpgradeData]) -> Array[StringName]:
	var out: Array[StringName] = []
	for u: UpgradeData in upgrades:
		out.append(u.id)
	return out
