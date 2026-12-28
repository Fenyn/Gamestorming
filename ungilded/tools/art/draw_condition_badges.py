"""Draws the condition badges from code: one shape per condition on a 22x22 grid, none traced from another icon set.
A shape is a list of steps. A step adds cells and a step starting with "-" clears them.
r rectangle, e ellipse, p polygon, l line with its width last.
Writes the 512 px source icons and the 22 px tiles. Stops on a colour outside the lists, a stray speck or two shapes that are too alike.
brokenarmor has its own script, draw_broken_armor.py. Usage: python tools/art/draw_condition_badges.py [output folder]"""
import itertools
import sys
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "assets/ui/conditions"
CELLS, CELL, MARGIN = 22, 22, 14
CLEAR, FILL, RIM = "#00000000", "#222034", "#dbe3f2"
BONE, INK, RECESS = "#e6dcc6", "#0e1215", "#141a1f"

BUBBLE = "r 2 1 19 14|r 1 2 20 13|p 5 14 11 14 5 19"
SHAPES = {
    # damage kinds
    "acid": "p 10 1 11 1 14 6 14 8 12 10 9 10 7 8 7 6|r 1 13 20 20|-p 6 13 15 13 14 16 12 17 11 19 9 17 7 16|-r 3 13 3 14|-r 18 13 18 15|-r 8 6 8 7",
    "bleed": "p 8 2 14 10 14 14 11 17 5 17 2 14 2 10|p 17 11 20 16 20 18 18 20 16 20 14 18|-r 13 17 13 18|-r 4 11 4 14|-r 5 14 6 15",
    "bludgeoning": "p 9 1 20 8 17 13 6 6|l 12 8 4 20 2|-l 9 3 7 6 1|-l 18 8 16 11 1",
    "cold": "r 1 1 20 4|p 2 5 6 5 4 14|p 8 5 13 5 11 20 10 20|p 15 5 19 5 17 12|-r 9 6 9 11",
    "fire": "p 11 1 14 5 14 8 16 6 19 11 19 15 16 19 13 20 8 20 5 19 2 15 2 11 5 6 6 9 9 6|-p 11 11 14 15 13 18 8 18 7 15",
    "force": "e 7 7 14 14|p 10 1 11 1 14 4 7 4|p 10 20 11 20 14 17 7 17|p 1 10 1 11 4 14 4 7|p 20 10 20 11 17 14 17 7|r 10 4 11 5|r 10 16 11 17|r 4 10 5 11|r 16 10 17 11|-r 9 9 10 9|-r 9 10 9 10",
    "lightning": "p 10 1 17 1 13 8 18 8 6 20 9 12 4 12",
    "mental": "e 2 3 12 12|e 9 3 19 12|e 1 8 9 17|e 12 8 20 17|r 6 7 15 17|r 9 17 12 20|-l 10 3 10 14 1|-l 4 8 7 8 1|-l 7 8 7 10 1|-l 14 6 14 8 1|-l 14 8 17 8 1|-l 5 13 7 13 1|-l 13 13 16 13 1|-l 16 12 16 13 1",
    "negative": "l 4 4 17 17 3|l 17 4 4 17 3|e 1 3 4 6|e 3 1 6 4|e 15 1 18 4|e 17 3 20 6|e 1 15 4 18|e 3 17 6 20|e 17 15 20 18|e 15 17 18 20",
    "piercing": "p 10 1 11 1 11 3 10 3|r 9 1 12 6|r 5 6 16 8|r 8 9 13 13|p 8 14 13 14 11 20 10 20|r 1 12 5 15|r 16 12 20 15|-l 10 9 10 16 1",
    "poison": "r 4 17 18 20|r 3 18 19 19|r 14 13 18 17|r 6 12 17 15|r 5 9 8 14|r 5 4 9 11|e 5 1 13 8|r 12 4 15 6|r 16 5 17 5|p 18 4 18 4|p 18 6 18 6|-r 10 3 10 4|-r 5 16 13 16",
    "positive": "r 10 9 11 20|p 10 11 4 10 1 6 1 3 6 4 9 7|p 11 9 13 4 17 1 20 1 20 5 17 8|r 5 18 16 20|-l 3 5 8 9 1|-l 18 3 13 7 1",
    "slashing": "p 5 1 8 2 4 13 1 17 2 11|p 12 1 15 2 10 17 6 20 8 14|p 18 3 20 4 17 16 13 20 14 14",
    "sonicpng": "r 10 1 11 3|p 9 3 12 3 15 6 15 12 17 15 17 16 4 16 4 15 6 12 6 6|r 9 18 12 19|r 1 5 2 10|r 19 5 20 10|-l 8 7 8 12 1",
    "precision": "e 4 4 17 17|-e 6 6 15 15|r 10 1 11 7|r 10 14 11 20|r 1 10 7 11|r 14 10 20 11|r 10 10 11 11",
    "magic": "p 8 3 10 9 15 12 10 14 8 20 6 14 1 12 6 9|p 16 1 17 4 20 5 17 6 16 9 15 6 12 5 15 4|p 17 15 18 17 20 18 18 19 17 20 16 19 14 18 16 17",
    # attitudes: what the creature would say
    "helpful": BUBBLE + "|-e 6 3 10 7|-e 11 3 15 7|-p 6 6 15 6 11 11 10 11",
    "friendly": BUBBLE + "|-r 6 4 7 6|-r 14 4 15 6|-r 5 8 6 9|-r 15 8 16 9|-r 6 10 15 11|-r 7 9 8 10",
    "indifferent": BUBBLE + "|-r 4 7 6 9|-r 9 7 12 9|-r 15 7 17 9",
    "unfriendly": BUBBLE + "|-l 7 4 14 11 2|-l 14 4 7 11 2",
    "hostile": "p 1 3 5 4 6 1 10 3 14 1 15 4 20 2 18 7 20 11 17 12 17 16 12 14 6 20 6 14 1 15 3 10 1 7|-r 9 5 11 9|-r 9 11 11 12",
    # alignments
    "chaoticpng": "l 1 5 6 5 3|l 6 5 13 16 3|l 13 16 16 16 3|p 15 12 16 12 20 16 16 20 15 20|l 1 16 6 16 3|l 6 16 8 13 3|l 11 8 13 5 3|l 13 5 16 5 3|p 15 1 16 1 20 5 16 9 15 9",
    "evil": "r 10 1 11 20|p 10 1 11 1 13 5 8 5|r 3 9 18 11|r 3 5 5 10|r 16 5 18 10|p 3 1 6 5 2 5|p 18 1 19 5 15 5|r 9 14 12 15",
    "good": "e 5 7 16 18|-r 1 14 20 20|r 1 15 20 16|r 5 18 16 19|r 10 1 11 4|l 3 4 5 6 2|l 18 4 16 6 2|r 1 10 2 11|r 19 10 20 11",
    "lawful": "r 2 1 19 3|r 4 4 17 5|r 6 6 15 16|r 4 17 17 18|r 2 19 19 20|-r 8 7 8 15|-r 13 7 13 15|-r 10 7 11 15|r 10 7 10 15",
    # conditions
    "blinded": "p 1 11 6 6 10 5 11 5 15 6 20 11 15 16 11 17 10 17 6 16|-e 7 7 14 14|e 9 9 12 12|-l 3 19 18 2 4|l 3 19 18 2 2",
    "broken": "e 1 1 20 20|-p 11 0 13 0 9 7 14 11 10 15 12 21 10 21 8 15 11 11 7 7|-r 4 8 5 12|-r 16 8 17 12",
    "charmed": "e 3 3 11 11|e 10 3 18 11|p 3 9 18 9 11 18 10 18|-l 1 17 20 4 3|l 1 17 19 4 1|p 16 2 20 2 20 6|r 1 15 2 19|r 1 18 5 19",
    "clumsy": "r 1 5 3 16|r 4 10 7 11|p 9 6 17 5 17 16 9 15 7 12 7 9|-r 14 6 14 15|r 18 15 20 17|r 8 19 20 20",
    "confused": "e 4 1 17 12|-e 8 5 13 9|-r 1 7 9 14|r 9 10 12 15|r 9 18 12 20|r 4 5 7 7",
    "controlled": "r 1 1 20 3|r 3 4 3 11|r 18 4 18 11|e 8 5 13 10|p 3 12 18 12 18 13 13 14 13 16 8 16 8 14 3 13|r 7 17 9 20|r 12 17 14 20|r 10 4 11 5|r 10 11 11 12",
    "dancing": "e 9 1 13 5|l 11 6 10 12 4|l 9 7 4 5 2|l 4 5 5 1 2|l 13 7 17 9 2|l 17 9 14 12 2|l 10 13 6 16 3|l 6 16 9 20 2|l 11 13 16 15 3|l 16 15 18 20 2",
    "dazzled": "p 10 1 11 1 13 6 17 4 15 8 20 10 20 11 15 13 17 17 13 15 11 20 10 20 8 15 4 17 6 13 1 11 1 10 6 8 4 4 8 6|-e 8 8 13 13|r 10 10 11 11",
    "deafened": "e 2 1 14 12|p 2 7 14 7 11 13 10 18 7 20 4 18 3 13|-r 5 4 11 5|-r 4 5 5 9|-r 11 5 11 7|-r 9 7 11 8|-r 8 8 9 9|-r 7 11 8 15|-r 6 15 7 16|l 14 14 20 20 2|l 20 14 14 20 2",
    "doomed": "r 3 1 18 3|r 3 18 18 20|p 5 4 16 4 16 6 12 10 12 11 16 15 16 17 5 17 5 15 9 11 9 10 5 6|-r 7 4 14 6|-r 8 7 13 7|r 10 4 11 4|-r 9 12 9 13|-r 12 12 12 13|-r 7 14 8 14|-r 13 14 14 14",
    "drained": "p 1 2 10 4 11 4 20 2 20 6 17 8 4 8 1 6|p 4 8 8 8 6 15|p 13 8 17 8 15 15|r 10 8 11 9|p 6 17 7 18 6 20 5 18|p 15 17 16 18 15 20 14 18",
    "drunk": "r 3 6 14 20|e 1 2 8 8|e 6 1 12 7|e 10 3 16 8|r 15 9 19 11|r 18 9 20 17|r 15 15 19 17|-r 6 10 6 17|-r 11 10 11 17|-r 3 9 14 9",
    "dying": "e 2 1 19 15|r 6 13 15 20|-e 5 7 9 11|-e 12 7 16 11|-p 10 12 11 12 12 14 9 14|-r 8 17 8 20|-r 13 17 13 20",
    "encumbered": "e 2 1 19 6|r 4 5 17 20|r 2 11 19 18|-r 4 7 17 7|-r 6 12 15 12|-r 6 12 6 17|-r 15 12 15 17|-r 6 17 15 17|-r 7 1 7 6|-r 14 1 14 6|-r 10 13 11 14",
    "enfeebled": "r 4 17 6 20|r 1 14 9 15|r 4 6 7 14|p 4 7 6 3 10 1 14 1 18 4 20 9 20 13 18 18 16 13 16 9 14 6 11 5 8 7 7 10 4 10|-l 5 9 5 12 1",
    "fascinated": "l 4 1 10 9 1|l 17 1 11 9 1|e 5 8 16 19|-e 7 10 14 17|e 9 12 12 15|r 2 14 3 18|r 18 14 19 18|r 3 18 4 20|r 17 18 18 20",
    "fatigued": "p 11 1 14 5 13 8 9 8 8 5|r 10 9 11 11|r 6 11 15 17|r 4 14 6 17|r 15 12 17 15|r 2 18 19 20|-r 8 11 8 15|-r 12 11 13 12",
    "fleeing": "r 1 1 12 3|r 1 1 3 20|r 1 18 12 20|r 10 1 12 5|r 10 16 12 20|r 6 9 15 12|p 14 5 20 10 20 11 14 16",
    "fleetfooted": "r 11 3 18 12|p 11 12 18 12 20 15 20 17 11 17|r 11 19 20 20|r 11 17 13 20|-r 11 5 18 5|p 1 3 9 5 9 8 4 7|p 2 9 9 9 9 12 5 12|p 4 14 9 13 9 16 7 16",
    "frightened": "p 2 9 1 3 5 6 6 1 9 5 11 1 13 5 16 1 17 6 20 3 19 9 19 14 15 20 6 20 2 14|-e 4 8 9 13|-e 12 8 17 13|r 6 10 7 11|r 14 10 15 11|-e 8 15 13 19",
    "grabbed": "r 9 1 12 20|r 3 5 17 17|r 2 7 18 16|-r 7 8 18 8|-r 7 11 18 11|-r 7 14 18 14|-r 3 5 3 5|-r 6 8 6 14|r 14 3 17 6|-r 9 4 12 4|-r 9 18 12 18",
    "hidden": "p 10 1 11 1 17 6 18 13 20 20 1 20 3 13 4 6|-p 10 5 11 5 15 8 15 13 11 16 10 16 6 13 6 8|r 8 9 9 10|r 12 9 13 10",
    "immobilized": "e 7 7 20 20|-r 10 10 11 12|-r 12 10 13 10|e 1 1 6 5|-r 3 3 4 3|e 5 4 10 8|-r 7 6 8 6",
    "inspired": "r 3 1 5 20|p 6 2 20 2 16 7 20 12 6 12|-p 11 4 12 6 14 6 12 8 13 10 11 9 9 10 9 8 8 6 10 6",
    "invisible": "r 8 1 13 2|r 6 3 7 4|r 14 3 15 4|r 6 7 7 8|r 14 7 15 8|r 4 11 6 12|r 15 11 17 12|r 3 14 4 17|r 17 14 18 17|r 3 19 6 20|r 9 19 12 20|r 15 19 18 20",
    "obscured": "e 1 5 9 12|e 5 1 14 11|e 11 4 20 12|r 4 9 17 12|r 1 14 14 15|r 17 14 20 15|r 4 18 7 19|r 10 18 18 19",
    "offguard": "e 8 4 13 9|p 9 10 12 10 14 13 14 18 7 18 7 13|p 1 7 1 15 5 11|p 20 7 20 15 16 11",
    "paralyzed": "p 6 1 15 1 20 6 20 15 15 20 6 20 1 15 1 6|-r 6 5 9 16|-r 12 5 15 16",
    "petrified": "e 7 1 14 9|r 9 9 12 11|p 6 11 15 11 19 14 19 16 2 16 2 14|r 4 18 17 20|-l 13 2 11 4 1|-l 11 4 12 6 1|-l 14 12 12 14 1|-l 12 14 13 16 1|-l 6 13 7 14 1",
    "plagued": "e 7 1 14 6|r 8 7 13 9|e 8 8 13 20|p 7 8 1 11 1 17 4 18 7 13|p 14 8 20 11 20 17 17 18 14 13|-r 8 3 8 4|-r 13 3 13 4|-r 8 12 13 12|-r 8 15 13 15|r 3 3 4 4|r 4 4 7 6|r 17 3 18 4|r 14 4 17 6",
    "prone": "e 1 12 6 17|r 8 13 20 17|r 5 16 8 17|-r 14 15 20 15|r 1 19 20 20|r 9 1 12 5|p 6 6 15 6 11 10 10 10",
    "protected": "e 1 1 20 26|-e 4 4 17 26|r 1 19 20 20|-r 0 21 21 21|e 9 7 12 10|p 9 11 12 11 14 14 14 17 7 17 7 14",
    "quickened": "p 1 2 5 2 11 10 11 11 5 19 1 19 6 11 6 10|p 10 2 14 2 20 10 20 11 14 19 10 19 15 11 15 10",
    "sickened": "e 2 1 19 16|-l 5 5 8 7 1|-l 8 7 5 9 1|-l 16 5 13 7 1|-l 13 7 16 9 1|-r 7 11 14 12|r 8 12 13 19|r 6 18 15 20|-r 7 13 7 17|-r 14 13 14 17",
    "slowed": "e 5 2 17 14|r 2 16 20 19|r 1 10 3 19|r 1 5 1 9|r 4 6 4 9|r 3 9 4 11|-r 8 5 14 5|-r 14 5 14 11|-r 8 11 14 11|-r 8 7 8 11|-r 8 7 11 7|-r 11 7 11 9",
    "stunned": "e 5 9 16 20|-r 8 13 8 16|-r 13 13 13 16|r 10 1 11 6|r 8 3 13 4|r 3 5 4 10|r 1 7 6 8|r 17 5 18 10|r 15 7 20 8",
    "stupified": "p 10 1 11 1 15 11 6 11|r 4 11 17 12|e 5 10 16 20|-r 4 13 17 13|-r 8 15 8 16|-r 13 15 13 16|-r 9 18 12 18|-r 10 4 11 6|-r 9 7 12 8|r 10 7 11 7",
    "unconscious": "r 1 8 11 10|p 8 10 11 10 5 18 1 18|r 1 18 11 20|r 13 1 20 2|p 18 3 20 3 15 8 13 8|r 13 9 20 10",
    "wounded": "l 5 16 16 5 8|e 1 12 9 20|e 12 1 20 9|-l 6 9 12 15 1|-l 9 6 15 12 1|-r 10 9 10 9|-r 12 10 12 10|-r 9 11 9 11|-r 11 12 11 12",
}


