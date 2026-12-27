"""Checks that nobody in an indoor scene jumps, walks through things or walks through people, and draws the routes from above.

1. Play the scene and write down where everybody is (ten times a second). "line" is how long each line stays, in seconds:
     Godot --path . --position -4000,-4000 res://scenes/dev/court_play.tscn -- from=c1_court only speed=1 line=5 shots=DIR track=DIR/track.txt
2. python tools/art/story_sets/continuity.py c1_court DIR/track.txt [map.png]

After a room changes, run footprints.gd first (its head has the command). Flags:
  JUMP    somebody is further from the last place seen than a run covers, or a prop moved while nobody touched it
  APPEAR  somebody comes into view or goes out of view away from a door, and not into or out of a joined picture
  INSIDE  a walk goes through a prop, a wall or a door leaf          TIGHT  it passes closer than half a body to one
  COVER   somebody stands before the one who speaks and hides more than a fifth of the body, seen from the camera
  CLOSE   two people are closer than 0.3 m, outside a joined picture
  HELD    a cup or the bottle is in the hand and on the bar at once, or in neither
"""
import collections, json, math, pathlib, re, sys

HERE = pathlib.Path(__file__).parent
RUN, NEAR, HALF = 2.5, .3, .2      # metres a second, metres, metres
PAIRS = {"kiss": ("father", "mother"), "hug_cleric": ("father", "cleric"), "hug_player": ("father", "player_chained"), "hold_mother": ("mother", "cleric"), "hold_player": ("guard", "player_chained"), "mother_player": ("mother", "player_chained"), "help_up": ("guard_two", "player_chained"), "shove_in": ("guard", "player_bound"), "hold_back": ("guard", "player_bound"), "hold_back_again": ("guard", "player_bound"), "held_rope": ("guard", "player_bound"), "kneeling": ("guard", "player_bound"), "lifted": ("guard", "player_kneeling"), "held_irons": ("guard", "player_chained")}
SAME = {"father_dead": "father", "player_chained": "player_bound"}   # another picture of the same person
# Size, doors in the north (z 0) and west (x 0) walls, fixed blocks in the room's own mesh, and doors on hinges with their length.
ROOMS = {
    "c1_court": dict(room="court_room", size=(13, 11), north=[], west=[(6.2, 7.4)], south=[(5.75, 7.25)], blocks=[], leaves={}),
    "c2_tavern": dict(room="tavern_room", size=(10, 8), north=[(1., 2.4)], west=[(4.6, 5.3)], south=[], blocks=[("post", 4.4, 2.45, 4.6, 2.65), ("post", 9.55, 2.45, 9.75, 2.65)],
        leaves={"DoorWest": .7, "DoorEast": .7, "BackDoor": .7}),
    "c2_after": dict(room="back_room", size=(6.5, 7), north=[(.9, 1.8)], west=[], south=[], blocks=[], leaves={}),
    "c3_cell": dict(room="cell_room", size=(5.5, 5), north=[(3.55, 4.75)], west=[], south=[], blocks=[("ledge", 0, 0, 1.9, .62)], leaves={"Gate": -1.2}),
}
HOLDS = {"CupFather": ("father", {"cup", "drink", "toast", "cup_up", "cup_down", "cup_tremble"}), "CupMagistrate": ("magistrate", {"cup", "drink", "toast", "cup_up", "cup_down", "cup_tremble"}), "Bottle": ("father", {"pour_two", "pour"})}


def clip_moves(clip): return clip in ("cup_up", "cup_down", "pour_two", "pour")   # the prop leaves or returns part way through these


def to_segment(p, a, b):
    (px, pz), (ax, az), (bx, bz) = p, a, b
    dx, dz = bx - ax, bz - az
    t = max(0, min(1, ((px - ax) * dx + (pz - az) * dz) / ((dx * dx + dz * dz) or 1)))
    return math.hypot(px - ax - t * dx, pz - az - t * dz)


def to_shape(p, corners):
    """Metres from a point to a four-cornered shape, below nought inside it."""
    edges = list(zip(corners, corners[1:] + corners[:1]))
    sides = [(b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) for a, b in edges]
    d = min(to_segment(p, a, b) for a, b in edges)
    return -d if all(s >= 0 for s in sides) or all(s <= 0 for s in sides) else d


def read(scene, file):
    """Every sample as (line, seconds, people, pieces)."""
    now = collections.OrderedDict()
    for row in open(file, encoding="utf8"):
        f = row.rstrip("\n").split("\t")
        if len(f) < 8 or f[0] != scene: continue
        people, pieces = now.setdefault((f[1], float(f[2])), ({}, {}))
        (pieces if f[3][0] == "*" else people)[f[3].lstrip("*")] = (float(f[4]), float(f[5]), f[6], f[7])
    return [(int(line) + 1, t, *both) for (line, t), both in now.items()]


