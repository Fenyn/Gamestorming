"""Steers a roll: character types, vibes, and the --want choices that name parts and colours."""
import sys

import colours as C

# --want key: the material letter it colours.
WEAR = {"top": "T", "sleeves": "L", "apron": "A", "skirt": "K", "trousers": "P", "scarf": "F", "hat": "W",
        "socks": "C", "shoes": "B", "belt": "G", "trim": "X"}
AGES = ["child", "young", "adult", "old"]
BUILDS = {
    "slim": "aproned_maid lean_vest slouch_vest shawl_woman",
    "stout": "baker matron stout_apron stout_tunic",
    "strong": "bare_arm coal_jacket cowled_porter leather_apron work_apron sash_seller",
    "stooped": "old_stoop bent_gown slouch_vest",
}
HEADWEAR = {
    "hat": "feather_hat straw_hat wide_felt",
    "cap": "flat_cap capped_hair wool_cap child_cap",
    "hood": "hood pointed_hood child_hood",
    "scarf": "kerchief red_kerchief headband wrapped_coif tall_wrap loose_scarf",
    "coif": "long_coif round_coif child_coif",
    "none": "bun_low fringe tied_back updo cropped shaggy side_part receding long_loose braid top_bun bob tight_curls bald "
            "child_mop child_braids child_crop",
}

# name: (what it's for, choices). Written like --want, with spaces between the values.
# A colour here applies when the rolled body has that garment.
TYPES = {
    "beggar": ("ragged, thin or bent", dict(
        body="slouch_vest lean_vest old_stoop shawl_woman", face="hollow old long_nose",
        head="hood pointed_hood shaggy receding bald long_loose loose_scarf long_coif", top="drab soot brown wool_grey",
        sleeves="oat wool_grey drab", apron="oat wool_grey drab", skirt="drab soot brown", trousers="soot drab wool_grey",
        scarf="drab wool_grey soot moss", hat="drab wool_grey soot brown")),
    "labourer": ("dock, yard or foundry hand", dict(
        body="bare_arm lean_vest slouch_vest coal_jacket work_apron cowled_porter", age="young adult",
        head="cropped shaggy headband tied_back flat_cap capped_hair wool_cap fringe tight_curls bald")),
    "smith": ("strong, leather apron, bare head", dict(
        body="leather_apron bare_arm work_apron", age="adult old", face="square broad hawk old",
        head="cropped bald fringe headband tied_back receding", apron="leather brown dark_brown soot",
        top="soot drab dark_brown moss rust", hat="rust drab brown")),
    "cook": ("kitchen, bakery or tavern, pale apron", dict(
        body="baker matron stout_apron leather_apron aproned_maid", apron="linen oat",
        head="round_coif wrapped_coif long_coif kerchief tall_wrap bald cropped wool_cap", hat="linen oat rust")),
    "washerwoman": ("tucked skirt or shawl, covered hair", dict(
        body="bent_gown old_stoop aproned_maid shawl_woman", apron="linen oat wool_grey",
        head="kerchief red_kerchief wrapped_coif long_coif round_coif loose_scarf tall_wrap")),
    "trader": ("stallholder, bright and well fed", dict(
        body="sash_seller stout_tunic matron baker", age="adult old", top="teal mustard rust olive blue gold",
        head="feather_hat wide_felt flat_cap straw_hat wrapped_coif tall_wrap updo top_bun side_part receding",
        hat="teal rust mustard blue olive")),
    "well_off": ("neat, richest colours the kit has", dict(
        body="stout_tunic sash_seller matron aproned_maid", top="teal gold blue rust", sleeves="linen", apron="linen",
        skirt="blue teal rust", trousers="blue slate dark_brown", hat="teal blue rust",
        head="feather_hat wide_felt side_part cropped updo top_bun braid bun_low")),
    "farmer": ("straw hat or kerchief, earth colours", dict(
        body="lean_vest slouch_vest leather_apron aproned_maid shawl_woman matron", top="brown ochre olive moss mustard",
        head="straw_hat kerchief wool_cap loose_scarf braid", hat="mustard ochre oat linen")),
    "elder": ("old, any trade", dict(age="old")),
    "widow": ("woman in dark mourning colours", dict(
        kind="woman", age="adult old", top="soot drab slate", skirt="soot", scarf="soot slate", hat="soot slate",
        apron="wool_grey drab", sleeves="wool_grey oat", head="loose_scarf long_coif wrapped_coif round_coif")),
    "shady": ("hooded or hat pulled low, dark clothes", dict(
        body="lean_vest slouch_vest cowled_porter coal_jacket", age="young adult", face="hawk hollow long_nose snub",
        head="hood pointed_hood wide_felt", top="soot drab moss slate dark_brown", trousers="soot slate drab",
        scarf="soot moss slate", hat="soot moss slate dark_brown")),
    "urchin": ("street child, worn colours", dict(
        kind="child", top="drab brown wool_grey moss", sleeves="oat wool_grey", scarf="drab moss slate",
        hat="drab brown soot moss", head="child_mop child_crop child_cap child_hood child_braids")),
}

