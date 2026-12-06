extends SceneTree
## M10 checks for the story (docs/design.md, "Scene flow" and "Story test"): New Game from the
## title plays the prologue over the hub; a gate's intro plays once before its run; a failed run
## plays no outro; after a clear the outro waits until the hub (even through Restart) and plays
## there; flags, seen scenes and rewards are saved. Continue, and New Game's overwrite confirm.
## Run: godot --headless --path . --script tests/story_test.gd

const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_STORY_DIR: String = "res://tests/data/story/"
const TEST_GATE_ID: StringName = &"test_gate"
## Frames for a deferred scene change to finish.
const SCENE_CHANGE_FRAMES: int = 3
## Invulnerability for runs that must not die: longer than any run here.
const SAFE_SECONDS: float = 1000.0
## Damage that kills any test enemy outright.
const KILL_DAMAGE: float = 1.0e6


func _initialize() -> void:
	var t := TestUtils.new("story")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	StoryManager.load_dir(TEST_STORY_DIR)
	Meta.state.title_shown = false
	var gate: GateData = ContentDB.gate(TEST_GATE_ID)
	t.check(gate != null and gate.intro_chapter != &"" and gate.outro_chapter != &"",
		"the test gate has an intro and an outro")
	await process_frame  # scene changes need the tree running
	if gate != null:
		await _check_new_game(t)
		await _check_intro(t, gate)
		await _check_failed_run(t)
		await _check_outro(t, gate)
		await _check_title(t)
	t.finish(self)


## A fresh session: the title shows with Continue disabled; New Game (no save, so no question)
## plays the prologue line by line; finishing it saves it as seen with its flags.
func _check_new_game(t: TestUtils) -> void:
	var hub: Hub = await _open_hub(t)
	if hub == null:
		return
	t.check(hub.title_panel.visible and hub.title_panel.continue_button.disabled,
		"the title shows on the first hub visit, Continue disabled without a save")
	t.check(not hub.dialogue.is_playing(), "nothing plays behind the title")
	hub.title_panel.new_game_button.pressed.emit()
	var start: StoryManager.Scene = StoryManager.scene(StoryManager.start_scene())
	t.check(not hub.title_panel.visible and Meta.state.has_save(), "New Game without a save starts at once")
	t.check(hub.dialogue.is_playing() and hub.dialogue.scene_id == start.id, "New Game plays the start scene")
	t.check(hub.dialogue.visible and hub.dialogue.next_button.has_focus(), "the dialogue box shows with Next focused")
	var first: StoryManager.Line = start.lines[0]
	t.check(hub.dialogue.text_label.text == first.text
		and hub.dialogue.speaker_label.text == StoryManager.character(first.speaker).display_name
		and hub.dialogue.portrait.color == StoryManager.character(first.speaker).color,
		"the first line shows with its speaker's name and portrait color")
	for i: int in start.lines.size() - 1:
		hub.dialogue.next_button.pressed.emit()
	t.check(hub.dialogue.line_index == start.lines.size() - 1 and hub.dialogue.is_playing(),
		"Next steps through the lines")
	hub.dialogue.next_button.pressed.emit()
	t.check(not hub.dialogue.is_playing() and not hub.dialogue.visible, "Next after the last line ends the scene")
	t.check(Meta.state.has_seen(start.id), "the start scene is recorded as seen")
	var on_disk: Dictionary = SaveSystem.read(TestUtils.TEST_SAVE_PATH)
	t.check(on_disk["seen_scenes"].has(String(start.id)), "the seen start scene is saved")
	for key: String in start.sets_flags:
		t.check(on_disk["flags"].get(key, false) == true, "the start scene's flag %s is saved" % key)
	t.check(Meta.state.next_hub_scene() == &"", "nothing else is due in the hub")


## Entering the gate plays its intro over the hub; skipping it (the pause action) still saves it
## and starts the run.
func _check_intro(t: TestUtils, gate: GateData) -> void:
	var hub: Hub = current_scene as Hub
	if hub == null:
		return
	hub.enter_gate(gate.id)
	t.check(hub.dialogue.is_playing() and hub.dialogue.scene_id == gate.intro_chapter,
		"entering a gate plays its unseen intro first")
	var action: InputEventAction = InputEventAction.new()
	action.action = DialogueBox.SKIP_ACTION
	action.pressed = true
	Input.parse_input_event(action)
	await process_frame
	t.check(not hub.dialogue.is_playing(), "the pause action skips the scene")
	t.check(Meta.state.has_seen(gate.intro_chapter), "a skipped scene counts as seen")
	for key: String in StoryManager.scene(gate.intro_chapter).sets_flags:
		t.check(Meta.state.flag(key), "a skipped scene still sets its flag %s" % key)
	t.check(await _run_scene(t) != null, "the run starts after the intro")


## A death fails the gate: back in the hub no outro plays, and entering again skips the intro.
func _check_failed_run(t: TestUtils) -> void:
	var game: Game = current_scene as Game
	if game == null:
		return
	TestUtils.disarm(game)
	game.run_state.hp = 1.0
	game.enemies.spawn(ContentDB.enemy(&"test_enemy"), game.player.position)
	game.step(TestUtils.STEP)
	t.check(game.run_state.result == GateRewards.RESULT_DEATH, "the run fails by death")
	game.results_panel.hub_button.pressed.emit()
	var hub: Hub = await _open_hub(t, false)
	if hub == null:
		return
	t.check(not hub.title_panel.visible, "the title shows only once per session")
	t.check(not hub.dialogue.is_playing(), "a failed run plays no outro")
	hub.enter_gate(TEST_GATE_ID)
	t.check(not hub.dialogue.is_playing(), "a seen intro does not play again")
	t.check(await _run_scene(t) != null, "the run starts at once")


