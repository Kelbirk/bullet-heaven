extends SceneTree
## M8 checks for System messages: template text, the queue's order and dismissal, posting never
## pausing, the dismiss action working while paused but never on level-ups, level-ups closing
## with their upgrade pick, and the messages a run and the hub post.
## Run: godot --headless --path . --script tests/message_test.gd

const HUB_SCENE: String = "res://scenes/hub.tscn"
## XP for Lv.1 → Lv.3: 9 + 13 (threshold 5 + 4 × level).
const TWO_LEVELS_XP: int = 22
## Messages posted in the order check: more than fit on screen.
const POSTED: int = SystemMessages.MAX_VISIBLE + 2
## Steps run to show that messages do not time out.
const LONG_WAIT_FRAMES: int = 600


func _initialize() -> void:
	var t := TestUtils.new("message")
	ContentDB.ensure_loaded()
	_check_text(t)
	_check_order_and_dismissal(t)
	var game: Game = t.load_game(self)
	if game != null:
		await process_frame  # let _ready run before stepping
		_check_posting_never_pauses(t, game)
		_check_level_up_messages(t, game)
		_check_dismiss_while_paused(t, game)
		_check_fallback_closes(t, game)
		_check_defeat_message(t, game)
		game.queue_free()
		await process_frame
	await _check_hub(t)
	t.finish(self)


func _check_text(t: TestUtils) -> void:
	t.check(SystemMessages.text(&"level_up", { "level": 3 }) == "[Level Up] Lv.3",
		"level_up fills in the level")
	t.check(SystemMessages.text(&"stat_up", { "stat": "Might", "value": 6 }) == "[Stat Up] Might 6",
		"stat_up fills in the stat and value")
	t.check(SystemMessages.closes_on(&"level_up") == SystemMessages.CLOSE_LEVEL_PICKED,
		"level_up closes on its upgrade pick")
	t.check(SystemMessages.closes_on(&"stat_up") == SystemMessages.CLOSE_DISMISS,
		"status updates close on dismiss")
	for id: StringName in SystemMessages.REQUIRED_IDS:
		t.check(SystemMessages.templates.has(id), "template %s exists" % id)


func _check_order_and_dismissal(t: TestUtils) -> void:
	var queue: SystemMessages = SystemMessages.new()
	t.check(not queue.dismiss(), "dismissing an empty queue does nothing")
	for i: int in POSTED:
		queue.post(&"stat_up", { "stat": "Might", "value": i })
	var shown: Array[String] = queue.shown()
	t.check(shown.size() == SystemMessages.MAX_VISIBLE, "at most MAX_VISIBLE messages are on screen")
	t.check(shown[0] == _stat_text(0) and shown[-1] == _stat_text(SystemMessages.MAX_VISIBLE - 1),
		"the oldest messages show first, in posting order")
	t.check(queue.waiting_count() == POSTED - SystemMessages.MAX_VISIBLE, "the rest wait")
	t.check(queue.dismiss(), "dismiss removes a message")
	shown = queue.shown()
	t.check(shown[0] == _stat_text(1), "dismiss removes the oldest message")
	t.check(shown[-1] == _stat_text(SystemMessages.MAX_VISIBLE), "the next waiting message moves in")
	while queue.dismiss():
		pass
	t.check(queue.shown().is_empty() and queue.waiting_count() == 0, "every message can be dismissed")
	queue.post(&"level_up", { "level": 2 })
	queue.post(&"stat_up", { "stat": "Might", "value": 6 })
	t.check(queue.dismiss() and queue.shown() == [_level_text(2)],
		"dismiss skips a level-up and removes the status update behind it")
	t.check(not queue.dismiss() and queue.shown() == [_level_text(2)], "dismiss never removes a level-up")
	t.check(queue.close(SystemMessages.CLOSE_LEVEL_PICKED) and queue.shown().is_empty(),
		"close removes the level-up")


func _check_posting_never_pauses(t: TestUtils, game: Game) -> void:
	_fresh(game)
	t.check(game.messages.process_mode == Node.PROCESS_MODE_ALWAYS, "the panel works while paused")
	game.messages.post(&"boss_spawn")
	var before: float = game.run_state.run_time
	TestUtils.step_game(game, LONG_WAIT_FRAMES)
	t.check(not paused, "posting does not pause the tree")
	t.check(game.run_state.run_time > before, "the run keeps going with a message up")
	t.check(game.messages.queue.shown() == [SystemMessages.text(&"boss_spawn")],
		"a message does not time out")


func _check_level_up_messages(t: TestUtils, game: Game) -> void:
	_fresh(game)
	game.gems.drop(game.player.position, TWO_LEVELS_XP)
	game.step(TestUtils.STEP)
	t.check(game.run_state.level == 3, "the injected XP gains two levels")
	t.check(game.messages.queue.shown() == [_level_text(2), _level_text(3)],
		"each level-up posts a message, in order")
	var label: Label = _first_label(game.messages)
	t.check(label != null and label.text == _level_text(2), "a level-up shows no dismiss hint")


