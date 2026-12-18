extends SceneTree
## Data validation (docs/design.md, "Testing"): covers data/ and tests/data/.
## Grows as content types arrive; M2 checks enemies, M4 weapons, M6 upgrades, M7 the save,
## M8 the System message templates, M9 gates, M10 story scenes and characters,
## M11 hub layouts, M12 weapon areas, gate maps.
## Run: godot --headless --path . --script tests/validate_data.gd

const ENEMY_DIRS: PackedStringArray = ["res://data/enemies/", "res://tests/data/"]
const WEAPON_DIRS: PackedStringArray = ["res://data/weapons/", "res://tests/data/"]
## Scratch file for the default-save round trip.
const SAVE_CHECK_PATH: String = "user://validate_save.json"
const GATE_DIRS: PackedStringArray = ["res://data/gates/", "res://tests/data/"]
## Story scenes beyond data/story/ (which StoryManager always loads).
const TEST_STORY_DIR: String = "res://tests/data/story/"
const TEST_HUB_LAYOUT_PATH: String = "res://tests/data/test_hub_layout.tres"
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
	var gates: Dictionary[StringName, GateData] = {}
	for dir: String in GATE_DIRS:
		for path: String in ContentDB.resource_paths(dir):
			var gate: GateData = load(path) as GateData
			if gate != null:
				_check_gate(t, gate, path, gates, ids, weapon_ids)
	_check_requires(t, gates)
	_check_story(t)
	_check_gate_scenes(t, gates)
	_check_hub_layout(t, Hub.LAYOUT_PATH, gates, true)
	_check_hub_layout(t, TEST_HUB_LAYOUT_PATH, gates, false)
	t.check(not ContentDB.campaign_gates().is_empty(), "there is at least one campaign gate")
	_check_default_save(t, weapon_ids)
	_check_messages(t)
	t.finish(self)


## Every template is a string, every id the code uses has a non-empty one, and every pop-up uses
## the bracketed style.
func _check_messages(t: TestUtils) -> void:
	var path: String = SystemMessages.MESSAGES_PATH
	var raw: Dictionary = SystemMessages.read_file(path)
	t.check(not raw.is_empty(), "%s parses and has templates" % path)
	for key: Variant in raw:
		t.check(raw[key] is String, "%s: %s is a plain string" % [path, key])
	for id: StringName in SystemMessages.REQUIRED_IDS:
		t.check(not str(raw.get(String(id), "")).is_empty(),
			"%s has a template for %s" % [path, id])
	for id: StringName in SystemMessages.POPUP_IDS:
		t.check(id in SystemMessages.REQUIRED_IDS, "pop-up %s is a required id" % id)
		t.check(str(raw.get(String(id), "")).begins_with("["),
			"%s: pop-up %s starts with [" % [path, id])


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
	t.check(e.fade_time >= 0.0, "%s: fade_time >= 0" % path)
	if e.sprite_frames != null:
		_check_sprite(t, "%s: the walk animation" % path, e.sprite_frames, e.animation)
		if e.sprite_frames.has_animation(e.attack_animation):
			_check_sprite(t, "%s: the attack animation" % path, e.sprite_frames, e.attack_animation)
	if e.raised_frames != null:
		_check_sprite(t, "%s: the raised animation" % path, e.raised_frames, e.raised_animation)
		if e.raised_frames.has_animation(e.rise_animation):
			_check_sprite(t, "%s: the rise animation" % path, e.raised_frames, e.rise_animation)
			t.check(not e.raised_frames.get_animation_loop(e.rise_animation),
				"%s: the rise animation plays once" % path)
	t.check(e.burst_count >= 0, "%s: burst_count >= 0" % path)
	if e.burst_count > 0:
		t.check(e.behavior == EnemyData.Behavior.CHARGER, "%s: only a CHARGER fires a burst" % path)
		t.check(e.attack_damage > 0.0 and e.burst_speed > 0.0,
			"%s: a burst has attack_damage and burst_speed > 0" % path)
	if e.shot_look != null:
		_check_look(t, "%s: the shot look" % path, e.shot_look)
	if e.behavior in [EnemyData.Behavior.CHARGER, EnemyData.Behavior.RANGED]:
		t.check(e.attack_range > 0.0, "%s: an attacking behavior has attack_range > 0" % path)
		t.check(e.attack_speed > 0.0, "%s: an attacking behavior has attack_speed > 0" % path)
		t.check(e.telegraph_time >= 0.0, "%s: telegraph_time >= 0" % path)
	if e.behavior == EnemyData.Behavior.RANGED:
		t.check(e.attack_damage > 0.0, "%s: a RANGED enemy has attack_damage > 0" % path)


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
	t.check(w.kind in [WeaponData.Kind.PROJECTILE, WeaponData.Kind.CHAIN] or w.area > 0.0,
		"%s: an ORBIT, PULSE, RAISE or STRIKE weapon has area > 0" % path)
	t.check(w.kind not in [WeaponData.Kind.CHAIN, WeaponData.Kind.STRIKE] or w.reach > 0.0,
		"%s: a CHAIN or STRIKE weapon has reach > 0" % path)
	if w.look != null:
		_check_look(t, "%s: the look" % path, w.look)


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


