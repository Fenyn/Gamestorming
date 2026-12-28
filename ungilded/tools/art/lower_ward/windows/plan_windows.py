"""Choose a kind and a light for every window that find_windows found. Writes plan.json for put_windows.gd.

    python tools/art/lower_ward/windows/plan_windows.py [folder of windows.json]

Who lives there decides: guild brick has iron grids and bars; the king's stone has slits, bars and walled-up holes; old timber houses let by the
room mix their windows; the late board houses have no glass. No window is like the one beside it or under it.
"""
import collections
import json
import random
import sys
from pathlib import Path

HERE = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parent
WINDOWS = json.loads((HERE / "windows.json").read_text())
R = random.Random(29)
# Kinds and their share for each house. A house that has more than one stuff in its walls has a list for each.
GUILD = dict(factory=5, bars=3, bricked=1.5, boarded=1)
STONE_HOLE = dict(slit=3, bars=4, bricked=2, boarded=0.8)
HOUSES = {
    "tavern": dict(pale=8, ajar=1.6, shut=1.6),
    # Guild brick: foundry, coal store, workers' tenements.
    "house_w": dict(factory=6, bars=3, bricked=2, boarded=0.7), "house_x": dict(factory=4, bars=4, bricked=2, shut=1.2, boarded=0.8),
    "house_e": dict(panes=4, rag=2.5, factory=2.5, sacking=1.5, bricked=1, shut=1.5), "house_p": dict(factory=2, panes=3, bricked=1.5, rag=2, shut=1.5, bars=1),
    # The king's stone: guild store, Cleric, tannery.
    "house_d": dict(bars=5, bricked=2, shut=2, panes=1), "house_f": dict(lattice=4, bars=2, bricked=1, shut=1, bullseye=1.5), "house_r": dict(bars=3, boarded=2, shut=2.5, bricked=2, oilcloth=1.5),
    # Old timber, let by the room.
    "house_b": dict(lattice=3, ajar=3, panes=2, shut=2), "house_c": dict(bars=3, panes=4, bullseye=2, shut=1), "house_k": dict(ajar=3, panes=2, shut=2, oilcloth=1.5, rag=1.5),
    "house_l": dict(bullseye=2, shut=2, rag=2), "house_m": dict(lattice=2, rag=2.5, boarded=2, panes=2, oilcloth=2), "house_n": dict(panes=3, ajar=3, bullseye=2, rag=2, bricked=1),
    "house_o": dict(lattice=4, shut=2, ajar=1.5, bullseye=2), "house_q": dict(ajar=2, panes=2.5, boarded=1.5, sacking=1.5, rag=2), "house_t": dict(panes=3, oilcloth=2.5, ajar=2, shut=1.5),
    "house_u": dict(bullseye=2.5, ajar=3, lattice=2, panes=2),
    # Late boards: no glass.
    "house_g": dict(oilcloth=4, sacking=3, shut=2.5, boarded=1.5), "house_j": dict(shut=2, boarded=1), "house_s": dict(sacking=4, boarded=2, oilcloth=2.5, shut=1),
    "house_v": dict(oilcloth=3, shut=3, sacking=1.5), "house_y": dict(boarded=2.5, oilcloth=3, shut=2, sacking=1.5), "house_z": dict(shut=3, oilcloth=3, sacking=3, boarded=1.5),
    "covered_bridge": dict(oilcloth=1, panes=1),
}
LATE = {"house_g", "house_j", "house_s", "house_v", "house_y", "house_z"}
BLUE = {"house_c"}
DARK_WOOD = {"house_d", "house_n", "house_o", "house_x", "house_y", "house_l"}
TONES = {"tallow": 3, "corner": 3, "ember": 2.2, "grey": 1.8}
CLOTH = {"grey": 3, "ember": 2, "tallow": 1.5}
# Windows that a street light in w1_ward stands for: house, side, place of the light in the house. They stay lit, in pale tallow.
LAMPS = [("house_d", "s", (3.6, 2.2, 5.9), "bars"), ("tavern", "e", (11.3, 2.0, 9.6), "pale"), ("house_q", "s", (1.8, 1.7, 6.8), "panes"), ("house_z", "e", (9.8, 1.7, 1.0), "oilcloth")]
# Shop hatches: one low window each on the street side of the rag shop and the candle maker.
HATCHES = [("house_s", "n"), ("house_v", "n"), ("house_y", "e")]


