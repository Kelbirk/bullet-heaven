class_name PauseMenu
extends CanvasLayer
## The pause menu (docs/design.md, "Scenes"): Resume and Leave Gate. A plain node in main.tscn
## that builds its own controls. It only reports the pause action and button presses; game.gd
## decides whether the run can pause and does the pausing. Keeps working while paused.

## The pause action was pressed (Esc, gamepad Start), to open or close the menu.
signal toggle_requested
signal resume_requested
signal leave_requested

const PAUSE_ACTION: StringName = &"pause"
## Above the HUD and results panel, below the System message corner (layer 3).
const LAYER: int = 2
const PANEL_MIN_SIZE: Vector2 = Vector2(280.0, 140.0)
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)

var title_label: Label
var resume_button: Button
var leave_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER
	_build()
	hide()


## Shows the menu and focuses Resume (Enter, Space or gamepad A).
func open() -> void:
	show()
	resume_button.grab_focus()


func close() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(PAUSE_ACTION) and not event.is_echo():
		get_viewport().set_input_as_handled()
		toggle_requested.emit()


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
	title_label = Label.new()
	title_label.text = SystemMessages.text(&"pause_title")
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title_label)
	resume_button = _button(rows, SystemMessages.text(&"resume"), resume_requested.emit)
	leave_button = _button(rows, SystemMessages.text(&"leave_gate"), leave_requested.emit)


func _button(parent: Control, text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button
