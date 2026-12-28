"""Writes the reusable parts of a living old room (assets/fx/living/*.tres, scenes/fx/living/*.tscn).
python tools/vfx/living_room/build.py    then art.gd once for the moth and webs. Tune here, not in the written files."""
import pathlib
R=pathlib.Path(__file__).resolve().parents[3]; M=R/'assets/fx/living'; S=R/'scenes/fx/living'
SH='res://assets/shaders/living/'; FX='res://assets/fx/living/'
def v(x):
    if isinstance(x,bool): return str(x).lower()
    if isinstance(x,tuple): return 'Vector%d(%s)'%(len(x),', '.join('%g'%k for k in x))
    if isinstance(x,Col): return 'Color(%g, %g, %g, 1)'%tuple(x)
    if isinstance(x,V4s): return 'PackedVector4Array(%s)'%', '.join('%g'%k for r in x for k in r)
    if isinstance(x,V3s): return 'PackedVector3Array(%s)'%', '.join('%g'%k for r in x for k in r)
    return '%g'%x if isinstance(x,(int,float)) else x
class Col(list): pass
class V4s(list): pass
class V3s(list): pass
def mat(name,shader,tex=None,**p):
    o='[gd_resource type="ShaderMaterial" format=3]\n\n[ext_resource type="Shader" path="%s%s.gdshader" id="shader"]\n'%(SH,shader)
    for k,t in (tex or {}).items(): o+='[ext_resource type="Texture2D" path="%s" id="%s"]\n'%(t,k)
    o+='\n[resource]\nshader = ExtResource("shader")\n'
    for k in (tex or {}): o+='shader_parameter/%s = ExtResource("%s")\n'%(k,k)
    for k,x in p.items(): o+='shader_parameter/%s = %s\n'%(k,v(x))
    (M/(name+'.tres')).write_text(o,'utf8',newline='\n')

# ---- the lights of the chapel that dust can catch: place and reach, colour
LAMPS=[((1.02,1.35,.82,.95),(1.0,.72,.44)),((1.4,1.13,.86,.7),(.9,.64,.39)),((2.6,1.08,.86,.95),(.95,.67,.41)),((.15,1.8,2.9,1.3),(0.1,0.13,0.19)),
       ((3.33,.62,.3,1.0),(.9,.64,.39)),((2.0,1.55,.8,.6),(0.3,0.4,0.55)),((.62,1.65,.3,1.0),(0.13,0.2,0.32)),((3.3,1.7,.35,1.3),(0.15,0.21,0.32))]
BEAM=dict(beam_from=(.77,3.24,2.78),beam_to=(2,.35,1.5),beam_wide=(.31,.6),beam_colour=Col([.36,.37,.41]))
LIT=dict(BEAM,lamp_at=V4s([a for a,_ in LAMPS]),lamp_colour=V3s([c for _,c in LAMPS]))
WICKS=V4s([(1.02,.82,1.31,.112),(1.4,.86,1.10,.098),(2.6,.86,1.05,.098),(2.012,.95,1.027,.084),(3.07,.32,.58,.07),(3.33,.26,.55,.07),(3.52,.25,.60,.07),(0,0,0,0)])

