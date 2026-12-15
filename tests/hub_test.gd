extends SceneTree
## M11 checks for the walkable hub (docs/design.md, "The hub"): movement within the bounds,
## solid gates and characters, talking (and what a character says as flags change), the
## instructor's Status Window choice at the end of a scene, locked
## gates, the gate panel, the status pop-up, movement stopping under panels and scenes, where the
## player stands on return from a gate, the hub menu (Esc), and entering a gate from its panel.
## Also character idle animations: the frame clock, frame durations and looping, and a layout's
## floors and walls: the feet stop at a floor's edge and at a wall, and slide along it.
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
## Floors and walls check: a floor around the start, a wall above it wider than one second's
## diagonal walk, and the feet this far below the player's position.
const WALL_FLOOR: Rect2 = Rect2(-300.0, -150.0, 600.0, 300.0)
const WALL: Rect2 = Rect2(-200.0, -100.0, 400.0, 40.0)
const WALL_FOOT_OFFSET: float = 20.0
## Tile grid check: a room of 3x2 floor tiles in a ring of walls, centered on the start, and a
## solid prop on its right half.
const TILES_PATH: String = "res://data/hub/hub1_tiles.tres"
const TILE_ROOM: PackedStringArray = ["#####", "#...#", "#...#", "#####"]
const TILE_ROOM_SCALE: int = 3
const PROP_TEXTURE: String = "res://assets/Desk.png"
const PROP_OFFSET: Vector2 = Vector2(96.0, 0.0)
const PROP_SOLID: Rect2i = Rect2i(0, 0, 16, 48)
## Stretch check: the desk picture stretched to this size, keeping this many edge pixels.
const STRETCH_SIZE: Vector2i = Vector2i(70, 100)
const STRETCH_EDGE: int = 10
## Animated prop check: a looping prop drawn live at the characters' scale.
const ANIMATED_PROP_FRAMES: String = "res://data/hub/brazier.tres"
## A blocked step is refused whole, so the player stops up to one step short of a floor's edge.
const STEP_DISTANCE: float = RunState.BASE_MOVE_SPEED * TestUtils.STEP


func _initialize() -> void:
	var t := TestUtils.new("hub")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	StoryManager.load_dir(TEST_STORY_DIR)
	TestUtils.skip_opening()
	await process_frame  # scene changes need the tree running
	var hub: Hub = await _load_hub()
	_check_movement(t, hub)
	_check_walls(t, hub)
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
	t.check(hub.camera.position == hub.player.position.round(), "the camera follows the player, to the pixel")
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
## The test layout has no floors or walls; this gives it some, then puts it and the player back.
func _check_walls(t: TestUtils, hub: Hub) -> void:
	var layout: HubLayout = hub.layout
	var was: Vector2 = hub.player.position
	layout.floors = [WALL_FLOOR]
	layout.walls = [WALL]
	layout.foot_offset = WALL_FOOT_OFFSET
	var start: Vector2 = layout.bounds.get_center()
	hub.player.position = start
	TestUtils.hold([&"move_down"])
	_steps(hub, MOVE_FRAMES * 2)
	t.check_near(hub.player.position.y, WALL_FLOOR.end.y - Player.RADIUS - WALL_FOOT_OFFSET,
		STEP_DISTANCE, "the floor's edge stops the player's feet")
	TestUtils.release_all()
	hub.player.position = start
	TestUtils.hold([&"move_up", &"move_right"])
	_steps(hub, MOVE_FRAMES)
	TestUtils.release_all()
	t.check_near(hub.player.position.y, WALL.end.y + Player.RADIUS - WALL_FOOT_OFFSET,
		STEP_DISTANCE, "a wall stops the player's feet")
	t.check(hub.player.position.x > start.x, "the player slides along a wall")
	layout.floors = []
	layout.walls = []
	layout.foot_offset = 0.0
	_check_tiles(t, hub, start)
	hub.player.position = was
	_steps(hub, 1)


## A tile grid: walls stop the feet, a solid prop stops them, and the map bakes at tile_scale.
## Puts the layout back without a grid.
func _check_tiles(t: TestUtils, hub: Hub, start: Vector2) -> void:
	var layout: HubLayout = hub.layout
	layout.tiles = load(TILES_PATH) as HubTiles
	layout.tile_rows = TILE_ROOM
	layout.tile_scale = TILE_ROOM_SCALE
	layout.map_center = start
	var prop: HubProp = HubProp.new()
	prop.texture = load(PROP_TEXTURE) as Texture2D
	prop.position = start + PROP_OFFSET
	prop.solid = PROP_SOLID
	layout.props = [prop]
	hub.world.setup(layout)
	var tile: float = layout.tile_world_size()
	t.check(hub.world.map_texture != null
		and hub.world.map_texture.get_size() == Vector2(TILE_ROOM[0].length(), TILE_ROOM.size()) * tile,
		"the tile grid bakes into a map at tile_scale")
	t.check(layout.tile_at(start) == HubLayout.FLOOR_TILE, "the room's middle is floor")
	hub.player.position = start
	TestUtils.hold([&"move_down"])
	_steps(hub, MOVE_FRAMES)
	TestUtils.release_all()
	t.check_near(hub.player.position.y, layout.map_origin().y + (TILE_ROOM.size() - 1) * tile - Player.RADIUS,
		STEP_DISTANCE, "a wall tile stops the player's feet")
	hub.player.position = start
	TestUtils.hold([&"move_right"])
	_steps(hub, MOVE_FRAMES)
	TestUtils.release_all()
	t.check_near(hub.player.position.x, layout.solid_rect(prop).position.x - Player.RADIUS,
		STEP_DISTANCE, "a solid prop stops the player's feet")
	layout.tiles = null
	layout.tile_rows = []
	layout.props = []
	layout.map_center = Vector2.ZERO
	hub.world.setup(layout)
	t.check(hub.world.map_texture == null, "a layout without a grid has no map")
	_check_stretch(t, prop)
	_check_animated_prop(t, hub)


