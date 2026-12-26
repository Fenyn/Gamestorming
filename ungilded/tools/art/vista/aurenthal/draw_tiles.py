"""Paint Aurenthal's surfaces: 64 x 64 tiles stacked in one strip. Alpha is glow (lit windows, furnace mouths).

    python tools/art/vista/aurenthal/draw_tiles.py
"""
import random
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent))
PAL = Image.open(HERE.parents[1] / "scenery" / "palette_summer.png").convert("RGB")
LEAF, NEEDLE, BARK, STONE, GRASS, BLUE, FLAME, MOSS, WOOD = range(9)
N = 64
LAYERS = ["slum_wall", "slum_roof", "guild_wall", "guild_roof", "noble_wall", "gold_roof", "rampart", "arcade", "iron", "brick",
          "street", "garden", "palace", "cliff", "gold", "forge", "crag", "scrub", "footing", "road", "peeled",
          "rubble", "badbrick", "planks", "rust", "tin", "thatch", "shack", "plain_wall", "plain_roof", "marble", "statue", "slag", "sludge", "cloth", "ember", "leaves", "ashlar", "hot"]


def c(row, step):
    return PAL.getpixel((max(0, min(7, step)), row))


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


class Tile:
    def __init__(self, base):
        self.p = [[(*base, 0) for _ in range(N)] for _ in range(N)]

    def rect(self, x, y, w, h, col, glow=0):
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.p[j % N][i % N] = (*col, glow)

    def patches(self, r, cols, count, w, h):
        for _ in range(count):
            self.rect(r.randrange(N), r.randrange(N), r.randint(*w), r.randint(*h), r.choice(cols))

    def arch(self, x, foot, w, h, col, glow=0):
        for j in range(h):
            cut = max(0, round((w / 2) * (1 - (j / (w * .8)) ** .7))) if j < w * .8 else 0
            if w - 2 * cut > 0:
                self.rect(x + cut, foot - h + j, w - 2 * cut, 1, col, glow)


LAMP = c(FLAME, 6)


def slum_wall(r):
    t = Tile(mix(c(BARK, 3), c(STONE, 1), .35))
    t.patches(r, [c(BARK, 3), mix(c(BARK, 4), c(WOOD, 3), .5), c(BARK, 2)], 26, (6, 16), (4, 10))
    for y in range(0, N, 11):
        t.rect(0, y, N, 2, c(BARK, 1))
    for x in range(0, N, 13):
        t.rect(x, 0, 2, N, c(BARK, 1))
    for y in range(4, N, 11):
        for x in range(4, N, 9):
            lit = r.random() < .3
            if lit or r.random() < .5:
                t.rect(x, y, 4, 5, LAMP if lit else c(BARK, 0), 255 if lit else 0)
    return t


def shingles(r, cols, course, crest):
    t = Tile(cols[1])
    for y in range(0, N, course):
        x = 0
        while x < N:
            w = r.randint(5, 11)
            t.rect(x, y, w, course, r.choice(cols))
            x += w
        t.rect(0, y + course - 1, N, 1, cols[0])
    t.rect(0, 0, N, 3, crest)
    return t


def slum_roof(r):
    return shingles(r, [c(BARK, 0), mix(c(BARK, 1), c(STONE, 1), .5), mix(c(BARK, 1), c(FLAME, 0), .25), mix(c(BARK, 2), c(STONE, 1), .5)], 8, c(BARK, 3))


def guild_wall(r):
    base = mix(c(STONE, 4), c(WOOD, 5), .3)
    t = Tile(base)
    t.patches(r, [mix(base, c(STONE, 3), .5), mix(base, c(STONE, 6), .4)], 16, (8, 18), (5, 10))
    for y in range(5, N, 16):
        t.rect(0, y - 5, N, 2, mix(base, c(STONE, 6), .7))
        for x in range(3, N, 10):
            lit = r.random() < .22
            t.rect(x, y, 4, 8, LAMP if lit else c(NEEDLE, 0), 230 if lit else 0)
    return t


