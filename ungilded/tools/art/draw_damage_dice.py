"""Draws the roll panel's damage dice (assets/ui/damage_dice.png) from code with the d20's palettes: a d4, d6, d8, d10
and d12 turned in 3D, one palette index per pixel, checked against the hex list. Each palette takes ten rows of twelve
24 px cells: for each die its tumble (six frames), then its faces from 1 up. DamageDice reads the palettes and dice in
this order. python tools/art/draw_damage_dice.py"""
import itertools, math, os
from PIL import Image
from draw_roll_die import PAL, P, LIGHT, sub, dot, cross, norm, mul, app, rot, stamp, paint
HERE=os.path.dirname(os.path.abspath(__file__))
SIZE=24; COLUMNS=12; TUMBLE=6; LOOKS=('hero','monster')
# digits 4 wide and 7 high, a 1 of 2 wide, so two of them fit a face
DIGITS=[" ## |#  #|#  #|#  #|#  #|#  #| ## "," #|##| #| #| #| #| #"," ## |#  #|   #|  # | #  |#   |####","### |   #|   #| ## |   #|   #|### ","  # | ## |# # |# # |####|  # |  # ","####|#   |### |   #|   #|#  #| ## "," ## |#   |### |#  #|#  #|#  #| ## ","####|   #|  # |  # | #  | #  | #  "," ## |#  #|#  #| ## |#  #|#  #| ## "," ## |#  #|#  #| ###|   #|   #| ## "]
def solid(points):
    """The faces of a convex solid: every plane that has all points on one side, its corners in order."""
    faces={}
    for t in itertools.combinations(range(len(points)),3):
        a,b,c=(points[i] for i in t); n=cross(sub(b,a),sub(c,a))
        if dot(n,n)<1e-9: continue
        n=norm(n); d=dot(n,a)
        if d<0: n=tuple(-x for x in n); d=-d
        if any(dot(n,p)>d+1e-4 for p in points): continue
        on=tuple(i for i,p in enumerate(points) if abs(dot(n,p)-d)<1e-4)
        mid=tuple(sum(points[i][k] for i in on)/len(on) for k in range(3)); u=norm(sub(points[on[0]],mid)); v=cross(n,u)
        faces[on]=sorted(on,key=lambda i:math.atan2(dot(sub(points[i],mid),v),dot(sub(points[i],mid),u)))
    m=max(math.sqrt(dot(p,p)) for p in points)
    return [tuple(x/m for x in p) for p in points],list(faces.values())
def kites():
    # a d10: ten kites between two points, the ring zigzagging just enough to keep each kite flat
    c=math.cos(math.pi/5); h=1.08; z=h*(1-c)/(1+c)
    return [(0,0,h),(0,0,-h)]+[(math.cos(math.pi*i/5),math.sin(math.pi*i/5),z*(1 if i%2 else -1)) for i in range(10)]
DICE={4:solid([(1,1,1),(1,-1,-1),(-1,1,-1),(-1,-1,1)]), 6:solid(list(itertools.product((1,-1),repeat=3))),
 8:solid([(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)]), 10:solid(kites()),
 12:solid(list(itertools.product((1,-1),repeat=3))+[q for a in(1,-1) for b in(1,-1) for q in((0,a/P,b*P),(a/P,b*P,0),(b*P,0,a/P))])}
FACES={4:4,6:6,8:8,10:10,12:12}
# the tilt of the resting die away from facing the viewer: turn, then nod
TILT={4:(-.72,.10),6:(-.36,.42),8:(0,.10),10:(0,.16),12:(0,.05)}
CAM=3.2
def rest(sides):
    V,F=DICE[sides]; f=F[0]
    if sides==10: f=next(q for q in F if 0 in q)
    z=norm(tuple(sum(V[i][c] for i in f)/len(f) for c in range(3))); top=0 if sides==10 else f[0]
    if sides==6: a,b=V[f[0]],V[f[1]]; edge=sub(a,b); u=norm(sub(edge,tuple(z[c]*dot(edge,z) for c in range(3))))
    else: u=norm(sub(V[top],tuple(z[c]*dot(V[top],z) for c in range(3))))
    face=[list(cross(u,z)),list(u),list(z)]; turn,nod=TILT[sides]
    return mul(rot((1,0,0),nod),mul(rot((0,1,0),turn),face)),f
