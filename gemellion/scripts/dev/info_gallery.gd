extends Control
## The information display in every state the duel uses, on one 640x360 page: skill cards at rest,
## with Alt held, with a Hold met and unmet, on cooldown and short of mana; both kits with a short
## cost; the event feed after a cascade, a cast, skull damage and an Extra turn; a Stone hover and a
## Riposte hover. With `-- --dev-shot=<absolute png path>` it goes off-screen, waits, saves the
## viewport at 2x nearest, prints SPIKE RESULT and quits.

const Hovers = preload("res://scripts/duel/hovers.gd")
const Describe = preload("res://scripts/duel/describe.gd")
const SkillCard = preload("res://scripts/ui/skill_card.gd")
const SkillButton = preload("res://scripts/ui/skill_button.gd")
const HoverPanel = preload("res://scripts/ui/hover_panel.gd")
const EventFeed = preload("res://scripts/ui/event_feed.gd")
const MenuLook = preload("res://scripts/menu/menu_look.gd")

const MASON: int = 0
const FENCER: int = 1

var _defs: Array[ClassDef] = []


func _ready() -> void:
	_defs = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	# [red, blue, green, yellow] held by each seat for each card.
	_card($WallRest, MASON, 0, [4, 0, 26, 0], [0, 0, 0, 0])
	_card($WallAlt, MASON, 0, [4, 0, 26, 0], [0, 0, 0, 0])
	var alt: SkillCard = $WallAlt
	alt.set_detail(true)
	alt.place_keys(Vector2(alt.size.x + 5, 0))
	_card($LungeMet, FENCER, 1, [21, 0, 0, 19], [0, 0, 0, 0])
	_card($LungeUnmet, FENCER, 1, [13, 0, 0, 15], [0, 0, 0, 0])
	_card($QuarryCooldown, MASON, 3, [0, 4, 10, 0], [0, 0, 0, 2])
	_card($RubbleShort, MASON, 1, [0, 1, 0, 5], [0, 0, 0, 0])
	_kit(MASON, [6, 4, 12, 6])
	_kit(FENCER, [10, 2, 4, 9])
	_feed()
	var stone: HoverPanel = $StoneHover
	stone.set_content("Stone 2", Hovers.rule_of("stone"), Hovers.mark_icon(Mark.STONE))
	var riposte: HoverPanel = $RiposteHover
	var k: Hovers.Keyword = Hovers.keyword("riposte")
	riposte.set_content("Riposte 3", k.rule, k.icon)
	var shot: String = MenuLook.dev_arg("--dev-shot=")
	if shot != "":
		MenuLook.shoot(self, shot)


## A duel view where `seat` holds `mana` and has `cooldowns`, the other seat nothing.
func _view(seat: int, mana: Array[int], cooldowns: Array[int]) -> SeatView:
	var d: Duel = Duel.new()
	d.setup(_defs, 11, GameRules.load_default())
	d.state.active = seat
	for s: int in range(2):
		d.state.seats[s].mana = PackedInt32Array([0, 0, 0, 0])
	d.state.seats[seat].mana = PackedInt32Array(mana)
	d.state.seats[seat].cooldowns = PackedInt32Array(cooldowns)
	return SeatView.build(d.state, seat, [])


func _card(card: SkillCard, seat: int, slot: int, mana: Array[int], cooldowns: Array[int]) -> void:
	var view: SeatView = _view(seat, mana, cooldowns)
	var reason: String = Hovers.closed_reason(view, seat, slot, _defs[seat], false, true)
	card.show_card(Hovers.duel_card(view, seat, slot, _defs[seat], reason))


func _kit(seat: int, mana: Array[int]) -> void:
	var held: PackedInt32Array = PackedInt32Array(mana)
	for slot: int in range(4):
		var b: SkillButton = get_node("Kit/%s%d" % ["Left" if seat == MASON else "Right", slot])
		var skill: SkillDef = _defs[seat].skill(slot)
		b.set_skill(skill.name, Hovers.skill_icon(skill), skill.cost)
		b.set_shortfall(Hovers.shortfall(skill.cost, held))
		b.closed = not Economy.can_pay(_seat_with(held), skill.cost)


func _seat_with(mana: PackedInt32Array) -> SeatData:
	var s: SeatData = SeatData.new()
	s.mana = mana
	return s


## A Mason swap that cascades (green, yellow and a line of skulls, a 4-line for the Extra turn), then a
## Fencer Lunge that Guard partly absorbs and that earns its Extra turn.
func _feed() -> void:
	var feed: EventFeed = $Feed
	var swap: Array[GameEvent] = [
		GameEvent.make(GameEvent.SWAPPED, MASON, MASON, &"swap", 0, {"a": Vector2i(2, 5), "b": Vector2i(3, 5)}),
		GameEvent.make(GameEvent.MATCHED, MASON, MASON, &"swap", 1, {"cells": [Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5)] as Array[Vector2i], "colour": Gem.GREEN, "size": 4}),
		GameEvent.make(GameEvent.MANA, MASON, MASON, &"swap", 1, {"colour": Gem.GREEN, "amount": 8, "total": 20, "lost": 0, "from": &"match"}),
		GameEvent.make(GameEvent.MATCHED, MASON, MASON, &"swap", 2, {"cells": [Vector2i(4, 7), Vector2i(5, 7), Vector2i(6, 7)] as Array[Vector2i], "colour": Gem.SKULL, "size": 3}),
		GameEvent.make(GameEvent.DAMAGE, FENCER, -1, &"swap", 2, {"amount": 3, "absorbed": 0, "hp": 57, "guard": 0, "source": &"skull"}),
		GameEvent.make(GameEvent.MATCHED, MASON, MASON, &"swap", 3, {"cells": [Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4)] as Array[Vector2i], "colour": Gem.YELLOW, "size": 3}),
		GameEvent.make(GameEvent.MANA, MASON, MASON, &"swap", 3, {"colour": Gem.YELLOW, "amount": 6, "total": 6, "lost": 0, "from": &"match"}),
		GameEvent.make(GameEvent.EXTRA_TURN, MASON, -1, &"swap", 0, {"source": &"match"}),
	]
	feed.push(Describe.rows_for(swap, _defs))
	var lunge: Array[GameEvent] = [
		GameEvent.make(GameEvent.CAST, FENCER, -1, &"lunge", 0, {"skill": &"lunge", "slot": 1, "paid": PackedInt32Array([5, 0, 0, 4])}),
		GameEvent.make(GameEvent.DAMAGE, MASON, -1, &"lunge", 0, {"amount": 6, "absorbed": 2, "hp": 64, "guard": 0, "source": &"strike"}),
		GameEvent.make(GameEvent.EXTRA_TURN, FENCER, -1, &"lunge", 0, {"source": &"rider"}),
	]
	feed.push(Describe.rows_for(lunge, _defs))
