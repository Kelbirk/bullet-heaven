class_name EnemyBehaviors
extends Object
## Per-behavior movement (docs/design.md, EnemyData). A new behavior is a new function here
## and a new EnemyData.Behavior value. M12 adds CHARGER, RANGED and TANK.


## Position of one enemy after delta seconds of its behavior.
static func move(data: EnemyData, pos: Vector2, target: Vector2, delta: float) -> Vector2:
	# Every behavior chases until M12 gives the others their own code.
	return chase(pos, target, data.speed, delta)


## Walks straight at target, stopping on it rather than overshooting.
static func chase(pos: Vector2, target: Vector2, speed: float, delta: float) -> Vector2:
	return pos.move_toward(target, speed * delta)
