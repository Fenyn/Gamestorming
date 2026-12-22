class_name GoalDef
extends Resource
## A goal on the player's list. Tutorial goals come first, one at a time; the rest open in order
## once their requires are done, a few at once.

@export var id: StringName
@export var title: String = ""
## Lower opens first.
@export var order: int = 0
@export var tutorial: bool = false
## Goal ids that must be done before this one opens.
@export var requires: Array[StringName] = []
@export var steps: Array[GoalStepDef] = []
@export var reward_coin: int = 0
