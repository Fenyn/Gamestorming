extends RefCounted
## Plays one duel through a `Referee` with two `DuelPlayer`s and returns a plain Dictionary of facts
## (see `blank` for the keys). Facts come from the events `Referee.take_updates` hands out; the
## engine is never read. No class_name: load it by path.
##
## Enemy-board changes (pillar 2): for the seat whose turn it is (the seat of the last `turn_start`),
## one change per cell of these events when the event's board is the other seat's board:
##   mark_placed (1 cell), mark_changed (1 cell), converted (every cell in `cells`),
##   removed with reason shatter or blast (every cell in `cells`).
## The cause then decides the bucket: a skill id counts for "skill", `passive` for "passive", and
## anything else (`swap`, `tick`, empty) for "other". Matches, cracks and falls on the enemy board are
## not counted. Changes on the seat's own board (Riposte reflections, its own Fuse blasts) are not
## counted either.

const PLAYER_SALT: int = 4100
## The turn limit is 300 turns, so no duel needs more commands than this.
const MAX_COMMANDS: int = 400
const SOURCES: Array[String] = ["skull", "strike", "blast"]
const SLOTS: int = 4
const AI_SCRIPT: String = "res://ai/ai_player.gd"
const AI_PROFILE_DIR: String = "res://data/ai/"


static func blank(seed_value: int, class_ids: Array[StringName], kinds: Array[String]) -> Dictionary:
	var ids: Array = [String(class_ids[0]), String(class_ids[1])]
	var k: Array = [kinds[0], kinds[1]]
	return {
		"seed": seed_value,
		"classes": ids,
		"kinds": k,
		"skill_ids": [[], []],
		"first": -1,
		"winner": -1,
		"reason": "",
		"turns": 0,
		"turns_by_seat": [0, 0],
		"runs_by_seat": [0, 0],
		"casts": [0, 0],
		"swaps": [0, 0],
		"passes": [0, 0],
		"slot_casts": [[0, 0, 0, 0], [0, 0, 0, 0]],
		"extras": [0, 0],
		"surges": [0, 0],
		"damage": [{"skull": 0, "strike": 0, "blast": 0}, {"skull": 0, "strike": 0, "blast": 0}],
		"hp": [0, 0],
		"changes": [{"skill": 0, "passive": 0, "other": 0}, {"skill": 0, "passive": 0, "other": 0}],
		"error": "",
	}


static func play(class_ids: Array[StringName], seed_value: int, kinds: Array[String]) -> Dictionary:
	var facts: Dictionary = blank(seed_value, class_ids, kinds)
	var players: Array[DuelPlayer] = []
	for s: int in range(2):
		var def: ClassDef = ClassLoader.load_class(class_ids[s])
		if def == null:
			facts["error"] = "class %s did not load" % class_ids[s]
			return facts
		var hp: Array = facts["hp"]
		hp[s] = def.hp
		var ids: Array = (facts["skill_ids"] as Array)[s]
		for sk: SkillDef in def.skills:
			ids.append(String(sk.id))
		var p: DuelPlayer = make_player(kinds[s], SeedMix.derive(seed_value, PLAYER_SALT + s), class_ids[s])
		if p == null:
			facts["error"] = "unknown player kind '%s'" % kinds[s]
			return facts
		players.append(p)

	var ref: Referee = Referee.new()
	ref.setup(class_ids, seed_value)
	var actor: int = -1
	actor = fold(facts, _drain(ref), actor)
	var commands: int = 0
	while not ref.is_over():
		if commands >= MAX_COMMANDS:
			facts["error"] = "no end after %d commands" % commands
			return facts
		var seat: int = ref.active_seat()
		var pick: Dictionary = players[seat].choose(ref, seat)
		if pick.is_empty():
			facts["error"] = "no option for seat %d at command %d" % [seat, commands]
			return facts
		var why: String = ref.submit(seat, pick)
		if why != "":
			facts["error"] = "an offered option was refused at command %d: %s" % [commands, why]
			return facts
		commands += 1
		actor = fold(facts, _drain(ref), actor)
	facts["winner"] = ref.winner()
	var tbs: Array = facts["turns_by_seat"]
	facts["turns"] = int(tbs[0]) + int(tbs[1])
	if str(facts["reason"]) == "":
		facts["error"] = "the duel ended with no duel_over event"
	return facts


