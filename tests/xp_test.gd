extends SceneTree
## M5 checks: the XP threshold 5 + 4 × level from Lv.1, overflow and multi-level gains, kill →
## gem → XP, the magnet (radius, follow, collect), the 400-gem cap, the HUD's XP bar, level
## label and timer, and a restart that resets it all. Gems worth more show a higher tier.
## Run: godot --headless --path . --script tests/xp_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_ENEMY_ID: StringName = &"test_enemy"
## Well inside and well outside the base pickup radius.
const NEAR: Vector2 = Vector2(40.0, 0.0)
const FAR: Vector2 = Vector2(400.0, 0.0)
## Long enough for a gem from NEAR to reach the player.
const PULL_FRAMES: int = 30
const GEM_VALUE: int = 3
## A big injection: Lv.1 → Lv.4 needs 9 + 13 + 17 = 39; 41 leaves 2 over.
const BIG_XP: int = 41
const BIG_LEVELS: int = 3
const BIG_LEFTOVER: float = 2.0
## Run time for the timer check: 1 min 5 s.
const TIMER_FRAMES: int = 65 * 60
const TIMER_TEXT: String = "01:05"


## Gems worth more are drawn bigger, one tier per threshold.
func _check_tiers(t: TestUtils) -> void:
	var mins: PackedInt32Array = XpManager.TIER_MIN_VALUES
	t.check(mins.size() == XpManager.TIER_SIZES.size() and mins.size() == XpManager.TIER_COLORS.size(),
		"every gem tier has a size and a color")
	t.check(XpManager.tier(1) == 0, "a 1 XP gem is the lowest tier")
	for k: int in range(1, mins.size()):
		t.check(mins[k] > mins[k - 1] and XpManager.TIER_SIZES[k] > XpManager.TIER_SIZES[k - 1],
			"tier %d needs more XP and draws bigger than tier %d" % [k, k - 1])
		t.check(XpManager.tier(mins[k]) == k and XpManager.tier(mins[k] - 1) == k - 1,
			"a gem worth %d is tier %d" % [mins[k], k])


func _initialize() -> void:
	var t := TestUtils.new("xp")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	_check_threshold(t)
	_check_multi_level(t)
	_check_gem_cap(t)
	_check_tiers(t)
	var game: Game = t.load_game(self)
	if game != null:
		await process_frame  # let _ready run before stepping
		_check_kill_drops_gem(t, game)
		_check_magnet(t, game)
		_check_signals_and_hud(t, game)
		_check_timer(t, game)
		_check_restart(t, game)
	t.finish(self)


func _check_threshold(t: TestUtils) -> void:
	var state: RunState = RunState.new()
	t.check(state.level == 1 and state.xp == 0.0, "a run starts at Lv.1 with 0 XP")
	t.check(state.xp_to_next() == 9, "Lv.1 needs 5 + 4 × 1 = 9 XP")
	t.check(state.add_xp(8.0) == 0 and state.level == 1, "8 XP does not level up")
	t.check(state.add_xp(1.0) == 1 and state.level == 2, "the 9th XP reaches Lv.2")
	t.check(state.xp == 0.0, "exactly the threshold leaves 0 XP over")
	t.check(state.xp_to_next() == 13, "Lv.2 needs 5 + 4 × 2 = 13 XP")
	t.check(state.pending_level_ups == 1, "one level gained means one pending level-up")
	t.check(state.add_xp(0.0) == 0 and state.add_xp(-5.0) == 0 and state.xp == 0.0,
		"zero or negative XP changes nothing")
	state.xp_gain = 2.0
	state.add_xp(3.0)
	t.check(state.xp == 6.0, "xp_gain scales pickups")
	state.ended = true
	state.add_xp(100.0)
	t.check(state.xp == 6.0 and state.level == 2, "an ended run gains no XP")


func _check_multi_level(t: TestUtils) -> void:
	var state: RunState = RunState.new()
	t.check(state.add_xp(BIG_XP) == BIG_LEVELS, "one large pickup can gain several levels")
	t.check(state.level == 1 + BIG_LEVELS, "the level counts every level gained")
	t.check(state.xp == BIG_LEFTOVER, "the overflow carries into the next level")
	t.check(state.pending_level_ups == BIG_LEVELS, "each level gained is one pending level-up")


func _check_gem_cap(t: TestUtils) -> void:
	var gems: XpManager = XpManager.new()
	for i: int in XpManager.MAX_GEMS:
		gems.drop(Vector2(i * 10.0, 0.0), 1)
	t.check(gems.count() == XpManager.MAX_GEMS, "gems drop up to the cap")
	gems.drop(Vector2(52.0, 0.0), GEM_VALUE)
	t.check(gems.count() == XpManager.MAX_GEMS, "a drop past the cap adds no gem")
	t.check(gems.total_value() == XpManager.MAX_GEMS + GEM_VALUE, "no XP is lost at the cap")
	t.check(gems.values[5] == 1 + GEM_VALUE, "the value goes to the nearest gem")
	gems.drop(Vector2.ZERO, 0)
	t.check(gems.total_value() == XpManager.MAX_GEMS + GEM_VALUE, "a zero-value drop is ignored")
	gems.free()


