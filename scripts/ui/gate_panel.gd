class_name GatePanel
extends CanvasLayer
## The gate panel (docs/design.md, "The hub"): a centered panel opened by interacting with an
## open gate in the hub. Shows its rank, name and what a clear would award, with Enter Gate and
## Cancel. A plain node the hub builds; it only reports Enter, and the hub starts the gate.

signal enter_requested(gate_id: StringName)

## Above the hub, below the System message corner (layer 3).
const LAYER: int = 2
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)
const PANEL_MIN_SIZE: Vector2 = Vector2(400.0, 180.0)

## The gate on show, or empty.
var gate_id: StringName = &""
var title_label: Label
var reward_label: Label
var skill_label: Label
var enter_button: Button
var cancel_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER
	_build()
	hide()


## Shows a gate and focuses Enter Gate.
func open(gate: GateData) -> void:
	gate_id = gate.id
	title_label.text = HubWorld.gate_label(gate)
	var cleared: bool = Meta.state.is_cleared(gate.id)
	if cleared:
		reward_label.text = SystemMessages.text(&"gate_reward_repeat",
			{ "points": GateRewards.REPEAT_CLEAR_POINTS })
	else:
		reward_label.text = SystemMessages.text(&"gate_reward_first", { "points": gate.reward_stat_points })
	var skill: WeaponData = ContentDB.weapon(gate.reward_skill_id)
	skill_label.visible = not cleared and skill != null \
		and not Meta.state.unlocked_skills().has(gate.reward_skill_id)
	if skill_label.visible:
		skill_label.text = SystemMessages.text(&"gate_reward_skill", { "skill": Meta.state.display_name(skill) })
	show()
	enter_button.grab_focus()


func close() -> void:
	gate_id = &""
	hide()


func _on_enter() -> void:
	var id: StringName = gate_id
	close()
	enter_requested.emit(id)


func _build() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = PANEL_MIN_SIZE
	center.add_child(panel)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(rows)
	title_label = _label(rows)
	reward_label = _label(rows)
	skill_label = _label(rows)
	enter_button = _button(rows, SystemMessages.text(&"gate_enter"), _on_enter)
	cancel_button = _button(rows, SystemMessages.text(&"gate_cancel"), close)


func _label(parent: Control) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button
