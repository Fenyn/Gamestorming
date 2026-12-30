"""Where the scripts read and write. PLAYER_CREATOR_OUT names the folder for the cells, draw.py sets it."""
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
HEROES = ROOT / "assets/sprites/heroes"
CELLS = Path(os.environ.get("PLAYER_CREATOR_OUT", HERE)) / "cells"
OUTFITS = ("jerkin", "tunic", "coat", "apron", "robe", "gambeson")
ARMORS = ("padded", "leather", "hide", "mail", "scale", "breastplate", "half_plate", "full_plate")


def asked(names, default):
    """The name given on the command line, else the one in OUTFIT, else the default."""
    return next((a for a in (*sys.argv[1:2], os.environ.get("OUTFIT")) if a in names), default)
