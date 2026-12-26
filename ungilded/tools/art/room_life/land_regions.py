"""Regions of the room atlas for the crypt, the tomb and the rooms out of doors. draw_atlas.py calls paint_all."""
import math

FIGURE = """....hhh.....
...hhhhh....
...hhsss....
...hhss.....
...hhgg.....
....ss...gg.
..sssssssgg.
..ssss...gg.
..s.ss......
..s.ss......
..s.llll....
....lllll...
....lllll...
....ll.ll...
....ss..ss..
....ss..ss..
....s...s...
....ss..ss..""".split()
KING = """.....ggg............
....gggggg..........
....gbbbbg..........
....gbxxxb..........
....gbxxxxb.........
....gbbxxb..........
....gbbggg..........
...ggggggg..........
..ssssssssss....g...
..sss.sss.ssss..g...
..ss..sss...ssssg...
..ss..sss.......g...
..sss.lll.......g...
...sssllllllll..g...
..gg.llllllllll.g...
..gggggggggglll.g...
..ggbbbbbbgg.ss.g...
..gg......gg.ss.g...
..gg......gg.ss.g...
..gg......gg.ssss...
..gggggggggggggggg..""".split()
PAINTS = {"h": ("soot", 1), "s": ("clay", 3), "l": ("linen", 2), "g": ("gold", 2), "b": ("paintblue", 1), "x": ("linen", 1)}


