"""Which Resurrect 64 colours appear in the Raven gem and spell sheets, and how often."""
from PIL import Image

RAVEN = "F:/UnityNVME/Art/Sprites/Raven Megapack/"
sheets = [RAVEN + "Gems and Jewels/With Outline/16x16.png",
          RAVEN + "Attributes, Skills, Spells and Scores/16x16.png",
          RAVEN + "Attributes, Menu and States/Outline/16x16.png"]
R64 = """2e222f 3e3546 625565 966c6c ab947a 694f62 7f708a 9babb2 c7dcd0 ffffff 6e2727 b33831 ea4f36
f57d4a ae2334 e83b3b fb6b1d f79617 f9c22b 7a3045 9e4539 cd683d e6904e fbb954 4c3e24 676633 a2a947
d5e04b fbff86 165a4c 239063 1ebc73 91db69 cddf6c 313638 374e4a 547e64 92a984 b2ba90 0b5e65 0b8a8f
0eaf9b 30e1b9 8ff8e2 323353 484a77 4d65b4 4d9be6 8fd3ff 45293f 6b3e75 905ea9 a884f3 eaaded 753c54
a24b6f cf657f ed8099 c32454 f04f78 f68181 fca790 fdcbb0""".split()
counts = {}
for s in sheets:
    for c in Image.open(s).convert("RGBA").get_flattened_data():
        if c[3] == 255:
            h = "%02x%02x%02x" % c[:3]
            counts[h] = counts.get(h, 0) + 1
inpal = sum(v for k, v in counts.items() if k in R64)
total = sum(counts.values())
print(f"{len(counts)} colours in sheets; {inpal / total:.1%} of pixels are Resurrect 64")
print("R64 colours present:", " ".join(f"{k}:{counts[k]}" for k in R64 if k in counts))
print("R64 colours absent:", " ".join(k for k in R64 if k not in counts))
print("top non-R64:", sorted(((v, k) for k, v in counts.items() if k not in R64), reverse=True)[:12])
