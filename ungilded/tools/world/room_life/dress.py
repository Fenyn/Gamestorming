"""Writes assets/rooms/<id>.tres, what a Freeplay room holds beyond its layout, from the tables beside this file and the words of plan.py.

    python tools/world/room_life/dress.py [room id...]

It stops at a room where a solid piece stands on a square people can walk on, where a find is out of reach, or where the pieces close a lane.
Needs sizes.json (sizes.gd writes it) and the room layouts of Pf2e.Core."""
import json, math, pathlib, re, sys
import catalog, plan

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parents[2]
OUT = ROOT / "assets/rooms"
SIZES = json.loads((HERE / "sizes.json").read_text())
FOLDERS = {"w": "scenery/ward/", "s": "scenery/sewer/", "r": "scenery/", "c": "room_cuts/", "t": "scenery/story/", "": "scenery/rooms/"}
FILMS = ("moss_", "stain", "crack_", "dust", "ash", "gap", "scorch", "tideline", "rust_run", "ice_", "dug", "mural", "prints", "carpet", "s/foam", "s/web", "s/worn", "s/rag_crumbs", "s/scrap", "s/grease",
         "s/tally", "s/lime_floor", "s/lime_wall", "s/lye", "s/drag", "w/puddle", "w/mud_track", "w/paving", "w/grime", "r/life_ruts", "r/life_lily", "r/life_foam", "r/life_road_grass", "r/rooms_drift", "w/rug")
SOFT = ("r/life_rush", "r/life_reed", "r/life_iris", "r/life_fern", "r/life_nettle", "r/bush_low", "r/grass", "r/life_bramble", "c/rooms_swamp_reed", "c/rooms_swamp_fern", "tuft", "dead_weed", "r/life_meadow", "r/life_crop")
SOLID_HIGH, SOLID_WIDE = 0.42, 0.5
WALLS, SHUT = "#T", "#ToIHXD"

ROOMS = {}


def dress(key, *pieces, lamps=(), finds=None, own=(), tidy=False):
    ROOMS[key] = dict(pieces=pieces, lamps=lamps, finds=finds or {}, own=own, tidy=tidy)


def p(model, x, z, turn=0, size=1.0, y=0.0, **o):
    """One piece. find: the find it shows the state of, after: only once that is used up. back or front: it keeps to that wall when the
    room is mirrored, z then counts from the wall. mz, mt: its place and turn in the mirrored room. solid=False: people step over it.
    trip: only trips from home show it, so the grass under it stays in Freeplay. outside: it stands on the land round the room."""
    return dict(model=model, x=x, z=z, turn=turn, size=size, y=y, **o)


def many(model, places, **o):
    """places: (x, z[, turn[, size[, y]]])."""
    return [p(model, *place, **o) for place in places]


class Room:
    """A layout, as written or mirrored. Row 0 of the board is the far side."""
    def __init__(self, data, mirrored):
        self.rows = data["rows"] if mirrored else data["rows"][::-1]
        self.w, self.h = len(self.rows[0]), len(self.rows)

    def at(self, x, y): return self.rows[y][x] if 0 <= x < self.w and 0 <= y < self.h else "#"
    def walk(self, x, y): return self.at(x, y) not in SHUT

    def wall(self, x, front):
        """The z of the wall face at x."""
        ys = range(self.h - 1, -1, -1) if front else range(self.h)
        for y in ys:
            if self.at(int(x), y) not in "#T+": return y + 1 if front else y
        raise ValueError(x)

    def wide(self):
        """The squares a two square wide body can reach from the exits."""
        fits = {(x, y) for x in range(-1, self.w) for y in range(-1, self.h) if all(self.at(a, b) not in SHUT for a in (x, x + 1) if 0 <= a < self.w for b in (y, y + 1) if 0 <= b < self.h)}
        fits = {f for f in fits if 0 <= f[0] < self.w - 1 and 0 <= f[1] < self.h - 1}
        parts = []
        while fits:
            seen, todo = set(), [fits.pop()]
            while todo:
                x, y = todo.pop(); seen.add((x, y))
                for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if n in fits: fits.discard(n); todo.append(n)
            parts.append(seen)
        return parts


def place(piece, room, mirrored, h):
    """x, z and turn of a piece in the room."""
    x, z, turn = piece["x"], piece["z"], piece["turn"]
    if piece.get("back"): return x, room.wall(x, False) + z, turn
    if piece.get("front"): return x, room.wall(x, True) - z, turn
    if not mirrored: return x, z, turn
    return x, piece.get("mz", h - z), piece.get("mt", 180 - turn)


def scale(piece): return piece["size"] if isinstance(piece["size"], tuple) else (piece["size"],) * 3


