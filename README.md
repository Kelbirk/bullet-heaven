# Bullet Heaven

A top-down survivor-style bullet heaven with a Korean isekai manhwa framing, built in Godot with typed GDScript.
The full spec is [docs/design.md](docs/design.md); agent conventions are in [CLAUDE.md](CLAUDE.md).

## Godot version

Pinned to **Godot 4.7.2-stable** (also set in `.devcontainer/Dockerfile`).
The Windows editor and the container's headless binary must be the same version, or `.tscn`/`.import` files churn.

The repository root is the Godot project root (`res://`). In the dev container it is mounted at `/workspaces/bullet-heaven`.

## Commands

Run from the repository root.

| What | Command |
|---|---|
| Import / validate | `godot --headless --path . --import` |
| Smoke run (boots the main scene for 120 frames) | `godot --headless --path . --quit-after 120` |
| All checks | `tests/run_all.sh` |
| One test | `godot --headless --path . --script tests/smoke_test.gd` |

`tests/run_all.sh` runs the import, the smoke run, every `tests/*_test.gd` and `tests/validate_data.gd` (once it exists). It fails if any command exits non-zero, times out (default 120 s, override with `TEST_TIMEOUT`), prints a script error or warning, or a test script never prints its `[PASS]` line.

## Tests

There is no test framework. Each test is a plain `extends SceneTree` script that uses `TestUtils` (`tests/test_utils.gd`) for checks and ends with `t.finish(self)`, which prints `[PASS]`/`[FAIL]` and quits with 0 or 1. Tests drive the game by calling `Game.step(delta)` (and the hub by `Hub.step(delta)`) directly with a fixed 1/60 s step, so runs are repeatable. `tests/hub_test.gd` uses its own layout (`tests/data/test_hub_layout.tres`, set on `Hub.layout` before the hub enters the tree). `tests/story_test.gd` plays the whole story flow (title → prologue → intro → run → outro) through real scene changes; tests that are not about the story call `TestUtils.skip_opening()` so the hub opens without the title and prologue.

Verified for 4.7.2: autoloads are loaded under `--script` and are already in the tree inside `_initialize()`.

## Project settings

