## Supply and demand of one power network, shown while building or with a machine panel open.
extends PanelContainer

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")

@onready var _caption: Label = $Box/Caption
@onready var _supply_name: Label = $Box/Supply/Name
@onready var _supply: Label = $Box/Supply/Value
@onready var _demand_name: Label = $Box/Demand/Name
@onready var _demand: Label = $Box/Demand/Value
@onready var _none: Label = $Box/None


func _ready() -> void:
	_caption.text = UiText.POWER
	_supply_name.text = UiText.SUPPLY
	_demand_name.text = UiText.DEMAND
	_none.text = UiText.NO_NETWORK
	tooltip_text = UiText.POWER_HOVER


## Set by the HUD while an open screen overlaps the readout; it stays hidden until cleared.
var covered: bool = false


## Shows the network of entity `focus_id`, or the nearest by id, when `wanted`.
func refresh(sim: Sim, focus_id: int, wanted: bool) -> void:
	var show_it: bool = wanted and sim != null and not covered
	if visible != show_it:
		visible = show_it
	if not visible:
		return
	var row: Dictionary = UiKit.network_for(sim, focus_id)
	var has: bool = not row.is_empty()
	_none.visible = not has
	($Box/Supply as Control).visible = has
	($Box/Demand as Control).visible = has
	if has:
		_supply.text = UiText.kw(float(row["supply_kw"]))
		_demand.text = UiText.kw(float(row["demand_kw"]))
