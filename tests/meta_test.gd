extends SceneTree
## M7 checks for permanent progress: the stat formulas, spending points (saved at once, capped
## per stat), runs copying the permanent stats at their start, a death awarding a point, the
## display-name lookup, the hub's status window, and the hub ↔ run scene changes.
## Run: godot --headless --path . --script tests/meta_test.gd

const HUB_SCENE: String = "res://scenes/hub.tscn"
## Points spent in the run check, on every stat.
const SPENT: int = 3
const FLOAT_TOLERANCE: float = 0.0001
## Frames allowed for a deferred scene change to finish.
const SCENE_CHANGE_FRAMES: int = 3


func _initialize() -> void:
	var t := TestUtils.new("meta")
	ContentDB.ensure_loaded()
	_check_formulas(t)
	_check_spending(t)
	_check_display_name(t)
	var game: Game = t.load_game(self)
	if game != null:
		await process_frame  # let _ready run before stepping
		_check_run_stats(t, game)
		_check_death_reward(t, game)
		game.queue_free()
		await process_frame
	await _check_hub(t)
	await _check_scene_flow(t)
	t.finish(self)


func _check_formulas(t: TestUtils) -> void:
	var none: Dictionary[StringName, int] = {}
	t.check(StatCalc.permanent_base(10.0, &"damage", none) == 10.0, "no stats means no bonus")
	var stats: Dictionary[StringName, int] = {
		&"might": 2, &"agility": 2, &"vitality": 2, &"intellect": 2, &"perception": 2,
	}
	t.check_near(StatCalc.permanent_base(10.0, &"damage", stats), 11.0, FLOAT_TOLERANCE, "Might: +5% damage per point")
	t.check_near(StatCalc.permanent_base(1.0, &"cooldown", stats), 0.98 * 0.98, FLOAT_TOLERANCE,
		"Agility: cooldown × 0.98 per point")
	t.check_near(StatCalc.permanent_base(50.0, &"max_hp", stats), 70.0, FLOAT_TOLERANCE, "Vitality: +10 max HP per point")
	t.check_near(StatCalc.permanent_base(0.0, &"regen", stats), 0.2, FLOAT_TOLERANCE, "Vitality: +0.1 regen per point")
	t.check_near(StatCalc.permanent_base(1.0, &"xp_gain", stats), 1.06, FLOAT_TOLERANCE, "Intellect: +3% XP per point")
	t.check_near(StatCalc.permanent_base(100.0, &"area", stats), 104.0, FLOAT_TOLERANCE, "Intellect: +2% area per point")
	t.check_near(StatCalc.permanent_base(80.0, &"pickup_radius", stats), 86.4, FLOAT_TOLERANCE,
		"Perception: +4% pickup radius per point")
	t.check_near(StatCalc.permanent_base(0.0, &"crit_chance", stats), 0.02, FLOAT_TOLERANCE,
		"Perception: +1% crit chance per point")
	t.check(StatCalc.permanent_base(300.0, &"speed", stats) == 300.0, "stats without a formula are unchanged")


func _check_spending(t: TestUtils) -> void:
	t.check(Meta.state.unspent_points() == 0 and Meta.state.stat(&"might") == StatCalc.STAT_START,
		"a test starts from a fresh save")
	t.check(not Meta.state.spend_point(&"might"), "no point can be spent with none unspent")
	Meta.state.award_points(2)
	t.check(not Meta.state.spend_point(&"luck"), "an unknown stat cannot take a point")
	t.check(Meta.state.spend_point(&"might"), "an unspent point can be spent")
	t.check(Meta.state.stat(&"might") == StatCalc.STAT_START + 1 and Meta.state.unspent_points() == 1,
		"spending moves one point into the stat")
	var on_disk: Dictionary = SaveSystem.read(TestUtils.TEST_SAVE_PATH)
	t.check(on_disk["stats"]["might"] == StatCalc.STAT_START + 1 and on_disk["stat_points_unspent"] == 1,
		"spending saves at once")
	Meta.state.data = SaveSystem.defaults()
	Meta.state.load_save()
	t.check(Meta.state.stat(&"might") == StatCalc.STAT_START + 1, "spent points survive a reload")

	Meta.state.award_points(StatCalc.MAX_POINTS_PER_STAT + 2)
	var spent: int = 0
	while Meta.state.spend_point(&"agility"):
		spent += 1
	t.check(spent == StatCalc.MAX_POINTS_PER_STAT,
		"a stat takes at most %d points (took %d)" % [StatCalc.MAX_POINTS_PER_STAT, spent])
	t.check(Meta.state.stat(&"agility") == StatCalc.stat_max() and not Meta.state.can_spend(&"agility"),
		"a capped stat stops at its max")
	t.check(Meta.state.unspent_points() == 3, "points refused by the cap stay unspent")
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)


func _check_display_name(t: TestUtils) -> void:
	var bolt: WeaponData = ContentDB.weapon(RunState.START_WEAPON_ID)
	t.check(Meta.state.display_name(bolt) == bolt.fantasy_name, "before the reveal the fantasy name shows")
	Meta.state.set_flag(Meta.TRUTH_FLAG, true)
	t.check(Meta.state.display_name(bolt) == bolt.real_name, "after the reveal the real name shows")
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)


