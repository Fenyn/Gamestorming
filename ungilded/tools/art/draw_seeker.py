"""Draw the dead truth-seeker and what they carried. Code-drawn on fixed grids from a locked hex list.
python tools/art/draw_seeker.py OUT_DIR   writes the five seeker_*.png of assets/sprites/decor/sewer and fails on any
colour off the list. The body, key, book and letter share one canvas, 0.02 m a pixel, so a new width needs a new Size in sewer.tscn."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw
OUT=Path(sys.argv[1]); OUT.mkdir(parents=True,exist_ok=True)
P={ # ramps from design/sprite-style/README.md
 'b':'E0CFAA','B':'A08D73','d':'594439','h':'EFE0B7',            # bone: kobold horn and belly, goblin loincloth shadow
 'c':'7A8462','C':'4B5741','K':'2A3529','k':'181E1B','l':'B0B68F', # coat: monitor lizard greens
 't':'45413A','T':'302D29','u':'5C564B',                         # trousers
 'o':'76543C','O':'523B2B','q':'332A22','p':'977253',            # leather
 's':'DAD9CA','S':'727575','m':'9D9E9A','M':'454747',            # steel, iron
 'g':'E5C47C','G':'CFA65C','j':'967749',                         # gold trim
 'n':'1E2222','A':'424B50',                                     # black glass
 'w':'EEE5D2','W':'C3D0CE','r':'852E28','R':'612520',            # parchment, dried blood
}
def rgb(k): h=P[k]; return tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
class Cv:
    def __init__(s,w,h): s.im=Image.new('RGBA',(w,h),(0,0,0,0)); s.d=ImageDraw.Draw(s.im)
    def poly(s,k,*pts): s.d.polygon(pts,fill=rgb(k))
    def line(s,k,*pts,w=1): s.d.line(pts,fill=rgb(k),width=w)
    def px(s,k,*pts):
        for p in pts: s.im.putpixel(p,rgb(k))
    def run(s,k,y,x0,x1): s.d.line([(x0,y),(x1,y)],fill=rgb(k))
    def rows(s,x,y,rows):
        for j,r in enumerate(rows):
            for i,c in enumerate(r):
                if c!='.': s.im.putpixel((x+i,y+j),rgb(c))
    def save(s,n):
        ok={rgb(k) for k in P}
        for c in s.im.get_flattened_data():
            if c[3] and c not in ok: sys.exit(f'{n}: colour off the list {c}')
        s.im.save(OUT/n); print(n,s.im.size,s.im.getbbox(),len({c for c in s.im.get_flattened_data() if c[3]}),'colours')

SKULL = [
 "...hhhhb....",
 ".hhbbbbbbb..",
 ".hbbbbbbbbb.",
 "hbbbbbbbbbbB",
 "bbbbbbbbbbbB",
 "bbddbbbbbbBB",
 "bdqqdbbdddbB",
 "BdqqbbdqqqdB",
 "BBdbbdbqqdBB",
 ".BBbdqdbbbB.",
 "...bbbbbbB..",
 "...bdbdbdB..",
 "...BbBbBb...",
 "....BBBB....",
]
W, H = 72, 54
def body():
    c = Cv(W, H)
    # coat skirts on the floor, hem chewed ragged
    c.poly('K',(17,36),(47,36),(53,45),(50,48),(24,49),(13,45))
    c.poly('C',(17,37),(24,37),(20,46),(13,45))
    # back panels and the dark inside
    c.poly('C',(22,24),(28,21),(38,21),(43,24),(45,40),(20,40)); c.poly('q',(27,22),(39,22),(40,39),(26,39))
    # ribs, bare spine to the belt
    c.line('B',(33,22),(32,31),(32,37),w=2); c.line('b',(33,22),(32,30))
    for x,y,l,r in ((33,24,4,5),(33,26,5,5),(32,28,5,6),(32,30,5,5),(32,32,4,4)):
        c.line('b',(x-l,y+1),(x-l+1,y),(x-1,y)); c.line('B',(x+2,y),(x+r-1,y),(x+r,y+1))
    # coat fronts
    c.poly('c',(21,24),(27,21),(29,24),(27,32),(26,40),(20,40)); c.line('l',(22,23),(26,21))
    c.poly('C',(23,30),(27,28),(26,40),(21,40)); c.line('K',(28,26),(27,32),(27,38))
    c.poly('C',(39,21),(43,24),(45,40),(41,40),(40,30)); c.line('K',(39,27),(40,33),(40,38))
    # hips and belt
    c.poly('t',(26,39),(41,39),(43,45),(27,45)); c.run('o',37,26,40); c.run('O',38,26,40); c.rows(30,36,["gGj","gqj","jjj"])
    # far leg, out along the floor to the right: thigh, knee, shin, then the boot on its heel
    c.poly('t',(35,39),(44,38),(52,41),(59,43),(59,49),(51,49),(43,49),(35,47))
    c.poly('T',(35,45),(43,46),(51,46),(59,47),(59,49),(51,49),(43,49),(35,48))
    c.line('u',(43,38),(47,39),(52,41)); c.line('T',(51,43),(52,45))
    c.rows(57,37,[".......ooo..",
                  "......oppoO.",
                  "......oooOOq",
                  "......oooOOq",
                  "......oooOOq",
                  "ppp...oooOOq",
                  "opppooooOOOq",
                  "ooooooooOOOq",
                  "ooooooooOOOq",
                  "oooooooOOOOq",
                  "OOOOOOOOOOOq",
                  "OOOOOOOOOOq.",
                  ".OO..qOOOq.."])
    # arm over the lap
    c.poly('C',(39,22),(44,23),(50,33),(48,37),(41,39),(40,35),(43,32)); c.poly('c',(40,22),(44,23),(49,32),(46,34),(42,29)); c.line('l',(40,21),(43,22))
    c.line('K',(43,34),(46,34)); c.line('K',(42,40),(48,38)); c.poly('K',(41,35),(42,35),(42,39),(41,39))
    c.line('b',(37,36),(40,36)); c.line('B',(37,38),(40,38)); c.rows(32,36,["..bbb","bbbbb","bBbbB","b.bB.",".b.b."])
    # arm fallen to the floor
    c.poly('c',(22,23),(26,25),(23,32),(19,36),(13,33),(17,26)); c.poly('C',(23,27),(25,26),(23,33),(19,36),(17,35)); c.line('l',(21,23),(17,27),(14,32))
    c.poly('c',(13,32),(18,35),(16,40),(10,38)); c.poly('C',(17,34),(19,36),(17,41),(14,40)); c.line('K',(15,35),(18,34))
    c.poly('K',(10,38),(16,40),(16,41),(10,39))
    c.line('b',(12,41),(11,44)); c.line('B',(14,41),(13,44)); c.rows(5,44,["....bbbb.","..bbbbbbb",".bBbBbbBb","b.b.bB.bB"])
    # near leg, knee drawn up: thigh coming forward, knee, shin, boot side on with its toe to the left
    c.poly('q',(26,34),(33,37),(38,42),(38,46),(33,49),(28,48),(27,42))
    c.poly('t',(23,32),(28,32),(36,40),(36,45),(31,46),(25,40)); c.poly('T',(27,38),(31,42),(36,44),(35,47),(30,47),(27,43))
    c.poly('t',(22,33),(28,33),(29,37),(28,45),(22,45),(21,37)); c.poly('T',(26,37),(29,36),(28,45),(25,45))
    c.line('u',(22,33),(24,31),(27,31)); c.line('u',(21,35),(21,38))
    c.rows(14,43,[".......ppppooO.",
                  ".......pooooOO.",
                  ".......poooOOO.",
                  "......ooooooOO.",
                  "....poooooooOO.",
                  "..ppoooooooOOO.",
                  ".oooooooOOOOOO.",
                  "ooooOOOOOOOOOO.",
                  "qqqqqqqqqqqqqq."])
    # collar, skull
    c.poly('K',(29,20),(41,20),(42,24),(30,23)); c.rows(30,12,SKULL)
    holes(c); return c
def holes(c):
    """Chewed holes: ragged dark lining, bone showing in some. '.' leaves the pixel, ' ' cuts it out."""
    def cut(x,y,rows):
        for j,r in enumerate(rows):
            for i,k in enumerate(r):
                if k == ' ': c.im.putpixel((x+i,y+j),(0,0,0,0))
                elif k != '.': c.px(k,(x+i,y+j))
    cut(16,28,["..q..",".qqqq","qqbBq",".qbBq",".qq..","..q.."])        # sleeve, arm bone
    cut(42,40,[".q..q..","qqqqqq.","qbbbbBq","BbBBBqq",".q.qq.."])       # far thigh, thigh bone
    cut(22,36,[".q..","qqqq","qbBq","qbBq",".bBq",".q.q"])                 # near shin, shin bone
    cut(44,27,[".q.","qqq","qqqq",".qq.","..q."])                            # lap sleeve, lining
    cut(10,38,[" K. .."])                                                   # chewed cuff
def key():
    c = Cv(W, H)
    c.rows(0,47,[".sss..........","ss.sm.........","s...mssssssss.","sm.mmmmmmmmmm.",".mmm....m.mm..","........m..m.."])
    return c


def book():
    """On the body's canvas: the closed book across the lap, under the letter. Its foot shows the black glass."""
    c=Cv(W,H)
    for i in range(21):
        x,y=33+i,35+i//5; spine=i<4
        c.line('O' if spine else 'o',(x,y),(x,y+9)); c.px('o' if spine else 'p',(x,y)); c.px('q' if i in (0,4) else 'n' if not spine else 'O',(x,y+10),(x,y+11)); c.px('q',(x,y+12))
        if i in (9,10,11,12): c.px('A',(x,y+10))
    for p in ((53,39),(52,39),(53,40)): c.px('g',p)
    for p in ((53,48),(52,48),(53,47)): c.px('j',p)
    return c