import json
T=json.loads((pathlib.Path(__file__).parent/'tune.json').read_text())
mat('dust_beam','dust_drift',**LIT,left=Col(T['dust_room']['own']),box=(.8,.6,1.75),**{k:(tuple(x) if isinstance(x,list) else x) for k,x in T['dust_beam'].items()})
room=dict(T['dust_room']); own=Col(room.pop('own'))
mat('dust_room','dust_drift',**LIT,box=(1.95,1.5,2.3),own=own,**{k:(tuple(x) if isinstance(x,list) else x) for k,x in room.items()})
near=dict(T['dust_near']); own=Col(near.pop('own'))
mat('dust_near','dust_drift',**LIT,box=(.8,.55,.35),own=own,**{k:(tuple(x) if isinstance(x,list) else x) for k,x in near.items()})
for n in 'abc': mat('dust_fall_'+n,'dust_fall',**LIT,**{k:(tuple(x) if isinstance(x,list) else x) for k,x in T['fall_'+n].items()})
for n in 'abc': mat('dust_plume_'+n,'dust_plume',colour=Col(T['plume_'+n]),sheet=(.7,1.5))
mat('glow_motes','glow_motes',**T['glow_motes'])
mat('mote','mote'); mat('mote_near','mote',near_lens=True)
mat('lamp_shaft','lamp_shaft',colour=Col(T['shaft']))
# The same shaft and haze for a room whose camera turns.
mat('lamp_shaft_turning','lamp_shaft',colour=Col((.25,.26,.31)),turns=True)
mat('haze_turning','floor_haze',thick=T['haze'],warm_at=(2,.8,.9,1.8),turns=True,inside=(.02,.02,3.98,6.98))
mat('flame','flame',tex=dict(atlas='res://assets/models/scenery/ward/atlas_chapel.res'),wick=WICKS)
mat('smoke','smoke_wisp',wick=WICKS,**{k:(tuple(x) if isinstance(x,list) else x) for k,x in T['smoke'].items()})
mat('haze','floor_haze',thick=T['haze'],warm_at=(2,.8,.9,1.8))
A=dict(atlas='res://assets/models/scenery/ward/atlas_chapel.res')
mat('cloth','stirred_solid',tex=A,loose_part=(448,384,512,448),hangs=(.86,.45),stir=(0,T['cloth']),folds=5)
mat('ivy','stirred_solid',tex=A,hangs=(3.1,.3),stir=(T['ivy']*.6,T['ivy']),folds=7)
for n in ('corner','small'): mat('cobweb_'+n,'cobweb',tex=dict(art=FX+'cobweb_%s.res'%n),opacity=T['web'],stir=.05)
mat('cobweb_strand','cobweb',tex=dict(art=FX+'cobweb_strand.res'),opacity=T['web'],stir=.07,strand=True)

def scene(name,say,ext,sub,nodes):
    o='[gd_scene format=3]\n\n; %s Written by tools/vfx/living_room/build.py.\n\n'%say
    o+=''.join('[ext_resource type="%s" path="%s" id="%s"]\n'%e for e in ext)+'\n'+sub+'\n'+nodes
    (S/(name+'.tscn')).write_text(o,'utf8',newline='\n')
for n in 'abc':
    scene('dust_plume_'+n,'The powder in a fall of dust. The node stands at the gap in the boards.',[('Material',FX+'dust_plume_%s.tres'%n,'plume')],
     '[sub_resource type="QuadMesh" id="sheet"]\nsize = Vector2(0.7, 1.5)\ncenter_offset = Vector3(0, -0.75, 0)\n',
     '[node name="DustPlume%s" type="MeshInstance3D"]\nmaterial_override = ExtResource("plume")\ncast_shadow = 0\nmesh = SubResource("sheet")\n'%n.upper())
def particles(name,say,look,mote,amount,box,node):
    scene(name,say,[('Material',FX+look+'.tres','way'),('Material',FX+mote+'.tres','mote')],
     '[sub_resource type="QuadMesh" id="speck"]\nmaterial = ExtResource("mote")\n',
     '[node name="%s" type="GPUParticles3D"]\ncast_shadow = 0\namount = %d\nlifetime = 3600.0\nexplosiveness = 1.0\nfixed_fps = 0\ninterpolate = false\nvisibility_aabb = AABB(%s)\nprocess_material = ExtResource("way")\ndraw_pass_1 = SubResource("speck")\n'%(node,amount,box))
B='-4, -4, -4, 8, 8, 8'; N=T['counts']
particles('dust_in_beam','Fine dust that shows only inside a beam of light.','dust_beam','mote',N['beam'],B,'DustInBeam')
particles('dust_in_room','Sparse dust all through a room, lit by the candles and windows near it.','dust_room','mote',N['room'],B,'DustInRoom')
particles('dust_near','A few large, faint motes close to the camera.','dust_near','mote_near',N['near'],B,'DustNear')
for n in 'abc': particles('dust_fall_'+n,'A few motes that come loose from the boards when LampWalker steps there.','dust_fall_'+n,'mote',N['fall'],B,'DustFall'+n.upper())
particles('glow_motes','A few motes of light that rise from a glow.','glow_motes','mote',10,'-1, -1, -1, 2, 2, 2','GlowMotes')
W,H=T['smoke']['sheet']
scene('smoke_wisp','The thread of smoke over a candle. The look puts it at the tip of a flame; the instance parameter flame is the number of its flame.',[('Material',FX+'smoke.tres','smoke')],
 '[sub_resource type="QuadMesh" id="sheet"]\nsize = Vector2(%g, %g)\ncenter_offset = Vector3(0, %g, 0)\n'%(W,H,H/2),
 '[node name="SmokeWisp" type="MeshInstance3D"]\nmaterial_override = ExtResource("smoke")\ncast_shadow = 0\nmesh = SubResource("sheet")\n')
