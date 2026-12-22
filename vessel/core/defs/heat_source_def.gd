class_name HeatSourceDef
extends Resource

@export var id: StringName
## Substance id burned as fuel.
@export var fuel: StringName
## Fire temperature (C) at damper 100%.
@export var max_temp: float = 700.0
## Solid fuel: seconds one unit burns at damper 100%. Burn rate scales with the damper.
@export var burn_seconds: float = 20.0
## Fluid fuel (a spirit lamp): flasks burned a second at damper 100%.
@export var flask_rate: float = 0.0
