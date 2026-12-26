"""The Prologue Player holding the open book: his standing frames with the forearms redrawn round it.
python draw_hold.py SPRITE_DIR OUT_DIR   writes book_, book_awake_ and book_sign_<side>_<n>.png, 128x104, five sides, ten frames."""
import sys,os,math
from PIL import Image, ImageDraw
SRC,OUT=sys.argv[1],sys.argv[2]; os.makedirs(OUT,exist_ok=True)
H=lambda h: tuple(int(h[i:i+2],16) for i in (0,2,4))+(255,)
SKIN={H(x) for x in ('F3BF99','EAB68C','C78B64','AA8366','CF946F','93513E','D18E6B','F5C69E')}
s0,s1,s2,s3=H('F3BF99'),H('EAB68C'),H('C78B64'),H('AA8366')
n,N,a,A=H('1E2222'),H('181F21'),H('252E2E'),H('424B50')              # black glass
o,O,q,p=H('76543C'),H('523B2B'),H('332A22'),H('977253')                # leather
w,W=H('EEE5D2'),H('C3D0CE'); g=H('E5C47C'); x_=H('D49E77')              # lines, corner, copper
# erase: (columns, first row) of the hanging forearms. quad: his right near corner, his left near, his left far, his right far.
V=dict(
 front  =dict(erase=[(38,47,69),(58,66,69)],quad=[(41,64),(63,64),(64,72),(40,72)],under=2),
 front34=dict(erase=[(36,48,69),(56,63,66)],quad=[(46,68),(59,62),(67,66),(54,73)],under=2),
 side   =dict(erase=[(40,53,69)],quad=[(55,70),(55,64),(68,63),(69,69)],under=2),
 back34 =dict(erase=[(34,39,68),(56,66,69)],quad=[(58,69),(48,64),(57,59),(68,64)],under=1),
 back   =dict(erase=[(37,45,69),(58,66,69)],quad=None,under=0))
def lerp(u,v,t): return (u[0]+(v[0]-u[0])*t,u[1]+(v[1]-u[1])*t)
def at(Q,u,v): return lerp(lerp(Q[0],Q[1],u),lerp(Q[3],Q[2],u),v)      # u from his right to his left, v from him outward
def R(P): return tuple(int(round(c)) for c in P)
def book(Q,under,awake,turned):
    im=Image.new('RGBA',(128,104)); d=ImageDraw.Draw(im); P=[R(c) for c in Q]
    for k in range(under,0,-1): d.polygon([(X,Y+k) for X,Y in P],fill=q if k==under else O)
    d.polygon(P,fill=o); d.line([P[0],P[1]],fill=p)
    for l,r in ((.09,.46),(.54,.93)):
        d.polygon([R(at(Q,l,.17)),R(at(Q,r,.17)),R(at(Q,r,.85)),R(at(Q,l,.85))],fill=n)
        if not awake and (not turned or l<.5): d.line([R(at(Q,l+.10,.75)),R(at(Q,l+.24,.25))],fill=A)
    d.line([R(at(Q,.5,0)),R(at(Q,.5,1))],fill=o if turned else O)
    if awake==2:                                                      # the lines run together into the symbol: a ring round an eye
        ring=[R(at(Q,.5+.42*math.sin(t*math.tau/24),.5-.36*math.cos(t*math.tau/24))) for t in range(25)]
        d.line(ring,fill=w)
        X,Y=R(at(Q,.5,.5)); d.line([(X-1,Y),(X+1,Y)],fill=W)
    elif awake and turned:
        d.line([R(at(Q,.18,.45)),R(at(Q,.44,.45))],fill=w); d.line([R(at(Q,.58,.45)),R(at(Q,.72,.45))],fill=w)
        X,Y=R(at(Q,.8,.5)); d.rectangle([X-1,Y-1,X+1,Y],fill=W)
    elif awake:
        d.line([R(at(Q,.16,.3)),R(at(Q,.16,.55)),R(at(Q,.34,.55)),R(at(Q,.34,.78)),R(at(Q,.45,.78))],fill=w)
        d.line([R(at(Q,.58,.78)),R(at(Q,.74,.78)),R(at(Q,.74,.6))],fill=w)
        X,Y=R(at(Q,.74,.36))
        for e in ((-1,0),(1,0),(0,-1),(0,1)): im.putpixel((X+e[0],Y+e[1]),W)
        im.putpixel(R(at(Q,.5,.5)),x_)
    return im
