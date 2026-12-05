class_name UpgradeMenu
extends CanvasLayer
## Upgrade card choice (docs/design.md, "Scenes"): one button per offered upgrade, shown while
## the tree is paused. Builds its own controls and keeps working while paused. Arrow keys,
## d-pad or stick move between cards (built-in ui_* actions); Enter, Space or gamepad A picks.

## Emitted with the id of the chosen upgrade; game.gd applies it.
signal picked(id: StringName)

## Placeholder text until System message templates move to data/story/system_messages.json (M8).
const TITLE_TEXT: String = "[Placeholder] [Level Up] Choose an upgrade"
const CARD_FORMAT: String = "%s\n\n%s\n\n%d / %d"
const CARD_MIN_SIZE: Vector2 = Vector2(220.0, 160.0)
const CARD_SEPARATION: int = 24
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.5)

var title_label: Label
var card_row: HBoxContainer
## The cards currently shown, in offer order.
var cards: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	hide()


## Shows one card per offer, with how many times each was picked (stacks: upgrade id → count),
## and focuses the first card.
func open(offers: Array[UpgradeData], stacks: Dictionary[StringName, int]) -> void:
	for card: Button in cards:
		card.queue_free()
	cards.clear()
	for upgrade: UpgradeData in offers:
		var card: Button = Button.new()
		card.custom_minimum_size = CARD_MIN_SIZE
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.text = CARD_FORMAT % [upgrade.display_name, upgrade.description,
			stacks.get(upgrade.id, 0), upgrade.max_stacks]
		card.pressed.connect(_on_card_pressed.bind(upgrade.id))
		card_row.add_child(card)
		cards.append(card)
	show()
	if not cards.is_empty():
		cards[0].grab_focus()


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
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", CARD_SEPARATION)
	center.add_child(rows)
	title_label = Label.new()
	title_label.text = TITLE_TEXT
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(title_label)
	card_row = HBoxContainer.new()
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_row.add_theme_constant_override(&"separation", CARD_SEPARATION)
	rows.add_child(card_row)


func _on_card_pressed(id: StringName) -> void:
	picked.emit(id)
