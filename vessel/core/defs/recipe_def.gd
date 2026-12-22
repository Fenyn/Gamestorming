class_name RecipeDef
extends Resource

@export var id: StringName
## MachineDef.id of the machine that runs this recipe.
@export var machine: StringName
## Substance id -> count.
@export var inputs: Dictionary = {}
## Substance id -> count.
@export var outputs: Dictionary = {}
@export var seconds: float = 1.0
## Manual machines only: pestle (or crank) turns per batch. Their recipes ignore seconds.
@export var turns: float = 0.0
## When true the recipe runs only while the vessel's temperature is inside min_temp..max_temp (C).
@export var heated: bool = false
@export var min_temp: float = 0.0
@export var max_temp: float = 0.0
