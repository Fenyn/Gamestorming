extends DuelPlayer
## The AI behind a seat. Owner: task G6. It has no `class_name`: load it by path,
## `load("res://ai/ai_player.gd").new(seed, profile)`.
##
## It is fair. It learns about the duel through `referee.options_for` and `referee.sim_for` only,
## so it never sees a refill past the next-gem row, and it returns one of the options it was
## offered, never a command it built.
##
## One ply. Every option gets a cheap first-wave score (`ai_board_scan.gd`). The best
## `swap_candidates` swaps, the best `anchor_candidates` anchors of each targeted skill, and every
## untargeted skill go on to a sim from `sim_for`, seeded from the player seed and the turn number:
## the option is applied and the position it leaves is scored from the acting seat's side
## (`_position`). Then the `refine` best of them, if within `refine_margin` of the best, get
## `samples` sims in all, each with its own sample seed, and score their mean; an option whose
## first sim drew no gem past the shown next-gem row and did not reshuffle needs no more, because
## no sample can change it. The highest score wins; a tie goes to the earlier option. A sure win
## ends the search at once. An earned Extra turn adds a fixed bonus instead of a deeper search.
## The same seed, profile and position give the same choice.
##
## Choices are not thread-safe on one instance: `choose` keeps per-choice numbers on the instance.
## Give each seat its own player.
##
## Playstyle is data. `profile` is laid over `data/ai/default.json`. An empty profile means the
## seat's class profile, `data/ai/<class id>.json` laid over `default.json`, or `default.json`
## alone when the class has no file. Profile keys:
## - `samples`, `refine`, `refine_margin`, `swap_candidates`, `anchor_candidates`: how much to
##   simulate.
## - `win`: a won duel; a lost one counts the same, negated.
## - `damage`, `damage_to_guard`: per enemy HP and per point of enemy Guard (up to `guard_cap`).
## - `hurt`, `guard`: per own HP and per point of own Guard (up to `guard_cap`).
## - `mana`: one mana of a colour the kit spends an average share of; `colours` scales it by colour
##   name; `mana_over` is the share one mana keeps past what the kit's costs and riders ask for;
##   `enemy_mana` scales the enemy's mana, counted against the seat.
## - `extra_turn`, `surge`: an earned Extra turn, and a Surge as a swap's first wave shows it.
## - `own_potential`, `enemy_potential`: the share of the best first-wave swap left on each board.
## - `own_skulls`, `enemy_skulls`: per skull on each board.
## - `marks_on_enemy`, `marks_on_own`, `mark_turns_on_enemy`, `mark_turns_on_own`: per mark and per
##   turn of its count, by mark name. `fuse_urgency` is divided by each own Fuse's count.
## - `statuses_on_enemy` (`daze`, `hex`) and `statuses_on_own` (`riposte`, `ward`, `daze`, `hex`):
##   per turn of the status (a Ward counts 1). Daze and the seat's own Riposte and Ward scale with
##   how close the other side is to paying for its skills.
## - `cooldown`: per own run of cooldown. `slots`: a bonus for casting from each slot, by name.

const IMPLEMENTED: bool = true

const Valuation = preload("res://ai/ai_valuation.gd")
const BoardScan = preload("res://ai/ai_board_scan.gd")

const PROFILE_DIR: String = "res://data/ai/"
const DEFAULT_PROFILE: String = "default"

var seed_value: int = 0
var profile: Dictionary = {}

# The profile in play, resolved for one class and kept.
var _resolved: Dictionary = {}
var _resolved_for: StringName = &""
var _resolved_ok: bool = false