## A clear, then Restart and Leave Gate: the outro waits for the hub and plays there.
func _check_outro(t: TestUtils, gate: GateData) -> void:
	var game: Game = current_scene as Game
	if game == null:
		return
	game.run_state.invuln_left = SAFE_SECONDS
	TestUtils.disarm(game)
	while not game.run_state.boss_spawned:
		game.step(TestUtils.STEP)
	game.enemies.damage(game.enemies.uids.find(game.run_state.boss_uid), KILL_DAMAGE)
	game.step(TestUtils.STEP)
	t.check(game.run_state.result == GateRewards.RESULT_CLEAR and Meta.state.is_cleared(gate.id),
		"killing the boss clears the gate")
	game.results_panel.restart_button.pressed.emit()
	t.check(not Meta.state.has_seen(gate.outro_chapter), "Restart does not play the outro")
	game.leave_gate()
	game.results_panel.hub_button.pressed.emit()
	var hub: Hub = await _open_hub(t, false)
	if hub == null:
		return
	t.check(hub.dialogue.is_playing() and hub.dialogue.scene_id == gate.outro_chapter,
		"back in the hub, the cleared gate's outro plays")
	t.check(hub.is_blocked(), "the hub is blocked under a scene")
	while hub.dialogue.is_playing():
		hub.dialogue.advance()
	t.check(not hub.is_blocked(), "the hub is free again after the scene")
	var on_disk: Dictionary = SaveSystem.read(TestUtils.TEST_SAVE_PATH)
	for id: StringName in [StoryManager.start_scene(), gate.intro_chapter, gate.outro_chapter]:
		t.check(on_disk["seen_scenes"].has(String(id)), "scene %s is saved as seen" % id)
	for key: String in StoryManager.scene(gate.outro_chapter).sets_flags:
		t.check(on_disk["flags"].get(key, false) == true, "the outro's flag %s is saved" % key)
	t.check(on_disk["cleared_gates"].has(String(gate.id)), "the cleared gate is saved")
	t.check(on_disk["stat_points_unspent"] == gate.reward_stat_points + GateRewards.DEATH_POINTS,
		"the clear's and the death's stat points are saved (leaving gave none)")
	t.check(Meta.state.next_hub_scene() == &"", "a seen outro does not play again")


## A new session with a save: Continue enables and plays nothing due; New Game asks first, Cancel
## keeps the save, Overwrite resets it and plays the start scene again.
func _check_title(t: TestUtils) -> void:
	Meta.state.title_shown = false
	var hub: Hub = await _open_hub(t)
	if hub == null:
		return
	t.check(hub.title_panel.visible and not hub.title_panel.continue_button.disabled,
		"with a save, Continue is enabled")
	hub.title_panel.continue_button.pressed.emit()
	t.check(not hub.title_panel.visible and not hub.dialogue.is_playing(), "Continue opens the hub")
	Meta.state.title_shown = false
	hub = await _open_hub(t)
	if hub == null:
		return
	var points: int = Meta.state.unspent_points()
	hub.title_panel.new_game_button.pressed.emit()
	t.check(hub.title_panel.is_confirming() and hub.title_panel.no_button.has_focus(),
		"with a save, New Game asks first, focused on Cancel")
	hub.title_panel.no_button.pressed.emit()
	t.check(not hub.title_panel.is_confirming() and hub.title_panel.visible
		and Meta.state.unspent_points() == points, "Cancel goes back to the menu and keeps the save")
	hub.title_panel.new_game_button.pressed.emit()
	var esc: InputEventAction = InputEventAction.new()
	esc.action = TitlePanel.CANCEL_ACTION
	esc.pressed = true
	Input.parse_input_event(esc)
	await process_frame
	esc = InputEventAction.new()
	esc.action = TitlePanel.CANCEL_ACTION
	Input.parse_input_event(esc)
	await process_frame
	t.check(not hub.title_panel.is_confirming() and hub.title_panel.visible
		and not hub.hub_menu.visible and Meta.state.unspent_points() == points,
		"the pause action backs out of the overwrite question too")
	hub.title_panel.new_game_button.pressed.emit()
	hub.title_panel.yes_button.pressed.emit()
	var on_disk: Dictionary = SaveSystem.read(TestUtils.TEST_SAVE_PATH)
	t.check(on_disk["cleared_gates"].is_empty() and on_disk["stat_points_unspent"] == 0
		and on_disk["flags"].is_empty() and on_disk["seen_scenes"].is_empty(), "Overwrite resets the save")
	t.check(hub.dialogue.scene_id == StoryManager.start_scene(), "a new game plays the start scene again")


## Goes to the hub (unless a scene change there is already under way) and returns it.
func _open_hub(t: TestUtils, change: bool = true) -> Hub:
	if change:
		Meta.state.go_to_hub()
	await _frames(SCENE_CHANGE_FRAMES)
	t.check(current_scene is Hub, "the hub opens")
	return current_scene as Hub


## Waits for the run scene and stops it stepping by itself. Returns it, or null.
func _run_scene(t: TestUtils) -> Game:
	await _frames(SCENE_CHANGE_FRAMES)
	var game: Game = current_scene as Game
	t.check(game != null, "the run scene opens")
	if game != null:
		game.set_physics_process(false)
	return game


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
