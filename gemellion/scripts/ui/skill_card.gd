extends Control
## The skill card. Header: icon, name in bold, a chip for a closed reason, cost pips (a colour the
## seat lacks shows its cost on a warning box and the missing amount after it). Body: the skill's
## own text with keywords in bold. Footer: up to three outcome chips for a cast made now, and the Alt
## keycap. `set_detail(true)` (Alt held) shows the keyword box, one row per keyword: icon, name in
## bold, rule in the dimmer colour. The parent places that box with `place_keys`. The width is
## `card_width`; the height follows the content and is set by `show_card`.

const Pal = preload("res://scripts/ui/pal.gd")
const Hovers = preload("res://scripts/duel/hovers.gd")
const PatternIcon = preload("res://scripts/ui/pattern_icon.gd")

const FONT: Font = preload("res://assets/fonts/PixeloidSans.ttf")
const FONT_BOLD: Font = preload("res://assets/fonts/PixeloidSans-Bold.ttf")
const SIZE: int = 9
const LINE: int = 10
const PAD: int = 6
const NAME_X: int = 26
const TEXT_TOP: int = 24
const GAP: int = 4
const CHIP_GAP: int = 8
const PIP_GAP: int = 5
const BOTTOM: int = 5
const KEYS_PAD: int = 6
const KEY_TEXT_X: int = 20
const KEY_GAP: int = 4

@export var card_width: int = 206
@export var keys_width: int = 200

## True while the keyword box shows (Alt held).
var detail: bool = false

var _card: Hovers.Card = null
var _keys_count: int = 0

@onready var _frame: Control = $Frame
@onready var _shadow: Control = $Shadow
@onready var _icon: TextureRect = $Icon
@onready var _name: Label = $Name
@onready var _reason: Control = $Reason
@onready var _reason_fill: ColorRect = $Reason/Fill
@onready var _reason_text: Label = $Reason/Text
@onready var _pips: Array[Control] = [$Pip0, $Pip1, $Pip2, $Pip3]
@onready var _text: RichTextLabel = $Text
@onready var _outs: Array[Control] = [$Out0, $Out1, $Out2]
@onready var _hint: Control = $Hint
@onready var _keys: Control = $Keys
@onready var _rows: Array[Control] = [$Keys/Row0, $Keys/Row1, $Keys/Row2, $Keys/Row3, $Keys/Row4, $Keys/Row5]


func _ready() -> void:
	var spacing: int = LINE - int(FONT.get_height(SIZE))
	_text.add_theme_constant_override("line_separation", spacing)
	for row: Control in _rows:
		var t: RichTextLabel = row.get_node("Text")
		t.add_theme_constant_override("line_separation", spacing)
	_keys.visible = false


func show_card(card: Hovers.Card) -> void:
	_card = card
	Pal.place_icon(_icon, card.icon, Vector2(PAD, 5))
	_name.text = card.name
	_text.size.x = card_width - 2 * PAD
	_text.text = card.bbcode
	var y: int = TEXT_TOP
	var header_end: int = _layout_pips(card)
	_layout_reason(card.reason, header_end)
	if _reason.visible and _reason.position.y >= TEXT_TOP:
		y += LINE + GAP
	_text.position = Vector2(PAD, y)
	var lines: int = maxi(1, int(round(float(_text.get_content_height()) / float(LINE))))
	_text.size.y = lines * LINE
	var last_line_y: int = y + (lines - 1) * LINE
	y += lines * LINE
	var footer: bool = _layout_outcomes(card.outcomes, y + GAP)
	_hint.visible = not card.keywords.is_empty()
	var hint_x: int = card_width - PAD - int(_hint.size.x)
	if footer:
		_hint.position = Vector2(hint_x, y + GAP + 2)
		y += GAP + 16
	elif _hint.visible and PAD + _last_line_width() + CHIP_GAP <= hint_x:
		_hint.position = Vector2(hint_x, last_line_y - 1)
	elif _hint.visible:
		_hint.position = Vector2(hint_x, y + 2)
		y += 14
	custom_minimum_size = Vector2(card_width, y + BOTTOM)
	size = custom_minimum_size
	_frame.size = size
	_shadow.size = size
	_fill_keys(card)