def limb(im,u,v,r0,r1,back=0):
    d=ImageDraw.Draw(im); m,sh=(s2,s3) if back else (s1,s2); L=max(abs(v[0]-u[0]),abs(v[1]-u[1]),1)
    for i in range(int(L)+1):
        c=lerp(u,v,i/L); r=r0+(r1-r0)*i/L
        for y in range(int(round(c[1]-r)),int(round(c[1]+r))+1): im.putpixel((int(round(c[0])),y),sh if y>c[1]+r*.35 else m)
def rows(im,x,y,rs):
    k={'a':s0,'b':s1,'c':s2,'d':s3}
    for j,r in enumerate(rs):
        for i,c in enumerate(r):
            if c in k: im.putpixel((x+i,y+j),k[c])
def pose(vw,k,awake):
    f=Image.open(f'{SRC}/stand_{vw}_{k}.png').convert('RGBA'); lift=-1 if 3<=k<=7 else 0; c=V[vw]
    for l,r,t in c['erase']:
        for y in range(t+lift,84):
            for x in range(l,r+1):
                if f.getpixel((x,y)) in SKIN: f.putpixel((x,y),(0,0,0,0))
    for l,r,t in c['erase']:                                          # the cloth the hand hung over
        for y in range(t+lift,84):
            solid=[x for x in range(128) if f.getpixel((x,y))[3]]
            for x in range(l,r+1):
                if solid and not f.getpixel((x,y))[3] and solid[0]<x<solid[-1]:
                    f.putpixel((x,y),H('382D25') if y>=76+lift else f.getpixel((min(solid,key=lambda e:(abs(e-x),-e)),y)))
    if vw=='front': f.paste((0,0,0,0),(61,75+lift,72,80+lift))          # the hand's own edge
    if vw in ('front','front34','side'):                              # the head bowed to the page
        h=f.crop((0,0,128,55)); f.paste((0,0,0,0),(0,0,128,1)); f.paste(h,(0,1),h); 
        for x in range(128):
            top=next((y for y in range(55) if h.getpixel((x,y))[3]),None)
            if top is not None: f.putpixel((x,top),(0,0,0,0))
    front=Image.new('RGBA',f.size); behind=Image.new('RGBA',f.size)
    b=book(c['quad'],c['under'],awake,vw!='front') if c['quad'] else None
    if vw=='front':
        front.alpha_composite(b); rows(front,38,68,['.bb.','bbbb','abbb','bbbc','.bcc','.cc.']); rows(front,63,68,['.bb.','bbbb','bbba','cbbb','ccb.','.cc.'])
    elif vw=='front34':
        rows(front,62,62,['.cc','ccc','ccd']); front.alpha_composite(b); limb(front,(41,70),(48,71),2.4,1.8); rows(front,48,69,['.bb.','abbb','bbbc','.cc.'])
    elif vw=='side':
        front.alpha_composite(b); limb(front,(49,70),(59,71),2.6,1.8); rows(front,60,68,['bb..','abbb','bbbc','.cc.'])
    elif vw=='back34':
        behind.alpha_composite(b); limb(front,(60,69),(63,68),2.4,1.8); rows(front,63,66,['bb.','bbb','bbc','cc.'])
    if lift:
        for z in (front,behind):
            m=z.copy(); z.paste((0,0,0,0),(0,0,128,104)); z.paste(m,(0,lift))
    behind.alpha_composite(f); behind.alpha_composite(front); return behind
if __name__=='__main__':
    for vw in V:
        for k in range(1,11):
            for aw in (0,1,2): pose(vw,k,aw).save(f'{OUT}/book{("","_awake","_sign")[aw]}_{vw}_{k}.png')
