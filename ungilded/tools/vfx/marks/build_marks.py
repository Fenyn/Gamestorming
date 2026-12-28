"""Decides what every effect leaves on the creature, the light and the floor, from the effect tables beside it and marks.txt.
Writes scripts/fx/ThreeMarkTable.cs and design/three-mark-vfx/INVENTORY.md. Run from ungilded/: python tools/vfx/marks/build_marks.py"""
import glob, os, re, collections

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(HERE + "/../../..")
HD = ROOT + "/tools/vfx/spells/hd/"
SCENES = ROOT + "/scenes/fx/spells/hd/"
KINDS = {
    "fire": "fire", "cold": "frost", "lightning": "storm", "stone": "earth rock clay marble adamant sand",
    "water": "water mist coral", "acid": "acid mucus slime jelly grease filth", "poison": "venom toxin amber wasp ant plaque",
    "sonic": "sound", "wind": "wind", "light": "light divine", "spirit": "spirit", "shadow": "void shadow",
    "mind": "mind illusion occult", "plant": "vine wood primal", "healing": "vitality", "force": "arcane force time",
    "blood": "blood flesh tendril", "pierce": "", "blunt": "", "hit": "steel metal iron hide bone chitin scale silk",
}
OF = {m: k for k, ms in KINDS.items() for m in ms.split()}
VOICES = set("shout roar wail bellow drumming jangle lament undertone rattle warble stamp frill raven_song pan_pipes ghost_lament polter_show anthem pierce gibber".split())
FRIGHTS = set("dread quail addled earworm seized unmoored hunted study queasy maw ghoul_murmur stare".split())
DODGES = set("swirl burst sidestep tail_feint buck_off quick_swap mask_off wing_stair ricochet founder undertow web_line leaf_canopy flame_pinch bramble_in bramble_out wind_apart rift arms_fold push yank wrench filch feint".split())
HUES = collections.OrderedDict()

def rows(name):
    return [l.split() for l in open(HD + name, encoding="utf-8") if l.strip() and l[0] != "#"]

def scene(name):
    return name.replace("+", "-2").replace(":", "-").replace("@", "-").replace("é", "e").replace("à", "a")

def palettes():
    text = open(HD + "shapes.gd", encoding="utf-8").read()
    cast = open(HD + "recipes.gd", encoding="utf-8").read()
    def three(chunk): return [tuple(float(v) for v in c.split(",")[:3]) for c in re.findall(r"Color\(([^)]*)\)", chunk)[:3]]
    out = {}
    for name, body in re.findall(r'^\t"(\w+)": \{(.*)$', text, re.M):
        solid = re.search(r'"solid": \[(.*?)\]', body)
        light = re.search(r'"light": \[(.*?)\]', body) or re.search(rf'^\t"{name}": \[(.*)\]', cast, re.M)
        if solid: out[name] = (three(solid[1]), three(light[1]) if light else three(solid[1]))
    return out

PAL = palettes()

def palette(material):
    name, _, codes = material.partition(":")
    if codes:
        c = [tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)) for h in codes.split(",")]
        key = name + "_" + codes.split(",")[1]
        HUES[key] = (c[0], c[1], c[2])
        return key
    solid, light = PAL[name]
    HUES[name] = (solid[0], solid[1], light[1])
    return name

rules = collections.defaultdict(dict)
for line in open(HERE + "/marks.txt", encoding="utf-8"):
    if not line.strip() or line[0] == "#": continue
    word, rest = line.split(" ", 1)
    if word == "none":
        why, names = rest.split("|")
        for n in names.split(): rules["none"][n] = why.strip()
    elif word in ("kind", "size", "also", "tint", "late", "sweep"):
        value, names = rest.split(" ", 1)
        for n in names.split(): rules[word][n] = value
    else:
        for n in rest.split(): rules[word][n] = True

def veil(name):
    path = SCENES + name + ".tscn"
    if not os.path.exists(path): return 0
    m = re.search(r"^Veil = ([\d.]+)", open(path, encoding="utf-8").read(), re.M)
    return float(m[1]) if m else 0

def area(text):
    m = re.match(r"(burst|emanation|cone|line|cube|square)([\d.]+)", text)
    return (m[1], float(m[2])) if m else (("space", 1.5) if text == "space" else ("", 0))

Entry = collections.namedtuple("Entry", "name source kind size shape reach behind palette own floor why also")

