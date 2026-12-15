"""Survey the grounded Captainskeleto packs for a Sapper (Alchemy Guild) face.

single.png: first frame of each one-character pack at 3x.
multi_N.png: whole multi-character sheets at 2x, two per row.
"""
from pathlib import Path
from PIL import Image, ImageDraw

PORT = Path(r"F:\UnityNVME\Art\Sprites\Portraits")
OUT = Path(__file__).parent
BG = (38, 43, 68, 255)
TEXT = (199, 220, 208, 255)

SINGLE = [
    ("Old Villager", "Old Villager Portrait by Captainskeleto/Old Villager Portrait.png"),
    ("Old Warrior", "Old Warrior Grey Beard by Captainskolot/Old Warrior grey Beard Sheet.png"),
    ("Warrior Beard", "Warrior with Beard Pack by Captainskolot/Warrior with Beard.png"),
    ("Women Black Hair", "Women Black Hair Portrait by Captainskolot/women black hair portrait.png"),
    ("Peasant", "Peasant Portrait Pack by Captainskeleto/Peasant portrait.png"),
    ("Women Peasant", "Women Peasant Pack by Captainskeleto/Women Peasant.png"),
    ("Lumberjack", "Lumberjack Portrait by Captainskeleto/Lumberjack Portrait Pack by Captainskeleto.png"),
    ("Master Chef", "Master Chef Portrait Pack by Captainskolot/Master Chef Portrait.png"),
    ("Women Chef", "Women Master Chef Portrait by Captainskolot/Women Master Chef portrait by Captainskolot.png"),
    ("Blond Villager", "Blond Villager Portrait Pack by Captainskeleto/blond villager portrait Sheet by Captainskeleto.png"),
    ("Blond Women", "Blond Villager Women Portrait Pack by Captainskeleto/Blond Villager Women.png"),
    ("Wise Wizard", "Wise Wizard Portrait Pack by Captainskeleto/Wise Wizard Portrait.png"),
    ("U Seamstress", "Ultimate Portrait Pack V1.0/Seamstress Women Portrait"),
    ("U Tavern Keeper", "Ultimate Portrait Pack V1.0/Tavern Keeper (Rowan)"),
    ("U Village Elder", "Ultimate Portrait Pack V1.0/Village Elder"),
    ("U Baker", "Ultimate Portrait Pack V1.0/Women Baker"),
    ("U Knight Cmdr", "Ultimate Portrait Pack V1.0/Knight Commander"),
    ("U Monk", "Ultimate Portrait Pack V1.0/Monk"),
    ("U Noblewoman", "Ultimate Portrait Pack V1.0/Noblewomen"),
    ("U Peasant Boy", "Ultimate Portrait Pack V1.0/Young Peasant Boy"),
    ("U Peasant Girl", "Ultimate Portrait Pack V1.0/Young Peasant Girl"),
]
MULTI = [
    ("Soldier Men", "Soldier Men Pack by Captainskeleto/Soldier Men by Captainskeleto.png"),
    ("Women Soldiers", "Women Soldiers Pack by Captainskeleto/Women Soldiers by Captainskeleto.png"),
    ("Man Mafia", "Man Mafia Portrait by Captainskeleto/Man Mafia Portrait Sheet.png"),
    ("Women Mafia", "Women Mafia Portrait by Captainskeleto/Women Mafia Portrait.png"),
    ("Viking Men", "Viking Men Portrait Pack by Captainskeleto/Viking Portrait male.png"),
    ("Women Pirates", "Women Pirates Portrait Pack by Captainskeleto/Women Pirates Portrait.png"),
    ("Women Portrait", "Women Portrait Pack by Captainskeleto/Women Portrait Pack by Captainskeleto.png"),
]


def first_frame(rel):
    p = PORT / rel
    if p.is_dir():
        p = sorted(p.glob("*1.png"))[0]
    return Image.open(p).convert("RGBA").crop((0, 0, 64, 64))


def grid(items, scale, cols, name):
    tiles = [(label, img.resize((img.width * scale, img.height * scale), Image.NEAREST)) for label, img in items]
    cw = max(t.width for _, t in tiles) + 12
    ch = max(t.height for _, t in tiles) + 20
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGBA", (cw * cols + 8, ch * rows + 8), BG)
    draw = ImageDraw.Draw(sheet)
    for i, (label, t) in enumerate(tiles):
        x, y = 8 + (i % cols) * cw, 4 + (i // cols) * ch
        draw.text((x, y), label, fill=TEXT)
        sheet.alpha_composite(t, (x, y + 14))
    sheet.save(OUT / name)
    print(name, sheet.size)


grid([(label, first_frame(rel)) for label, rel in SINGLE], 3, 7, "survey_single.png")
multi = [(label, Image.open(PORT / rel).convert("RGBA")) for label, rel in MULTI]
for n in range(0, len(multi), 4):
    grid(multi[n:n + 4], 2, 2, f"survey_multi_{n // 4}.png")
