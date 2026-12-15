extends Node

## Every sim event, in order, as docs/contracts.md section 7 lists them.
signal sim_event(event: Dictionary)

## The HUD or a screen asks build mode to hold `def_id`. An empty id clears the hand.
signal build_select_requested(def_id: StringName)
## Build mode now holds `def_id` at `rotation` (0 to 3). An empty id means nothing is held.
signal build_selection_changed(def_id: StringName, rotation: int)
## A command the player gave was refused. `error` is the sim's error code; `detail` is the sim's
## whole answer (a fluid_mix refusal carries `fluids`, a needs_stage one `stage`), or {} for a
## refusal that has none.
signal command_refused(error: StringName, detail: Dictionary)
## The player pressed interact on a built machine or the lander.
signal machine_open_requested(id: int)
## What the crosshair is on. Keys: kind ("none", "machine", "blueprint", "deposit", "pack"), then
## id and def for a machine or blueprint, item for a deposit, pack for a dropped pack.
signal look_target_changed(info: Dictionary)
## A screen that needs the mouse opened (true) or the last one closed (false).
signal modal_changed(open: bool)
## A stage's moment begins in the world. The planet view sends it once for every stage that fires,
## after holding a daylight moment until the sun is up. The stage banner, the visor and sound
## follow these two signals. Nothing is sent for stages already fired when a game loads.
signal stage_moment_started(stage_id: StringName)
signal stage_moment_finished(stage_id: StringName)
## The beat inside a stage's moment where its sound sting lands. Sent once per moment by whoever
## plays it (the planet view for moment nodes, the visor for Soft suit).
signal stage_sting(stage_id: StringName)