func _check_run_stats(t: TestUtils, game: Game) -> void:
	var base: RunState = game.run_state
	var bolt: WeaponData = base.weapon_stats[RunState.START_WEAPON_ID]
	Meta.state.award_points(SPENT * StatCalc.PERMANENT_STATS.size())
	for stat: StringName in StatCalc.PERMANENT_STATS:
		for i: int in SPENT:
			Meta.state.spend_point(stat)
	t.check(game.run_state.max_hp == RunState.BASE_MAX_HP, "spending during a run does not change it")
	game.start_run()
	var s: RunState = game.run_state
	t.check_near(s.max_hp, RunState.BASE_MAX_HP + SPENT * StatCalc.VITALITY_HP_PER_POINT, FLOAT_TOLERANCE,
		"the next run has Vitality's max HP")
	t.check(s.hp == s.max_hp, "the next run starts at full HP")
	t.check(s.regen > base.regen and s.xp_gain > base.xp_gain and s.pickup_radius > base.pickup_radius
		and s.crit_chance > base.crit_chance, "the next run has the other player stat bonuses")
	var boosted: WeaponData = s.weapon_stats[RunState.START_WEAPON_ID]
	t.check(boosted.damage > bolt.damage and boosted.cooldown < bolt.cooldown,
		"the next run's skills have Might's damage and Agility's cooldown")
	t.check(s.stats[&"might"] == StatCalc.STAT_START + SPENT, "the run holds a copy of the stats")
	Meta.state.award_points(1)
	Meta.state.spend_point(&"vitality")
	t.check(s.stats[&"vitality"] == StatCalc.STAT_START + SPENT, "the run's copy does not follow MetaState")
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)
	game.start_run()


func _check_death_reward(t: TestUtils, game: Game) -> void:
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)
	game.run_state.hp = 1.0
	game.enemies.spawn(ContentDB.enemy(TestUtils.BASIC_ENEMY_ID), game.player.position)
	game.step(TestUtils.STEP)
	t.check(game.run_state.ended, "the player dies")
	t.check(game.run_state.reward_points == GateRewards.DEATH_POINTS, "a death earns its stat point")
	t.check(Meta.state.unspent_points() == GateRewards.DEATH_POINTS, "the point is awarded")
	t.check(SaveSystem.read(TestUtils.TEST_SAVE_PATH)["stat_points_unspent"] == GateRewards.DEATH_POINTS,
		"the point is saved")
	t.check(game.results_panel.reward_label.text == ResultsPanel.REWARD_FORMAT % GateRewards.DEATH_POINTS,
		"the results panel shows the point")
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)


func _check_hub(t: TestUtils) -> void:
	TestUtils.skip_opening()
	var hub: Hub = (load(HUB_SCENE) as PackedScene).instantiate() as Hub
	root.add_child(hub)
	await process_frame
	var window: StatusWindow = hub.status_window
	t.check(window.plus_buttons.size() == StatCalc.PERMANENT_STATS.size(), "the status window has a + per stat")
	t.check(window.first_enabled_button() == null, "with no points every + is disabled")
	hub.toggle_status()
	t.check(hub.status_panel.visible and hub.status_panel.close_button.has_focus(),
		"with nothing to spend, the status pop-up focuses Close")
	Meta.state.award_points(1)
	t.check(window.first_enabled_button() != null, "an awarded point enables the + buttons")
	t.check(window.points_label.text == StatusWindow.POINTS_FORMAT % 1, "the window shows the unspent point")
	window.plus_buttons[&"might"].pressed.emit()
	t.check(Meta.state.stat(&"might") == StatCalc.STAT_START + 1, "pressing + spends the point")
	t.check(window.value_labels[&"might"].text == StatusWindow.VALUE_FORMAT % [StatCalc.STAT_START + 1,
		StatCalc.stat_max()], "the window shows the new value")
	t.check(window.effect_labels[&"might"].text == StatusWindow.MIGHT_FORMAT % 5, "the window shows the new effect")
	t.check(window.first_enabled_button() == null, "with the point spent every + is disabled again")
	t.check(window.skills_list.get_child_count() == Meta.state.unlocked_skills().size(),
		"the window lists every unlocked skill")
	hub.queue_free()
	await process_frame
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)


func _check_scene_flow(t: TestUtils) -> void:
	TestUtils.skip_opening()
	Meta.state.go_to_hub()
	await _frames(SCENE_CHANGE_FRAMES)
	t.check(current_scene is Hub, "go_to_hub opens the hub")
	if current_scene is Hub:
		var hub: Hub = current_scene
		hub.open_gate(ContentDB.campaign_gates()[0].id)
		hub.gate_panel.enter_button.pressed.emit()
		t.check(hub.dialogue.is_playing(), "a gate with an unseen intro plays it first")
		hub.dialogue.skip()
		await _frames(SCENE_CHANGE_FRAMES)
	t.check(current_scene is Game, "a gate button starts a run")
	if current_scene is Game:
		(current_scene as Game).results_panel.hub_button.pressed.emit()
		await _frames(SCENE_CHANGE_FRAMES)
	t.check(current_scene is Hub, "Return to Hub goes back to the hub")


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
