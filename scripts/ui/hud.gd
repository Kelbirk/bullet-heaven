class_name Hud
extends CanvasLayer
## In-run HUD (docs/design.md, "Scenes"): the health bar for now; M5 adds the XP bar, timer and
## level label. Fed by game.gd's health_changed signal.

const FILL_COLOR: Color = Color(0.85, 0.2, 0.25)
const BACK_COLOR: Color = Color(0.15, 0.1, 0.12, 0.85)
const HEALTH_FORMAT: String = "%d / %d"

@onready var health_bar: ProgressBar = $HealthBar
@onready var health_label: Label = $HealthBar/HealthLabel


func _ready() -> void:
	health_bar.add_theme_stylebox_override(&"fill", _flat(FILL_COLOR))
	health_bar.add_theme_stylebox_override(&"background", _flat(BACK_COLOR))


func set_health(hp: float, max_hp: float) -> void:
	health_bar.max_value = max_hp
	health_bar.value = hp
	health_label.text = HEALTH_FORMAT % [ceili(hp), ceili(max_hp)]


static func _flat(color: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	return box
