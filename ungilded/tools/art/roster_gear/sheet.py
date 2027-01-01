from heroes import *
from PIL import ImageDraw,ImageFont
S=5;cw,ch=78,70;F=ImageFont.load_default(20)
rows=[('elara',[('leather','rapier','shortsword','starting gear: leather, rapier'),('mail','longsword','shield','chain mail, longsword, shield'),('scale','shortbow','','scale mail, shortbow'),('full_plate','greatsword','','full plate, greatsword')]),
('tharr',[('breastplate','scimitar','shield','starting gear: breastplate, scimitar'),('mail','warhammer','shield','chain mail, warhammer, shield'),('leather','crossbow','','leather, crossbow'),('full_plate','maul','','full plate, maul')]),
('arkus',[('hide','greataxe','','starting gear: hide, greataxe'),('leather','battle-axe','hatchet','leather, two axes'),('scale','glaive','','scale mail, glaive'),('half_plate','longsword','shield','half plate, longsword, shield')]),
('flick',[('leather','dagger','','leather, dagger'),('padded','staff','','padded armor, staff'),('hide','shortbow','','hide, shortbow'),('mail','mace','shield','chain mail, mace, shield')])]
LH=26
out=Image.new('RGBA',(cw*5*S,(ch*S+LH)*len(rows)),(90,95,100,255));d=ImageDraw.Draw(out)
for j,(n,g) in enumerate(rows):
    h=hero(n);ims=[(Image.open(f'{G}{n}/rest_1.png').convert('RGBA'),n.title()+' now')]+[(figure(h,c,w,o),t) for c,w,o,t in g]
    for i,(im,t) in enumerate(ims):
        y=j*(ch*S+LH);out.alpha_composite(im.crop((20,OY-ch+4,20+cw,OY+4)).resize((cw*S,ch*S),0),(i*cw*S,y+LH));d.text((i*cw*S+8,y+4),t,font=F,fill='white')
out.convert('RGB').save(sys.argv[1])
