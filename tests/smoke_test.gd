extends SceneTree
## Smoke test: boots main.tscn and steps the run. Grows with each milestone (docs/design.md, "Testing").
## Run: godot --headless --path . --script tests/smoke_test.gd

const BOOT_FRAMES: int = 120


func _initialize() -> void:
	var t := TestUtils.new("smoke")
	var game: Game = t.load_game(self)
	if game != null:
		await process_frame  # let _ready run before stepping
		var start_frame: int = game.frame
		TestUtils.step_game(game, BOOT_FRAMES)
		t.check(game.frame - start_frame == BOOT_FRAMES, "step() advances one frame per call")
		t.check(game.run_time >= BOOT_FRAMES * TestUtils.STEP - 0.0001, "run_time advances with steps")
	t.finish(self)
