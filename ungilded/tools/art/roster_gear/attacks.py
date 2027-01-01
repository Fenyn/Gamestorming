from heroes import *
from PIL import ImageDraw,ImageFont
S=3;cw,ch=122,92
P=[('elara','leather','rapier','shortsword'),('tharr','breastplate','scimitar','shield'),('arkus','hide','greataxe',''),('flick','hide','shortbow','')]
fr=[]
sq=[f'rest_{i}' for i in (1,1,4,4,7,7,10,10)]+[f'attack_{i}' for i in range(1,11)]
for f in sq:
    o=Image.new('RGBA',(cw*4,ch),(90,95,100,255))
    for i,(n,c,w,of) in enumerate(P):
        im=figure(hero(n),c,w,of,f);o.alpha_composite(im.crop((4,OY-ch+4,4+cw,OY+4)),(i*cw,0))
    fr.append(o.resize((cw*4*S,ch*S),0).convert('P',palette=1,colors=128))
fr[0].save(sys.argv[1],save_all=True,append_images=fr[1:],duration=[110]*8+[90,90,110,130,50,60,110,110,110,130],loop=0)
st=Image.new('RGB',(cw*5*3,ch*4*3))
for j,(n,c,w,of) in enumerate(P):
    for i,f in enumerate((2,4,5,6,8)):
        o=Image.new('RGBA',(cw,ch),(90,95,100,255));o.alpha_composite(figure(hero(n),c,w,of,f'attack_{f}').crop((4,OY-ch+4,4+cw,OY+4)));st.paste(o.resize((cw*3,ch*3),0).convert('RGB'),(i*cw*3,j*ch*3))