# Per choice: the seats, the two valuations and the profile's numbers.
var _seat: int = 0
var _enemy: int = 1
var _mine: Valuation = null
var _theirs: Valuation = null
var _skull_damage: int = 1
var _win: float = 0.0
var _damage: float = 0.0
var _damage_guard: float = 0.0
var _hurt: float = 0.0
var _guard: float = 0.0
var _guard_cap: int = 0
var _extra: float = 0.0
var _own_potential: float = 0.0
var _enemy_potential: float = 0.0
var _own_skull: float = 0.0
var _enemy_skull: float = 0.0
var _fuse_urgency: float = 0.0
var _cooldown: float = 0.0
## By mark id.
var _mark_enemy: PackedFloat64Array = PackedFloat64Array()
var _mark_turns_enemy: PackedFloat64Array = PackedFloat64Array()
var _mark_own: PackedFloat64Array = PackedFloat64Array()
var _mark_turns_own: PackedFloat64Array = PackedFloat64Array()
var _daze_enemy: float = 0.0
var _hex_enemy: float = 0.0
var _riposte_own: float = 0.0
var _ward_own: float = 0.0
var _daze_own: float = 0.0
var _hex_own: float = 0.0
var _ready_enemy: float = 0.0
var _ready_enemy_hostile: float = 0.0
var _ready_own: float = 0.0
## By slot index.
var _slot_bias: PackedFloat64Array = PackedFloat64Array()
# Each board's best first-wave swap in the position the choice starts from, kept so a sim that
# leaves a board as it was skips the scan. Filled on first use.
var _own_sig: PackedInt32Array = PackedInt32Array()
var _own_victim: int = 0
var _own_pot: float = 0.0
var _own_pot_ready: bool = false
var _enemy_sig: PackedInt32Array = PackedInt32Array()
var _enemy_victim: int = 0
var _enemy_pot: float = 0.0
var _enemy_pot_ready: bool = false
var _block: Array[PackedFloat64Array] = []


func _init(player_seed: int = 0, ai_profile: Dictionary = {}) -> void:
	seed_value = player_seed
	profile = ai_profile


## One of `referee.options_for(seat)`. {} when there are no options.
func choose(referee: Referee, seat: int) -> Dictionary:
	var opts: Array[Dictionary] = referee.options_for(seat)
	if opts.is_empty():
		return {}
	if opts.size() == 1:
		return opts[0]
	# A first sim, read and never played, gives the turn number the sample seeds need.
	var probe: Duel = referee.sim_for(seat, seed_value)
	var state: DuelState = probe.state
	var prof: Dictionary = _profile_for(state.classes[seat].id)
	_prepare(state, seat, prof)
	var samples: int = maxi(1, int(prof.get("samples", 1)))
	var turn_seed: int = SeedMix.derive(seed_value, state.turn)
	var picked: PackedInt32Array = _candidates(opts, state, prof)
	var total: PackedFloat64Array = PackedFloat64Array()
	var runs: PackedInt32Array = PackedInt32Array()
	var drew: PackedByteArray = PackedByteArray()
	total.resize(opts.size())
	runs.resize(opts.size())
	drew.resize(opts.size())
	total.fill(0.0)
	runs.fill(0)
	drew.fill(0)
	var first: Array[Array] = []
	for i: int in picked:
		var sim: Duel = referee.sim_for(seat, SeedMix.derive(turn_seed, 0))
		if sim.apply(seat, opts[i]) != "":
			continue
		total[i] = _position(sim)
		runs[i] = 1
		drew[i] = 1 if _drew_hidden(sim) else 0
		if sim.winner() == seat and drew[i] == 0:
			return opts[i]
		first.append([total[i] + _cast_bias(opts[i]), i])
	if samples > 1 and not first.is_empty():
		var lead: float = -INF
		for entry: Array in first:
			var s: float = entry[0]
			lead = maxf(lead, s)
		var margin: float = _num(prof, "refine_margin")
		for i: int in _top(first, int(prof.get("refine", 0))):
			if drew[i] == 0 or total[i] + _cast_bias(opts[i]) < lead - margin:
				continue
			for k: int in range(1, samples):
				var sim: Duel = referee.sim_for(seat, SeedMix.derive(turn_seed, k))
				sim.apply(seat, opts[i])
				total[i] += _position(sim)
				runs[i] += 1
	var best: int = -1
	var best_score: float = 0.0
	for i: int in picked:
		if runs[i] == 0:
			continue
		var score: float = total[i] / float(runs[i]) + _cast_bias(opts[i])
		if best < 0 or score > best_score:
			best = i
			best_score = score
	if best < 0:
		return opts[0]
	return opts[best]


## A class's profile: `default.json` with `<class id>.json` laid over it, or `default.json` alone
## when the class has no file.
static func load_profile(class_id: StringName) -> Dictionary:
	var base: Dictionary = read_profile(DEFAULT_PROFILE)
	var id: String = String(class_id)
	if id == "" or id == DEFAULT_PROFILE or not FileAccess.file_exists(PROFILE_DIR + id + ".json"):
		return base
	return merged(base, read_profile(id))


