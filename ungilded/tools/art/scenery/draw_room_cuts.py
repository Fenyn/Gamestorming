"""Shape the room props that take their surface from the flat sprites.

    python tools/art/scenery/draw_room_cuts.py
    Godot --headless --path . -s tools/art/scenery/save_room_cuts.gd

room_cuts.py has the tools; cuts_*.py have the props, a file for each pair of themes.
"""
import importlib
from pathlib import Path

import draw_rooms as R
import room_cuts

SETS = [importlib.import_module(p.stem) for p in sorted(Path(__file__).parent.glob("cuts_*.py"))]


def build():
    R.models.clear()
    for part in SETS:
        part.build()


if __name__ == "__main__":
    build()
    R.pack()
    build()
    room_cuts.finish()
