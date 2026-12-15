extends RefCounted
## The ten UI palette colours, the gem textures and the bar tones the widgets share.
## The tones come from `tools/art/build_ui.py`, which also writes them to `assets/ui/bar_tones.json`.

const INK: Color = Color("#181425")
const PANEL: Color = Color("#262b44")
const RAISED: Color = Color("#323353")
const HOVER: Color = Color("#484a77")
const MARK: Color = Color("#3e3546")
const RULE_DIM: Color = Color("#625565")
const RULE: Color = Color("#7f708a")
const RULE_LIT: Color = Color("#9babb2")
const TEXT: Color = Color("#c7dcd0")
const BRIGHT: Color = Color("#ffffff")

## A cost the seat cannot meet: ink digits on a lit-rule box, on buttons and cards alike.
const WARN_FILL: Color = RULE_LIT
const WARN_INK: Color = INK
## Keyword rules and missing amounts, one step dimmer than the text.
const DIM_TEXT: Color = RULE_LIT
## Pack art on a closed or unmet item fades to this; the art itself is never recoloured.
const DIM_ART: Color = Color(1, 1, 1, 0.5)

const GEM_RED: Texture2D = preload("res://assets/gems/red.png")
const GEM_BLUE: Texture2D = preload("res://assets/gems/blue.png")
const GEM_GREEN: Texture2D = preload("res://assets/gems/green.png")
const GEM_YELLOW: Texture2D = preload("res://assets/gems/yellow.png")
const GEM_SKULL: Texture2D = preload("res://assets/gems/skull.png")


## Shows `tex` at its native size centred in the 16x16 box whose top-left is `box`, on whole pixels.
## A smaller sprite (the 11 px hourglass, the 9x11 padlock) is never stretched to fill the box.
static func place_icon(rect: TextureRect, tex: Texture2D, box: Vector2) -> void:
	rect.texture = tex
	if tex == null:
		return
	var w: int = tex.get_width()
	var h: int = tex.get_height()
	rect.position = box + Vector2((16 - w) >> 1, (16 - h) >> 1)
	rect.size = Vector2(w, h)


## The 16 px gem for a `Gem` id; null for NONE.
static func gem_texture(gem: int) -> Texture2D:
	match gem:
		Gem.RED:
			return GEM_RED
		Gem.BLUE:
			return GEM_BLUE
		Gem.GREEN:
			return GEM_GREEN
		Gem.YELLOW:
			return GEM_YELLOW
		Gem.SKULL:
			return GEM_SKULL
	return null


## Bar rows light, mid, mid, dark for kind 0 (HP) or a mana gem id (RED to YELLOW).
static func bar_tones(kind: int) -> Array[Color]:
	match kind:
		Gem.RED:
			return [Color("#f6757a"), Color("#ff0044"), Color("#ff0044"), Color("#a22633")]
		Gem.BLUE:
			return [Color("#75adf6"), Color("#00a9ff"), Color("#00a9ff"), Color("#2664a2")]
		Gem.GREEN:
			return [Color("#75f6aa"), Color("#00ff2f"), Color("#00ff2f"), Color("#26a251")]
		Gem.YELLOW:
			return [Color("#f6df75"), Color("#ff9800"), Color("#ff9800"), Color("#a28426")]
	return [Color("#edbcc8"), Color("#e8347f"), Color("#e8347f"), Color("#7f3454")]
