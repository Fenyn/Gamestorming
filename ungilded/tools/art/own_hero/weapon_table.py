"""First version of assets/sprites/heroes/own/weapons.json. The game and export_arms.py read that file; edit it to add a weapon.

weapons: weapon id -> [motion, drawing] or [motion, drawing, motion with something in the off hand].
groups: the same by weapon group, for a weapon not in the list. bare: no weapon. off: off hand weapon id -> drawing.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
ROWS = """
swing longsword: longsword bastard-sword
swing scimitar: scimitar falcata liuyedao machete flyssa panabas war-razor
swing axe: battle-axe hatchet hand-adze
swing mace: mace light-mace morningstar
swing warhammer: warhammer light-hammer earthbreaker
swing flail: flail meteor-hammer bola
swing pick: pick light-pick gaff
swing club: club frying-pan sap reinforced-stock
swing sickle: sickle scizore
swing whip: whip scourge sling
swing dagger: dart
swing spear: javelin harpoon
thrust dagger: dagger corset-knife main-gauche starknife bayonet
thrust shortsword: shortsword
thrust rapier: rapier sword-cane
thrust spear: spear
thrust trident: trident forked-bipod
punch fist thrust: fist gauntlet spiked-gauntlet knuckle-duster battle-saddle
heavy greatsword: greatsword
heavy falchion: falchion nodachi
heavy greataxe: greataxe adze
heavy maul: maul long-hammer
heavy greatpick: greatpick
heavy greatclub: greatclub
heavy greatflail: war-flail
heavy staff swing: staff bo-staff
heavy longspear: longspear ranseur dancers-spear lance
heavy halberd: halberd bec-de-corbin
heavy glaive: glaive fauchard guisarme
heavy scythe: scythe
shoot shortbow: shortbow gakgung
shoot longbow: longbow shield-bow
aim crossbow: crossbow heavy-crossbow arbalest rotary-bow
snap handcrossbow: hand-crossbow gauntlet-bow
shoot blowgun: blowgun
"""
GROUPS = dict(Axe="axe", Bomb="fist", Bow="shortbow", Brawling="fist", Club="club", Crossbow="crossbow", Dart="dagger", Firearm="crossbow", Flail="flail", Hammer="warhammer",
              Knife="dagger", Pick="pick", Polearm="halberd", Shield="fist", Sling="whip", Spear="spear", Sword="longsword")
OFF = dict(dagger="dagger", shortsword="shortsword", axe="axe", sickle="sickle", mace="mace", longsword="longsword")
SMALL = dict(scimitar="longsword", rapier="shortsword", warhammer="mace", pick="axe", club="mace", flail="mace", spear="shortsword", trident="shortsword", handcrossbow="dagger", whip="sickle", fist="")


def main():
    weapons, motion_of = {}, {}
    for row in ROWS.strip().splitlines():
        head, ids = row.split(": ")
        motion, drawing, *beside = head.split()
        motion_of.setdefault(drawing, motion)
        for i in ids.split():
            weapons[i] = [motion, drawing, *beside]
    off = {i: OFF.get(w[1]) or SMALL[w[1]] for i, w in weapons.items() if w[1] in OFF or w[1] in SMALL}
    data = {"weapons": weapons, "groups": {g: [motion_of[d], d] for g, d in GROUPS.items()}, "bare": ["thrust", "fist"], "off": off, "offOther": "dagger"}
    text = json.dumps(data, indent=1)
    import re
    text = re.sub(r"\[\s+([^\]]*?)\s+\]", lambda m: "[" + re.sub(r"\s*\n\s*", " ", m[1]) + "]", text)
    (ROOT / "assets/sprites/heroes/own/weapons.json").write_text(text + "\n", encoding="utf-8", newline="\n")
    return weapons


if __name__ == "__main__":
    print(len(main()))