def pick(weights, not_these=()):
    left = {k: v for k, v in weights.items() if k not in not_these} or weights
    return R.choices(list(left), list(left.values()))[0]


def along(w):
    return w["at"][2] if w["side"] in "ew" else w["at"][0]


plan = []
windows = [w for w in WINDOWS if w["house"] in HOUSES and w["region"] not in ("tavern_glass", "door_glass")]
force = {}
for house, side, at, kind in LAMPS:
    near = min((w for w in windows if w["house"] == house and w["side"] == side), key=lambda w: sum((a - b) ** 2 for a, b in zip(w["at"], at)))
    force[near["id"]] = (kind, "tallow")
for house, side in HATCHES:
    low = [w for w in windows if w["house"] == house and w["at"][1] < 2.4 and w["w"] > 0.6 and w["id"] not in force]
    low.sort(key=lambda w: (w["side"] != side, w["at"][1]))
    if low: force[low[0]["id"]] = ("hatch", "ember")
windows.sort(key=lambda w: (w["house"], w["side"], round(w["at"][1] / 2.5), along(w)))
done = []
skip = set()
for i, w in enumerate(windows):
    if w["id"] in skip: continue
    hole = w["region"] in ("dark_arch", "dim_arch", "lit_arch_a", "lit_arch_b") and w.get("wall_z", 0) > 0.1
    arched = w["region"] == "arch_frame" or w["region"].endswith("_arch") or w["region"].startswith("lit_arch")
    arched = arched and w["tris"] > 2 or w["region"] == "arch_frame"
    if hole and w["w"] > 1 and w["h"] > 1.5: continue  # behind the doors of a hoist
    late = w["house"] in LATE
    same = [d for d in done if d["house"] == w["house"] and d["side"] == w["side"]]
    twin = next((d for d in same if abs(d["at"][1] - w["at"][1]) < 0.05 and abs(along(d) - along(w)) < (d["w"] + w["w"]) / 2 + 0.03 and abs(sum((a - b) * n for a, b, n in zip(d["at"], w["at"], w["n3"]))) < 0.03), None)
    near = [d["kind"] for d in same if abs(along(d) - along(w)) < 2.6 and abs(d["at"][1] - w["at"][1]) < 1.0 or abs(along(d) - along(w)) < 1.2 and abs(d["at"][1] - w["at"][1]) < 3.4]
    weights = dict(HOUSES[w["house"]])
    wall = w.get("wall", "none")
    if hole: weights = dict(STONE_HOLE)
    elif w["house"] in ("house_w", "house_x") and wall not in ("brick", "brick_light", "hall"): weights = dict(panes=2, boarded=1, shut=1, rag=1.5)
    elif w["house"] in ("house_d", "house_f", "house_r") and wall not in ("hall", "stone_shade"): weights.update(oilcloth=1.5, rag=1.5, panes=1.5, bricked=0.01)
    elif w["node"] == "roof" and not late and w["house"] != "tavern": weights.update(boarded=weights.get("boarded", 0) + 1.5, shut=weights.get("shut", 0) + 1)
    if wall in ("plaster", "clap", "boards", "boards_soot", "slate", "tin", "dark_boards", "shingle", "plaster_light"):
        for k in ("bricked", "factory"): weights.pop(k, None)
    if w["back"]: weights.pop("factory", None)
    if min(w.get("left", 0), w.get("right", 0)) < 0.25 and max(w.get("left", 0), w.get("right", 0)) < 0.4: weights.pop("ajar", None)
    if w["w"] < 0.45:
        for k in ("factory", "ajar", "shut", "rag", "hatch"): weights.pop(k, None)
    if not weights: weights = dict(panes=1, boarded=1) if not late else dict(oilcloth=1, boarded=1)
    lit = R.random() < {"lit": 0.72, "dim": 0.42, "dark": 0.055}[w["lit"]]
    if twin:
        kind, tone = twin["kind"], twin["tone"]
        if w["id"] in force: kind, tone = force[w["id"]]; twin["kind"], twin["tone"] = kind, tone
    else:
        kind = pick(weights, near)
        if lit and kind in ("bricked", "boarded"): kind = pick(weights, near + ["bricked", "boarded"])
        if kind in ("bricked", "boarded"): lit = False
        tone = pick(CLOTH if kind in ("oilcloth", "sacking") else dict(tallow=1, ember=1) if kind in ("slit", "shut") else TONES) if lit else ""
        # A lit window beside another has another light.
        beside = [d["tone"] for d in same if abs(along(d) - along(w)) < 3 and d["tone"]]
        if tone in beside and R.random() < 0.7: tone = pick(TONES if kind not in ("oilcloth", "sacking") else CLOTH, beside)
        if w["id"] in force: kind, tone = force[w["id"]]
    if w["house"] == "house_m" and wall == "king": kind, tone = "church", ""
    o = dict(w, kind=kind, tone=tone, hole=hole, arched=arched, wood="beam_blue" if w["house"] in BLUE and w["atlas"] == "timber" else "beam_dark" if w["house"] in DARK_WOOD else "beam", new_w=w["w"], new_h=w["h"], shift=0.0)
    flat = not hole and not w["back"] and w["region"] != "arch_frame"
    if kind == "factory" and flat:
        if twin and twin.get("kind") == "factory":
            # Two frames side by side become one wide grid.
            gap = along(w) - along(twin)
            twin["new_w"] += abs(gap); twin["twin_shift"] = [(a - b) / 2 for a, b in zip(w["at"], twin["at"])]
            o["kind"] = "none"
        else:
            free = max(0.0, min(w.get("left", 0), w.get("right", 0)) - 0.16)
            o["new_w"] = min(1.7, max(w["w"], w["w"] + 2 * free)); o["new_h"] = min(w["h"], max(0.7, w["h"] * R.uniform(0.62, 0.8)))
    elif flat and not twin:
        # Rooms were fitted out at different times: some windows are smaller than the opening the carpenter left.
        a, b = {"bullseye": (0.85, 0.8), "oilcloth": (1.0, R.choice([0.7, 0.9])), "sacking": (1.0, 0.92), "lattice": (R.choice([0.8, 1.0]), 1.0), "bars": (0.85, 0.72), "bricked": (1.0, 1.0),
                "hatch": (1.1, 0.95)}.get(kind, (1.0, R.choice([0.85, 1.0, 1.0])))
        o["new_w"], o["new_h"] = max(0.42, w["w"] * a), max(0.62, w["h"] * b)
    done.append(o)
out = [{k: d.get(k) for k in ("id", "house", "node", "mesh", "atlas", "surface", "region", "back", "corner", "across", "down", "n3", "w", "h", "wall", "wall_z", "left", "right", "kind", "tone", "hole", "arched", "wood", "new_w", "new_h", "twin_shift", "side", "at", "lit")} for d in done]
(HERE / "plan.json").write_text(json.dumps(out, indent=0))
C = collections.Counter
print(len(out), "windows; lit", sum(bool(d["tone"]) for d in done), C(d["tone"] for d in done))
print(C(d["kind"] for d in done))
for h in HOUSES: print(h, dict(C(d["kind"] for d in done if d["house"] == h)), "lit", sum(bool(d["tone"]) for d in done if d["house"] == h))
print("forced", [(d["id"], d["house"], d["side"], d["at"], d["w"], d["h"], d["kind"], d["tone"]) for d in done if d["id"] in force])