def draw(steps):
    mask = Image.new("1", (CELLS, CELLS))
    pen = ImageDraw.Draw(mask)
    for step in steps.split("|"):
        on = not step.startswith("-")
        kind, *values = step.lstrip("-").split()
        v = [int(n) for n in values]
        if kind == "r": pen.rectangle(v, fill=on)
        elif kind == "e": pen.ellipse(v, fill=on)
        elif kind == "p" and len(set(zip(v[::2], v[1::2]))) == 1: pen.point(v[:2], fill=on)
        elif kind == "p": pen.polygon(v, fill=on, outline=on)
        elif kind == "l": pen.line(v[:4], fill=on, width=v[4])
        else: raise ValueError(step)
    return {(x, y) for y in range(CELLS) for x in range(CELLS) if mask.getpixel((x, y))}


def rgba(code):
    return tuple(int(code[i:i + 2], 16) for i in range(1, len(code), 2)) + ((255,) if len(code) == 7 else ())


def near(x, y):
    return ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))


def specks(cells):
    left = set(cells)
    while left:
        part, edge = set(), [left.pop()]
        while edge:
            cell = edge.pop()
            part.add(cell)
            for a in (-1, 0, 1):
                for b in (-1, 0, 1):
                    if (n := (cell[0] + a, cell[1] + b)) in left:
                        left.remove(n)
                        edge.append(n)
        if len(part) < 3:
            yield part


