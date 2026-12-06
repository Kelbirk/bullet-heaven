class_name HubLayout
extends Resource
## Where things stand in the walkable hub (docs/design.md, "The hub"): its bounds, a position
## per campaign gate and the characters. Data, so placing a gate or a character needs no code;
## the Act 4 field base can be a second layout.

## The walkable area; the player starts a session at its center.
@export var bounds: Rect2 = Rect2(-800.0, -500.0, 1600.0, 1000.0)
## Gate ids, in the same order as gate_positions.
@export var gate_ids: Array[StringName] = []
@export var gate_positions: PackedVector2Array = []
@export var npcs: Array[HubNpc] = []


## Where a gate stands, or null if this layout does not place it.
func gate_position(gate_id: StringName) -> Variant:
	var i: int = gate_ids.find(gate_id)
	return gate_positions[i] if i >= 0 and i < gate_positions.size() else null
