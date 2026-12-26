"""Draws the roll panel's d20 (assets/ui/roll_die.png) from code: an icosahedron turned in 3D, one palette index per
pixel, checked against the hex list. Each palette takes three rows of ten 40 px cells: the tumble, faces 1 to 10 and
faces 11 to 20. An eleventh column holds the blank face and under it the digits 0 to 9 and a minus, five to a line, for
a total. RollDie reads the palettes in this order. python tools/art/draw_roll_die.py"""
import math, os
from PIL import Image
HERE=os.path.dirname(os.path.abspath(__file__))
# index 0 transparent, 1 outline, 2-6 facet ramp dark to light, 7 facet edge, 8 numeral, 9 glint
PAL={
 'hero':      ['#00000000','#1a1418','#6b5648','#97805f','#c2a97f','#e0cda3','#f4e9cc','#b29a74','#2b1c1e','#fffbea'],
 'monster':  ['#00000000','#160d14','#43182a','#64202e','#8a2f34','#b04a3f','#cf6f55','#7a2a33','#f6e4c4','#ffd9b0'],
 'gold': ['#00000000','#2a1608','#7a4a14','#ad701c','#dba032','#f6cc58','#fff0a6','#c4872a','#4a1f08','#ffffff'],
 'grey': ['#00000000','#15171c','#3a3e47','#535862','#6f757f','#8b919a','#a6abb2','#666c76','#20232a','#c4c8cd'],
 'flash':['#00000000','#c5c0b2','#d9d2bf','#e4dcc7','#efe7d1','#f7efda','#fdf7e4','#ebe2cc','#cac1af','#fffbea'],
 'cracked':['#00000000','#120a0c','#2f1418','#4a1c1f','#6b2826','#87392f','#a4503d','#4a1c1f','#f1c9a0','#d98a62'],
}
D57=[" ### |#   #|#   #|#   #|#   #|#   #| ### ","  #  | ##  |  #  |  #  |  #  |  #  | ### "," ### |#   #|    #|  ## | #   |#    |#####"," ### |#   #|    #|  ## |    #|#   #| ### ","   # |  ## | # # |#  # |#####|   # |   # ","#####|#    |#### |    #|    #|#   #| ### "," ### |#    |#### |#   #|#   #|#   #| ### ","#####|    #|   # |  #  |  #  |  #  |  #  "," ### |#   #|#   #| ### |#   #|#   #| ### "," ### |#   #|#   #| ####|    #|    #| ### "]
P=(1+5**.5)/2
V=[(0,a,b*P) for a in(1,-1) for b in(1,-1)]+[(a,b*P,0) for a in(1,-1) for b in(1,-1)]+[(b*P,0,a) for a in(1,-1) for b in(1,-1)]
L=math.sqrt(1+P*P); V=[tuple(c/L for c in v) for v in V]
def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(a): l=math.sqrt(dot(a,a)); return tuple(x/l for x in a)
E=min(math.dist(V[0],v) for v in V[1:])
F=[]
for i in range(12):
    for j in range(i+1,12):
        for k in range(j+1,12):
            if all(abs(math.dist(V[a],V[b])-E)<1e-6 for a,b in((i,j),(j,k),(i,k))):
                n=cross(sub(V[j],V[i]),sub(V[k],V[i])); F.append((i,j,k) if dot(n,V[i])>0 else (i,k,j))
