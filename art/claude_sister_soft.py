"""Blender 5.2 / Cycles. Run with -- <candidate_folder> gel|plush.
The style name selects the soft rig. The shared studio module only draws
classic parts when its own part names appear on the command line.
"""
import bisect
from itertools import accumulate
from math import sqrt
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index('--') + 1:]
if len(args) != 2 or args[1] not in ('gel', 'plush'):
    raise SystemExit('Expected -- <candidate_folder> gel|plush')
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from claude_sister import add, block, gold, light_gold, paint, paper, red, render, scene, star

plush = args[1] == 'plush'
wanted = {'shell', 'feet', 'hand', 'journal'}
scene.cycles.samples=28 if plush else 34
scene.cycles.seed=34
scene.cycles.use_adaptive_sampling=True
scene.cycles.adaptive_threshold=0.045
scene.cycles.use_denoising=True
random.seed(32)
def material(title,base,lo=None,hi=None,satin=False):
    m=paint(title,base,lo,hi)
    tree=m.node_tree
    b=tree.nodes['Principled BSDF']
    b.inputs['Roughness'].default_value=.70 if plush else .435
    b.inputs['Sheen Weight'].default_value=.26 if plush else .072
    b.inputs['Subsurface Weight'].default_value=.022 if plush else .115
    b.inputs['Subsurface Scale'].default_value=.026 if plush else .067
    b.inputs['Coat Weight'].default_value=.025 if plush else (.12 if satin else .075)
    b.inputs['Coat Roughness'].default_value=.32
    if plush or satin:
        n=tree.nodes.new('ShaderNodeTexNoise')
        n.inputs['Scale'].default_value=132 if plush else 175
        bump=tree.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value=.43 if plush else .095
        bump.inputs['Distance'].default_value=.012 if plush else .004
        tree.links.new(n.outputs['Fac'],bump.inputs['Height'])
        tree.links.new(bump.outputs[0],b.inputs['Normal'])
    return m

apricot=material('apricot','ff9a65' if plush else 'fa8450','db5a3c' if plush else 'db5231','ffb681' if plush else 'ffab70',True)
orange=material('peach silk','ff9d67' if plush else 'ff9050','e96945','ffb980')
foot=material('toes','fa8e55','cc4936','f28243')
ivory=material('vanilla','fff5d4','ffb465','fffcef',True)
coral=material('crochet','e7444b','ae2437','ff8371',True)
butter=material('edge','ffd364','ef7c34','ffefad')
# Smooth toy shell, with more volume at the lower cheeks than the forehead.
def puff(parent,loc,radii,n,mat,cheek=0,shape=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=128,ring_count=76,location=loc)
    obj=bpy.context.object
    obj.parent=parent
    for v in obj.data.vertices:
        x,y,z=v.co
        k=(abs(x)**n+abs(y)**n+abs(z)**n)**(-1/n)
        x,y,z=x*k,y*k,z*k
        if shape: x,y,z=shape(x,y,z)
        v.co=(x*radii[0]*(1-cheek*z),y*radii[1],z*radii[2])
    for face in obj.data.polygons:face.use_smooth=True
    obj.data.update()
    obj.data.materials.append(mat)
    return obj

# A silk bow with a pinch in the centre. No hard pixel corners in the fabric.
def ribbon_clasp(body,position):
    clip=add('ribbon',parent=body)
    clip.location=position
    clip.rotation_euler=(-.10,-.248,.02)
    silk=coral if plush else ivory
    for s in [-1,1]:
        def pinch(x,y,z):
            return (x,y*(1+.20*s*x-.12*(1-z*z)),z*(1+.415*s*x))
        lobe=puff(clip,(s*.222,0,.0),(.238,.14,.195),3.2,silk,shape=pinch)
        lobe.rotation_euler[2]=s*.14
        seam=puff(clip,(s*.196,-.122,.004),(.092,.015,.033),2.2,red if plush else paper)
        seam.rotation_euler[2]=s*.07
    puff(clip,(0,-.115,0),(.143,.111,.142),3.25,silk if plush else coral)
    star(clip,(0,-.231,0),.104,light_gold)

