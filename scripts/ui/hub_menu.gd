class_name HubMenu
extends CanvasLayer
## The hub menu (docs/design.md, "The hub"): a centered panel the pause action (Esc, gamepad
## Start) opens while walking around the hub, with Resume, Return to Title and Quit Game. Like
## the run's pause menu but nothing pauses: the hub just stops movement while it is open. A plain
## node the hub builds; it only reports button presses, and the hub acts on them.

signal title_requested
signal quit_requested

## Above the hub, below the System message corner (layer 3).
const LAYER: int = 2
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)
const PANEL_MIN_SIZE: Vector2 = Vector2(280.0, 160.0)

var title_label: Label
var resume_button: Button
var title_button: Button
var quit_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER
	_build()
	hide()


## Shows the menu and focuses Resume.
func open() -> void:
	show()
	resume_button.grab_focus()


func close() -> void:
	hide()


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
	title_label.text = SystemMessages.text(&"hub_menu_title")
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title_label)
	resume_button = _button(rows, SystemMessages.text(&"resume"), close)
	title_button = _button(rows, SystemMessages.text(&"return_to_title"), title_requested.emit)
	quit_button = _button(rows, SystemMessages.text(&"quit_game"), quit_requested.emit)


func _button(parent: Control, text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button
