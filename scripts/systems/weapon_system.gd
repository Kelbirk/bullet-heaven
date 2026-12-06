class_name WeaponSystem
extends RefCounted
## Fire step (docs/design.md, "Game loop", step 4): ticks each owned weapon's cooldown and
## asks the projectile manager for new shots. Cooldowns and each weapon's effective stats
## (upgrades applied) live in RunState, so there is no per-weapon upgrade code.

## Angle in radians between neighbouring shots when a weapon fires several at once.
const SPREAD_ANGLE: float = 0.2


func fire(delta: float, state: RunState, origin: Vector2, facing: Vector2,
		enemies: EnemyManager, projectiles: ProjectileManager) -> void:
	for w: int in state.weapons.size():
		var data: WeaponData = state.weapon_stats.get(state.weapons[w], null)
		if data == null or data.kind != WeaponData.Kind.PROJECTILE:
			continue  # validate_data.gd reports unknown ids; other kinds arrive in M12
		state.weapon_cooldowns[w] -= delta
		if state.weapon_cooldowns[w] > 0.0:
			continue
		state.weapon_cooldowns[w] += data.cooldown
		shoot(data, aim(data, origin, facing, enemies), origin, projectiles)


## Unit direction toward the nearest living enemy the shot can reach, else facing.
static func aim(data: WeaponData, origin: Vector2, facing: Vector2,
		enemies: EnemyManager) -> Vector2:
	var target: int = enemies.nearest(origin, data.speed * data.lifetime)
	if target < 0:
		return facing
	var offset: Vector2 = enemies.positions[target] - origin
	return facing if offset.is_zero_approx() else offset.normalized()


## Fires data.count projectiles from origin, fanned around direction.
static func shoot(data: WeaponData, direction: Vector2, origin: Vector2,
		projectiles: ProjectileManager) -> void:
	var middle: float = (data.count - 1) * 0.5
	for k: int in data.count:
		var velocity: Vector2 = direction.rotated((k - middle) * SPREAD_ANGLE) * data.speed
		projectiles.spawn(origin, velocity, data.damage, data.radius, data.lifetime,
			data.pierce, data.color)