## Shows or hides the keyword box. Nothing shows for a card with no keywords.
func set_detail(on: bool) -> void:
	detail = on
	_keys.visible = on and _keys_count > 0


func keys_size() -> Vector2:
	return _keys.size


## Puts the keyword box at `at`, in this card's coordinates.
func place_keys(at: Vector2) -> void:
	_keys.position = at


# --- what the card shows, for tests and the gallery -------------------------------------------

func reason_text() -> String:
	return _reason_text.text if _reason.visible else ""


func outcome_count() -> int:
	var n: int = 0
	for o: Control in _outs:
		if o.visible:
			n += 1
	return n


## The bold value of outcome chip `i`: a number, or "Extra turn".
func outcome_value(i: int) -> String:
	var l: Label = _outs[i].get_node("Value")
	return l.text


## True when chip `i` shows in the bright colour (a Hold that is met, or any number).
func outcome_lit(i: int) -> bool:
	var l: Label = _outs[i].get_node("Value")
	return l.get_theme_color("font_color") == Pal.BRIGHT


## The missing amount beside chip `i` ("-4"), or "" when nothing is missing.
func outcome_missing(i: int) -> String:
	var l: Label = _outs[i].get_node("Miss")
	return l.text if l.visible else ""


## For each cost pip shown, left to right: [gem id, cost, warned, missing text].
func pips_shown() -> Array[Array]:
	var out: Array[Array] = []
	for pip: Control in _pips:
		if not pip.visible:
			continue
		var value: Label = pip.get_node("Value")
		var warn: Control = pip.get_node("Warn")
		var miss: Label = pip.get_node("Miss")
		out.append([int(pip.get_meta("gem", Gem.NONE)), int(value.text), warn.visible, miss.text if miss.visible else ""])
	return out


func keys_visible() -> bool:
	return _keys.visible


## The keyword rows' names, top to bottom.
func key_names() -> Array[String]:
	var out: Array[String] = []
	if _card == null:
		return out
	for i: int in range(mini(_card.keywords.size(), _rows.size())):
		out.append(_card.keywords[i].name)
	return out


func body_text() -> String:
	return _text.get_parsed_text()


# --- layout ------------------------------------------------------------------------------------

## Right-aligned cost pips, larger cost first and on a tie the higher gem id first. Returns the x
## where the pips start.
func _layout_pips(card: Hovers.Card) -> int:
	var order: Array[int] = []
	for i: int in range(card.cost.size()):
		if card.cost[i] > 0:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if card.cost[a] != card.cost[b]:
			return card.cost[a] > card.cost[b]
		return a > b)
	var widths: Array[int] = []
	var total: int = 0
	for slot: int in range(_pips.size()):
		var pip: Control = _pips[slot]
		pip.visible = slot < order.size()
		if not pip.visible:
			continue
		var i: int = order[slot]
		var gem: int = Gem.from_mana_index(i)
		pip.set_meta("gem", gem)
		var gem_icon: TextureRect = pip.get_node("Gem")
		gem_icon.texture = Pal.gem_texture(gem)
		var value: Label = pip.get_node("Value")
		var warn: ColorRect = pip.get_node("Warn")
		var miss: Label = pip.get_node("Miss")
		var short: int = card.missing[i] if i < card.missing.size() else 0
		value.text = str(card.cost[i])
		var vw: int = _width(value.text, FONT_BOLD)
		value.position = Vector2(17, 4)
		warn.visible = short > 0
		warn.position = Vector2(16, 3)
		warn.size = Vector2(vw + 2, 11)
		value.add_theme_color_override("font_color", Pal.WARN_INK if short > 0 else Pal.TEXT)
		miss.visible = short > 0
		miss.text = "-%d" % short
		miss.position = Vector2(17 + vw + 3, 4)
		var w: int = 17 + vw + (3 + _width(miss.text, FONT) if short > 0 else 0)
		widths.append(w)
		total += w
	total += PIP_GAP * maxi(widths.size() - 1, 0)
	var x: int = card_width - PAD - total
	var start: int = x
	var k: int = 0
	for pip: Control in _pips:
		if not pip.visible:
			continue
		pip.position = Vector2(x, 5)
		x += widths[k] + PIP_GAP
		k += 1
	return start


