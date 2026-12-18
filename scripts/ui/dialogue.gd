class_name DialogueBox
extends CanvasLayer
## The dialogue box (docs/design.md, "Scene flow"): a centered panel that plays one story scene
## from StoryManager over the hub, a line at a time, with the speaker's portrait (a box in their
## color) and name. ui_accept or Next shows the next line; the pause action or Skip ends the
## scene. Emits finished when the last line is passed or the scene is skipped; the hub then
## records it through MetaState. A scene played with a choice shows one more button on its last
## line; pressing it ends the scene too, with chose set. Builds its own controls; dialogue.tscn
## is just this node.

signal finished(scene_id: StringName)

const SKIP_ACTION: StringName = &"pause"
## Above the hub, below the System message queue (layer 3).
const LAYER: int = 2
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)
const PANEL_MIN_SIZE: Vector2 = Vector2(760.0, 240.0)
const PORTRAIT_SIZE: Vector2 = Vector2(120.0, 120.0)
const TEXT_MIN_WIDTH: float = 560.0
const SEPARATION: int = 16
## The box's look in the project theme (data/ui/theme.tres): the wide panel.
const WIDE_PANEL: StringName = &"WidePanel"

## The scene playing, or empty.
var scene_id: StringName = &""
## Index of the line on screen.
var line_index: int = 0
var portrait: ColorRect
var speaker_label: Label
var text_label: Label
var next_button: Button
var skip_button: Button
## The optional last-line button (play()'s choice_text).
var choice_button: Button
## True when the scene that just ended was closed by the choice button.
var chose: bool = false
var _scene: StoryManager.Scene


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER
	_build()
	hide()


## Starts a scene at its first line and focuses Next. With choice_text, the last line also shows
## a button with that text (see choose()). Returns false if there is no such scene or it has no
## lines.
func play(id: StringName, choice_text: String = "") -> bool:
	chose = false
	var story_scene: StoryManager.Scene = StoryManager.scene(id)
	if story_scene == null or story_scene.lines.is_empty():
		push_error("DialogueBox: no scene %s to play" % id)
		return false
	_scene = story_scene
	scene_id = id
	line_index = 0
	choice_button.text = choice_text
	_show_line()
	show()
	next_button.grab_focus()
	return true


func is_playing() -> bool:
	return _scene != null


## Shows the next line, or finishes the scene after its last line.
func advance() -> void:
	if not is_playing():
		return
	line_index += 1
	if line_index >= _scene.lines.size():
		_finish()
	else:
		_show_line()


## The choice button: ends the scene, which counts as seen, with chose set.
func choose() -> void:
	if is_playing() and has_choice():
		chose = true
		_finish()


## Whether the line on screen offers the choice button.
func has_choice() -> bool:
	return is_playing() and not choice_button.text.is_empty() \
		and line_index == _scene.lines.size() - 1


## Ends the scene now; it still counts as seen.
func skip() -> void:
	if is_playing():
		_finish()


## The line on screen, or null.
func current_line() -> StoryManager.Line:
	return _scene.lines[line_index] if is_playing() else null


func _unhandled_input(event: InputEvent) -> void:
	if is_playing() and event.is_action_pressed(SKIP_ACTION) and not event.is_echo():
		get_viewport().set_input_as_handled()
		skip()


func _finish() -> void:
	var id: StringName = scene_id
	_scene = null
	scene_id = &""
	hide()
	finished.emit(id)


func _show_line() -> void:
	var line: StoryManager.Line = current_line()
	var speaker: StoryManager.Character = StoryManager.character(line.speaker)
	portrait.color = speaker.color if speaker != null else StoryManager.FALLBACK_COLOR
	speaker_label.text = speaker.display_name if speaker != null else String(line.speaker)
	text_label.text = line.text
	choice_button.visible = has_choice()


func _build() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = WIDE_PANEL
	panel.custom_minimum_size = PANEL_MIN_SIZE
	center.add_child(panel)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", SEPARATION)
	panel.add_child(columns)
	portrait = ColorRect.new()
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columns.add_child(portrait)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", SEPARATION)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(rows)
	speaker_label = Label.new()
	rows.add_child(speaker_label)
	text_label = Label.new()
	text_label.custom_minimum_size.x = TEXT_MIN_WIDTH
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(text_label)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	rows.add_child(buttons)
	choice_button = _button(buttons, "", choose)
	next_button = _button(buttons, SystemMessages.text(&"dialogue_next"), advance)
	skip_button = _button(buttons, SystemMessages.text(&"dialogue_skip"), skip)


func _button(parent: Control, text: String, on_pressed: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button
