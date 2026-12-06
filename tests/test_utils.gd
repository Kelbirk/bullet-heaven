class_name TestUtils
extends RefCounted
## Shared helpers for headless tests. Each test is an `extends SceneTree` script:
##   var t := TestUtils.new("smoke")
##   t.check(cond, "what should be true")
##   t.finish(self)   # prints a summary and quits with 0 (pass) or 1 (fail)
## Creating one points MetaState at a fresh test save, so tests start from the defaults and
## never touch the player's own save.

## Fixed simulation step used by every test (matches physics_ticks_per_second = 60).
const STEP: float = 1.0 / 60.0
const MAIN_SCENE: String = "res://scenes/main.tscn"
## Save file every test uses instead of the player's (see Meta.state.use_save()).
const TEST_SAVE_PATH: String = "user://test_save.json"
## The first campaign gate's enemy, for tests that need a real one.
const BASIC_ENEMY_ID: StringName = &"bandit_thug"
const MOVE_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

var test_name: String
var checks: int = 0
var failures: PackedStringArray = []


func _init(name: String) -> void:
	test_name = name
	Meta.state.use_save(TEST_SAVE_PATH)


## Records one assertion. Failures are collected so one run reports all of them.
func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("[FAIL] %s: %s" % [test_name, message])


## Approximate float comparison for simulation values.
func check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	check(absf(actual - expected) <= tolerance,
		"%s (expected %s, got %s)" % [message, expected, actual])


## Loads and adds main.tscn to the tree. Returns null (and records a failure) if it cannot load.
func load_game(tree: SceneTree) -> Game:
	var packed: PackedScene = load(MAIN_SCENE) as PackedScene
	check(packed != null, "main.tscn loads")
	if packed == null:
		return null
	var game: Game = packed.instantiate() as Game
	check(game != null, "main.tscn root has game.gd")
	if game == null:
		return null
	# Only explicit step() calls advance the run, so awaited frames cannot move anything.
	game.set_physics_process(false)
	tree.root.add_child(game)
	return game


## Scripted input: presses the given input actions at full strength until release_all().
static func hold(actions: Array[StringName]) -> void:
	for action: StringName in actions:
		Input.action_press(action)


## Releases every movement action.
static func release_all() -> void:
	for action: StringName in MOVE_ACTIONS:
		Input.action_release(action)


## Steps the simulation directly, independent of real frame timing.
static func step_game(game: Game, frames: int) -> void:
	for i: int in frames:
		game.step(STEP)


## For tests that are not about the story: the title counts as shown and the start scene as
## seen, so a hub opens straight onto its own controls.
static func skip_opening() -> void:
	Meta.state.title_shown = true
	Meta.state.finish_scene(StoryManager.start_scene())


## Takes every weapon away from the current run, for tests of enemies or contact damage
## that must not be shot. start_run() gives the starting weapon back.
static func disarm(game: Game) -> void:
	game.run_state.weapons.clear()
	game.run_state.weapon_cooldowns.clear()
	game.projectiles.clear()


## Prints a summary and exits the process: 0 if every check passed, 1 otherwise.
func finish(tree: SceneTree) -> void:
	if failures.is_empty():
		print("[PASS] %s: %d checks" % [test_name, checks])
		tree.quit(0)
	else:
		printerr("[FAIL] %s: %d of %d checks failed" % [test_name, failures.size(), checks])
		tree.quit(1)
