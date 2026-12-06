class_name SaveSystem
extends Object
## Reads and writes the save file (docs/design.md, "Permanent progress"). Only meta_state.gd
## calls it. Saves are plain JSON-shaped dictionaries; normalize() turns whatever a file holds
## into a well-formed save, so a missing key gets its default and a bad value never loads.

const DEFAULT_PATH: String = "user://save.json"
## 2: permanent stats start at 0 instead of 5 (version 1 saves are migrated on load).
const VERSION: int = 2
## Where every permanent stat started in version 1 saves.
const V1_STAT_START: int = 5
const START_RANK: String = "E"
const START_SKILL: String = "magic_bolt"
const JSON_INDENT: String = "\t"
## A save that cannot be parsed is moved aside to its path plus this, so it is not overwritten.
const CORRUPT_SUFFIX: String = ".corrupt"


## A new game's save.
static func defaults() -> Dictionary:
	var stats: Dictionary = {}
	for stat: StringName in StatCalc.PERMANENT_STATS:
		stats[String(stat)] = StatCalc.STAT_START
	return {
		"version": VERSION,
		"rank": START_RANK,
		"stat_points_unspent": 0,
		"stats": stats,
		"unlocked_skills": [START_SKILL],
		"cleared_gates": [],
		"seen_scenes": [],
		"flags": {},
	}


## Writes data to path as JSON. Returns false if the file cannot be opened.
static func write(data: Dictionary, path: String = DEFAULT_PATH) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(data, JSON_INDENT))
	return true


## The save at path, normalized. A missing file gives the defaults. A file that is not a JSON
## object also gives the defaults, after being moved aside to path + CORRUPT_SUFFIX.
static func read(path: String = DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return defaults()
	var json: JSON = JSON.new()  # parse() reports failure quietly; parse_string() logs an error
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
		return normalize(json.data)
	print("SaveSystem: %s is not a valid save; moved to %s%s and starting fresh"
		% [path, path, CORRUPT_SUFFIX])
	DirAccess.rename_absolute(path, path + CORRUPT_SUFFIX)
	return defaults()


## A well-formed save built from raw: every default key present with the right type, numbers
## as ints, stats kept between STAT_START and StatCalc.stat_max(), no negative point count, and
## unknown keys dropped. Older versions are migrated first; a save without a version counts as
## the current one.
static func normalize(raw: Dictionary) -> Dictionary:
	var out: Dictionary = defaults()
	var stat_offset: int = V1_STAT_START - StatCalc.STAT_START \
		if _int(raw.get("version"), VERSION) < VERSION else 0
	var rank: Variant = raw.get("rank")
	if rank is String:
		out["rank"] = rank
	out["stat_points_unspent"] = maxi(0, _int(raw.get("stat_points_unspent"), 0))
	var raw_stats: Variant = raw.get("stats")
	if raw_stats is Dictionary:
		var stats: Dictionary = out["stats"]
		for stat: String in stats:
			var value: int = _int(raw_stats.get(stat), StatCalc.STAT_START + stat_offset) - stat_offset
			stats[stat] = clampi(value, StatCalc.STAT_START, StatCalc.stat_max())
	for key: String in ["unlocked_skills", "cleared_gates", "seen_scenes"]:
		var list: Variant = raw.get(key)
		if list is Array:
			out[key] = _strings(list)
	var flags: Variant = raw.get("flags")
	if flags is Dictionary:
		out["flags"] = flags.duplicate(true)
	return out


## value as an int if it is a number, else fallback (JSON numbers parse as floats).
static func _int(value: Variant, fallback: int) -> int:
	if value is int or value is float:
		return roundi(value)
	return fallback


## The String entries of list, in order, without duplicates.
static func _strings(list: Array) -> Array:
	var out: Array = []
	for entry: Variant in list:
		if entry is String and not out.has(entry):
			out.append(entry)
	return out