- Viewport 1280×720, `canvas_items` stretch.
- Untyped declarations are errors (`debug/gdscript/warnings/untyped_declaration = Error`).
- Input actions: `move_left`, `move_right`, `move_up`, `move_down` (WASD, arrow keys, left stick, d-pad) `pause` (Esc, gamepad Start), `dismiss_message` (F, gamepad Y), `interact` (E, gamepad A) and `status` (Tab, gamepad Back).
- `scenes/main.tscn` (root `Game`, `scripts/core/game.gd`) holds `ArenaGrid`, `EnemyManager`, a `Player` instance (`scenes/player.tscn`, with its health bar drawn under it), a `Camera2D` that `game.gd` moves onto the player each step, an `XpManager` (XP gems, drawn under enemies), a `WeaponFx` (`scripts/systems/weapon_fx.gd`: orbit bodies and pulse blasts), an `AllyManager` (raised allies and corpses, drawn under enemies), a `HUD` instance (`scenes/hud.tscn`: timer, XP bar and level label), an `UpgradeMenu` instance (`scenes/upgrade_menu.tscn`: the card choice) `ResultsPanel` (`scripts/ui/results_panel.gd`: clear, defeat or left, rewards, Restart and Return to Hub), `MessagePanel` (`scripts/ui/message_panel.gd`, the System message corner) and `PauseMenu` (`scripts/ui/pause_menu.gd`: `pause` opens it, with Resume and Leave Gate).
- All per-run data lives in `RunState` (`scripts/core/run_state.gd`); `Game.start_run()` makes a fresh one, so Restart starts clean. Contact damage adds up every touching enemy's `contact_damage`, then gives 0.5 s of invulnerability.
- Upgrades are `UpgradeData` resources in `data/upgrades/`. Each level-up pauses the tree and opens the menu with up to 3 distinct eligible upgrades, picked by weight (seeded, so runs repeat); with none eligible the level heals 20% of max HP instead. Effective stats are `(base + ADD) × MULTIPLY` (`scripts/systems/stat_calc.gd`), cached in `RunState.weapon_stats` and the player stat fields.
- Weapons (skills) are `WeaponData` resources in `data/weapons/`, of three kinds (`scripts/systems/weapon_system.gd`): PROJECTILE (`magic_bolt`, aimed shots), ORBIT (`orbit_blades`: `count` bodies circling at `area` px, turning `speed` degrees/s, hitting the same enemy again only after `cooldown`) and PULSE (`arcane_pulse`: every `cooldown`, hits everything within `area` px). Runs start with `magic_bolt`; every other unlocked skill appears as a `grants_weapon` card. The bandit camp's first clear unlocks `orbit_blades`; `arcane_pulse` has no gate yet. RAISE (`raise_dead`, M12b) raises the newest corpse near the player as an ally every `cooldown`, up to `count` alive, each lasting `lifetime`; allies and corpses are rows in `scripts/systems/ally_manager.gd` (an `AllyManager` node in `main.tscn`). Allies fight enemies on contact, and enemies go for an ally when it is nearer than the player. Weapons marked `starts_unlocked` (for now `raise_dead`) are unlocked in every save on load.
- Enemies are `EnemyData` resources in `data/enemies/`, loaded by id through `ContentDB`.
- Gates are `GateData` resources in `data/gates/` (test gates live in `tests/data/` and never show in the hub). A run plays `Meta.state.selected_gate()`: its waves run for `duration` (the bandit camp: 120 s for now), then the boss spawns; each wave keeps spawning until its own `end_time` (the bandit camp's: 600 s). Killing the boss clears the gate; dying or Leave Gate fails it. `scripts/systems/gate_rewards.gd` works out the rewards: a first clear gives the gate's stat points, its skill unlock and raises the rank to the gate's; a repeat clear and a death give 1 point; leaving gives 0.
- Main scene is `scenes/hub.tscn` (`scripts/ui/hub.gd`), a walkable hub laid out by `data/hub/hub_layout.tres` (`HubLayout`: bounds, gate positions, `HubNpc` characters with their scenes and the flags those need). `scripts/ui/hub_world.gd` draws the floor, gate portals (colored by rank, labeled with rank, name and Cleared/Locked) and characters (with a **!** while they have an unseen scene), and finds what is in reach. Gates and characters are solid. `interact` on a gate opens the centered gate panel (`scripts/ui/gate_panel.gd`: rewards, Enter Gate, Cancel); a locked gate posts `[Locked]` instead. `interact` on a character plays their newest available scene. `status` opens the status window (`scripts/ui/status_window.gd`: rank, the five permanent stats, unspent points and a **+** per stat, unlocked skills) as a centered pop-up (`scripts/ui/status_panel.gd`); `status`, `pause` or Close closes it. `pause` while walking opens the hub menu (`scripts/ui/hub_menu.gd`: Resume, Return to Title, Quit Game). Movement stops while any panel or scene is open. Back from a run, the player stands in front of that gate. On the first hub visit of a session a centered title panel (`scripts/ui/title_panel.gd`) offers New Game (asks before overwriting an existing save; Cancel or `pause` backs out) and Continue (disabled without a save).
- Story scenes play over the hub in a centered dialogue box (`scenes/dialogue.tscn`, `scripts/ui/dialogue.gd`): Enter/Space/gamepad A or Next for the next line, Esc/gamepad Start or Skip to skip the scene. The only scene changes are hub ↔ run. Scenes, characters and the start scene come from `data/story/chapter_*.json`, `characters.json` and `story_config.json`, loaded by `scripts/systems/story_manager.gd`. A new game plays the start scene (the prologue); a gate's `intro_chapter` plays before its run until seen; a cleared gate's `outro_chapter` plays on the next hub visit until seen (so Restart postpones it). A finished or skipped scene is saved in `seen_scenes` and sets its `sets_flags`. Chapter 1 text is placeholder stubs.
- Autoload `MetaState` (`scripts/core/meta_state.gd`, `class_name Meta`) holds permanent progress and does scene changes. Code reaches it as `Meta.state`, not by the autoload name: under `godot --script` a script naming `MetaState` fails to compile, because autoload names are registered after the test script compiles.
- The save is `user://save.json` (in the container: `~/.local/share/godot/app_userdata/Bullet Heaven/`), read and written only through `scripts/core/save_system.gd`. Missing keys get defaults, bad values are fixed on load, and an unreadable file is moved to `save.json.corrupt`. It is saved after every change. Tests use `user://test_save.json` instead (`TestUtils` switches to it), so they never touch your save.
- Permanent stats start at 0 and take at most 10 points each; every point gives its bonus. Version 1 saves (stats counted from 5) are migrated on load. Each run copies the stats at its start; effective stats are base, then permanent-stat bonuses, then upgrades (`StatCalc.permanent_base()`).
- System messages (`scripts/systems/system_messages.gd`): templates in `data/story/system_messages.json` (id → text with `{name}` fields), shown top right by `MessagePanel`, at most 4 at once. They never pause and never time out. Status updates stay until `dismiss_message` removes the oldest (also while paused); level-ups (`"closes_on": "level_picked"`) ignore it and close when that level's upgrade is picked. A run posts level-ups, the boss spawn, and its result (clear, skill unlock, rank up, defeat or gate abandoned); the hub posts spent stat points. System-voice titles and labels (status window, upgrade menu, results, pause menu, gate select) also come from that file.
