extends SceneTree
## Data validation (docs/design.md, "Testing"): covers data/ and tests/data/.
## Grows as content types arrive; M2 checks enemies, M4 weapons, M6 upgrades, M7 the save.
## Run: godot --headless --path . --script tests/validate_data.gd

const ENEMY_DIRS: PackedStringArray = ["res://data/enemies/", "res://tests/data/"]
const WEAPON_DIRS: PackedStringArray = ["res://data/weapons/", "res://tests/data/"]
## Scratch file for the default-save round trip.
const SAVE_CHECK_PATH: String = "user://validate_save.json"
const UPGRADE_DIRS: PackedStringArray = [
	"res://data/upgrades/", "res://tests/data/", "res://tests/data/upgrades/",
]


func _initialize() -> void:
	var t := TestUtils.new("validate_data")
	var ids: Dictionary[StringName, String] = {}
	for dir: String in ENEMY_DIRS:
		for path: String in ContentDB.resource_paths(dir):
			var enemy: EnemyData = load(path) as EnemyData
			if enemy != null:
				_check_enemy(t, enemy, path, ids)
	t.check(ids.has(Game.PLACEHOLDER_ENEMY_ID), "the placeholder wave's enemy id exists")
	var weapon_ids: Dictionary[StringName, String] = {}
	for dir: String in WEAPON_DIRS:
		for path: String in ContentDB.resource_paths(dir):
			var weapon: WeaponData = load(path) as WeaponData
			if weapon != null:
				_check_weapon(t, weapon, path, weapon_ids)
	t.check(weapon_ids.has(RunState.START_WEAPON_ID), "the starting weapon id exists")
	var upgrade_ids: Dictionary[StringName, String] = {}
	for dir: String in UPGRADE_DIRS:
		for path: String in ContentDB.resource_paths(dir):
			var upgrade: UpgradeData = load(path) as UpgradeData
			if upgrade != null:
				_check_upgrade(t, upgrade, path, upgrade_ids, weapon_ids)
	t.check(not upgrade_ids.is_empty(), "there is at least one upgrade")
	_check_default_save(t, weapon_ids)
	t.finish(self)


func _check_default_save(t: TestUtils, weapon_ids: Dictionary[StringName, String]) -> void:
	var defaults: Dictionary = SaveSystem.defaults()
	t.check(SaveSystem.write(defaults, SAVE_CHECK_PATH), "the default save can be written")
	t.check(SaveSystem.read(SAVE_CHECK_PATH) == defaults, "a default save written and loaded again is identical")
	DirAccess.remove_absolute(SAVE_CHECK_PATH)
	for id: String in defaults["unlocked_skills"]:
		t.check(weapon_ids.has(StringName(id)), "default unlocked skill %s is a known weapon id" % id)


func _check_enemy(t: TestUtils, e: EnemyData, path: String,
		ids: Dictionary[StringName, String]) -> void:
	t.check(e.id != &"", "%s has an id" % path)
	t.check(not ids.has(e.id), "%s: id %s is unique (also in %s)" % [path, e.id, ids.get(e.id, "")])
	ids[e.id] = path
	t.check(not e.fantasy_name.is_empty() and not e.real_name.is_empty(),
		"%s has a fantasy_name and a real_name" % path)
	t.check(e.max_hp > 0.0, "%s: max_hp > 0" % path)
	t.check(e.speed > 0.0, "%s: speed > 0" % path)
	t.check(e.radius > 0.0, "%s: radius > 0" % path)
	t.check(e.attack_cooldown > 0.0, "%s: attack_cooldown > 0" % path)


func _check_weapon(t: TestUtils, w: WeaponData, path: String,
		ids: Dictionary[StringName, String]) -> void:
	t.check(w.id != &"", "%s has an id" % path)
	t.check(not ids.has(w.id), "%s: id %s is unique (also in %s)" % [path, w.id, ids.get(w.id, "")])
	ids[w.id] = path
	t.check(not w.fantasy_name.is_empty() and not w.real_name.is_empty(),
		"%s has a fantasy_name and a real_name" % path)
	t.check(w.cooldown > 0.0, "%s: cooldown > 0" % path)
	t.check(w.speed > 0.0, "%s: speed > 0" % path)
	t.check(w.lifetime > 0.0, "%s: lifetime > 0" % path)
	t.check(w.radius > 0.0, "%s: radius > 0" % path)
	t.check(w.count >= 1, "%s: count >= 1" % path)
	t.check(w.pierce >= 0, "%s: pierce >= 0" % path)


func _check_upgrade(t: TestUtils, u: UpgradeData, path: String,
		ids: Dictionary[StringName, String], weapon_ids: Dictionary[StringName, String]) -> void:
	t.check(u.id != &"", "%s has an id" % path)
	t.check(not ids.has(u.id), "%s: id %s is unique (also in %s)" % [path, u.id, ids.get(u.id, "")])
	ids[u.id] = path
	t.check(not u.display_name.is_empty(), "%s has a display_name" % path)
	t.check(u.max_stacks >= 1, "%s: max_stacks >= 1" % path)
	t.check(u.weight > 0.0, "%s: weight > 0" % path)
	if u.grants_weapon != &"":
		t.check(weapon_ids.has(u.grants_weapon),
			"%s: grants_weapon %s is a known weapon id" % [path, u.grants_weapon])
		return
	if u.target == StatCalc.PLAYER_TARGET:
		t.check(u.stat in StatCalc.PLAYER_STATS, "%s: %s is a player stat" % [path, u.stat])
	else:
		t.check(weapon_ids.has(u.target), "%s: target %s is a known weapon id or player" % [path, u.target])
		t.check(u.stat in StatCalc.WEAPON_STATS, "%s: %s is a weapon stat" % [path, u.stat])
	t.check(u.op != UpgradeData.Op.MULTIPLY or u.amount > 0.0,
		"%s: a MULTIPLY amount is > 0" % path)
