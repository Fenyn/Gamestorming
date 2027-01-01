from comp import *
import heads5 as Hd
# row spans kept from rest_1: y0,y1,x0,x1 (canvas pixels)
SP=dict(
 elara=[(39,52,45,66),(53,54,50,60),(55,55,50,57),(56,56,53,56),(57,57,54,55)],
 tharr=[(46,57,46,64),(58,63,53,62),(64,64,54,62),(65,65,55,61),(66,66,58,58)],
 arkus=[(38,53,46,66),(54,54,47,65),(55,56,51,64),(57,57,52,62),(58,58,53,62),(59,59,57,61)],
 flick=[(46,60,35,69),(61,61,51,69),(62,64,51,69),(65,65,51,69),(66,66,53,54),(66,66,58,67),(67,69,58,67)])
CLR=dict(elara=dict(colours=('fair','brown','blue','rust','teal')),tharr=dict(colours=('fair','grey','green','slate','wool_grey')),
 arkus=dict(colours=('fair','black','brown','dark_brown','leather')),flick=dict(colours=('fair','black','brown','rust','slate')))
NECK=dict(elara=(56,54),tharr=(62,55),arkus=(57,55),flick=(66,53))
BUILD=dict(elara={},tharr=dict(legs=5,torso=0,wide=3),arkus=dict(wide=3),flick=dict(legs=6,torso=3,wide=-2))
def hero(n):
    s=SP[n];y0=min(r[0] for r in s);y1=max(r[1] for r in s);x0=min(r[2] for r in s);x1=max(r[3] for r in s)
    hd=cut(n,x0,y0,x1,y1,s);ny,nx=NECK[n]
    return dict(head=hd,anchor=(20-(ny-y0),16-(nx-x0)),build=BUILD[n],**CLR[n])
GREEN={'arkus':{1:['A9B87A','7C9560','536741','2F3F2C']},'flick':{1:['B0BF8C','84946A','4C5A3E','28362F']}}
for k,v in GREEN.items(): CLR[k]['slots']=v
DK=['6E5B42','4D4337','39312A','26211F'];DT=['4D4337','39312A','26211F']
CLR['elara']|=dict(slots={32:DK,36:DT},leather={79:['965B49','6F3E3B','4C2D31','312227'],83:['7C9487','4F6F6B','395250'],72:['CFA65C']})
CLR['tharr']|=dict(slots={32:DK,36:DT,91:['CAD4C7','A5AB9D','757D77','525654','363737','26282A']})
CLR['arkus']|=dict(slots=GREEN['arkus']|{1:['AAB67B','7E925D','526340','30402B'],32:['977253','76543C','523B2B','332A22'],36:['5A4B3C','302A25','26211F']},leather={79:['AA7844','815230','4D4337','26211F']})
CLR['flick']|=dict(slots=GREEN['flick']|{1:['B0BF8C','849467','4B593E','29362C'],32:['849467','4B593E','29362C','202624'],36:['53636A','45565D','2F3F47']},leather={79:['B7724C','95503E','663833','3E2728']})
NECK['flick']=(63,52);NECK['arkus']=(56,55)
BUILD['arkus']=dict(wide=5);CLR['tharr']['colours']=('fair','grey','green','soot','slate');CLR['tharr']['leather']={79:['8C7050','6E5B42','4D4337','26211F']}
for k in ('arkus','flick'): CLR[k]['bare']={13:CLR[k]['slots'][1]}