def render(sides,M):
    V,F=DICE[sides]; N=SIZE; W=[app(M,v) for v in V]; S=[(w[0]/(CAM-w[2]),-w[1]/(CAM-w[2])) for w in W]
    lo=[min(s[i] for s in S) for i in(0,1)]; hi=[max(s[i] for s in S) for i in(0,1)]
    k=(N-2.4)/max(hi[0]-lo[0],hi[1]-lo[1]); c=(N-1)/2
    S=[(c+(s[0]-(lo[0]+hi[0])/2)*k,c+(s[1]-(lo[1]+hi[1])/2)*k) for s in S]
    img=[[0]*N for _ in range(N)]; own=[[-1]*N for _ in range(N)]
    for n,f in enumerate(F):
        nrm=norm(cross(sub(W[f[1]],W[f[0]]),sub(W[f[2]],W[f[0]]))); cen=tuple(sum(W[i][c2] for i in f)/len(f) for c2 in range(3))
        if dot(nrm,sub((0,0,CAM),cen))<=0: continue
        tone=2+min(4,max(0,int((dot(nrm,LIGHT)*.62+.42)*5))); T=[S[i] for i in f]
        for y in range(N):
            for x in range(N):
                e=[(q[0]-p[0])*(y-p[1])-(q[1]-p[1])*(x-p[0]) for p,q in zip(T,T[1:]+T[:1])]
                if all(v<=1e-6 for v in e) or all(v>=-1e-6 for v in e): img[y][x]=tone; own[y][x]=n
    out=[r[:] for r in img]
    for y in range(N):
        for x in range(N):
            if own[y][x]<0:
                if any(0<=y+j<N and 0<=x+i<N and own[y+j][x+i]>=0 for i,j in((1,0),(-1,0),(0,1),(0,-1))): out[y][x]=1
            else:
                for i,j in((1,0),(0,1)):
                    if y+j<N and x+i<N and own[y+j][x+i]>=0 and own[y+j][x+i]!=own[y][x]: out[y][x]=7 if img[y][x]>3 or img[y+j][x+i]>3 else 2
    return out,S
def face(sides,number):
    M,f=rest(sides); img,S=render(sides,M)
    cx=sum(S[i][0] for i in f)/len(f); cy=sum(S[i][1] for i in f)/len(f)
    stamp(img,number,cx+.5,cy+(.5 if sides in(6,12) else 1),DIGITS,8)
    return img
def tumble(sides,i):
    t=(i+1)/(TUMBLE+1); a=(1-t)**1.35*math.pi*2.6
    return render(sides,mul(rot((.75,.55,.2),a),rest(sides)[0]))[0]
if __name__=='__main__':
    im=Image.new('RGBA',(SIZE*COLUMNS,SIZE*2*len(DICE)*len(LOOKS)))
    for p,look in enumerate(LOOKS):
        for d,sides in enumerate(DICE):
            top=(p*len(DICE)+d)*2*SIZE
            for i in range(TUMBLE): paint(tumble(sides,i),look,im,i*SIZE,top)
            for n in range(1,sides+1): paint(face(sides,n),look,im,(n-1)*SIZE,top+SIZE)
    ok={tuple(int(h[k:k+2],16) for k in(1,3,5)) for look in LOOKS for h in PAL[look][1:]}
    seen=set(im.get_flattened_data()); bad={q[:3] for q in seen if q[3]}-ok
    assert not bad and {q[3] for q in seen}<={0,255},bad
    im.save(os.path.join(HERE,'../../assets/ui/damage_dice.png')); print(im.size,'palette ok',{s:len(f) for s,(v,f) in DICE.items()})