## `data/ai/<id>.json` as written. {} with a push_error when it is missing or not a JSON object.
static func read_profile(id: String) -> Dictionary:
	var path: String = PROFILE_DIR + id + ".json"
	var text: String = FileAccess.get_file_as_string(path)
	if text == "":
		push_error("ai_player: cannot read %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ai_player: %s is not a JSON object" % path)
		return {}
	var d: Dictionary = parsed
	return d


## `base` with `over` laid on it: an object in both merges key by key; any other value in `over`
## replaces the one in `base`. Neither argument changes.
static func merged(base: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for k: Variant in over.keys():
		var v: Variant = over[k]
		var old: Variant = out.get(k, null)
		if typeof(v) == TYPE_DICTIONARY and typeof(old) == TYPE_DICTIONARY:
			out[k] = merged(old, v)
		elif typeof(v) == TYPE_DICTIONARY:
			var vd: Dictionary = v
			out[k] = vd.duplicate(true)
		elif typeof(v) == TYPE_ARRAY:
			var va: Array = v
			out[k] = va.duplicate(true)
		else:
			out[k] = v
	return out


func _profile_for(class_id: StringName) -> Dictionary:
	if _resolved_ok and _resolved_for == class_id:
		return _resolved
	if profile.is_empty():
		_resolved = load_profile(class_id)
	else:
		_resolved = merged(read_profile(DEFAULT_PROFILE), profile)
	_resolved_for = class_id
	_resolved_ok = true
	return _resolved


# --- the choice --------------------------------------------------------------------------------

func _prepare(state: DuelState, seat: int, prof: Dictionary) -> void:
	_seat = seat
	_enemy = DuelState.enemy_of(seat)
	_skull_damage = state.rules.skull_damage
	_win = _num(prof, "win")
	_damage = _num(prof, "damage")
	_damage_guard = _num(prof, "damage_to_guard")
	_hurt = _num(prof, "hurt")
	_guard = _num(prof, "guard")
	_guard_cap = int(_num(prof, "guard_cap"))
	_extra = _num(prof, "extra_turn")
	_own_potential = _num(prof, "own_potential")
	_enemy_potential = _num(prof, "enemy_potential")
	_own_skull = _num(prof, "own_skulls")
	_enemy_skull = _num(prof, "enemy_skulls")
	_fuse_urgency = _num(prof, "fuse_urgency")
	_cooldown = _num(prof, "cooldown")
	_mark_enemy = _by_mark(_group(prof, "marks_on_enemy"))
	_mark_turns_enemy = _by_mark(_group(prof, "mark_turns_on_enemy"))
	_mark_own = _by_mark(_group(prof, "marks_on_own"))
	_mark_turns_own = _by_mark(_group(prof, "mark_turns_on_own"))
	var on_enemy: Dictionary = _group(prof, "statuses_on_enemy")
	var on_own: Dictionary = _group(prof, "statuses_on_own")
	_daze_enemy = float(on_enemy.get(String(GameEvent.STATUS_DAZE), 0.0))
	_hex_enemy = float(on_enemy.get(String(GameEvent.STATUS_HEX), 0.0))
	_riposte_own = float(on_own.get(String(GameEvent.STATUS_RIPOSTE), 0.0))
	_ward_own = float(on_own.get(String(GameEvent.STATUS_WARD), 0.0))
	_daze_own = float(on_own.get(String(GameEvent.STATUS_DAZE), 0.0))
	_hex_own = float(on_own.get(String(GameEvent.STATUS_HEX), 0.0))
	var slots: Dictionary = _group(prof, "slots")
	_slot_bias = PackedFloat64Array()
	for s: StringName in SkillDef.SLOTS:
		_slot_bias.append(float(slots.get(String(s), 0.0)))
	var mana: float = _num(prof, "mana")
	var over: float = _num(prof, "mana_over")
	var surge: float = _num(prof, "surge")
	_mine = Valuation.new()
	_mine.setup(state, _seat, mana, over, _group(prof, "colours"), _damage, _extra, surge, _win)
	_theirs = Valuation.new()
	_theirs.setup(state, _enemy, mana * _num(prof, "enemy_mana"), over, {}, _hurt, _extra, surge, _win)
	_ready_enemy = _readiness(state, _enemy, false)
	_ready_enemy_hostile = _readiness(state, _enemy, true)
	_ready_own = _readiness(state, _seat, false)
	_own_sig = _sig(state.boards[_seat])
	_own_victim = _effective_hp(state.seats[_enemy])
	_own_pot_ready = false
	_enemy_sig = _sig(state.boards[_enemy])
	_enemy_victim = _effective_hp(state.seats[_seat])
	_enemy_pot_ready = false
	_block = []


## The option indices worth a sim, ascending: every option that is not a swap or an anchored cast,
## the best `swap_candidates` swaps by first-wave value, and the best `anchor_candidates` anchors
## of each anchored skill.
func _candidates(opts: Array[Dictionary], state: DuelState, prof: Dictionary) -> PackedInt32Array:
	var keep: PackedInt32Array = PackedInt32Array()
	var swaps: Array[Array] = []
	var anchored: Array[Array] = []
	for s: int in range(SkillDef.SLOTS.size()):
		anchored.append([])
	var own: BoardData = state.boards[_seat]
	var colours: PackedInt32Array = BoardScan.colours_of(own)
	var def: ClassDef = state.classes[_seat]
	var crack: float = -_mark_own[Mark.STONE]
	for i: int in range(opts.size()):
		var o: Dictionary = opts[i]
		if Commands.is_swap(o):
			var v: float = BoardScan.swap_value(own, colours, Commands.cell(o, "a"), Commands.cell(o, "b"), _mine, _fuse_urgency, crack)
			swaps.append([v, i])
		elif Commands.is_cast(o) and Commands.has_anchor(o):
			var slot: int = Commands.slot_of(o)
			var list: Array = anchored[slot]
			list.append([_anchor_score(state, def, slot, Commands.cell(o, "anchor")), i])
		else:
			keep.append(i)
	keep.append_array(_top(swaps, int(prof.get("swap_candidates", 1))))
	for list: Array in anchored:
		var typed: Array[Array] = []
		for entry: Variant in list:
			var e: Array = entry
			typed.append(e)
		keep.append_array(_top(typed, int(prof.get("anchor_candidates", 1))))
	keep.sort()
	return keep


## The indices of the `n` highest scores in `list` ([score, index] pairs), ties to the lower index.
static func _top(list: Array[Array], n: int) -> PackedInt32Array:
	var sorted: Array[Array] = list.duplicate()
	sorted.sort_custom(func(x: Array, y: Array) -> bool:
		var sx: float = x[0]
		var sy: float = y[0]
		if sx != sy:
			return sx > sy
		var ix: int = x[1]
		var iy: int = y[1]
		return ix < iy)
	var out: PackedInt32Array = PackedInt32Array()
	for k: int in range(mini(maxi(n, 0), sorted.size())):
		var idx: int = sorted[k][1]
		out.append(idx)
	return out


## A first look at a targeted cast, from its first anchored step on the board as it stands:
## marks placed on the enemy board count their weight and the enemy swaps they would stop;
## recoloured gems on the own board count the skulls and lines they make; a Harvest counts the
## gems it takes; a Shatter the enemy swaps it breaks.
func _anchor_score(state: DuelState, def: ClassDef, slot: int, anchor: Vector2i) -> float:
	var step: Dictionary = _anchored_step(def.skills[slot])
	if step.is_empty():
		return 0.0
	var on_own: bool = str(step.get("board", "")) == SkillDef.AIM_OWN
	var data: BoardData = state.boards[_seat if on_own else _enemy]
	var area: Dictionary = step.get("area", {})
	var cells: Array[Vector2i] = Areas.cells(area, anchor, data, def.pattern, 0)
	match str(step.get("verb", "")):
		"convert":
			var to: String = str(step.get("to", ""))
			var mark: int = Mark.from_name(to)
			if mark != Mark.NONE:
				return _mark_score(state, data, cells, mark, on_own)
			if on_own:
				return _recolour_score(data, cells, Gem.from_name(to))
		"harvest":
			if on_own:
				var got: float = 0.0
				for v: Vector2i in cells:
					var cell: Cell = data.at(v)
					if not cell.is_stone():
						got += _mine.gem_value[cell.gem]
				return got
		"shatter":
			if not on_own:
				var broken: float = 0.0
				for v: Vector2i in cells:
					broken += _block_values(state)[1][data.index_of(v)] * _enemy_potential
				return broken
	return 0.0


func _mark_score(state: DuelState, data: BoardData, cells: Array[Vector2i], mark: int, on_own: bool) -> float:
	var per: float = _mark_own[mark] if on_own else _mark_enemy[mark]
	var s: float = 0.0
	for v: Vector2i in cells:
		if data.mark_at(v) == mark:
			continue
		s += per
		if on_own:
			continue
		if mark == Mark.STONE:
			s += _block_values(state)[1][data.index_of(v)] * _enemy_potential
		elif mark == Mark.LOCK:
			s += _block_values(state)[0][data.index_of(v)] * _enemy_potential
	return s


## Gems in `cells` of the own board turned to `gem`: the skulls it adds and the lines that then
## stand, which clear for the caster at once.
func _recolour_score(data: BoardData, cells: Array[Vector2i], gem: int) -> float:
	var colours: PackedInt32Array = BoardScan.colours_of(data)
	var changed: PackedInt32Array = PackedInt32Array()
	for v: Vector2i in cells:
		var i: int = data.index_of(v)
		if colours[i] == Gem.NONE or colours[i] == gem:
			continue
		colours[i] = gem
		changed.append(i)
	if changed.is_empty():
		return 0.0
	var s: float = BoardScan.standing_value(colours, data.cols, data.rows, changed, _mine)
	if gem == Gem.SKULL:
		s += float(changed.size()) * _own_skull
	return s


func _block_values(state: DuelState) -> Array[PackedFloat64Array]:
	if _block.is_empty():
		_block = BoardScan.block_values(state.boards[_enemy], _theirs)
	return _block


## The skill's first step with an anchored area, the one `Areas.anchors` reads.
static func _anchored_step(skill: SkillDef) -> Dictionary:
	for st: Dictionary in skill.steps:
		var a: Variant = st.get("area", null)
		if typeof(a) != TYPE_DICTIONARY:
			continue
		var area: Dictionary = a
		if Areas.ANCHORED_KINDS.has(str(area.get("kind", ""))):
			return st
	return {}


## True when the sim put a gem past the shown next-gem row on a board (a column drew twice or more
## since `sim_for` re-seeded it) or reshuffled one: only then can another sample seed change what
## the option leaves.
static func _drew_hidden(sim: Duel) -> bool:
	for b: BoardData in sim.state.boards:
		if b.shuffle_count > 0:
			return true
		for st: GemStream in b.streams:
			if st.drawn > 1:
				return true
	return false


func _cast_bias(opt: Dictionary) -> float:
	if not Commands.is_cast(opt):
		return 0.0
	var slot: int = Commands.slot_of(opt)
	if slot < 0 or slot >= _slot_bias.size():
		return 0.0
	return _slot_bias[slot]


# --- the position an option leaves ------------------------------------------------------------

## The position in `sim` after the acting seat's option, from that seat's side. A won duel is
## `win` and a lost one `-win`; otherwise a weighted sum of HP, Guard, mana, statuses, cooldowns,
## an earned Extra turn, marks and skulls on both boards, and the best swap left on each board.
func _position(sim: Duel) -> float:
	var st: DuelState = sim.state
	if st.over and st.winner == _seat:
		return _win
	if st.over and st.winner == _enemy:
		return -_win
	var me: SeatData = st.seats[_seat]
	var en: SeatData = st.seats[_enemy]
	var v: float = float(me.hp) * _hurt + float(mini(me.guard, _guard_cap)) * _guard
	v -= float(en.hp) * _damage + float(mini(en.guard, _guard_cap)) * _damage_guard
	v += _mine.mana_value(me.mana) - _theirs.mana_value(en.mana)
	v += float(en.daze_turns) * _daze_enemy * _ready_enemy + float(en.hex_turns) * _hex_enemy
	v += float(me.riposte_turns) * _riposte_own * _ready_enemy_hostile
	if me.ward:
		v += _ward_own * _ready_enemy_hostile
	v += float(me.daze_turns) * _daze_own * _ready_own + float(me.hex_turns) * _hex_own
	for turns: int in me.cooldowns:
		v -= float(turns) * _cooldown
	if st.active == _seat and not st.over:
		v += _extra
	var own: BoardData = st.boards[_seat]
	var their: BoardData = st.boards[_enemy]
	v += _board_terms(own, _mark_own, _mark_turns_own, _fuse_urgency, _own_skull)
	v += _board_terms(their, _mark_enemy, _mark_turns_enemy, 0.0, -_enemy_skull)
	v += _own_best(own, en) * _own_potential
	v -= _enemy_best(their, me) * _enemy_potential
	return v


## The seat's best first-wave swap on `own`, lethal against `victim` as it stands now.
func _own_best(own: BoardData, victim: SeatData) -> float:
	var hp: int = _effective_hp(victim)
	var sig: PackedInt32Array = _sig(own)
	var start: bool = sig == _own_sig and hp == _own_victim
	if start and _own_pot_ready:
		return _own_pot
	_mine.set_victim(victim.hp, victim.guard, _skull_damage)
	var best: float = BoardScan.best_swap(own, _mine)
	if start:
		_own_pot = best
		_own_pot_ready = true
	return best


## The enemy's best first-wave swap on its board, as a threat to `victim` (the acting seat).
func _enemy_best(their: BoardData, victim: SeatData) -> float:
	var hp: int = _effective_hp(victim)
	var sig: PackedInt32Array = _sig(their)
	var start: bool = sig == _enemy_sig and hp == _enemy_victim
	if start and _enemy_pot_ready:
		return _enemy_pot
	_theirs.set_victim(victim.hp, victim.guard, _skull_damage)
	var best: float = BoardScan.best_swap(their, _theirs)
	if start:
		_enemy_pot = best
		_enemy_pot_ready = true
	return best


## Marks by weight and by turns left, minus `urgency` over each Fuse's count, plus `skull_w` per
## skull a match can take.
static func _board_terms(data: BoardData, per_mark: PackedFloat64Array, per_turn: PackedFloat64Array, urgency: float, skull_w: float) -> float:
	var v: float = 0.0
	for cell: Cell in data.cells:
		if cell.mark != Mark.NONE:
			v += per_mark[cell.mark] + per_turn[cell.mark] * float(cell.turns)
			if cell.mark == Mark.FUSE:
				v -= urgency / float(maxi(cell.turns, 1))
		if cell.gem == Gem.SKULL and cell.mark != Mark.STONE:
			v += skull_w
	return v


## Every cell's gem and mark, for telling whether a board changed.
static func _sig(data: BoardData) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(data.size())
	for i: int in range(data.size()):
		var cell: Cell = data.cells[i]
		out[i] = cell.gem * 8 + cell.mark
	return out


static func _effective_hp(seat: SeatData) -> int:
	return seat.hp + seat.guard


## How close `who` is to paying for its skills (only those aimed at the enemy when
## `hostile_only`): the sum over skills of (mana held toward the cost / cost) squared.
static func _readiness(state: DuelState, who: int, hostile_only: bool) -> float:
	var def: ClassDef = state.classes[who]
	var data: SeatData = state.seats[who]
	var sum: float = 0.0
	for skill: SkillDef in def.skills:
		if hostile_only and not skill.hostile:
			continue
		var need: int = 0
		var have: int = 0
		for i: int in range(Gem.MANA_COUNT):
			need += skill.cost[i]
			have += mini(data.mana[i], skill.cost[i])
		var r: float = 1.0 if need == 0 else float(have) / float(need)
		sum += r * r
	return sum


static func _num(d: Dictionary, key: String) -> float:
	return float(d.get(key, 0.0))


static func _group(d: Dictionary, key: String) -> Dictionary:
	var g: Variant = d.get(key, {})
	if typeof(g) != TYPE_DICTIONARY:
		return {}
	var out: Dictionary = g
	return out


## A weight per mark id, read by mark name.
static func _by_mark(d: Dictionary) -> PackedFloat64Array:
	var out: PackedFloat64Array = PackedFloat64Array()
	for m: int in range(Mark.NAMES.size()):
		out.append(float(d.get(Mark.NAMES[m], 0.0)) if m != Mark.NONE else 0.0)
	return out