## Runs on from the level-up check: the upgrade menu has the tree paused, Lv.2 and Lv.3 shown.
func _check_dismiss_while_paused(t: TestUtils, game: Game) -> void:
	t.check(paused and game.choosing_upgrade, "the upgrade menu is open and the tree paused")
	t.check(game.messages.layer > game.upgrade_menu.layer, "messages draw above the upgrade menu")
	game.messages.post(&"boss_spawn")
	var boss: String = SystemMessages.text(&"boss_spawn")
	var hint: String = SystemMessages.text(&"dismiss_hint", { "key": game.messages.key_name })
	t.check(game.messages.key_name == "F", "the hint names the F key")
	t.check(_last_label(game.messages).text.ends_with(hint), "a status update shows the dismiss hint")
	_press_dismiss()
	t.check(game.messages.queue.shown() == [_level_text(2), _level_text(3)],
		"dismiss_message works while paused, on the status update")
	_press_dismiss()
	t.check(game.messages.queue.shown() == [_level_text(2), _level_text(3)],
		"dismiss_message does not close level-ups")
	t.check(game.choosing_upgrade, "pressing dismiss leaves the menu open")
	t.check(boss not in game.messages.queue.shown(), "the status update is gone")
	game.choose_upgrade(game.offered[0].id)
	t.check(game.messages.queue.shown() == [_level_text(3)], "the first pick closes Lv.2")
	game.choose_upgrade(game.offered[0].id)
	t.check(game.messages.queue.shown().is_empty(), "the second pick closes Lv.3")
	t.check(not paused, "the run resumes after both picks")


## A level-up with nothing to offer heals instead of opening the menu; its message closes too.
func _check_fallback_closes(t: TestUtils, game: Game) -> void:
	_fresh(game)
	for upgrade: UpgradeData in ContentDB.upgrades.values():
		game.run_state.upgrade_stacks[upgrade.id] = upgrade.max_stacks
	game.run_state.refresh_stats()
	game.gems.drop(game.player.position, game.run_state.xp_to_next())
	game.step(TestUtils.STEP)
	t.check(game.run_state.level == 2 and not game.choosing_upgrade, "set-up: a level-up with no menu")
	t.check(game.messages.queue.shown().is_empty(), "the fallback heal closes the level-up message")


func _check_defeat_message(t: TestUtils, game: Game) -> void:
	_fresh(game)
	game.run_state.hp = 1.0
	game.enemies.spawn(ContentDB.enemy(Game.PLACEHOLDER_ENEMY_ID), game.player.position)
	game.step(TestUtils.STEP)
	t.check(game.run_state.ended, "the player dies")
	t.check(game.messages.queue.shown()
		== [SystemMessages.text(&"defeat", { "points": Game.DEATH_REWARD_POINTS })],
		"a death posts the defeat message with its points")
	game.start_run()
	t.check(game.messages.queue.shown().is_empty(), "a restart clears the messages")
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)


func _check_hub(t: TestUtils) -> void:
	Meta.state.award_points(1)
	var hub: Hub = (load(HUB_SCENE) as PackedScene).instantiate() as Hub
	root.add_child(hub)
	await process_frame
	hub.status_window.plus_buttons[&"might"].pressed.emit()
	t.check(hub.messages.queue.shown()
		== [SystemMessages.text(&"stat_up", { "stat": "Might", "value": StatCalc.STAT_START + 1 })],
		"spending a point in the hub posts stat_up")
	t.check(not paused, "the hub message does not pause")
	hub.queue_free()
	await process_frame
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)


func _fresh(game: Game) -> void:
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)


func _level_text(level: int) -> String:
	return SystemMessages.text(&"level_up", { "level": level })


func _stat_text(value: int) -> String:
	return SystemMessages.text(&"stat_up", { "stat": "Might", "value": value })


## Sends one dismiss_message press through the viewport, as a real key press would arrive.
func _press_dismiss() -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = MessagePanel.DISMISS_ACTION
	event.pressed = true
	root.push_input(event)


func _message_labels(panel: MessagePanel) -> Array[Label]:
	var out: Array[Label] = []
	for child: Node in panel.rows.get_children():
		if child is PanelContainer:
			out.append(child.get_child(0) as Label)
	return out


func _first_label(panel: MessagePanel) -> Label:
	var labels: Array[Label] = _message_labels(panel)
	return null if labels.is_empty() else labels[0]


func _last_label(panel: MessagePanel) -> Label:
	var labels: Array[Label] = _message_labels(panel)
	return null if labels.is_empty() else labels[-1]
