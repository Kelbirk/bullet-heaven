extends SceneTree
## The dash: a press of the dash action in a gate run plays the Dash animation forward and then
## backward, carries the hero well past a walk in the same time, along the way they move (or
## face, standing still), and through enemies and hostile shots unhurt. Holding the action dashes
## once; another dash waits for the cooldown. The hub does not dash.
## Run: godot --headless --path . --script tests/dash_test.gd

const DASH_ACTION: StringName = &"dash"
const TEST_DATA_DIR: String = "res://tests/data/"
const TEST_ENEMY_ID: StringName = &"test_enemy"
const HUB_SCENE: String = "res://scenes/hub.tscn"
const TOLERANCE: float = 0.001
## A dash should cover at least this many times the ground a walk covers in the same time.
const MIN_DASH_GAIN: float = 2.0
## Hostile shot used to check the dodge: lands on the hero, slow, harmless to look at.
const SHOT_DAMAGE: float = 5.0
const SHOT_RADIUS: float = 4.0
const SHOT_LIFETIME: float = 5.0


func _initialize() -> void:
	var t := TestUtils.new("dash")
	ContentDB.ensure_loaded()
	ContentDB.load_dir(TEST_DATA_DIR)
	TestUtils.skip_opening()
	var game: Game = t.load_game(self)
	if game != null:
		await process_frame  # let _ready run before stepping
		_check_animation(t, game)
		_check_distance(t, game)
		_check_direction(t, game)
		_check_hold_and_cooldown(t, game)
		_check_dodge(t, game)
		game.queue_free()
		await process_frame
	await _check_hub(t)
	t.finish(self)


## A fresh, unarmed run with no waves and nothing held.
func _fresh(game: Game) -> void:
	TestUtils.release_all()
	Input.action_release(DASH_ACTION)
	game.schedule = []
	game.start_run()
	TestUtils.disarm(game)


## Steps until the dash ends (or a limit), recording the Dash frame shown at each dashing step.
func _dash_frames(game: Game) -> PackedInt32Array:
	var frames: PackedInt32Array = []
	var limit: int = ceili(Player.dash_length() / TestUtils.STEP) + 2
	for i: int in limit:
		game.step(TestUtils.STEP)
		if not game.player.is_dashing():
			break
		frames.append(game.player.animation.frame)
	return frames


func _check_animation(t: TestUtils, game: Game) -> void:
	_fresh(game)
	Input.action_press(DASH_ACTION)
	var frames: PackedInt32Array = _dash_frames(game)
	var last: int = game.player.animation.sprite_frames.get_frame_count(Player.DASH_ANIMATION) - 1
	t.check(game.player.animation.sprite_frames.has_animation(Player.DASH_ANIMATION) and last > 0,
		"the hero has a Dash animation")
	var peak: int = 0
	for i: int in frames.size():
		if frames[i] == last:
			peak = i
			break
	var rises: bool = frames.size() > 0 and frames[0] == 0 and peak > 0
	for i: int in peak:
		rises = rises and frames[i] <= frames[i + 1]
	var falls: bool = peak < frames.size() - 1 and frames[frames.size() - 1] <= 1
	for i: int in range(peak, frames.size() - 1):
		falls = falls and frames[i] >= frames[i + 1]
	t.check(rises, "a dash plays its animation forward from the first frame to the last")
	t.check(falls, "then backward to the first frame")
	t.check_near(frames.size() * TestUtils.STEP, Player.dash_length(), TestUtils.STEP * 1.5,
		"a dash lasts its out and back times")
	t.check(game.player.animation.animation != Player.DASH_ANIMATION,
		"after a dash the hero walks or idles again")


