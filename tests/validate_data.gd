extends SceneTree
## Data validation (docs/design.md, "Testing"): covers data/ and tests/data/.
## Grows as content types arrive; M2 checks enemies, M4 weapons.
## Run: godot --headless --path . --script tests/validate_data.gd

const ENEMY_DIRS: PackedStringArray = ["res://data/enemies/", "res://tests/data/"]
const WEAPON_DIRS: PackedStringArray = ["res://data/weapons/", "res://tests/data/"]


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
	t.finish(self)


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
