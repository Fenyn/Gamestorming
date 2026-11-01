"""Combine the lab's fixed-time captures into treatment comparison sheets."""
from pathlib import Path
import argparse
import json
from PIL import Image, ImageDraw

DEFAULT = Path(__file__).resolve().parents[3] / ".godot/vfx_lab_shots"
TITLES = ["Stock 3D", "Pixel render", "Pixel + palette"]


def make_sheets(folder: Path) -> None:
    records = json.loads((folder / "captures.json").read_text(encoding="utf-8"))
    groups = sorted({(r["sample"], r["close"], r["bright"]) for r in records})
    for sample, close, bright in groups:
        selected = [r for r in records if (r["sample"], r["close"], r["bright"]) == (sample, close, bright)]
        name = selected[0]["name"]
        for times, suffix in [([0.12, 0.4, 0.9], ""), ([1.8, 3.35], "_end")]:
            frames = [r for r in selected if any(abs(r["time"] - t) < 0.01 for t in times)]
            if not frames:
                continue
            sheet = Image.new("RGB", (1440, 60 + len(times) * 490), "#141b23")
            draw = ImageDraw.Draw(sheet)
            draw.text((14, 10), name, fill="#eee5d2")
            for column, title in enumerate(TITLES):
                draw.text((column * 480 + 14, 32), title, fill="#eee5d2")
            for record in frames:
                row = min(range(len(times)), key=lambda i: abs(times[i] - record["time"]))
                image = Image.open(folder / record["file"]).convert("RGB")
                image.thumbnail((474, 466), Image.Resampling.NEAREST)
                x = record["column"] * 480 + (480 - image.width) // 2
                y = 60 + row * 490
                sheet.paste(image, (x, y))
                draw.text((record["column"] * 480 + 12, y + 468), f'{record["time"]:.2f} s', fill="#eee5d2")
            output = folder / f'sheet_{sample:02d}_{"close" if close else "game"}_{"bright" if bright else "dark"}{suffix}.png'
            sheet.save(output)
            print(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--folder", type=Path, default=DEFAULT)
    make_sheets(parser.parse_args().folder)