def paint_all(paint, n2, n4, n8, n16):
    paint("linen", 64, 32, lambda x, y: ("linen", .8 + n8(x, y) * 2 + (y % 5 == 0) * -.7))
    paint("gilt", 64, 32, lambda x, y: ("gold", .7 + n8(x, y) * 2 + n2(x, y) * .8))
    paint("paint_red", 16, 16, lambda x, y: ("dye", 1 + n4(x, y) * 2))
    paint("paint_blue", 16, 16, lambda x, y: ("paintblue", n4(x, y) * 3))
    paint("salt", 64, 32, lambda x, y: ("salt", 1 + n8(x, y) * 2 + n2(x, y) * .8))
    paint("sand", 96, 64, lambda x, y: ("sand", .7 + n8(x, y) * 1.8 + n2(x, y) * .7))
    paint("bale", 64, 48, lambda x, y: ("gold", 1 + n4(x, y)) if y % 16 in (2, 13) else ("paintblue", n4(x, y) * 2) if y % 16 in (6, 7, 8) and (x + y) % 8 < 5 else ("dye", .4 + n8(x, y) * 1.8))
    paint("leather", 48, 32, lambda x, y: ("leather", .6 + n8(x, y) * 2.2 + n2(x, y) * .5))

    def bone_ends(x, y):
        """Leg bones stacked with their ends out."""
        row = y // 8; u, v = (x + row % 2 * 4) % 8 - 3.5, y % 8 - 3.5; d = math.hypot(u, v)
        return ("void", 1) if d > 3.9 else ("bone", (2.2 if d < 2.8 else 1) - (v > 1.5) - (abs(u) < 1 and v < 0) * .8 + n4(x, y) * .9)
    paint("bone_ends", 96, 32, bone_ends)

    skull = [".bbbbb..", "bbbbbbb.", "bbbbbbb.", "bvvbvvb.", "bvvbvvb.", "bbbvbbb.", ".bvbvb..", ".bbbbb.."]
    paint("skulls", 96, 16, lambda x, y: ("void", 0) if y < 6 and n8(x, 3) > 2 or skull[y % 8][x % 8] == "." else ("void", 1) if skull[y % 8][x % 8] == "v" else ("bone", 2.6 - (y % 8) / 5 + n4(x, y) * .6 - (x % 8 == 6)))

    def script(x, y):
        """A stone face, 44 x 80, with three blocks of writing, each in its own hand."""
        s = 1.8 + n8(x, y) * 1.4 + n2(x, y) * .5
        if not (5 <= x < 39): return "sand", s
        for block, top in enumerate((8, 32, 56)):
            if not top <= y < top + 18: continue
            row, v = divmod(y - top, 6); k = (x - 5) // (3, 4, 6)[block]; u = (x - 5) % (3, 4, 6)[block]; h = (k * 7 + row * 5 + block * 3) % 11
            on = (u == 0 and v < 4) or (block == 0 and h % 2 and v == h % 4) if block == 0 else (v == 1 and u < 3) or (u == h % 3 and v < 2 + h % 3) if block == 1 else (u < 4 and v < 4 and (u in (0, 3) or v == h % 4) and h > 2)
            if on: return "sand", 0
        return "sand", s
    paint("script", 44, 80, script)

    def claw(x, y):
        """Bark, 48 x 128, torn by four claws in long strokes that slant."""
        for top, left, long in ((12, 6, 40), (30, 22, 44), (74, 10, 38)):
            if top <= y < top + long:
                u = (x - left - (y - top) * .22) % 48; t = (y - top) / long
                if u < 22 and u % 6 < 2.6 * math.sin(math.pi * min(1, t * .9 + .1)): return "linen", (1.6 if u % 6 < 1.3 else .4) - t * .8
        return "bark", 1 + n8(x * 3, y // 3) * 2 - (n4(x * 2, y // 4) > .66) * 1.1
    paint("claw", 48, 128, claw); paint("bark", 48, 64, lambda x, y: ("bark", .8 + n8(x * 3, y // 3) * 2.2 - (n4(x * 2, y // 4) > .66) * 1.1))

    def prints(x, y):
        """Shoe prints along x, 128 x 28, a pace of 30 px."""
        for k in range(4):
            for side in (0, 1):
                cx, cy = 14 + k * 30 + side * 15, 9 + side * 10
                if math.hypot((x - cx - 2) / 5.4, (y - cy) / 2.9) < 1 or math.hypot((x - cx + 5) / 2.6, (y - cy) / 2.3) < 1: return "void", 0, .42
        return None
    paint("prints", 128, 28, prints)

    def mural(x, y):
        """A wall picture, 144 x 84. The king sits at the left and has no face yet. People bring him gifts. Those at the right are drawn in red line only."""
        edge = min(x, 143 - x, y * 1.2, (83 - y) * 1.2) - n8(x, y) * 7
        if edge < 0: return None
        def cell(art, left, top, flip):
            u, v = (x - left) // 2, (y - top) // 2
            if not (0 <= v < len(art) and 0 <= u < len(art[0])): return "."
            return art[v][-1 - u if flip else u]
        for art, left, top, flip, done in ((KING, 6, 28, False, True), (FIGURE, 54, 34, True, True), (FIGURE, 82, 34, True, False), (FIGURE, 110, 34, True, False)):
            c = cell(art, left, top, flip)
            if c == ".": continue
            if done or art is KING: return PAINTS[c]
            line = any(cell(art, left + a, top + b, flip) == "." for a, b in ((2, 0), (-2, 0), (0, 2), (0, -2)))
            return ("dye", 2) if line and (x + y) % 5 else ("sand", 3)
        if 9 <= y < 20 and x < 100 + n8(x, y) * 14: return ("gold", 2) if y in (9, 19) else ("paintblue", 1) if (x // 4 + y // 6) % 3 else ("dye", 1.6)
        if y in (72, 73) and x < 84: return "dye", 1
        return "sand", 2.2 + n8(x, y) * 1.2 + n2(x, y) * .4 - (n4(x + 7, y) > .86) * 1.4
    paint("mural", 144, 84, mural)

    def ice_rim(x, y):
        """New ice grown round the ridge of a sunken roof, 160 x 88."""
        d = math.hypot(max(abs(x - 79.5) - 56, 0), max(abs(y - 43.5) - 18, 0)) - n8(x, y) * 13 + n4(x, y) * 3
        if d > 8: return None
        return ("snow", 1.4 + n4(x, y) * 1.4, .9) if d > 4.5 else ("ice", 2.2 + n8(x, y) * 2 + n2(x, y) * .6, .8)
    paint("ice_rim", 160, 88, ice_rim)

    def carpet(seed):
        """Three metres of the king's carpet, 192 x 128: red with gold borders and a gold lozenge every 48 px, trodden thin along the middle."""
        def f(x, y):
            side = min(y, 127 - y); wear = n8(x + seed * 37, y) * .6 + n16(x + seed * 53, y + seed * 11) * .7 + n2(x, y) * .15 - side / 260
            if wear > (1.12 if side > 24 else 1.02) or side < n4(x + seed * 9, 2) * 2.4 - .8: return None
            thin = wear > .86; u, v = x % 48 - 23.5, y - 63.5; d = abs(u) / 15 + abs(v) / 22
            if side in (7, 8, 20, 21) or 13 <= side <= 15 and x % 12 < 6 or .82 < d < 1 or d < .2: return "gold", (.6 if thin else 1.8) + n4(x, y)
            if thin: return "sand", .3 + n2(x, y)
            return "dye", (.3 if 8 < side < 20 else 1.1) + n8(x, y) * 1.1 - (y % 3 == 0) * .4
        return f
    for i, name in enumerate("ab"): paint(f"carpet_{name}", 192, 128, carpet(i))

    def carpet_end(x, y):
        """The fringe the carpet starts with, 40 x 128."""
        side = min(y, 127 - y)
        if x < 14: return ("gold", 1 + n4(x, y) * 1.6) if y % 3 and x > n4(9, y // 3 * 3) * 9 else None
        return ("gold", 1.6 + n4(x, y)) if x < 19 or side in (7, 8, 20, 21) else ("dye", .9 + n8(x, y) * 1.2 - (y % 3 == 0) * .4)
    paint("carpet_end", 40, 128, carpet_end)
