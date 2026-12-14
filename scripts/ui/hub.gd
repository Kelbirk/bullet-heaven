class_name Hub
extends Node2D
## Between runs (docs/design.md, "The hub" and "Scene flow"): a walkable area laid out by a
## HubLayout, with gates to walk up to and characters to talk to. The player moves as in a run
## (same player scene, camera follow and grid) but stays inside the layout's bounds and floors
## and cannot walk through walls, gates or characters. A layout with a tiled map draws it as the floor,
## without the grid's lines. Interact (E, gamepad A) on a gate opens the gate panel (a
## locked gate posts gate_locked instead); on a character it plays their scene, and one that
## offers_status (the instructor) offers the status window at the scene's end. The status
## action (Tab, gamepad Back) opens the status window as a centered pop-up. The pause action
## (Esc, gamepad Start) closes an open panel, or while walking opens the hub menu (Resume,
## Return to Title, Quit Game). The title panel shows on the first visit of a session, and the
## dialogue box plays story scenes over the hub. Movement stops while any of these is open.
## Tests may set layout before adding the hub to the tree, then call step() directly.

const LAYOUT_PATH: String = "res://data/hub/hub_layout.tres"
const DIALOGUE_SCENE: PackedScene = preload("res://scenes/dialogue.tscn")
const INTERACT_ACTION: StringName = &"interact"
const STATUS_ACTION: StringName = &"status"
const PAUSE_ACTION: StringName = &"pause"
## Space between a gate and the player when they come back from its run.
const RETURN_GAP: float = 40.0

var layout: HubLayout
var status_window: StatusWindow
var messages: MessagePanel
var title_panel: TitlePanel
var dialogue: DialogueBox
var status_panel: StatusPanel
var gate_panel: GatePanel
var hub_menu: HubMenu
## What to do when the scene playing finishes, and instead when it ends on its choice button.
var _after_scene: Callable = Callable()
var _after_choice: Callable = Callable()

@onready var grid: ArenaGrid = $ArenaGrid
@onready var world: HubWorld = $HubWorld
@onready var player: Player = $Player
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	ContentDB.ensure_loaded()
	StoryManager.ensure_loaded()
	if layout == null:
		layout = load(LAYOUT_PATH) as HubLayout
	world.setup(layout)
	grid.show_lines = not layout.has_map()
	player.health_bar.hide()
	player.reset()
	player.position = spawn_point()
	_build()
	Meta.state.changed.connect(world.queue_redraw)
	if Meta.state.title_shown:
		play_pending_scenes()
	else:
		title_panel.open(Meta.state.has_save())
	_render()


func _physics_process(delta: float) -> void:
	step(delta)


## Moves the player one fixed step (nothing moves while a panel or scene is open) and finds
## what is in interact reach. Characters' idle animations run even while blocked.
func step(delta: float) -> void:
	world.advance(delta)
	if is_blocked():
		player.stand_still()
		world.focus = -1
	else:
		var before: Vector2 = player.position
		player.read_input(RunState.BASE_MOVE_SPEED)
		player.move(delta)
		var moved: Vector2 = confine(world.push_out(player.position, Player.RADIUS))
		player.position = layout.slide(before, moved, Player.RADIUS)
		world.focus = world.nearest(player.position, Player.RADIUS)
	_render()


## Where the player starts: in front of the gate they just left, else the center of the hub.
func spawn_point() -> Vector2:
	var gate_position: Variant = layout.gate_position(Meta.state.current_gate)
	if gate_position is Vector2:
		return confine(return_point(gate_position))
	return layout.bounds.get_center()


## The spot just in front of (below) a gate at gate_position, out of its reach.
static func return_point(gate_position: Vector2) -> Vector2:
	return gate_position + Vector2.DOWN * (HubWorld.GATE_RADIUS + Player.RADIUS + RETURN_GAP)


## pos kept inside the hub's bounds, for a body the player's size.
func confine(pos: Vector2) -> Vector2:
	var area: Rect2 = layout.bounds.grow(-Player.RADIUS)
	return pos.clamp(area.position, area.end)


## Whether a panel or scene is open, which stops movement and interaction.
func is_blocked() -> bool:
	return title_panel.visible or dialogue.is_playing() or status_panel.visible or gate_panel.visible \
		or hub_menu.visible


## The interact action: uses whatever is in reach. Returns false if nothing happened.
func interact() -> bool:
	if is_blocked() or world.focus < 0:
		return false
	var i: int = world.focus
	if world.kinds[i] == HubWorld.Kind.GATE:
		open_gate(world.ids[i])
		return true
	var npc: HubNpc = world.npcs[i]
	var scene_id: StringName = Meta.state.talk_scene(npc)
	var on_choice: Callable = status_panel.open if npc.offers_status else Callable()
	if scene_id == &"":
		if npc.offers_status:
			status_panel.open()
		return npc.offers_status
	play_scene(scene_id, Callable(), on_choice)
	return true