def guild_roof(r):
    return shingles(r, [mix(c(BLUE, 0), c(STONE, 1), .55), mix(c(BLUE, 1), c(STONE, 2), .6), mix(c(BLUE, 1), c(STONE, 3), .6), mix(c(NEEDLE, 2), c(STONE, 2), .4)], 8,
                    mix(c(BLUE, 2), c(STONE, 5), .7))


def noble_wall(r):
    base = mix(c(FLAME, 7), c(STONE, 6), .5)
    t = Tile(base)
    t.patches(r, [mix(base, (255, 250, 235), .35), mix(base, c(STONE, 5), .35)], 12, (8, 18), (5, 12))
    for y in range(4, N, 21):
        t.rect(0, y - 4, N, 3, GOLD[2])
        for x in range(3, N, 13):
            lit = r.random() < .2
            t.arch(x, y + 14, 5, 12, LAMP if lit else c(BLUE, 0), 220 if lit else 0)
    return t


GOLD = [(112, 72, 34), (160, 108, 44), (208, 152, 62), (238, 194, 96), (252, 228, 150)]


def gold_roof(r):
    return shingles(r, [GOLD[1], GOLD[2], GOLD[2], GOLD[3], mix(GOLD[1], c(NEEDLE, 4), .5)], 9, GOLD[4])


def gold(r):
    t = Tile(GOLD[2])
    t.patches(r, [GOLD[1], GOLD[3], GOLD[3]], 26, (4, 10), (4, 12))
    for x in range(0, N, 16):
        t.rect(x, 0, 2, N, GOLD[4])
        t.rect(x + 2, 0, 2, N, GOLD[0])
    return t


def courses(t, r, base, h, seam):
    for row, y in enumerate(range(0, N, h)):
        x = (row % 2) * 7
        while x < N + 7:
            w = r.randint(10, 16)
            t.rect(x, y, w, h, r.choice([base, mix(base, c(STONE, 6), .3), mix(base, c(STONE, 2), .35)]))
            t.rect(x, y, 1, h, seam)
            x += w
        t.rect(0, y, N, 1, seam)


STONEWORK = mix(c(STONE, 3), c(WOOD, 4), .25)


def rampart(r):
    t = Tile(STONEWORK)
    courses(t, r, STONEWORK, 8, mix(STONEWORK, c(STONE, 0), .45))
    for x in range(10, N, 32):
        t.rect(x, 18, 3, 10, c(STONE, 0))
    for _ in range(7):  # damp and soot run down from the walk
        x = r.randrange(N)
        t.rect(x, 0, r.randint(2, 4), r.randint(14, 44), mix(STONEWORK, c(BARK, 0), .45))
    return t


def arcade(r):
    t = Tile(STONEWORK)
    courses(t, r, mix(STONEWORK, c(STONE, 5), .25), 8, mix(STONEWORK, c(STONE, 0), .35))
    for x in range(3, N, 16):
        t.arch(x - 1, 61, 12, 47, mix(STONEWORK, c(STONE, 6), .55))
        lit = r.random() < .3
        t.arch(x, 61, 10, 44, c(BARK, 0))
        if lit:
            t.rect(x + 3, 48, 4, 13, c(FLAME, 4), 190)
    t.rect(0, 3, N, 3, mix(STONEWORK, c(STONE, 7), .5))
    t.rect(0, 6, N, 2, c(STONE, 0))
    return t


def iron(r):
    base = mix(c(NEEDLE, 0), c(BARK, 0), .6)
    t = Tile(base)
    for x in range(0, N, 12):
        t.rect(x, 0, 2, N, mix(base, c(STONE, 2), .6))
    for y in range(0, N, 16):
        t.rect(0, y, N, 3, mix(base, c(STONE, 2), .5))
    t.patches(r, [mix(base, c(STONE, 1), .4)], 8, (4, 8), (6, 14))
    return t


def brick(r):
    base = mix(c(FLAME, 0), c(BARK, 2), .6)
    t = Tile(base)
    t.patches(r, [mix(base, c(FLAME, 1), .3), c(BARK, 1)], 46, (4, 9), (3, 5))
    for y in range(0, N, 16):
        t.rect(0, y, N, 3, c(BARK, 0))
    return t


