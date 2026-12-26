"""Draws the roll panel's own modifier icons (assets/ui/roll_icons.png) from code, in the two colours and on the 22 px
grid of the condition icons. RollModifiers reads the cells in this order: multiple attack, range, cover, raised shield.
python tools/art/draw_roll_icons.py"""
import os
from PIL import Image,ImageDraw
HERE=os.path.dirname(os.path.abspath(__file__)); N=22
L,D=(219,227,242,255),(34,32,52,255)
def swords(d):
    for x,y in((5,4),(16,0)):
        d.polygon([(x,y),(x+2,y+2),(x+2,y+12),(x-2,y+12),(x-2,y+2)],fill=D,outline=L)
        d.rectangle((x-4,y+12,x+4,y+14),fill=D,outline=L); d.rectangle((x-1,y+14,x+1,y+17),fill=D,outline=L)
def arrow(d):
    d.line((4,17,15,6),fill=L,width=3); d.line((4,17,15,6),fill=D,width=1)
    d.polygon([(12,2),(19,2),(19,9)],fill=D,outline=L)
    for i in(0,4): d.line((2+i,15-i,2+i,19-i),fill=L); d.line((2+i,19-i,6+i,19-i),fill=L)
def wall(d):
    d.rectangle((0,5,21,19),fill=D,outline=L)
    for y in(10,15): d.line((0,y,21,y),fill=L)
    for y,xs in((5,(7,14)),(10,(4,11,18)),(15,(7,14))):
        for x in xs: d.line((x,y,x,y+4),fill=L)
def shield(d):
    d.polygon([(3,2),(18,2),(18,11),(11,20),(10,20),(3,11)],fill=D,outline=L); d.line((10,5,10,16),fill=L); d.line((11,5,11,16),fill=L); d.line((6,8,15,8),fill=L); d.line((6,9,15,9),fill=L)
im=Image.new('RGBA',(N*4,N))
for i,draw in enumerate((swords,arrow,wall,shield)):
    c=Image.new('RGBA',(N,N)); draw(ImageDraw.Draw(c)); im.paste(c,(i*N,0))
bad={p for _,p in im.getcolors()}-{L,D,(0,0,0,0)}
assert not bad,bad
im.save(os.path.join(HERE,'../../assets/ui/roll_icons.png')); print(im.size,'palette ok')
