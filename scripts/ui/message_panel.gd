class_name MessagePanel
extends CanvasLayer
## The System message corner (docs/design.md, "Defaults to tune"): a plain node in main.tscn (the
## hub makes its own) that draws a SystemMessages queue in the top-right corner. Status updates
## stay until the dismiss_message action (F, gamepad Y) removes the oldest, and show the key as a
## hint; level-ups close when their upgrade is picked (game.gd calls close()). Never pauses the
## tree and never takes focus; keeps working while paused, above the upgrade menu.

const DISMISS_ACTION: StringName = &"dismiss_message"
## Drawn above the upgrade menu (layer 2), so a level-up shows over the cards.
const LAYER: int = 3
const MARGIN: float = 16.0
const SEPARATION: int = 8
const MESSAGE_MIN_WIDTH: float = 280.0
const LINE_FORMAT: String = "%s  %s"

var queue: SystemMessages = SystemMessages.new()
var rows: VBoxContainer
var waiting_label: Label
## The dismiss key's name, for the hint on each message.
var key_name: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER
	key_name = dismiss_key_name()
	_build()
	refresh()


## Queues a message (see SystemMessages.post()) and shows it if there is room.
func post(id: StringName, args: Dictionary = {}) -> void:
	queue.post(id, args)
	refresh()


## The player's dismiss: removes the oldest status update on screen (not a level-up). Returns
## false if there was none.
func dismiss() -> bool:
	var removed: bool = queue.dismiss()
	if removed:
		refresh()
	return removed


## Removes the oldest message that closes on this rule (see SystemMessages.close()).
func close(rule: StringName) -> bool:
	var removed: bool = queue.close(rule)
	if removed:
		refresh()
	return removed


func clear() -> void:
	queue.clear()
	refresh()


## Rebuilds the labels from the queue.
func refresh() -> void:
	if rows == null:
		return
	for child: Node in rows.get_children():
		if child != waiting_label:
			rows.remove_child(child)
			child.queue_free()
	var hint: String = SystemMessages.text(&"dismiss_hint", { "key": key_name })
	for message: SystemMessages.Message in queue.shown_messages():
		var box: PanelContainer = PanelContainer.new()
		box.custom_minimum_size.x = MESSAGE_MIN_WIDTH
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label: Label = Label.new()
		label.text = message.text
		if message.closes_on == SystemMessages.CLOSE_DISMISS:
			label.text = LINE_FORMAT % [message.text, hint]
		box.add_child(label)
		rows.add_child(box)
	rows.move_child(waiting_label, -1)
	var waiting: int = queue.waiting_count()
	waiting_label.visible = waiting > 0
	waiting_label.text = SystemMessages.text(&"more_waiting", { "count": waiting })


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(DISMISS_ACTION) and not event.is_echo() and dismiss():
		get_viewport().set_input_as_handled()


## The name of the first keyboard key bound to dismiss_message, or "" if there is none.
static func dismiss_key_name() -> String:
	return action_key_name(DISMISS_ACTION)


## The name of the first keyboard key bound to an input action, or "" if there is none (for
## key hints such as the hub's interact prompt).
static func action_key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key: InputEventKey = event
			return OS.get_keycode_string(key.physical_keycode)
	return ""


func _build() -> void:
	rows = VBoxContainer.new()
	rows.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE,
		roundi(MARGIN))
	rows.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rows.alignment = BoxContainer.ALIGNMENT_BEGIN
	rows.add_theme_constant_override(&"separation", SEPARATION)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rows)
	waiting_label = Label.new()
	waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rows.add_child(waiting_label)
