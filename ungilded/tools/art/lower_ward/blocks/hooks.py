"""Writes the lists of people and things in design/world/lower_ward/WARD_HOOKS.md, between its two marks. build_blocks.py calls it."""
import os, re

# What each person is and does. A name that is not here shows as "?" in the list.
DOES = {
    "warden": "guard, stands at the wide stair", "pass1": "first in the queue at the pass clerk's hatch", "pass2": "in the same queue", "pass3": "last in the same queue", "drinker": "stands outside the tavern", "mate": "talks with the drinker", "sweeper": "sweeps the tavern street",
    "child": "child, plays by the pump and runs to the market and back", "stallholder": "sells pots", "foodseller": "sells food", "buyer": "looks at the candle maker's rack", "washer": "washes at the trough", "washer2": "washes at the trough", "laundress": "hangs a sheet on the low rope", "pumpgirl": "works the pump",
    "beggar": "sits at the end of the cooper's alley", "blind": "sits under the lantern of house E, across from the tavern", "idler": "old man, warms his hands at the oven", "dough": "girl at the barrow", "storeman": "by the guild store's door", "porter2": "rests by the hoist",
    "cooper": "drives a hoop onto a barrel", "coopermate": "the cooper's helper, stands", "neighbour": "by house G's door", "home_child": "child by house G's door", "tipgirl": "at the rubbish tip", "coalman": "shovels coal at the guild coal gate", "stone_woman": "old woman by the old garden wall of the king's time",
    "friend": "the Friend, for the story steps", "cleric": "the Cleric, tends the sick man", "sick": "lies on the bench", "waiting1": "at the rope", "waiting2": "child at the rope", "waiting3": "foundry hand at the rope, coughs", "waiting4": "sits by the straw bed",
    "raker": "stands on the plank and rakes the drain", "tanner1": "scrapes a hide", "tanner2": "stirs a vat", "carrier": "carries water from the pump to the washhouse", "porter": "carries sacks from the guild store to the wide stair", "doughcarrier": "carries dough along the back lane to the oven"}
SILENT = {"tanner1", "tanner2"}


def write(root, people, scene, looks):
    path = os.path.join(root, "design", "world", "lower_ward", "WARD_HOOKS.md")
    if not os.path.exists(path): return
    rows = ["| Scene name | Sprite | Clip | x, z | Does | Player can talk to them |", "|---|---|---|---|---|---|"]
    spots = dict(re.findall(r'\[node name="(\w+)" type="Marker3D" parent="People"\]\ntransform = Transform3D\(1, 0, 0, 0, 1, 0, 0, 0, 1, ([^)]*)\)', scene))
    walks = {}
    for name, body in re.findall(r'\[node name="(\w+)" parent="People"[^\n]*instance=ExtResource\("person"\)\]\n(.*?)\n\n', scene + "\n\n", re.S):
        if "\nPath = " not in body: continue
        ends = re.findall(r'"\.\./(\w+)"', body)
        walks[name] = (re.search(r'who_(\w+)"', body)[1], " to ".join(", ".join(spots[e].split(", ")[::2]) for e in ends))
    listed = [(n, who, clip, f"{x:g}, {z:g}") for n, who, clip, x, z, _ in people if n not in walks] + [(n, who, "walks", at) for n, (who, at) in walks.items()]
    for name, who, clip, at in listed:
        back = name in SILENT or name.startswith("crowd") and name != "crowd0"
        does = DOES.get(name) or ("waits at the rope" if name.startswith("crowd") else "?")
        rows.append(f"| {name} | {who} | {clip} | {at} | {does} | {'no, out of reach' if back else 'yes'} |")
    rows += ["", "| Thing | x, z | Box of the key |", "|---|---|---|"] + [f"| {n} | {x:g}, {z:g} | {w:g} x {d:g} |" for n, x, z, w, d in looks]
    text = open(path, encoding="utf-8").read()
    a, b = "<!-- lists: written by build_blocks.py -->", "<!-- end of lists -->"
    text = text[:text.index(a) + len(a)] + "\n" + "\n".join(rows) + "\n" + text[text.index(b):]
    open(path, "w", encoding="utf-8", newline="\n").write(text)
