# Bullet Heaven

A bullet heaven (survivor-like) game in Godot 4.7.2, GDScript only.
The spec is `docs/design.md`: read it at the start of every session.

## Environment
- Runs in a dev container, headless only: there is no display and no editor.
- Project root is the repo root, /workspaces/bullet-heaven (`project.godot` lives here, so `res://` = repo root). Godot binary: `godot`.

## Commands
- Import/validate: `godot --headless --path . --import`
- Smoke run: `godot --headless --path . --quit-after 120`
- Tests: `tests/run_all.sh` (import, every test script and the data validation; exits non-zero on any failure).
  A single test: `godot --headless --path . --script tests/<name>.gd`
- Benchmark: `tests/bench.gd` (also run by `run_all.sh`) plays a run at the ceiling (150 enemies, 100 shots) and fails over its step and frame budgets; a 2x stress pass also fails if cost grows much faster than the load. It prints its timings. If a change makes it fail, find the cost; don't raise a budget without asking.
- No test framework: tests are plain `extends SceneTree` scripts using `TestUtils` (`tests/test_utils.gd`) and ending with `t.finish(self)`, which prints `[PASS]` and quits 0, or quits 1.
- `run_all.sh` fails on a non-zero exit, a timeout (a script error leaves Godot hanging), any `SCRIPT ERROR`/`ERROR:`/`WARNING:` line, or a missing `[PASS]`.
- Change project settings through `ProjectSettings` from a one-off script, not by hand.

## Conventions
- Typed GDScript everywhere (`var hp: int = 10`, `func f() -> void:`); untyped declarations are errors in `project.godot`.
- Data-driven: enemies, weapons, upgrades and gates are `Resource` files in `data/`; story and System message text are JSON in `data/story/`, never in scripts.
- Enemies, projectiles, XP gems and damage numbers are rows in manager arrays, never nodes; each manager draws its rows in one `_draw()`.
- The game loop runs in a fixed order from `game.gd`'s `step(delta)`; tests call `step()` directly.
- Only autoload: `MetaState`. Reach it as `Meta.state` (its `class_name` plus a static), never by the autoload name: under `--script` scripts compile before autoload names exist, so naming `MetaState` breaks every test. All run data goes through `RunState`.
- Only six `.tscn` files: main, player, hud, upgrade_menu, hub, dialogue.
- Layout: `scenes/`, `scripts/`, `data/`, `tests/` (test-only content in `tests/data/`), `docs/`.
- No script over ~300 lines; no magic numbers (data or named constants).
- Don't hand-edit `.tscn`/`.import` files unless needed; prefer scripts and small, reviewable edits.
- Commit `.uid` files; never commit `.godot/`.

## Definition of done
Run the import command, the smoke run and `tests/run_all.sh`. Fix any errors or warnings before reporting a task as finished, and report the results.
