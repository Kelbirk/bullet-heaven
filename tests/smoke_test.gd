extends SceneTree
## Smoke test: boots main.tscn and steps the run. Grows with each milestone (docs/design.md, "Testing").
## Run: godot --headless --path . --script tests/smoke_test.gd

const BOOT_FRAMES: int = 120
## One second of simulation at the fixed step.
const MOVE_FRAMES: int = 60
## Allowed error in pixels for movement after MOVE_FRAMES steps.
const MOVE_TOLERANCE: float = 0.5
## Long enough for the first gate's wave to reach its cap (40 at 1/s), with the player moving.
const WAVE_FRAMES: int = 60 * 50
## Invulnerability given for the wave check: longer than WAVE_FRAMES.
const WAVE_INVULN_SECONDS: float = 1000.0
## Exactly the XP for Lv.1 → Lv.2.
const ONE_LEVEL_XP: int = 9


func _initialize() -> void:
	var t := TestUtils.new("smoke")
	var game: Game = t.load_game(self)
	if game != null:
		await process_frame  # let _ready run before stepping
		_check_boot(t, game)
		_check_movement(t, game)
		_check_contact(t, game)
		_check_enemies(t, game)
		_check_upgrade_menu(t, game)
	_check_grid(t)
	t.finish(self)


func _check_boot(t: TestUtils, game: Game) -> void:
	t.check(game.player != null, "main scene has a Player")
	t.check(game.camera != null, "main scene has a Camera2D")
	t.check(game.grid != null, "main scene has an ArenaGrid")
	t.check(game.player.position == Vector2.ZERO, "player starts at the origin")
	t.check(game.hud != null and game.results_panel != null, "main scene has a HUD and a ResultsPanel")
	t.check(game.run_state != null and game.run_state.hp == RunState.BASE_MAX_HP,
		"a run starts with a RunState at full HP")
	var start_frame: int = game.run_state.frame
	TestUtils.step_game(game, BOOT_FRAMES)
	t.check(game.run_state.frame - start_frame == BOOT_FRAMES, "step() advances one frame per call")
	t.check(game.run_state.run_time >= BOOT_FRAMES * TestUtils.STEP - 0.0001,
		"run_time advances with steps")
	t.check(game.player.position == Vector2.ZERO, "player stays still with no input")


func _check_movement(t: TestUtils, game: Game) -> void:
	var speed: float = RunState.BASE_MOVE_SPEED
	var start: Vector2 = game.player.position
	TestUtils.hold([&"move_right"])
	TestUtils.step_game(game, MOVE_FRAMES)
	var moved: Vector2 = game.player.position - start
	t.check_near(moved.x, speed, MOVE_TOLERANCE, "holding right for 1 s moves BASE_MOVE_SPEED px right")
	t.check_near(moved.y, 0.0, MOVE_TOLERANCE, "holding right does not move vertically")
	t.check(game.camera.position == game.player.position.round(), "camera follows the player")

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
	t.check(game.camera.position == game.player.position.round(), "camera still on the player after stopping")
	t.check(not game.player.animation.flip_h, "the sprite faces right after moving right")
	t.check(game.player.animation.scale.is_equal_approx(Vector2.ONE * SpriteLoop.ART_SCALE),
		"the hero sprite is drawn at ART_SCALE")
	t.check(game.player.animation.animation == Player.IDLE_ANIMATION and game.player.animation.is_playing(),
		"the hero idles while standing still")

	TestUtils.hold([&"move_left"])
	TestUtils.step_game(game, 1)
	t.check(game.player.animation.flip_h, "the sprite flips to face left when moving left")
	t.check(game.player.animation.animation == Player.WALK_ANIMATION, "the hero walks while moving")
	TestUtils.release_all()
	TestUtils.hold([&"move_up"])
	TestUtils.step_game(game, 1)
	t.check(game.player.animation.flip_h, "moving straight up keeps the last left/right look")
	TestUtils.release_all()
	TestUtils.hold([&"move_right"])
	TestUtils.step_game(game, 1)
	t.check(not game.player.animation.flip_h, "the sprite faces right again when moving right")
	TestUtils.release_all()
	t.check(game.grid.view_center == game.camera.position, "grid view follows the camera")


