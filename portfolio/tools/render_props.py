"""Renders the dungeon's props through the same camera and lights as the
characters, one picture each on a transparent background.

    blender -b -P tools/render_props.py -- props.json

A job either imports a glTF model (keeping the named pieces, scaled and
moved to stand on the origin) or builds one of the shapes made here: a
stone pillar, an iron brazier and the spikes that gate a chamber, dressed in
scanned materials. The
output folder gets <name>.png and props.json with where each prop's base
sits in its picture and how many metres a pixel covers.

The models and materials are from Poly Haven and released under CC0.
"""

import json
import math
import os
import sys

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Euler, Vector

cfg = json.load(open(sys.argv[sys.argv.index('--') + 1]))
out = cfg['out']
os.makedirs(out, exist_ok=True)
ppm = cfg.get('ppm', 128)
elev = math.radians(cfg.get('elevation', 50))
manifest = {}


def pbr(name, folder, tex_m=1.0, tint=(1, 1, 1), metal=0.0, rough=None):
    """A material from a folder of scanned maps, projected box-wise."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes['Principled BSDF']
    coord = nt.nodes.new('ShaderNodeTexCoord')
    mapping = nt.nodes.new('ShaderNodeMapping')
    mapping.inputs['Scale'].default_value = (1 / tex_m,) * 3
    nt.links.new(coord.outputs['Object'], mapping.inputs['Vector'])

    def tex(stem, color):
        for ext in ('.jpg', '.png'):
            p = os.path.join(folder, stem + ext)
            if os.path.exists(p):
                n = nt.nodes.new('ShaderNodeTexImage')
                n.image = bpy.data.images.load(p, check_existing=True)
                n.image.colorspace_settings.name = 'sRGB' if color else 'Non-Color'
                n.projection = 'BOX'
                n.projection_blend = 0.3
                nt.links.new(mapping.outputs['Vector'], n.inputs['Vector'])
                return n
        return None

    d = tex('Diffuse', True)
    mix = nt.nodes.new('ShaderNodeMix')
    mix.data_type = 'RGBA'
    mix.blend_type = 'MULTIPLY'
    mix.inputs['Factor'].default_value = 1
    mix.inputs['B'].default_value = (*tint, 1)
    nt.links.new(d.outputs['Color'], mix.inputs['A'])
    nt.links.new(mix.outputs['Result'], bsdf.inputs['Base Color'])
    r = tex('Rough', False)
    if r is not None and rough is None:
        nt.links.new(r.outputs['Color'], bsdf.inputs['Roughness'])
    else:
        bsdf.inputs['Roughness'].default_value = rough or 0.6
    n = tex('nor_gl', False)
    if n is not None:
        nm = nt.nodes.new('ShaderNodeNormalMap')
        nm.inputs['Strength'].default_value = 1.5
        nt.links.new(n.outputs['Color'], nm.inputs['Color'])
        nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
    bsdf.inputs['Metallic'].default_value = metal
    return mat


def plain(name, color, metal=0.0, rough=0.5, emit=None, strength=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = mat.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1)
    b.inputs['Metallic'].default_value = metal
    b.inputs['Roughness'].default_value = rough
    if emit:
        b.inputs['Emission Color'].default_value = (*emit, 1)
        b.inputs['Emission Strength'].default_value = strength
    return mat


def add(obj, mat):
    obj.data.materials.append(mat)
    return obj


def pillar(job):
    stone = pbr('stone', job['tex'], tex_m=job.get('tex_m', 2.0), tint=job.get('tint', (1, 1, 1)))
    h = job.get('height', 2.6)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.14))
    base = bpy.context.active_object
    base.scale = (0.84, 0.84, 0.28)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.33))
    step = bpy.context.active_object
    step.scale = (0.7, 0.7, 0.1)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.28, depth=h - 0.62,
                                        location=(0, 0, 0.38 + (h - 0.62) / 2))
    shaft = bpy.context.active_object
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, h - 0.17))
    cap = bpy.context.active_object
    cap.scale = (0.74, 0.74, 0.12)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, h - 0.05))
    top = bpy.context.active_object
    top.scale = (0.86, 0.86, 0.1)
    for o in (base, step, shaft, cap, top):
        add(o, stone)
        mod = o.modifiers.new('bevel', 'BEVEL')
        mod.width = 0.02
        mod.segments = 2
    # Flutes down the shaft, as dark grooves.
    groove = plain('groove', (0.02, 0.02, 0.02), rough=0.9)
    for i in range(12):
        a = 2 * math.pi * i / 12
        bpy.ops.mesh.primitive_cube_add(
            size=1, location=(math.cos(a) * 0.276, math.sin(a) * 0.276, 0.38 + (h - 0.62) / 2))
        g = bpy.context.active_object
        g.scale = (0.012, 0.012, h - 0.75)
        g.rotation_euler = (0, 0, a)
        add(g, groove)


def brazier(job):
    iron = plain('iron', (0.07, 0.06, 0.055), metal=0.85, rough=0.5)
    top = job.get('top', 0.66)
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=0.16, radius2=0.34, depth=0.22,
                                    location=(0, 0, top - 0.11))
    bowl = add(bpy.context.active_object, iron)
    mod = bowl.modifiers.new('solid', 'SOLIDIFY')
    mod.thickness = 0.025
    bpy.ops.mesh.primitive_torus_add(major_radius=0.34, minor_radius=0.022, location=(0, 0, top))
    add(bpy.context.active_object, iron)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.2, minor_radius=0.018, location=(0, 0, 0.26))
    add(bpy.context.active_object, iron)
    for i in range(3):
        a = 2 * math.pi * i / 3 + math.pi / 2
        foot = Vector((math.cos(a) * 0.3, math.sin(a) * 0.3, 0))
        head = Vector((math.cos(a) * 0.14, math.sin(a) * 0.14, top - 0.2))
        mid = (foot + head) / 2
        d = head - foot
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.022, depth=d.length, location=mid)
        leg = bpy.context.active_object
        leg.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
        add(leg, iron)
    # Glowing coals heaped in the bowl.
    bed = plain('bed', (0.03, 0.025, 0.02), rough=0.95, emit=(0.9, 0.2, 0.04), strength=0.6)
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.31, depth=0.04, location=(0, 0, top - 0.06))
    add(bpy.context.active_object, bed)
    coal = plain('coal', (0.04, 0.03, 0.025), rough=0.9, emit=(0.9, 0.16, 0.02), strength=0.5)
    import random
    rnd = random.Random(4)
    for i in range(26):
        r = rnd.random() * 0.27
        a = rnd.random() * 2 * math.pi
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.03 + rnd.random() * 0.03,
                                              location=(math.cos(a) * r, math.sin(a) * r,
                                                        top - 0.06 + rnd.random() * 0.06))
        add(bpy.context.active_object, coal)


def dummy(job):
    """A straw training dummy on a wooden post."""
    wood = plain('wood', (0.09, 0.055, 0.03), rough=0.75)
    sack = plain('sack', (0.2, 0.15, 0.085), rough=0.95)
    # Coarse weave: a fine noise in the colour and the surface.
    nt = sack.node_tree
    noise = nt.nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 90
    noise.inputs['Detail'].default_value = 8
    bump = nt.nodes.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.6
    nt.links.new(noise.outputs['Fac'], bump.inputs['Height'])
    nt.links.new(bump.outputs['Normal'], nt.nodes['Principled BSDF'].inputs['Normal'])
    rope = plain('rope', (0.16, 0.12, 0.07), rough=0.9)
    paint = plain('paint', (0.5, 0.05, 0.04), rough=0.8)
    for i in range(2):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.04))
        foot = add(bpy.context.active_object, wood)
        foot.scale = (0.6, 0.09, 0.08)
        foot.rotation_euler = (0, 0, math.pi / 2 * i + 0.4)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.045, depth=1.45, location=(0, 0, 0.72))
    add(bpy.context.active_object, wood)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.035, depth=0.95, location=(0, 0, 1.12))
    arm = add(bpy.context.active_object, wood)
    arm.rotation_euler = (0, math.pi / 2, 0)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=(0, 0, 0.92))
    body = add(bpy.context.active_object, sack)
    body.scale = (0.24, 0.19, 0.36)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.15, location=(0, 0, 1.42))
    add(bpy.context.active_object, sack)
    for z in (0.7, 1.12, 1.3):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.2 if z < 1.2 else 0.1, minor_radius=0.015,
                                         location=(0, 0, z))
        add(bpy.context.active_object, rope)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.09, depth=0.02, location=(0, -0.185, 0.98))
    t = add(bpy.context.active_object, paint)
    t.rotation_euler = (math.pi / 2, 0, 0)


def spikes(job):
    """A tile of iron spikes, the gate that shuts a chamber."""
    import random
    iron = pbr('iron', job['tex'], tex_m=0.6, tint=job.get('tint', (0.34, 0.36, 0.4)), metal=0.7, rough=0.34)
    edge = plain('edge', (0.24, 0.25, 0.28), metal=0.9, rough=0.24)
    slot = plain('slot', (0.004, 0.003, 0.003), rough=1.0)
    rnd = random.Random(7)
    span = job.get('span', 0.85)
    for i in range(3):
        for j in range(3):
            x = (i - 1) * span / 3 + rnd.uniform(-0.025, 0.025)
            y = (j - 1) * span / 3 + rnd.uniform(-0.025, 0.025)
            h = rnd.uniform(0.74, 0.92)
            lean = (math.radians(rnd.uniform(-4, 4)), math.radians(rnd.uniform(-4, 4)), 0)
            bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.036, depth=h, location=(x, y, h / 2))
            shaft = add(bpy.context.active_object, iron)
            bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.062, radius2=0.0, depth=0.24,
                                            location=(x, y, h + 0.11))
            tip = add(bpy.context.active_object, edge)
            # The hole it rises from, and two barbs below the point.
            bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.085, depth=0.006, location=(x, y, 0.003))
            add(bpy.context.active_object, slot)
            for k, turn in enumerate((0.6, 0.6 + math.pi)):
                bx, by = math.cos(turn) * 0.05, math.sin(turn) * 0.05
                bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.022, radius2=0.0, depth=0.13,
                                                location=(x + bx, y + by, h * (0.62 + 0.12 * k)))
                barb = add(bpy.context.active_object, edge)
                barb.rotation_euler = (math.sin(turn) * -2.3, math.cos(turn) * 2.3, 0)
            for o in (shaft, tip):
                o.rotation_euler = lean


def arch(job):
    """A ring of dressed stone blocks, turned to face the camera, that frames a
    portal. The opening is left clear for the swirl the game draws inside."""
    stone = pbr('stone', job['tex'], tex_m=job.get('tex_m', 1.2), tint=job.get('tint', (0.8, 0.78, 0.82)))
    dark = plain('gap', (0.01, 0.01, 0.012), rough=1.0)
    holder = bpy.data.objects.new('arch', None)
    bpy.context.scene.collection.objects.link(holder)
    inner = job.get('inner', 0.68)
    th = job.get('thick', 0.24)
    dep = job.get('depth', 0.3)
    n = job.get('blocks', 14)
    parts = []
    for i in range(n):
        a = 2 * math.pi * (i + 0.5) / n
        r = inner + th / 2
        arc = 2 * math.pi * (inner + th / 2) / n
        key = (i == n // 4)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a) * r, 0, math.sin(a) * r))
        b = bpy.context.active_object
        j = (i * 37 % 7) / 7.0 - 0.5
        b.scale = (th * (1.18 if key else 1.0) * (1 + 0.12 * j), dep * (1.15 if key else 1.0) * (1 + 0.2 * j), arc * 0.93)
        b.rotation_euler = (0, -a, 0)
        add(b, stone)
        mod = b.modifiers.new('bevel', 'BEVEL')
        mod.width = 0.018
        mod.segments = 2
        parts.append(b)
    # A shadowed lip just inside the ring, so the opening reads as depth.
    bpy.ops.mesh.primitive_torus_add(major_radius=inner - 0.01, minor_radius=0.014,
                                     major_segments=48, minor_segments=8)
    lip = bpy.context.active_object
    lip.rotation_euler = (math.pi / 2, 0, 0)
    add(lip, dark)
    parts.append(lip)
    for o in parts:
        o.parent = holder
    holder.rotation_euler = (-math.radians(job.get('lean', 30)), 0, 0)
    holder.location = (0, 0, 0.0)


def gltf(job):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=job['model'])
    new = [o for o in bpy.data.objects if o not in before]
    keep = job.get('keep')
    for o in new:
        if o.type == 'MESH' and keep and not any(o.name.endswith(k) for k in keep):
            bpy.data.objects.remove(o, do_unlink=True)
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    for name, deg in job.get('open', {}).items():
        # Swing a lid about its back edge.
        lid = next(o for o in meshes if o.name.endswith(name))
        hinge = Vector(job['hinge'])
        bpy.context.scene.cursor.location = hinge
        bpy.ops.object.select_all(action='DESELECT')
        lid.select_set(True)
        bpy.context.view_layer.objects.active = lid
        bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
        lid.rotation_mode = 'XYZ'
        lid.rotation_euler.x += math.radians(deg)
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    cx = (min(p.x for p in pts) + max(p.x for p in pts)) / 2
    cy = (min(p.y for p in pts) + max(p.y for p in pts)) / 2
    z0 = min(p.z for p in pts) + job.get('sink', 0.0)
    root = bpy.data.objects.new('root', None)
    bpy.context.scene.collection.objects.link(root)
    for o in meshes:
        if o.parent is None:
            o.parent = root
    for o in meshes:
        o.location -= Vector((cx, cy, z0)) if o.parent is root else Vector()
    s = job.get('scale', 1.0)
    root.scale = (s, s, s)
    root.rotation_euler = (0, 0, math.radians(job.get('yaw', 0)))


for job in cfg['jobs']:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    kind = job.get('build')
    if kind == 'pillar':
        pillar(job)
    elif kind == 'brazier':
        brazier(job)
    elif kind == 'dummy':
        dummy(job)
    elif kind == 'spikes':
        spikes(job)
    elif kind == 'arch':
        arch(job)
    else:
        gltf(job)
    bpy.context.view_layer.update()

    # Frame the model: its projected box, from the game's camera.
    pts = [o.matrix_world @ Vector(c) for o in bpy.data.objects if o.type == 'MESH'
           for c in o.bound_box]
    span = max(max(p.x for p in pts) - min(p.x for p in pts),
               max(p.y for p in pts) - min(p.y for p in pts),
               max(p.z for p in pts)) * 1.25 + 0.2
    cam_data = bpy.data.cameras.new('cam')
    cam_data.type = 'ORTHO'
    cam_data.ortho_scale = span
    cam = bpy.data.objects.new('cam', cam_data)
    look = Vector((0, 0, max(p.z for p in pts) * 0.42))
    cam.location = look + Vector((0, -math.cos(elev) * 30, math.sin(elev) * 30))
    cam.rotation_euler = (math.pi / 2 - elev, 0, 0)
    scene.collection.objects.link(cam)
    scene.camera = cam

    def light(name, rot, energy, color):
        d = bpy.data.lights.new(name, 'SUN')
        d.energy = energy
        d.color = color
        d.angle = math.radians(8)
        o = bpy.data.objects.new(name, d)
        o.rotation_euler = Euler([math.radians(v) for v in rot])
        scene.collection.objects.link(o)

    light('key', (42, 0, -28), job.get('key', 7), (1.0, 0.82, 0.62))
    light('fill', (70, 0, 40), 1.2, (0.55, 0.62, 0.85))
    light('rim_l', (-62, 0, 130), 6, (0.45, 0.62, 1.0))
    light('rim_r', (-62, 0, -130), 6, (1.0, 0.45, 0.25))
    world = bpy.data.worlds.new('w')
    world.use_nodes = True
    world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.3, 0.28, 0.27, 1)
    world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.6
    scene.world = world

    px = max(64, round(span * ppm))
    r = scene.render
    r.engine = 'BLENDER_EEVEE'
    r.resolution_x = px
    r.resolution_y = px
    r.film_transparent = True
    r.image_settings.file_format = 'PNG'
    r.image_settings.color_mode = 'RGBA'
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.exposure = job.get('exposure', 0.0)
    if hasattr(scene.eevee, 'taa_render_samples'):
        scene.eevee.taa_render_samples = 48
    r.filepath = os.path.join(out, job['name'] + '.png')
    bpy.ops.render.render(write_still=True)
    fx, fy, _ = world_to_camera_view(scene, cam, Vector((0, 0, 0)))
    manifest[job['name']] = {
        'pivot': [round(fx * px, 2), round((1 - fy) * px, 2)],
        'meters_per_px': span / px,
    }
    print('PROP', job['name'], px, flush=True)

json.dump(manifest, open(os.path.join(out, 'props.json'), 'w'), indent=1)
