class_name StoryManager
extends Object
## Story data (docs/design.md, "Story"): every chapter_*.json scene, characters.json and
## story_config.json, loaded once into lookups by id. A static class like ContentDB, not an
## autoload. Holds no text of its own: the dialogue box (scripts/ui/dialogue.gd) shows scenes,
## and MetaState records which were seen and sets their flags.

const STORY_DIR: String = "res://data/story/"
const CHAPTER_PREFIX: String = "chapter_"
const JSON_EXTENSION: String = "json"
const CHARACTERS_PATH: String = "res://data/story/characters.json"
const CONFIG_PATH: String = "res://data/story/story_config.json"
const START_SCENE_KEY: String = "start_scene"
## Portrait color for a character whose color is missing or invalid.
const FALLBACK_COLOR: Color = Color.GRAY


## One line of dialogue.
class Line:
	var speaker: StringName
	var text: String


## One story scene: lines in order, and the flags set when it finishes.
class Scene:
	var id: StringName
	var lines: Array[Line] = []
	var sets_flags: Array[String] = []
	## The chapter file it came from, for error messages.
	var source: String


class Character:
	var id: StringName
	var display_name: String
	var color: Color = FALLBACK_COLOR


static var scenes: Dictionary[StringName, Scene] = {}
static var characters: Dictionary[StringName, Character] = {}
static var start_scene_id: StringName = &""
## Format problems found while loading (also reported as errors); validate_data.gd checks it.
static var problems: PackedStringArray = []
static var _loaded: bool = false


## Loads data/story/ once. Safe to call repeatedly.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_load_characters(CHARACTERS_PATH)
	var config: Dictionary = _read(CONFIG_PATH)
	start_scene_id = StringName(str(config.get(START_SCENE_KEY, "")))
	load_dir(STORY_DIR)


## Loads every chapter_*.json in dir (tests add tests/data/story/ this way). Returns the paths.
static func load_dir(dir: String) -> PackedStringArray:
	ensure_loaded()
	var paths: PackedStringArray = chapter_paths(dir)
	for path: String in paths:
		_load_chapter(path)
	return paths


## The chapter files in dir, sorted.
static func chapter_paths(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir):
		if file.begins_with(CHAPTER_PREFIX) and file.get_extension() == JSON_EXTENSION:
			out.append(dir.path_join(file))
	out.sort()
	return out


## The scene with this id, or null.
static func scene(id: StringName) -> Scene:
	ensure_loaded()
	return scenes.get(id, null)


static func has_scene(id: StringName) -> bool:
	return scene(id) != null


## The character with this id, or null.
static func character(id: StringName) -> Character:
	ensure_loaded()
	return characters.get(id, null)


## The scene a new game starts with (story_config.json).
static func start_scene() -> StringName:
	ensure_loaded()
	return start_scene_id


static func _load_chapter(path: String) -> void:
	var raw: Dictionary = _read(path)
	var list: Variant = raw.get("scenes")
	if not list is Array:
		_problem("%s has no scenes list" % path)
		return
	for entry: Variant in list:
		if not entry is Dictionary:
			_problem("%s: a scene is not an object" % path)
			continue
		var s: Scene = _parse_scene(entry, path)
		if s.id == &"":
			_problem("%s: a scene has no id" % path)
		elif scenes.has(s.id):
			_problem("%s: scene id %s is already used in %s" % [path, s.id, scenes[s.id].source])
		else:
			scenes[s.id] = s


static func _parse_scene(entry: Dictionary, path: String) -> Scene:
	var s: Scene = Scene.new()
	s.id = StringName(str(entry.get("id", "")))
	s.source = path
	var lines: Variant = entry.get("lines")
	if lines is Array:
		for raw_line: Variant in lines:
			if raw_line is Dictionary:
				var line: Line = Line.new()
				line.speaker = StringName(str(raw_line.get("speaker", "")))
				line.text = str(raw_line.get("text", ""))
				s.lines.append(line)
			else:
				_problem("%s: scene %s has a line that is not an object" % [path, s.id])
	var flags: Variant = entry.get("sets_flags", [])
	if flags is Array:
		for flag: Variant in flags:
			if flag is String:
				s.sets_flags.append(flag)
			else:
				_problem("%s: scene %s has a flag that is not a string" % [path, s.id])
	else:
		_problem("%s: scene %s sets_flags is not a list" % [path, s.id])
	return s


static func _load_characters(path: String) -> void:
	var list: Variant = _read(path).get("characters")
	if not list is Array:
		_problem("%s has no characters list" % path)
		return
	for entry: Variant in list:
		if not entry is Dictionary:
			_problem("%s: a character is not an object" % path)
			continue
		var c: Character = Character.new()
		c.id = StringName(str(entry.get("id", "")))
		c.display_name = str(entry.get("display_name", ""))
		var color: String = str(entry.get("color", ""))
		if Color.html_is_valid(color):
			c.color = Color.html(color)
		else:
			_problem("%s: character %s has an invalid color %s" % [path, c.id, color])
		if c.id == &"" or characters.has(c.id):
			_problem("%s: character id %s is empty or repeated" % [path, c.id])
		else:
			characters[c.id] = c


## The JSON object in a file, or an empty dictionary (with a problem) if it cannot be read.
static func _read(path: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		_problem("%s is not a JSON object" % path)
		return {}
	return json.data


static func _problem(message: String) -> void:
	problems.append(message)
	push_error("StoryManager: " + message)
