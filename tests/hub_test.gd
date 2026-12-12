extends SceneTree
## M11 checks for the walkable hub (docs/design.md, "The hub"): movement within the bounds,
## solid gates and characters, talking (and what a character says as flags change), the
## instructor's Status Window choice at the end of a scene, locked
## gates, the gate panel, the status pop-up, movement stopping under panels and scenes, where the
## player stands on return from a gate, the hub menu (Esc), and entering a gate from its panel.
## Also character idle animations: the frame clock, frame durations and looping.
## Run: godot --headless --path . --script tests/hub_test.gd

const HUB_SCENE: String = "res://scenes/hub.tscn"
const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_STORY_DIR: String = "res://tests/data/story/"
const TEST_LAYOUT_PATH: String = "res://tests/data/test_hub_layout.tres"
const TEST_GATE_ID: StringName = &"test_gate"
const LOCKED_GATE_ID: StringName = &"test_gate_locked"
const NPC_ID: StringName = &"instructor"
## Relative frame durations for the idle-animation check: frame 1 shows twice as long.
const ANIM_DURATIONS: Array[float] = [1.0, 2.0, 1.0]
## A test scene with several lines.
const LONG_SCENE_ID: StringName = &"test_outro"
## One second of simulation at the fixed step.
const MOVE_FRAMES: int = 60
## Long enough to cross the test hub from side to side.
const CROSS_FRAMES: int = 60 * 10
const MOVE_TOLERANCE: float = 0.5
## How far from a thing's edge the player stands to be in reach of it.
const NEAR_GAP: float = 10.0
## Frames for a deferred scene change to finish.
const SCENE_CHANGE_FRAMES: int = 3


func _initialize() -> void:
	var t := TestUtils.new("hub")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	StoryManager.load_dir(TEST_STORY_DIR)
	TestUtils.skip_opening()
	await process_frame  # scene changes need the tree running
	var hub: Hub = await _load_hub()
	_check_movement(t, hub)
	_check_animation(t, hub)
	await _check_talk(t, hub)
	_check_talk_status(t, hub)
	_check_locked_gate(t, hub)
	await _check_gate_panel(t, hub)
	await _check_status(t, hub)
	await _check_menu(t, hub)
	hub.queue_free()
	Meta.state.current_gate = TEST_GATE_ID
	hub = await _load_hub()
	_check_return(t, hub)
	await _check_enter(t, hub)
	t.finish(self)


func _load_hub() -> Hub:
	var hub: Hub = (load(HUB_SCENE) as PackedScene).instantiate() as Hub
	hub.layout = load(TEST_LAYOUT_PATH) as HubLayout
	hub.set_physics_process(false)  # only explicit step() calls move the player
	root.add_child(hub)
	await process_frame
	return hub


func _check_movement(t: TestUtils, hub: Hub) -> void:
	var bounds: Rect2 = hub.layout.bounds
	t.check(hub.player.position == bounds.get_center(), "a session starts at the center of the hub")
	t.check(not hub.player.health_bar.visible and not hub.is_blocked(), "no health bar, nothing open")
	t.check(hub.world.count() == hub.layout.gate_ids.size() + hub.layout.npcs.size(),
		"the world has a row per placed gate and character")
	var start: Vector2 = hub.player.position
	TestUtils.hold([&"move_down"])
	_steps(hub, MOVE_FRAMES)
	t.check_near(hub.player.position.y - start.y, RunState.BASE_MOVE_SPEED, MOVE_TOLERANCE,
		"holding down for 1 s moves the player at run speed")
	t.check(hub.camera.position == hub.player.position, "the camera follows the player")
	_steps(hub, CROSS_FRAMES)
	t.check_near(hub.player.position.y, bounds.end.y - Player.RADIUS, MOVE_TOLERANCE,
		"the bounds stop the player")
	TestUtils.release_all()
	var npc: int = hub.world.index_of(HubWorld.Kind.NPC, NPC_ID)
	hub.player.position = hub.world.positions[npc] + Vector2.RIGHT * (HubWorld.NPC_RADIUS * 4.0)
	TestUtils.hold([&"move_left"])
	_steps(hub, MOVE_FRAMES)
	TestUtils.release_all()
	t.check(hub.player.position.distance_to(hub.world.positions[npc])
		>= HubWorld.NPC_RADIUS + Player.RADIUS - MOVE_TOLERANCE, "the player cannot walk through a character")
	t.check(hub.world.focus == npc, "a character next to the player is in reach")