def covers(piece, x, z, turn):
    """The squares a solid piece takes most of."""
    if piece.get("solid") is False or piece["model"].startswith(FILMS + SOFT) or piece.get("after"): return []
    ox, oy, oz, w, high, d = SIZES[piece["model"]][:6]; sx, sy, sz = scale(piece)
    if piece["y"] + (oy + high) * sy < SOLID_HIGH or min(w * sx, d * sz) < SOLID_WIDE: return []
    a = math.radians(turn); c, s = math.cos(a), math.sin(a)
    mx, mz = (ox + w / 2) * sx, (oz + d / 2) * sz
    cx, cz = x + mx * c + mz * s, z - mx * s + mz * c
    hits = {}
    for i in range(12):
        for j in range(12):
            u, v = ((i + .5) / 12 - .5) * w * sx, ((j + .5) / 12 - .5) * d * sz
            q = math.floor(cx + u * c + v * s), math.floor(cz - u * s + v * c)
            hits[q] = hits.get(q, 0) + w * sx * d * sz / 144
    return [q for q, area in hits.items() if area > 0.3]


def check(key, data, pieces, finds):
    bad = []
    for mirrored in ((False,) if data["oneway"] else (False, True)):
        room, side = Room(data, mirrored), " mirrored" if mirrored else ""
        for piece in pieces:
            at = place(piece, room, mirrored, room.h)
            if not piece.get("outside") and room.at(math.floor(at[0] + .1 * math.sin(math.radians(at[2]))), math.floor(at[1] + .1 * math.cos(math.radians(at[2])))) == "#": bad.append(f"{piece['model']} at {at[0]:.1f},{at[1]:.1f}{side} is inside a wall")
            for q in covers(piece, *at):
                if room.walk(*q): bad.append(f"{piece['model']} at {at[0]:.1f},{at[1]:.1f}{side} stands on open square {q} '{room.at(*q)}'")
        for name, spot in finds.items():
            x, z, _ = place(spot, room, mirrored, room.h); q = math.floor(x), math.floor(z)
            if not any(room.walk(q[0] + i, q[1] + j) for i in (-1, 0, 1) for j in (-1, 0, 1)): bad.append(f"find {name}{side} at {q} is out of reach")
    def lanes(room):
        return sum(any(room.at(x + i, y + j) == "+" for x, y in part for i in (0, 1) for j in (0, 1)) for part in room.wide())
    before = Room(dict(data, rows=[re.sub("[HXD]", ".", row) for row in data["rows"]]), False)
    if lanes(Room(data, False)) > lanes(before): bad.append("the pieces close a lane two squares wide")
    return bad


def path(model):
    kind, _, name = model.rpartition("/")
    return f"assets/models/{FOLDERS[kind]}{name}.res"


def num(v): return f"{v:.4f}".rstrip("0").rstrip(".") if abs(v) > 5e-5 else "0"


def basis(turn, size, tip):
    a, b = math.radians(turn), math.radians(tip); c, s, u, v = math.cos(a), math.sin(a), math.cos(b), math.sin(b); x, y, z = size
    # Turn round the upright after tipping round the piece's own front.
    m = ((c * u, -c * v, s), (v, u, 0), (-s * u, s * v, c))
    return [m[r][k] * (x, y, z)[k] for r in range(3) for k in range(3)]


