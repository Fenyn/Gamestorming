"""The mark over the leader's head when a fish bites, drawn from code. Only the colours below are allowed."""
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "assets/fishing/bite_mark.png"
COLOURS = {".": (0, 0, 0, 0), "o": (46, 28, 44, 255), "w": (237, 247, 255, 255), "s": (182, 203, 227, 255)}
MARK = """
.oooo.
owwwwo
owwwso
owwwso
owwwso
owwwso
.owwo.
.owso.
.owso.
..oo..
.oooo.
.owwo.
.owso.
.oooo.
""".split()

image = Image.new("RGBA", (len(MARK[0]), len(MARK)))
image.putdata([COLOURS[letter] for row in MARK for letter in row])
image.save(OUT)