def judge(name, material, look, where, moment, floor, source):
    form, wide = area(where)
    shape, reach, behind, own = "One", 0.95, 0, False
    if form in ("burst", "cube", "square"): shape, reach = "Disc", wide if form == "burst" else wide / 2 + 0.2
    elif form in ("emanation", "space"): shape, reach, own = "Disc", wide + (0.5 if form == "emanation" else 0), True
    elif form == "cone": shape, reach, behind = "Cone", wide, wide * 0.6 if source == "spell" else wide * 0.5
    elif form == "line": shape, reach, behind = "Line", wide, wide * 0.5 if source == "spell" else 0
    material = rules["tint"].get(name, material)
    kind = rules["kind"].get(name) or OF[material.partition(":")[0]]
    why = rules["none"].get(name)
    voice, fright = look in VOICES, look in FRIGHTS
    if name not in rules["kind"]:
        if voice: kind = "sonic"
        elif fright: kind = "mind"
        elif source == "ability" and moment == "self" and shape == "One": kind = "buff"
    if name in rules["heal"]: kind = "healing"
    elif name in rules["boon"]: kind = "buff"
    if why is None:
        if moment == "trail" and not name.endswith("-2"): why = "each stride already kicks up its own dust, and a mark for every stride would pile up"
        elif moment == "trail" and name.endswith("-2") and look in ("dash", "hooves", "pawfall", "clawfall", "bootfall", "wingbeat", "tread", "wriggle", "shoulder_wave", "landslide"):
            why = "each stride already kicks up its own dust, and a mark for every stride would pile up"
        elif look in DODGES and kind in ("buff",) and name not in rules["boon"]: why = "a dodge or a step, and nothing touches the creature"
        elif look == "study": why = "it aims or studies and touches nobody"
    big = {"burst": 3, "cone": 6, "line": 6, "emanation": 3}
    size = rules["size"].get(name)
    if not size:
        if form in big: size = "big" if wide >= big[form] else "medium"
        elif form: size = "medium"
        else: size = "medium" if veil(name) >= 0.55 or floor == "cracks" and moment.startswith("hit") else "small"
        if kind in ("buff", "healing") and size == "big": size = "medium"
    if form == "" and size == "big": reach = 1.6
    # A voice is heard across the whole board, but only the floor near the singer shows it.
    if voice: reach = min(reach, 4.5)
    return Entry(name, source, kind, size, shape, reach, behind, palette(material), own, floor, why, rules["also"].get(name))

def everything():
    out = []
    for r in rows("abilities.txt"):
        out.append(judge("feat-" + scene(r[0]), r[1], r[2], r[5], r[4], r[6] if len(r) > 6 else "", "ability"))
    for r in rows("looks.txt"):
        if r[0] == "elemental-toss": continue
        out.append(judge(scene(r[0]), r[1], r[2], r[5] if len(r) > 5 else "-", "", r[6] if len(r) > 6 else "", "spell"))
    hand = {"fireball": ("fire", "burst4"), "frostbite": ("frost", "-"), "heal": ("vitality", "-"), "haste": ("time", "-"), "lay-on-hands": ("light", "-"), "rage": ("blood", "-"),
            "force-shard": ("force", "-"), "stone-hit": ("earth", "-"), "elemental-toss": ("earth", "-"), "toss-air": ("wind", "-"), "toss-metal": ("metal", "-"), "toss-water": ("water", "-"), "toss-wood": ("wood", "-")}
    for path in sorted(glob.glob(SCENES + "*.tscn")):
        n = os.path.basename(path)[:-5]
        m = re.match(r"(\w+)-(boon|hex|circle|strike)$", n)
        if m and m[1] in OF: hand[n] = (m[1], "burst2" if m[2] == "circle" else "-")
    for n, (mat, where) in hand.items(): out.append(judge(n, mat, "", where, "", "", "spell"))
    materials = {}
    for l in open(HD + "extras.txt", encoding="utf-8"):
        r = l.split()
        if len(r) > 5 and r[0] == "mark":
            for monster in r[1].split(","): materials[scene(monster + "-" + r[2])] = r[3] + (":" + r[4] if r[4] != "-" else "")
        elif len(r) > 2 and r[0] == "look": materials[r[1]] = r[2]
    for path in sorted(glob.glob(SCENES + "extra-*.tscn")):
        n = os.path.basename(path)[6:-5]
        out.append(judge("extra-" + n, materials.get(n, "venom"), "", "-", "", "", "after-hit"))
    seen = set()
    return [e for e in out if not (e.name in seen or seen.add(e.name))]

