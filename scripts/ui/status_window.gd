class_name StatusWindow
extends PanelContainer
## The status window (docs/design.md, "Genre elements"): rank, the five permanent stats with
## what they give, unspent points with a + button per stat, and unlocked skills. Reads MetaState,
## redraws on its changed signal, and spends through Meta.state.spend_point(). Builds its own
## controls.

## Emitted after a + button spends a point, with the stat and its new value.
signal stat_spent(stat: StringName, value: int)

const RANK_FORMAT: String = "Rank: %s"
const POINTS_FORMAT: String = "Unspent stat points: %d"
const VALUE_FORMAT: String = "%d / %d"
const SKILLS_TITLE: String = "Skills"
const SKILL_FORMAT: String = "%s  (Rank %s)"
const PLUS_TEXT: String = "+"
const STAT_LABELS: Dictionary[StringName, String] = {
	&"might": "Might", &"agility": "Agility", &"vitality": "Vitality",
	&"intellect": "Intellect", &"perception": "Perception",
}
const MIGHT_FORMAT: String = "Skill damage +%d%%"
const AGILITY_FORMAT: String = "Cooldowns -%.1f%%"
const VITALITY_FORMAT: String = "Max HP +%d, regen +%.1f/s"
const INTELLECT_FORMAT: String = "XP gain +%d%%, skill area +%d%%"
const PERCEPTION_FORMAT: String = "Pickup radius +%d%%, crit chance +%d%%"
const PERCENT: float = 100.0
## Stat name, value, effect, + button.
const STAT_COLUMNS: int = 4
const SEPARATION: int = 12
const EFFECT_MIN_WIDTH: float = 340.0

var rank_label: Label
var points_label: Label
var value_labels: Dictionary[StringName, Label] = {}
var effect_labels: Dictionary[StringName, Label] = {}
var plus_buttons: Dictionary[StringName, Button] = {}
var skills_list: VBoxContainer


func _ready() -> void:
	_build()
	Meta.state.changed.connect(refresh)
	refresh()


## Shows MetaState's current rank, stats, points and skills.
func refresh() -> void:
	rank_label.text = RANK_FORMAT % Meta.state.rank()
	points_label.text = POINTS_FORMAT % Meta.state.unspent_points()
	for stat: StringName in StatCalc.PERMANENT_STATS:
		var value: int = Meta.state.stat(stat)
		value_labels[stat].text = VALUE_FORMAT % [value, StatCalc.stat_max()]
		effect_labels[stat].text = effect_text(stat, value)
		plus_buttons[stat].disabled = not Meta.state.can_spend(stat)
	for child: Node in skills_list.get_children():
		skills_list.remove_child(child)
		child.queue_free()
	for id: StringName in Meta.state.unlocked_skills():
		var weapon: WeaponData = ContentDB.weapon(id)
		if weapon != null:  # validate_data.gd reports unknown ids
			_add_label(skills_list, SKILL_FORMAT % [Meta.state.display_name(weapon), weapon.skill_rank])


## Spends a point on a stat through MetaState (a + button). Emits stat_spent if it was spent.
func spend(stat: StringName) -> bool:
	if not Meta.state.spend_point(stat):
		return false
	stat_spent.emit(stat, Meta.state.stat(stat))
	return true


## The first + button that can spend a point, or null if none can.
func first_enabled_button() -> Button:
	for stat: StringName in StatCalc.PERMANENT_STATS:
		if not plus_buttons[stat].disabled:
			return plus_buttons[stat]
	return null


## What a permanent stat at value gives, from StatCalc's formulas.
static func effect_text(stat: StringName, value: int) -> String:
	var stats: Dictionary[StringName, int] = { stat: value }
	var p: int = StatCalc.points(stats, stat)
	match stat:
		&"might":
			return MIGHT_FORMAT % roundi(p * StatCalc.MIGHT_DAMAGE_PER_POINT * PERCENT)
		&"agility":
			return AGILITY_FORMAT % ((1.0 - pow(StatCalc.AGILITY_COOLDOWN_FACTOR, p)) * PERCENT)
		&"vitality":
			return VITALITY_FORMAT % [roundi(p * StatCalc.VITALITY_HP_PER_POINT),
				p * StatCalc.VITALITY_REGEN_PER_POINT]
		&"intellect":
			return INTELLECT_FORMAT % [roundi(p * StatCalc.INTELLECT_XP_PER_POINT * PERCENT),
				roundi(p * StatCalc.INTELLECT_AREA_PER_POINT * PERCENT)]
		&"perception":
			return PERCEPTION_FORMAT % [roundi(p * StatCalc.PERCEPTION_PICKUP_PER_POINT * PERCENT),
				roundi(p * StatCalc.PERCEPTION_CRIT_PER_POINT * PERCENT)]
	return ""


func _build() -> void:
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", SEPARATION)
	add_child(rows)
	_add_label(rows, SystemMessages.text(&"status_title"))
	rank_label = _add_label(rows, "")
	points_label = _add_label(rows, "")
	var grid: GridContainer = GridContainer.new()
	grid.columns = STAT_COLUMNS
	grid.add_theme_constant_override(&"h_separation", SEPARATION)
	rows.add_child(grid)
	for stat: StringName in StatCalc.PERMANENT_STATS:
		_add_label(grid, STAT_LABELS[stat])
		value_labels[stat] = _add_label(grid, "")
		effect_labels[stat] = _add_label(grid, "")
		effect_labels[stat].custom_minimum_size.x = EFFECT_MIN_WIDTH
		var plus: Button = Button.new()
		plus.text = PLUS_TEXT
		plus.pressed.connect(spend.bind(stat))
		grid.add_child(plus)
		plus_buttons[stat] = plus
	_add_label(rows, SKILLS_TITLE)
	skills_list = VBoxContainer.new()
	rows.add_child(skills_list)


func _add_label(parent: Control, text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	parent.add_child(label)
	return label
