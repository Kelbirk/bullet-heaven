extends SceneTree
## Smoke test: boots main.tscn and steps the run. Grows with each milestone (docs/design.md, "Testing").
## Run: godot --headless --path . --script tests/smoke_test.gd

const BOOT_FRAMES: int = 120
## One second of simulation at the fixed step.
const MOVE_FRAMES: int = 60
## Allowed error in pixels for movement after MOVE_FRAMES steps.
const MOVE_TOLERANCE: float = 0.5
## Long enough for the placeholder wave to reach its cap (40 at 1/s), with the player moving.
const WAVE_FRAMES: int = 60 * 50


func _initialize() -> void:
	var t := TestUtils.new("smoke")
	var game: Game = t.load_game(self)
	if game != null:
		await process_frame  # let _ready run before stepping
		_check_boot(t, game)
		_check_movement(t, game)
		_check_enemies(t, game)
	_check_grid(t)
	t.finish(self)


func _check_boot(t: TestUtils, game: Game) -> void:
	t.check(game.player != null, "main scene has a Player")
	t.check(game.camera != null, "main scene has a Camera2D")
	t.check(game.grid != null, "main scene has an ArenaGrid")
	t.check(game.player.position == Vector2.ZERO, "player starts at the origin")
	var start_frame: int = game.frame
	TestUtils.step_game(game, BOOT_FRAMES)
	t.check(game.frame - start_frame == BOOT_FRAMES, "step() advances one frame per call")
	t.check(game.run_time >= BOOT_FRAMES * TestUtils.STEP - 0.0001, "run_time advances with steps")
	t.check(game.player.position == Vector2.ZERO, "player stays still with no input")


func _check_movement(t: TestUtils, game: Game) -> void:
	var speed: float = Player.BASE_MOVE_SPEED
	var start: Vector2 = game.player.position
	TestUtils.hold([&"move_right"])
	TestUtils.step_game(game, MOVE_FRAMES)
	var moved: Vector2 = game.player.position - start
	t.check_near(moved.x, speed, MOVE_TOLERANCE, "holding right for 1 s moves BASE_MOVE_SPEED px right")
	t.check_near(moved.y, 0.0, MOVE_TOLERANCE, "holding right does not move vertically")
	t.check(game.camera.position == game.player.position, "camera follows the player")

	start = game.player.position
	TestUtils.hold([&"move_down"])  # right is still held
	TestUtils.step_game(game, MOVE_FRAMES)
	moved = game.player.position - start
	t.check_near(moved.length(), speed, MOVE_TOLERANCE, "diagonal movement is not faster than straight")
	t.check(moved.x > 0.0 and moved.y > 0.0, "right+down moves right and down")

	TestUtils.release_all()
	start = game.player.position
	TestUtils.step_game(game, MOVE_FRAMES)
	t.check(game.player.velocity == Vector2.ZERO, "velocity is zero after release")
	t.check(game.player.position == start, "player stops after release")
	t.check(game.player.facing.is_equal_approx(Vector2.ONE.normalized()), "facing keeps the last direction")
	t.check(game.camera.position == game.player.position, "camera still on the player after stopping")
	t.check(game.grid.view_center == game.camera.position, "grid view follows the camera")


func _check_enemies(t: TestUtils, game: Game) -> void:
	t.check(game.enemies != null, "main scene has an EnemyManager")
	t.check(game.enemies.count() > 0, "enemies exist once the first wave has started")
	var peak: int = 0
	TestUtils.hold([&"move_left"])
	for i: int in WAVE_FRAMES:
		game.step(TestUtils.STEP)
		peak = maxi(peak, game.enemies.count())
	TestUtils.release_all()
	t.check(peak == Game.PLACEHOLDER_MAX_ALIVE,
		"enemy count reaches the wave cap and never exceeds it (peak %d)" % peak)
	var limit: float = Spawner.spawn_radius(game.get_viewport_rect().size) + Spawner.RECYCLE_MARGIN
	var all_near: bool = true
	for p: Vector2 in game.enemies.positions:
		all_near = all_near and p.distance_to(game.player.position) <= limit
	t.check(all_near, "enemies stay within the recycle ring while the player runs")


func _check_grid(t: TestUtils) -> void:
	var spacing: float = ArenaGrid.GRID_SPACING
	# Spans x 10..330 and y -50..150: verticals at 64..320 (5), horizontals at 0..128 (3).
	var rect: Rect2 = Rect2(Vector2(10.0, -50.0), Vector2(320.0, 200.0))
	var points: PackedVector2Array = ArenaGrid.visible_lines(rect, spacing)
	t.check(points.size() == (5 + 3) * 2, "grid draws one line per spacing step inside the view")
	t.check(points.size() >= 2 and points[0].x == spacing, "first vertical line snaps to the spacing")
	for p: Vector2 in points:
		if not rect.grow(0.001).has_point(p):
			t.check(false, "grid line endpoint %s lies inside the view" % p)
			return