## The closed-reason chip sits after the name when it fits before the pips, else on its own line
## under the header.
func _layout_reason(reason: String, pips_x: int) -> void:
	_reason.visible = reason != ""
	if reason == "":
		return
	_reason_text.text = reason
	var w: int = _width(reason, FONT) + 6
	_reason_fill.size = Vector2(w, 12)
	_reason_text.position = Vector2(3, 1)
	_reason.size = Vector2(w, 12)
	var x: int = NAME_X + _width(_name.text, FONT_BOLD) + 6
	if x + w + 4 <= pips_x:
		_reason.position = Vector2(x, 7)
	else:
		_reason.position = Vector2(NAME_X, TEXT_TOP - 1)


## Up to three chips from the left of the footer row at `y`. False when there are none.
func _layout_outcomes(outcomes: Array[Hovers.Outcome], y: int) -> bool:
	var x: int = PAD
	for i: int in range(_outs.size()):
		var chip: Control = _outs[i]
		chip.visible = i < outcomes.size()
		if not chip.visible:
			continue
		var o: Hovers.Outcome = outcomes[i]
		var icon: TextureRect = chip.get_node("Icon")
		var value: Label = chip.get_node("Value")
		var gem: TextureRect = chip.get_node("Gem")
		var miss: Label = chip.get_node("Miss")
		Pal.place_icon(icon, o.icon, Vector2.ZERO)
		icon.modulate = Color.WHITE if o.lit else Pal.DIM_ART
		value.text = o.value
		value.add_theme_color_override("font_color", Pal.BRIGHT if o.lit else Pal.RULE)
		value.position = Vector2(18, 4)
		var w: int = 18 + _width(o.value, FONT_BOLD)
		gem.visible = o.gem != Gem.NONE and o.missing > 0
		miss.visible = gem.visible
		if gem.visible:
			gem.texture = Pal.gem_texture(o.gem)
			gem.modulate = Pal.DIM_ART
			gem.position = Vector2(w + 3, 0)
			miss.text = "-%d" % o.missing
			miss.position = Vector2(w + 3 + 17, 4)
			w += 3 + 17 + _width(miss.text, FONT)
		chip.position = Vector2(x, y)
		chip.size = Vector2(w, 16)
		x += w + CHIP_GAP
	return not outcomes.is_empty()


func _fill_keys(card: Hovers.Card) -> void:
	_keys_count = mini(card.keywords.size(), _rows.size())
	var y: int = KEYS_PAD
	var text_w: int = keys_width - 2 * KEYS_PAD - KEY_TEXT_X
	for i: int in range(_rows.size()):
		var row: Control = _rows[i]
		row.visible = i < _keys_count
		if not row.visible:
			continue
		var k: Hovers.Keyword = card.keywords[i]
		var icon: TextureRect = row.get_node("Icon")
		var diagram: PatternIcon = row.get_node("Diagram")
		var text: RichTextLabel = row.get_node("Text")
		icon.visible = not k.diagram
		Pal.place_icon(icon, k.icon, Vector2.ZERO)
		diagram.visible = k.diagram
		diagram.pattern = card.pattern if k.diagram else {}
		text.size.x = text_w
		text.text = "[b]%s[/b] [color=#%s]%s[/color]" % [k.name.replace("[", "[lb]"), Pal.DIM_TEXT.to_html(false), k.rule.replace("[", "[lb]")]
		var lines: int = maxi(1, int(round(float(text.get_content_height()) / float(LINE))))
		text.size.y = lines * LINE
		text.position = Vector2(KEY_TEXT_X, 3)
		var h: int = maxi(16, 3 + lines * LINE)
		row.position = Vector2(KEYS_PAD, y)
		row.size = Vector2(keys_width - 2 * KEYS_PAD, h)
		y += h + KEY_GAP
	_keys.size = Vector2(keys_width, y - KEY_GAP + KEYS_PAD)
	var frame: Control = _keys.get_node("Frame")
	var shadow: Control = _keys.get_node("Shadow")
	frame.size = _keys.size
	shadow.size = _keys.size
	_keys.visible = detail and _keys_count > 0


func _last_line_width() -> int:
	var n: int = _text.get_line_count()
	if n <= 0:
		return 0
	return _text.get_line_width(n - 1)


func _width(s: String, font: Font) -> int:
	return int(font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x)