func _check_contact(t: TestUtils, game: Game) -> void:
	t.check(game.run_state.hp == game.run_state.max_hp, "no damage before any enemy touches")
	var thug: EnemyData = ContentDB.enemy(TestUtils.BASIC_ENEMY_ID)
	game.enemies.spawn(thug, game.player.position)
	game.step(TestUtils.STEP)
	t.check_near(game.run_state.hp, game.run_state.max_hp - thug.contact_damage, 0.001,
		"the player takes contact damage when touched")
	t.check(game.player.health_bar.hp == game.run_state.hp, "the health bar shows the new HP")


func _check_enemies(t: TestUtils, game: Game) -> void:
	t.check(game.enemies != null, "main scene has an EnemyManager")
	t.check(game.enemies.count() > 0, "enemies exist once the first wave has started")
	# Stay invulnerable so 50 s in a crowd tests the wave cap, not dying (damage_test.gd does that),
	# and unarmed so kills do not hold the count under the cap (weapon_test.gd tests weapons).
	game.run_state.invuln_left = WAVE_INVULN_SECONDS
	TestUtils.disarm(game)
	# The first wave may ramp, so its cap is checked at each moment.
	var wave: WaveData = game.gate.waves[0]
	var over_cap: int = 0
	TestUtils.hold([&"move_left"])
	for i: int in WAVE_FRAMES:
		game.step(TestUtils.STEP)
		if game.enemies.count() > wave.cap_at(game.run_state.run_time):
			over_cap += 1
	TestUtils.release_all()
	t.check(over_cap == 0, "the enemy count never exceeds the wave's cap (%d steps over)" % over_cap)
	t.check(game.enemies.count() == wave.cap_at(game.run_state.run_time),
		"the enemy count reaches the wave's cap (%d of %d)"
		% [game.enemies.count(), wave.cap_at(game.run_state.run_time)])
	# Recycling runs before the player moves, so allow one step of player movement past the ring.
	var limit: float = Spawner.spawn_radius(game.get_viewport_rect().size) + Spawner.RECYCLE_MARGIN \
		+ game.run_state.move_speed * TestUtils.STEP
	var all_near: bool = true
	for p: Vector2 in game.enemies.positions:
		all_near = all_near and p.distance_to(game.player.position) <= limit
	t.check(all_near, "enemies stay within the recycle ring while the player runs")
	t.check(not game.run_state.ended, "the run is still going")


## Injected XP opens the upgrade menu, and the pick changes the stat it names.
func _check_upgrade_menu(t: TestUtils, game: Game) -> void:
	game.start_run()
	game.gems.drop(game.player.position, ONE_LEVEL_XP)
	game.step(TestUtils.STEP)
	t.check(game.choosing_upgrade and game.upgrade_menu.visible and paused,
		"injected XP opens the upgrade menu and pauses")
	if not game.choosing_upgrade:
		return
	var pick: UpgradeData = game.offered[0]
	var before: float = _stat_of(game, pick)
	game.choose_upgrade(pick.id)
	t.check(_stat_of(game, pick) != before, "picking %s changes %s" % [pick.id, pick.stat])
	t.check(not paused and not game.choosing_upgrade, "the run resumes after the pick")


## The current value of the stat an upgrade names (owned weapon count for a weapon card).
func _stat_of(game: Game, upgrade: UpgradeData) -> float:
	if upgrade.grants_weapon != &"":
		return game.run_state.weapons.size()
	if upgrade.target == StatCalc.PLAYER_TARGET:
		return game.run_state.get(upgrade.stat)
	return game.run_state.weapon_stats[upgrade.target].get(upgrade.stat)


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
