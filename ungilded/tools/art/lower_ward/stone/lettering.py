"""The tavern board's lettering, drawn from strokes. To change the name, change LINES and add any new letter to GLYPHS.

A glyph is (width, strokes). A stroke is a list of points; each point is x, y in pixels of a capital 24 high whose foot is y 24.
Small letters run from y 9 to 24 and hang to 32. "c" gives an arc: centre, radii, first and last angle in degrees (0 east, 90 down).
"""
import math


def arc(cx, cy, rx, ry, a, b):
    n = max(6, int(abs(b - a) / 12))
    return [(cx + rx * math.cos(math.radians(a + (b - a) * i / n)), cy + ry * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]


GLYPHS = {
    "B": (17, [[(4, 1), (4, 23)], [(0, 1), (8, 1)] + arc(9, 6, 5.2, 5, -90, 90) + [(4, 11)], [(4, 11), (9, 11)] + arc(9, 17, 6.3, 6, -90, 90) + [(0, 23)]]),
    "L": (14, [[(4, 1), (4, 23)], [(0.5, 1), (8, 1)], [(0.5, 23), (12.5, 23), (12.5, 18)]]),
    "T": (14, [[(7, 1), (7, 23)], [(1, 4), (1, 1), (13, 1), (13, 4)], [(4, 23), (10, 23)]]),
    "y": (13, [[(1.5, 9), (6.5, 22)], [(12, 9), (6, 25), (4, 30), (0.5, 30.5)]]),
    "g": (13, [arc(6, 15.5, 4.8, 6.3, 0, 360), [(11, 9), (11, 26)] + arc(6.2, 26, 4.8, 5, 0, 160)]),
    "o": (13, [arc(6.3, 16.2, 5.2, 6.8, 0, 360)]),
    "n": (13, [[(2, 9), (2, 23)], arc(6.6, 14.5, 4.6, 5, -170, 0) + [(11.2, 23)]]),
    "e": (13, [[(1.5, 16), (11.3, 16)] + arc(6.4, 16.2, 5, 6.8, 0, -310)]),
    "i": (5, [[(2.2, 9), (2.2, 23)], [(2.2, 3), (2.2, 4)]]),
    "h": (13, [[(2, 0), (2, 23)], arc(6.6, 14.5, 4.6, 5, -170, 0) + [(11.2, 23)]]),
    "t": (10, [[(4, 3), (4, 20)] + arc(7, 19.5, 3, 3.5, 180, 40), [(0.5, 9.5), (8.5, 9.5)]]),
}
# text, top row, size, stroke width, space between letters
LINES = [("The", 3, 0.5, 2.0, 2), ("Bygone Light", 18, 1.0, 3.4, 2)]
SPACE = 8


def near(x, y, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / ((dx * dx + dy * dy) or 1)))
    return math.hypot(x - a[0] - dx * t, y - a[1] - dy * t)


def place(w, h):
    """The set of pixels that the letters cover on a face w by h, each line in the middle."""
    out = set()
    for text, top, size, stroke, gap in LINES:
        wide = sum((SPACE if c == " " else GLYPHS[c][0]) * size + gap for c in text) - gap
        assert wide <= w - 6, wide
        left = (w - wide) / 2
        for c in text:
            if c == " ":
                left += SPACE * size + gap
                continue
            for s in GLYPHS[c][1]:
                pts = [(left + p[0] * size, top + p[1] * size) for p in s]
                for a, b in zip(pts, pts[1:]):
                    for y in range(int(min(a[1], b[1]) - 4), int(max(a[1], b[1]) + 5)):
                        for x in range(int(min(a[0], b[0]) - 4), int(max(a[0], b[0]) + 5)):
                            if near(x + 0.5, y + 0.5, a, b) <= stroke / 2:
                                out.add((x, y))
            left += GLYPHS[c][0] * size + gap
    return out