# Cloth colours only. A type's own colours win over these.
VIBES = {
    "poor": ("greys and browns, worn wool", dict(
        top="drab soot brown wool_grey", sleeves="oat wool_grey", apron="wool_grey oat dark_brown", skirt="drab dark_brown soot",
        trousers="soot drab wool_grey", scarf="drab moss wool_grey", hat="drab wool_grey oat brown")),
    "cheerful": ("warm bright cloth and white linen", dict(
        top="mustard rust olive teal gold", sleeves="linen", apron="linen", skirt="blue rust olive teal",
        trousers="blue slate brown", scarf="rust mustard teal", hat="rust mustard linen teal")),
    "grim": ("dark and cold", dict(
        top="soot moss slate drab", sleeves="wool_grey drab", apron="soot dark_brown drab", skirt="soot moss slate",
        trousers="soot drab", scarf="soot moss slate", hat="soot moss slate")),
    "respectable": ("clean linen over deep colours", dict(
        top="blue teal olive slate dark_brown", sleeves="linen", apron="linen", skirt="blue slate dark_brown teal",
        trousers="slate dark_brown", scarf="blue teal", hat="linen blue dark_brown", trim="slate dark_brown")),
}


def choices(kit: dict) -> dict:
    """Every --want key and the values it takes."""
    return {"kind": ["woman", "man", "child"], "age": AGES, "build": list(BUILDS), "headwear": list(HEADWEAR),
            "body": list(kit["bodies"]), "head": list(kit["heads"]), "face": list(kit["faces"]), "beard": list(kit["beards"]),
            "skin": list(C.SKIN), "hair": list(C.HAIR), "height": ["-2", "-1", "0", "1"], **{k: list(C.CLOTH) for k in WEAR}}


def read(type_name: str, vibe: str, wants: list, kit: dict) -> tuple:
    """({key: allowed values}, wear keys that must show). A --want wins over the type, and the type over the vibe."""
    known = choices(kit)
    tables = [table[name][1] for table, name in ((VIBES, vibe), (TYPES, type_name)) if name]
    want = {k: v.split() for table in tables for k, v in table.items()}
    asked = {}
    for text in wants:
        name, _, values = text.partition("=")
        if name not in known:
            sys.exit(f"--want {text}: no choice called {name!r}. Use one of: {', '.join(known)}")
        asked[name] = values.split(",")
        wrong = [v for v in asked[name] if v not in known[name]]
        if wrong:
            sys.exit(f"--want {text}: {name} can't be {', '.join(map(repr, wrong))}. Use: {', '.join(known[name])}")
    # A named build, body or headwear outranks the type's list of bodies or heads.
    for name, table, part in (("build", BUILDS, "body"), ("headwear", HEADWEAR, "head")):
        if name in asked:
            allowed = [n for v in asked[name] for n in table[v].split()]
            asked[part] = [n for n in asked.get(part, allowed) if n in allowed]
    want |= asked
    want.pop("build", None), want.pop("headwear", None)
    return want, [k for k in asked if k in WEAR]


def matches(recipe: dict, old: bool, want: dict, must_show: list, kit: dict) -> bool:
    """Whether a finished recipe has everything that was asked for."""
    age = "child" if recipe["kind"] == "child" else "old" if old else "young" if recipe["face"] == "snub" else "adult"
    facts = {**{k: str(v) for k, v in recipe.items() if k != "wear"}, "age": age,
             **{k: recipe["wear"][letter] for k, letter in WEAR.items()}}
    body = {code[0] for code in kit["bodies"][recipe["body"]]["cells"].values()}
    head = {code[0] for code in kit["heads"][recipe["head"]]["cells"].values()}
    shown = {k for k, letter in WEAR.items() if letter in (head if letter == "W" else body)}
    return all(facts[k] in v for k, v in want.items() if k not in WEAR or k in shown) and all(k in shown for k in must_show)
