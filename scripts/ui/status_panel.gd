class_name StatusPanel
extends CanvasLayer
## The status window as a centered pop-up in the hub (docs/design.md, "The hub"): the
## StatusWindow and a Close button over a dimmed hub. The hub opens and closes it (the status
## action, or pause to close). Keeps focus on something usable while open: the focused button
## unless a spend just disabled it, else the first + that can spend, else Close.

## Above the hub, below the System message corner (layer 3).
const LAYER: int = 2
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)

var window: StatusWindow
var close_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER
	_build()
	hide()
	Meta.state.changed.connect(_keep_focus)


func open() -> void:
	show()
	_keep_focus()


func close() -> void:
	hide()


func _keep_focus() -> void:
	if not visible or not is_inside_tree():
		return
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now is Button and not (owner_now as Button).disabled and owner_now.is_visible_in_tree():
		return
	var target: Button = window.first_enabled_button()
	(target if target != null else close_button).grab_focus()


func _build() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var rows: VBoxContainer = VBoxContainer.new()
	center.add_child(rows)
	window = StatusWindow.new()
	rows.add_child(window)
	close_button = Button.new()
	close_button.text = SystemMessages.text(&"status_close")
	close_button.pressed.connect(close)
	rows.add_child(close_button)
