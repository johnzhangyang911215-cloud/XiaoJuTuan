"""Original Mac pet. Blender 5.2 + Cycles, no external textures.
Use -- <empty preview directory> mochi.
"""
from math import cos, sin, exp, pi
from pathlib import Path
import sys

import bpy

args = sys.argv[sys.argv.index('--') + 1:]
if len(args) != 2 or args[1] != 'mochi':
    raise SystemExit('Expected -- <folder> mochi')
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from claude_sister import add, block, paint, render, scene, star, light_gold, paper

scene.cycles.samples = 32
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_threshold = .028
scene.cycles.seed = 76


def matte(name, mid, low, top):
    mat = paint(name, mid, low, top)
    node = mat.node_tree.nodes['Principled BSDF']
    settings = {'Roughness': .56, 'Sheen Weight': .11, 'Subsurface Weight': .24,
                'Subsurface Scale': .082, 'Coat Weight': .047, 'Coat Roughness': .37}
    for key, value in settings.items():
        node.inputs[key].default_value = value
    return mat


peel = matte('Orange mochi', 'ff8b4d', 'ec5e32', 'ffb16c')
pulp = matte('Apricot', 'ff9855', 'eb6136', 'ffc178')
toes = matte('Tangerine', 'fe8847', 'd5462b', 'ffb166')
white = matte('Whipped cream', 'fff4da', 'ffca90', 'fffdf5')
coral = matte('Mandarin', 'f86d38', 'c94235', 'ff9a49')
vanilla = matte('Custard', 'ffda78', 'ff943e', 'fff9c2')


def cushion(parent, loc, radii, power, material, form=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=180 if form else 80,
                                        ring_count=112 if form else 44, location=loc)
    obj = bpy.context.object
    obj.parent = parent
    for point in obj.data.vertices:
        x, y, z = point.co
        r = (abs(x)**power + abs(y)**power + abs(z)**power)**(-1.0/power)
        x, y, z = x*r, y*r, z*r
        if form:
            x, y, z = form(x, y, z)
        point.co = (x*radii[0], y*radii[1], z*radii[2])
    for face in obj.data.polygons:
        face.use_smooth = True
    obj.data.update()
    obj.data.materials.append(material)
    return obj


def dough(x, y, z):
    # Leave a straight stretch across the crown. Inflate the lower corners and belly.
    bulge = exp(-4.8 * (z+.41)**2)
    width = 1 + .054*bulge - .017*z
    depth = 1 + .20*bulge*(1-.55*x*x)
    return x*width, y*depth, z*(1 + .032*(1-x*x))


def clasp(body):
    clip = add('Cloud clasp', parent=body)
    clip.location = (-.878, -.913, 1.175)
    clip.rotation_euler = (-.16, -.25, -.135)
    # Three lobes and a base, joined into one soft porcelain piece.
    pieces = []
    for x, z, radius in [(-.235,-.016,.155),(-.022,.057,.209),(.207,.001,.175)]:
        pieces.append(cushion(clip, (x,0,z), (radius,.122,radius), 2.09, white))
    pieces.append(cushion(clip, (0,0,-.071), (.286,.093,.095), 3.5, white))
    bpy.ops.object.select_all(action='DESELECT')
    for part in pieces:
        part.select_set(True)
    bpy.context.view_layer.objects.active = pieces[1]
    bpy.ops.object.join()
    clip_mesh = bpy.context.object
    remesh = clip_mesh.modifiers.new('Soft edges', 'REMESH')
    remesh.mode = 'VOXEL'
    remesh.voxel_size = .005
    remesh.use_smooth_shade = True
    smoothing = clip_mesh.modifiers.new('Blend', 'SMOOTH')
    smoothing.factor = 1.2
    smoothing.iterations = 12
    for i in range(9):
        a = .17 + (i * 2*pi/9)
        ray = cushion(clip, (-.018 + .070*sin(a),-.133,.028 + .07*cos(a)), (.023,.022,.060), 2.8, coral)
        ray.rotation_euler[1] = a
    cushion(clip,(-.018,-.135,.028),(.052,.025,.052),2,coral)

body = add('Rice cake')
body.rotation_euler = (.098,0,-.049)
cushion(body, (0,0,0), (1.455, 1.045, 1.18), 4.78, peel, dough)
for s in (-1,1):
    stub = cushion(body, (s*1.484, -.01, -.005), (.353,.454,.255), 4.1, pulp)
    stub.rotation_euler[1] = -s*.053
clasp(body)
render('shell',1024,4.0)

legs = add('Stubby feet')
legs.rotation_euler = (.17,0,-.062)
for s in (-1,1):
    for k in (0,1):
        toe = cushion(legs, (s*(.484+.49*k), -.05-.28*k,.018*k),
                      (.212+.014*k, .456, .385), 3.55, toes)
        toe.rotation_euler[1] = -s*(.049+.038*k)
render('feet',736,4.)

mitten = add('Little bean')
mitten.rotation_euler = (.16,0,-.094)
cushion(mitten,(0,0,0),(.448,.38,.39),2.38,pulp,lambda x,y,z:(x, y*(1+.09*x), z*(1+.135*x)))
render('hand',320,1.04)

sleeve = add('Curved mitten')
sleeve.rotation_euler = (.038,0,0)
def bend(x, y, z):
    return x, y*(1+.12*x) - .39*x, z*(1+.19*x) + .522*(x*x-.52)
cushion(sleeve,(0,0,0),(.705,.332,.321),2.54,pulp,bend)
render('sleeve',448,1.58)

indigo = paint('Ink', '3b506b', '263653', '557095', True)
binding = paint('Spine', '617695', '405776', '95abc5', True)
book = add('Pocket notebook')
book.rotation_euler = (.115,0,-.135)
block(book,(0,.105,0),(1.22,.095,1.33),.045,indigo)
block(book,(0,0,0),(1.14,.195,1.26),.08,paper)
block(book,(0,-.119,0),(1.226,.181,1.34),.087,indigo)
block(book,(-.51,0,0),(.20,.42,1.341),.093,binding)
block(book,(.26,0,-.636),(.146,.038,.31),.014,coral)
star(book,(.06,-.228,.02),.299,vanilla)
star(book,(.306,-.226,.249),.093,light_gold)
render('journal',448,1.74)
