extends Node
## DRAFT. Puts the draft's ground picture in the place of the ward's for this run only, then takes the pictures.

var ground: Texture2D


func _ready() -> void:
	ground = load("res://scenes/dev/ward/draft/w1_dirt.res")
	ground.take_over_path("res://assets/textures/terrain/ward/w1_dirt.png")
	add_child(load("res://scenes/dev/ward/draft/view_draft.tscn").instantiate())
