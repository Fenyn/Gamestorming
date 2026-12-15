extends RefCounted
## Every sound the director can play, in one place. To swap a sound, change its `file` here and
## copy the file into res://audio/sfx/ (Kenney packs) or res://audio/loops/ (script-made noise).
##
## Cue row keys: file, bus, volume_db, pitch_min, pitch_max, gap (least seconds between two plays
## of the cue), positional (placed at an entity's footprint centre when the event names one),
## priority (may take a busy voice when the pool is full).
## Levels are guesses made without listening: one-shots sit at or under -8 dB, beds under -18 dB
## once the file's own peak is counted (-3 dBFS for the generated loops).

const SFX_DIR: String = "res://audio/sfx/"
const LOOP_DIR: String = "res://audio/loops/"

const CUES: Dictionary = {
	# World bus: heard through the air, so thin air mutes them.
	&"blueprint_placed": {"file": "impactPlate_light_000.ogg", "bus": &"World", "volume_db": -14.0, "pitch_min": 0.95, "pitch_max": 1.05, "gap": 0.06, "positional": true},
	&"part_delivered": {"file": "impactMetal_light_002.ogg", "bus": &"World", "volume_db": -18.0, "pitch_min": 1.1, "pitch_max": 1.3, "gap": 0.2, "positional": true},
	&"machine_built": {"file": "impactMetal_heavy_000.ogg", "bus": &"World", "volume_db": -12.0, "pitch_min": 0.9, "pitch_max": 1.0, "gap": 0.08, "positional": true},
	&"machine_removed": {"file": "impactPlate_heavy_001.ogg", "bus": &"World", "volume_db": -14.0, "pitch_min": 0.85, "pitch_max": 0.95, "gap": 0.08, "positional": true},
	&"machine_rotated": {"file": "impactPlate_light_001.ogg", "bus": &"World", "volume_db": -18.0, "pitch_min": 1.0, "pitch_max": 1.1, "gap": 0.1, "positional": true},

	# Suit bus: inside the helmet, always clear.
	&"recipe_set": {"file": "select_002.ogg", "bus": &"Suit", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.1},
	&"craft_queued": {"file": "click_003.ogg", "bus": &"Suit", "volume_db": -18.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.1},
	&"craft_done": {"file": "confirmation_001.ogg", "bus": &"Suit", "volume_db": -14.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.3},
	&"craft_cancelled": {"file": "back_001.ogg", "bus": &"Suit", "volume_db": -18.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.1},
	&"ore_mined": {"file": "drop_002.ogg", "bus": &"Suit", "volume_db": -16.0, "pitch_min": 0.9, "pitch_max": 1.1, "gap": 0.1},
	&"research_started": {"file": "toggle_002.ogg", "bus": &"Suit", "volume_db": -14.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.5},
	&"research_done": {"file": "powerUp3.ogg", "bus": &"Suit", "volume_db": -12.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.5},
	&"dawn": {"file": "highUp.ogg", "bus": &"Suit", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0},
	&"dusk": {"file": "lowDown.ogg", "bus": &"Suit", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0},
	&"meter_empty": {"file": "error_003.ogg", "bus": &"Suit", "volume_db": -10.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0, "priority": true},
	&"blackout": {"file": "lowFrequency_explosion_000.ogg", "bus": &"Suit", "volume_db": -10.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 2.0, "priority": true},
	&"pack_dropped": {"file": "impactSoft_heavy_000.ogg", "bus": &"Suit", "volume_db": -12.0, "pitch_min": 0.9, "pitch_max": 1.0, "gap": 1.0},
	&"pack_recovered": {"file": "confirmation_003.ogg", "bus": &"Suit", "volume_db": -14.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.5},
	&"refill": {"file": "forceField_002.ogg", "bus": &"Suit", "volume_db": -14.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0},
	&"eat": {"file": "slime_000.ogg", "bus": &"Suit", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0},
	&"mine_hit": {"file": "impactMining_001.ogg", "bus": &"Suit", "volume_db": -16.0, "pitch_min": 0.9, "pitch_max": 1.1, "gap": 0.15},
	&"footstep": {"file": "footstep_concrete_000.ogg", "bus": &"Suit", "volume_db": -26.0, "pitch_min": 0.75, "pitch_max": 0.95, "gap": 0.12},
	&"land": {"file": "impactSoft_heavy_001.ogg", "bus": &"Suit", "volume_db": -18.0, "pitch_min": 0.9, "pitch_max": 1.0, "gap": 0.3},
	&"alarm_low_air": {"file": "error_005.ogg", "bus": &"Suit", "volume_db": -10.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.5, "priority": true},
	&"meter_warn": {"file": "bong_001.ogg", "bus": &"Suit", "volume_db": -12.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0, "priority": true},
	&"stage_riser": {"file": "spaceEngineLow_002.ogg", "bus": &"Suit", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 2.0},

	# One sting per stage, in stage order.
	&"sting_blue_sky": {"file": "jingles_STEEL02.ogg", "bus": &"Suit", "volume_db": -10.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0, "priority": true},
	&"sting_clouds": {"file": "jingles_STEEL03.ogg", "bus": &"Suit", "volume_db": -10.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0, "priority": true},
	&"sting_soft_suit": {"file": "jingles_STEEL01.ogg", "bus": &"Suit", "volume_db": -10.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0, "priority": true},
	&"sting_thaw": {"file": "jingles_STEEL14.ogg", "bus": &"Suit", "volume_db": -10.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0, "priority": true},
	&"sting_first_rain": {"file": "jingles_STEEL07.ogg", "bus": &"Suit", "volume_db": -10.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0, "priority": true},

	# UI bus, routed into Suit.
	&"ui_open": {"file": "open_001.ogg", "bus": &"UI", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.1},
	&"ui_close": {"file": "close_001.ogg", "bus": &"UI", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.1},
	&"build_select": {"file": "select_001.ogg", "bus": &"UI", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.05},
	&"rotate": {"file": "tick_002.ogg", "bus": &"UI", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.05},
	&"goal_step": {"file": "tick_004.ogg", "bus": &"UI", "volume_db": -20.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.15},
	&"goal_done": {"file": "confirmation_004.ogg", "bus": &"UI", "volume_db": -16.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 1.0},
	&"command_refused": {"file": "error_001.ogg", "bus": &"UI", "volume_db": -12.0, "pitch_min": 1.0, "pitch_max": 1.0, "gap": 0.25},
}

