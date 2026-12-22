class_name GameData
extends RefCounted
## All defs loaded from res://data/. Plain object, no nodes.

const ROOT: String = "res://data/"

var substances: Dictionary = {}  # StringName -> SubstanceDef
var machines: Dictionary = {}  # StringName -> MachineDef
var heat_sources: Dictionary = {}  # fuel substance id -> HeatSourceDef
var links: Dictionary = {}  # StringName -> LinkDef
var upgrades: Dictionary = {}  # StringName -> UpgradeDef
var recipes: Array[RecipeDef] = []
## Sorted by order.
var goals: Array[GoalDef] = []
## Sorted by order.
var pages: Array[CatalogPageDef] = []
## Sorted by order.
var town: Array[TownDef] = []
## Sorted by order.
var commissions: Array[CommissionDef] = []
var workshop: WorkshopDef = null
var _by_machine: Dictionary = {}  # machine id -> Array[RecipeDef]


static func load_default() -> GameData:
	var d: GameData = GameData.new()
	for r: Resource in _load_dir(ROOT + "substances/"):
		var s: SubstanceDef = r as SubstanceDef
		d.substances[s.id] = s
	for r: Resource in _load_dir(ROOT + "machines/"):
		var m: MachineDef = r as MachineDef
		d.machines[m.id] = m
	for r: Resource in _load_dir(ROOT + "heat_sources/"):
		var h: HeatSourceDef = r as HeatSourceDef
		d.heat_sources[h.fuel] = h
	for r: Resource in _load_dir(ROOT + "links/"):
		var l: LinkDef = r as LinkDef
		d.links[l.id] = l
	for r: Resource in _load_dir(ROOT + "recipes/"):
		d.add_recipe(r as RecipeDef)
	for r: Resource in _load_dir(ROOT + "upgrades/"):
		var u: UpgradeDef = r as UpgradeDef
		d.upgrades[u.id] = u
	for r: Resource in _load_dir(ROOT + "goals/"):
		d.goals.append(r as GoalDef)
	d.goals.sort_custom(func(x: GoalDef, y: GoalDef) -> bool: return x.order < y.order)
	for r: Resource in _load_dir(ROOT + "catalogue/"):
		d.pages.append(r as CatalogPageDef)
	d.pages.sort_custom(func(x: CatalogPageDef, y: CatalogPageDef) -> bool: return x.order < y.order)
	for r: Resource in _load_dir(ROOT + "town/"):
		d.town.append(r as TownDef)
	d.town.sort_custom(func(x: TownDef, y: TownDef) -> bool: return x.order < y.order)
	for r: Resource in _load_dir(ROOT + "commissions/"):
		d.commissions.append(r as CommissionDef)
	d.commissions.sort_custom(func(x: CommissionDef, y: CommissionDef) -> bool: return x.order < y.order)
	d.workshop = load(ROOT + "workshop.tres") as WorkshopDef
	return d


static func _load_dir(path: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var files: PackedStringArray = DirAccess.get_files_at(path)
	files.sort()
	for f: String in files:
		var file_name: String = f.trim_suffix(".remap")
		if file_name.ends_with(".tres"):
			out.append(load(path + file_name))
	return out


func add_recipe(r: RecipeDef) -> void:
	recipes.append(r)
	if not _by_machine.has(r.machine):
		_by_machine[r.machine] = [] as Array[RecipeDef]
	(_by_machine[r.machine] as Array[RecipeDef]).append(r)


func recipes_for(machine_id: StringName) -> Array[RecipeDef]:
	if _by_machine.has(machine_id):
		return _by_machine[machine_id]
	return [] as Array[RecipeDef]


func is_input(machine_id: StringName, substance: StringName) -> bool:
	for r: RecipeDef in recipes_for(machine_id):
		if r.inputs.has(substance):
			return true
	return false


func stack_size(substance: StringName) -> int:
	var s: SubstanceDef = substances.get(substance) as SubstanceDef
	return s.stack_size if s != null else 10


func town_def(id: StringName) -> TownDef:
	for t: TownDef in town:
		if t.id == id:
			return t
	return null


func price_of(substance: StringName) -> float:
	var s: SubstanceDef = substances.get(substance) as SubstanceDef
	return s.price if s != null else 0.0


func name_of(substance: StringName) -> String:
	var s: SubstanceDef = substances.get(substance) as SubstanceDef
	return s.display_name if s != null else String(substance)
