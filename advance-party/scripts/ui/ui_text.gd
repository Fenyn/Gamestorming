## Every string the UI shows that is not a name from data/: key prompts, refusal labels, hovers
## and number formats. Numbers in hovers are read from GameData and formatted here.
extends RefCounted

const OPEN: String = "Open"
const MINE: String = "Mine"
const ADD_PARTS: String = "Add parts"
const REMOVE: String = "Remove"
const PICK_UP: String = "Pick up"
const PACK: String = "Dropped pack"

const BUILD: String = "Build"
const INVENTORY: String = "Inventory"
const BACKPACK: String = "Backpack"
const CRAFTING: String = "Crafting"
const QUEUE: String = "Queue"
const CANCEL: String = "Cancel"
const INPUT: String = "Input"
const OUTPUT: String = "Output"
const STORAGE: String = "Storage"
const FLUIDS: String = "Fluids"
const RECIPE: String = "Recipe"
const NO_RECIPE: String = "None"
const POWER: String = "Power"
const SUPPLY: String = "Supply"
const DEMAND: String = "Demand"
const NO_NETWORK: String = "No network"
const NO_POWER: String = "No power"
const NEXT_STAGE: String = "Next stage"
const DAY: String = "Day %d"
const REFILL: String = "Refill"
const EAT: String = "Eat"
const COUNT: String = "x%d"
const DELIVERED: String = "%d/%d"

const RESEARCH: String = "Research"
const RESEARCH_DONE: String = "Research done"
const NEW: String = "New"
const TECH_STATE: Dictionary = {&"done": "Done", &"current": "Researching", &"open": "Ready", &"not_in_build": "Not in this build"}
const TECH_NEEDS: String = "Needs %s"
const NO_LAB: String = "No lab built"
const NO_PACK_IN_LABS: String = "No %s in any lab"

const PLANET: String = "Planet"
const READINGS: String = "Readings"
const STAGES: String = "Stages"
const NOW: String = "Now"
const CHANGE: String = "Change"
const TARGET: String = "Target"
const LOCKED: String = "Locked"
const NOT_YET: String = "Not yet"
const RATE: String = "%s %s/min"
const OVER: String = "%s / %s"

## The planet screen's rule for one reading: what moves it and the stages at its thresholds.
const RULE_RAISED: String = "Raised by"
const RULE_LOWERED: String = "Lowered by"
const RULE_AT: String = "At"
const RULE_GREENHOUSE: String = "Thicker air"
const RULE_GREENHOUSE_VALUE: String = "+{k} {unit} each time {pressure} doubles"
const RULE_EACH: String = "+{per} {unit} each"
const RULE_EACH_AFTER: String = "+{per} {unit} each, {after} {unit} after {stage}"
const RULE_DRY_ICE: String = "Dry ice"
const RULE_DRY_ICE_VALUE: String = "+{rate} {unit}/min at {heat} {heat_unit} or more, {total} {unit} in all"
const RULE_LEAK: String = "Leak"
const RULE_LEAK_VALUE: String = "-{pct} %/min of the {pressure} above {floor} {unit}"
const RULE_MELT: String = "Ground melt"
const RULE_MELT_VALUE: String = "+{rate} {unit}/min after {stage}"
const RULE_AT_LEAST: String = "{value} {unit}"
const RULE_ABOVE: String = "Above {value} {unit}"

const OUTPUT_POWER: String = "Output"
const CHARGING: String = "Charging"
const STORED: String = "Stored"
const FLUID: String = "Fluid"
const AMOUNT: String = "Amount"
const EMPTY: String = "Empty"
const KJ: String = "%s kJ"
const METRES: String = "%d m"