def views(scene, file):
    """For every sample: who speaks, and everybody's place on the screen."""
    now = {}
    for row in open(file, encoding="utf8"):
        f = row.rstrip("\n").split("\t")
        if len(f) < 10 or f[0] != scene or f[3][0] == "*" or not f[9]: continue
        now.setdefault((int(f[1]) + 1, float(f[2])), (f[8].removeprefix("The ").lower(), {}))[1][f[3]] = tuple(map(float, f[9].split(",")))
    return now


def cover(line, t, view, flag):
    if not view: return
    speaker, seen = view
    me = next((n for n in seen if n.split("_")[0] == speaker and n != "guard_two" and n != "father_dead"), None)
    if not me: return
    a, b, c, d, far = seen[me]
    for who, (l, u, r, v, near) in seen.items():
        if who == me or near >= far: continue
        part = max(0, min(c, r) - max(a, l)) * max(0, min(d, v) - max(b, u)) / max(1, (c - a) * (d - b))
        if part > .2: flag("COVER", who, f"in front of {me}", line, t, 1 - part)


def main(scene, file, picture=None):
    room = ROOMS[scene]
    spoken = views(scene, file)
    w, d = room["size"]
    props = [p for p in json.loads((HERE / "footprints.json").read_text())[room["room"]] if p["low"] < .4 and p["high"] > .15 and not p["piece"]]
    shapes = [(p["name"], p["corners"]) for p in props] + [(n, [[a, b], [c, b], [c, e], [a, e]]) for n, a, b, c, e in room["blocks"]]
    flags = collections.OrderedDict()

    def flag(kind, who, what, line, t, value):
        key = (kind, who, what, line)
        first, _, least = flags.get(key, (t, t, value))
        flags[key] = (first, t, min(least, value))

    def in_door(x, z):
        return any(a <= x <= b and z < .15 for a, b in room["north"]) or any(a <= z <= b and x < .15 for a, b in room["west"]) or any(a <= x <= b and z > d - .15 for a, b in room["south"]) or z < -.1 or x < -.1 or z > d + .1

    samples, seen, routes, before, drops, seats = read(scene, file), {}, collections.defaultdict(list), None, {}, {}
    if not samples: sys.exit(f"no rows for {scene} in {file}")
    for line, t, people, pieces in samples:
        joined = {name for pair, two in PAIRS.items() if pair in people for name in two}
        for who, (x, z, clip, facing) in people.items():
            if who in PAIRS: continue
            me = SAME.get(who, who)
            routes[me].append((x, z, line))
            last = seen.get(me)
            moved = math.hypot(x - last[0], z - last[1]) if last else 0
            if last:
                gap = t - last[2]
                hidden = me not in before[2] and who not in before[2]
                if hidden and me not in before[4]:
                    if not (in_door(x, z) and in_door(last[0], last[1])) and who not in SAME: flag("APPEAR", who, f"at {x:.2f}, {z:.2f}", line, t, 0)
                    if who in SAME and moved > .5: flag("JUMP", who, f"{moved:.2f} m from where he knelt", line, t, 0)
                elif moved > (RUN * gap + .12 if not hidden else .5): flag("JUMP", who, f"{moved:.2f} m to {x:.2f}, {z:.2f}", line, t, 0)
            elif before and not in_door(x, z): flag("APPEAR", who, f"at {x:.2f}, {z:.2f}", line, t, 0)
            seen[me] = (x, z, t)
            if clip.startswith("sit"): seats[me] = (x, z)
            # Getting up from a stool goes past the stool and the table's edge.
            if moved < .005 or me in seats and math.hypot(x - seats[me][0], z - seats[me][1]) < .55: continue
            for name, corners in shapes:
                gap = to_shape((x, z), corners)
                if gap < HALF: flag("INSIDE" if gap < .03 else "TIGHT", who, name, line, t, gap)
            for name, long in room["leaves"].items():
                if name not in pieces: continue
                hx, hz, _, turn = pieces[name]
                turn = math.radians(float(turn))
                gap = to_segment((x, z), (hx, hz), (hx + long * math.cos(turn), hz - long * math.sin(turn)))
                if gap < HALF: flag("INSIDE" if gap < .06 else "TIGHT", who, name, line, t, gap)
            wall = min([abs(z)] if 0 <= x <= w and not any(a <= x <= b for a, b in room["north"]) else [9.]) if z > -.3 else 9.
            side = abs(x) if x > -.3 and 0 <= z <= d and not any(a <= z <= b for a, b in room["west"]) else 9.
            gap = min(wall, side, abs(w - x) if 0 <= z <= d else 9., abs(d - z) if not any(a <= x <= b for a, b in room["south"]) else 9.)
            if gap < HALF: flag("INSIDE" if gap < .05 else "TIGHT", who, "wall", line, t, gap)
        if before:
            for who in before[2]:
                if who not in people and who not in PAIRS and who not in joined and not any(SAME.get(o) == who for o in people) and not in_door(*before[2][who][:2]):
                    flag("APPEAR", who, f"gone at {before[2][who][0]:.2f}, {before[2][who][1]:.2f}", line, t, 0)
        names = [n for n in people if n not in PAIRS]
        for i, a in enumerate(names):
            for b in names[i + 1:]:
                gap = math.hypot(people[a][0] - people[b][0], people[a][1] - people[b][1])
                if gap < NEAR and not all(people[n][1] < -.6 for n in (a, b)): flag("CLOSE", a, b, line, t, gap)
        for piece, (who, clips) in HOLDS.items():
            if piece not in pieces or who not in people: continue
            held = people[who][2] in clips
            wrong = held == (pieces[piece][2] == "shown")
            drops[piece] = drops.get(piece, 0) + 1 if wrong else 0
            if drops[piece] > (2 if not clip_moves(people[who][2]) else 7): flag("HELD", who, f"{piece} {'in the hand and on the bar' if held else 'nowhere'} during {people[who][2]}", line, t, 0)
        cover(line, t, spoken.get((line, t)), flag)
        before = (line, t, people, pieces, joined)
    for (kind, who, what, line), (a, b, least) in sorted(flags.items(), key=lambda f: ("JUMP APPEAR INSIDE HELD COVER CLOSE TIGHT".split().index(f[0][0]), f[1][0])):
        print(f"{kind:7} line {line:<2} {a:6.1f}-{b:<6.1f} {who:15} {what}" + (f"  {least:.2f} m" if kind in ("INSIDE", "TIGHT", "CLOSE") else f"  {1 - least:.0%} hidden" if kind == "COVER" else ""))
    counts = collections.Counter(k[0] for k in flags)
    print(f"{scene}: {len(samples)} samples, {samples[-1][1]:.1f} s,", ", ".join(f"{n} {k}" for k, n in counts.items()) or "no flags")
    if picture: draw(room, shapes, routes, samples, picture)


