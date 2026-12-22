class_name CommissionDef
extends Resource
## A letter from the town asking for goods. Filled at the turning hatch with the letter pinned.

@export var id: StringName
## Letters arrive in this order, then the list repeats.
@export var order: int = 0
## Who wrote it.
@export var from: String = ""
## The letter, in the writer's voice.
@export_multiline var text: String = ""
## Substance id -> count.
@export var wants: Dictionary = {}
@export var coin: int = 0
@export var gold: int = 0