def edge_fuzz(obj,total,length,colors):
    if not plush: return
    random.seed(678)
    me=obj.data
    me.calc_loop_triangles()
    tri=list(me.loop_triangles)
    weights=list(accumulate(t.area for t in tri))
    strands=bpy.data.curves.new('silk','CURVE')
    strands.dimensions='3D';strands.resolution_u=1;strands.bevel_depth=length*.062;strands.bevel_resolution=0
    add('short plush',None,obj,strands)
    for m in colors:strands.materials.append(m)
    # A deterministic scattering of tapered strands over the visible surface.
    for _ in range(total):
        t=tri[bisect.bisect_left(weights,random.random()*weights[-1])]
        if t.normal.y>.56:continue
        a,b,d=[me.vertices[v] for v in t.vertices]
        r=sqrt(random.random());s=random.random()
        def mix(u,v,w):return u*(1-r)+v*r*(1-s)+w*r*s
        co=mix(a.co,b.co,d.co)
        normal=mix(a.normal,b.normal,d.normal).normalized()
        direct=Vector((random.uniform(-1,1),random.uniform(-1,1),random.uniform(-1,1)))
        tangent=direct-normal*direct.dot(normal)
        scale=length*random.uniform(.55,1.3)
        poly=strands.splines.new('POLY')
        poly.points.add(2)
        roots=[co-normal*.001,co+(normal*.64+tangent*.24)*scale,co+(normal+tangent*.83)*scale]
        for p,v,rr in zip(poly.points,roots,(1,.77,.09)):
            p.co=(*v,1);p.radius=rr
        poly.material_index=random.choices(range(len(colors)),weights=(.63,.26,.11))[0]

if 'shell' in wanted:
    body=add('soft body')
    body.rotation_euler=(.098,0,-.075)
    shell=puff(body,(0,0,0),(1.545,.92,1.16 if plush else 1.15),3.75 if plush else 5.3,apricot,.045 if plush else .026)
    for s in (-1,1):
        tab=puff(body,(s*1.577,-.006,-.277),(.221,.443,.248),3.45 if plush else 4.6,orange)
        tab.rotation_euler[1]=-s*.035
        if not plush:
            # A single inset on each side recalls a little robot's ear hinge.
            puff(body,(s*1.757,-.018,-.274),(.054,.224,.135),4.4,apricot)
        edge_fuzz(tab,4500,.025,[orange,apricot,butter])
    ribbon_clasp(body,(-.93,-.765,1.066 if plush else 1.107))
    edge_fuzz(shell,132000,.035,[apricot,orange,butter])
    render('shell',1024,4.0)
if 'feet' in wanted:
    legs=add('feet')
    legs.rotation_euler=(.15,0,-.075)
    for s in [-1,1]:
        for k in [0,1]:
            f=puff(legs,(s*(.548+.486*k),-.10-.13*k,.025*k),(.21+.01*k,.367,.395),3.28 if plush else 4.3,foot)
            f.rotation_euler[1]=-s*(.038+.036*k)
            edge_fuzz(f,3200,.018,[foot,apricot,orange])
    render('feet',736,4.0)
if 'hand' in wanted:
    hand=add('mitten')
    hand.rotation_euler=(.15,0,-.12)
    paw=puff(hand,(0,0,0),(.444,.34,.382),2.59 if plush else 3.3,orange,.015)
    edge_fuzz(paw,5700,.018,[orange,apricot,butter])
    render('hand',288,1.04)
if 'journal' in wanted:
    cover=paint('Indigo moleskine','3c4b72','272f55','546596',True)
    binding=paint('Binding','6370a0','3a426d','8694bf',True)
    book=add('pocket book')
    book.rotation_euler=(.15,0,-.12)
    block(book,(0,.106,0),(1.19,.10,1.28),.049,cover)
    block(book,(0,0,0),(1.13,.196,1.22),.063,paper)
    block(book,(0,-.128,0),(1.21,.19,1.32),.094,cover)
    block(book,(-.515,-.013,0),(.191,.428,1.324),.093,binding)
    block(book,(.259,0,-.635),(.146,.038,.345),.014,coral)
    star(book,(.072,-.24,.038),.308,gold)
    star(book,(.299,-.239,.24),.098,light_gold)
    render('journal',448,1.74)
