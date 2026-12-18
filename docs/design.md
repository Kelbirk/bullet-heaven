Bullet-Heaven Architecture & Data Spec (Godot 4)
Nov 22, 2026 · @Matthew
Goals and scope
The game is a single-player, top-down 2D action game in Godot 4, told like a Korean isekai power-fantasy manhwa: a weak protagonist, a game-like System that tracks every stat, and a steep climb to overwhelming power. Moment to moment it plays as a survivor-style bullet-heaven where weapons fire automatically, enemies swarm, and kills drop XP that opens a choice of upgrades. The combat loop is built and tuned first, and the story and meta layers are built around it in slices. The story opens as a summoned-hero fantasy and later reveals that the fantasy is a lie told to a captured soldier.
In scope for the first playable
• One playable protagonist, moved with keyboard (WASD) or gamepad.
• Auto-firing weapons (called skills in the story), with 3 types at first: projectile, orbiting, area pulse.
• 4 enemy types and timed waves that scale up over a 10-minute gate run, ending in one gate boss.
• XP gems, level-ups, and a 3-choice upgrade screen.
• A status window with permanent stat points that carry over between runs.
• System messages: pop-ups for boss spawns, results and other status updates, written in the System's voice (level-ups are announced by the upgrade menu's title).
• A save file holding stats, unlocked skills, cleared gates, and story progress.
• A prologue (the summoning) and Chapter 1: dialogue scenes plus the first bandit-camp training gate, so the story and the run loop are tested together.
• HUD (health, XP bar, timer), pause, game over, restart.
• Placeholder art drawn in code, with no imported sprites or audio files.
Out of scope until the loop is fun
• Additional playable characters and cosmetic unlocks.
• Settings menus and localization.
• Real art, music, and sound effects.
• Acts 2 to 4 and the reveal, elite enemies, bound allies from bosses (raised dead arrive early, in M12b), optional quests, and map variety.
Performance target: 150 active enemies and 100 projectiles on screen at 60 FPS on a mid-range laptop. This is a ceiling, not a goal. Fights are tuned to stay readable, so most moments should have far fewer enemies.
Design pillars
Seven pillars make the game read as a power-fantasy manhwa instead of a plain survivor game. Every feature should serve at least one of them.
1.  Weak to absurd. Each run starts with the protagonist barely surviving and ends with the screen full of his skills. The climb between those two moments is the game, and permanent progression raises the floor of each new run.
2.  The System is always talking. The status window, stat points, skill ranks, and warnings all use one consistent game-interface voice. Feedback arrives as System messages instead of being buried in menus. The story later reveals that this interface is the protagonist's implant feed.
3.  Gates and ranks. Each run is a gate clear. Gates carry ranks from E to S, and the gap between a gate's rank and the protagonist's rank is both the danger and the bragging rights.
4.  Growth no one else has. Other fighters hit a hard cap at their rank. The protagonist's uncapped growth looks like a chosen hero's gift, and is revealed to be what the implants were built to do.
5.  Spectacle on a schedule. Skills evolve at set levels into bigger forms, with large damage numbers and screen-filling effects at the payoff moments.
6.  A story worth the next run. Every gate is followed by a short scene that reveals something or raises the stakes, and chapters end on a cliffhanger.
7.  Readable, not overwhelming. The game is a bullet-heaven in feel, but it does not win by flooding the screen. Difficulty comes from fewer, tougher enemies with distinct behaviors and telegraphed attacks. Defaults to tune: most waves put 10 to 40 enemies on screen, there is a hard cap of 150, and elites and gate bosses carry the spectacle.
Genre elements and the systems that carry them
Manhwa element
Game system
In the first playable
Summoned chosen hero
The prologue and the kingdom framing
Yes
Status window
status_window UI showing stats, skills, and rank
Yes
Stat points
Five permanent stats, spent between runs
Yes
Level-up pop-ups
The upgrade menu's [Level Up] title
Yes
Ranked dungeons
Gates (GateData) with E to S ranks
One bandit-camp gate
Gate boss
The final enemy of a gate
Yes
Skills with ranks
Weapons with a skill_rank, later with evolutions
Rank shown; evolutions later
Uncapped growth
No cap on protagonist stats; story fighters are capped by rank
Stats only
The fantasy filter
Fantasy and real names and looks in data, swapped by truth_revealed
Data fields only
The unwinnable battle
A scripted-loss gate that ends in capture
Later
Rival hunters and guilds
Characters in dialogue scenes
Dialogue only
Quests with rewards
Optional per-run objectives
Later
Bound allies from defeated bosses
An ally manager, array-based like enemies
Later
Stat effects (defaults to tune)
Stat
Effect
Might
Skill damage
Agility
Shorter cooldowns
Vitality
Max HP and regeneration
Intellect
XP gain and skill area
Perception
Pickup radius and critical chance
Every stat starts at 0 and takes at most 10 points (StatCalc.MAX_POINTS_PER_STAT), so it tops out at 10. Each point gives (defaults to tune):
• Might: +5% skill damage.
• Agility: −2% cooldown, applied multiplicatively (0.98 ^ points).
• Vitality: +10 max HP and +0.1 HP per second regeneration.
• Intellect: +3% XP gain and +2% skill area.
• Perception: +4% pickup radius and +1% critical chance (critical hits do 2× damage).
The formulas live in scripts/systems/stat_calc.gd as named constants.
Protagonist rank. The rank in the save starts at E and rises to a gate's rank the first time a gate of that rank is cleared. In the first playable it is display-only.
Story and campaign loop
The first playable covers the prologue and Chapter 1. The full story is four acts: a summoned-hero fantasy in Acts 1 and 2, an unwinnable invasion that breaks the fantasy in Act 3, and a war the protagonist finally fights with open eyes in Act 4. All names below are placeholders to be replaced with your own.
Premise. A kingdom in crisis summons a hero from another world. He is celebrated as the chosen one, trained against local bandits, then sent to crush a rebellion and hunt monsters. When orcs invade, he meets a battle he cannot win. In the cutscene that follows, the truth comes out: he never left his world. He was a South Korean soldier, critically wounded and captured when North Korea invaded. His captors, with Chinese backing, rebuilt him as a cyborg weapon and a propaganda figure and fed his senses a fantasy. Except for the early training against real thieves, he has been fighting South Korean forces the whole time, until US forces captured him. In Act 4 he fights alongside US and South Korean forces to end the invasion.
Act
What the player sees
What is real
Gates
1. The Chosen Hero
A kingdom summons him and trains him against bandits
Real thieves, used as training and propaganda footage
Bandit camps, ranks E to D
2. The Kingdom's Sword
He puts down a rebellion and hunts monsters
South Korean resistance and armored units seen through the fantasy filter
Rebel strongholds and monster hunts, ranks D to C
3. The Orc Invasion
Orcs invade and he faces a foe he cannot beat
A US and allied counterattack that captures him
Escalating gates, ending in a scripted-loss gate and the reveal cutscene
4. Eyes Open
The fantasy is gone
He fights beside US and South Korean forces to end the invasion
Allied missions shown with real names, ending in the final gates against North Korean forces
The reveal and the perception filter
• Fantasy skin, real data. Every enemy, skill, gate, and place has two names and two looks. The fantasy version shows before the reveal and the real version after. The story flag truth_revealed chooses which.
• The System is the implant feed. Its voice and status window turn out to be the implant's interface. After the reveal, System messages drop the game-like tone, and the status window shows implant integrity in place of rank titles.
• Foreshadowing. Before the reveal the filter glitches: brief flickers of real names and art at low HP and in late Act 2 gates, with no explanation.
• The unwinnable gate. The Act 3 climax is a scripted-loss gate. A few champion-class enemies (the orc warlords) cannot be killed, so the fight is about surviving while the situation collapses, not about numbers. When the timer ends or HP reaches 0, the run ends in capture and the reveal cutscene.
• Act 4 changes the hub. The kingdom's throne room becomes an allied field base, with allied soldiers as characters.
• Tone. The protagonist has unknowingly fought South Korean forces, so the reveal and Act 4 treat that with weight and give him a reason to set it right, not a shock to move past.
Chapter format. Each chapter is a dialogue scene before a gate, the gate run itself, and a dialogue scene after the first clear. Dialogue is a portrait and a text box driven by JSON files, so the text can be edited without touching code.
A failed run skips the outro scene and goes straight from the results back to the hub, with its consolation stat point.
Scene flow. hub.tscn is the main scene and doubles as the title screen (New Game / Continue). Story scenes never get a screen of their own: the dialogue box (dialogue.tscn) is a centered overlay inside the hub, so the hub stays loaded and, from M11, the player keeps their place in it. The only scene changes are hub → main.tscn → hub, and meta_state.gd performs both.
• New Game: if a save exists, a centered confirm asks before overwriting it (Cancel or the pause action backs out). The save is reset, then the start_scene (the prologue) plays over the hub.
• Continue: closes the title. If the start_scene was never finished (the game was quit during it), it plays again.
• Entering a gate: its intro scene plays over the hub if it has one and it has not been seen, then main.tscn loads. The run ends on the results panel; Restart replays the gate in main.tscn, Return to Hub loads the hub.
• Back in the hub: the outro of every cleared gate whose outro has not been seen plays, one after another. The rule reads the save, not anything remembered from the run, so an outro postponed by Restart, or by quitting the game, plays on the next hub visit. A failed run never clears its gate, so it goes straight to the hub.
• A scripted loss plays its loss_chapter the same way on return to the hub (built with the scripted-loss gate in Act 3).
The title screen shows once per session, on the first hub visit.
Dialogue controls: ui_accept (Enter, Space, gamepad A) or the Next button shows the next line; the pause action (Esc, gamepad Start) or the Skip button skips the rest of the scene. A scene counts as seen, and sets its flags, when it finishes or is skipped. Lines show in full at once (no typewriter effect yet).
Tech baseline and folder layout
Use one pinned Godot 4.x stable release, GDScript with static typing, and only six hand-made scenes. The editor on Windows and the headless binary in the container must be the same version, or scene and import files churn. Record the version in the README and the Dockerfile. The pinned version is Godot 4.7.2-stable.
The Godot project (project.godot) sits at the repository root, so res:// is the repo root. In the dev container that is /workspaces/bullet-heaven. Commit the .uid files Godot generates; ignore .godot/.
project.godot sets the untyped-declaration warning to error, so the typing rule is enforced by the engine.
Autoloads: MetaState (scripts/core/meta_state.gd) only. It owns permanent progress, the save file, display-name lookup, and scene changes. ContentDB is a static class filled once at startup, not an autoload. Everything inside a run hangs off game.gd in main.tscn.
Viewport: 1280×720 with canvas_items stretch. The arena is unbounded: its ground is the gate's map repeated without end (see "Gate maps"), or without one a background grid drawn in code so movement reads.
Scenes (the only .tscn files)
Scene
Purpose
main.tscn
Gate run root: camera, managers, HUD, upgrade menu, System messages, pause menu (Resume, Leave Gate; arrives in M9, polished in M14), results panel. Pause menu, results panel and message panel are plain nodes in this scene with their own scripts, not separate scenes.
player.tscn
Player node (a Node2D with a radius; no physics body, since collision is distance checks), weapon holder, health bar under the character
hud.tscn
XP bar, timer, level label
upgrade_menu.tscn
Three-card upgrade choice, shown while the tree is paused
hub.tscn
Between runs, and the title screen: a walkable area (see "The hub", from M11) with characters to talk to, gates to walk up to, and the status window as a centered pop-up. Title panel, gate panel, status pop-up and hub menu are plain nodes with their own scripts, not separate scenes.
dialogue.tscn
A centered dialogue box (portrait, speaker name, text, Next and Skip) that the hub instances and that plays story scenes from JSON over the hub
Folder layout
res://  (the repository root)
  project.godot, README.md, CLAUDE.md, .gitignore
  docs/             design.md
  data/
    weapons/        one .tres per weapon (skills in the story)
    enemies/        one .tres per enemy type
    upgrades/       one .tres per upgrade
    gates/          one .tres per gate (rank, waves, boss, rewards); shown in the hub
    maps/           one ArenaMap .tres per gate ground and the BlobTiles sheets they use (bandit_camp.tres, bandit_camp_tiles.tres, bandit_camp_moss_tiles.tres)
    hub/            hub_layout.tres (M11: bounds, gate and character placement; tile map, props, floors and walls), hub1_tiles.tres, brazier.tres, gate_portal.tres
    ui/             theme.tres (the project theme, from assets/UI 2x.png)
    story/          characters.json, chapter_01.json, chapter_02.json, ...,
                    story_config.json (start_scene), system_messages.json (message templates)
  scripts/
    resources/      weapon_data.gd, enemy_data.gd, upgrade_data.gd,
                    wave_data.gd, gate_data.gd, hub_layout.gd, hub_npc.gd (M11), hub_tiles.gd, hub_prop.gd,
                    arena_map.gd, map_layer.gd, map_cluster.gd, map_scatter.gd, blob_tiles.gd
    systems/        enemy_manager.gd, projectile_manager.gd, spawner.gd,
                    xp_manager.gd, upgrade_manager.gd, weapon_system.gd, weapon_fx.gd (M12),
                    story_manager.gd, system_messages.gd,
                    spatial_hash.gd, content_db.gd (id lookup at startup), arena_grid.gd, arena_map_baker.gd, arena_scatter.gd,
                    stat_calc.gd (effective-stat formulas), enemy_behaviors.gd, ally_manager.gd (M12b),
                    gate_rewards.gd (what a clear, death or leave awards)
    entities/       player.gd, health_bar.gd
    core/           game.gd, run_state.gd, meta_state.gd, save_system.gd
    ui/             hud.gd, upgrade_menu.gd, status_window.gd, hub.gd, dialogue.gd,
                    pause_menu.gd, results_panel.gd, message_panel.gd, title_panel.gd,
                    hub_world.gd, hub_map.gd, gate_panel.gd, status_panel.gd, hub_menu.gd (M11)
  scenes/           the six scenes above
  tests/            smoke_test.gd, story_test.gd, hub_test.gd (M11), weapon_kinds_test.gd (M12), necro_test.gd (M12b), behavior_test.gd and gate_run_test.gd (M13), arena_map_test.gd, strike_weapons_test.gd, dash_test.gd,
                    validate_data.gd, bench.gd,
                    test_utils.gd, run_all.sh
    data/           test_gate.tres, test_gate_locked.tres, test_boss.tres, test_enemy.tres, ...
                    (test-only content, never shown in the hub)
      story/        chapter_test.json (test-only story scenes)
                    test_hub_layout.tres (in data/: places the test gates and a test character)

