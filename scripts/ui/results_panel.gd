class_name ResultsPanel
extends CanvasLayer
## End-of-run panel (docs/design.md, "Defaults to tune"). Shows defeat, time survived, kills,
## stat points earned, Restart and Return to Hub; M9 adds clears. A plain node in main.tscn that builds its own
## controls, and keeps working while the tree is paused.

signal restart_requested
signal hub_requested

## Placeholder text until System message templates move to data/story/system_messages.json (M8).
const DEFEAT_TITLE: String = "[Placeholder] [Defeat]"
const TIME_FORMAT: String = "Time survived: %d:%02d"
const KILLS_FORMAT: String = "Kills: %d"
const REWARD_FORMAT: String = "Stat points: +%d"
const RESTART_TEXT: String = "Restart"
const HUB_TEXT: String = "Return to Hub"
const SECONDS_PER_MINUTE: int = 60
const PANEL_MIN_SIZE: Vector2 = Vector2(320.0, 160.0)
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)

var title_label: Label
var time_label: Label
var kills_label: Label
var reward_label: Label
var restart_button: Button
var hub_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	hide()


## Shows the panel for a run that just ended and focuses Restart (Enter, Space or gamepad A).
func show_result(state: RunState) -> void:
	title_label.text = DEFEAT_TITLE
	var minutes: int = floori(state.run_time / SECONDS_PER_MINUTE)
	var seconds: int = floori(state.run_time) % SECONDS_PER_MINUTE
	time_label.text = TIME_FORMAT % [minutes, seconds]
	kills_label.text = KILLS_FORMAT % state.kills
	reward_label.text = REWARD_FORMAT % state.reward_points
	show()
	restart_button.grab_focus()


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
	time_label = _label(rows)
	kills_label = _label(rows)
	reward_label = _label(rows)
	restart_button = _button(rows, RESTART_TEXT, _on_restart_pressed)
	hub_button = _button(rows, HUB_TEXT, _on_hub_pressed)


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


func _on_restart_pressed() -> void:
	hide()
	restart_requested.emit()


func _on_hub_pressed() -> void:
	hide()
	hub_requested.emit()