def forge(r):
    t = brick(r)
    for x in range(4, N, 20):
        t.arch(x - 1, 60, 14, 36, c(BARK, 0))
        t.arch(x + 1, 60, 10, 30, c(FLAME, 4), 255)
        t.rect(x + 3, 46, 6, 14, c(FLAME, 6), 255)
    return t


def street(r):
    base = mix(c(BARK, 1), c(STONE, 1), .5)
    t = Tile(base)
    t.patches(r, [mix(base, c(BARK, 3), .5), c(BARK, 1), mix(base, c(STONE, 3), .4)], 46, (4, 12), (3, 6))
    return t


def garden(r):
    t = Tile(c(LEAF, 3))
    t.patches(r, [c(LEAF, 4), c(LEAF, 2), c(GRASS, 4), c(LEAF, 5)], 60, (4, 9), (4, 8))
    return t


def palace(r):
    """Few windows, each tall, between piers; rain has streaked the stone."""
    base = mix(c(FLAME, 7), c(STONE, 7), .5)
    t = Tile(base)
    t.patches(r, [mix(base, c(STONE, 6), .45), mix(base, c(WOOD, 6), .3)], 20, (5, 12), (6, 14))
    for x in (0, 32):
        t.rect(x, 0, 6, N, mix(base, (255, 252, 240), .45))
        t.rect(x + 6, 0, 2, N, mix(base, c(STONE, 3), .6))
        t.arch(x + 13, 56, 14, 43, mix(base, c(STONE, 4), .6))
        t.arch(x + 15, 56, 10, 39, c(BLUE, 0))
        t.rect(x + 19, 20, 2, 36, mix(c(BLUE, 0), c(STONE, 4), .6))
    for _ in range(9):
        t.rect(r.randrange(N), 4, r.randint(1, 3), r.randint(14, 40), mix(base, c(STONE, 4), .55))
    t.rect(0, 0, N, 4, GOLD[2])
    t.rect(0, 4, N, 1, GOLD[0])
    for _ in range(4):
        t.rect(r.randrange(N), 0, r.randint(4, 9), 4, mix(CRAG, c(STONE, 3), .5))
    return t


def cliff(r):
    base = mix(c(STONE, 2), c(WOOD, 2), .3)
    t = Tile(base)
    for _ in range(46):
        x, y = r.randrange(N), r.randrange(N)
        t.rect(x, y, r.randint(4, 9), r.randint(10, 26), r.choice([mix(base, c(STONE, 4), .5), mix(base, c(STONE, 0), .5), mix(base, c(STONE, 3), .5)]))
        t.rect(x, y, 1, r.randint(8, 20), mix(base, c(STONE, 0), .7))
    return t


CRAG = mix(c(STONE, 4), c(WOOD, 4), .35)


