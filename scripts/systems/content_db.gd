class_name ContentDB
extends Object
## Content lookup by id, filled once at startup (docs/design.md, "Rules for data").
## A static class, not an autoload: call ensure_loaded() before the first lookup.
## Tests may call load_dir() on tests/data/ to add test-only content.

const ENEMY_DIR: String = "res://data/enemies/"
const WEAPON_DIR: String = "res://data/weapons/"
const UPGRADE_DIR: String = "res://data/upgrades/"
## Gates here are the campaign's, listed in the hub; gates loaded from elsewhere (tests) are not.
const GATE_DIR: String = "res://data/gates/"
## Resource file extensions as listed by ResourceLoader (.res in exported builds).
const RESOURCE_EXTENSIONS: PackedStringArray = ["tres", "res"]

static var enemies: Dictionary[StringName, EnemyData] = {}
static var weapons: Dictionary[StringName, WeaponData] = {}
static var upgrades: Dictionary[StringName, UpgradeData] = {}
static var gates: Dictionary[StringName, GateData] = {}
## Ids of the gates in GATE_DIR, in file order: the hub's gate select.
static var campaign_gate_ids: Array[StringName] = []
static var _loaded: bool = false


## Loads every data directory once. Safe to call repeatedly.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	load_dir(ENEMY_DIR)
	load_dir(WEAPON_DIR)
	load_dir(UPGRADE_DIR)
	for res: Resource in load_dir(GATE_DIR):
		if res is GateData:
			campaign_gate_ids.append((res as GateData).id)


## Loads every resource in dir and files it by type and id. Returns the resources loaded.
static func load_dir(dir: String) -> Array[Resource]:
	var loaded: Array[Resource] = []
	for path: String in resource_paths(dir):
		var res: Resource = load(path)
		if res is EnemyData:
			var enemy: EnemyData = res
			if enemies.has(enemy.id) and enemies[enemy.id] != enemy:
				push_error("ContentDB: duplicate enemy id %s in %s" % [enemy.id, path])
			enemies[enemy.id] = enemy
		elif res is WeaponData:
			var weapon: WeaponData = res
			if weapons.has(weapon.id) and weapons[weapon.id] != weapon:
				push_error("ContentDB: duplicate weapon id %s in %s" % [weapon.id, path])
			weapons[weapon.id] = weapon
		elif res is UpgradeData:
			var upgrade: UpgradeData = res
			if upgrades.has(upgrade.id) and upgrades[upgrade.id] != upgrade:
				push_error("ContentDB: duplicate upgrade id %s in %s" % [upgrade.id, path])
			upgrades[upgrade.id] = upgrade
		elif res is GateData:
			var gate_data: GateData = res
			if gates.has(gate_data.id) and gates[gate_data.id] != gate_data:
				push_error("ContentDB: duplicate gate id %s in %s" % [gate_data.id, path])
			gates[gate_data.id] = gate_data
		loaded.append(res)
	return loaded


## Full paths of the resource files directly inside dir.
static func resource_paths(dir: String) -> PackedStringArray:
	var paths: PackedStringArray = []
	for file: String in ResourceLoader.list_directory(dir):
		if file.get_extension() in RESOURCE_EXTENSIONS:
			paths.append(dir.path_join(file))
	return paths


## The enemy with this id, or null if there is none.
static func enemy(id: StringName) -> EnemyData:
	return enemies.get(id, null)


## The weapon with this id, or null if there is none.
static func weapon(id: StringName) -> WeaponData:
	return weapons.get(id, null)


## The upgrade with this id, or null if there is none.
static func upgrade(id: StringName) -> UpgradeData:
	return upgrades.get(id, null)


## The gate with this id, or null if there is none.
static func gate(id: StringName) -> GateData:
	return gates.get(id, null)


## The campaign's gates (data/gates/), in file order.
static func campaign_gates() -> Array[GateData]:
	ensure_loaded()
	var out: Array[GateData] = []
	for id: StringName in campaign_gate_ids:
		out.append(gates[id])
	return out
