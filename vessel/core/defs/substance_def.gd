class_name SubstanceDef
extends Resource

@export var id: StringName
@export var display_name: String = ""
## Fluids move in flasks, tanks and pipes; solids in hands, crates and on belts.
@export var fluid: bool = false
## A fluid's stack is one flask.
@export var stack_size: int = 10
@export var color: Color = Color.WHITE
## Coin the turning hatch pays for one at full price. 0 means the hatch does not buy it.
@export var price: float = 0.0
