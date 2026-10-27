"""Copy authored Raven spell icons and rebuild the shared spell icon resource."""

from pathlib import Path
import argparse
import shutil


PROJECT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE = Path(
    r"F:\UnityNVME\Art\Sprites\Raven Megapack\Icons Premium\Separated Files\64x64"
)

# Each entry keeps the shipped file name and adds its executable spell IDs.
ICONS = {
    "divine-lance": (4001, ["preset-divine-lance"]),
    "electric-arc": (3521, ["preset-electric-arc"]),
    "ignition": (3489, ["preset-ignition", "elemental-toss"]),
    "daze": (4385, ["preset-daze", "amped-daze"]),
    "frostbite": (4321, ["preset-frostbite", "clinging-ice"]),
    "heal": (3105, ["preset-heal"]),
    "fear": (3969, ["preset-fear"]),
    "breathe-fire": (4129, ["preset-breathe-fire"]),
    "telekinetic-projectile": (2849, ["preset-telekinetic-projectile"]),
    "force-barrage": (3777, ["preset-force-barrage"]),
    "force-bolt": (3681, ["preset-force-bolt"]),
    "fireball": (3009, ["preset-fireball"]),
    "needle-darts": (2819, ["freeplay-needle-darts"]),
    "shocking-grasp": (3523, ["freeplay-shocking-grasp"]),
    "harm": (4267, ["freeplay-harm"]),
    "acid-arrow": (2825, ["freeplay-acid-arrow"]),
    "sudden-bolt": (3535, ["freeplay-sudden-bolt"]),
    "lightning-bolt": (3525, ["freeplay-lightning-bolt"]),
    "enfeeble": (4389, ["freeplay-enfeeble"]),
    "scorching-ray": (3491, ["freeplay-scorching-ray"]),
    "slow": (4391, ["freeplay-slow"]),
    "thunderstrike": (3527, ["freeplay-thunderstrike"]),
    "grim-tendrils": (4271, ["freeplay-grim-tendrils"]),
    "inner-radiance-torrent": (3129, ["freeplay-inner-radiance-torrent"]),
    "searing-light": (3127, ["freeplay-searing-light"]),
    "soothe": (3116, ["preset-soothe"]),
    "haunting-hymn": (3331, ["feat-haunting-hymn"]),
    "timber": (2849, ["feat-timber"]),
    "caustic-blast": (4079, ["feat-caustic-blast"]),
    "void-warp": (4425, ["feat-void-warp"]),
    "spell": (2977, []),
}


def import_icons(source: Path) -> None:
    output = PROJECT / "assets/icons/spells"
    output.mkdir(parents=True, exist_ok=True)
    for name, (number, _) in ICONS.items():
        shutil.copyfile(source / f"c{number}.png", output / f"{name}.png")

    lines = [
        f'[gd_resource type="Resource" script_class="SpellIconCatalog" load_steps={len(ICONS) + 2} format=3]',
        "",
        '[ext_resource type="Script" path="res://scripts/ui/SpellIconCatalog.cs" id="1"]',
    ]
    for name in ICONS:
        lines.append(
            f'[ext_resource type="Texture2D" path="res://assets/icons/spells/{name}.png" id="{name}"]'
        )
    lines.extend(["", "[resource]", 'script = ExtResource("1")', "Icons = Dictionary[String, Texture2D]({"])
    aliases = []
    for name, (_, ids) in ICONS.items():
        if name != "spell":
            aliases.extend(f'"{spell_id}": ExtResource("{name}")' for spell_id in [name, *ids])
    lines.extend(",\n".join(aliases).splitlines())
    lines.extend(["})", 'Fallback = ExtResource("spell")', ""])
    (PROJECT / "assets/ui/spell_icons.tres").write_text("\n".join(lines), encoding="utf-8")

    provenance = [
        "Spell icons copied unchanged from the locally supplied Raven Megapack, Icons Premium / Separated Files / 64x64.",
        "",
        "Rebuild with `python tools/art/import_spell_icons.py` from the project directory. Use `--source` to set the source folder.",
        "",
        "Source mapping:",
        "",
    ]
    provenance.extend(f"- `{name}.png`: `c{number}.png`" for name, (number, _) in ICONS.items())
    provenance.extend([
        "",
        "The spell catalog shares artwork across rank and action-cost variants. Unknown spells use spell.png.",
        "Elemental Toss uses Ignition, Clinging Ice uses Frostbite, and Amped Daze uses Daze because each pair shares its spell family.",
        "Timber and Telekinetic Projectile share the authored wooden spike icon.",
        "",
    ])
    (output / "README.md").write_text("\n".join(provenance), encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    import_icons(parser.parse_args().source)
