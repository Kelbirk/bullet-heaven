extends SceneTree
## Sprite looks: a looping SpriteLook wraps and a play-once one holds its last frame; a
## projectile keeps its look and its age through row removal; the shipped wind slash, scimitars,
## tornado and arrow are attached to their weapons and the archer; the wind pulse is unlocked
## from the start; and a run with every weapon draws them without errors.
## Run: godot --headless --path . --script tests/look_test.gd

const BOLT_ID: StringName = &"magic_bolt"
const ORBIT_ID: StringName = &"orbit_blades"
const PULSE_ID: StringName = &"arcane_pulse"
const ARCHER_ID: StringName = &"bandit_archer"
const ANIM: StringName = &"fly"
const FRAMES: int = 3
const FPS: float = 10.0
## Half a frame in: still frame 0. Past the end: wraps when looping, held when not.
const EARLY: float = 0.05
const LATE: float = 0.35
const SHOT_LIFE: float = 2.0
const SHOT_AGE: float = 0.5
const RUN_FRAMES: int = 90
const EXTRA_WEAPONS: Array[StringName] = [ORBIT_ID, PULSE_ID]


func _initialize() -> void:
	var t := TestUtils.new("look")
	ContentDB.ensure_loaded()
	_check_timing(t)
	_check_rows(t)
	_check_content(t)
	var game: Game = t.load_game(self)
	await process_frame
	await _check_run(t, game)
	t.finish(self)


func _look(loops: bool) -> SpriteLook:
	var frames := SpriteFrames.new()
	frames.add_animation(ANIM)
	frames.set_animation_loop(ANIM, loops)
	frames.set_animation_speed(ANIM, FPS)
	for i: int in FRAMES:
		frames.add_frame(ANIM, PlaceholderTexture2D.new())
	var look := SpriteLook.new()
	look.sprite_frames = frames
	look.animation = ANIM
	return look


func _frame_of(look: SpriteLook, time: float) -> Texture2D:
	return look.sprite_frames.get_frame_texture(ANIM, SpriteLoop.frame_at(
		SpriteLoop.frame_ends(look.sprite_frames, ANIM), time))


func _check_timing(t: TestUtils) -> void:
	var looping: SpriteLook = _look(true)
	var once: SpriteLook = _look(false)
	t.check(looping.texture_at(EARLY) == looping.sprite_frames.get_frame_texture(ANIM, 0),
		"a look starts on its first frame")
	t.check(looping.texture_at(LATE) == _frame_of(looping, LATE)
		and looping.texture_at(LATE) == looping.sprite_frames.get_frame_texture(ANIM, 0),
		"a looping look wraps back to its first frame")
	t.check(once.texture_at(LATE) == once.sprite_frames.get_frame_texture(ANIM, FRAMES - 1),
		"a play-once look holds its last frame")
	t.check(SpriteLook.new().texture_at(0.0) == null, "a look without frames draws nothing")


func _check_rows(t: TestUtils) -> void:
	var shots := ProjectileManager.new()
	var look: SpriteLook = _look(false)
	shots.spawn(Vector2.ZERO, Vector2.RIGHT, 1.0, 1.0, SHOT_LIFE, 0, Color.WHITE)
	shots.spawn(Vector2.ZERO, Vector2.RIGHT, 1.0, 1.0, SHOT_LIFE, 0, Color.WHITE, true, look)
	shots.step(SHOT_AGE)
	shots.remove(0)
	t.check(shots.count() == 1 and shots.looks[0] == look and shots.hostile[0] == 1,
		"a shot keeps its look when another row is removed")
	t.check_near(shots.life_total[0] - shots.life_left[0], SHOT_AGE, 0.001,
		"a shot's age is its lifetime minus the time it has left")
	shots.clear()
	t.check(shots.looks.is_empty() and shots.life_total.is_empty(), "clear() empties the look rows")
	shots.free()


func _check_content(t: TestUtils) -> void:
	for id: StringName in [BOLT_ID, ORBIT_ID, PULSE_ID]:
		var w: WeaponData = ContentDB.weapon(id)
		t.check(w != null and w.look != null and w.look.texture_at(0.0) != null,
			"%s has a drawable look" % id)
	var archer: EnemyData = ContentDB.enemy(ARCHER_ID)
	t.check(archer != null and archer.shot_look != null and archer.shot_look.texture_at(0.0) != null,
		"the archer shoots arrows")
	var pulse: WeaponData = ContentDB.weapon(PULSE_ID)
	t.check(pulse != null and pulse.starts_unlocked and not pulse.look.turns,
		"the wind pulse starts unlocked and its tornadoes stay upright")


## Every weapon in hand, enemies near: drawing slashes, scimitars and tornadoes raises no errors.
func _check_run(t: TestUtils, game: Game) -> void:
	for id: StringName in EXTRA_WEAPONS:
		game.run_state.add_weapon(id)
	t.check(game.run_state.weapons.size() == 1 + EXTRA_WEAPONS.size(), "the run holds every weapon")
	for i: int in RUN_FRAMES:
		game.step(1.0 / 60.0)
		await process_frame
	t.check(game.run_state.run_time > 0.0, "the run steps while drawing every look")