def mul(A,B): return [[sum(A[i][k]*B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
def app(M,v): return tuple(dot(r,v) for r in M)
def rot(axis,a):
    x,y,z=norm(axis); c,s=math.cos(a),math.sin(a); t=1-c
    return [[t*x*x+c,t*x*y-s*z,t*x*z+s*y],[t*x*y+s*z,t*y*y+c,t*y*z-s*x],[t*x*z-s*y,t*y*z+s*x,t*z*z+c]]
# rest pose: face 0 toward the viewer, one corner up
f=F[0]; z=norm(tuple(sum(V[i][c] for i in f)/3 for c in range(3))); up=norm(sub(V[f[0]],tuple(z[c]*dot(V[f[0]],z) for c in range(3))))
REST=[list(cross(up,z)),list(up),list(z)]
LIGHT=norm((-.45,.8,.62)); CAM=2.35
def line(p,q):
    n=int(max(abs(p[0]-q[0]),abs(p[1]-q[1])))+1
    return [(round(p[0]+(q[0]-p[0])*i/n),round(p[1]+(q[1]-p[1])*i/n)) for i in range(n+1)]
def render(M,size):
    N=size; R=(N/2-1.6)*math.sqrt(CAM*CAM-1)/1; c=(N-1)/2
    W=[app(M,v) for v in V]
    S=[(c+w[0]*R/(CAM-w[2]),c-w[1]*R/(CAM-w[2])) for w in W]
    # keep the drawn width constant while it turns
    m=max(max(abs(x-c),abs(y-c)) for x,y in S); k=(N/2-1.2)/m; k=min(k,1.12); S=[(c+(x-c)*k,c+(y-c)*k) for x,y in S]
    img=[[0]*N for _ in range(N)]; own=[[-1]*N for _ in range(N)]
    for n,(a,b,d) in enumerate(F):
        nrm=norm(cross(sub(W[b],W[a]),sub(W[d],W[a]))); cen=tuple(sum(W[q][i] for q in(a,b,d))/3 for i in range(3))
        if dot(nrm,sub((0,0,CAM),cen))<=0: continue
        l=dot(nrm,LIGHT); tone=2+min(4,max(0,int((l*.62+.42)*5)))
        T=[S[a],S[b],S[d]]
        for y in range(N):
            for x in range(N):
                e=[(T[(i+1)%3][0]-T[i][0])*(y-T[i][1])-(T[(i+1)%3][1]-T[i][1])*(x-T[i][0]) for i in range(3)]
                if all(q<=0 for q in e) or all(q>=0 for q in e): img[y][x]=tone; own[y][x]=n
    out=[r[:] for r in img]
    for y in range(N):
        for x in range(N):
            if own[y][x]<0:
                if any(0<=y+j<N and 0<=x+i<N and own[y+j][x+i]>=0 for i,j in((1,0),(-1,0),(0,1),(0,-1))): out[y][x]=1
            else:
                for i,j in((1,0),(0,1)):
                    if y+j<N and x+i<N and own[y+j][x+i]>=0 and own[y+j][x+i]!=own[y][x]: out[y][x]=7 if img[y][x]>3 or img[y+j][x+i]>3 else 2
    return out,S,own
def stamp(img,num,cx,cy,font,ix,bold=0):
    g=[font[int(d)].split('|') for d in str(num)]; w=sum(len(r[0])+bold for r in g)+len(g)-1; h=len(g[0]); x0=round(cx-w/2+.01); y0=round(cy-h/2)
    for r in g:
        for j,row in enumerate(r):
            for i,ch in enumerate(row):
                if ch=='#':
                    for b in range(bold+1): img[y0+j][x0+i+b]=ix
        x0+=len(r[0])+1+bold
def face(num,size,pal):
    img,S,own=render(REST,size); a,b,d=F[0]
    cx=sum(S[q][0] for q in(a,b,d))/3; cy=sum(S[q][1] for q in(a,b,d))/3
    if num: stamp(img,num,cx+.5,cy+.8,D57,8,1)
    if num in(6,9):
        for i in range(5): img[round(cy+.8)+5][round(cx-2)+i]=8
    if pal=='cracked':
        q=[(.46,.02),(.55,.17),(.47,.30)],[(.36,.98),(.44,.84),(.35,.74),(.42,.66)],[(.97,.62),(.84,.66),(.76,.60)]
        for z in q:
            for a,b in zip(z,z[1:]):
                for x,y in line((a[0]*size,a[1]*size),(b[0]*size,b[1]*size)):
                    if 0<=x<size and 0<=y<size and img[y][x]: img[y][x]=1
    return img
TUMBLE=10
def tumble(i,size):
    # two turns that arrive at the rest pose, slowing down; frame TUMBLE would be the rest pose
    t=(i+1)/(TUMBLE+1); a=(1-t)**1.35*math.pi*3.2
    img,S,own=render(mul(rot((.75,.55,.2),a),REST),size)
    return img
def paint(img,pal,im,ox,oy):
    for y,r in enumerate(img):
        for x,v in enumerate(r):
            if v:
                h=PAL[pal][v]; im.putpixel((ox+x,oy+y),tuple(int(h[k:k+2],16) for k in(1,3,5))+(255,))
if __name__=='__main__':
    size=40; im=Image.new('RGBA',(size*11,size*3*len(PAL)))
    for p,pal in enumerate(PAL):
        top=p*size*3
        for i in range(TUMBLE): paint(tumble(i,size),pal,im,i*size,top)
        paint(face(None,size,pal),pal,im,size*10,top)
        for d in range(11):
            g=[[0]*8 for _ in range(8)]; stamp(g,0,3,3.5,[D57[d] if d<10 else '     |     |     |#####|     |     |     '],8,1); paint(g,pal,im,size*10+d%5*8,top+size+d//5*8)
        for n in range(1,21): paint(face(n,size,pal),pal,im,((n-1)%10)*size,top+size*(1+(n-1)//10))
    ok={tuple(int(h[k:k+2],16) for k in(1,3,5)) for pal in PAL.values() for h in pal[1:]}
    seen=set(im.get_flattened_data()); bad={p[:3] for p in seen if p[3]}-ok
    assert not bad and {p[3] for p in seen}<={0,255},bad
    im.save(os.path.join(HERE,'../../assets/ui/roll_die.png')); print(im.size,'palette ok')