func _fresh(game: Game) -> void:
	TestUtils.release_all()
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)


func _check_kill_drops_gem(t: TestUtils, game: Game) -> void:
	_fresh(game)
	var data: EnemyData = ContentDB.enemy(TEST_ENEMY_ID)
	var where: Vector2 = FAR
	var row: int = game.enemies.spawn(data, where)
	game.enemies.damage(row, data.max_hp)
	game.step(TestUtils.STEP)
	t.check(game.enemies.count() == 0 and game.run_state.kills == 1, "the killed enemy is removed")
	t.check(game.gems.count() == 1, "a killed enemy drops one gem")
	# The enemy still takes its Move step before Resolve removes it.
	t.check(game.gems.count() == 1
		and game.gems.positions[0].distance_to(where) <= data.speed * TestUtils.STEP + 0.001,
		"the gem lies where the enemy died")
	t.check(game.gems.count() == 1 and game.gems.values[0] == data.xp_value,
		"the gem is worth the enemy's xp_value")
	t.check(game.run_state.xp == 0.0, "a gem out of reach gives no XP")
	# Walk onto it: the kill → gem → XP chain.
	game.player.position = where - NEAR
	TestUtils.step_game(game, PULL_FRAMES)
	t.check(game.gems.count() == 0, "the player picks the gem up")
	t.check(game.run_state.xp == data.xp_value, "picking it up adds its XP")


func _check_magnet(t: TestUtils, game: Game) -> void:
	_fresh(game)
	game.gems.drop(FAR, GEM_VALUE)
	TestUtils.step_game(game, PULL_FRAMES)
	t.check(game.gems.count() == 1 and game.gems.positions[0] == FAR,
		"a gem outside the pickup radius stays put")
	game.gems.drop(NEAR, GEM_VALUE)
	game.step(TestUtils.STEP)
	t.check(game.gems.magnetized[1] == 1, "a gem inside the pickup radius is magnetized")
	t.check(game.gems.positions[1].length() < NEAR.length(), "a magnetized gem moves toward the player")
	# Run away: the gem keeps following even outside the radius.
	TestUtils.hold([&"move_left"])
	TestUtils.step_game(game, PULL_FRAMES)
	TestUtils.release_all()
	t.check(game.gems.count() == 1, "a magnetized gem catches a fleeing player")
	t.check(game.run_state.xp == GEM_VALUE, "the caught gem gives exactly its value")
	t.check(game.gems.positions[0] == FAR, "the far gem is still untouched")


func _check_signals_and_hud(t: TestUtils, game: Game) -> void:
	_fresh(game)
	var levels: Array[int] = []
	var on_level: Callable = func(level: int) -> void: levels.append(level)
	game.leveled_up.connect(on_level)
	game.gems.drop(NEAR, BIG_XP)
	TestUtils.step_game(game, PULL_FRAMES)
	game.leveled_up.disconnect(on_level)
	t.check(levels == [2, 3, 4], "leveled_up fires once per level, in order (%s)" % [levels])
	t.check(game.run_state.pending_level_ups == BIG_LEVELS, "the run holds the pending level-ups")
	var state: RunState = game.run_state
	t.check(game.hud.xp_bar.max_value == state.xp_to_next(), "the XP bar's max is the next threshold")
	t.check(game.hud.xp_bar.value == state.xp, "the XP bar shows the current XP")
	t.check(game.hud.level_label.text == "Lv.%d" % state.level, "the level label shows the level")
	t.check(game.hud.xp_label.text == "%d / %d" % [state.xp, state.xp_to_next()],
		"the XP label shows XP / needed")


func _check_timer(t: TestUtils, game: Game) -> void:
	_fresh(game)
	t.check(game.hud.time_label.text == "00:00", "the timer starts at 00:00")
	game.player.position = FAR  # nothing to touch; just let time pass
	TestUtils.step_game(game, TIMER_FRAMES)
	t.check(game.hud.time_label.text == TIMER_TEXT, "the timer shows mm:ss (%s)" % game.hud.time_label.text)
	t.check(Hud.format_time(0.0) == "00:00" and Hud.format_time(59.99) == "00:59"
		and Hud.format_time(600.0) == "10:00", "format_time rounds down to whole seconds")


func _check_restart(t: TestUtils, game: Game) -> void:
	_fresh(game)
	game.gems.drop(NEAR, BIG_XP)
	game.gems.drop(FAR, GEM_VALUE)
	TestUtils.step_game(game, PULL_FRAMES)
	t.check(game.run_state.level > 1 and game.gems.count() == 1, "set-up: levels gained, a gem left")
	game.start_run()
	t.check(game.run_state.level == 1 and game.run_state.xp == 0.0
		and game.run_state.pending_level_ups == 0, "a restart resets level and XP")
	t.check(game.gems.count() == 0, "a restart clears the gems")
	t.check(game.hud.level_label.text == "Lv.1" and game.hud.xp_bar.value == 0.0,
		"a restart resets the XP bar and level label")
	t.check(game.hud.time_label.text == "00:00", "a restart resets the timer")
