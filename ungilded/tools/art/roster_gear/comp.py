"""Draft: roster heads on the body, armor and weapons of the player's own hero. figure() joins one picture, grid() resizes the body for a build."""
import json,sys,numpy as np
from pathlib import Path
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'tools/art/player_creator'))
from PIL import Image
from functools import lru_cache
import plug5
from colours5 import table
G=str(ROOT/'assets/sprites/heroes')+'/';OWN=G+'own/'
A=json.load(open(OWN+'arms.json'));WP=json.load(open(OWN+'weapons.json'));ARM=json.load(open(OWN+'armors.json'));FIXED=json.load(open(OWN+'art.json'))['fixed']
W,H=128,104;OY=98;ORDER={f:i for i,f in enumerate(A['order'])}
TWO=lambda m:A['stances'][m]
@lru_cache(None)
def sheet(n): return np.array(Image.open(OWN+n+'.png'))
def cell(n,i):
    s=sheet(n);c=s.shape[1]//W;return s[i//c*H:i//c*H+H,i%c*W:i%c*W+W]
def grid(legs=0,torso=0,wide=0,cx=54,lz=(-19,-3),tz=(-35,-25)):
    """source row of each canvas row, source column of each canvas column"""
    rows=list(range(H))
    def cut(z,k):
        nonlocal rows
        a,b=OY+z[0],OY+z[1]
        seg=[r for r in rows if a<=r<b];n=len(seg)-k
        new=[seg[int((i+.5)*len(seg)/n)] for i in range(n)]
        i0=rows.index(seg[0]);rows=rows[:i0]+new+rows[i0+len(seg):]
    if legs: cut(lz,legs)
    if torso: cut(tz,torso)
    d=H-len(rows); rows=([-1]*d+rows) if d>=0 else rows[-d:]
    cols=list(range(W))
    if wide>0:
        for i in range(wide): cols.insert(cols.index(cx)+(4 if i%2 else -4),cx+(4 if i%2 else -4))
        o=wide//2; cols=cols[o:o+W]
    elif wide<0:
        for i in range(-wide): cols.remove(cx+(4 if i%2 else -4))
        o=(-wide)//2; cols=[-1]*o+cols+[-1]*(-wide-o)
    return np.array(rows),np.array(cols)
def warp(a,g):
    r,c=g;b=a[np.maximum(r,0)][:,np.maximum(c,0)].copy();b[r<0]=0;b[:,c<0]=0;return b
def moved(y,x,g):
    r,c=g;return int(np.abs(r-y).argmin()),int(np.abs(c-x).argmin())
def shift(a,dy,dx):
    b=np.zeros_like(a);h,w=a.shape[:2]
    ys,xs=np.nonzero(a if a.ndim==2 else a[...,3]);Y,X=ys+dy,xs+dx;k=(Y>=0)&(Y<h)&(X>=0)&(X<w);b[Y[k],X[k]]=a[ys[k],xs[k]];return b
def hold(weapon,off=''):
    row=WP['weapons'][weapon] if weapon else WP['bare'];m=row[2] if off and len(row)>2 else row[0];one=TWO(m)=='one'
    return m,row[1],(off if off=='shield' else WP['off'].get(off,'')) if one else ''
def main_hand(layer):
    return layer
def figure(hero,clothes,weapon,off='',frame='rest_1',mat=None,build=None):
    """hero: dict(head RGBA, chin anchor, colours 5 words, extra slot colours, build)"""
    m,d,o=hold(weapon,off);side='' if TWO(m)!='one' else '_shield' if o=='shield' else '_open'
    p=A['pictures'].get(m+side,{}).get(frame) or A['pictures'][TWO(m)+side].get(frame) or A['pictures'][TWO(m)+side]['rest_1']
    g=grid(**(build if build is not None else hero.get('build',{})));ci=ORDER[frame]
    # hands: centre of skin slots nearest the weapon decides its shift
    body=[cell('arms_'+clothes,i) for i in p[:4]]
    def go(layer,near):
        """weapon keeps its shape and follows the hand"""
        if not layer.any(): return layer
        by,bx=np.nonzero(np.isin(near,(1,2,3,4)));ly,lx=np.nonzero(layer)
        if len(by)==0: y,x=ly.mean(),lx.mean()
        else:
            D=(by[:,None]-ly)**2+(bx[:,None]-lx)**2;q=D.min(1)<=2;y,x=(by[q].mean(),bx[q].mean()) if q.any() else (ly.mean(),lx.mean())
        Y,X=moved(round(y),round(x),g);b=shift(layer,Y-round(y),X-round(x));b[OY:]=0;return b
    allb=np.zeros((H,W),np.uint8)
    for b in body: allb=np.where(b>0,b,allb)
    mainl=go(cell(f'hold_{m}_{d}',ci),body[3] if body[3].any() else allb);offl=go(cell(f'off_{m}_{o}',ci),allb) if o else None
    L=[(warp(body[0],g))]
    if o: L.append(offl)
    L.append(warp(body[1],g))
    if p[7]: L.append(mainl)
    k=len(L);L.append(warp(body[2],g))
    if not p[7]: L.append(mainl)
    L.append(warp(body[3],g))
    t=table(*hero['colours']);lut=np.zeros((256,4),np.uint8)
    for i,c in enumerate(t):
        if c: lut[i]=(*bytes.fromhex(c[:6]),255)
    for src in (FIXED,{} if mat else hero.get('leather') or {},ARM['materials'].get(mat) or {},hero.get('slots') or {},(hero.get('bare') or {}) if clothes in ('leather','hide','scale') else {}):
        for at,r in src.items():
            for j,c in enumerate(r if isinstance(r,list) else r.split()): lut[int(at)+j]=(*bytes.fromhex(c),255)
    # the head
    gx,gy=cell('arms_at',p[5]),cell('arms_at',p[6]);gx=warp(np.where(gx==255,0,gx+1).astype(np.uint8),g);gy=warp(np.where(gy==255,0,gy+1).astype(np.uint8),g)
    hit=np.argwhere((gy>18)&(gy<26)&(gx>10)&(gx<24));y,x=hit[len(hit)//2];hy,hx=y-(int(gy[y,x])-1),x-(int(gx[y,x])-1)   # canvas place of head cell 0,0
    under=np.zeros((H,W),np.uint8)
    for a in L[:k]: under=np.where(a>0,a,under)
    over=np.zeros((H,W),np.uint8)
    for a in L[k:]: over=np.where(a>0,a,over)
    out=lut[under]
    if hero.get('head') is not None:
        hd=hero['head'];ay,ax=hero['anchor'];hh=np.zeros((H,W,4),np.uint8)
        oy,ox=hy+ay,hx+ax
        for yy,xx in np.argwhere(hd[...,3]>0):
            if 0<=yy+oy<H and 0<=xx+ox<W: hh[yy+oy,xx+ox]=hd[yy,xx]
        out=np.where(hh[...,3:]>0,hh,out)
    out=np.where(over[...,None]>0,lut[over],out)
    return Image.fromarray(out.astype(np.uint8),'RGBA')
def cut(h,x0,y0,x1,y1,rules=()):
    """Head pixels of a hero's own fight sprite. rules: (y from, y to, x from, x to) that stay, others in those rows go."""
    im=np.array(Image.open(f'{G}{h}/rest_1.png').convert('RGBA'));m=np.zeros(im.shape[:2],bool)
    for a,b,c,d in rules: m[a:b+1,c:d+1]=True
    im[~m]=0;return im[y0:y1+1,x0:x1+1]
