class_name UpgradeData
extends Resource
## One upgrade card (docs/design.md, "Data format"). One .tres per upgrade in data/upgrades/.
## An upgrade changes one stat by name on a weapon or on the player; StatCalc applies it.

enum Op { ADD, MULTIPLY }

@export var id: StringName
@export var display_name: String
@export var description: String
## A weapon id, or &"player".
@export var target: StringName
## e.g. &"damage", &"cooldown", &"move_speed".
@export var stat: StringName
@export var op: Op = Op.ADD
@export var amount: float = 1.0
@export var max_stacks: int = 5
## Relative chance of being offered.
@export var weight: float = 1.0
## If set, picking this card adds that weapon to the run; stat, op and amount are ignored.
@export var grants_weapon: StringName
