"""Writes design/room_life/ROOMS.md from plan.py and the room layouts."""
import pathlib
import catalog, plan

OUT = pathlib.Path(__file__).parents[3] / "design/room_life/ROOMS.md"
KIND = {"search": "search", "use": "skill", "gather": "gather"}
REMOVED = [
    ("The punt in the cistern", "Two keepers never needed one. It was in the sample room only."),
    ("The stone stair box in desert, forest, snow and swamp rooms", "Nobody builds a stone box in the open. The stairs now go down through a door in a rock."),
    ("Boats elsewhere", "I looked through every Freeplay room and theme. None has a boat, and none gets one: no water in them is wide enough to row on."),
]

lines = ["# Freeplay rooms: who used them, what stands there, what can be found", "",
         "`tools/world/room_life/rooms_md.py` writes this file from `plan.py`. Edit the plan, not this file.", "",
         "Every room has one thing a hero says a line about. A visit deals the finds from the room's own list: none or one in an entrance, one in a fight room,",
         "two in a dead end, one small one in a camp, shop or trainer room, and the chest alone in a treasure room.", "",
         "## Props taken out", ""]
lines += [f"- {name}. {why}" for name, why in REMOVED]
theme = None
for key, room in catalog.rooms().items():
    if room["theme"] != theme:
        theme = room["theme"]
        lines += ["", f"## {theme}"]
    entry = plan.ROOMS[key]
    label, line = entry["look"][:2]
    lines += ["", f"### {room['name']} (`{key}`)", "", entry["story"], ""]
    lines += [f"- {prop}: {why}" for prop, why in entry["props"]]
    lines += ["", f"Look at: {label}. \"{line}\"", "", "Finds:", ""]
    for _, name, kind, ways, _ in entry["finds"]:
        lines.append(f"- {name} ({KIND[kind]})" + (": " + ", or ".join(f"{verb} ({skill})" for skill, verb in ways) if kind == "use" else f": {ways}" if ways else ""))
OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(len(plan.ROOMS), "rooms", OUT)
