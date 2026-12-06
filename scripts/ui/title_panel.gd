class_name TitlePanel
extends CanvasLayer
## The title screen (docs/design.md, "Scene flow"): a centered panel over the hub with New Game
## and Continue. Continue is disabled without a save; with one, New Game asks before overwriting
## it; the pause action (Esc, gamepad Start) or Cancel backs out of that question. A plain node
## the hub builds; it only reports choices, and the hub acts on them.

signal new_game_requested
signal continue_requested

## Backs out of the overwrite question.
const CANCEL_ACTION: StringName = &"pause"
## Above the hub, below the System message corner (layer 3).
const LAYER: int = 2
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)
const PANEL_MIN_SIZE: Vector2 = Vector2(360.0, 180.0)

var title_label: Label
var new_game_button: Button
var continue_button: Button
## The overwrite question and its buttons, shown in place of the menu.
var confirm_label: Label
var yes_button: Button
var no_button: Button
var _menu: VBoxContainer
var _confirm: VBoxContainer
var _has_save: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER
	_build()
	hide()


## Shows the menu; has_save enables Continue and makes New Game ask first.
func open(has_save: bool) -> void:
	_has_save = has_save
	continue_button.disabled = not has_save
	show()
	_show_menu()


func close() -> void:
	hide()


## Whether the overwrite question is on screen.
func is_confirming() -> bool:
	return visible and _confirm.visible


func _unhandled_input(event: InputEvent) -> void:
	if is_confirming() and event.is_action_pressed(CANCEL_ACTION) and not event.is_echo():
		get_viewport().set_input_as_handled()
		_show_menu()


func _on_new_game() -> void:
	if not _has_save:
		new_game_requested.emit()
		return
	_menu.hide()
	_confirm.show()
	no_button.grab_focus()


func _show_menu() -> void:
	_confirm.hide()
	_menu.show()
	(continue_button if _has_save else new_game_button).grab_focus()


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
	title_label = _label(rows, SystemMessages.text(&"game_title"))
	_menu = VBoxContainer.new()
	rows.add_child(_menu)
	new_game_button = _button(_menu, SystemMessages.text(&"new_game"), _on_new_game)
	continue_button = _button(_menu, SystemMessages.text(&"continue"), continue_requested.emit)
	_confirm = VBoxContainer.new()
	rows.add_child(_confirm)
	confirm_label = _label(_confirm, SystemMessages.text(&"confirm_overwrite"))
	yes_button = _button(_confirm, SystemMessages.text(&"confirm_yes"), new_game_requested.emit)
	no_button = _button(_confirm, SystemMessages.text(&"confirm_no"), _show_menu)


func _label(parent: Control, text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button
