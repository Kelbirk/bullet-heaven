class_name StatCalc
extends Object
## Effective-stat formulas (docs/design.md, "Rules for data"). An effective stat is
## (base + every ADD) × every MULTIPLY, over the upgrades a run has picked, kept at or above a
## floor per stat. The base already carries the permanent-stat bonuses (permanent_base()), so a
## stat is base value, then permanent stats, then upgrades.

const PLAYER_TARGET: StringName = &"player"
## Player stats an upgrade may target with &"player".
const PLAYER_STATS: Array[StringName] = [
	&"move_speed", &"max_hp", &"regen", &"pickup_radius", &"crit_chance", &"xp_gain",
]
## WeaponData stats an upgrade may target with a weapon id.
const WEAPON_STATS: Array[StringName] = [
	&"damage", &"cooldown", &"count", &"speed", &"lifetime", &"radius", &"area", &"reach",
	&"pierce",
]
## Lowest value each stat can reach, so stacked upgrades never break a weapon or the player.
const FLOORS: Dictionary[StringName, float] = {
	&"damage": 0.0, &"cooldown": 0.05, &"count": 1.0, &"speed": 1.0, &"lifetime": 0.05,
	&"radius": 1.0, &"area": 0.0, &"reach": 0.0, &"pierce": 0.0,
	&"move_speed": 0.0, &"max_hp": 1.0, &"regen": 0.0, &"pickup_radius": 0.0,
	&"crit_chance": 0.0, &"xp_gain": 0.0,
}
## Highest value for stats that are chances.
const CEILINGS: Dictionary[StringName, float] = { &"crit_chance": 1.0 }

## The five permanent stats spent in the hub (docs/design.md, "Stat effects"), in display order.
const PERMANENT_STATS: Array[StringName] = [
	&"might", &"agility", &"vitality", &"intellect", &"perception",
]
## Every permanent stat starts here; each point above it gives its bonus.
const STAT_START: int = 0
## Most points that can be spent on one stat, so a stat tops out at STAT_START + this.
const MAX_POINTS_PER_STAT: int = 10
## Bonuses per point above STAT_START (defaults to tune).
const MIGHT_DAMAGE_PER_POINT: float = 0.05
const AGILITY_COOLDOWN_FACTOR: float = 0.98
const VITALITY_HP_PER_POINT: float = 10.0
const VITALITY_REGEN_PER_POINT: float = 0.1
const INTELLECT_XP_PER_POINT: float = 0.03
const INTELLECT_AREA_PER_POINT: float = 0.02
const PERCEPTION_PICKUP_PER_POINT: float = 0.04
const PERCEPTION_CRIT_PER_POINT: float = 0.01


## The highest value a permanent stat can reach.
static func stat_max() -> int:
	return STAT_START + MAX_POINTS_PER_STAT


## Points above STAT_START in a permanent stat (stat name → value); a missing stat counts as
## STAT_START, so an empty dictionary means no bonuses.
static func points(stats: Dictionary[StringName, int], stat: StringName) -> int:
	return maxi(0, stats.get(stat, STAT_START) - STAT_START)


## A player or weapon stat's base value with the permanent-stat bonuses applied.
static func permanent_base(base: float, stat: StringName,
		stats: Dictionary[StringName, int]) -> float:
	match stat:
		&"damage":
			return base * (1.0 + MIGHT_DAMAGE_PER_POINT * points(stats, &"might"))
		&"cooldown":
			return base * pow(AGILITY_COOLDOWN_FACTOR, points(stats, &"agility"))
		&"max_hp":
			return base + VITALITY_HP_PER_POINT * points(stats, &"vitality")
		&"regen":
			return base + VITALITY_REGEN_PER_POINT * points(stats, &"vitality")
		&"xp_gain":
			return base * (1.0 + INTELLECT_XP_PER_POINT * points(stats, &"intellect"))
		&"area":
			return base * (1.0 + INTELLECT_AREA_PER_POINT * points(stats, &"intellect"))
		&"pickup_radius":
			return base * (1.0 + PERCEPTION_PICKUP_PER_POINT * points(stats, &"perception"))
		&"crit_chance":
			return base + PERCEPTION_CRIT_PER_POINT * points(stats, &"perception")
	return base


## The effective value of target's stat, from base and the stacks of every picked upgrade
## (upgrade id → times picked). Unknown upgrade ids are skipped.
static func effective(base: float, target: StringName, stat: StringName,
		stacks: Dictionary[StringName, int]) -> float:
	var added: float = 0.0
	var factor: float = 1.0
	for id: StringName in stacks:
		var upgrade: UpgradeData = ContentDB.upgrade(id)
		if upgrade == null or upgrade.target != target or upgrade.stat != stat \
				or upgrade.grants_weapon != &"":
			continue
		if upgrade.op == UpgradeData.Op.ADD:
			added += upgrade.amount * stacks[id]
		else:
			factor *= pow(upgrade.amount, stacks[id])
	var value: float = maxf((base + added) * factor, FLOORS.get(stat, 0.0))
	return minf(value, CEILINGS.get(stat, INF))


## A copy of base with every upgradeable stat replaced by its effective value, permanent stats
## (stat name → value) included. Int stats are rounded to the nearest whole number.
static func weapon_stats(base: WeaponData, stacks: Dictionary[StringName, int],
		stats: Dictionary[StringName, int] = {}) -> WeaponData:
	var out: WeaponData = base.duplicate() as WeaponData
	for stat: StringName in WEAPON_STATS:
		var raw: Variant = base.get(stat)
		var value: float = effective(permanent_base(float(raw), stat, stats), base.id, stat, stacks)
		if typeof(raw) == TYPE_INT:
			out.set(stat, roundi(value))
		else:
			out.set(stat, value)
	return out
