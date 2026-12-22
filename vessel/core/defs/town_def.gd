class_name TownDef
extends Resource
## A standing arrangement with the town, bought once with gold at the order desk's ledger.
## A catalogue page or a machine names it in requires_town to stay shut until it is bought.

@export var id: StringName
@export var display_name: String = ""
@export var gold: int = 0
## What it gives, as the ledger row's hover.
@export var hover: String = ""
@export var order: int = 0
## Orders of this many of one item get bulk_discount off. 0 gives no bulk price.
@export var bulk_size: int = 0
@export var bulk_discount: float = 0.0
## When above 0, deliveries take this many seconds.
@export var delivery_seconds: float = 0.0