## Looping beds and the breath. A bed plays on its bus at `volume_db` plus its gain, 0 to 1.
const LOOPS: Dictionary = {
	&"wind_thin": {"file": "wind_thin.wav", "bus": &"Ambience", "volume_db": -20.0},
	&"wind_full": {"file": "wind_full.wav", "bus": &"Ambience", "volume_db": -20.0},
	&"rain": {"file": "rain.wav", "bus": &"Ambience", "volume_db": -20.0},
	&"rain_helmet": {"file": "rain_helmet.wav", "bus": &"Suit", "volume_db": -21.0},
	&"suit_hum": {"file": "suit_hum.wav", "bus": &"Suit", "volume_db": -26.0},
	&"machine_hum": {"file": "machine_hum.wav", "bus": &"World", "volume_db": -22.0},
	&"heater_hum": {"file": "heater_hum.wav", "bus": &"World", "volume_db": -22.0},
	&"breath": {"file": "suit_breath.wav", "bus": &"Suit", "volume_db": -22.0, "looped": false},
}

## Machine id to its loop (a LOOPS id, machine_hum when absent), pitch and a level offset against
## the loop's own level. Offsets follow power draw: 2 kW machines sit 4 dB under the 6 kW ones.
## Any id missing here uses MACHINE_VOICE_DEFAULT; the check requires every machine in data/ to
## have a row so none is left on the default by accident. Machines have no start or stop sound;
## their voices fade in and out.
const MACHINE_VOICES: Dictionary = {
	&"drill": {"pitch": 0.7, "volume_db": 0.0},
	&"smelter": {"pitch": 0.9, "volume_db": 0.0},
	&"regolith_oven": {"pitch": 0.5, "volume_db": 0.0},
	&"assembler": {"pitch": 1.15, "volume_db": -2.0},
	&"lab": {"pitch": 1.5, "volume_db": -4.0},
	&"water_pump": {"pitch": 0.8, "volume_db": 0.0},
	&"water_extractor": {"loop": &"heater_hum", "pitch": 1.0, "volume_db": -4.0},
	&"electrolyser": {"pitch": 1.3, "volume_db": 0.0},
	&"grow_box": {"loop": &"heater_hum", "pitch": 1.6, "volume_db": -4.0},
	&"dust_spreader": {"pitch": 1.1, "volume_db": -4.0},
	&"ice_vaporiser": {"pitch": 0.6, "volume_db": 0.0},
	&"air_sampler": {"pitch": 1.4, "volume_db": -2.0},
	&"chemical_plant": {"pitch": 0.85, "volume_db": 0.0},
	&"pfc_emitter": {"pitch": 1.25, "volume_db": -2.0},
}
## Machines that never hum: no working state, or they only carry things.
const MACHINE_SILENT: Array[StringName] = [&"lander", &"solar_panel", &"wind_turbine", &"battery", &"power_pole", &"crate", &"belt",
	&"inserter", &"splitter", &"pipe", &"tank"]
