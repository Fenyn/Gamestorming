"""List opaque connected components (bounding boxes) in a sprite sheet.

usage: python components.py <png> [min_area] [region x0,y0,x1,y1]
"""
import sys
from PIL import Image

path = sys.argv[1]
min_area = int(sys.argv[2]) if len(sys.argv) > 2 else 4
region = None
if len(sys.argv) > 3:
    region = tuple(int(v) for v in sys.argv[3].split(","))

img = Image.open(path).convert("RGBA")
w, h = img.size
px = img.load()
seen = bytearray(w * h)
x0, y0, x1, y1 = region if region else (0, 0, w, h)
boxes = []
for y in range(y0, y1):
    for x in range(x0, x1):
        i = y * w + x
        if seen[i] or px[x, y][3] == 0:
            continue
        stack = [(x, y)]
        seen[i] = 1
        bx0, by0, bx1, by1, n = x, y, x, y, 0
        while stack:
            cx, cy = stack.pop()
            n += 1
            bx0, by0 = min(bx0, cx), min(by0, cy)
            bx1, by1 = max(bx1, cx), max(by1, cy)
            for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                if x0 <= nx < x1 and y0 <= ny < y1:
                    j = ny * w + nx
                    if not seen[j] and px[nx, ny][3] != 0:
                        seen[j] = 1
                        stack.append((nx, ny))
        if n >= min_area:
            boxes.append((by0, bx0, bx1 - bx0 + 1, by1 - by0 + 1, n))
boxes.sort()
print(f"{path} {w}x{h}, {len(boxes)} components")
for by0, bx0, bw, bh, n in boxes:
    print(f"x={bx0:4d} y={by0:4d} w={bw:3d} h={bh:3d} px={n}")
