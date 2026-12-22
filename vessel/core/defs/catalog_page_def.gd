class_name CatalogPageDef
extends Resource
## One page of the supplier's catalogue at the order desk.

@export var id: StringName
@export var title: String = ""
## Lower comes first.
@export var order: int = 0
## TownDef id that opens this page, or empty for a page open from the start.
@export var requires_town: StringName = &""
## Substance id -> coin for one.
@export var items: Dictionary = {}