## The hub's step moves the idle clock on; frames loop and map onto the sheet's grid.
func _check_animation(t: TestUtils, hub: Hub) -> void:
	var before: float = hub.world.anim_time
	_steps(hub, MOVE_FRAMES)
	t.check_near(hub.world.anim_time - before, MOVE_FRAMES * TestUtils.STEP, 0.001,
		"stepping the hub advances character animations")
	var npc := HubNpc.new()
	npc.sprite_frames = SpriteFrames.new()
	npc.animation = &"default"
	var speed: float = npc.sprite_frames.get_animation_speed(npc.animation)
	for d: float in ANIM_DURATIONS:
		npc.sprite_frames.add_frame(npc.animation, PlaceholderTexture2D.new(), d)
	t.check(npc.frame_at(0.0) == 0 and npc.frame_at(1.5 / speed) == 1, "frames advance with time")
	t.check(npc.frame_at(2.5 / speed) == 1, "a frame with a longer duration stays up longer")
	t.check(npc.frame_at(4.5 / speed) == 0, "the idle animation loops")


## Talking plays the character's scene (with a ! until seen); movement stops meanwhile. The
## interact action works; a set flag changes what the character says.
func _check_talk(t: TestUtils, hub: Hub) -> void:
	var npc: HubNpc = hub.world.npcs[hub.world.focus]
	t.check(HubWorld.has_unseen(npc), "a character with an unseen scene is marked")
	t.check(hub.interact() and hub.dialogue.scene_id == npc.scenes[0], "interact plays the character's scene")
	var before: Vector2 = hub.player.position
	hub.player.animation.play(Player.WALK_ANIMATION)  # as if they were walking when the scene opened
	TestUtils.hold([&"move_right"])
	_steps(hub, MOVE_FRAMES)
	TestUtils.release_all()
	t.check(hub.player.position == before and hub.world.focus == -1, "the player cannot move during a scene")
	t.check(hub.player.animation.animation == Player.IDLE_ANIMATION, "the hero idles during a scene")
	t.check(not hub.interact(), "interact does nothing during a scene")
	while hub.dialogue.is_playing():
		hub.dialogue.advance()
	t.check(Meta.state.has_seen(npc.scenes[0]) and not HubWorld.has_unseen(npc), "the scene is seen, the mark goes")
	t.check(not hub.status_panel.visible, "ending the scene with Next does not open the status window")
	for key: String in StoryManager.scene(npc.scenes[0]).sets_flags:
		t.check(Meta.state.flag(key), "talking sets the scene's flag %s" % key)
	hub.step(TestUtils.STEP)
	await _press(&"interact")
	t.check(hub.dialogue.scene_id == npc.scenes[0], "the interact action talks again (the scene repeats)")
	hub.dialogue.skip()
	Meta.state.set_flag(String(npc.scene_flags[1]), true)
	t.check(Meta.state.talk_scene(npc) == npc.scenes[1] and HubWorld.has_unseen(npc),
		"once its flag is set, the character's newer scene is the one said")