static func make_player(kind: String, player_seed: int, class_id: StringName) -> DuelPlayer:
	if kind == "random":
		return RandomPlayer.new(player_seed)
	if kind == "ai":
		var profile: Dictionary = {}
		var path: String = AI_PROFILE_DIR + String(class_id) + ".json"
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if typeof(parsed) == TYPE_DICTIONARY:
				profile = parsed
		var script: GDScript = load(AI_SCRIPT)
		var made: Variant = script.new(player_seed, profile)
		return made as DuelPlayer
	return null


## Both seats get every event, so one queue is read and the other emptied.
static func _drain(ref: Referee) -> Array[GameEvent]:
	var events: Array[GameEvent] = ref.take_updates(0)
	ref.take_updates(1)
	return events


## Folds `events` into `facts`; `actor` is the seat whose turn it is when the list starts (-1 before
## the first turn). Returns the seat whose turn it is at the end.
static func fold(facts: Dictionary, events: Array[GameEvent], actor: int) -> int:
	for e: GameEvent in events:
		var s: int = e.seat
		match e.type:
			GameEvent.TURN_START:
				actor = s
				_bump(facts["turns_by_seat"], s, 1)
				if not bool(e.data.get("extra", false)):
					_bump(facts["runs_by_seat"], s, 1)
				if int(facts["first"]) == -1:
					facts["first"] = s
			GameEvent.CAST:
				_bump(facts["casts"], s, 1)
				var slots: Array = (facts["slot_casts"] as Array)[s]
				var slot: int = int(e.data["slot"])
				while slots.size() <= slot:
					slots.append(0)
				slots[slot] = int(slots[slot]) + 1
			GameEvent.SWAPPED:
				_bump(facts["swaps"], s, 1)
			GameEvent.PASSED:
				_bump(facts["passes"], s, 1)
			GameEvent.EXTRA_TURN:
				_bump(facts["extras"], s, 1)
			GameEvent.SURGE:
				_bump(facts["surges"], s, 1)
			GameEvent.DAMAGE:
				var dealt: Dictionary = (facts["damage"] as Array)[1 - s]
				var src: String = str(e.data["source"])
				dealt[src] = int(dealt.get(src, 0)) + int(e.data["amount"])
				(facts["hp"] as Array)[s] = int(e.data["hp"])
			GameEvent.MEND:
				(facts["hp"] as Array)[s] = int(e.data["total"])
			GameEvent.DUEL_OVER:
				facts["reason"] = str(e.data["reason"])
			GameEvent.MARK_PLACED, GameEvent.MARK_CHANGED:
				_count_change(facts, actor, e, 1)
			GameEvent.CONVERTED:
				_count_change(facts, actor, e, (e.data["cells"] as Array).size())
			GameEvent.REMOVED:
				var why: StringName = StringName(str(e.data["reason"]))
				if why == GameEvent.REMOVED_SHATTER or why == GameEvent.REMOVED_BLAST:
					_count_change(facts, actor, e, (e.data["cells"] as Array).size())
	return actor


static func _bump(list: Array, index: int, by: int) -> void:
	list[index] = int(list[index]) + by


static func _count_change(facts: Dictionary, actor: int, e: GameEvent, cells: int) -> void:
	if actor < 0 or e.board != 1 - actor:
		return
	var bucket: String = "other"
	if e.cause == GameEvent.CAUSE_PASSIVE:
		bucket = "passive"
	elif e.cause != &"" and e.cause != GameEvent.CAUSE_SWAP and e.cause != GameEvent.CAUSE_TICK:
		bucket = "skill"
	var mine: Dictionary = (facts["changes"] as Array)[actor]
	mine[bucket] = int(mine[bucket]) + cells
