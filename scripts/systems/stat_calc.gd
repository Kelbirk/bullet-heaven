class_name StatCalc
extends Object
## Effective-stat formulas (docs/design.md, "Rules for data"). An effective stat is
## (base + every ADD) × every MULTIPLY, over the upgrades a run has picked, kept at or above a
## floor per stat. Permanent-stat bonuses join the base in M7.

const PLAYER_TARGET: StringName = &"player"
## Player stats an upgrade may target with &"player".
const PLAYER_STATS: Array[StringName] = [
	&"move_speed", &"max_hp", &"regen", &"pickup_radius", &"crit_chance", &"xp_gain",
]
## WeaponData stats an upgrade may target with a weapon id.
const WEAPON_STATS: Array[StringName] = [
	&"damage", &"cooldown", &"count", &"speed", &"lifetime", &"radius", &"area", &"pierce",
]
## Lowest value each stat can reach, so stacked upgrades never break a weapon or the player.
const FLOORS: Dictionary[StringName, float] = {
	&"damage": 0.0, &"cooldown": 0.05, &"count": 1.0, &"speed": 1.0, &"lifetime": 0.05,
	&"radius": 1.0, &"area": 0.0, &"pierce": 0.0,
	&"move_speed": 0.0, &"max_hp": 1.0, &"regen": 0.0, &"pickup_radius": 0.0,
	&"crit_chance": 0.0, &"xp_gain": 0.0,
}
## Highest value for stats that are chances.
const CEILINGS: Dictionary[StringName, float] = { &"crit_chance": 1.0 }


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


## A copy of base with every upgradeable stat replaced by its effective value. Int stats are
## rounded to the nearest whole number.
static func weapon_stats(base: WeaponData, stacks: Dictionary[StringName, int]) -> WeaponData:
	var out: WeaponData = base.duplicate() as WeaponData
	for stat: StringName in WEAPON_STATS:
		var raw: Variant = base.get(stat)
		var value: float = effective(float(raw), base.id, stat, stacks)
		if typeof(raw) == TYPE_INT:
			out.set(stat, roundi(value))
		else:
			out.set(stat, value)
	return out
