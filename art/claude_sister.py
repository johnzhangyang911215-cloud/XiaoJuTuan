"""Separate, original parts for the Mac sister. Blender 5.2 / Cycles, no external files.
Blender -b -t 4 --factory-startup -P art/claude_sister.py -- /path/to/empty/folder [shell hand feet journal]
"""
from math import pi, sin, cos
import bmesh
from pathlib import Path
import sys
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index('--') + 1:]
dest = Path(args[0])
dest.mkdir(parents=True, exist_ok=True)
wanted = set(args[1:] or ['shell', 'hand', 'feet', 'journal'])
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 32
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 2
scene.cycles.glossy_bounces = 2
scene.cycles.sample_clamp_indirect = 2
scene.render.film_transparent = True
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.view_settings.view_transform = 'Khronos PBR Neutral'
scene.view_settings.exposure = -.1
scene.world = bpy.data.worlds.new('Peach studio')
scene.world.use_nodes = True
bg = scene.world.node_tree.nodes['Background']
bg.inputs['Color'].default_value = (.56, .47, .54, 1)
bg.inputs['Strength'].default_value = .35
bpy.ops.object.camera_add(location=(0, -12, 0))
cam = bpy.context.object
cam.rotation_euler = (pi/2, 0, 0)
cam.data.type = 'ORTHO'
scene.camera = cam


def light(name, position, power, size, color):
    data = bpy.data.lights.new(name, 'AREA')
    data.energy, data.size, data.shape, data.color = power, size, 'DISK', color
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = position
    obj.rotation_euler = (-Vector(position)).to_track_quat('-Z', 'Y').to_euler()


light('Window', (-3.7, -4.6, 5.2), 540, 4.6, (1, .93, .85))
light('Fill', (3.1, -3.2, 2.4), 225, 4, (1, .95, .98))
light('Rim', (2.4, 2, 3.8), 825, 3, (1, .83, .62))
light('Edge', (-4.1, 1.2, .6), 440, 3, (1, .87, .95))
light('Bounce', (.1, .9, -4), 180, 3, (.89, .76, 1))
light('Lift', (0, -4, -.8), 75, 4, (1, .94, .95))


def rgb(h):
    def channel(x):
        v = x/255
        return v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4
    return tuple(channel(int(h[i:i+2], 16)) for i in (0, 2, 4)) + (1,)


