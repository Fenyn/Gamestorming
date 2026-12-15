"""Builds picks_sheet_01.png (machines) and picks_sheet_02.png (world, items) from manifest.json.
Preview source: the pack's own preview image when it has one (Kenney, Ozea ores), otherwise
the software render in previews/ (marked 'own render'). No preview at all: blank cell, 'no preview'.
Run: python -I make_sheet.py"""
import sys, os, json, glob
sys.path.insert(0, r'C:\Users\Midge\AppData\Roaming\Python\Python313\site-packages')
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
M = r'F:\UnityNVME\Art\Models'
man = json.load(open(os.path.join(HERE, 'manifest.json'), encoding='utf8'))


def preview(e):
    """returns (path, kind) or (None, None)"""
    p = e['source_path']
    stem = os.path.splitext(os.path.basename(p))[0]
    pk = e['pack']
    if pk == 'Kenney Factory Kit':
        f = os.path.join(M, 'Kenney', 'kenney_factory-kit', 'Previews', stem + '.png')
        return (f, 'pack') if os.path.exists(f) else (None, None)
    if pk == 'Kenney Space Kit':
        f = os.path.join(M, 'Kenney', 'kenney_space-kit', 'Isometric', stem + '_NE.png')
        return (f, 'pack') if os.path.exists(f) else (None, None)
    if pk == 'Ozea I_001':
        d = glob.glob(os.path.join(M, 'Ozea_Studio_Ultimate_SciFi_Asset_Library', 'Pack_SciFi_I_001_*', '03_IMAGES', '256x256'))[0]
        n = stem.replace('Cristalite', 'Cristalite')
        f = os.path.join(d, n + '_256.png')
        return (f, 'pack') if os.path.exists(f) else (None, None)
    if pk.startswith('KayKit'):
        f = os.path.join(HERE, 'previews', 'kaykit', stem + '.png')
    elif pk.startswith('Quaternius'):
        f = os.path.join(HERE, 'previews', 'quaternius', stem + '.png')
    else:
        f = os.path.join(HERE, 'previews', 'ozea_' + pk.split()[1], stem + '.png')
    return (f, 'render') if os.path.exists(f) else (None, None)


CELL, LAB, COLS, HEAD = 176, 30, 10, 22
BG = (52, 54, 64)
font = ImageFont.load_default()


def sheet(groups, out):
    rows = 0
    for _, items in groups:
        rows += (len(items) + COLS - 1) // COLS
    H = rows * (CELL + LAB) + len(groups) * HEAD
    im = Image.new('RGB', (COLS * CELL, H), BG)
    d = ImageDraw.Draw(im)
    y = 0
    for title, items in groups:
        d.text((6, y + 6), title.upper(), fill=(160, 220, 255), font=font)
        y += HEAD
        for i, m in enumerate(items):
            x = (i % COLS) * CELL
            yy = y + (i // COLS) * (CELL + LAB)
            p, kind = (None, None)
            if m['pick']:
                p, kind = preview(m['pick'])
            if p:
                t = Image.open(p).convert('RGBA')
                s = (CELL - 10) / max(t.size)
                t = t.resize((max(1, int(t.width * s)), max(1, int(t.height * s))), Image.LANCZOS)
                im.paste(t, (x + (CELL - t.width) // 2, yy + (CELL - t.height) // 2), t)
            d.text((x + 4, yy + CELL - 2), m['id'], fill=(255, 255, 0), font=font)
            if not m['pick']:
                note = 'none: grey box'
            elif p is None:
                note = 'no preview'
            else:
                pk = m['pick']['pack'].replace('Kenney Factory Kit', 'K.Factory').replace('Kenney Space Kit', 'K.Space').replace('KayKit Space Base Bits', 'KayKit').replace('Quaternius Ultimate Space Kit', 'Quaternius')
                note = pk + (' (own render)' if kind == 'render' else '')
            d.text((x + 4, yy + CELL + 11), note, fill=(190, 190, 200), font=font)
        y += ((len(items) + COLS - 1) // COLS) * (CELL + LAB)
    assert max(im.size) < 1900, im.size
    im.save(out)
    print(out, im.size)


by = lambda k: [m for m in man if m['kind'] == k]
sheet([('machines', by('machine'))], os.path.join(HERE, 'picks_sheet_01.png'))
sheet([('world', by('world')), ('items', by('item'))], os.path.join(HERE, 'picks_sheet_02.png'))