## A character that offers_status shows a Status Window button on the last line of its scene
## only; pressing it ends the scene (seen) and opens the status pop-up. Characters without it
## show no such button.
func _check_talk_status(t: TestUtils, hub: Hub) -> void:
	hub.step(TestUtils.STEP)
	var npc: HubNpc = hub.world.npcs[hub.world.focus]
	t.check(npc.offers_status, "the test instructor offers the status window")
	var scene_id: StringName = Meta.state.talk_scene(npc)
	t.check(hub.interact() and hub.dialogue.has_choice() and hub.dialogue.choice_button.visible,
		"the instructor's one-line scene shows the Status Window button")
	t.check(hub.dialogue.choice_button.text == SystemMessages.text(&"talk_status"),
		"the button reads talk_status")
	hub.dialogue.choice_button.pressed.emit()
	t.check(not hub.dialogue.is_playing() and Meta.state.has_seen(scene_id),
		"pressing it ends the scene, which counts as seen")
	t.check(hub.status_panel.visible, "and opens the status pop-up")
	hub.status_panel.close()
	hub.play_scene(LONG_SCENE_ID, Callable(), hub.status_panel.open)
	t.check(not hub.dialogue.choice_button.visible and not hub.dialogue.has_choice(),
		"earlier lines show no Status Window button")
	hub.dialogue.choose()
	t.check(hub.dialogue.is_playing(), "and the choice cannot end the scene early")
	while hub.dialogue.line_index < StoryManager.scene(LONG_SCENE_ID).lines.size() - 1:
		hub.dialogue.advance()
	t.check(hub.dialogue.choice_button.visible, "the last line shows it")
	hub.dialogue.skip()
	t.check(not hub.status_panel.visible, "skipping the scene does not open the status window")
	hub.play_scene(LONG_SCENE_ID)
	while hub.dialogue.line_index < StoryManager.scene(LONG_SCENE_ID).lines.size() - 1:
		hub.dialogue.advance()
	t.check(not hub.dialogue.choice_button.visible, "a scene played without a choice never shows it")
	hub.dialogue.skip()


func _check_locked_gate(t: TestUtils, hub: Hub) -> void:
	_stand_near(hub, LOCKED_GATE_ID)
	t.check(hub.world.focus == hub.world.index_of(HubWorld.Kind.GATE, LOCKED_GATE_ID), "the locked gate is in reach")
	hub.interact()
	var locked: GateData = ContentDB.gate(LOCKED_GATE_ID)
	var needed: String = Meta.state.display_name(ContentDB.gate(locked.requires))
	t.check(not hub.gate_panel.visible, "a locked gate opens no panel")
	t.check(hub.messages.queue.shown().has(SystemMessages.text(&"gate_locked", { "gate": needed })),
		"a locked gate says which gate to clear first")


func _check_gate_panel(t: TestUtils, hub: Hub) -> void:
	var gate: GateData = ContentDB.gate(TEST_GATE_ID)
	_stand_near(hub, TEST_GATE_ID)
	t.check(hub.interact() and hub.gate_panel.visible and hub.gate_panel.gate_id == TEST_GATE_ID,
		"interact on an open gate opens its panel")
	t.check(hub.gate_panel.enter_button.has_focus(), "the gate panel focuses Enter Gate")
	t.check(hub.gate_panel.reward_label.text
		== SystemMessages.text(&"gate_reward_first", { "points": gate.reward_stat_points })
		and hub.gate_panel.skill_label.visible, "the panel shows the first-clear rewards")
	var before: Vector2 = hub.player.position
	TestUtils.hold([&"move_left"])
	_steps(hub, MOVE_FRAMES)
	TestUtils.release_all()
	t.check(hub.player.position == before, "the player cannot move with the gate panel open")
	await _press(Hub.PAUSE_ACTION)
	t.check(not hub.gate_panel.visible, "the pause action closes the gate panel")
	hub.interact()
	hub.gate_panel.cancel_button.pressed.emit()
	t.check(not hub.gate_panel.visible and not hub.is_blocked(), "Cancel closes the gate panel")


func _check_status(t: TestUtils, hub: Hub) -> void:
	await _press(Hub.STATUS_ACTION)
	t.check(hub.status_panel.visible and hub.is_blocked(), "the status action opens the status pop-up")
	t.check(hub.status_panel.close_button.has_focus(), "with nothing to spend, Close has focus")
	await _press(Hub.STATUS_ACTION)
	t.check(not hub.status_panel.visible, "the status action closes it again")
	hub.toggle_status()
	await _press(Hub.PAUSE_ACTION)
	t.check(not hub.status_panel.visible, "the pause action closes the status pop-up")
	hub.toggle_status()
	hub.status_panel.close_button.pressed.emit()
	t.check(not hub.status_panel.visible and not hub.is_blocked(), "Close closes it")


