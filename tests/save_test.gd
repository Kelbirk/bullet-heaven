extends SceneTree
## M7 checks for the save file (docs/design.md, "Permanent progress"): a save loads back exactly
## as written, missing keys get their defaults, bad values are fixed, a missing or corrupt
## file gives the defaults without losing the corrupt one, and (M9) a version 1 save's stats
## move from the old start of 5 to the new start of 0.
## Run: godot --headless --path . --script tests/save_test.gd

const PATH: String = "user://save_test.json"
## Stats above StatCalc.stat_max() are clamped to it.
const OVER_CAP: int = 99
const UNDER_START: int = -3
const SAVED_MIGHT: int = 7


func _initialize() -> void:
	var t := TestUtils.new("save")
	_check_round_trip(t)
	_check_missing_keys(t)
	_check_bad_values(t)
	_check_v1_migration(t)
	_check_missing_file(t)
	_check_corrupt_file(t)
	_remove(PATH)
	_remove(PATH + SaveSystem.CORRUPT_SUFFIX)
	t.finish(self)


func _check_round_trip(t: TestUtils) -> void:
	var data: Dictionary = SaveSystem.defaults()
	data["stat_points_unspent"] = 3
	data["stats"]["might"] = SAVED_MIGHT
	data["cleared_gates"] = ["test_gate"]
	data["seen_scenes"] = ["prologue"]
	data["flags"] = { "saw_status_window": true }
	t.check(SaveSystem.write(data, PATH), "a save can be written")
	t.check(SaveSystem.read(PATH) == data, "a save loads back exactly as written")
	var loaded: Dictionary = SaveSystem.read(PATH)
	t.check(loaded["stats"]["might"] is int and loaded["stat_points_unspent"] is int,
		"numbers load back as ints, not JSON floats")


func _check_missing_keys(t: TestUtils) -> void:
	_write_text(JSON.stringify({ "version": SaveSystem.VERSION, "stats": { "might": SAVED_MIGHT } }))
	var loaded: Dictionary = SaveSystem.read(PATH)
	t.check(loaded["stats"]["might"] == SAVED_MIGHT, "a saved stat survives")
	t.check(loaded["stats"]["agility"] == StatCalc.STAT_START, "a missing stat gets its start value")
	t.check(loaded["unlocked_skills"] == SaveSystem.defaults()["unlocked_skills"],
		"a missing key gets its default")
	t.check(loaded.keys() == SaveSystem.defaults().keys(), "a loaded save has exactly the default keys")


func _check_bad_values(t: TestUtils) -> void:
	_write_text(JSON.stringify({
		"rank": 3, "stat_points_unspent": -4, "unknown_key": true,
		"stats": { "might": OVER_CAP, "agility": UNDER_START, "vitality": "ten" },
		"unlocked_skills": ["magic_bolt", "magic_bolt", 5], "flags": "none",
	}))
	var loaded: Dictionary = SaveSystem.read(PATH)
	t.check(loaded["rank"] == SaveSystem.START_RANK, "a rank that is not text gets the default")
	t.check(loaded["stat_points_unspent"] == 0, "a negative point count becomes 0")
	t.check(not loaded.has("unknown_key"), "unknown keys are dropped")
	t.check(loaded["stats"]["might"] == StatCalc.stat_max(), "a stat over the cap is clamped to it")
	t.check(loaded["stats"]["agility"] == StatCalc.STAT_START, "a stat under the start value is raised to it")
	t.check(loaded["stats"]["vitality"] == StatCalc.STAT_START, "a stat that is not a number gets its start value")
	t.check(loaded["unlocked_skills"] == ["magic_bolt"], "skill lists drop duplicates and non-text entries")
	t.check(loaded["flags"] == {}, "flags that are not an object get the default")


## Version 1 stats counted from 5; each keeps its spent points over the new start.
func _check_v1_migration(t: TestUtils) -> void:
	var v1_might: int = SaveSystem.V1_STAT_START + 2
	_write_text(JSON.stringify({ "version": 1, "stats": { "might": v1_might,
		"agility": SaveSystem.V1_STAT_START } }))
	var loaded: Dictionary = SaveSystem.read(PATH)
	t.check(loaded["version"] == SaveSystem.VERSION, "a version 1 save loads as the current version")
	t.check(loaded["stats"]["might"] == StatCalc.STAT_START + 2, "a version 1 stat keeps its spent points")
	t.check(loaded["stats"]["agility"] == StatCalc.STAT_START, "an unspent version 1 stat is at the start value")
	t.check(loaded["stats"]["vitality"] == StatCalc.STAT_START, "a missing version 1 stat is at the start value")


func _check_missing_file(t: TestUtils) -> void:
	_remove(PATH)
	t.check(SaveSystem.read(PATH) == SaveSystem.defaults(), "a missing save gives the defaults")
	t.check(not FileAccess.file_exists(PATH), "reading a missing save does not create it")


func _check_corrupt_file(t: TestUtils) -> void:
	_remove(PATH + SaveSystem.CORRUPT_SUFFIX)
	_write_text("{ this is not json")
	t.check(SaveSystem.read(PATH) == SaveSystem.defaults(), "a corrupt save gives the defaults")
	t.check(FileAccess.file_exists(PATH + SaveSystem.CORRUPT_SUFFIX),
		"the corrupt save is kept aside, not overwritten")
	t.check(not FileAccess.file_exists(PATH), "the corrupt file no longer sits at the save path")


func _write_text(text: String) -> void:
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
