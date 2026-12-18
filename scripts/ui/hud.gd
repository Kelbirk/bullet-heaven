class_name Hud
extends CanvasLayer
## In-run HUD (docs/design.md, "Scenes"): run timer (top center) and XP bar with level label
## (bottom, center third). Fed by game.gd's xp_changed signal and by set_time() each render.
## The health bar is drawn under the player instead (scripts/entities/health_bar.gd). The XP
## bar's look comes from the project theme (data/ui/theme.tres).

const XP_FORMAT: String = "%d / %d"
const LEVEL_FORMAT: String = "Lv.%d"
const TIME_FORMAT: String = "%02d:%02d"
const SECONDS_PER_MINUTE: int = 60
## Added before rounding down, so float drift in run_time cannot show a second late.
const TIME_EPSILON: float = 0.001

@onready var xp_bar: ProgressBar = $XpBar
@onready var xp_label: Label = $XpBar/XpLabel
@onready var level_label: Label = $XpBar/LevelLabel
@onready var time_label: Label = $TimeLabel


func set_xp(xp: float, needed: int, level: int) -> void:
	xp_bar.max_value = needed
	xp_bar.value = xp
	xp_label.text = XP_FORMAT % [floori(xp), needed]
	level_label.text = LEVEL_FORMAT % level


## Shows seconds of run time as mm:ss.
func set_time(seconds: float) -> void:
	var text: String = format_time(seconds)
	if time_label.text != text:
		time_label.text = text


static func format_time(seconds: float) -> String:
	var whole: int = floori(seconds + TIME_EPSILON)
	var minutes: int = floori(float(whole) / SECONDS_PER_MINUTE)
	return TIME_FORMAT % [minutes, whole - minutes * SECONDS_PER_MINUTE]