const SETTINGS: String = "Settings"
const PAUSED: String = "Paused"
const RESUME: String = "Resume"
const SAVE: String = "Save"
const LOAD: String = "Load"
const NEW_GAME: String = "New game"
const QUIT: String = "Quit"
const YES: String = "Yes"
const NO: String = "No"
const BACK: String = "Back"
const CONFIRM_NEW: String = "Start a new game?"
const CONFIRM_QUIT: String = "Quit the game?"
const LOST_HOVER: String = "You lose any progress since the last save."
const SAVED: String = "Saved"
const SAVE_FAILED: String = "Save failed"
const LOAD_FAILED: String = "Load failed"
const ON: String = "On"
const OFF: String = "Off"
const QUALITY: Array[String] = ["Off", "Low", "High"]
const MOUSE_SENSITIVITY: String = "Mouse sensitivity"
const FOG: String = "Fog"
const SSAO: String = "SSAO"
const GOALS: String = "Goals"
const SENSITIVITY_VALUE: String = "%.2f"

const CONTROLS: String = "Controls"
## The key shown for an action with no binding, and for Look.
const MOUSE: String = "Mouse"
## The Controls screen, top to bottom: the label and the actions whose keys it shows. Look has no
## action and shows MOUSE.
const CONTROL_ROWS: Array = [
	["Move", [&"move_forward", &"move_left", &"move_back", &"move_right"]],
	["Look", []],
	["Jump", [&"jump"]],
	["Sprint", [&"sprint"]],
	["Mine or place", [&"primary"]],
	["Remove or cancel", [&"secondary"]],
	["Open or add parts", [&"interact"]],
	["Build menu", [&"build_menu"]],
	["Rotate", [&"rotate"]],
	["Helmet lamp", [&"lamp"]],
	["Inventory", [&"inventory"]],
	["Research", [&"research"]],
	["Planet", [&"planet"]],
	["Hotbar", [&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4", &"hotbar_5", &"hotbar_6", &"hotbar_7", &"hotbar_8"]],
	["Menu", [&"pause"]],
]

## The tracker plate and pins.
const GOAL: String = "Goal"
const GOAL_COUNT: String = "Goal %d/%d"
const BLUEPRINTS: String = "Blueprints %d"
const PINNED: String = "Pinned"
const NONE: String = "None"
const PIN: String = "Pin"
const UNPIN: String = "Unpin"
## Goal step labels for the step types that are not a plain machine, item or stage name.
const STEP_RUNNING: String = "%s running"
const STEP_RESEARCHED: String = "%s researched"
const STEP_KIT: String = "Lander kit"
const STEP_PIPED: String = "%s piped to the Lander"
## The key chip under the current step: the action that opens the screen a step type needs, and
## the screen's name.
const STEP_SCREEN: Dictionary = {
	&"built": [&"build_menu", BUILD],
	&"have": [&"inventory", INVENTORY],
	&"researched": [&"research", RESEARCH],
	&"stage": [&"planet", PLANET],
}

## Hover per Settings toggle: what turning it off does.
const SETTING_HOVER: Dictionary = {
	&"air": "Off hides the Air meter and stops it draining.",
	&"water": "Off hides the Water meter and stops it draining.",
	&"food": "Off hides the Food meter and stops it draining.",
	&"fog": "Lower settings cost less frame time. Off keeps only a flat distance haze.",
	&"ssao": "Sets the shade in corners and under machines, and how soft shadow edges are.",
	&"goals": "Off hides the goal list, the Goal tags and the goal markers.",
}

## Hover per stage id: what the stage opens, design 4.3. {keys} are filled from data by stage_opens().
const STAGE_OPENS: Dictionary = {
	&"blue_sky": "The air sampler starts working.",
	&"clouds": "The dry ice vents and adds {dry_ice} kPa of {pressure}. Solar panels drop from {solar} kW to {solar_after} kW.",
	&"soft_suit": "Suit air lasts {air_after} s, up from {air_before} s.",
	&"thaw": "Each ice chunk vaporised adds {per_after} % {humidity}, up from {per_before} %. {humidity} also rises {melt} % a minute with no machines.",
	&"first_rain": "The water pump can now stand on the pond.",
}
const SOLAR_MACHINE: StringName = &"solar_panel"
const VAPORISER_MACHINE: StringName = &"ice_vaporiser"

const METER_NAMES: Dictionary = {&"air": "Air", &"water": "Water", &"food": "Food"}
## The lander fluid each meter a refill fills draws on.
const METER_FLUIDS: Dictionary = {&"air": Survival.OXYGEN, &"water": Survival.WATER}
## The notice as the lander's stock falls, and the toasts for a refill that leaves a meter short
## or finds the lander empty.
const STOCK_LOW: String = "%s low"
const STOCK_OUT: String = "Out of %s"
const NOT_FULL: String = "%s not full"

const MOUSE_BUTTONS: Dictionary = {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB"}

## One short label per refusal code in docs/contracts.md section 6.
const ERRORS: Dictionary = {
	&"bad_command": "Not allowed",
	&"unknown_command": "Not allowed",
	&"bad_field": "Not allowed",
	&"unknown_def": "Unknown machine",
	&"unknown_recipe": "Unknown recipe",
	&"unknown_tech": "Unknown tech",
	&"unknown_entity": "Gone",
	&"unknown_item": "Unknown item",
	&"unknown_pack": "Pack gone",
	&"locked": "Not researched",
	&"needs_stage": "Needs a later stage",
	&"fixed": "Fixed in place",
	&"bad_rotation": "Cannot turn",
	&"outside_area": "Cannot build here",
	&"blocked": "Blocked",
	&"needs_deposit": "Needs a deposit",
	&"fluid_mix": "Fluids would mix",
	&"backpack_full": "Backpack full",
	&"not_built": "Not built",
	&"no_recipe_choice": "No recipe choice",
	&"wrong_machine": "Wrong machine",
	&"bad_count": "Bad count",
	&"missing_items": "Missing items",
	&"not_accepted": "Not accepted",
	&"nothing_to_take": "Empty",
	&"not_blueprint": "Already built",
	&"nothing_needed": "No parts to add",
	&"no_deposit": "No deposit",
	&"not_hand_recipe": "Needs a machine",
	&"bad_index": "Not in queue",
	&"not_in_build": "Not in this build",
	&"already_done": "Already researched",
	&"needs_prereq": "Needs earlier tech",
	&"nothing_to_refill": "Already full",
	&"lander_empty": "Lander empty",
	&"no_ration": "No ration",
	&"food_full": "Food full",
	&"meter_off": "Meter off",
	&"out_of_reach": "Too far",
	&"player_inside": "In the way",
	&"bad_save": "Could not read the save",
}
const NEEDS_STAGE: String = "Needs %s"
## A fluid_mix refusal whose detail names the fluids that would meet.
const MIX: String = "%s would mix"
## Refusal codes already logged for having no label.
static var _unlabelled: Dictionary = {}

## Decimals per live reading on the HUD strip.
const READING_DECIMALS: Dictionary = {&"heat": 1, &"pressure": 2, &"humidity": 1, &"forcing": 2}
## Which reading row a terraformer effect moves. Forcing adds straight to Heat.
const EFFECT_READING: Dictionary = {&"pressure": &"pressure", &"forcing": &"heat", &"humidity": &"humidity"}

## Hover per machine id: what it does and any rule the player cannot see. {keys} are filled from
## the machine's data row by machine_hover().
const MACHINE_HOVER: Dictionary = {
	&"lander": "Makes {supply_kw} kW day and night. Refills the suit from its Oxygen and Water, which come back only by pipe.",
	&"solar_panel": "Makes {supply_kw} kW in full daylight and nothing at night.",
	&"wind_turbine": "Makes {kw_per_kpa} kW per kPa of Pressure, up to {max_kw} kW, day and night.",
	&"battery": "Stores {capacity_kj} kJ. Charges and drains at up to {rate_kw} kW.",
	&"power_pole": "Powers machines within {supply_radius} m. Links to poles within {link_radius} m.",
	&"drill": "Mines one ore every {seconds} s. Must stand on a deposit.",
	&"smelter": "Smelts ore into plates. Takes its recipe from the first ore put in.",
	&"assembler": "Makes the part picked in its panel. Inserters and hands can feed it, but belts cannot.",
	&"crate": "Holds {slots} stacks.",
	&"belt": "Moves {belt_rate} items a second.",
	&"inserter": "Moves items from the cell behind it to the cell in front, {swing_rate} a second.",
	&"splitter": "Shares one belt in turn among the belts leaving its other sides.",
	&"lab": "Uses one of each pack the chosen tech needs every {seconds} s.",
	&"regolith_oven": "Bakes one {input} every {seconds} s. Each adds {per_unit} {effect_unit} of {effect_name}.",
	&"dust_spreader": "Spreads one {input} every {seconds} s. Each adds {per_unit} {effect_unit} of {effect_name}.",
	&"air_sampler": "Makes one {output} every {seconds} s at {base_kpa} kPa, down to {min_seconds} s in thicker air. Needs Pressure of {base_kpa} kPa or more.",
	&"pipe": "Carries one fluid and holds {capacity} units.",
	&"tank": "Holds {capacity} units of one fluid.",
	&"chemical_plant": "Runs the recipe picked in its panel. Solids come by inserter, fluids by pipe.",
	&"pfc_emitter": "Releases {per_second} {input} a second. Each unit adds {per_unit} {effect_unit} of {effect_name}.",
	&"ice_vaporiser": "Vaporises one {input} every {seconds} s. Each adds {per_unit} {effect_unit} of {effect_name}{after_stage}.",
	&"electrolyser": "Turns {recipe_in} into {recipe_out} every {recipe_seconds} s.",
	&"grow_box": "Turns {recipe_in} into {recipe_out} every {recipe_seconds} s.",
	&"water_pump": "Pumps {per_second} {output} a second. Stands only on the pond and needs {stage}.",
	&"water_extractor": "Makes {per_second} {output} a second from the ground under it. Holds {fluid_capacity} {output} and stops when full.",
}

const METER_HOVER: Dictionary = {
	&"air": "Refills at the lander. You black out {blackout} s after it reaches zero.",
	&"water": "Refills at the lander. At zero, walk speed drops to {slow} % and sprint stops.",
	&"food": "Each ration adds {ration} min. At zero, walk speed drops to {slow} % and sprint stops.",
}

const READING_HOVER: String = "Target {target} {unit}."
const DAY_HOVER: String = "A day lasts {day} min, {light} min of it in light."
const POWER_HOVER: String = "Machines on a network slow down when demand is above supply."
const SHIFT_HOVER: String = "Shift-click queues {n}."
const STAGE_AT_LEAST: String = "{name} of {value} {unit} or more"
const STAGE_ABOVE: String = "{name} above {value} {unit}"
const STAGE_NEEDS: String = "Needs {conditions}."
const AFTER_STAGE: String = ", {value} after {stage}"
const AND: String = " and "
const LIST_SEP: String = ", "


## The key or mouse button bound to `action`, as the player sees it: "E", "Tab", "LMB".
static func key_label(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev
			var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			return OS.get_keycode_string(code)
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev
			return str(MOUSE_BUTTONS.get(mb.button_index, MOUSE))
	return ""


## The tracker's label for one goal step row of Sim.goals_view(), names read from data.
static func step_label(data: GameData, step: Dictionary) -> String:
	var ref: StringName = _step_ref(step)
	match StringName(str(step.get("type", ""))):
		&"built", &"have":
			return name_of(data, ref)
		&"working":
			return STEP_RUNNING % name_of(data, ref)
		&"researched":
			var tech: GameData.TechDef = data.tech(ref) if data != null else null
			return STEP_RESEARCHED % (tech.name if tech != null else String(ref))
		&"stage":
			var st: GameData.StageDef = data.stage(ref) if data != null else null
			return st.name if st != null else String(ref)
		&"kit_taken":
			return STEP_KIT
		&"lander_piped":
			return STEP_PIPED % name_of(data, ref)
	return ""


## The line of fact under the current step: the machine's hover for built and working, the
## stage's for stage, "" for the rest.
static func step_fact(data: GameData, step: Dictionary) -> String:
	match StringName(str(step.get("type", ""))):
		&"built", &"working":
			return machine_hover(data, _step_ref(step))
		&"stage":
			return stage_hover(data, _step_ref(step))
	return ""


## The id a goal step names, whichever of item, def, tech, stage or fluid holds it.
static func _step_ref(step: Dictionary) -> StringName:
	for key: String in ["def", "item", "tech", "stage", "fluid"]:
		if step.has(key):
			return StringName(str(step[key]))
	return &""


## The toast for a refused command. `hand_def` names the machine in hand, so a needs_stage
## refusal can name the stage from its data row. `detail` is the Sim's answer when the sender
## passed it on: a fluid_mix answer's `fluids` are named from data. "" for a code with no label,
## which is logged once.
static func error_label(code: StringName, data: GameData, hand_def: StringName, detail: Dictionary = {}) -> String:
	if code == &"fluid_mix" and data != null and detail.get("fluids") is Array:
		var names: PackedStringArray = PackedStringArray()
		for f: Variant in detail["fluids"]:
			if (f is String or f is StringName) and data.is_fluid(StringName(f)):
				names.append(name_of(data, StringName(f)))
		if names.size() >= 2:
			return MIX % _join(names)
	if code == &"needs_stage" and data != null and hand_def != &"":
		var def: GameData.MachineDef = data.machine(hand_def)
		if def != null and def.requires_stage != &"":
			var st: GameData.StageDef = data.stage(def.requires_stage)
			if st != null:
				return NEEDS_STAGE % st.name
	if ERRORS.has(code):
		return str(ERRORS[code])
	if not _unlabelled.has(code):
		_unlabelled[code] = true
		push_warning("ui_text.gd: no label for refusal code '%s'" % code)
	return ""


## A plain number: whole values without decimals, others to at most three places.
static func num(v: float) -> String:
	var r: float = snappedf(v, 0.001)
	if r == roundf(r):
		return str(roundi(r))
	return String.num(r, 3)


static func reading_value(id: StringName, value: float, unit: String) -> String:
	var decimals: int = int(READING_DECIMALS.get(id, 2))
	var text: String = ("%." + str(decimals) + "f") % value
	return text if unit == "" else "%s %s" % [text, unit]


static func kw(v: float) -> String:
	return "%s kW" % String.num(v, 1)


static func percent(fraction: float) -> String:
	return "%d %%" % roundi(fraction * 100.0)


## Meter time left as m:ss.
static func clock(seconds: float) -> String:
	var s: int = maxi(0, floori(seconds))
	@warning_ignore("integer_division")
	return "%d:%02d" % [s / 60, s % 60]


static func amount(v: float) -> String:
	return str(floori(v + 0.0001))


static func seconds(ticks: int) -> String:
	return "%s s" % num(float(ticks) / float(GameData.TICKS_PER_SECOND))


## The data name of a machine, item or fluid id; the id itself when data has none.
static func name_of(data: GameData, id: StringName) -> String:
	if data == null:
		return String(id)
	var m: GameData.MachineDef = data.machine(id)
	if m != null:
		return m.name
	var it: GameData.ItemDef = data.item(id)
	if it != null:
		return it.name
	return String(id)


## "Iron plate" -> "IP", "Lab" -> "LA". Shown on a tile whose icon is missing.
static func initials(name: String) -> String:
	var words: PackedStringArray = name.split(" ", false)
	if words.size() >= 2:
		return (words[0].left(1) + words[1].left(1)).to_upper()
	return name.left(2).to_upper()


static func machine_hover(data: GameData, id: StringName) -> String:
	var def: GameData.MachineDef = data.machine(id) if data != null else null
	if def == null or not MACHINE_HOVER.has(id):
		return ""
	return str(MACHINE_HOVER[id]).format(_machine_values(data, def))


static func meter_hover(data: GameData, meter: StringName) -> String:
	if data == null or not METER_HOVER.has(meter):
		return ""
	var r: GameData.RulesDef = data.rules
	var values: Dictionary = {
		"blackout": num(float(r.blackout_ticks) / GameData.TICKS_PER_SECOND),
		"slow": num(r.slow_factor * 100.0),
		"ration": num(float(r.food_per_ration_ticks) / GameData.TICKS_PER_MINUTE),
	}
	return str(METER_HOVER[meter]).format(values)


static func reading_hover(row: Dictionary) -> String:
	return READING_HOVER.format({"target": num(float(row.get("target", 0.0))), "unit": str(row.get("unit", ""))}).replace(" .", ".")


static func day_hover(data: GameData) -> String:
	if data == null:
		return ""
	var p: GameData.PlanetDef = data.planet
	return DAY_HOVER.format({"day": num(float(p.day_ticks) / GameData.TICKS_PER_MINUTE),
		"light": num(float(p.light_ticks) / GameData.TICKS_PER_MINUTE)})


static func shift_hover(n: int) -> String:
	return SHIFT_HOVER.format({"n": n})


## What stage `stage_id` waits for, from its data conditions: "Needs Pressure of 2 kPa or more."
static func stage_hover(data: GameData, stage_id: StringName) -> String:
	var st: GameData.StageDef = data.stage(stage_id) if data != null else null
	if st == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for c: Dictionary in st.when:
		var reading: StringName = c["reading"]
		var row: Dictionary = _reading_row(data, reading)
		var values: Dictionary = {"name": str(row.get("name", String(reading).capitalize())),
			"value": num(float(c["value"])), "unit": str(row.get("unit", ""))}
		var template: String = STAGE_ABOVE if c["op"] == &"above" else STAGE_AT_LEAST
		parts.append(template.format(values).replace("  ", " "))
	return STAGE_NEEDS.format({"conditions": _join(parts)})


## What stage `stage_id` opens, from STAGE_OPENS with its numbers read from data.
static func stage_opens(data: GameData, stage_id: StringName) -> String:
	var st: GameData.StageDef = data.stage(stage_id) if data != null else null
	if st == null or not STAGE_OPENS.has(stage_id):
		return ""
	var tps: float = float(GameData.TICKS_PER_SECOND)
	var air: float = float(data.rules.air_ticks) / tps
	var values: Dictionary = {
		"dry_ice": num(data.planet.start_dry_ice),
		"air_before": num(air),
		"air_after": num(_apply_effects(st, &"air_seconds", air)),
		"melt": num(_apply_effects(st, &"ground_melt_per_minute", 0.0)),
		"pressure": str(_reading_row(data, &"pressure").get("name", "")),
		"humidity": str(_reading_row(data, &"humidity").get("name", "")),
	}
	var solar: GameData.MachineDef = data.machine(SOLAR_MACHINE)
	if solar != null:
		values["solar"] = num(solar.supply_kw)
		values["solar_after"] = num(_apply_effects(st, &"solar_factor", 1.0) * solar.supply_kw)
	var vap: GameData.MachineDef = data.machine(VAPORISER_MACHINE)
	if vap != null:
		values["per_before"] = num(vap.per_unit)
		values["per_after"] = num(_apply_effects(st, &"humidity_factor", 1.0) * vap.per_unit)
	return str(STAGE_OPENS[stage_id]).format(values)


## `base` with stage `st`'s own effects for `key` applied, as Planet.modifier does for one stage.
static func _apply_effects(st: GameData.StageDef, key: StringName, base: float) -> float:
	var v: float = base
	for e: Dictionary in st.effects:
		if e["key"] != key:
			continue
		var x: float = float(e["value"])
		match StringName(e["op"]):
			&"set":
				v = x
			&"add":
				v += x
			&"mul":
				v *= x
	return v


## "+1.20 kPa/min": a reading's change per minute with its sign, at the strip's decimals. No sign
## when the shown value rounds to zero.
static func rate(id: StringName, per_minute: float, unit: String) -> String:
	var decimals: int = int(READING_DECIMALS.get(id, 2))
	var scale: float = pow(10.0, decimals)
	var shown: float = roundf(per_minute * scale) / scale
	var text: String = ("%." + str(decimals) + "f") % absf(shown)
	if shown > 0.0:
		text = "+" + text
	elif shown < 0.0:
		text = "-" + text
	return RATE % [text, unit] if unit != "" else "%s/min" % text


## "1.20 / 2 kPa" for a stage condition: the reading now over its threshold.
static func condition_value(id: StringName, value: float, target: float, unit: String) -> String:
	var decimals: int = int(READING_DECIMALS.get(id, 2))
	var text: String = OVER % [("%." + str(decimals) + "f") % value, num(target)]
	return text if unit == "" else "%s %s" % [text, unit]


## The planet screen's rule for reading `id`, as rows [kind, label, value]: kind &"head" is a
## caption ("Raised by", "Lowered by", "At") and &"row" a source or threshold with its value.
## Every number comes from data. [] for a locked or unknown reading.
static func reading_rule(data: GameData, id: StringName) -> Array:
	var out: Array = []
	var row: Dictionary = _reading_row(data, id) if data != null else {}
	if row.is_empty() or bool(row.get("locked", false)):
		return out
	var unit: String = str(row.get("unit", ""))
	var p: GameData.PlanetDef = data.planet
	var tpm: float = float(GameData.TICKS_PER_MINUTE)
	var pressure: Dictionary = _reading_row(data, &"pressure")
	var heat: Dictionary = _reading_row(data, &"heat")
	var raised: Array = []
	var lowered: Array = []
	if id == &"heat":
		raised.append([RULE_GREENHOUSE, RULE_GREENHOUSE_VALUE.format({"k": num(p.heat_k_per_doubling), "unit": unit,
			"pressure": str(pressure.get("name", ""))})])
	for key: StringName in data.machines:
		var def: GameData.MachineDef = data.machines[key]
		if def.effect == &"" or StringName(str(EFFECT_READING.get(def.effect, def.effect))) != id:
			continue
		var values: Dictionary = {"per": num(def.per_unit), "unit": unit}
		var template: String = RULE_EACH
		var factor_key: StringName = StringName(String(def.effect) + "_factor")
		for st: GameData.StageDef in p.stages:
			for e: Dictionary in st.effects:
				if e["key"] == factor_key and e["op"] == &"mul" and template == RULE_EACH:
					template = RULE_EACH_AFTER
					values["after"] = num(def.per_unit * float(e["value"]))
					values["stage"] = st.name
		raised.append([name_of(data, def.input), template.format(values)])
	if id == &"pressure":
		if p.start_dry_ice > 0.0:
			raised.append([RULE_DRY_ICE, RULE_DRY_ICE_VALUE.format({"rate": num(p.dry_ice_per_tick * tpm), "unit": unit,
				"heat": num(p.dry_ice_min_heat_k), "heat_unit": str(heat.get("unit", "")), "total": num(p.start_dry_ice)})])
		if p.leak_per_tick > 0.0:
			lowered.append([RULE_LEAK, RULE_LEAK_VALUE.format({"pct": num(p.leak_per_tick * tpm * 100.0),
				"pressure": str(row.get("name", "")), "floor": num(p.leak_floor_kpa), "unit": unit})])
	if id == &"humidity":
		for st: GameData.StageDef in p.stages:
			var melt: float = _apply_effects(st, &"ground_melt_per_minute", 0.0)
			if melt > 0.0:
				raised.append([RULE_MELT, RULE_MELT_VALUE.format({"rate": num(melt), "unit": unit, "stage": st.name})])
	for pair: Array in [[RULE_RAISED, raised], [RULE_LOWERED, lowered]]:
		var rows: Array = pair[1]
		if rows.is_empty():
			continue
		out.append([&"head", str(pair[0]), ""])
		for r: Variant in rows:
			out.append([&"row", str((r as Array)[0]), str((r as Array)[1])])
	var thresholds: Array = []
	for st: GameData.StageDef in p.stages:
		for c: Dictionary in st.when:
			if StringName(c["reading"]) != id:
				continue
			var op: StringName = StringName(c["op"])
			var value: float = float(c["value"])
			var found: Array = []
			for t: Variant in thresholds:
				if (t as Array)[0] == value and (t as Array)[1] == op:
					found = t
			if found.is_empty():
				found = [value, op, []]
				thresholds.append(found)
			var names: Array = found[2]
			names.append(st.name)
	if thresholds.is_empty():
		return out
	thresholds.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	out.append([&"head", RULE_AT, ""])
	for t: Variant in thresholds:
		var ta: Array = t
		var template: String = RULE_ABOVE if ta[1] == &"above" else RULE_AT_LEAST
		var names: PackedStringArray = PackedStringArray(ta[2] as Array)
		out.append([&"row", template.format({"value": num(float(ta[0])), "unit": unit}).strip_edges(), LIST_SEP.join(names)])
	return out


## "a", "a and b", "a, b and c".
static func join(parts: PackedStringArray) -> String:
	return _join(parts)


static func _join(parts: PackedStringArray) -> String:
	if parts.size() <= 1:
		return "".join(parts)
	var head: PackedStringArray = parts.slice(0, parts.size() - 1)
	return LIST_SEP.join(head) + AND + parts[parts.size() - 1]


## The data.planet reading row for `id`: {id, name, unit, target, locked}, or {}.
static func reading_row(data: GameData, id: StringName) -> Dictionary:
	return _reading_row(data, id)


static func _reading_row(data: GameData, id: StringName) -> Dictionary:
	for row: Dictionary in data.planet.readings:
		if row["id"] == id:
			return row
	return {}


static func _amounts_text(data: GameData, amounts: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for key: Variant in amounts:
		parts.append("%d %s" % [int(amounts[key]), name_of(data, StringName(key))])
	return _join(parts)


static func _machine_values(data: GameData, def: GameData.MachineDef) -> Dictionary:
	var tps: float = float(GameData.TICKS_PER_SECOND)
	var v: Dictionary = {
		"seconds": num(float(def.ticks) / tps),
		"min_seconds": num(float(def.min_ticks) / tps),
		"supply_kw": num(def.supply_kw),
		"kw_per_kpa": num(def.kw_per_kpa),
		"max_kw": num(def.max_kw),
		"capacity_kj": num(def.capacity_kj),
		"rate_kw": num(def.rate_kw),
		"supply_radius": num(def.supply_radius),
		"link_radius": num(def.link_radius),
		"slots": str(def.slots),
		"capacity": num(def.capacity),
		"fluid_capacity": num(def.fluid_capacity),
		"base_kpa": num(def.base_kpa),
		"per_second": num(def.per_tick * tps),
		"per_unit": num(def.per_unit),
		"input": name_of(data, def.input),
		"output": name_of(data, def.output),
		"belt_rate": num(tps / float(def.slot_ticks)) if def.slot_ticks > 0 else "",
		"swing_rate": num(tps / float(def.swing_ticks)) if def.swing_ticks > 0 else "",
	}
	if def.effect != &"":
		var reading: StringName = StringName(str(EFFECT_READING.get(def.effect, def.effect)))
		var row: Dictionary = _reading_row(data, reading)
		v["effect_name"] = str(row.get("name", ""))
		v["effect_unit"] = str(row.get("unit", ""))
		v["after_stage"] = ""
		var factor_key: StringName = StringName(String(def.effect) + "_factor")
		for st: GameData.StageDef in data.planet.stages:
			for e: Dictionary in st.effects:
				if e["key"] == factor_key and e["op"] == &"mul" and str(v["after_stage"]) == "":
					v["after_stage"] = AFTER_STAGE.format({"value": num(def.per_unit * float(e["value"])), "stage": st.name})
	if def.requires_stage != &"":
		var rs: GameData.StageDef = data.stage(def.requires_stage)
		v["stage"] = rs.name if rs != null else String(def.requires_stage)
	if def.recipe != &"":
		var r: GameData.RecipeDef = data.recipe(def.recipe)
		if r != null:
			v["recipe_in"] = _amounts_text(data, r.inputs)
			v["recipe_out"] = _amounts_text(data, r.outputs)
			v["recipe_seconds"] = num(float(r.ticks) / tps)
	return v
