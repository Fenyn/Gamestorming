class_name MachineState
extends RefCounted
## One placed machine. Plain data, changed only by VesselSim.

## IDLE: no recipe's inputs are present. READY: a manual machine has inputs and nobody working it.
## NO_COOLING: a still lacks cooling water, or its warm water has nowhere to go. BLOCKED_PIPE: the
## output is full and its pipe holds another fluid.
enum State { IDLE, WORKING, TOO_COLD, TOO_HOT, OUTPUT_FULL, BURNING, OUT, STOCKED, READY, NO_COOLING, BLOCKED_PIPE }

var def: MachineDef
var cell: Vector3i
var rot: int = 0
var state: State = State.IDLE
## Coin paid to place it. Removal refunds this.
var paid: int = 0

# BENCH and VESSEL
var temp: float = 0.0
var inputs: Dictionary = {}  # substance id -> count
var outputs: Dictionary = {}  # substance id -> count
var recipe: RecipeDef = null
var progress_ticks: int = 0
## Manual machines: turns done on the current batch (VesselSim.turn). Kept when the player stops.
var work: float = 0.0
## Manual machines: true while the player is turning it. Only sets the shown state.
var working: bool = false

# FIREBOX
var fuel: StringName = &""
var fuel_count: int = 0
var damper_pct: int = 50
var burn_left: float = 0.0
var fire_temp: float = 0.0
var source: HeatSourceDef = null
## Seconds of bellows boost left, and the share of fuel max it adds while it lasts.
var boost_left: float = 0.0
var boost: float = 0.0

# CRATE
var stock: Dictionary = {}  # substance id -> count
var selected: StringName = &""

# Belts and pipes
## Per port: the links on it (Array[LinkState]).
var links: Array = []
## Per port: the fluid buffer of a pipe port, or null. Tank, junction, valve and drain ports share
## the machine's tank node.
var nodes: Array[FluidNode] = []
## TANK, JUNCTION, VALVE, DRAIN: the fluid the machine holds.
var tank: FluidNode = null
var valve_open: bool = true
## An output pipe refused this machine's fluid on the last tick.
var blocked: bool = false


func _init(machine_def: MachineDef, at: Vector3i, rotation: int, room_temp: float) -> void:
	def = machine_def
	cell = at
	rot = rotation
	temp = room_temp
	fire_temp = room_temp


func damper() -> float:
	return damper_pct / 100.0