## Looping and detailed props are drawn at SpriteLoop.ART_SCALE and left out of the baked map;
## baking leaves textures as they were.
func _check_animated_prop(t: TestUtils, hub: Hub) -> void:
	var layout: HubLayout = hub.layout
	var prop: HubProp = HubProp.new()
	prop.sprite_frames = load(ANIMATED_PROP_FRAMES) as SpriteFrames
	t.check(layout.prop_rect(prop).size == Vector2(prop.art_size()) * SpriteLoop.ART_SCALE,
		"a looping prop is the size of a frame at the characters' scale")
	layout.tiles = load(TILES_PATH) as HubTiles
	layout.tile_rows = TILE_ROOM
	var plain: Image = HubMap.bake(layout).get_image()
	layout.props = [prop]
	t.check(HubMap.bake(layout).get_image().get_data() == plain.get_data(),
		"a looping prop is not baked into the map")
	var detailed: HubProp = HubProp.new()
	detailed.texture = load(PROP_TEXTURE) as Texture2D
	detailed.detailed = true
	layout.props = [detailed]
	t.check(layout.prop_rect(detailed).size == detailed.texture.get_size() * SpriteLoop.ART_SCALE
		and HubMap.bake(layout).get_image().get_data() == plain.get_data(),
		"a detailed prop is drawn at the characters' scale, not baked")
	detailed.live_scale = 2.0
	t.check(layout.prop_rect(detailed).size == detailed.texture.get_size() * SpriteLoop.ART_SCALE * 2.0,
		"live_scale enlarges a live prop")
	var flipped: HubProp = HubProp.new()
	flipped.texture = load(PROP_TEXTURE) as Texture2D
	flipped.flip_h = true
	layout.props = [flipped]
	t.check(HubMap.bake(layout).get_image().get_data() == HubMap.bake(layout).get_image().get_data(),
		"baking twice gives the same map (a flip does not change the texture)")
	layout.tiles = null
	layout.tile_rows = []
	layout.props = []


## A prop stretched both ways keeps its edges and repeats the band between them.
func _check_stretch(t: TestUtils, prop: HubProp) -> void:
	var plain: Image = prop.art_image()
	prop.stretch_width = STRETCH_SIZE.x
	prop.stretch_height = STRETCH_SIZE.y
	for edge: String in ["stretch_left", "stretch_right", "stretch_top", "stretch_bottom"]:
		prop.set(edge, STRETCH_EDGE)
	var art: Image = prop.art_image()
	t.check(art.get_size() == STRETCH_SIZE and prop.art_size() == STRETCH_SIZE,
		"a stretched prop is the size it asks for")
	var last: Vector2i = STRETCH_SIZE - Vector2i.ONE
	var plain_last: Vector2i = plain.get_size() - Vector2i.ONE
	var band: Vector2i = plain.get_size() - Vector2i.ONE * STRETCH_EDGE * 2
	var inside: Vector2i = Vector2i.ONE * STRETCH_EDGE
	t.check(art.get_pixelv(Vector2i.ZERO) == plain.get_pixelv(Vector2i.ZERO)
		and art.get_pixelv(last) == plain.get_pixelv(plain_last)
		and art.get_pixelv(inside + band) == plain.get_pixelv(inside),
		"a stretched prop keeps its edges and repeats its band")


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
	_check_gate_portal(t, hub)


## A layout's gate_frames loop like an idle animation; without them gates have no portal sprite.
func _check_gate_portal(t: TestUtils, hub: Hub) -> void:
	var layout: HubLayout = HubLayout.new()
	t.check(layout.gate_texture(0.0) == null, "a layout without gate_frames has no portal sprite")
	layout.gate_frames = SpriteFrames.new()
	layout.gate_animation = &"default"
	var textures: Array[Texture2D] = []
	for d: float in ANIM_DURATIONS:
		textures.append(PlaceholderTexture2D.new())
		layout.gate_frames.add_frame(layout.gate_animation, textures[-1], d)
	var speed: float = layout.gate_frames.get_animation_speed(layout.gate_animation)
	t.check(layout.gate_texture(0.0) == textures[0] and layout.gate_texture(1.5 / speed) == textures[1]
		and layout.gate_texture(4.5 / speed) == textures[0], "the gate portal loops its frames")
	var campaign: HubLayout = load(Hub.LAYOUT_PATH) as HubLayout
	t.check(campaign.gate_frames != null, "the throne room's gates are drawn as portals")
	t.check(hub.world.layout.gate_frames == null, "the test layout keeps its gates as circles")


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