user://save.json    the save file, written outside the project folder
Enemies, projectiles, and XP gems have no scenes. They are rows in manager arrays (next section).
Core architecture
Enemies, projectiles, and XP gems are rows in manager-owned arrays, never nodes, and each manager draws its whole population in one batched call: a single Node2D per manager whose _draw() draws every row (Godot batches these canvas commands). Switch a manager to MultiMesh only if profiling shows the need. That keeps 150 enemies cheap with room to spare, and it is less code than managing a hundred scene instances.
Read top to bottom: game.gd calls each system in a fixed order, the systems act on the managers and the player, and the managers read their definitions from the data files.
Outside the run. meta_state.gd, save_system.gd, story_manager.gd, and system_messages.gd sit beside this diagram and are not part of the per-frame loop. meta_state.gd holds permanent stats, unlocked skills, and story flags, and is the only code that talks to save_system.gd. story_manager.gd plays dialogue scenes from JSON. system_messages.gd only queues pop-ups, which game.gd and the hub post to it.
Data format
All content is defined as Godot Resource files, so adding a weapon, enemy, or upgrade means adding one .tres file and touching no code. Four resource classes define a run, and gates, story chapters, and saves add the formats below. The numbers in the examples are starting values to tune, not requirements.
# scripts/resources/weapon_data.gd
class_name WeaponData extends Resource
enum Kind { PROJECTILE, ORBIT, PULSE, RAISE, CHAIN, STRIKE }
@export var id: StringName
@export var fantasy_name: String       # the skill's name before the reveal
@export var real_name: String          # the implant function it really is
@export var skill_rank: StringName = &"E"   # E to S, shown in the status window
@export var kind: Kind = Kind.PROJECTILE
@export var damage: float = 5.0
@export var cooldown: float = 1.0      # seconds between shots
@export var count: int = 1             # projectiles per shot or orbiting bodies
@export var speed: float = 300.0       # PROJECTILE: px/s. ORBIT: degrees/s.
@export var lifetime: float = 1.5      # PROJECTILE: seconds alive. PULSE: seconds the effect shows.
@export var radius: float = 6.0        # size of one projectile or orbiting body
@export var area: float = 0.0          # ORBIT: orbit distance. PULSE, STRIKE: blast radius. Scaled by Intellect.
@export var reach: float = 0.0         # CHAIN: reach to the first enemy and each jump. STRIKE: how far a target may be.
@export var pierce: int = 0            # extra enemies a shot passes through
@export var color: Color = Color.WHITE
@export var starts_unlocked: bool = false   # unlocked in every save without a gate (M12b)
@export var look: SpriteLook                # drawn in place of the circles, or null
PROJECTILE weapons aim at the nearest enemy; with no enemy in range they fire in the player's facing direction. ORBIT weapons (from M12) keep count bodies circling the player at area px, turning speed degrees/s; a body damages an enemy it overlaps, and the same weapon hits that enemy again only after cooldown. PULSE weapons (from M12) go off every cooldown, damaging every enemy whose body reaches within area px, and the blast shows for lifetime. Orbit angles, re-hit timers and pulse timers live in RunState; orbit and pulse damage lands in the Collide step, and weapon_fx.gd draws both in one _draw().
A SpriteLook (scripts/resources/sprite_look.gd: sprite_frames, animation, scale times SpriteLoop.ART_SCALE, heading_deg the way the art points, turns) replaces a circle with art. A shot's look points along its flight and its animation starts when it is fired; a looping animation repeats, one that does not loop plays once and holds its last frame. magic_bolt fires a wind slash (data/weapons/sprites/wind_slash.tres over assets/Attack/Wind Slash.png: frames 0 to 6 of assets/Attack/frame_*.png with the dust removed, played once over the shot's flight). orbit_blades' bodies are scimitars (scimitar.tres over assets/A_beautiful_detailed_scimitar.png, tip up-right so heading_deg −45), each pointed along its path. arcane_pulse is a wind blast: a cloud of six tornadoes (wind_tornado.tres over assets/Attack/Wind Attack.png, the 9 frames of Wind Attack.gif side by side; turns false) thrown out from the player, sized from the blast radius rather than the look's scale so the cloud grows from 30% of it to exactly fill it (and keeps matching as area upgrades and Intellect grow it), easing out and swirling as it goes and fading at the end, over a fainter fill and ring; its lifetime (1 s) only sets how long that shows. RAISE weapons (from M12b) raise the dead as allies: see "Raised allies" below.
CHAIN weapons, every cooldown, send a bolt to the nearest living enemy within reach of the player, then on to the nearest living enemy within reach of the last one struck that it has not struck, until count are struck; it shows for lifetime. STRIKE weapons, every cooldown, drop count strikes on different living enemies picked at random (RunState.strike_rng, fixed seed) within reach; each lands lifetime later on the spot its enemy stood, hitting every enemy whose body reaches within area of it. With no enemy in reach both wait, ready, like RAISE. Chain and strike damage lands in the Collide step; strikes are rows in RunState (position, age, weapon slot) and weapon_fx.gd draws bolts and strikes with orbits and pulses. chain_lightning's look (data/weapons/sprites/electric_bolt.tres over assets/Electric Bolt.png, 7 frames of 256 px looping) is stretched along each leg of the bolt, each leg a little ahead in the loop. heavens_hammer's look (hammer.tres over assets/Hammer.png, 4 frames of 128 px: appear, swing, impact, aftermath) is sized from the blast (its frame 1.1 times the blast's diameter) with the crater on the spot; a SpriteLook's impact_frame (2) marks the frame where a strike lands, the frames before it are fitted to the weapon's lifetime and the rest play at their own pace after, fading at the end. Both start unlocked (starts_unlocked) until a gate rewards them, with unlock, damage, count and reach or area and cooldown cards.
Raised allies (M12b). Every enemy that dies, except the gate boss, leaves a corpse for 4 seconds (ally_manager.gd, at most 64). A RAISE weapon, every cooldown, raises the newest corpse within area px of the player while fewer than count allies are alive; with nothing to raise it waits, ready, without banking casts. An ally keeps its enemy type's HP, speed and size. A type with raised_frames walks that loop once raised (the thug, cutthroat and archer as the bandit zombie, the brute as the brute zombie), drawn like an enemy's walk: half size, facing its goal, each ally at its own point in the loop, sorted top to bottom. If those raised_frames also have the type's rise_animation (default "rise": the bandit zombie's is assets/Maps/BanditRise.png's 7 frames played backwards, so it ends on its walk's first frame, which is the sheet's first cell; the brute zombie's is assets/Maps/BruteRise.png's cells 2 to 9 in order, its first cell, the walk's first frame, left out; both at 10 fps), the ally first plays it once where the corpse lay: it turns to face its goal and can be hurt, but does not move or hit until the rise ends (it counts against its lifetime), then walks from the loop's first frame. Any other type is a circle tinted toward the skill's color with a ring in that color. It hits for the skill's damage at the time it rose, and fades after lifetime seconds. It walks to the nearest enemy and stops in contact, or back to the player when no enemy is alive. In contact, an ally hits the nearest enemy every 0.5 s and takes the touching enemies' contact damage with 0.5 s of invulnerability, like the player. Enemies go for whichever is nearer, the player or an ally. An ally's kill counts and drops XP; a dead ally drops nothing. Allies and corpses are rows in ally_manager.gd, drawn in one _draw() under the enemies. Hostile shots (M13) hit allies too.
# scripts/resources/enemy_data.gd
class_name EnemyData extends Resource
enum Behavior { CHASE, CHARGER, RANGED, TANK }
@export var id: StringName
@export var behavior: Behavior = Behavior.CHASE
@export var attack_range: float = 0.0      # CHARGER: dash trigger distance. RANGED: preferred distance.
@export var attack_cooldown: float = 2.0   # seconds between dashes or shots
@export var telegraph_time: float = 0.6    # wind-up shown before a dash or shot
@export var attack_speed: float = 300.0    # CHARGER: dash speed. RANGED: projectile speed.
@export var attack_damage: float = 5.0     # RANGED: projectile damage
@export var fantasy_name: String       # shown before the reveal, e.g. "Bandit Cutthroat"
@export var real_name: String          # shown after the reveal
@export var max_hp: float = 10.0
@export var speed: float = 60.0
@export var contact_damage: float = 5.0
@export var radius: float = 10.0
@export var xp_value: int = 1
@export var color: Color = Color.RED          # fantasy look
@export var real_color: Color = Color.GRAY    # real look, used after the reveal
@export var unkillable: bool = false   # true for scripted-loss champions
@export var unseen_from_behind: bool = false  # drawn only on the side the hero faces (the cutthroat)
@export var fade_time: float = 1.0     # unseen_from_behind: seconds to fade fully out or in
@export var sprite_frames: SpriteFrames  # walk loop (data/enemies/sprites/*.tres); null draws a circle
@export var attack_animation: StringName = &"attack"  # in sprite_frames: shown during a wind-up and attack
@export var animation: StringName = &"walk"
@export var raised_frames: SpriteFrames  # its look once raised as an ally (*_zombie_walk.tres), or null
@export var raised_animation: StringName = &"walk"
@export var rise_animation: StringName = &"rise"  # played once in raised_frames as the ally rises, if it has it
@export var shot_look: SpriteLook  # a RANGED type's shot (data/enemies/sprites/arrow.tres), or null for a ringed circle
CHASE walks straight at the player. CHARGER walks until within attack_range, stops and flashes for telegraph_time, then dashes 1.5 × attack_range at attack_speed along the line it aimed when the wind-up began. A CHARGER with a burst_count fires that many hostile shots in an even ring as its dash ends, the first along the dash, each at burst_speed for attack_damage and drawn as its shot_look: the bandit chief looses 8 arrows at 240 px/s for 8 damage. RANGED walks in to attack_range, backs off inside 70% of it, and when within 125% of it stops, flashes for telegraph_time and fires one shot along the line aimed when the wind-up began. Every attack then waits attack_cooldown. TANK is a slow, high-HP chaser that is not pushed by separation: a non-tank it overlaps takes the whole push. Behaviors live in enemy_behaviors.gd; a new behavior is new code, like a new weapon kind. Enemy shots go through projectile_manager.gd with a hostile flag, are drawn with a ring (or as the type's shot_look, a SpriteLook pointed along the flight: the archer's and the chief's arrow, data/enemies/sprites/arrow.tres, the right-pointing cell of assets/Arrow.png), and collide only with the player and the player's allies (never enemies). An enemy type with sprite_frames is drawn as that walk loop at half the art's size (SpriteLoop.ART_SCALE, shared with the hero and hub characters), centered on the enemy, mirrored to face its goal (kept while the goal is nearly straight above or below) and offset in time per enemy so crowds do not march in step; enemies are drawn top to bottom, and a wind-up brightens the sprite instead of turning it white. If its sprite_frames also has the type's attack_animation (the brute's and chief's charge pose), that loop replaces the walk through the wind-up and the attack after it. A type without one is a circle of radius in color. A type that is unseen_from_behind (the cutthroat) fades out over its fade_time (1 s) while it is on the side the hero looks away from: right of the hero while the hero faces left, left of it while the hero faces right (the hero's left/right look, which pure up/down movement keeps). Once it is ahead of the hero again it fades back in at the same rate, from wherever the fade had reached; one spawned behind the hero starts unseen. It still moves, hits, can be targeted and shows damage numbers; only its body fades. game.gd hands the hero's x and facing to the enemy manager before its step, which keeps a visibility per row (0 to 1) that _draw() uses as the body's opacity.
# scripts/resources/upgrade_data.gd
class_name UpgradeData extends Resource
enum Op { ADD, MULTIPLY }
@export var id: StringName
@export var display_name: String
@export var description: String
@export var target: StringName         # a weapon id, or &"player"
@export var stat: StringName           # e.g. &"damage", &"cooldown", &"move_speed"
@export var op: Op = Op.ADD
@export var amount: float = 1.0
@export var max_stacks: int = 5
@export var weight: float = 1.0        # relative chance of being offered
@export var grants_weapon: StringName  # if set, picking this card adds that weapon to the run; stat/op/amount are ignored
Player stats an upgrade may target with &"player": move_speed, max_hp, regen, pickup_radius, crit_chance, xp_gain.
Each run starts with magic_bolt only. Every other unlocked skill appears as a grants_weapon card (max_stacks 1); a skill that is not unlocked never does (unlocked skills are copied into RunState at run start). Upgrades that target a weapon the run does not own are never offered. The bandit camp's first clear unlocks orbit_blades; arcane_pulse waits for a later gate, and until then starts unlocked (starts_unlocked) for testing.
# scripts/resources/wave_data.gd  (the entries of a gate's waves list)
class_name WaveData extends Resource
@export var start_time: float          # seconds into the run
@export var end_time: float
@export var enemy_id: StringName
@export var spawns_per_second: float = 1.0
@export var max_alive: int = 40       # cap for this enemy type
@export var end_spawns_per_second: float = 0.0  # rate reached at end_time; 0 = no ramp
@export var end_max_alive: int = 0              # cap reached at end_time; 0 = no ramp
A wave with end values ramps: its spawn rate and cap move linearly from their start values at start_time to the end values at end_time, so pressure builds gradually instead of in steps.
Gates (data/gates/*.tres)
# scripts/resources/gate_data.gd
class_name GateData extends Resource
@export var id: StringName
@export var fantasy_name: String        # e.g. "E-Rank Gate: The Hollow Cellar"
@export var real_name: String           # shown after the reveal
@export var rank: StringName = &"E"     # E, D, C, B, A, S
@export var duration: float = 600.0     # seconds before the boss spawns; waves keep their own times
@export var waves: Array[WaveData] = []
@export var boss_id: StringName         # an EnemyData id
@export var scripted_loss: bool = false # the run always ends in defeat
@export var loss_chapter: StringName    # scene played after a scripted loss
@export var reward_stat_points: int = 3
@export var reward_skill_id: StringName # weapon unlocked on first clear, or empty
@export var intro_chapter: StringName   # story scene before the run, or empty
@export var outro_chapter: StringName   # story scene after the first clear, or empty
@export var requires: StringName        # gate that must be cleared first, or empty
@export var map: ArenaMap               # the ground (data/maps/), or null for the grid
Gate maps. A gate's run is played on endless ground, as in a survivor-like: an ArenaMap (scripts/resources/arena_map.gd) is a patch of columns × rows tiles, with pictures scattered over it, that repeats in every direction, so the arena stays unbounded and the ground carries no walls or obstacles (the pictures are walked over). Its layers (MapLayer: a BlobTiles sheet, terrain_fill, smoothing_passes) stack bottom first: the first lies over the bare base, and each later one only on cells whose own tile and all eight neighbours hold the layer before it, since its sheet's base is that terrain, so its edges always meet it. Each layer is generated from layout_seed: each open cell starts as terrain with chance terrain_fill, then smoothing_passes rounds of a majority rule (more than 4 of the 8 neighbours terrain makes terrain, fewer makes base, exactly 4 keeps it; closed cells stay base) grow the cells into patches. Every neighbour count wraps at the edges, which is what makes the copies meet without seams. A BlobTiles sheet (scripts/resources/blob_tiles.gd) is one terrain over a base, a tile for each of the 47 ways a cell's eight neighbours can hold the terrain (a corner counts only with both sides beside it), each slot labeled with its neighbour mask in slot_masks (-1 the plain base, -2 unused). A cell shows its top layer's slot for its mask in that layer, a random one where there are several; a mask the sheet lacks is put together from quarters of tiles whose quarter matches; a cell with no layer shows the first sheet's base. arena_map_baker.gd bakes the patch once per gate into one picture at the sheets' pixel size, and arena_grid.gd draws it repeated over the camera's view in one call, enlarged by tile_scale without smoothing; the run's camera keeps to whole pixels so it stays crisp. Clusters (MapCluster: count per patch, a spacing between cluster centers, a radius, and pieces, each a MapScatter: textures as variants, count_min to count_max per cluster, a whole scale in world pixels per picture pixel, the grounds it may cover, 0 the base and n the nth layer, and a spacing) are placed by arena_scatter.gd from the seed, in order. A cluster's center is a random spot at least its spacing from every other center where its first piece's first picture fits; the rest of its pictures go at random spots within radius of it. Every picture stands where every tile under it is one of its piece's grounds and its center is at least its spacing from every picture already placed (all distances wrapped); a center or picture gives up after 40 tries. arena_grid.gd draws every copy that reaches into the view, top to bottom, over the ground and under everything else. The bandit camp (data/maps/bandit_camp.tres) is mossy grass patches over trampled dirt (assets/Maps/BanditCamp1.png), with dark undergrowth inside the grass (BanditCamp2.png, whose base is the same grass): 64 px tiles in Godot's 12 × 4 "3×3 minimal" blob layout, 32 × 32 tiles at 2x, so the map repeats every 4096 px. Both sheets draw masks 119 and 221 (opposite inner corners) as plain terrain, so those are built from quarters. Over it stand up to 7 camps, centers 1150 px apart so wide open ground lies between them: each is 1 or 2 campfires on the dirt (Campfire1 to 3, 48 px at 2x, 180 px apart), the first at its center, and 4 to 6 tents on dirt or grass (Tent1 to 3 at 3x, 130 px apart) within 320 px. Data validation checks every gate's map (ArenaMap.problems()).
Permanent progress (saved to user://save.json)
{
  "version": 2,
  "rank": "E",
  "stat_points_unspent": 0,
  "stats": { "might": 0, "agility": 0, "vitality": 0, "intellect": 0, "perception": 0 },
  "unlocked_skills": ["magic_bolt"],
  "cleared_gates": [],
  "seen_scenes": [],
  "flags": {}
}
On load, any key missing from the file is filled from these defaults. Also on load and on New Game, every weapon marked starts_unlocked and every cleared gate's reward_skill_id is added to unlocked_skills, so rewards follow the save: a gate cleared before it had a skill reward still unlocks it. version drives migrations: version 1 saves counted stats from 5, so loading one subtracts 5 from each stat.
Story (data/story/chapter_01.json and characters.json)
{
  "id": "ch01_awakening",
  "scenes": [
    {
      "id": "prologue",
      "lines": [
        { "speaker": "narrator", "text": "[Placeholder] A pale blue window hangs in the air." },
        { "speaker": "protagonist", "text": "[Placeholder] What is this?" }
      ],
      "sets_flags": ["saw_status_window"]
    }
  ]
}
Flags are set per scene, when that scene finishes (or is skipped), and the scene id is added to seen_scenes. Scene ids are unique across all chapter files, and the gate fields intro_chapter, outro_chapter and loss_chapter hold scene ids. Chapter files are every data/story/chapter_*.json; story_manager.gd (a static class like ContentDB, not an autoload) loads them, characters.json and story_config.json once.
characters.json is { "characters": [ { "id": "narrator", "display_name": "[Placeholder] Narrator", "color": "#8a8f99" }, ... ] }: an id, a display_name, and a placeholder portrait color. The dialogue box draws the portrait as a box in that color, with the display name above the text.
data/story/story_config.json holds { "start_scene": "prologue" }, so no scene id is hard-coded.
The hub (from M11)
The hub is a walkable area like a gate run: the same player scene, move speed, camera follow and background grid, but no enemies, no health bar and no timer. The player cannot leave its bounds and cannot walk through gates or characters. A layout may have a tiled map: rows of tiles (# wall, . floor, anything else empty) over a HubTiles sheet, plus props (pictures such as a throne, windows or bookshelves, some with a solid part), all at tile_scale. hub_map.gd bakes it once into one picture drawn under everything: floors and walls repeat their block of the sheet, walls get an outline where they meet anything but wall and cast a shadow on the floor below and to their right, then the still props are stamped on in order, and the result is enlarged without smoothing (the camera keeps to whole pixels so it stays crisp). A live prop is not baked: hub_world.gd draws it every frame over the map at the characters' scale (SpriteLoop.ART_SCALE). One with sprite_frames loops (a brazier, data/hub/brazier.tres), each a phase step apart so their fires do not flicker in step; a detailed one is a still picture at the characters' resolution (the stained glass windows; the bookshelves, dining table and desk at live_scale 1.5; the throne at 2). The grid's lines are then hidden. The first hub is the throne room (assets/Hub1 Tileset.png at 3x, 48 px tiles): a hall with four different stained glass windows, two either side of the throne at the top of its steps, a long, wide carpet from the dais with the bandit camp's gate on it and the king before his throne, lit braziers flanking the carpet by the throne and by the gate, a dining room to the west and the instructor's study (bookshelves and a desk) to the east. With a map the player's feet (foot_offset below the sprite's center) must stay on floor tiles, with floors inside one of those rects, and never enter a wall rect or a prop's solid part; a blocked move slides along the wall on the axis that is still free. A session starts at the center of the bounds; coming back from a run, the player stands just in front of (below) the gate they left, out of its reach.
• Gates stand in the hub as portals: the layout's gate_frames loop (a swirling portal, data/hub/gate_portal.tres from assets/Gate.png, 9 frames cut from assets/Gate.gif with the orb above it cropped out), drawn at SpriteLoop.ART_SCALE and faded while locked, or without them a circle colored by rank. Each is labeled in its rank's color with rank, display name and Cleared or Locked. Walking up to one shows an interact prompt; interact opens a centered gate panel (rank, name, rewards, Enter and Cancel). A locked gate posts a [Locked] System message instead.
• Characters stand in the hub with their names (an idle animation from the SpriteFrames in their HubNpc entry, data/hub/*_idle.tres, else a circle in their characters.json color), and a ! when they have a scene the player has not seen. Interact plays that character's newest available scene in the dialogue box. A character that offers_status (the instructor) also shows a Status Window button on the last line of that scene, beside Next; it ends the scene (counted as seen) and opens the status window. Next and Skip end the scene without it.
• The status window is a centered pop-up, opened and closed with the status action (Tab, gamepad Back), and also closed with the pause action or its Close button. Stat points are spent there. The status action is read before the GUI, so Tab does not move focus inside the pop-up.
• The pause action (Esc, gamepad Start) closes an open status window, gate panel or hub menu, skips a playing scene, and while walking opens the hub menu: a centered panel with Resume, Return to Title (the title panel again, over the hub) and Quit Game. Nothing pauses the tree in the hub; it only stops movement.
• Movement stops while the dialogue box, the status window, the gate panel, the hub menu or the title panel is open. System messages stay in the middle of the screen.
• New input actions: interact (E, gamepad A) and status (Tab, gamepad Back).
• In a gate run only, dash (Space, gamepad B): see "Dash" under Game loop and systems.
• hub.gd exposes step(delta), like game.gd, so tests move the player directly. hub_world.gd draws the floor, gates and characters in one _draw() and finds the nearest thing in interact range.
Layout is data, not code: data/hub/hub_layout.tres is a HubLayout resource.
# scripts/resources/hub_layout.gd
class_name HubLayout extends Resource
@export var bounds: Rect2                    # the walkable area; the player spawns at its center
@export var gate_ids: Array[StringName] = [] # campaign gates, in the same order as...
@export var gate_positions: PackedVector2Array = []  # ...where each one stands
@export var gate_frames: SpriteFrames           # the portal every gate loops, or null for circles
@export var gate_animation: StringName = &"idle"
@export var npcs: Array[HubNpc] = []
@export var tiles: HubTiles                  # the sheet, or null for a plain floor over the grid
@export var tile_rows: PackedStringArray = [] # one string per row, one character per tile
@export var tile_scale: int = 1              # world pixels per sheet pixel
@export var map_center: Vector2 = Vector2.ZERO
@export var props: Array[HubProp] = []       # stamped on in order
@export var floors: Array[Rect2] = []        # where the feet may stand (union); empty: all of bounds
@export var walls: Array[Rect2] = []         # where they may not; both kept Player.RADIUS from the feet
@export var foot_offset: float = 0.0         # from the player's position down to their feet
# scripts/resources/hub_tiles.gd
class_name HubTiles extends Resource
@export var texture: Texture2D               # the sheet (assets/Hub1 Tileset.png)
@export var tile_size: int = 16
@export var floor_block: Rect2i              # the part of the sheet floor tiles repeat...
@export var wall_block: Rect2i               # ...and wall tiles, whole tiles
@export var outline_color: Color             # a wall's 1 px edge toward anything but wall
@export var shadow_color: Color              # a wall's shadow on the floor below and to its right
@export var shadow_width: int = 3
# scripts/resources/hub_prop.gd
class_name HubProp extends Resource
@export var texture: Texture2D               # a still picture, baked at tile_scale, or...
@export var detailed: bool = false           # ...drawn live at SpriteLoop.ART_SCALE, or...
@export var sprite_frames: SpriteFrames      # ...a loop drawn live at SpriteLoop.ART_SCALE
@export var animation: StringName = &"idle"
@export var position: Vector2                # the picture's center, in world space
@export var flip_h: bool = false
@export var live_scale: float = 1.0          # a live prop's size, times SpriteLoop.ART_SCALE
@export var solid: Rect2i                    # in the picture's pixels; empty: walked over
@export var stretch_height: int = 0          # stretch a picture (the carpet) to this many pixels,
@export var stretch_top: int = 0             # keeping its top and bottom rows and repeating
@export var stretch_bottom: int = 0          # the band between them
@export var stretch_width: int = 0           # the same across, keeping its left and right
@export var stretch_left: int = 0            # columns (the carpet's borders)
@export var stretch_right: int = 0
# scripts/resources/hub_npc.gd
class_name HubNpc extends Resource
@export var character_id: StringName         # an id in characters.json
@export var position: Vector2
@export var scenes: Array[StringName] = []   # scene ids, oldest first
@export var scene_flags: Array[StringName] = []  # per scene: the flag it needs, or empty
@export var offers_status: bool = false          # offers the status window at the end of its scene
Talking plays the last scene in scenes whose flag is set (or empty). Placement lives in the layout rather than in GateData, so the Act 4 field base can be a second layout chosen by a flag.
data/story/system_messages.json maps message ids to template strings, e.g. { "boss_spawn": "[Warning] Gate boss detected", "gate_cleared": "[Gate Cleared] Stat points +{points}" }. Every pop-up closes on the dismiss action.
Rules for data
• Weapons, enemies, upgrades, and gates are looked up by id once at startup into dictionaries, never by path at runtime.
• Upgrades change a stat by name. The weapon system reads effective stats as base value plus permanent stat bonuses plus applied upgrades, so there is no per-weapon upgrade code.
• Every weapon, enemy, and gate has a fantasy_name and a real_name. The UI asks meta_state.gd for the display name, and the truth_revealed flag decides which one it gets. Nothing else reads these fields.
• A scripted_loss gate always ends in defeat, at death or when its timer runs out, and then plays its loss_chapter. It still awards its stat points.
• Permanent stats are copied into RunState at run start. A run never writes back to them.
• Only meta_state.gd reads or writes the save file, through save_system.gd, and it saves after every gate result and stat change.
• Story text lives only in data/story/*.json, never in scripts.
• A new weapon kind or a new enemy behavior (new behavior, not new numbers) are the only content changes that need new code.
Game loop and systems
Each frame runs the same fixed sequence, owned by game.gd, so systems never depend on node order in the scene tree. game.gd exposes step(delta: float, clock_scale: float = 1.0) and calls it from _physics_process (60 Hz). For playtesting, the project setting game/debug/clock_scale (default 1; set to 3 while testing) makes play advance the run clock and the wave schedule that many times faster, so a 10-minute gate reaches its boss in 3:20; movement, attacks, cooldowns and invulnerability keep real time. Tests call step() without it and always run at 1. Tests call step() directly with a fixed delta and scripted input, so runs are repeatable.
1.  Input: the player node reads movement and sets its velocity, or carries on a dash.
2.  Spawn: spawner.gd reads the wave schedule for the current run time and asks enemy_manager.gd to add enemies just outside the camera view.
3.  Move: enemy_manager.gd steps every enemy by its behavior, toward the player or a nearer ally, with light separation between enemies using the spatial hash so they do not stack on one point. ally_manager.gd steps allies and ages corpses. projectile_manager.gd steps every projectile along its velocity.
4.  Fire: weapon_system.gd ticks each owned weapon's cooldown and asks the projectile manager for new shots.
5.  Collide: orbit bodies and pulses, then projectiles against enemies, then allies against enemies, then enemies and hostile shots against the player (hostile shots also against allies), using distance checks on radii and a spatial hash grid (cell size about 64 px) so cost does not grow with the square of the entity count. Projectile damage is applied here, so a later shot in the same step skips an enemy already at 0 HP; dead enemies stay in the arrays, and are skipped by every query, until Resolve.
6.  Resolve: remove enemies at 0 HP and count the kills, leave their corpses, remove dead and expired allies, drop an XP gem at the enemy's position, and give the player 0.5 seconds of invulnerability after contact damage.
7.  Collect: xp_manager.gd pulls gems within the magnet radius toward the player and adds XP on pickup. At most 400 gems exist; past that, new XP is added to the nearest existing gem.
8.  Level-up: when XP reaches the threshold, pause the tree and open the upgrade menu. If several levels are gained at once, the menu opens once per pending level, one after another.
9.  Render: managers draw all entities with batched rendering (see Core architecture).
Dash. A fresh press of dash (holding it dashes once) sends the hero along their movement, or their facing when still, without steering. The Dash animation (assets/Dash.png, 9 frames of 256 px, in player.tscn; the art faces right like the walk) plays forward over 0.25 s as they lunge and backward over 0.2 s as they recover, and their speed follows the frame shown, from still at the first frame to 1100 px/s at the last, about 250 px in all. While dashing, contact damage and hostile shots do not touch them (shots fly on). Another dash waits 1.2 s from the last one's start. The numbers are named constants in player.gd; the hub does not dash.
UI theme. The project theme (gui/theme/custom = data/ui/theme.tres) skins every Control from assets/UI.png, pixel art at 4x, drawn at 2x from assets/UI 2x.png (a nearest-neighbour half-size copy; regenerate it if UI.png changes): the large panel for PanelContainer and Panel, the four bars for Button (plain normal, mint hover, shaded pressed, dimmed disabled, a teal outline for focus) and for the XP bar's frame (filled teal inside its border), the wide panel as the WidePanel variation (the dialogue box) and the teal bar as the SystemMessage variation (System messages).
Defaults to tune
• XP needed for the next in-run level is 5 + 4 × level. Runs start at Lv.1, so the first level-up costs 9 XP. In-run levels reset every run, while permanent stats do not.
• Stronger enemies drop gems worth more (thug 1, cutthroat and archer 3, brute 8, chief 50 XP), and a gem's look shows its worth: bigger and a different color at each tier (green from 1, cyan from 3, blue from 8, gold from 25; the tiers are constants in xp_manager.gd).
• A gem that comes within the pickup radius (base 80 px) is magnetized and flies to the player from then on, faster than the player moves, even if the player walks away.
• HUD layout: run timer (mm:ss) top center, XP bar along the bottom in the center third with the level label to its left. The health bar is not in the HUD: it is a thin bar drawn just under the player, as wide as the character, and it does not blink with the player's invulnerability.
• The upgrade menu offers 3 distinct upgrades, picked by weight from those not at max_stacks.
• A gate's waves run for its duration, then the boss spawns. The bandit-camp gate runs 600 s: thugs from the start, cutthroats (CHASE, unseen from behind) from 1:00, archers (RANGED) from 2:30 and brutes (a slow, heavy CHARGER with a short, long-telegraphed dash) from 4:00, each type in one wave that ramps up until 10:00, for about 44 enemies at the peak; the bandit chief (a CHARGER boss) arrives at 10:00. Waves keep spawning after the boss spawns, each until its own end_time (the bandit camp's thugs run to 660 s as the chief's escort), and the timer keeps counting. The run ends when the boss dies (a clear), the player dies (a fail), or the player leaves from the pause menu (a fail that awards nothing). A scripted_loss gate is different: its champions cannot be killed, and it always ends in defeat, at death or when the timer runs out, followed by its loss_chapter.
• Every run ends on a results panel with time, kills, and rewards. A first clear awards the gate's stat points, its skill unlock, and its outro scene. A repeat clear awards 1 stat point. A fail by death awards 1 stat point, so a bad run still moves the character forward. Leaving awards 0, so quitting cannot be used to farm points.
• Boss spawns, results and other status updates post short System messages to a queue in the middle of the screen (at most 4 on screen, the rest wait in order). They never pause play and never time out. Status updates (stat changes the player did not make, boss warnings, results, later quests) stay until the player dismisses the oldest with the dismiss_message action (F, gamepad Y), which also works while the tree is paused. Level-ups post no message: the upgrade menu's [Level Up] title already announces them. Spending a stat point posts no message either: the player made the change and sees it in the status window. Only stat changes that happen without the player's input post [Stat Up]. Only the upgrade menu and the pause menu pause the tree. The message panel, menus and results panel use PROCESS_MODE_ALWAYS so they keep working while paused.
• Damage numbers are another array of rows (position, value, age) drawn in one batch, like enemies.
• Before the reveal, the filter can glitch at low HP and in late Act 2 gates: a System message and a brief (about 0.15 s) swap to the real name and color, driven by data and not by per-gate code.
• All run state (health, XP, level, owned weapons, applied upgrades, timer, permanent stats) lives in one RunState object. A restart creates a fresh one, so nothing leaks between runs.
Conventions
These rules keep files small and edits cheap, which is what keeps token cost down.
• Naming: snake_case for files, functions, and variables; PascalCase for class_name; content ids are StringName literals like &"magic_bolt".
• Typing: every variable, parameter, and return type is annotated.
• File size: no script over about 400 lines. Split by responsibility before it grows past that.
• Edit, don't regenerate: change files with targeted edits. Rewrite a whole file only when its structure changes.
• No node per entity: enemies, projectiles, and gems are never Node instances.
• Signals only for UI and run events: health_changed, xp_changed, leveled_up, run_ended. Gameplay systems call each other through game.gd, not through signal chains.
• No magic numbers: gameplay values live in data resources or named constants at the top of the file.
• One run state: read and write run data only through RunState.
Story is data, and the System has one voice. Dialogue and System message text live in JSON, never in scripts. System messages use a fixed bracketed style, such as [Level Up] or [Gate Cleared], so they read as one interface across the game.
How to add content
To add
Do this
Code change
A weapon with a known kind
Add a .tres in data/weapons/ and an upgrade entry if wanted
None
An enemy type
Add a .tres in data/enemies/, then use its id in a gate's waves or as a boss
None
An upgrade
Add a .tres in data/upgrades/
None
A gate
Add a .tres in data/gates/ with its waves, boss id, rewards, and story scene ids; from M11, also place it in data/hub/hub_layout.tres
None
A story chapter
Add chapter_NN.json in data/story/ and reference its scene ids from a gate
None
A story character
Add an entry to data/story/characters.json
None
A character in the hub (M11)
Add a HubNpc to data/hub/hub_layout.tres with its character id, position and scene ids
None
A new weapon kind
Add a branch in weapon_system.gd and a value in WeaponData.Kind
Yes
A new enemy behavior
Add a function in enemy_behaviors.gd and a value in EnemyData.Behavior
Yes
Testing
The agent must run the smoke test and the data validation before it reports any task as finished, and it must report the result. Both run headless in the container, so no display is needed.
There is no test framework. Every test is a plain `extends SceneTree` script that calls quit(1) on the first failure and quit(0) on success. Shared helpers (assertions, stepping game.gd, scripted input) live in tests/test_utils.gd, and tests/run_all.sh runs import, every test script and the validation, and exits non-zero if any fails. Tests use test-only content from tests/data/ (a short test gate with a weak boss).
Smoke test (tests/smoke_test.gd)
• Loads main.tscn and steps the simulation for a fixed number of frames with scripted player input.
• Asserts there are no script errors, enemies exist after the first wave starts, the enemy count never exceeds the configured caps, and the player takes damage when touched.
• Injects XP and asserts the upgrade menu opens and an applied upgrade changes the stat it names.
• Exits with a non-zero code on any failure, so the agent cannot miss it.
Story test (tests/story_test.gd)
• Starts a new game from the title, plays and skips through the prologue, enters a short test gate through its intro, clears it, and asserts that the outro plays back in the hub and that the stat-point reward, the cleared gate, seen scenes and story flags are saved.
• New Game asks before overwriting a save; a failed run plays no outro; seen intros do not play again.
Data validation (tests/validate_data.gd; covers data/ and tests/data/)
• Every enemy_id in a gate's waves, and every gate boss_id, exists in data/enemies/.
• Every upgrade target is a known weapon id or player, and every stat exists on its target (for player, one of the listed player stats). Every grants_weapon is a known weapon id.
• Every scene id is unique across chapter files, and story_config.json's start_scene exists.
• No resource has a zero or negative cooldown, speed, or HP. Every ORBIT, PULSE, RAISE and STRIKE weapon has an area above 0, and every CHAIN and STRIKE weapon a reach above 0.
• Every gate's intro_chapter, outro_chapter, loss_chapter, and requires ids exist, and the requires chain has no cycle.
• Every chapter's speaker ids exist in characters.json, every scene has at least one line, and every character has a display_name and a valid color.
• From M11: every campaign gate is placed in the hub layout exactly once, every hub character and scene id exists, everything sits inside the bounds, and nothing overlaps.
• Every weapon, enemy, and gate has both a fantasy_name and a real_name.
• Every scripted_loss gate has a loss_chapter and at least one unkillable enemy.
• A default save written to disk and loaded again is identical.
Benchmark (tests/bench.gd, run last by run_all.sh): plays main.tscn with every weapon and an undying hero walking a square, topping it back up to 150 enemies (thugs, cutthroats, archers, brutes) and 100 player shots before every step, so kills, gems, corpses, allies, hostile shots and level-ups all happen. After a warm-up it times 600 steps and fails if the average step goes over 2.5 ms, the 99th-percentile step over 5 ms, or the average engine frame (step plus every _draw(), with the headless frame sleep turned off) over 4 ms. Headless runs build draw commands but rasterize nothing, so GPU cost is not measured. Budgets are for the dev machine and leave about 4× headroom inside a 60 FPS frame. A second pass at twice the load fails if the average step or frame grows more than 2.5× (linear growth measures 2.0–2.2×), which catches a system turning quadratic long before it breaks a budget: one extra loop over every enemy per enemy measured 2.8× while still inside every budget. Measured at M14: step 0.67 ms, frame 1.13 ms at the ceiling; 1.42 ms and 2.49 ms at twice the load.
Running it: use the pinned headless Godot binary with --headless --path . --script tests/smoke_test.gd. Check the exact flags against godot --help for the pinned version, and record the working command in the README. Verified in M0: in 4.7.2, autoloads are loaded under --script and are already in the tree inside _initialize(), so tests use MetaState directly. A script error stops a test before it calls quit(), so run_all.sh applies a per-command timeout and requires each test script to print its [PASS] line.
What tests cannot judge: headless runs measure simulation cost, not frame rate or feel. You playtest each slice in the Windows editor and report what is wrong.
Milestones
Build in seven vertical slices, in this order. Each slice is committed, playtested by you, and followed by a fresh agent session that starts from this document. The first four slices build the combat loop and the System layer. The fifth adds the story. After the seventh, the first playable is done, and the later acts build on it. Each slice is split into smaller milestones (M0 to M14); each milestone is playable, adds or extends a test, and gets its own commit.
0.  Setup. M0 Skeleton: project.godot at the repo root, input map, typed-warning setting, .gitignore, README with version and commands, tests/run_all.sh. Done when import and the smoke run are clean and run_all.sh exits 0.
1.  Walk. A player moves in an empty arena and the camera follows. Done when the smoke test boots the scene and scripted input moves the player.
    M1 Player moves: WASD/gamepad, camera follow, background grid.
2.  Shoot and die. One enemy type chases the player and one projectile weapon auto-fires. Done when a scripted run kills enemies and the player can take contact damage.
    M2 Enemies chase: EnemyData, ContentDB, EnemyManager arrays, simple spawner, batched draw, separation. Test: enemies appear, stay under the cap, and close in.
    M3 Contact damage and death: HP, 0.5 s invulnerability, health bar, game over, restart. Test: damage once per window, run_ended at 0 HP, restart gives a fresh RunState.
    M4 One auto-firing weapon: WeaponData (projectile), ProjectileManager, WeaponSystem, spatial hash. Test: a scripted run kills at least N enemies; pierce works.
3.  Progress. XP gems drop, levels trigger the 3-card upgrade menu, and RunState tracks it all. Done when injected XP opens the menu and the chosen upgrade changes a stat.
    M5 XP and levels: gems, magnet, XP bar, level label, timer. Test: kill → gem → XP; threshold 5 + 4 × level.
    M6 Upgrade menu: UpgradeData, weighted picks, pause, effective stats. Test: injected XP opens the menu, the pick changes the named stat, max_stacks holds.
4.  System and hub. The status window, permanent stat points, the save file, and System messages. Done when stat points spent in the hub survive a restart and change the next run's stats.
    M7 Save and hub: MetaState, SaveSystem, status window, stat spending, stats copied into RunState. Test: save round-trip; spent points change the next run.
    M8 System messages: corner queue fed from system_messages.json, dismissed by button. Test: posting never pauses; order and dismissal are right.
5.  Gate and story. The dialogue runner, GateData, the gate boss, the prologue and Chapter 1 scenes, and the walkable hub. Done when a new game plays the prologue, the player walks to the first bandit-camp gate and clears it, the outro scene shows, and the story validation passes.
    M9 Gates and boss: GateData/WaveData, gate select, boss spawn, clear/fail/leave, results panel, rewards. Test: the test gate clear saves points and the cleared gate; fail gives 1, leave gives 0.
    M10 Dialogue and story: dialogue.tscn as a centered overlay in the hub, story_manager.gd, characters.json, the title panel (New Game with overwrite confirm, Continue), prologue and Chapter 1 intro and outro (placeholder stubs), flags and seen scenes. Still the menu hub. Test (story_test.gd): new game → prologue → gate → outro, flags saved.
    M11 Walkable hub: HubLayout data, movement within bounds, gate portals with the gate panel, characters to talk to, the status window as a centered pop-up, interact and status actions. Test (hub_test.gd): walk, talk, enter a gate, locked gates, the status pop-up stops movement.
6.  Content. The remaining weapon kinds, 4 enemy types, and the gate's wave list. Done when data validation passes and a scripted 10-minute gate run completes without errors.
    M12 Orbit and pulse weapons, their upgrades, grants_weapon cards.
    M12b Necromancer skill (decided Dec 7, 2026; brings raised allies forward from "later"): the RAISE weapon kind, raise_dead and its cards, and ally_manager.gd (see "Raised allies"). raise_dead starts unlocked (starts_unlocked) until a later gate rewards it.
    M13 4 enemy behaviors, hostile projectiles, the full bandit-camp wave list and boss; scripted 600 s headless run.
7.  Scale and polish. Enemy counts up to the performance ceiling, hit flashes, screen shake, damage numbers, pause menu, results panel, restart. Done when bench.gd passes and you confirm 60 FPS with 150 enemies in your own playtest, and that fights still read clearly.
    M14 Benchmark, hit flash, screen shake, damage numbers, pause menu polish (the minimal menu with Resume and Leave Gate arrives in M9).
After the first playable. Act 2 adds rebellion and monster gates, with the filter glitches. Act 3 adds the orc invasion, the scripted-loss gate, and the reveal cutscene. Act 4 adds the allied field base, missions with real names, and the final gates. Build the perception filter (dual names and looks, and truth_revealed) before Act 3, because the reveal depends on it.