def crag(r):
    """Bare rock: slabs that lean one way, cracks, a pale top edge on each."""
    t = Tile(CRAG)
    for _ in range(60):
        x, y, w, h = r.randrange(N), r.randrange(N), r.randint(6, 16), r.randint(5, 14)
        col = r.choice([mix(CRAG, c(STONE, 2), .55), mix(CRAG, c(STONE, 6), .35), mix(CRAG, c(BARK, 3), .4), CRAG])
        for j in range(h):
            t.rect(x + j // 3, y + j, w - j // 2 if w > j // 2 else 1, 1, col)
        t.rect(x, y, w, 1, mix(col, c(STONE, 7), .22))
        t.rect(x + h // 3, y + h, max(2, w - h // 2), 1, mix(CRAG, c(STONE, 0), .6))
    return t


def scrub(r):
    base = mix(c(MOSS, 4), c(WOOD, 4), .35)
    t = Tile(base)
    t.patches(r, [mix(base, c(GRASS, 3), .6), mix(base, c(LEAF, 2), .6), CRAG, mix(base, c(WOOD, 5), .4)], 60, (4, 10), (3, 6))
    return t


def footing(r):
    """Old foundation stone, big blocks, dark with age."""
    base = mix(CRAG, c(STONE, 2), .35)
    t = Tile(base)
    courses(t, r, base, 11, mix(base, c(STONE, 0), .55))
    for _ in range(9):
        t.rect(r.randrange(N), r.randrange(N), r.randint(2, 5), r.randint(16, 44), mix(base, c(BARK, 0), .4))
    return t


def road(r):
    base = mix(c(WOOD, 6), c(STONE, 6), .5)
    t = Tile(base)
    t.patches(r, [mix(base, c(STONE, 5), .5), mix(base, c(WOOD, 5), .4)], 40, (4, 9), (3, 5))
    return t


def peeled(r):
    """The palace lower down: the white and gold have come away from dark stone."""
    t = palace(random.Random(3))
    dark = mix(CRAG, c(STONE, 2), .45)
    for _ in range(26):
        x, y = r.randrange(N), int(N * r.random() ** .55)
        w, h = r.randint(5, 15), r.randint(5, 16)
        t.rect(x, y, w, h, r.choice([dark, mix(dark, c(STONE, 5), .4), dark]))
        t.rect(x + w // 3, y + h, w // 2, r.randint(2, 6), dark)
    return t


SOOT = (38, 33, 31)
RUST = [(48, 34, 30), (78, 48, 37), (106, 62, 41), (142, 86, 50)]
OCHRE = (142, 116, 66)


def rubble(r):
    """Field stone thrown together: no courses, wide dark joints, a brick or a plank stuffed in a hole."""
    t = Tile(SOOT)
    for _ in range(150):
        w, h = r.randint(4, 11), r.randint(3, 8)
        x, y = r.randrange(N), r.randrange(N)
        col = r.choice([(92, 84, 76), (74, 68, 64), (108, 96, 80), (84, 72, 62), (62, 58, 56), mix(OCHRE, SOOT, .4)])
        t.rect(x, y, w, h, SOOT)
        t.rect(x + 1, y + 1, w - 1, h - 1, col)
        t.rect(x + 1, y + 1, w - 2, 1, mix(col, (190, 176, 150), .25))
    for _ in range(4):
        t.rect(r.randrange(N), r.randrange(N), r.randint(8, 14), r.randint(4, 7), r.choice([(104, 58, 44), RUST[1]]))
    return t


def badbrick(r):
    """Mixed batches of brick, laid out of line, with mortar slopped over and holes."""
    t = Tile((52, 40, 36))
    for y in range(0, N, 5):
        x, drop = r.randint(-6, 0), 0
        batch = r.choice([(102, 66, 52), (88, 58, 49), (116, 84, 62), (82, 64, 56)])
        while x < N:
            w = r.randint(5, 10)
            drop = max(-1, min(1, drop + r.randint(-1, 1)))
            t.rect(x, y + drop, w - 1, 4, mix(batch, SOOT, r.random() * .45))
            x += w
    for _ in range(5):
        t.rect(r.randrange(N), r.randrange(N), r.randint(6, 16), r.randint(5, 10), r.choice([(104, 98, 88), (34, 28, 27), (120, 104, 78)]))
    return t


def planks(r):
    t = Tile((30, 25, 23))
    x = 0
    while x < N:
        w = r.randint(4, 8)
        col = r.choice([(98, 82, 64), (80, 68, 56), (112, 94, 70), (70, 58, 48), (90, 84, 76)])
        top = r.randint(0, 5)
        t.rect(x, top, w - 1, N - top - r.randint(0, 3), col)
        t.rect(x, top, 1, N - top, mix(col, (170, 150, 120), .3))
        for _ in range(2):
            t.rect(x + 1, r.randrange(N), w - 3, 2, mix(col, SOOT, .6))
        x += w
    for y in (12, 44):
        t.rect(0, y + r.randint(-2, 2), N, 4, (62, 50, 41))
    return t


def rust(r):
    """Plates of every size riveted over one another."""
    t = Tile(RUST[0])
    for _ in range(26):
        x, y, w, h = r.randrange(N), r.randrange(N), r.randint(14, 28), r.randint(12, 24)
        col = r.choice([RUST[1], mix(RUST[1], (84, 82, 84), .6), RUST[2], (72, 66, 66), mix(RUST[2], SOOT, .4)])
        t.rect(x, y, w, h, (32, 24, 23))
        t.rect(x, y, w - 1, h - 1, col)
        t.rect(x, y, w - 1, 1, mix(col, (210, 170, 130), .3))
        for i in range(2, w - 2, 5):
            t.rect(x + i, y + 2, 2, 2, mix(col, (220, 190, 150), .45))
            t.rect(x + i, y + h - 5, 2, 2, mix(col, (20, 15, 15), .5))
        t.rect(x + r.randint(2, w - 3), y + h // 2, 2, h, mix(RUST[3], col, .4))
    return t


def tin(r):
    """Corrugated sheet, tar patches and rust."""
    t = Tile((86, 82, 80))
    x = 0
    while x < N:
        w = r.randint(12, 20)
        col = r.choice([(96, 92, 90), RUST[1], (70, 62, 60), RUST[2], (52, 46, 45), mix(OCHRE, SOOT, .35)])
        cut = r.randint(20, 44)
        for part, c2 in ((0, col), (cut, mix(col, r.choice([RUST[1], SOOT]), .5))):
            t.rect(x, part, w, N - part, c2)
            for i in range(0, w, 3):
                t.rect(x + i, part, 1, N - part, mix(c2, SOOT, .5))
            t.rect(x, part, w, 1, mix(c2, (200, 190, 170), .35))
        x += w
    return t


def thatch(r):
    base = mix(OCHRE, SOOT, .35)
    t = Tile(base)
    for _ in range(240):
        t.rect(r.randrange(N), r.randrange(N), 1, r.randint(4, 10), r.choice([mix(OCHRE, SOOT, .15), mix(OCHRE, SOOT, .6), (74, 72, 48)]))
    for _ in range(4):
        t.rect(r.randrange(N), r.randrange(N), r.randint(8, 16), r.randint(8, 14), r.choice([(48, 42, 40), RUST[1], (90, 82, 72)]))
    return t


def shack(r):
    """Whatever was to hand: planks, tin, daub, sacking. Small crooked holes for windows, one in eight lit."""
    t = planks(r)
    for _ in range(9):
        x, y, w, h = r.randrange(N), r.randrange(N), r.randint(9, 20), r.randint(8, 16)
        col = r.choice([(104, 88, 62), RUST[1], (66, 58, 53), (118, 98, 64), (78, 74, 70), (88, 60, 46)])
        t.rect(x, y, w, h, (28, 23, 22))
        t.rect(x, y, w - 1, h - 1, col)
    for y in range(5, N, 15):
        for x in range(3, N, 13):
            if r.random() < .62:
                lit = r.random() < .16
                t.rect(x + r.randint(0, 3), y + r.randint(0, 4), r.randint(3, 5), r.randint(4, 6), (236, 150, 62) if lit else (20, 17, 18), 215 if lit else 0)
    return t


def plain_wall(r):
    base = (112, 106, 98)
    t = Tile(base)
    courses(t, r, base, 9, (74, 69, 65))
    t.patches(r, [mix(base, SOOT, .35), mix(base, (146, 136, 118), .4)], 16, (6, 14), (5, 12))
    for y in range(4, N, 16):
        for x in range(3, N, 11):
            lit = r.random() < .14
            t.rect(x, y, 4, 7, (240, 176, 92) if lit else (28, 27, 32), 215 if lit else 0)
    return t


def plain_roof(r):
    return shingles(r, [(54, 52, 54), (70, 66, 66), (82, 74, 70), (62, 60, 64)], 8, (98, 92, 88))


def marble(r):
    """The high town: white stone, tall glazed bays between gilt piers, a gilt cornice on every floor."""
    base = (232, 222, 202)
    t = Tile(base)
    t.patches(r, [(242, 234, 218), (216, 204, 184)], 14, (8, 18), (5, 12))
    for y in range(0, N, 32):
        for x in range(0, N, 16):
            t.rect(x, y, 3, 32, GOLD[3])
            t.rect(x + 3, y, 1, 32, GOLD[0])
            lit = r.random() < .3
            t.arch(x + 6, y + 28, 7, 20, GOLD[2])
            t.arch(x + 7, y + 28, 5, 18, (255, 214, 130) if lit else (44, 66, 104), 235 if lit else 0)
        t.rect(0, y, N, 5, GOLD[3])
        t.rect(0, y + 1, N, 1, GOLD[4])
        t.rect(0, y + 5, N, 1, GOLD[0])
    return t


def statue(r):
    base = (196, 186, 168)
    t = Tile(base)
    for x in range(0, N, 8):
        t.rect(x + r.randint(0, 3), 0, r.randint(2, 4), N, mix(base, (120, 112, 106), .5))
    for _ in range(12):
        t.rect(r.randrange(N), r.randrange(N), r.randint(1, 3), r.randint(14, 40), mix(base, (86, 82, 80), .6))
    return t


def slag(r):
    t = Tile((44, 37, 36))
    t.patches(r, [(58, 48, 44), (34, 28, 29), (72, 56, 48)], 60, (4, 10), (3, 6))
    for _ in range(7):
        x, y = r.randrange(N), r.randrange(N)
        for k in range(r.randint(5, 14)):
            t.rect(x, y + k * 2, 2, 2, (255, 120, 40), 200)
            x += r.randint(-1, 1)
    return t


def sludge(r):
    base = (62, 58, 36)
    t = Tile(base)
    t.patches(r, [(74, 70, 40), (46, 42, 32), (98, 92, 50), (52, 40, 34)], 34, (8, 22), (2, 4))
    return t


def cloth(r):
    base = (150, 136, 112)
    t = Tile(base)
    for x in range(0, N, 6):
        t.rect(x, 0, 2, N, mix(base, SOOT, .35))
    t.patches(r, [mix(base, SOOT, .5), (128, 104, 78)], 12, (5, 12), (6, 14))
    return t


def ember(r):
    t = Tile((255, 150, 60))
    for y in range(N):
        k = y / (N - 1)
        t.rect(0, y, N, 1, mix((255, 196, 96), (120, 40, 24), k), int(235 * (1 - k * .75)))
    return t


def leaves(r):
    """The wild's foliage: olive and drab beside the palace gardens."""
    t = Tile((52, 66, 38))
    t.patches(r, [(40, 52, 34), (66, 80, 42), (34, 44, 34)], 46, (5, 12), (3, 7))
    t.patches(r, [(92, 100, 50), (78, 74, 40)], 22, (4, 8), (2, 5))
    return t


def ashlar(r):
    """The city's own wall: small dressed blocks in even courses, a few renewed, and one stronger bed line."""
    base = (98, 93, 87)
    t = Tile(base)
    for row in range(16):
        for col in range(-1, 9):
            x = col * 8 + (row % 2) * 4
            tone = r.choice([base, base, base, (103, 98, 91), (93, 89, 84), (96, 93, 90)])
            if r.random() < .04:
                tone = (112, 106, 97)
            t.rect(x, row * 4, 8, 4, tone)
            t.rect(x, row * 4, 1, 4, tuple(k - 13 for k in tone))
        t.rect(0, row * 4, N, 1, (70, 67, 64) if row == 0 else (82, 78, 74))
    return t


def hot(r):
    """The inside of a fire: near white at the foot, orange above, in ragged bands that all glow."""
    t = Tile((255, 120, 38))
    for x in range(0, N, 4):
        a, b = r.randint(8, 18), r.randint(28, 44)
        t.rect(x, 0, 4, a, (232, 104, 40), 200)
        t.rect(x, a, 4, b - a, (255, 160, 66), 215)
        t.rect(x, b, 4, N - b, (255, 214, 130), 235)
    return t


strip = Image.new("RGBA", (N, N * len(LAYERS)))
wide = Image.new("RGB", (8 * 200, 5 * 200))
for k, name in enumerate(LAYERS):
    t = globals()[name](random.Random(40 + k))
    one = Image.new("RGBA", (N, N))
    one.putdata([p for row in t.p for p in row])
    strip.paste(one, (0, k * N))
    wide.paste(one.convert("RGB").resize((192, 192), 0), (k % 8 * 200, k // 8 * 200))
strip.save(HERE / "tiles.png")
wide.save(HERE / "tiles_view.png")