def main():
    all_ = everything()
    done = set(open(HERE + "/done.txt", encoding="utf-8").read().split())
    looked = set(open(HERE + "/looked.txt", encoding="utf-8").read().split())
    fixed = {"fireball", "feat-white-dragon-young-breath-weapon", "lightning-bolt", "feat-tremor"}
    code = ["// Written by tools/vfx/marks/build_marks.py. Change marks.txt there and run it.", "using System.Collections.Generic;", "using Godot;", "", "namespace Ungilded.Fx;", "",
            "public static class ThreeMarkTable", "{", "    /// <summary>Dark, main and glow of a material.</summary>",
            "    public static readonly Dictionary<string, (Color Dark, Color Pale, Color Glow)> Palettes = new()", "    {"]
    live = [e for e in all_ if e.why is None and e.kind in done and e.name not in fixed]
    used = {e.palette for e in live}
    col = lambda c: "new(%s)" % ", ".join(f"{v:.3g}f" for v in c)
    code += [f'        ["{k}"] = ({col(c[0])}, {col(c[1])}, {col(c[2])}),' for k, c in HUES.items() if k in used]
    code += ["    };", "", "    public static readonly Dictionary<string, MarkEntry> Entries = new()", "    {"]
    code += [f'        ["{e.name}"] = new("{e.kind}", MarkSize.{e.size.capitalize()}, MarkShape.{e.shape}, {e.reach:g}f, {e.behind:g}f, "{e.palette}", {str(e.own).lower()}, {str(e.floor == "cracks").lower()}' + (f', "{e.also}"' if e.also else "") + "".join(f", {word.capitalize()}: {float(rules[word][e.name]):g}f" for word in ("late", "sweep") if e.name in rules[word]) + ")," for e in live]
    code += ["    };", "}", ""]
    open(ROOT + "/scripts/fx/ThreeMarkTable.cs", "w", encoding="utf-8", newline="\n").write("\n".join(code))
    old = {"cracks": "a crack pattern", "stain": "a stain", "": "a floor glow"}
    count = collections.Counter((e.kind, e.size) for e in all_ if e.why is None)
    doc = ["# Every effect and its three marks", "", "`tools/vfx/marks/build_marks.py` writes this file from the effect tables. To change a row, edit `tools/vfx/marks/marks.txt` and run it.", "",
           "Every effect scene already has its own floor glow or pattern, a small light, and a flash on the creature. All three end when the effect does, about 1 to 3 s after it starts. The \"has\" column names the floor part.", "",
           "Status is done, to do, or left out. Looked at is yes when I have seen the effect with its marks on film. looked.txt beside marks.txt lists those.", "", "## Count", "", "| Kind | Big | Medium | Small | Status |", "|---|---|---|---|---|"]
    kinds = list(KINDS) + ["buff"]
    for k in kinds: doc.append(f"| {k} | {count[k, 'big']} | {count[k, 'medium']} | {count[k, 'small']} | {'done' if k in done else 'to do'} |")
    doc.append(f"| left out | | | {sum(1 for e in all_ if e.why)} | |")
    for k in kinds:
        doc += ["", f"## {k.capitalize()}", "", "| Effect | From | Size | Area | Has | Status | Looked at |", "|---|---|---|---|---|---|---|"]
        for e in sorted((e for e in all_ if e.kind == k), key=lambda e: (e.why is not None, ["big", "medium", "small"].index(e.size), e.name)):
            place = {"One": "one creature", "Disc": f"round, {e.reach:g} squares", "Cone": f"cone, {e.reach:g} squares", "Line": f"line, {e.reach:g} squares"}[e.shape]
            has = {"cracks": "cracks", "stain": "stain", "": "glow"}.get(e.floor, e.floor)
            doc.append(f"| {e.name} | {e.source} | {e.size} | {place} | {has} | {'left out: ' + e.why if e.why else 'done' if k in done or e.name in fixed else 'to do'} | {'' if e.why else 'yes' if e.name in looked else 'by name'} |")
    open(ROOT + "/design/three-mark-vfx/INVENTORY.md", "w", encoding="utf-8", newline="\n").write("\n".join(doc) + "\n")
    print(len(all_), "effects,", len(live), "live")
    for k in kinds: print(f"{k:10}", *(f"{s} {count[k, s]:3}" for s in ("big", "medium", "small")))
    names = {e.name for e in all_}
    for w in rules: print("unknown in", w, [n for n in rules[w] if n not in names]) if any(n not in names for n in rules[w]) else None
    for k in kinds: print(k, "big:", ", ".join(e.name for e in all_ if e.kind == k and e.size == "big" and not e.why))

if __name__ == "__main__": main()
