class_name Hub
extends Control
## Between runs (docs/design.md, "Scenes" and "Scene flow"): the status window, stat allocation
## and gate select, the title panel on the first visit of a session, and the dialogue box, which
## plays story scenes over the hub. Builds its own controls, including its own System message
## corner, where each spent stat point posts stat_up.
## Gate select lists the campaign gates (data/gates/) with rank and name; a cleared gate is
## marked, and a gate whose required gate is not cleared yet is locked (disabled).
## While the title or a scene is open, the hub's own controls cannot take focus.

const SEPARATION: int = 24
const DIALOGUE_SCENE: PackedScene = preload("res://scenes/dialogue.tscn")

var status_window: StatusWindow
## Campaign gate id → its button, in gate select order.
var gate_buttons: Dictionary[StringName, Button] = {}
var messages: MessagePanel
var title_panel: TitlePanel
var dialogue: DialogueBox
## The hub's own controls (status window and gate select), under the overlays.
var content: Control
## What to do when the scene playing finishes.
var _after_scene: Callable = Callable()


func _ready() -> void:
	ContentDB.ensure_loaded()
	StoryManager.ensure_loaded()
	_build()
	Meta.state.changed.connect(_on_meta_changed)
	if Meta.state.title_shown:
		play_pending_scenes()
	else:
		title_panel.open(Meta.state.has_save())
		_update_overlay()


## Plays the next scene due over the hub (Meta.state.next_hub_scene()), then the one after,
## until none is left.
func play_pending_scenes() -> void:
	var scene_id: StringName = Meta.state.next_hub_scene()
	if scene_id == &"":
		_update_overlay()
		return
	play_scene(scene_id, play_pending_scenes)


## Plays a story scene over the hub; when it finishes (or is skipped) it is recorded as seen,
## its flags are set, and then is called.
func play_scene(scene_id: StringName, then: Callable = Callable()) -> void:
	_after_scene = then
	if not dialogue.play(scene_id):
		_on_scene_finished(scene_id)
		return
	_update_overlay()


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


## The first gate button that can be pressed, or null if every gate is locked.
func first_open_gate_button() -> Button:
	for id: StringName in gate_buttons:
		if not gate_buttons[id].disabled:
			return gate_buttons[id]
	return null


## A gate's button text: rank, display name, and cleared or locked.
static func gate_text(gate: GateData) -> String:
	var status: String = ""
	if Meta.state.is_cleared(gate.id):
		status = SystemMessages.text(&"gate_status_cleared")
	elif not Meta.state.is_gate_available(gate):
		status = SystemMessages.text(&"gate_status_locked")
	return SystemMessages.text(&"gate_entry",
		{ "rank": gate.rank, "name": Meta.state.display_name(gate), "status": status })


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	content = center
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", SEPARATION)
	center.add_child(rows)
	status_window = StatusWindow.new()
	status_window.stat_spent.connect(_post_stat_up)
	rows.add_child(status_window)
	var title: Label = Label.new()
	title.text = SystemMessages.text(&"gate_select_title")
	rows.add_child(title)
	for gate: GateData in ContentDB.campaign_gates():
		var button: Button = Button.new()
		button.text = gate_text(gate)
		button.disabled = not Meta.state.is_gate_available(gate)
		button.pressed.connect(enter_gate.bind(gate.id))
		rows.add_child(button)
		gate_buttons[gate.id] = button
	messages = MessagePanel.new()
	add_child(messages)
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
	_update_overlay()
	Meta.state.new_game()
	play_pending_scenes()


func _on_continue() -> void:
	Meta.state.title_shown = true
	title_panel.close()
	_update_overlay()
	play_pending_scenes()


func _on_scene_finished(scene_id: StringName) -> void:
	var then: Callable = _after_scene
	_after_scene = Callable()
	_update_overlay()
	Meta.state.finish_scene(scene_id)
	if then.is_valid():
		then.call()


## Gate labels and locks follow the save (a clear, or New Game resetting it).
func _on_meta_changed() -> void:
	for gate: GateData in ContentDB.campaign_gates():
		if gate_buttons.has(gate.id):
			gate_buttons[gate.id].text = gate_text(gate)
			gate_buttons[gate.id].disabled = not Meta.state.is_gate_available(gate)
	_keep_focus()


## Whether the title or a scene covers the hub.
func overlay_open() -> bool:
	return title_panel.visible or dialogue.is_playing()


## Lets the hub's own controls take focus only when nothing covers them.
func _update_overlay() -> void:
	var covered: bool = overlay_open()
	content.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if covered \
		else Control.FOCUS_BEHAVIOR_INHERITED
	_keep_focus()


func _post_stat_up(stat: StringName, value: int) -> void:
	messages.post(&"stat_up", { "stat": StatusWindow.STAT_LABELS[stat], "value": value })


## Keeps keyboard and gamepad focus on something usable: the focused control unless a spend
## just disabled it, else the first + that can spend, else the first open gate.
func _keep_focus() -> void:
	if content.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED or not is_inside_tree():
		return
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now is Button and not (owner_now as Button).disabled:
		return
	var target: Button = status_window.first_enabled_button()
	if target == null:
		target = first_open_gate_button()
	if target != null:
		target.grab_focus()
