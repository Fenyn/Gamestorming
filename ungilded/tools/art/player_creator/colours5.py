"""Colours of the player's own hero, light to dark. Most hair and cloth colours are the townsfolk generator's."""
import sys
from places import ROOT
sys.path.insert(0, str(ROOT / 'tools/art/townsfolk'))
import colours as T
SKIN = dict(fair='F3BF99 EAB68C C78B64 AA6B50', tanned='D9AB84 C78F6C 96694F 6B4632', dark='AA7844 815230 69443A 4A3226')
HAIRC = {k: v.upper() for k, v in T.HAIR.items()} | dict(fair='CFA65C 967749 76543C 523B2B', auburn='B7724C 95503E 663833 3E2728', black='60493A 413230 2F2F30 26211F')
CLOTH = {k: ' '.join(v.upper().split()[:4]) for k, v in T.CLOTH.items()}
CLOTH |= dict(moss='849467 4B593E 29362C 202624', mustard='CFA65C 967749 76543C 60493A', teal='7C9487 4F6F6B 395250 26343A')
EYES = dict(blue='344761', green='334C1A', brown='3A2A20', grey='53636A')
FIXED = dict(l='DACEAB BBB291 8E8B77 67675B', d='977253 76543C 523B2B 332A22', g='E5C47C CFA65C 967749', b='977253 76543C 523B2B 332A22', p='5C564B 45413A 302D29', v='DAD9CA 9D9E9A 727575 454747', x='F7F3DF 9FB4BE', o='26211F',
    n='CFC7B6 967E63 7D6751 60493A', w='EEE5D2 C3D0CE 9CADAF 61777F', r='E2E5A9 A9BF58 779539 425A26', u='AA649C 924C88', c='E6802C D06820 B4521A', y='C78B64')      # farm tools, water, leaves, turnip, carrot, potato
AT = dict(l=21, d=25, g=29, b=32, p=36, v=39, x=43, o=45, n=46, w=50, r=54, u=58, c=60, y=63)


def table(skin, hair, eyes, main, second):
    h = [0] * 64
    def put(i, s):
        for k, c in enumerate(s.split()): h[i + k] = c
    put(1, SKIN[skin]); put(5, HAIRC[hair]); h[9] = HAIRC[hair].split()[3 if hair not in ('white', 'grey') else 2]; h[10] = 'DAD9CA' if skin != 'dark' else 'BBB291'; h[11] = EYES[eyes]; put(13, CLOTH[main]); put(17, CLOTH[second])
    for k, s in FIXED.items(): put(AT[k], s)
    return h
