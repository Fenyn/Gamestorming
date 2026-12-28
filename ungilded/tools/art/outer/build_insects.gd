extends SceneTree
## Draws the insects of the outside maps from rows of palette letters, and makes the hum of the bee tree by sums of sines.
##   Godot --headless --path . -s tools/art/outer/build_insects.gd
## Writes assets/sprites/wildlife/insects/*.res and assets/audio/sfx/bees_hum.res. "." is clear; no colour is outside INK. f and h are the see-through glow of the firefly.

const OUT := "res://assets/sprites/wildlife/insects/"
const INK := {
	"k": "2a2026", "b": "4a3438",
	"W": "f4eee0", "w": "d2c8bc",
	"O": "e08a3c", "o": "b45a2c",
	"B": "8a9ae0", "v": "565ca6",
	"Y": "ecb648", "y": "a8702c",
	"T": "5ab8b0", "t": "2f7884", "g": "c4dcd8",
	"G": "fffbc0", "F": "f0e060", "f": "c8dc3c70", "h": "a8c83030",
}
## Wings open, half shut, shut, half shut. U and u are the wing's light and dark.
const BUTTERFLY := [
	["UU...UU", "UUu.uUU", "UUukuUU", ".uuku..", ".UukuU.", ".Uu.uU."],
	[".U...U.", ".Uu.uU.", ".UukuU.", "..uku..", "..UkU..", "..u.u.."],
	["..UU...", "..UU...", "..Uuk..", "..uuk..", "...Uk..", "......."],
	[".U...U.", ".Uu.uU.", ".UukuU.", "..uku..", "..UkU..", "..u.u.."],
]
const BEE := [["g.g..", ".gg..", "kYkYk", ".yky."], [".....", "gggg.", "kYkYk", ".yky."]]
const FLY := [["g.", "kb"], ["..", "kb"]]
## It looks to +X: the long tail behind, two pairs of wings.
const DRAGONFLY := [
	["......g.g...", "......gg.g..", ".......ggg..", "tTtTtTtTTTk.", "........tkkk", "........g.g."],
	["............", "............", ".....g..g...", "tTtTtTtTTTk.", "....g..g.kkk", "............"],
]
const FIREFLY := [[".hhh.", "hfFfh", "hFGFh", "hfFfh", ".hhh."]]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for look in [["butterfly_white", "W", "w"], ["butterfly_orange", "O", "o"], ["butterfly_blue", "B", "v"]]:
		draw(look[0], BUTTERFLY.map(func(f): return f.map(func(row): return row.replace("U", look[1]).replace("u", look[2]))))
	draw("bee", BEE)
	draw("fly", FLY)
	draw("dragonfly", DRAGONFLY)
	draw("firefly", FIREFLY)
	hum()
	quit()


func draw(name: String, frames: Array) -> void:
	var wide: int = frames[0][0].length()
	var high: int = frames[0].size()
	var image := Image.create_empty(wide * frames.size(), high, false, Image.FORMAT_RGBA8)
	for f in frames.size():
		for y in high:
			assert(frames[f][y].length() == wide, name)
			for x in wide:
				var letter: String = frames[f][y][x]
				if letter != ".":
					image.set_pixel(f * wide + x, y, Color.html(INK[letter]))
	ResourceSaver.save(ImageTexture.create_from_image(image), OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print("SHOT ", name, " ", image.get_size())


## Nine wings, each a few sines with a slow swell. Every rate is a whole number of turns in the length, so it loops without a click.
func hum() -> void:
	var rate := 22050
	var seconds := 5
	var count := rate * seconds
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 77
	var sum := PackedFloat32Array()
	sum.resize(count)
	for bee in 9:
		var pitch := rnd.randi_range(172, 236) * seconds
		var sway := rnd.randi_range(1, 4)
		var swell := rnd.randi_range(1, 3)
		var part := rnd.randf()
		for i in count:
			var t := float(i) / count
			var turn := TAU * (pitch * t + part) + 9.0 * sin(TAU * (sway * t + part))
			var loud := 0.55 + 0.45 * sin(TAU * (swell * t + part * 3.0))
			sum[i] += loud * (sin(turn) + 0.5 * sin(turn * 2.0) + 0.22 * sin(turn * 3.0) + 0.08 * sin(turn * 5.0))
	var top := 0.0
	for v in sum:
		top = maxf(top, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(sum[i] / top * 20000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	ResourceSaver.save(wav, "res://assets/audio/sfx/bees_hum.res", ResourceSaver.FLAG_COMPRESS)
	print("SHOT hum ", top)