def write(key, data, spec):
    words, pieces, finds = plan.ROOMS[key], [], spec["finds"]
    for item in spec["pieces"]: pieces += item if isinstance(item, list) else [item]
    spots = {name: (dict(x=v[0], z=v[1], turn=0, **(v[2] if len(v) > 2 else {}))) for name, v in finds.items()}
    bad = check(key, data, pieces, spots)
    want = {"look"} | {f[0] for f in words["finds"]}
    if set(spots) != want: bad.append(f"finds {sorted(set(spots) ^ want)} do not match the plan")
    if data["kind"] == "DeadEnd" and len(want) < 4 or len(want) < 3: bad.append("too few finds")
    sides = [Room(data, m) for m in ((False,) if data["oneway"] else (False, True))]
    ext, subs = {}, []
    def res(kind, file): return ext.setdefault(file, (kind, f"r{len(ext)}"))[1]
    script = {n: res("Script", f"scripts/terrain/rooms/{n}.cs") for n in ("RoomDressing", "RoomPieces", "RoomLamp", "RoomFind", "RoomFindWay")}
    vec = lambda v: "Vector3(" + ", ".join(num(q) for q in v) + ")"
    def sub(body): subs.append(body); return f'SubResource("s{len(subs) - 1}")'
    groups = {}
    for piece in pieces: groups.setdefault((piece["model"], piece.get("find", ""), bool(piece.get("after")), piece.get("paint", "")), []).append(piece)
    drawn, bare = [], set()
    for (model, find, after, paint), of in groups.items():
        lines = [f'script = ExtResource("{script["RoomPieces"]}")', f'Mesh = ExtResource("{res("ArrayMesh", path(model))}")']
        if paint: lines.append(f'Paint = ExtResource("{res("Material", "assets/models/scenery/" + paint + ".tres")}")')
        if model.startswith(FILMS): lines.append("Shadow = false")
        if find: lines.append(f'Find = "{find}"')
        if after: lines.append("After = true")
        for i, room in enumerate(sides):
            spots3 = []
            for piece in of:
                x, z, turn = place(piece, room, i == 1, room.h); spots3 += basis(turn, scale(piece), piece.get("tip", 0)) + [x, piece["y"], z]
                if i == 0 and not model.startswith(FILMS) and not piece.get("trip"):
                    ox, _, oz, w, _, d = SIZES[model][:6]; r = max(w * scale(piece)[0], d * scale(piece)[2]) / 2
                    bare |= {(a, b) for a in range(math.floor(x - r * .8), math.floor(x + r * .8) + 1) for b in range(math.floor(z - r * .8), math.floor(z + r * .8) + 1)}
            each = [", ".join(num(v) for v in spots3[k:k + 12]) for k in range(0, len(spots3), 12)]
            lines.append(("MirroredPlaces" if i else "Places") + " = Array[Transform3D]([" + ", ".join(f"Transform3D({e})" for e in each) + "])")
        drawn.append(sub(("Resource", lines)))
    lamps = []
    for x, z, y, colour, energy, reach, *o in spec["lamps"]:
        lamp = dict(x=x, z=z, turn=0, **(o[0] if o else {})); at = [place(lamp, room, i == 1, room.h) for i, room in enumerate(sides)]
        lamps.append(sub(("Resource", [f'script = ExtResource("{script["RoomLamp"]}")', f"Place = {vec((at[0][0], y, at[0][1]))}", f"MirroredPlace = {vec((at[-1][0], y, at[-1][1]))}",
                                       f"Color = Color({', '.join(num(v) for v in colour)}, 1)", f"Energy = {num(energy)}", f"Range = {num(reach)}"])))
    listed = [("look", words["look"][0], "look", [], "")] + words["finds"]; made = []
    for name, label, kind, ways, sound in listed:
        if name not in spots: continue
        at = [place(spots[name], room, i == 1, room.h) for i, room in enumerate(sides)]
        lines = [f'script = ExtResource("{script["RoomFind"]}")', f'Id = "{name}"', f'Name = "{label}"', f'Kind = {("look", "search", "use", "gather").index(kind)}',
                 f"Place = {vec((at[0][0], 0, at[0][1]))}", f"MirroredPlace = {vec((at[-1][0], 0, at[-1][1]))}"]
        if kind == "look": lines += [f'{key} = "{text}"' for key, text in zip(("Line", "TripLine"), words["look"][1:])]
        if kind == "gather": lines.append(f'Material = "{ways}"')
        elif ways: lines.append(f'Ways = Array[ExtResource("{script["RoomFindWay"]}")]([' + ", ".join(
            sub(("Resource", [f'script = ExtResource("{script["RoomFindWay"]}")', f"Skill = {skill(s)}", f'Verb = "{verb}"'])) for s, verb in ways) + "])")
        if sound: lines.append(f'Sound = "{sound}"')
        if spots[name].get("cue"): lines.append(f"CueHeight = {num(spots[name]['cue'])}")
        made.append(sub(("Resource", lines)))
    pairs = lambda squares: "Array[Vector2i]([" + ", ".join(f"Vector2i({x}, {y})" for x, y in sorted(squares)) + "])"
    text = ['[gd_resource type="Resource" script_class="RoomDressing" format=3]', ""]
    text += [f'[ext_resource type="{kind}" path="res://{file}" id="{name}"]' for file, (kind, name) in ext.items()] + [""]
    for i, (kind, lines) in enumerate(subs): text += [f'[sub_resource type="{kind}" id="s{i}"]', *lines, ""]
    array = lambda what, items: f'Array[ExtResource("{script[what]}")]([{", ".join(items)}])'
    text += ["[resource]", f'script = ExtResource("{script["RoomDressing"]}")', f"Pieces = {array('RoomPieces', drawn)}", f"Lamps = {array('RoomLamp', lamps)}", f"Finds = {array('RoomFind', made)}",
             f"Bare = {pairs(bare)}", f"Own = {pairs(spec['own'])}"] + (["Tidy = true"] if spec["tidy"] else []) + [""]
    OUT.mkdir(exist_ok=True)
    (OUT / f"{key}.tres").write_text("\n".join(text), encoding="utf-8", newline="\n")
    print(f"{key}: {len(pieces)} pieces of {len(groups)} models, {len(made)} finds" + "".join("\n  CHECK " + b for b in dict.fromkeys(bad)))
    return not bad


def skill(name):
    names = re.findall(r"^\s+(\w+),?\s*$", re.search(r"enum Skill\b.*?\{(.*?)\n    \}", (pathlib.Path(catalog.CORE) / "Data/Skill.cs").read_text(encoding="utf-8-sig"), re.S).group(1), re.M)
    return names.index(name)


if __name__ == "__main__":
    import tables
    sys.modules["dress"] = sys.modules["__main__"]
    tables.load()
    rooms = catalog.rooms(); good = [write(key, rooms[key], spec) for key, spec in ROOMS.items() if len(sys.argv) < 2 or key in sys.argv[1:]]
    sys.exit(0 if all(good) else 1)