## Esc while walking opens the hub menu (and closes it); Resume closes it; Return to Title shows
## the title over the hub; Quit Game asks the hub to quit.
func _check_menu(t: TestUtils, hub: Hub) -> void:
	await _press(Hub.PAUSE_ACTION)
	t.check(hub.hub_menu.visible and hub.is_blocked(), "the pause action while walking opens the hub menu")
	t.check(hub.hub_menu.resume_button.has_focus(), "the hub menu focuses Resume")
	t.check(not paused, "the hub menu does not pause the tree")
	await _press(Hub.PAUSE_ACTION)
	t.check(not hub.hub_menu.visible, "the pause action closes the hub menu")
	hub.toggle_menu()
	hub.hub_menu.resume_button.pressed.emit()
	t.check(not hub.hub_menu.visible and not hub.is_blocked(), "Resume closes the hub menu")
	hub.toggle_menu()
	hub.hub_menu.title_button.pressed.emit()
	t.check(not hub.hub_menu.visible and hub.title_panel.visible and hub.is_blocked(),
		"Return to Title shows the title panel")
	t.check(not hub.title_panel.continue_button.disabled, "with a save, Continue is enabled there")
	await _press(Hub.PAUSE_ACTION)
	t.check(hub.title_panel.visible and not hub.hub_menu.visible, "the pause action does nothing on the title")
	hub.title_panel.continue_button.pressed.emit()
	t.check(not hub.is_blocked(), "Continue goes back to walking")
	t.check(hub.hub_menu.quit_requested.is_connected(hub.quit_game), "Quit Game quits through the hub")
	hub.hub_menu.quit_requested.disconnect(hub.quit_game)
	var quits: Array[int] = [0]
	hub.hub_menu.quit_requested.connect(func() -> void: quits[0] += 1)
	hub.toggle_menu()
	hub.hub_menu.quit_button.pressed.emit()
	t.check(quits[0] == 1, "the Quit Game button asks to quit")
	hub.hub_menu.close()


## Back from a gate's run, the player stands in front of that gate, out of its reach.
func _check_return(t: TestUtils, hub: Hub) -> void:
	var gate: Vector2 = hub.layout.gate_position(TEST_GATE_ID)
	t.check(hub.player.position.is_equal_approx(hub.confine(gate + Vector2.DOWN
		* (HubWorld.GATE_RADIUS + Player.RADIUS + Hub.RETURN_GAP))), "the player returns in front of the gate")
	hub.step(TestUtils.STEP)
	t.check(hub.world.focus == -1, "the gate is not in reach on return")


## Enter Gate (intro already seen) starts the run of that gate.
func _check_enter(t: TestUtils, hub: Hub) -> void:
	Meta.state.finish_scene(ContentDB.gate(TEST_GATE_ID).intro_chapter)
	_stand_near(hub, TEST_GATE_ID)
	hub.interact()
	hub.gate_panel.enter_button.pressed.emit()
	for i: int in SCENE_CHANGE_FRAMES:
		await process_frame
	var game: Game = current_scene as Game
	t.check(game != null and game.gate.id == TEST_GATE_ID, "Enter Gate starts that gate's run")
	if game != null:
		game.set_physics_process(false)
	hub.queue_free()


## Puts the player just below a gate, in reach, and steps once.
func _stand_near(hub: Hub, gate_id: StringName) -> void:
	var gate: Vector2 = hub.layout.gate_position(gate_id)
	hub.player.position = gate + Vector2.DOWN * (HubWorld.GATE_RADIUS + Player.RADIUS + NEAR_GAP)
	hub.step(TestUtils.STEP)


func _steps(hub: Hub, frames: int) -> void:
	for i: int in frames:
		hub.step(TestUtils.STEP)


## Sends one press of an input action through the real input path.
func _press(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
