"""Import the local EffectBlocks scenes and build the VFX lab's reusable catalog."""
from pathlib import Path
import argparse
import json
import re
import shutil

PROJECT = Path(__file__).resolve().parents[3]
DEFAULT_SOURCE = Path(r"F:\UnityNVME\Art\GodotVFX\EffectBlocks v4\PolyBlocks\EffectBlocks")
FAVORITES = ["fire/fire_magic", "energy/lightning", "loot/healing", "ground_effects/ground_effect_1",
             "splash/slime_splash_1", "explosions/explosion_light", "energy/electric_waves"]


def import_pack(source: Path) -> None:
    destination = PROJECT / "PolyBlocks/EffectBlocks"
    for directory in ("assets", "source_files"):
        for original in (source / directory).rglob("*"):
            if not original.is_file() or original.suffix == ".import":
                continue
            target = destination / original.relative_to(source)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(original, target)
            if target.suffix in (".tscn", ".tres"):
                # Use the preserved text paths; texture UIDs belong to the source project cache.
                text = target.read_text(encoding="utf-8")
                target.write_text(re.sub(r' uid="uid://[^"]+"', '', text), encoding="utf-8", newline="\n")

    entries = []
    paths = list((source / "assets").rglob("*.tscn"))
    paths.sort(key=lambda path: (FAVORITES.index(path.relative_to(source / "assets").with_suffix("").as_posix())
                                if path.relative_to(source / "assets").with_suffix("").as_posix() in FAVORITES else 100,
                                path.as_posix()))
    for path in paths:
        relative = path.relative_to(source / "assets")
        key = relative.with_suffix("").as_posix()
        family = relative.parts[0]
        palette = "fire" if family in ("fire", "explosions") else "arcane"
        if family in ("water", "energy"): palette = "ice"
        if family in ("ground_effects", "loot", "splash"): palette = "green"
        entries.append(dict(name="EffectBlocks / " + key.replace("_", " "),
                            scene="res://PolyBlocks/EffectBlocks/assets/" + relative.as_posix(),
                            family=palette, scale=0.65 if family == "explosions" else 1.0,
                            offset_y=0.0, native=False))
    for name, scene, palette in [("Acid splash", "acid_splash", "green"),
                                 ("Treat Wounds", "treat_wounds", "gold"),
                                 ("Death dust", "death_dust", "gold"),
                                 ("Shield flash", "shield_flash", "ice"),
                                 ("Hit spark", "hit_spark", "gold")]:
        entries.append(dict(name="Ungilded / " + name, scene=f"res://scenes/fx/{scene}.tscn",
                            family=palette, scale=1.0, offset_y=0.0, native=True))
    output = PROJECT / "assets/fx/spell_lab/catalog.json"
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(entries, indent=2) + "\n", encoding="utf-8")
    print(f"VFX lab catalog: {len(entries)} effects ({len(paths)} EffectBlocks, 5 Ungilded)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    import_pack(parser.parse_args().source)
