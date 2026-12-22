class_name UpgradeDef
extends Resource
## A one-time workshop upgrade bought from the Rooms tab. It is never refunded.

@export var id: StringName
@export var display_name: String = ""
@export var price: int = 0
## When above 0, the workshop's height in cells after buying it.
@export var room_height: int = 0
## Upgrade ids that must be bought first.
@export var requires: Array[StringName] = []
