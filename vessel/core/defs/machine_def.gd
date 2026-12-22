class_name MachineDef
extends Resource

## BENCH runs recipes with no heat. VESSEL holds a temperature and is heated by a FIREBOX in a
## cell under it, or by a BATH that sits on one. A FIREBOX with fluid_capacity is a spirit lamp:
## it burns a fluid fuel from its pipe. SUPPLY hands out one substance without running out (a
## test stand-in). CRATE holds solids of any mix. TANK holds one fluid. JUNCTION joins up to four
## pipes. VALVE passes fluid only while open. DRAIN destroys fluid piped into it. SUPPORT is a
## post that belts and pipes can end on. GARDEN regrows its supply. HATCH buys goods and fills
## the pinned letter. DESK opens the order desk, BOARD the letters. BATH caps the heat passed up
## to the vessel on it. BELLOWS boosts the fireboxes beside it while pumped.
enum Kind { BENCH, VESSEL, FIREBOX, SUPPLY, CRATE, TANK, JUNCTION, VALVE, DRAIN, SUPPORT,
	GARDEN, HATCH, DESK, BOARD, BATH, BELLOWS }

@export var id: StringName
@export var display_name: String = ""
@export var kind: Kind = Kind.BENCH
## Size in cells before rotation: x width, y height, z depth. The design doc writes W x D x H.
@export var footprint: Vector3i = Vector3i.ONE
@export var placeable: bool = true
## UpgradeDef id that must be bought before it can be placed, or empty.
@export var requires_upgrade: StringName = &""
## TownDef id that must be bought before the machine takes anything, or empty.
@export var requires_town: StringName = &""
## Coin paid to place it, refunded in full on removal.
@export var price: int = 0
## Recipes progress only while the player holds interact.
@export var manual: bool = false
## VESSEL: seconds for the temperature to close about 63% of the gap to its target.
@export var lag: float = 30.0
## Per-substance limit for inputs, outputs and fuel. CRATE: limit for all contents together.
@export var slot_capacity: int = 10
## SUPPLY: the substance handed out. GARDEN: what grows. BATH: the fluid it holds.
@export var supply: StringName
## Belt and pipe connection points.
@export var ports: Array[PortDef] = []
## TANK, JUNCTION, VALVE, DRAIN, BATH, spirit lamp: flasks held.
@export var fluid_capacity: float = 0.0
## DRAIN: flasks destroyed a second.
@export var drain_rate: float = 0.0
## Flasks a second of cooling water needed while a recipe runs. 0 needs none.
@export var cooling: float = 0.0
## The fluid the cooling inlet takes; it leaves the outlet unchanged.
@export var cooling_fluid: StringName = &"water"
@export var scene: PackedScene

@export_group("Garden")
## Seconds a bed takes to regrow once picked.
@export var grow_seconds: float = 40.0
## How many it holds when grown.
@export var grow_amount: int = 3

@export_group("Selling crate")
## CRATE: when above 0, sells one item from its stock this often (s).
@export var sell_every: float = 0.0
## Share of the hatch price paid for what it sells.
@export var sell_factor: float = 1.0

@export_group("Bath")
## BATH: the vessel on it gets no hotter than this while the bath holds its fluid.
@export var bath_cap: float = 100.0
## BATH: multiplies the lag of the vessel on it.
@export var lag_factor: float = 2.0
## BATH: flasks boiled off a second while the fire under it is hotter than bath_cap.
@export var evaporate: float = 0.0

@export_group("Bellows")
## BELLOWS: one pump adds this many seconds of boost to each firebox beside it.
@export var boost_seconds: float = 10.0
## BELLOWS: boost stored on a firebox stops at this many seconds.
@export var boost_max: float = 30.0
## BELLOWS: while boosted, a fire's top temperature is fuel max x (1 + boost).
@export var boost: float = 0.3
