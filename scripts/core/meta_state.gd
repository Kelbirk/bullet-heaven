class_name Meta
extends Node
## Permanent progress (docs/design.md, "Tech baseline"): the save, story progress, display-name
## lookup and scene changes (only hub ↔ run: story scenes play over the hub). The only autoload (named MetaState), and the only code that talks to save_system.gd.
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
## Whether the title panel was already shown this session (it shows on the first hub visit).
var title_shown: bool = false


func _init() -> void:
	state = self


func _ready() -> void:
	load_save()


## Reads the save at save_path (the defaults if there is none), then applies the unlock rules
## (_apply_unlocks()). Writes nothing; the next save keeps the unlocks.
func load_save() -> void:
	data = SaveSystem.read(save_path)
	_apply_unlocks()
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


## Whether a save file exists (the title's Continue, and New Game's overwrite confirm).
func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Starts over: the save becomes the defaults and is written at once.
func new_game() -> void:
	data = SaveSystem.defaults()
	_apply_unlocks()
	current_gate = &""
	_commit()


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
	_unlock(skill_id)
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


func has_seen(scene_id: StringName) -> bool:
	return data["seen_scenes"].has(String(scene_id))


## Records a story scene as seen (finished or skipped) and sets its flags, then saves once.
func finish_scene(scene_id: StringName) -> void:
	if not has_seen(scene_id):
		data["seen_scenes"].append(String(scene_id))
	var story_scene: StoryManager.Scene = StoryManager.scene(scene_id)
	if story_scene != null:
		for key: String in story_scene.sets_flags:
			data["flags"][key] = true
	_commit()


## The scene to play before a run of this gate: its intro if it has one not seen yet, else empty.
func scene_before_gate(gate: GateData) -> StringName:
	return _unseen(gate.intro_chapter)


## The next scene to play over the hub, or empty: the start scene until it is seen, then the
## outro of each cleared gate not seen yet, in clear order. Reads only the save, so a postponed
## outro (Restart, or quitting the game) still plays on a later hub visit.
func next_hub_scene() -> StringName:
	var start: StringName = _unseen(StoryManager.start_scene())
	if start != &"":
		return start
	for gate_id: String in data["cleared_gates"]:
		var gate: GateData = ContentDB.gate(StringName(gate_id))
		if gate != null and _unseen(gate.outro_chapter) != &"":
			return gate.outro_chapter
	return &""


## What a hub character says when talked to: the last of its scenes whose flag is set (or
## that needs none), or empty if none is available.
func talk_scene(npc: HubNpc) -> StringName:
	for i: int in range(npc.scenes.size() - 1, -1, -1):
		var needs: StringName = npc.scene_flags[i] if i < npc.scene_flags.size() else &""
		if needs == &"" or flag(String(needs)):
			return npc.scenes[i]
	return &""


## scene_id if it names a known scene not seen yet, else empty.
func _unseen(scene_id: StringName) -> StringName:
	if scene_id == &"" or has_seen(scene_id) or not StoryManager.has_scene(scene_id):
		return &""
	return scene_id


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


## Unlocks every weapon marked starts_unlocked and the reward_skill_id of every cleared gate
## that the save lacks. Unlocks follow the save and the data, not the run that cleared a gate, so
## a gate cleared before it had a skill reward (a save from an older build) still unlocks it.
func _apply_unlocks() -> void:
	ContentDB.ensure_loaded()
	for weapon: WeaponData in ContentDB.weapons.values():
		if weapon.starts_unlocked:
			_unlock(weapon.id)
	for id: String in data["cleared_gates"]:
		var gate: GateData = ContentDB.gate(StringName(id))
		if gate != null:
			_unlock(gate.reward_skill_id)


func _unlock(skill_id: StringName) -> void:
	if skill_id != &"" and not data["unlocked_skills"].has(String(skill_id)):
		data["unlocked_skills"].append(String(skill_id))
