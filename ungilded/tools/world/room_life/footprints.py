"""What of each model of the tables stands in a creature's way, for dress.py. Writes footprints.json. In three steps, with a folder to work in:

    python tools/world/room_life/footprints.py list <folder>
    Godot --headless --path . -s res://tools/world/room_life/footprints.gd -- <folder>
    python tools/world/room_life/footprints.py <folder>

The answer is a list of 0.1 m columns of the model at size 1: [x, z, bits], bit n standing for the height from n to n + 1 tenths over the
model's own origin."""
import json, pathlib, sys
import numpy as np

STEP, LEVELS = 0.1, 40


def columns(faces):
    out = {}
    for tri in faces.reshape(-1, 3, 3).astype(float):
        longest = max(np.linalg.norm(tri[i] - tri[i - 1]) for i in range(3))
        n = max(1, int(np.ceil(longest / (STEP * .5))))
        i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1)); keep = i + j <= n; i, j = i[keep] / n, j[keep] / n
        points = tri[0] + i[:, None] * (tri[1] - tri[0]) + j[:, None] * (tri[2] - tri[0])
        cells = np.unique(np.floor(points / STEP + 1e-6).astype(int), axis=0)
        for x, y, z in cells:
            if 0 <= y < LEVELS: out[(int(x), int(z))] = out.get((int(x), int(z)), 0) | 1 << int(y)
    return [[x, z, bits] for (x, z), bits in sorted(out.items())]


def models():
    import dress, tables
    tables.load()
    flat = [piece for spec in dress.ROOMS.values() for item in spec["pieces"] for piece in (item if isinstance(item, list) else [item])]
    return [[name, dress.path(name)] for name in sorted({piece["model"] for piece in flat})]


if __name__ == "__main__":
    folder = pathlib.Path(sys.argv[-1])
    if sys.argv[1] == "list":
        (folder / "models.json").write_text(json.dumps(models())); sys.exit()
    index, data = json.loads((folder / "faces.json").read_text()), (folder / "faces.bin").read_bytes()
    feet = {name: columns(np.frombuffer(data, np.float32, size // 4, start)) for name, (start, size) in index.items()}
    (pathlib.Path(__file__).parent / "footprints.json").write_text(json.dumps(feet, separators=(",", ":")))
    print(len(feet), "models")
