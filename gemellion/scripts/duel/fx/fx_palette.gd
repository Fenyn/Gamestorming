extends RefCounted
## Colours for drawn effects. A gem's tones are the colours of its own sprite, lightest first, without
## the ink outline: red gives #f6757a, #ff0044, #a22633, the same tones `assets/palette.json` and the
## bars use. Stone debris takes the mark and rule colours. Nothing else is used.

const Pal = preload("res://scripts/ui/pal.gd")

const OUTLINE: String = "262b44"

## Texture -> Array[Color], built once per texture.
static var _cache: Dictionary = {}


## The sprite's own colours, lightest first, without its outline.
static func tones_of(tex: Texture2D) -> Array[Color]:
	if _cache.has(tex):
		var cached: Array[Color] = _cache[tex]
		return cached
	var img: Image = Image.new()
	img.copy_from(tex.get_image())
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var out: Array[Color] = []
	var seen: Array[String] = []
	for y: int in range(img.get_height()):
		for x: int in range(img.get_width()):
			var p: Color = img.get_pixel(x, y)
			if p.a <= 0.0:
				continue
			var html: String = p.to_html(false)
			if html == OUTLINE or seen.has(html):
				continue
			seen.append(html)
			out.append(Color(p.r, p.g, p.b, 1.0))
	out.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() > b.get_luminance())
	_cache[tex] = out
	return out


## A gem's tones, lightest first. The text colour for no gem.
static func gem_tones(gem: int) -> Array[Color]:
	var tex: Texture2D = Pal.gem_texture(gem)
	if tex == null:
		return [Pal.TEXT]
	return tones_of(tex)


## Tones for a Shatter: the gem's darkest tone and the dim rule, so it reads as lost, not gained.
static func dull_tones(gem: int) -> Array[Color]:
	var t: Array[Color] = gem_tones(gem)
	return [t[t.size() - 1], Pal.RULE_DIM]


## Stone and Lock debris: the rule and mark colours.
static func debris_tones() -> Array[Color]:
	return [Pal.RULE_LIT, Pal.RULE, Pal.MARK]


static func dust_tones() -> Array[Color]:
	return [Pal.RULE_LIT, Pal.RULE]
