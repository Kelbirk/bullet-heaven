class_name Spawner
extends RefCounted
## Spawn step (docs/design.md, "Game loop", step 2): runs the wave schedule and places new
## enemies on a ring just outside the camera view. Enemies left beyond the ring (the player
## outran them) are moved back onto it, so the fight stays around the player.

## Extra distance past the view's half-diagonal where enemies appear.
const SPAWN_MARGIN: float = 48.0
## How far past the spawn ring an enemy may fall before it is moved back onto it.
const RECYCLE_MARGIN: float = 64.0

var waves: Array[WaveData] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Fractional spawns owed to each wave.
var _owed: PackedFloat32Array = []


func _init(schedule: Array[WaveData], seed_value: int) -> void:
	waves = schedule
	rng.seed = seed_value
	_owed.resize(waves.size())


## Distance from the view center at which enemies spawn.
static func spawn_radius(view_size: Vector2) -> float:
	return view_size.length() * 0.5 + SPAWN_MARGIN


func update(delta: float, run_time: float, center: Vector2, view_size: Vector2,
		enemies: EnemyManager) -> void:
	var radius: float = spawn_radius(view_size)
	_recycle(enemies, center, radius)
	for w: int in waves.size():
		var wave: WaveData = waves[w]
		if run_time < wave.start_time or run_time >= wave.end_time:
			continue
		var data: EnemyData = ContentDB.enemy(wave.enemy_id)
		if data == null:
			continue  # validate_data.gd reports unknown ids
		_owed[w] += wave.rate_at(run_time) * delta
		var cap: int = wave.cap_at(run_time)
		while _owed[w] >= 1.0:
			if enemies.count_of(data.id) >= cap:
				_owed[w] = 0.0  # no burst of owed spawns when a slot frees up
				break
			_owed[w] -= 1.0
			enemies.spawn(data, ring_point(center, radius))


## A random point on the circle of the given radius around center.
func ring_point(center: Vector2, radius: float) -> Vector2:
	return center + Vector2.RIGHT.rotated(rng.randf() * TAU) * radius


func _recycle(enemies: EnemyManager, center: Vector2, radius: float) -> void:
	var limit_sq: float = pow(radius + RECYCLE_MARGIN, 2.0)
	for i: int in enemies.count():
		if enemies.positions[i].distance_squared_to(center) > limit_sq:
			enemies.positions[i] = ring_point(center, radius)