def paint(name, h, lo=None, hi=None, felt=False, metal=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    tree = m.node_tree
    shader = tree.nodes['Principled BSDF']
    shader.inputs['Base Color'].default_value = rgb(h)
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Roughness'].default_value = .3 if metal else .54
    shader.inputs['Specular IOR Level'].default_value = .3
    if lo:
        coords = tree.nodes.new('ShaderNodeTexCoord')
        xyz = tree.nodes.new('ShaderNodeSeparateXYZ')
        color = tree.nodes.new('ShaderNodeValToRGB')
        tree.links.new(coords.outputs['Generated'], xyz.inputs[0])
        tree.links.new(xyz.outputs['Z'], color.inputs[0])
        gradient = color.color_ramp
        gradient.interpolation = 'EASE'
        gradient.elements[0].color = rgb(lo)
        gradient.elements[1].color = rgb(hi)
        gradient.elements.new(.54).color = rgb(h)
        tree.links.new(color.outputs[0], shader.inputs['Base Color'])
    if felt:
        shader.inputs['Sheen Weight'].default_value = .12
        noise = tree.nodes.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 115
        bump = tree.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value = .22
        bump.inputs['Distance'].default_value = .007
        tree.links.new(noise.outputs['Fac'], bump.inputs['Height'])
        tree.links.new(bump.outputs[0], shader.inputs['Normal'])
    return m


case = paint('Burnt orange shell', 'f26f36', 'c44323', 'ff9b55')
tangerine = paint('Tangerine trim', 'fb8542', 'd75020', 'ffae61')
red = paint('Cherry enamel', 'cc2141', '901331', 'ff5163')
rose = paint('Pink enamel', 'ff6571')
joint = paint('Bakelite', '863422')
dark = paint('Rubber', '43273a')
brass = paint('Satin metal', 'ffad50', metal=.29)
gold = paint('Brass', 'ffbc4b', metal=.42)
light_gold = paint('Enamel', 'fff0a1', metal=.12)
navy = paint('Midnight leather', '293457', '181d35', '414e75', True)
spine = paint('Binding', '596593')
paper = paint('Pages', 'ffebbc')
ribbon = paint('Silk ribbon', 'ef4b32')


def add(name, mat=None, parent=None, mesh=None):
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    obj.parent = parent
    if mat:
        obj.data.materials.append(mat)
    return obj


def oval(parent, location, radii, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=72, ring_count=44, location=location)
    obj = bpy.context.object
    obj.parent, obj.scale = parent, radii
    obj.data.materials.append(mat)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def block(parent, position, size, radius, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=position)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.parent = parent
    obj.data.materials.append(mat)
    bevel = obj.modifiers.new('Round corners', 'BEVEL')
    bevel.width, bevel.segments, bevel.harden_normals = radius, 8, True
    obj.modifiers.new('Weighted normals', 'WEIGHTED_NORMAL')
    return obj


def tube(parent, points, r, mat):
    curve = bpy.data.curves.new('Trim', 'CURVE')
    curve.dimensions = '3D'
    curve.bevel_depth, curve.bevel_resolution = r, 5
    line = curve.splines.new('POLY')
    line.points.add(len(points)-1)
    for point, pos in zip(line.points, points):
        point.co = (*pos, 1)
    add('Trim', mat, parent, curve)
    for end in (points[0], points[-1]):
        oval(parent, end, (r,)*3, mat)


def tile(parent, position, profile, depth, radius, mat):
    """Extrude a pixel outline in X/Z. A small edge bevel catches the studio lights."""
    n = len(profile)
    verts = [(x, y, z) for y in (-depth/2, depth/2) for x, z in profile]
    faces = [tuple(range(n)), tuple(range(n, 2*n))]
    for i in range(n):
        j = (i+1) % n
        faces.append((i, j, j+n, i+n))
    mesh = bpy.data.meshes.new('Tile')
    mesh.from_pydata(verts, [], faces)
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(work, faces=work.faces)
    work.to_mesh(mesh)
    work.free()
    mesh.update()
    obj = add('Pixel', mat, parent, mesh)
    obj.location = position
    bevel = obj.modifiers.new('Chamfer', 'BEVEL')
    bevel.width, bevel.segments, bevel.harden_normals = radius, 6, True
    obj.modifiers.new('Weighted normals', 'WEIGHTED_NORMAL')
    return obj


def star(parent, center, size, mat):
    # Rounded four-point enamel pin with convex facets.
    x, y, z = center
    verts = [(x, y-.20*size, z), (x, y+.07*size, z)]
    faces = []
    for i in range(8):
        t = i*pi/4
        r = size*(1 if i % 2 == 0 else .37)
        verts.append((x+.81*r*cos(t), y, z+r*sin(t)))
        j = (i+1) % 8
        faces.extend([(0, i+2, j+2), (1, j+2, i+2)])
    mesh = bpy.data.meshes.new('Star')
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = add('Star', mat, parent, mesh)
    bevel = obj.modifiers.new('Polished edges', 'BEVEL')
    bevel.width, bevel.segments = size*.023, 3


def render(name, size, scale, elevation=0):
    scene.render.resolution_x = scene.render.resolution_y = size
    cam.location.z = elevation
    cam.data.ortho_scale = scale
    scene.render.filepath = str(dest / (name+'.png'))
    bpy.ops.render.render(write_still=True)
    for obj in scene.objects:
        if obj.type not in ('LIGHT', 'CAMERA'):
            obj.hide_render = True


if 'shell' in wanted:
    body = add('Reading robot')
    body.rotation_euler = (.135, 0, -.115)
    block(body, (0, .17, 0), (2.80, 1.02, 2.07), .095, case)
    block(body, (0, -.338, .003), (2.795, .048, 2.05), .023, joint)
    block(body, (0, -.475, .005), (2.83, .293, 2.085), .072, case)
    block(body, (0, -.007, -1.016), (2.35, .97, .18), .041, joint)
    for s in (-1, 1):
        # Short stepped hinge blocks, leaving the front clear for the hand rig.
        block(body, (1.458*s, -.005, -.36), (.245, .72, .485), .043, joint)
        block(body, (1.608*s, -.03, -.36), (.247, .78, .46), .05, tangerine)
        block(body, (1.71*s, -.025, -.355), (.134, .57, .302), .033, case)
        for z in (.59, .48, .37):
            block(body, (1.399*s, .177, z), (.021, .54, .047), .009, joint)
        for z in (.883, -.875):
            oval(body, (s*1.247, -.618, z), (.046, .017, .046), joint)
            oval(body, (s*1.247, -.627, z), (.031, .012, .031), brass)
    # Asymmetric stepped bow with a star clasp, keyed to the journal cover.
    bow = add('Bow clasp', parent=body)
    bow.location = (-.845, -.56, 1.225)
    block(bow, (0, .064, -.167), (.224, .24, .32), .036, red)
    bow.rotation_euler = (-.065, -.225, .054)
    profile = [(.05, .165), (.253, .165), (.253, .26), (.49, .26),
               (.49, .178), (.57, .178), (.57, -.178), (.49, -.178),
               (.49, -.26), (.253, -.26), (.253, -.165), (.05, -.165)]
    for side in (-1, 1):
        tile(bow, (0, -.06, 0), [(x*side, z) for x, z in profile], .245, .036, red)
        block(bow, (.265*side, -.183, 0), (.238, .045, .069), .021, rose)
    block(bow, (0, -.182, 0), (.324, .25, .34), .054, red)
    star(bow, (0, -.322, .002), .157, light_gold)
    render('shell', 960, 4.0)

if 'feet' in wanted:
    legs = add('Short feet')
    legs.rotation_euler = (.135, 0, -.115)
    for x in [-1.026, -.565, .565, 1.026]:
        block(legs, (x, -.07, .194), (.266, .47, .456), .031, joint)
        block(legs, (x, -.16, -.057), (.338, .55, .457), .045, case)
        block(legs, (x, -.275, -.163), (.355, .56, .245), .041, tangerine)
        block(legs, (x, -.228, -.309), (.334, .587, .067), .022, dark)
    render('feet', 672, 4.0)

if 'hand' in wanted:
    hand = add('Block mitten')
    hand.rotation_euler = (.16, 0, -.208)
    block(hand, (0, .079, 0), (.72, .42, .619), .083, case)
    block(hand, (-.041, -.113, 0), (.645, .25, .538), .076, tangerine)
    block(hand, (.17, -.186, .156), (.278, .24, .273), .061, tangerine)
    block(hand, (-.198, -.234, .005), (.279, .025, .035), .012, case)
    render('hand', 224, 1.02)

if 'journal' in wanted:
    book = add('Journal')
    book.rotation_euler = (.15, 0, -.16)
    block(book, (0, .106, 0), (1.21, .10, 1.42), .049, navy)
    block(book, (0, 0, 0), (1.15, .20, 1.34), .064, paper)
    block(book, (0, -.107, 0), (1.21, .115, 1.42), .056, navy)
    block(book, (-.547, -.002, 0), (.156, .349, 1.418), .068, spine)
    for z in [-.51, .51]:
        block(book, (-.552, -.007, z), (.169, .36, .055), .024, gold)
    block(book, (.427, -.162, 0), (.059, .025, 1.407), .011, ribbon)
    block(book, (.245, 0, -.673), (.142, .04, .298), .015, ribbon)
    star(book, (-.039, -.177, .095), .277, gold)
    star(book, (.159, -.179, .288), .083, light_gold)
    tube(book, [(-.184, -.169, -.321), (.11, -.169, -.321)], .015, gold)
    render('journal', 448, 1.78)
