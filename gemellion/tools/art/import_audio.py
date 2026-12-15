"""Copy Gemellion's sounds and music from the user's packs, unchanged, under plain names.

usage: python gemellion/tools/art/import_audio.py

Reads data/audio.json for the file names the game uses, copies only those from the SOURCES table below
into assets/audio/sfx/ and assets/audio/music/, removes outputs the data no longer names, and writes
assets/audio/SOURCES.md. To swap a sound, change its name in data/audio.json, add its source here,
run this, then run Godot with --import. Exits 1 if the data names a file with no source.
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "audio"
DATA = ROOT / "data" / "audio.json"
ART = Path("F:/UnityNVME/Art")

KEN = "SFX/Kenney/"
INT = KEN + "kenney_interface-sounds/Audio/"
IMP = KEN + "kenney_impact-sounds/Audio/"
RPG = KEN + "kenney_rpg-audio/Audio/"
JIN = KEN + "kenney_music-jingles/Audio/"
ECHO = "PSX/Echoes - Audio Super Kit v1.9.9/Echoes - Audio Super Kit/OGG (recommended)/SFX/"
OLD = "Music/Medieval Music Pack The Old Kingdom/Loops/ogg/"

LIC_CC0 = "Kenney, CC0 (License.txt in the pack folder)"
LIC_ECHOES = "no licence file in the pack folder, confirm before release"
LIC_OLD = ("AlkaKrab, royalty-free, commercial use allowed, credit appreciated "
           "(License Info.pdf in the pack folder). It forbids redistributing the tracks as-is, "
           "so a public repository holding them needs the author's permission")

# (kind, output name) -> (source path under ART, licence)
SOURCES = {
    ("sfx", "swap_1.ogg"): (INT + "switch_001.ogg", LIC_CC0),
    ("sfx", "swap_2.ogg"): (INT + "switch_005.ogg", LIC_CC0),
    ("sfx", "match_1.ogg"): (INT + "pluck_001.ogg", LIC_CC0),
    ("sfx", "match_2.ogg"): (INT + "pluck_002.ogg", LIC_CC0),
    ("sfx", "match_big_1.ogg"): (INT + "maximize_006.ogg", LIC_CC0),
    ("sfx", "land_1.ogg"): (IMP + "impactSoft_medium_000.ogg", LIC_CC0),
    ("sfx", "land_2.ogg"): (IMP + "impactSoft_medium_001.ogg", LIC_CC0),
    ("sfx", "mana_gain_1.ogg"): (INT + "drop_002.ogg", LIC_CC0),
    ("sfx", "steal_1.ogg"): (RPG + "handleCoins2.ogg", LIC_CC0),
    ("sfx", "harvest_1.ogg"): (RPG + "handleCoins.ogg", LIC_CC0),
    ("sfx", "shatter_1.ogg"): (IMP + "impactGlass_medium_000.ogg", LIC_CC0),
    ("sfx", "skull_hit_1.ogg"): (IMP + "impactPunch_medium_000.ogg", LIC_CC0),
    ("sfx", "skull_hit_2.ogg"): (IMP + "impactPunch_medium_001.ogg", LIC_CC0),
    ("sfx", "strike_1.ogg"): (IMP + "impactPunch_heavy_000.ogg", LIC_CC0),
    ("sfx", "strike_2.ogg"): (IMP + "impactPunch_heavy_001.ogg", LIC_CC0),
    ("sfx", "strike_3.ogg"): (IMP + "impactPunch_heavy_002.ogg", LIC_CC0),
    ("sfx", "guard_absorb_1.ogg"): (IMP + "impactMetal_heavy_000.ogg", LIC_CC0),
    ("sfx", "guard_absorb_2.ogg"): (IMP + "impactMetal_heavy_001.ogg", LIC_CC0),
    ("sfx", "guard_gain_1.ogg"): (IMP + "impactPlate_medium_000.ogg", LIC_CC0),
    ("sfx", "guard_gain_2.ogg"): (IMP + "impactPlate_medium_001.ogg", LIC_CC0),
    ("sfx", "mend_1.ogg"): (INT + "confirmation_003.ogg", LIC_CC0),
    ("sfx", "cast_1.ogg"): (INT + "glass_001.ogg", LIC_CC0),
    ("sfx", "cast_2.ogg"): (INT + "glass_003.ogg", LIC_CC0),
    ("sfx", "cast_heavy_1.ogg"): (IMP + "impactBell_heavy_000.ogg", LIC_CC0),
    ("sfx", "cast_heavy_2.ogg"): (IMP + "impactBell_heavy_001.ogg", LIC_CC0),
    ("sfx", "blocked_1.ogg"): (IMP + "impactMetal_medium_000.ogg", LIC_CC0),
    ("sfx", "reflected_1.ogg"): (IMP + "impactGlass_heavy_000.ogg", LIC_CC0),
    ("sfx", "stone_place_1.ogg"): (IMP + "impactMining_000.ogg", LIC_CC0),
    ("sfx", "stone_place_2.ogg"): (IMP + "impactMining_001.ogg", LIC_CC0),
    ("sfx", "stone_place_3.ogg"): (IMP + "impactMining_002.ogg", LIC_CC0),
    ("sfx", "stone_crack_1.ogg"): (IMP + "impactMining_003.ogg", LIC_CC0),
    ("sfx", "stone_crack_2.ogg"): (IMP + "impactMining_004.ogg", LIC_CC0),
    ("sfx", "lock_place_1.ogg"): (RPG + "metalLatch.ogg", LIC_CC0),
    ("sfx", "fuse_place_1.ogg"): (RPG + "metalClick.ogg", LIC_CC0),
    ("sfx", "tick_1.ogg"): (INT + "tick_002.ogg", LIC_CC0),
    ("sfx", "count_set_1.ogg"): (INT + "tick_001.ogg", LIC_CC0),
    ("sfx", "fuse_blast.ogg"): (ECHO + "Explosions/explosion_1.ogg", LIC_ECHOES),
    ("sfx", "convert_1.ogg"): (INT + "glitch_002.ogg", LIC_CC0),
    ("sfx", "convert_skull_1.ogg"): (RPG + "knifeSlice.ogg", LIC_CC0),
    ("sfx", "convert_skull_2.ogg"): (RPG + "knifeSlice2.ogg", LIC_CC0),
    ("sfx", "reshuffle_1.ogg"): (RPG + "bookFlip1.ogg", LIC_CC0),
    ("sfx", "reshuffle_2.ogg"): (RPG + "bookFlip2.ogg", LIC_CC0),
    ("sfx", "extra_turn_1.ogg"): (INT + "confirmation_002.ogg", LIC_CC0),
    ("sfx", "surge_1.ogg"): (INT + "maximize_008.ogg", LIC_CC0),
    ("sfx", "ward_up_1.ogg"): (INT + "confirmation_001.ogg", LIC_CC0),
    ("sfx", "daze_1.ogg"): (INT + "glitch_003.ogg", LIC_CC0),
    ("sfx", "pass_1.ogg"): (RPG + "bookPlace1.ogg", LIC_CC0),
    ("sfx", "cant_1.ogg"): (INT + "error_004.ogg", LIC_CC0),
    ("sfx", "win_1.ogg"): (JIN + "Steel jingles/jingles_STEEL01.ogg", LIC_CC0),
    ("sfx", "lose_1.ogg"): (JIN + "Steel jingles/jingles_STEEL09.ogg", LIC_CC0),
    ("sfx", "draw_1.ogg"): (JIN + "Pizzicato jingles/jingles_PIZZI03.ogg", LIC_CC0),
    ("sfx", "ui_hover_1.ogg"): (INT + "tick_004.ogg", LIC_CC0),
    ("sfx", "ui_press_1.ogg"): (INT + "click_002.ogg", LIC_CC0),
    ("sfx", "ui_press_2.ogg"): (INT + "click_003.ogg", LIC_CC0),
    ("sfx", "ui_back_1.ogg"): (INT + "back_002.ogg", LIC_CC0),
    ("music", "menu.ogg"): (OLD + "1. The Last King (Loop).ogg", LIC_OLD),
    ("music", "duel_1.ogg"): (OLD + "28. March of Thorns (Loop).ogg", LIC_OLD),
    ("music", "duel_2.ogg"): (OLD + "27. Stone and Flame (Loop).ogg", LIC_OLD),
}


def used_files(data):
    """The (kind, name) pairs data/audio.json names."""
    used = set()
    for entry in data["sounds"].values():
        for f in entry["files"]:
            used.add(("sfx", f))
    for track in data["music"]["tracks"].values():
        for f in track["files"]:
            used.add(("music", f))
    return used


def main():
    data = json.loads(DATA.read_text(encoding="utf-8"))
    used = used_files(data)
    missing = sorted(u for u in used if u not in SOURCES)
    if missing:
        print("no source for:", ", ".join(f"{k}/{n}" for k, n in missing))
        return 1
    for kind in ("sfx", "music"):
        (OUT / kind).mkdir(parents=True, exist_ok=True)
    rows = []
    for (kind, name) in sorted(used):
        src_rel, lic = SOURCES[(kind, name)]
        src = ART / src_rel
        if not src.is_file():
            print("source file not found:", src)
            return 1
        dst = OUT / kind / name
        shutil.copyfile(src, dst)
        rows.append((f"{kind}/{name}", src_rel, lic, dst.stat().st_size))
    keep = {f"{k}/{n}" for k, n in used}
    for kind in ("sfx", "music"):
        for p in (OUT / kind).iterdir():
            base = p.name[:-7] if p.name.endswith(".import") else p.name
            if p.suffix in (".ogg", ".import") and f"{kind}/{base}" not in keep:
                p.unlink()
    total = sum(r[3] for r in rows)
    lines = [
        "# Audio sources",
        "",
        "Every file here is an unchanged copy from the packs under `F:\\UnityNVME\\Art`. "
        "`tools/art/import_audio.py` rewrites the whole folder from `data/audio.json`.",
        "",
        "| Output | Source | Licence | Bytes |",
        "|---|---|---|---|",
    ]
    for out, src, lic, size in rows:
        lines.append(f"| `{out}` | `{src}` | {lic} | {size} |")
    lines += ["", f"Total: {len(rows)} files, {total} bytes.", ""]
    (OUT / "SOURCES.md").write_text("\n".join(lines), encoding="utf-8", newline="\n")
    print(f"{len(rows)} files, {total} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
