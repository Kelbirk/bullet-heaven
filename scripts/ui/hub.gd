class_name Hub
extends Control
## Between runs (docs/design.md, "Scenes"): the status window, stat allocation and the way into
## a gate. Gate select arrives in M9 and the title screen (New Game / Continue) in M10; until
## then Enter Gate starts the placeholder run. Builds its own controls, including its own
## System message corner, where each spent stat point posts stat_up.

const SEPARATION: int = 24

var status_window: StatusWindow
var enter_button: Button
var messages: MessagePanel


func _ready() -> void:
	_build()
	Meta.state.changed.connect(_keep_focus)
	_keep_focus()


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
	enter_button = Button.new()
	enter_button.text = SystemMessages.text(&"enter_gate")
	enter_button.pressed.connect(Meta.state.go_to_run)
	rows.add_child(enter_button)
	messages = MessagePanel.new()
	add_child(messages)


func _post_stat_up(stat: StringName, value: int) -> void:
	messages.post(&"stat_up", { "stat": StatusWindow.STAT_LABELS[stat], "value": value })


## Keeps keyboard and gamepad focus on something usable: the focused control unless a spend
## just disabled it, else the first + that can spend, else Enter Gate.
func _keep_focus() -> void:
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now is Button and not (owner_now as Button).disabled:
		return
	var plus: Button = status_window.first_enabled_button()
	(plus if plus != null else enter_button).grab_focus()