func _check_distance(t: TestUtils, game: Game) -> void:
	_fresh(game)
	var frames: int = ceili(Player.dash_length() / TestUtils.STEP)
	TestUtils.hold([&"move_right"])
	TestUtils.step_game(game, frames)
	var walked: float = game.player.position.x
	_fresh(game)
	TestUtils.hold([&"move_right", DASH_ACTION])
	TestUtils.step_game(game, frames)
	t.check(game.player.position.x > walked * MIN_DASH_GAIN,
		"a dash carries the hero well past a walk (%.0f px against %.0f)" % [game.player.position.x, walked])
	t.check(is_zero_approx(game.player.position.y), "a dash goes the way the hero moves")


func _check_direction(t: TestUtils, game: Game) -> void:
	_fresh(game)
	TestUtils.hold([&"move_left"])
	game.step(TestUtils.STEP)
	TestUtils.release_all()
	game.step(TestUtils.STEP)
	var start: Vector2 = game.player.position
	Input.action_press(DASH_ACTION)
	_dash_frames(game)
	t.check(game.player.position.x < start.x - TOLERANCE and game.player.faces_left(),
		"standing still, a dash goes the way the hero faces")
	# Steering is ignored mid-dash.
	_fresh(game)
	TestUtils.hold([&"move_right", DASH_ACTION])
	game.step(TestUtils.STEP)
	TestUtils.release_all()
	TestUtils.hold([&"move_down"])
	for i: int in ceili(Player.dash_length() / TestUtils.STEP) - 2:
		game.step(TestUtils.STEP)
	t.check(is_zero_approx(game.player.position.y), "the hero cannot steer a dash")


func _check_hold_and_cooldown(t: TestUtils, game: Game) -> void:
	_fresh(game)
	Input.action_press(DASH_ACTION)
	_dash_frames(game)
	game.step(TestUtils.STEP)
	t.check(not game.player.is_dashing(), "holding the dash action dashes once")
	Input.action_release(DASH_ACTION)
	game.step(TestUtils.STEP)
	Input.action_press(DASH_ACTION)
	game.step(TestUtils.STEP)
	t.check(not game.player.is_dashing(), "a dash waits for its cooldown")
	Input.action_release(DASH_ACTION)
	var wait: int = ceili(Player.DASH_COOLDOWN / TestUtils.STEP)
	TestUtils.step_game(game, wait)
	Input.action_press(DASH_ACTION)
	game.step(TestUtils.STEP)
	t.check(game.player.is_dashing(), "a fresh press dashes again after the cooldown")


func _check_dodge(t: TestUtils, game: Game) -> void:
	_fresh(game)
	var enemy: EnemyData = ContentDB.enemy(TEST_ENEMY_ID)
	t.check(enemy != null and enemy.contact_damage > 0.0, "test_enemy hurts on contact (needed below)")
	if enemy == null:
		return
	Input.action_press(DASH_ACTION)
	game.step(TestUtils.STEP)
	t.check(game.player.is_dashing(), "the dash has started")
	var hp: float = game.run_state.hp
	game.enemies.spawn(enemy, game.player.position)
	game.projectiles.spawn(game.player.position, Vector2.ZERO, SHOT_DAMAGE, SHOT_RADIUS,
		SHOT_LIFETIME, 0, Color.WHITE, true)
	game.step(TestUtils.STEP)
	t.check(game.run_state.hp == hp, "a dashing hero takes no contact or shot damage")
	t.check(game.projectiles.hostile_count() == 1, "a hostile shot flies on through a dash")


func _check_hub(t: TestUtils) -> void:
	var packed: PackedScene = load(HUB_SCENE) as PackedScene
	var hub: Node = packed.instantiate()
	root.add_child(hub)
	await process_frame
	var player: Player = hub.get_node("Player") as Player
	TestUtils.release_all()
	Input.action_press(DASH_ACTION)
	for i: int in 3:
		hub.call(&"step", TestUtils.STEP)
	t.check(not player.is_dashing(), "the hub does not dash")
	Input.action_release(DASH_ACTION)
	hub.queue_free()
	await process_frame
