extends SceneTree
## M8 checks for System messages: template text, the queue's order and dismissal, posting never
## pausing, level-ups posting nothing (the upgrade menu says so), the dismiss action working
## while paused, and the messages a run and the hub post.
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
		_check_level_up_posts_nothing(t, game)
		_check_dismiss_while_paused(t, game)
		_check_defeat_message(t, game)
		game.queue_free()
		await process_frame
	await _check_hub(t)
	t.finish(self)


func _check_text(t: TestUtils) -> void:
	t.check(SystemMessages.text(&"stat_up", { "stat": "Might", "value": 6 }) == "[Stat Up] Might 6",
		"stat_up fills in the stat and value")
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


func _check_level_up_posts_nothing(t: TestUtils, game: Game) -> void:
	_fresh(game)
	game.gems.drop(game.player.position, TWO_LEVELS_XP)
	game.step(TestUtils.STEP)
	t.check(game.run_state.level == 3, "the injected XP gains two levels")
	t.check(game.choosing_upgrade, "the upgrade menu opens")
	t.check(game.messages.queue.shown().is_empty(), "a level-up posts no System message")


## Runs on from the level-up check: the upgrade menu has the tree paused, two picks pending.
func _check_dismiss_while_paused(t: TestUtils, game: Game) -> void:
	t.check(paused and game.choosing_upgrade, "the upgrade menu is open and the tree paused")
	t.check(game.messages.layer > game.upgrade_menu.layer, "messages draw above the upgrade menu")
	game.messages.post(&"boss_spawn")
	var hint: String = SystemMessages.text(&"dismiss_hint", { "key": game.messages.key_name })
	t.check(game.messages.key_name == "F", "the hint names the F key")
	t.check(_first_label(game.messages).text.ends_with(hint), "a status update shows the dismiss hint")
	_press_dismiss()
	t.check(game.messages.queue.shown().is_empty(), "dismiss_message works while paused")
	t.check(game.choosing_upgrade, "pressing dismiss leaves the menu open")
	game.choose_upgrade(game.offered[0].id)
	game.choose_upgrade(game.offered[0].id)
	t.check(not paused, "the run resumes after both picks")


func _check_defeat_message(t: TestUtils, game: Game) -> void:
	_fresh(game)
	game.run_state.hp = 1.0
	game.enemies.spawn(ContentDB.enemy(TestUtils.BASIC_ENEMY_ID), game.player.position)
	game.step(TestUtils.STEP)
	t.check(game.run_state.ended, "the player dies")
	t.check(game.messages.queue.shown()
		== [SystemMessages.text(&"defeat", { "points": GateRewards.DEATH_POINTS })],
		"a death posts the defeat message with its points")
	game.start_run()
	t.check(game.messages.queue.shown().is_empty(), "a restart clears the messages")
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)


func _check_hub(t: TestUtils) -> void:
	Meta.state.award_points(1)
	var hub: Hub = (load(HUB_SCENE) as PackedScene).instantiate() as Hub
	root.add_child(hub)
	await process_frame
	hub.messages.post(&"boss_spawn")
	t.check(not paused, "a hub message does not pause")
	hub.messages.clear()
	hub.status_window.plus_buttons[&"might"].pressed.emit()
	t.check(Meta.state.stat(&"might") == StatCalc.STAT_START + 1, "the + button spends the point")
	t.check(hub.messages.queue.shown().is_empty(), "spending a point by hand posts no message")
	hub.queue_free()
	await process_frame
	Meta.state.use_save(TestUtils.TEST_SAVE_PATH)


func _fresh(game: Game) -> void:
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)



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