func _check_gate(t: TestUtils, g: GateData, path: String, gates: Dictionary[StringName, GateData],
		enemy_ids: Dictionary[StringName, String], weapon_ids: Dictionary[StringName, String]) -> void:
	t.check(g.id != &"", "%s has an id" % path)
	t.check(not gates.has(g.id), "%s: id %s is unique" % [path, g.id])
	gates[g.id] = g
	t.check(not g.fantasy_name.is_empty() and not g.real_name.is_empty(),
		"%s has a fantasy_name and a real_name" % path)
	t.check(g.rank in Meta.RANKS, "%s: rank %s is one of %s" % [path, g.rank, Meta.RANKS])
	t.check(g.duration > 0.0, "%s: duration > 0" % path)
	t.check(g.reward_stat_points >= 0, "%s: reward_stat_points >= 0" % path)
	t.check(enemy_ids.has(g.boss_id), "%s: boss_id %s is a known enemy id" % [path, g.boss_id])
	t.check(g.reward_skill_id == &"" or weapon_ids.has(g.reward_skill_id),
		"%s: reward_skill_id %s is a known weapon id" % [path, g.reward_skill_id])
	if g.map != null:
		for problem: String in g.map.problems():
			t.check(false, "%s: map: %s" % [path, problem])
	for w: WaveData in g.waves:
		t.check(enemy_ids.has(w.enemy_id), "%s: wave enemy_id %s is a known enemy id" % [path, w.enemy_id])
		t.check(w.spawns_per_second > 0.0, "%s: spawns_per_second > 0" % path)
		t.check(w.end_time > w.start_time, "%s: a wave ends after it starts" % path)
		t.check(w.max_alive >= 1, "%s: max_alive >= 1" % path)
		t.check(w.end_spawns_per_second >= 0.0 and w.end_max_alive >= 0,
			"%s: a wave's end values are 0 (no ramp) or more" % path)


## Story files parse cleanly, scene ids are unique (StoryManager reports repeats as problems),
## start_scene exists, every scene has lines, every speaker is a character, and every character
## has a name and a valid color.
func _check_story(t: TestUtils) -> void:
	StoryManager.ensure_loaded()
	t.check(not StoryManager.chapter_paths(StoryManager.STORY_DIR).is_empty(), "there is at least one chapter file")
	StoryManager.load_dir(TEST_STORY_DIR)
	for problem: String in StoryManager.problems:
		t.check(false, "story data: " + problem)
	t.check(StoryManager.has_scene(StoryManager.start_scene()),
		"%s: start_scene %s exists" % [StoryManager.CONFIG_PATH, StoryManager.start_scene()])
	for id: StringName in StoryManager.scenes:
		var s: StoryManager.Scene = StoryManager.scenes[id]
		t.check(not s.lines.is_empty(), "%s: scene %s has at least one line" % [s.source, id])
		for line: StoryManager.Line in s.lines:
			t.check(StoryManager.character(line.speaker) != null,
				"%s: scene %s speaker %s is in characters.json" % [s.source, id, line.speaker])
			t.check(not line.text.is_empty(), "%s: scene %s has no empty lines" % [s.source, id])
	for id: StringName in StoryManager.characters:
		t.check(not StoryManager.characters[id].display_name.is_empty(), "character %s has a display_name" % id)


