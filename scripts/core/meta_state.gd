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

## Where the save is read and written. Tests point it elsewhere with use_save().
var save_path: String = SaveSystem.DEFAULT_PATH
## The save as a JSON-shaped dictionary, always normalized (SaveSystem.normalize()).
var data: Dictionary = SaveSystem.defaults()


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


func go_to_run() -> void:
	_change_scene(RUN_SCENE)


func _change_scene(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


func _commit() -> void:
	save()
	changed.emit()
