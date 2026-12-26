"""Marks that follow the water and the walls of a layout, so no table has to list them. The same for a room each time."""
import random
import catalog
from dress import Room, p

LAYOUTS = catalog.rooms()


def edges(key, of, beside):
    """(x, z, turn) of the middle of each square side where a square of `of` meets one of `beside`, seen from `of`. Turn 0 has the other square to the north."""
    room = Room(LAYOUTS[key], False)
    for y in range(room.h):
        for x in range(room.w):
            if room.at(x, y) not in of: continue
            for dx, dy, turn in ((0, -1, 0), (0, 1, 180), (-1, 0, 90), (1, 0, 270)):
                if room.at(x + dx, y + dy) in beside: yield x + .5 + dx * .5, y + .5 + dy * .5, turn


def off(x, z, turn, by):
    """by metres away from the edge, onto the square it was seen from."""
    dx, dz = {0: (0, 1), 180: (0, -1), 90: (1, 0), 270: (-1, 0)}[turn]
    return x + dx * by, z + dz * by


def moss(key, of=".:=_", beside="~w", share=0.35, size=0.9, seed=1):
    rnd = random.Random(f"moss{key}{seed}{beside}")
    out = []
    for x, z, turn in edges(key, of, beside):
        if rnd.random() > share: continue
        a, b = off(x, z, turn, .16)
        out.append(p(f"moss_edge_{rnd.randrange(3)}", a, b, turn, size, y=0.013 + rnd.random() * .002))
    return out


def kerbs(key, of=".", beside="~w", gone=0.2):
    rnd = random.Random("kerb" + key)
    out = []
    for x, z, turn in edges(key, of, beside):
        if rnd.random() < gone: continue
        a, b = off(x, z, turn, .11)
        out.append(p("kerb_" + rnd.choice("abc"), a, b, turn))
    return out


def scatter(key, models, count, on=".", seed=1, size=(0.8, 1.1), y=0.0, margin=0.25):
    """count pieces on squares of kind `on`, no two on one square."""
    rnd = random.Random(f"scatter{key}{seed}")
    room = Room(LAYOUTS[key], False)
    squares = [(x, y) for y in range(room.h) for x in range(room.w) if room.at(x, y) in on]
    return [p(rnd.choice(models), x + rnd.uniform(margin, 1 - margin), z + rnd.uniform(margin, 1 - margin), rnd.randrange(360), rnd.uniform(*size), y=y + (rnd.random() * .003 if y else 0))
            for x, z in rnd.sample(squares, min(count, len(squares)))]


CRACKS = ["crack_0", "crack_1"]


def cracks(key, count, on=".", seed=1): return scatter(key, CRACKS, count, on, f"crack{seed}", y=0.011)
