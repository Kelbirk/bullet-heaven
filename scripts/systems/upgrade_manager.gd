class_name UpgradeManager
extends Object
## Upgrade offers and picks (docs/design.md, "Defaults to tune"). The menu offers up to
## OFFER_COUNT distinct upgrades, picked by weight from the eligible ones. Picks change RunState
## only through apply(), which recomputes the run's effective stats.

const OFFER_COUNT: int = 3
## Share of max HP restored for a level-up when no upgrade is left to offer.
const FALLBACK_HEAL_FRACTION: float = 0.2


## Whether upgrade can be offered to this run: under max_stacks, and for a weapon card, an
## unlocked skill the run does not own yet; for a stat card, the player or a weapon the run owns.
static func is_eligible(state: RunState, upgrade: UpgradeData) -> bool:
	if state.stacks_of(upgrade.id) >= upgrade.max_stacks:
		return false
	if upgrade.grants_weapon != &"":
		return ContentDB.weapon(upgrade.grants_weapon) != null \
			and state.unlocked_skills.has(upgrade.grants_weapon) \
			and not state.weapons.has(upgrade.grants_weapon)
	return upgrade.target == StatCalc.PLAYER_TARGET or state.weapons.has(upgrade.target)


## Every eligible upgrade in ContentDB, sorted by id so offers repeat for a given seed.
static func eligible(state: RunState) -> Array[UpgradeData]:
	var out: Array[UpgradeData] = []
	for upgrade: UpgradeData in ContentDB.upgrades.values():
		if is_eligible(state, upgrade):
			out.append(upgrade)
	out.sort_custom(func(a: UpgradeData, b: UpgradeData) -> bool: return a.id < b.id)
	return out


## Up to OFFER_COUNT distinct eligible upgrades for the next card choice, using the run's RNG.
static func offers(state: RunState) -> Array[UpgradeData]:
	return pick_weighted(eligible(state), OFFER_COUNT, state.upgrade_rng)


## Picks up to count distinct entries of pool, each draw weighted by weight among those left.
static func pick_weighted(pool: Array[UpgradeData], count: int,
		rng: RandomNumberGenerator) -> Array[UpgradeData]:
	var left: Array[UpgradeData] = pool.duplicate()
	var picked: Array[UpgradeData] = []
	while picked.size() < count and not left.is_empty():
		var total: float = 0.0
		for upgrade: UpgradeData in left:
			total += upgrade.weight
		var roll: float = rng.randf() * total
		var index: int = left.size() - 1  # float drift past the end lands on the last entry
		for i: int in left.size():
			roll -= left[i].weight
			if roll < 0.0:
				index = i
				break
		picked.append(left[index])
		left.remove_at(index)
	return picked


## Applies one stack of upgrade to the run: adds its weapon, or recomputes the stat it names.
static func apply(state: RunState, upgrade: UpgradeData) -> void:
	state.upgrade_stacks[upgrade.id] = state.stacks_of(upgrade.id) + 1
	if upgrade.grants_weapon != &"":
		state.add_weapon(upgrade.grants_weapon)
	else:
		state.refresh_stats()


## A level-up with nothing to offer heals FALLBACK_HEAL_FRACTION of max HP instead.
static func apply_fallback(state: RunState) -> void:
	state.heal(state.max_hp * FALLBACK_HEAL_FRACTION)