## Opens the gate panel for an open gate; a locked one posts gate_locked naming what it needs.
func open_gate(gate_id: StringName) -> void:
	var gate: GateData = ContentDB.gate(gate_id)
	if gate == null:
		push_error("Hub: unknown gate %s" % gate_id)
		return
	if Meta.state.is_gate_available(gate):
		gate_panel.open(gate)
		return
	var required: GateData = ContentDB.gate(gate.requires)
	var required_name: String = Meta.state.display_name(required) if required != null else String(gate.requires)
	messages.post(&"gate_locked", { "gate": required_name })


## The status action: opens the status pop-up, or closes it if open.
func toggle_status() -> void:
	if status_panel.visible:
		status_panel.close()
	elif not is_blocked():
		status_panel.open()


## Plays the next scene due over the hub (Meta.state.next_hub_scene()), then the one after,
## until none is left.
func play_pending_scenes() -> void:
	var scene_id: StringName = Meta.state.next_hub_scene()
	if scene_id != &"":
		play_scene(scene_id, play_pending_scenes)


## Plays a story scene over the hub; when it finishes (or is skipped) it is recorded as seen,
## its flags are set, and then is called. With on_choice, the last line offers the status window
## button, and on_choice is called instead of then when the scene ends on it.
func play_scene(scene_id: StringName, then: Callable = Callable(),
		on_choice: Callable = Callable()) -> void:
	_after_scene = then
	_after_choice = on_choice
	var choice_text: String = SystemMessages.text(&"talk_status") if on_choice.is_valid() else ""
	if not dialogue.play(scene_id, choice_text):
		_on_scene_finished(scene_id)


## Enters a gate: plays its intro first if it has one not seen yet, then starts the run.
func enter_gate(gate_id: StringName) -> void:
	var gate: GateData = ContentDB.gate(gate_id)
	if gate == null:
		push_error("Hub: unknown gate %s" % gate_id)
		return
	var intro: StringName = Meta.state.scene_before_gate(gate)
	if intro == &"":
		Meta.state.go_to_gate(gate_id)
	else:
		play_scene(intro, Meta.state.go_to_gate.bind(gate_id))


## The status action is caught before the GUI, so Tab opens and closes the pop-up instead of
## moving focus between its buttons.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(STATUS_ACTION) and not event.is_echo() \
			and (status_panel.visible or not is_blocked()):
		get_viewport().set_input_as_handled()
		toggle_status()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action(INTERACT_ACTION) and interact():
		get_viewport().set_input_as_handled()
	elif event.is_action(PAUSE_ACTION):
		toggle_menu()


## The pause action: closes an open panel (status, gate or hub menu), or opens the hub menu
## while walking around. Returns whether it did anything.
func toggle_menu() -> bool:
	if status_panel.visible or gate_panel.visible or hub_menu.visible:
		status_panel.close()
		gate_panel.close()
		hub_menu.close()
	elif not is_blocked():
		hub_menu.open()
	else:
		return false
	get_viewport().set_input_as_handled()
	return true


## Quits the game (the hub menu's Quit Game).
func quit_game() -> void:
	get_tree().quit()


## Return to Title (hub menu): the title panel again, over the hub.
func _on_title_requested() -> void:
	hub_menu.close()
	title_panel.open(Meta.state.has_save())


func _render() -> void:
	camera.position = player.position.round()  # whole pixels keep the map's pixel art unsmoothed
	grid.view_center = camera.position
	grid.queue_redraw()
	world.queue_redraw()


func _build() -> void:
	messages = MessagePanel.new()
	add_child(messages)
	status_panel = StatusPanel.new()
	add_child(status_panel)
	status_window = status_panel.window
	gate_panel = GatePanel.new()
	gate_panel.enter_requested.connect(enter_gate)
	add_child(gate_panel)
	hub_menu = HubMenu.new()
	hub_menu.title_requested.connect(_on_title_requested)
	hub_menu.quit_requested.connect(quit_game)
	add_child(hub_menu)
	title_panel = TitlePanel.new()
	title_panel.new_game_requested.connect(_on_new_game)
	title_panel.continue_requested.connect(_on_continue)
	add_child(title_panel)
	dialogue = DIALOGUE_SCENE.instantiate() as DialogueBox
	dialogue.finished.connect(_on_scene_finished)
	add_child(dialogue)


func _on_new_game() -> void:
	Meta.state.title_shown = true
	title_panel.close()
	Meta.state.new_game()
	play_pending_scenes()


func _on_continue() -> void:
	Meta.state.title_shown = true
	title_panel.close()
	play_pending_scenes()


func _on_scene_finished(scene_id: StringName) -> void:
	var then: Callable = _after_choice if dialogue.chose else _after_scene
	_after_scene = Callable()
	_after_choice = Callable()
	Meta.state.finish_scene(scene_id)
	if then.is_valid():
		then.call()

