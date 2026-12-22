class_name WorkshopDef
extends Resource

@export var room_temp: float = 18.0
## Buildable cells: x 0..size.x-1, y 0..size.y-1, z 0..size.z-1. One cell is 1 m.
@export var size: Vector3i = Vector3i(16, 3, 12)
## Cells with z below this are under the roof; the rest is the open courtyard.
@export var roof_depth: int = 12
## Boxes of cells nothing may be built in or run through (pillars, the beam over the arcade).
## Corners in cells; a box may reach above the room and is cut to it.
@export var blocked: Array[AABB] = []
@export var start_coin: int = 100
## Pre-placed machines: {"machine": StringName, "cell": Vector3i, "rot": int, "contents": Dictionary}.
@export var fixtures: Array = []

@export_group("Trade")
## Machine id of the crate that orders are delivered into.
@export var delivery_machine: StringName = &"delivery_hatch"
## Seconds from posting an order to its crates arriving.
@export var delivery_seconds: float = 20.0
## Each item sold multiplies its price by 1 - price_drop.
@export var price_drop: float = 0.005
## Prices climb back toward base by this share of base a second.
@export var price_recover: float = 0.01
## A new letter arrives this often while fewer than max_letters are open.
@export var letter_seconds: float = 180.0
@export var first_letter_seconds: float = 120.0
@export var max_letters: int = 3