const MACHINE_VOICE_DEFAULT: Dictionary = {"pitch": 1.0, "volume_db": 0.0}

## Stage id to the cue its sting plays.
const STING_CUES: Dictionary = {
	&"blue_sky": &"sting_blue_sky",
	&"clouds": &"sting_clouds",
	&"soft_suit": &"sting_soft_suit",
	&"thaw": &"sting_thaw",
	&"first_rain": &"sting_first_rain",
}

## Sim event type (docs/contracts.md section 7) to the cue it plays. The blackout event also plays
## pack_dropped when it names a pack.
const EVENT_CUES: Dictionary = {
	&"built": &"machine_built",
	&"blueprint_placed": &"blueprint_placed",
	&"blueprint_progress": &"part_delivered",
	&"removed": &"machine_removed",
	&"rotated": &"machine_rotated",
	&"recipe_set": &"recipe_set",
	&"craft_queued": &"craft_queued",
	&"craft_done": &"craft_done",
	&"craft_cancelled": &"craft_cancelled",
	&"mined": &"ore_mined",
	&"dawn": &"dawn",
	&"dusk": &"dusk",
	&"research_started": &"research_started",
	&"research_done": &"research_done",
	&"meter_empty": &"meter_empty",
	&"blackout": &"blackout",
	&"pack_recovered": &"pack_recovered",
	&"goal_step_done": &"goal_step",
	&"goal_done": &"goal_done",
	&"refilled": &"refill",
	&"ate": &"eat",
}

## Sim event type to why it makes no sound.
const EVENT_SILENT: Dictionary = {
	&"mining_stopped": "The mining loop ends when Sim.mining() empties.",
	&"machine_done": "Fires many times a second in a big base; the machine hum carries it.",
	&"stage": "The stage sting and moment riser cover it.",
	&"survival_set": "Comes from Settings toggles, not from anything in the world.",
}


static func cue(cue_id: StringName) -> Dictionary:
	var row: Variant = CUES.get(cue_id)
	if row == null:
		return {}
	var d: Dictionary = row
	return d


static func loop(loop_id: StringName) -> Dictionary:
	var row: Variant = LOOPS.get(loop_id)
	if row == null:
		return {}
	var d: Dictionary = row
	return d


static func cue_path(cue_id: StringName) -> String:
	return SFX_DIR + String(cue(cue_id).get("file", ""))


static func loop_path(loop_id: StringName) -> String:
	return LOOP_DIR + String(loop(loop_id).get("file", ""))


static func machine_voice(def_id: StringName) -> Dictionary:
	var row: Variant = MACHINE_VOICES.get(def_id)
	if row == null:
		return MACHINE_VOICE_DEFAULT
	var d: Dictionary = row
	return d