COLOURS = {"father": "#e8b04a", "mother": "#e07a9a", "cleric": "#e8e4d8", "magistrate": "#b06ae0", "guard": "#e04a3a", "guard_two": "#ff9a6a", "player_chained": "#5ab0ff", "friend_captive": "#6ad08a", "stranger": "#a0a0a0"}


def draw(room, shapes, routes, samples, picture):
    from PIL import Image, ImageDraw, ImageFont
    S, M = 130, 1.4
    w, d = room["size"]
    at = lambda x, z: ((x + M) * S, (z + M + .6) * S)
    image = Image.new("RGB", (int((w + 2 * M + 2.6) * S), int((d + 2 * M) * S)), "#1c1a18")
    pen, font, small = ImageDraw.Draw(image), ImageFont.truetype("arial.ttf", 26), ImageFont.truetype("arial.ttf", 20)
    pen.rectangle([*at(0, 0), *at(w, d)], fill="#4a3c2e", outline="#c8b088", width=6)
    for a, b in room["north"]: pen.line([at(a, 0), at(b, 0)], fill="#1c1a18", width=10)
    for a, b in room["west"]: pen.line([at(0, a), at(0, b)], fill="#1c1a18", width=10)
    for a, b in room["south"]: pen.line([at(a, d), at(b, d)], fill="#1c1a18", width=10)
    for name, corners in shapes:
        pen.polygon([at(*c) for c in corners], fill="#8a6a44", outline="#d8b880")
        pen.text(at(sum(c[0] for c in corners) / 4, sum(c[1] for c in corners) / 4), re.sub(r"(West|East|Far|Near|South|\d)", "", name), font=small, fill="#f4e8d0", anchor="mm")
    spare, key = ["#7ad0c8", "#c8d05a", "#6a8ae0", "#d08a50", "#90c070", "#c070a0"], 0
    for n, (who, path) in enumerate(sorted(routes.items())):
        colour = COLOURS.get(who) or spare[n % len(spare)]
        off = (n % 5 - 2) * .02
        pen.line([at(x + off, z + off) for x, z, _ in path], fill=colour, width=4)
        still, count = None, 0
        for x, z, line in path:
            count = count + 1 if still and math.hypot(x - still[0], z - still[1]) < .02 else 1
            still = (x, z)
            if count == 12:
                X, Z = at(x + off, z + off)
                pen.ellipse([X - 8, Z - 8, X + 8, Z + 8], fill=colour, outline="black")
                pen.text((X + 10, Z - 12), str(line), font=small, fill=colour, stroke_width=3, stroke_fill="black")
        pen.text(((w + 1.7 * M) * S, (.7 + n * .32) * S), who, font=font, fill=colour)
    pen.text((20, 14), "Dots: where somebody stands. The number is the line.", font=font, fill="#f4e8d0")
    image.save(picture)
    print(picture, image.size)


main(*sys.argv[1:])