## Every scene id a gate names exists.
func _check_gate_scenes(t: TestUtils, gates: Dictionary[StringName, GateData]) -> void:
	for id: StringName in gates:
		var g: GateData = gates[id]
		for scene_id: StringName in [g.intro_chapter, g.outro_chapter, g.loss_chapter]:
			t.check(scene_id == &"" or StoryManager.has_scene(scene_id),
				"gate %s: scene %s exists" % [id, scene_id])
		t.check(not g.scripted_loss or g.loss_chapter != &"", "gate %s: a scripted loss has a loss_chapter" % id)


## A hub layout places known gates (the campaign layout: every campaign gate exactly once) and
## characters with known scenes, all inside its bounds and on its floor, none overlapping each
## other or the spot where the player starts, with room for the player to pass between them; the
## start and the spot in front of each gate are walkable.
func _check_hub_layout(t: TestUtils, path: String, gates: Dictionary[StringName, GateData],
		campaign: bool) -> void:
	var layout: HubLayout = load(path) as HubLayout
	t.check(layout != null, "%s is a HubLayout" % path)
	if layout == null:
		return
	t.check(layout.bounds.has_area(), "%s: bounds have an area" % path)
	t.check(layout.gate_ids.size() == layout.gate_positions.size(), "%s: a position per gate" % path)
	var spots: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in mini(layout.gate_ids.size(), layout.gate_positions.size()):
		var id: StringName = layout.gate_ids[i]
		t.check(gates.has(id), "%s: gate %s is a known gate id" % [path, id])
		t.check(layout.gate_ids.count(id) == 1, "%s: gate %s is placed once" % [path, id])
		spots.append(layout.gate_positions[i])
		radii.append(HubWorld.GATE_RADIUS)
	if campaign:
		for gate: GateData in ContentDB.campaign_gates():
			t.check(layout.gate_ids.has(gate.id), "%s: campaign gate %s is placed" % [path, gate.id])
	for npc: HubNpc in layout.npcs:
		t.check(StoryManager.character(npc.character_id) != null,
			"%s: character %s is in characters.json" % [path, npc.character_id])
		t.check(not npc.scenes.is_empty() and npc.scene_flags.size() == npc.scenes.size(),
			"%s: %s has scenes and a flag (or empty) per scene" % [path, npc.character_id])
		for scene_id: StringName in npc.scenes:
			t.check(StoryManager.has_scene(scene_id), "%s: %s scene %s exists" % [path, npc.character_id, scene_id])
		if npc.sprite_frames != null:
			_check_sprite(t, "%s: %s's idle animation" % [path, npc.character_id], npc.sprite_frames,
				npc.animation)
		spots.append(npc.position)
		radii.append(HubWorld.NPC_RADIUS)
	if layout.gate_frames != null:
		_check_sprite(t, "%s: the gate portal" % path, layout.gate_frames, layout.gate_animation)
	var start: Vector2 = layout.bounds.get_center()
	_check_hub_map(t, path, layout)
	t.check(layout.is_walkable(start, Player.RADIUS), "%s: the start is walkable" % path)
	for gate_spot: Vector2 in layout.gate_positions:
		t.check(layout.is_walkable(Hub.return_point(gate_spot), Player.RADIUS),
			"%s: the spot in front of the gate at %s is walkable" % [path, gate_spot])
	for i: int in spots.size():
		t.check(layout.is_walkable(spots[i], 0.0), "%s: %s stands on the floor" % [path, spots[i]])
		t.check(layout.bounds.grow(-radii[i]).has_point(spots[i]), "%s: %s is inside the bounds" % [path, spots[i]])
		t.check(spots[i].distance_to(start) >= radii[i] + Player.RADIUS,
			"%s: %s is clear of the start" % [path, spots[i]])
		for j: int in range(i + 1, spots.size()):
			t.check(spots[i].distance_to(spots[j]) >= radii[i] + radii[j] + Player.RADIUS * 2.0,
				"%s: %s and %s do not overlap" % [path, spots[i], spots[j]])


