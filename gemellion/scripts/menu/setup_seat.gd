extends Control
## One seat on the setup screen: a class (stepped with the arrows or by clicking the portrait), its
## HP, affinity and four skills, and who plays it.

signal skill_hovered(slot: int, over: bool)

const Pal = preload("res://scripts/ui/pal.gd")
const SkillButton = preload("res://scripts/ui/skill_button.gd")
const Hovers = preload("res://scripts/duel/hovers.gd")
const MenuLook = preload("res://scripts/menu/menu_look.gd")

const PORTRAIT_DIR: String = "res://assets/portraits/"

## The classes the arrows walk, in order. Starts as `Session.ROSTER`.
var roster: Array[StringName] = []
var roster_index: int = 0

var _def: ClassDef = null
var _players: Array[StringName] = []

@onready var _prev: Button = $Prev
@onready var _next: Button = $Next
@onready var _hit: Control = $PortraitHit
@onready var _portrait: TextureRect = $Portrait
@onready var _name: Label = $Name
@onready var _hp: Label = $Hp
@onready var _gems: Array[TextureRect] = [$Gem0, $Gem1]
@onready var _skills: Array[SkillButton] = [$Skill0, $Skill1, $Skill2, $Skill3]
@onready var _player: OptionButton = $Player


func _ready() -> void:
	roster.assign(Session.ROSTER)
	_players = [Session.HUMAN, Session.AI, Session.RANDOM]
	_prev.pressed.connect(func() -> void: step(-1))
	_next.pressed.connect(func() -> void: step(1))
	_hit.gui_input.connect(_on_portrait_input)
	for i: int in range(_skills.size()):
		_skills[i].hovered.connect(func(over: bool) -> void: skill_hovered.emit(i, over))
	for c: Control in [_prev, _next, _player]:
		MenuLook.focus_look(c)
	_show_index(0)


## Shows the class with this id. False, with nothing changed, when it is not in the roster.
func select_class(id: StringName) -> bool:
	var i: int = roster.find(id)
	if i < 0:
		return false
	_show_index(i)
	return true


## Moves `delta` places along the roster and wraps at either end.
func step(delta: int) -> void:
	_show_index(posmod(roster_index + delta, roster.size()))


func class_id() -> StringName:
	return roster[roster_index]


## HUMAN, AI or RANDOM, from the option button.
func player() -> StringName:
	return _players[_player.selected]


func set_player(id: StringName) -> void:
	_player.select(_players.find(id))


func skill_name(slot: int) -> String:
	return _def.skill(slot).name


## The skill card for `slot`: header, the skill's text with keywords in bold, and its keywords for the
## Alt box. No seat stands behind it here, so it has no live numbers.
func card_for(slot: int) -> Hovers.Card:
	return Hovers.plain_card(_def.skill(slot), _def)


func _show_index(i: int) -> void:
	var def: ClassDef = ClassLoader.load_class(roster[i])
	if def == null:
		return
	roster_index = i
	_def = def
	_portrait.texture = load(PORTRAIT_DIR + String(def.id) + ".png")
	_name.text = def.name
	_hp.text = str(def.hp)
	for g: int in range(_gems.size()):
		_gems[g].texture = Pal.gem_texture(def.affinity[g])
	for slot: int in range(_skills.size()):
		var skill: SkillDef = def.skill(slot)
		_skills[slot].set_skill(skill.name, Hovers.skill_icon(skill), skill.cost)


func _on_portrait_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		step(1)
