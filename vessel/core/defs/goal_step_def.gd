class_name GoalStepDef
extends Resource
## One checkable line of a goal. Goals.value() measures it; it is done once the value reaches
## count, and stays done after that.

## PLACE: machines of ids standing in the workshop. FIRED: vessels of ids sitting on a matching
## firebox. MAKE: ids made by recipes, ever. HOLD: a hand holds one of ids. REACH: hottest machine
## of ids, in C. LINK: belts or pipes (link_kind) with an end on a machine of ids, at a port of
## port_kind when that is 0 or more. STORE: ids held in crates and tanks. DELIVER: ids carried
## into crates by belt, ever. BAND: seconds machines of ids have run a heated recipe in its band.
## UPGRADE: upgrades of ids bought. HARVEST: ids picked in the garden, ever. ORDER: ids ordered
## from the catalogue, ever. SELL: ids sold, ever. COMMISSION: letters filled, ever (ids unused).
## TOWN: town unlocks of ids bought (any when empty).
enum Kind { PLACE, FIRED, MAKE, HOLD, REACH, LINK, STORE, DELIVER, BAND, UPGRADE,
	HARVEST, ORDER, SELL, COMMISSION, TOWN }

@export var kind: Kind = Kind.PLACE
@export var label: String = ""
## Key names shown after the label, such as "B".
@export var keys: String = ""
## One or two sentences of rule, shown as a hover on the step.
@export var hint: String = ""
## A few words of what to do (keys and the thing to press at), shown on screen at the anchor.
## Empty shows nothing there.
@export var tip: String = ""
## Where the tip shows: a machine id (while the player looks at one), or &"build" (while build
## mode is open).
@export var anchor: StringName = &""
## What the guide markers point at while this is a goal's next step: "machine_id" marks the top of
## every such machine, "machine_id:2" marks that machine's port 2.
@export var marks: PackedStringArray = []
## Machine or substance ids; any of them counts. Empty means any.
@export var ids: Array[StringName] = []
@export var link_kind: LinkDef.Kind = LinkDef.Kind.PIPE
## PortDef.Kind the link must end on, or -1 for any port.
@export var port_kind: int = -1
@export var count: float = 1.0