## A tiled map's rows are all as wide, its blocks are whole tiles inside the sheet, and its props
## have a picture (or a playable animation) inside the bounds, with any solid part inside it.
func _check_hub_map(t: TestUtils, path: String, layout: HubLayout) -> void:
	if not layout.has_map():
		return
	t.check(layout.tile_scale > 0, "%s: tile_scale > 0" % path)
	t.check(layout.tiles.texture != null and layout.tiles.tile_size > 0,
		"%s: the tiles have a sheet and a tile size" % path)
	if layout.tiles.texture == null or layout.tiles.tile_size <= 0:
		return
	for row: String in layout.tile_rows:
		t.check(row.length() == layout.tile_columns(), "%s: every tile row is as wide" % path)
	var sheet: Rect2i = Rect2i(Vector2i.ZERO, Vector2i(layout.tiles.texture.get_size()))
	for block: Rect2i in [layout.tiles.floor_block, layout.tiles.wall_block]:
		t.check(block.has_area() and sheet.encloses(block)
			and block.size.x % layout.tiles.tile_size == 0 and block.size.y % layout.tiles.tile_size == 0,
			"%s: block %s is whole tiles inside the sheet" % [path, block])
	for prop: HubProp in layout.props:
		t.check(prop.texture != null or prop.is_animated(),
			"%s: the prop at %s has a picture or an animation" % [path, prop.position])
		if prop.is_animated():
			_check_sprite(t, "%s: the prop at %s's animation" % [path, prop.position], prop.sprite_frames,
				prop.animation)
		elif prop.texture == null:
			continue
		t.check(layout.bounds.encloses(layout.prop_rect(prop)), "%s: the prop at %s is inside the bounds"
			% [path, prop.position])
		t.check(Rect2i(Vector2i.ZERO, prop.art_size()).encloses(prop.solid),
			"%s: the prop at %s has its solid part inside its picture" % [path, prop.position])


## Every requires names a known gate, and following requires never loops.
func _check_requires(t: TestUtils, gates: Dictionary[StringName, GateData]) -> void:
	for id: StringName in gates:
		var seen: Array[StringName] = [id]
		var next: StringName = gates[id].requires
		while next != &"":
			t.check(gates.has(next), "gate %s: requires %s is a known gate id" % [id, next])
			if not gates.has(next):
				break
			if seen.has(next):
				t.check(false, "gate %s: the requires chain has a cycle at %s" % [id, next])
				break
			seen.append(next)
			next = gates[next].requires


## A SpriteLook has a drawable animation and a positive scale.
func _check_look(t: TestUtils, who: String, look: SpriteLook) -> void:
	t.check(look.sprite_frames != null and look.scale > 0.0,
		"%s has sprite_frames and a positive scale" % who)
	if look.sprite_frames != null:
		_check_sprite(t, who, look.sprite_frames, look.animation)


## A sprite animation exists, has frames, each with a texture and a positive duration, and
## plays at a positive speed. who names it in failure messages.
func _check_sprite(t: TestUtils, who: String, frames: SpriteFrames, animation: StringName) -> void:
	t.check(frames.has_animation(animation), "%s exists" % who)
	if not frames.has_animation(animation):
		return
	t.check(frames.get_frame_count(animation) > 0 and frames.get_animation_speed(animation) > 0.0,
		"%s has frames and a positive speed" % who)
	for f: int in frames.get_frame_count(animation):
		t.check(frames.get_frame_texture(animation, f) != null
			and frames.get_frame_duration(animation, f) > 0.0, "%s frame %d is drawable" % [who, f])
