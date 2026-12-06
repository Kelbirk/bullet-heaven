class_name Meta
extends Node
## Permanent progress (docs/design.md, "Tech baseline"): the save, display-name lookup and scene
## changes. The only autoload (named MetaState), and the only code that talks to save_system.gd.
## It saves after every change. A run copies stats_snapshot() at its start and never writes back.
## Reach it as Meta.state, not by the autoload name: under `godot --script` (every test) scripts
## compile before autoload names exist, so a script naming MetaState fails to compile there.

## The autoload instance, set when it is created.
static var state: Meta

## Emitted after every change to the save data, for the hub's status window.
signal changed

const HUB_SCENE: String = "res://scenes/hub.tscn"
const RUN_SCENE: String = "res://scenes/main.tscn"
const TRUTH_FLAG: String = "truth_revealed"
## Gate and protagonist ranks, lowest first.
const RANKS: Array[StringName] = [&"E", &"D", &"C", &"B", &"A", &"S"]

## Where the save is read and written. Tests point it elsewhere with use_save().
var save_path: String = SaveSystem.DEFAULT_PATH
## The save as a JSON-shaped dictionary, always normalized (SaveSystem.normalize()).
var data: Dictionary = SaveSystem.defaults()
## The gate the next run plays (go_to_gate()); empty means the first campaign gate.
var current_gate: StringName = &""


func _init() -> void:
	state = self


func _ready() -> void:
	load_save()


## Reads the save at save_path (the defaults if there is none). Writes nothing.
func load_save() -> void:
	data = SaveSystem.read(save_path)
	changed.emit()


## Writes the save to save_path.
func save() -> void:
	SaveSystem.write(data, save_path)


## Switches to the save at path, starting fresh: deletes any file there and loads the defaults.
## For tests, so they never touch the player's own save.
func use_save(path: String) -> void:
	save_path = path
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	load_save()


func rank() -> String:
	return data["rank"]


func unspent_points() -> int:
	return data["stat_points_unspent"]


## The current value of a permanent stat.
func stat(key: StringName) -> int:
	return data["stats"].get(String(key), StatCalc.STAT_START)


## A copy of every permanent stat (stat name → value), for RunState.
func stats_snapshot() -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for key: StringName in StatCalc.PERMANENT_STATS:
		out[key] = stat(key)
	return out


## Unlocked skill (weapon) ids, in the order they were unlocked.
func unlocked_skills() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: String in data["unlocked_skills"]:
		out.append(StringName(id))
	return out


## Whether a point can go into this stat: one is unspent and the stat is below its cap.
func can_spend(key: StringName) -> bool:
	return unspent_points() > 0 and key in StatCalc.PERMANENT_STATS \
		and stat(key) < StatCalc.stat_max()


## Moves one unspent point into a stat and saves. Returns false (changing nothing) if it can't.
func spend_point(key: StringName) -> bool:
	if not can_spend(key):
		return false
	data["stats"][String(key)] = stat(key) + 1
	data["stat_points_unspent"] = unspent_points() - 1
	_commit()
	return true


## Adds unspent stat points and saves.
func award_points(amount: int) -> void:
	if amount <= 0:
		return
	data["stat_points_unspent"] = unspent_points() + amount
	_commit()


func is_cleared(gate_id: StringName) -> bool:
	return data["cleared_gates"].has(String(gate_id))


## Whether a gate can be entered: it needs nothing, or the gate it requires is cleared.
func is_gate_available(gate: GateData) -> bool:
	return gate.requires == &"" or is_cleared(gate.requires)


## Records a gate clear and its rewards, then saves once: the gate as cleared, the points, a
## skill to unlock (or empty), and the rank raised to the gate's rank if that is higher.
## Returns true if the rank rose.
func record_clear(gate: GateData, points: int, skill_id: StringName) -> bool:
	if not is_cleared(gate.id):
		data["cleared_gates"].append(String(gate.id))
	if skill_id != &"" and not unlocked_skills().has(skill_id):
		data["unlocked_skills"].append(String(skill_id))
	data["stat_points_unspent"] = unspent_points() + maxi(0, points)
	var ranked_up: bool = RANKS.find(gate.rank) > RANKS.find(StringName(rank()))
	if ranked_up:
		data["rank"] = String(gate.rank)
	_commit()
	return ranked_up


## The gate the next run plays: current_gate, or the first campaign gate if none is set.
func selected_gate() -> GateData:
	if current_gate != &"":
		return ContentDB.gate(current_gate)
	var campaign: Array[GateData] = ContentDB.campaign_gates()
	return null if campaign.is_empty() else campaign[0]


func flag(key: String) -> bool:
	return data["flags"].get(key, false) == true


func set_flag(key: String, value: bool) -> void:
	data["flags"][key] = value
	_commit()


## The name to show for a weapon, enemy or gate: its fantasy_name until truth_revealed is set,
## then its real_name. Nothing else reads those fields.
func display_name(content: Resource) -> String:
	return content.get(&"real_name" if flag(TRUTH_FLAG) else &"fantasy_name")


func go_to_hub() -> void:
	_change_scene(HUB_SCENE)


## Starts a run of the gate with this id.
func go_to_gate(gate_id: StringName) -> void:
	current_gate = gate_id
	_change_scene(RUN_SCENE)


func _change_scene(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


func _commit() -> void:
	save()
	changed.emit()
