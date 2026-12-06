class_name GateRewards
extends Object
## What a finished gate run awards (docs/design.md, "Defaults to tune"), recorded through
## MetaState. A first clear gives the gate's stat points, its skill unlock and possibly a rank;
## a repeat clear and a death give 1 point; leaving gives nothing, so quitting cannot farm points.

const RESULT_CLEAR: StringName = &"clear"
const RESULT_DEATH: StringName = &"death"
const RESULT_LEAVE: StringName = &"leave"
const REPEAT_CLEAR_POINTS: int = 1
const DEATH_POINTS: int = 1
const LEAVE_POINTS: int = 0


## Fills state's reward fields for its result in this gate, then records them (saving).
static func settle(state: RunState, gate: GateData) -> void:
	state.first_clear = false
	state.unlocked_skill = &""
	state.ranked_up = false
	match state.result:
		RESULT_CLEAR:
			state.first_clear = not Meta.state.is_cleared(gate.id)
			state.reward_points = gate.reward_stat_points if state.first_clear else REPEAT_CLEAR_POINTS
			if state.first_clear and gate.reward_skill_id != &"" \
					and not Meta.state.unlocked_skills().has(gate.reward_skill_id):
				state.unlocked_skill = gate.reward_skill_id
			state.ranked_up = Meta.state.record_clear(gate, state.reward_points, state.unlocked_skill)
		RESULT_DEATH:
			state.reward_points = DEATH_POINTS
			Meta.state.award_points(state.reward_points)
		_:
			state.reward_points = LEAVE_POINTS


## The System messages announcing a settled result, in posting order: [id, args] pairs.
static func messages(state: RunState) -> Array[Array]:
	var out: Array[Array] = []
	match state.result:
		RESULT_CLEAR:
			out.append([&"gate_cleared", { "points": state.reward_points }])
			if state.unlocked_skill != &"":
				var weapon: WeaponData = ContentDB.weapon(state.unlocked_skill)
				var skill_name: String = Meta.state.display_name(weapon) if weapon != null \
					else String(state.unlocked_skill)
				out.append([&"skill_unlocked", { "skill": skill_name }])
			if state.ranked_up:
				out.append([&"rank_up", { "rank": Meta.state.rank() }])
		RESULT_DEATH:
			out.append([&"defeat", { "points": state.reward_points }])
		RESULT_LEAVE:
			out.append([&"gate_left", {}])
	return out
