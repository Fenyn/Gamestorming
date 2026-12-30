"""Marks squares of a room as blocked in Pf2e.Core, for scenery that stands on them:  python shut.py <room> x,y [x,y...]
H on plain ground, D on dirt, X on water, h on planks. Nothing else can be blocked. Row 0 is the far side."""
import glob, re, sys
import catalog
BLOCKED = {".": "H", ",": "H", '"': "H", ":": "D", "~": "X", "w": "X", "p": "h"}


def shut(key, squares):
    for file in glob.glob(catalog.DIR + "RoomCatalog.*.cs"):
        text = open(file, encoding="utf-8-sig", newline="").read(); start = text.find(f'Id = "{key}"')
        if start < 0: continue
        at = text.index("Rows = new[]", start); end = text.index("}", at); block = text[at:end]
        rows = re.findall(r'"((?:[^"\\]|\\.)*)"', block); plain = [r.replace('\\"', '"') for r in rows]; new = [list(r) for r in plain]
        for x, y in squares:
            i = len(rows) - 1 - y; c = new[i][x]
            if c in "hHXD": continue
            if c not in BLOCKED: raise SystemExit(f"{key} {x},{y} is '{c}'")
            new[i][x] = BLOCKED[c]
        # Two rows can read the same, so each is put back at its own place.
        quoted = iter('"' + "".join(row).replace('"', '\\"') + '"' for row in new)
        block = re.sub(r'"((?:[^"\\]|\\.)*)"', lambda _: next(quoted), block)
        open(file, "w", encoding="utf-8-sig" if open(file, "rb").read(3) == b"\xef\xbb\xbf" else "utf-8", newline="").write(text[:at] + block + text[end:])
        return
    raise SystemExit(f"no room {key}")


if __name__ == "__main__": shut(sys.argv[1], [tuple(map(int, a.split(","))) for a in sys.argv[2:]])
