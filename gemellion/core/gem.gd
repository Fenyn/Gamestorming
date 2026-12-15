class_name Gem
extends RefCounted
## Gem ids. A gem is an int everywhere in the core. The four mana colours are RED to YELLOW;
## a seat's mana array is indexed by `mana_index`, so mana[0] is red and mana[3] is yellow.

const NONE: int = 0
const RED: int = 1
const BLUE: int = 2
const GREEN: int = 3
const YELLOW: int = 4
const SKULL: int = 5

## Every gem a board cell can hold, in id order. Weights in `rules.json` follow this order.
const ALL: Array[int] = [RED, BLUE, GREEN, YELLOW, SKULL]
const MANA_COLOURS: Array[int] = [RED, BLUE, GREEN, YELLOW]
const MANA_COUNT: int = 4

const NAMES: Array[String] = ["none", "red", "blue", "green", "yellow", "skull"]
## Board DSL letters, by id. NONE has no letter; the DSL writes an empty cell as "..".
const LETTERS: Array[String] = ["", "R", "B", "G", "Y", "S"]


static func is_gem(g: int) -> bool:
	return g >= RED and g <= SKULL


static func is_mana(g: int) -> bool:
	return g >= RED and g <= YELLOW


## 0..3 for a mana colour, -1 for anything else.
static func mana_index(g: int) -> int:
	if is_mana(g):
		return g - RED
	return -1


static func from_mana_index(i: int) -> int:
	if i < 0 or i >= MANA_COUNT:
		return NONE
	return RED + i


## "red" -> RED. NONE for an unknown name.
static func from_name(s: String) -> int:
	var i: int = NAMES.find(s)
	if i <= 0:
		return NONE
	return i


static func name_of(g: int) -> String:
	if g < 0 or g >= NAMES.size():
		return "none"
	return NAMES[g]


## "R" -> RED. NONE for an unknown letter.
static func from_letter(c: String) -> int:
	var i: int = LETTERS.find(c)
	if i <= 0:
		return NONE
	return i


static func letter(g: int) -> String:
	if g <= 0 or g >= LETTERS.size():
		return "."
	return LETTERS[g]