def letter():
    """On the body's canvas: a sheet folded in three across the lap, dried blood on the outer fold."""
    c=Cv(W,H)
    face=["hhhhhhhhhhhhhhh","wrrwrwrrwrrrwrW","wrRwrrwrwrRwwrW","wwwwwwwwwwwwwwW","wrwrrwrrrwrrwwW","wrrwRrwrwwrRwwW","WWWWWWWWWWWWWWB","BwwwwwwwwwwwwwB",".BBBBBBBBBBBBBB"]
    for y,r in enumerate(face):
        for i,k in enumerate(r):
            if k!='.': c.px(k,(35+i,36+y+i//5))
    return c
def dagger():
    """The Father's work: the Player's own blade steel and gold guard, a leather grip."""
    c=Cv(28,12)
    c.rows(0,1,[
     ".......GG...................",
     ".......gG...................",
     "gg.....gG...................",
     "gGpoOpogGssssssssssssss.....",
     "GjoOqoOgGmmmmmmmmmmmmmssss..",
     "GjOqOOqgGmmmmmmmmmmmmmmmmsss",
     "GjOqOqOgjSSSSSSSSSSSSSSSSS..",
     ".j.....gjMSSSSSSSSSSSSS.....",
     ".......gj...................",
     ".......Gj...................",
    ])
    return c
if __name__ == '__main__':
    for n, f in (('body', body), ('key', key), ('letter', letter), ('book', book), ('dagger', dagger)): f().save(f'seeker_{n}.png')
