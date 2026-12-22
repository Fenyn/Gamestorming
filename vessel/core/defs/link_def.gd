class_name LinkDef
extends Resource
## A belt or pipe, placed freely between two anchors.

enum Kind { BELT, PIPE }

@export var id: StringName
@export var display_name: String = ""
@export var kind: Kind = Kind.PIPE
## Glass pipes show their fluid.
@export var glass: bool = false
## BELT: items a second. PIPE: flasks a second through each end.
@export var rate: float = 1.0
## BELT: metres between items.
@export var spacing: float = 0.5
## PIPE: flasks held per metre of pipe.
@export var flasks_per_m: float = 0.5
## Coin per started metre, refunded in full on removal.
@export var price_per_m: int = 1
## Steepest slope along the path, in degrees. 90 means any.
@export var max_slope: float = 90.0
## Tightest bend radius along the path, in metres.
@export var min_radius: float = 0.3
@export var max_length: float = 30.0
