"""Render each pixel font at several sizes without anti-aliasing, enlarged 3x, to find crisp sizes."""
import sys
from PIL import Image, ImageDraw, ImageFont

F = "F:/UnityNVME/Art/Fonts/"
fonts = [
    ("Pixeloid Sans", F + "Pixeloid_Font_1_0/TrueType (.ttf)/PixeloidSans.ttf", [9, 18]),
    ("Pixeloid Bold", F + "Pixeloid_Font_1_0/TrueType (.ttf)/PixeloidSans-Bold.ttf", [9, 18]),
    ("Alagard", F + "alagard/alagard.ttf", [16, 32]),
    ("PixelBastarda", F + "PixelBastarda_2.01/2.00/PixelBastarda-Regular.ttf", [8, 16, 24]),
    ("Knightwood", F + "Knightwood 16px Pixel Font - v1.1 - tjtrewin.itch.io/Knightwood.ttf", [16]),
    ("Compass 9", F + "compass_9_v3/Compass 9.ttf", [9, 18, 24]),
]
text = "Mason 70/70 Wall: Convert Pattern to Stone. 6G 4R"
W = 600
rows = []
for name, path, sizes in fonts:
    for size in sizes:
        font = ImageFont.truetype(path, size)
        img = Image.new("RGBA", (W, size * 2 + 6), (34, 32, 52, 255))
        d = ImageDraw.Draw(img)
        d.fontmode = "1"
        d.text((2, 2), f"{name} {size}: {text}", font=font, fill=(240, 230, 210, 255))
        rows.append(img)
h = sum(r.height for r in rows)
sheet = Image.new("RGBA", (W, h), (0, 0, 0, 255))
y = 0
for r in rows:
    sheet.alpha_composite(r, (0, y))
    y += r.height
sheet = sheet.resize((W * 3, h * 3), Image.NEAREST)
sheet = sheet.crop((0, 0, min(sheet.width, 1800), sheet.height))
sheet.save(sys.argv[1])
print(sys.argv[1], sheet.size)
