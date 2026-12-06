class_name Hub
extends Control
## Between runs (docs/design.md, "Scenes"): the status window, stat allocation and gate select.
## The title screen (New Game / Continue) arrives in M10. Builds its own controls, including its
## own System message corner, where each spent stat point posts stat_up.
## Gate select lists the campaign gates (data/gates/) with rank and name; a cleared gate is
## marked, and a gate whose required gate is not cleared yet is locked (disabled).

const SEPARATION: int = 24

var status_window: StatusWindow
## Campaign gate id → its button, in gate select order.
var gate_buttons: Dictionary[StringName, Button] = {}
var messages: MessagePanel


func _ready() -> void:
	ContentDB.ensure_loaded()
	_build()
	Meta.state.changed.connect(_keep_focus)
	_keep_focus()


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
		button.pressed.connect(Meta.state.go_to_gate.bind(gate.id))
		rows.add_child(button)
		gate_buttons[gate.id] = button
	messages = MessagePanel.new()
	add_child(messages)


func _post_stat_up(stat: StringName, value: int) -> void:
	messages.post(&"stat_up", { "stat": StatusWindow.STAT_LABELS[stat], "value": value })


## Keeps keyboard and gamepad focus on something usable: the focused control unless a spend
## just disabled it, else the first + that can spend, else the first open gate.
func _keep_focus() -> void:
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now is Button and not (owner_now as Button).disabled:
		return
	var target: Button = status_window.first_enabled_button()
	if target == null:
		target = first_open_gate_button()
	if target != null:
		target.grab_focus()
