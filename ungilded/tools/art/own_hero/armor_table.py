"""Write armors.json for the player's own hero: which look each armor has, and the colors of the armors with no drawing of their own.
Run from the ungilded folder: python tools/art/own_hero/armor_table.py
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SLOTS = json.loads((ROOT / "design/player-creator/parts/armor_slots.json").read_text())["slots"]

# An armor is a look of export_parts.ARMORS, then the material that recolors it. An empty look shows the outfit.
# The key is the id, or the shown name for one that OwnNames.cs renames.
ARMORS = {
    "leather-armor": ["leather", "no_studs"], "studded-leather-armor": ["leather"], "buckle-armor": ["leather"], "armored-coat": ["leather", "black_leather"],
    "armored-cloak": ["leather", "black_leather"], "subterfuge-suit": ["leather", "black_leather"], "clockwork-disguise": ["leather", "black_leather"],
    "clockwork-diving-suit": ["leather", "brown"], "ooze-skin": ["leather", "ooze"], "leather-lamellar": ["scale", "brown"],
    "leaf-weave": ["scale", "leaf"], "living-leaf-weave": ["scale", "leaf"], "rattan-armor": ["scale", "rattan"], "sankeit": ["breastplate", "wood"],
    "wooden-breastplate": ["breastplate", "wood"], "kilted-breastplate": ["breastplate"], "breastplate": ["breastplate"],
    "ceramic-plate": ["breastplate", "ceramic"], "coral-armor": ["breastplate", "coral"], "niyahaat": ["breastplate", "bone"], "mantis-shell": ["breastplate", "shell"],
    "Hard Carapace": ["breastplate", "shell"], "power-suit": ["breastplate"], "reinforced-chassis": ["breastplate"],
    "padded-armor": ["padded"], "quilted-armor": ["padded"], "hide-armor": ["hide"], "troll-hide": ["hide", "troll"],
    "chain-shirt": ["mail"], "chain-mail": ["mail"], "lattice-armor": ["mail"], "scale-mail": ["scale"], "lamellar-breastplate": ["scale", "bronze"],
    "splint-mail": ["half_plate"], "half-plate": ["half_plate"], "o-yoroi": ["half_plate", "lacquer"],
    "full-plate": ["full_plate"], "powered-full-plate": ["full_plate"], "bastion-plate": ["full_plate"], "fortress-plate": ["full_plate"],
    "bone-dreadnought-plate": ["full_plate", "bone"],
    "explorers-clothing": [""], "gi": [""], "scroll-robes": [""], "swarmsuit": [""], "swarmsuit-impenetrable": [""],
}
CATEGORIES = {"Unarmored": [""], "Light": ["leather"], "Medium": ["scale"], "Heavy": ["full_plate"]}

STEEL, LEATHER = "stm0", "hid0"
MATERIALS = {
    "no_studs": {"met0": "5C352F"},
    "brown": {STEEL: "C08F63 966745 734C35 563829 3C281F 271B17", LEATHER: "966745 734C35 563829 3C281F"},
    "black_leather": {LEATHER: "6B6660 4A4642 35322F 24221F"},
    "ooze": {LEATHER: "A9C46A 6F9450 4A6B45 2C4238", "met0": "D3E08F"},
    "leaf": {STEEL: "C9D089 8FA657 66803F 47602F 2F4527 1E2C1E"},
    "rattan": {STEEL: "E3CF94 C2A465 9A7B47 735733 503B27 33271D"},
    "wood": {STEEL: "C9A074 A0764B 7B5737 5B3F2B 402C22 2A1E1A"},
    "bone": {STEEL: "F0E8CF D3C7A6 AEA084 837661 5B5145 3A3431"},
    "coral": {STEEL: "F7C3AE E0897A BA5F60 8F4450 642F42 40202F"},
    "ceramic": {STEEL: "F4F0E6 D9D6CC B4B5B4 878C92 5F656F 3D424D"},
    "shell": {STEEL: "BFD0A8 86A07C 5F7B63 45594E 313F3D 20292B"},
    "black": {STEEL: "A9B0B8 747B87 525863 3B3F4A 292B35 1B1C24"},
    "bronze": {STEEL: "F0D29B CF9F5E A4753F 7A532F 543824 35251D"},
    "lacquer": {STEEL: "E59A7E B9503F 8C3533 662A2E 452129 2C181F"},
    "troll": {"tan0": "93A07B 6C7B5B 4D5A45 333D33", "fur0": "B9BFA0 8B927A 656C5B 454B42"},
}


def main():
    data = {"armors": ARMORS, "categories": CATEGORIES,
            "materials": {name: {str(SLOTS[slot]): ramp.split() for slot, ramp in ramps.items()} for name, ramps in MATERIALS.items()}}
    text = json.dumps(data, indent=1)
    (ROOT / "assets/sprites/heroes/own/armors.json").write_text(text, encoding="utf-8", newline="\n")
    print(len(ARMORS), "armors,", len(MATERIALS), "materials")


if __name__ == "__main__":
    main()
