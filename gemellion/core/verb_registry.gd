class_name VerbRegistry
extends RefCounted
## Maps a step's `verb` to its script in `core/verbs/` and runs it. Verb scripts have no
## class_name; each holds `static func apply(ctx: ResolveCtx, step: Dictionary) -> void`.
## Owner: task 0C. A new verb adds one line here and one file.

const VERBS: Dictionary = {
	&"convert": preload("res://core/verbs/convert.gd"),
	&"harvest": preload("res://core/verbs/harvest.gd"),
	&"shatter": preload("res://core/verbs/shatter.gd"),
	&"strike": preload("res://core/verbs/strike.gd"),
	&"guard": preload("res://core/verbs/guard.gd"),
	&"extra_turn": preload("res://core/verbs/extra_turn.gd"),
	&"daze": preload("res://core/verbs/daze.gd"),
	&"riposte": preload("res://core/verbs/riposte.gd"),
	&"reset_thaw": preload("res://core/verbs/reset_thaw.gd"),
	# Later verbs. Uncomment with the file when its task lands.
	# &"cleanse": preload("res://core/verbs/cleanse.gd"),      # R1 Sapper: Salvage
	# &"gain": preload("res://core/verbs/gain.gd"),            # R1 Sapper: Salvage
	# &"fuse_tick": preload("res://core/verbs/fuse_tick.gd"),  # R1 Sapper: Short Fuse
	# &"steal": preload("res://core/verbs/steal.gd"),          # R2 Thief: Pickpocket, passive
	# &"hex": preload("res://core/verbs/hex.gd"),              # R2 Thief: Hex
	# &"ward": preload("res://core/verbs/ward.gd"),            # R2 Thief: Slip
	# &"mend": preload("res://core/verbs/mend.gd"),            # Binder: Constrict, Unbind
	# &"fog": preload("res://core/verbs/fog.gd"),              # Seer: Fog
}


static func has_verb(id: StringName) -> bool:
	return VERBS.has(id)


## Every verb id, sorted.
static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in VERBS.keys():
		out.append(StringName(k))
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## Runs `step` (already resolved by `Riders.resolve`) through its verb. An unknown verb is a
## push_error and changes nothing.
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	var id: StringName = StringName(str(step.get("verb", "")))
	if not VERBS.has(id):
		push_error("VerbRegistry: unknown verb '%s'" % id)
		return
	var script: GDScript = VERBS[id]
	script.call(&"apply", ctx, step)