def check(image, allowed):
    extra = {c for _, c in image.getcolors()} - {rgba(c) for c in allowed}
    assert not extra, f"colours outside the list: {extra}"


def main():
    drawn = {name: draw(steps) for name, steps in SHAPES.items()}
    (OUT / "tiles").mkdir(parents=True, exist_ok=True)
    problems = [f"{name}: speck {sorted(p)}" for name, cells in drawn.items() for p in specks(cells)]
    for (a, one), (b, two) in itertools.combinations(drawn.items(), 2):
        if (apart := len(one ^ two)) < 32:
            problems.append(f"{a} and {b} differ by only {apart} cells")
    for name, cells in drawn.items():
        source = Image.new("RGBA", (512, 512), rgba(CLEAR))
        tile = Image.new("RGBA", (CELLS, CELLS), rgba(RECESS))
        for y in range(CELLS):
            for x in range(CELLS):
                filled = (x, y) in cells
                if not filled and not any(n in cells for n in near(x, y)):
                    continue
                left, top = MARGIN + CELL * x, MARGIN + CELL * y
                source.paste(rgba(FILL if filled else RIM), (left, top, left + CELL, top + CELL))
                tile.putpixel((x, y), rgba(BONE if filled else INK))
        check(source, (CLEAR, FILL, RIM))
        check(tile, (BONE, INK, RECESS))
        source.save(OUT / f"{name}.png")
        tile.save(OUT / "tiles" / f"{name}.png")
    print(f"drew {len(drawn)} badges to {OUT}")
    if problems:
        sys.exit("\n".join(problems))


if __name__ == "__main__":
    main()
