"""Renders the relic each realm drops when it is cleared: one close-up
item icon per project, on a transparent background.

    blender -b -P tools/render_relics.py -- relics.json

Each job imports a Poly Haven glTF, keeps the named pieces, turns them to
a three-quarter view and frames them with a perspective camera. Flames and
glass glow so the relic reads as alive. The output folder gets <name>.png.

The models are from Poly Haven and released under CC0.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Vector

cfg = json.load(open(sys.argv[sys.argv.index('--') + 1]))
out = cfg['out']
os.makedirs(out, exist_ok=True)
size = cfg.get('size', 512)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    try:
        scene.eevee.use_raytracing = True
        scene.eevee.taa_render_samples = 96
    except AttributeError:
        pass
    world = bpy.data.worlds.new('w')
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = (0.05, 0.045, 0.06, 1)
    bg.inputs['Strength'].default_value = 0.6
    return scene


def light(name, kind, energy, color, loc, target, size_=0.5):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = color
    if kind == 'AREA':
        data.size = size_
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    d = Vector(target) - Vector(loc)
    obj.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()


def glow(materials, words, color, strength, alpha=None):
    for m in materials:
        if not m or not any(w in m.name.lower() for w in words):
            continue
        m.use_nodes = True
        # Blended layers sort badly behind one another (the flame drew a
        # black card behind the glass); dithered transparency does not.
        m.surface_render_method = 'DITHERED'
        b = m.node_tree.nodes.get('Principled BSDF')
        if b is None:
            continue
        b.inputs['Emission Color'].default_value = (*color, 1)
        b.inputs['Emission Strength'].default_value = strength
        if alpha is not None:
            # Glass: let the flame inside show through a warm haze.
            for link in list(b.inputs['Alpha'].links):
                m.node_tree.links.remove(link)
            b.inputs['Alpha'].default_value = alpha
            b.inputs['Roughness'].default_value = 0.1


for job in cfg['jobs']:
    scene = reset()
    bpy.ops.import_scene.gltf(filepath=job['gltf'])
    keep = job.get('keep')
    meshes = []
    for o in list(bpy.data.objects):
        if o.type != 'MESH':
            continue
        if keep and o.name not in keep:
            bpy.data.objects.remove(o, do_unlink=True)
        else:
            meshes.append(o)

    pivot = bpy.data.objects.new('pivot', None)
    scene.collection.objects.link(pivot)
    for o in meshes:
        o.parent = pivot
        o.matrix_parent_inverse = pivot.matrix_world.inverted()
    pivot.rotation_euler = (0, 0, math.radians(job.get('yaw', 0)))
    bpy.context.view_layer.update()

    pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    centre = (lo + hi) / 2
    radius = (hi - lo).length / 2

    mats = {m for o in meshes for m in o.data.materials}
    glow(mats, ('flame',), (1.0, 0.62, 0.25), job.get('flame', 40))
    glow(mats, ('glass',), (1.0, 0.55, 0.2), job.get('glass', 0),
         alpha=job.get('glass_alpha'))

    elev = math.radians(job.get('elevation', 28))
    cam_data = bpy.data.cameras.new('cam')
    cam_data.lens = 85
    cam = bpy.data.objects.new('cam', cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    fov = 2 * math.atan(18 / cam_data.lens)
    dist = radius * job.get('fill', 1.08) / math.sin(fov / 2)
    cam.location = centre + Vector((0, -math.cos(elev), math.sin(elev))) * dist
    d = centre - cam.location
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()

    r = radius * 6
    warm = tuple(job.get('key_color', (1.0, 0.86, 0.7)))
    light('key', 'AREA', 60 * radius ** 2 * 40, warm,
          centre + Vector((-0.6, -0.8, 0.9)) * r, centre, r * 0.6)
    light('fill', 'AREA', 12 * radius ** 2 * 40, (0.55, 0.65, 1.0),
          centre + Vector((0.9, -0.5, 0.2)) * r, centre, r * 0.8)
    rim = tuple(job.get('rim', (1.0, 0.55, 0.25)))
    light('rim', 'AREA', 90 * radius ** 2 * 40, rim,
          centre + Vector((0.5, 1.0, 0.7)) * r, centre, r * 0.4)
    light('rim2', 'AREA', 50 * radius ** 2 * 40, (0.45, 0.6, 1.0),
          centre + Vector((-0.9, 0.8, 0.3)) * r, centre, r * 0.4)
    for o in meshes:
        if any(m and 'flame' in m.name.lower() for m in o.data.materials):
            p = bpy.data.lights.new('flamelight', 'POINT')
            p.energy = job.get('flame_light', 3)
            p.color = (1.0, 0.6, 0.3)
            p.shadow_soft_size = 0.01
            lo_ = bpy.data.objects.new('flamelight', p)
            scene.collection.objects.link(lo_)
            lo_.location = centre + Vector((0, 0, (hi.z - lo.z) * 0.2))

    scene.render.filepath = os.path.join(out, job['name'] + '.png')
    bpy.ops.render.render(write_still=True)
    print('rendered', job['name'], flush=True)
