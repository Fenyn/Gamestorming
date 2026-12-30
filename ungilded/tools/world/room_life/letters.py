"""Sets letters of a room's layout in Pf2e.Core:  python letters.py <room> x,y=<letter> [...]     Row 0 is the far side."""
import glob, re, sys
import catalog


def letters(key, squares):
    """squares: {(x, y): letter}."""
    for file in glob.glob(catalog.DIR + "RoomCatalog.*.cs"):
        text = open(file, encoding="utf-8-sig", newline="").read(); start = text.find(f'Id = "{key}"')
        if start < 0: continue
        at = text.index("Rows = new[]", start); end = text.index("}", at); block = text[at:end]
        rows = [list(r.replace('\\"', '"')) for r in re.findall(r'"((?:[^"\\]|\\.)*)"', block)]
        for (x, y), c in squares.items(): rows[len(rows) - 1 - y][x] = c
        quoted = iter('"' + "".join(row).replace('"', '\\"') + '"' for row in rows)
        block = re.sub(r'"((?:[^"\\]|\\.)*)"', lambda _: next(quoted), block)
        open(file, "w", encoding="utf-8-sig" if open(file, "rb").read(3) == b"\xef\xbb\xbf" else "utf-8", newline="").write(text[:at] + block + text[end:])
        return
    raise SystemExit(f"no room {key}")


if __name__ == "__main__": letters(sys.argv[1], {tuple(map(int, a.split("=")[0].split(","))): a.split("=")[1] for a in sys.argv[2:]})
