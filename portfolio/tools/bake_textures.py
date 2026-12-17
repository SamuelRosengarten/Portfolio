"""Bakes scanned PBR materials into lit, seamless tiles for the dungeon.

Run with Blender in the background:

    blender -b -P tools/bake_textures.py -- jobs.json

Each job lays one material (colour, normal, roughness and height maps) on
a plane, lights it from above at a raking angle so the relief reads, and
renders it straight down. The plane always spans whole repeats of the
material, so the picture tiles without a seam left to right (and top to
bottom for floors). Wall faces are rendered as a strip lit from the top
edge, the way torchlight falls on a wall seen from above.

The materials come from Poly Haven and are released under CC0.
"""

import json
import math
import os
import sys

import bpy
from mathutils import Euler

jobs = json.load(open(sys.argv[sys.argv.index('--') + 1]))['jobs']


def find(folder, stem):
    for ext in ('.jpg', '.png'):
        p = os.path.join(folder, stem + ext)
        if os.path.exists(p):
            return p
    return None


def image(path, color):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = 'sRGB' if color else 'Non-Color'
    return img


for job in jobs:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    tex_m = job['tex_m']
    rx, ry = job['repeats']
    w = rx * tex_m
    h = ry * tex_m if job['kind'] != 'wall' else job.get('strip_m', 1.0)
    ppm = job.get('ppm', 256)

    bpy.ops.mesh.primitive_plane_add(size=1)
    plane = bpy.context.active_object
    plane.scale = (w, h, 1)
    bpy.ops.object.transform_apply(scale=True)

    mat = bpy.data.materials.new('m')
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes['Principled BSDF']
    coord = nt.nodes.new('ShaderNodeTexCoord')
    mapping = nt.nodes.new('ShaderNodeMapping')
    mapping.inputs['Scale'].default_value = (1 / tex_m, 1 / tex_m, 1)
    # Start the material on the plane's corner so whole repeats fit.
    mapping.inputs['Location'].default_value = (0.5 * w / tex_m, 0.5 * h / tex_m, 0)
    nt.links.new(coord.outputs['Object'], mapping.inputs['Vector'])

    def tex(stem, color):
        p = find(job['tex'], stem)
        if p is None:
            return None
        n = nt.nodes.new('ShaderNodeTexImage')
        n.image = image(p, color)
        n.extension = 'REPEAT'
        n.interpolation = 'Cubic'
        nt.links.new(mapping.outputs['Vector'], n.inputs['Vector'])
        return n

    diff = tex('Diffuse', True)
    rough = tex('Rough', False)
    nor = tex('nor_gl', False)
    disp = tex('Displacement', False)
    ao = tex('AO', False)

    # Colour: tinted, desaturated a touch, and darkened in the cracks.
    hsv = nt.nodes.new('ShaderNodeHueSaturation')
    hsv.inputs['Saturation'].default_value = job.get('saturation', 0.85)
    hsv.inputs['Value'].default_value = job.get('value', 1.0)
    nt.links.new(diff.outputs['Color'], hsv.inputs['Color'])
    col = hsv.outputs['Color']
    tint = nt.nodes.new('ShaderNodeMix')
    tint.data_type = 'RGBA'
    tint.blend_type = 'MULTIPLY'
    tint.inputs['Factor'].default_value = 1.0
    tint.inputs['B'].default_value = (*job.get('tint', (1, 1, 1)), 1)
    nt.links.new(col, tint.inputs['A'])
    col = tint.outputs['Result']
    if ao is not None:
        mul = nt.nodes.new('ShaderNodeMix')
        mul.data_type = 'RGBA'
        mul.blend_type = 'MULTIPLY'
        mul.inputs['Factor'].default_value = job.get('ao', 0.8)
        nt.links.new(col, mul.inputs['A'])
        nt.links.new(ao.outputs['Color'], mul.inputs['B'])
        col = mul.outputs['Result']
    nt.links.new(col, bsdf.inputs['Base Color'])
    if rough is not None:
        nt.links.new(rough.outputs['Color'], bsdf.inputs['Roughness'])
    normal_out = None
    if nor is not None:
        nm = nt.nodes.new('ShaderNodeNormalMap')
        nm.inputs['Strength'].default_value = job.get('normal', 1.4)
        nt.links.new(nor.outputs['Color'], nm.inputs['Color'])
        normal_out = nm.outputs['Normal']
    if disp is not None:
        bump = nt.nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value = job.get('bump', 0.6)
        bump.inputs['Distance'].default_value = job.get('bump_m', 0.03)
        nt.links.new(disp.outputs['Color'], bump.inputs['Height'])
        if normal_out is not None:
            nt.links.new(normal_out, bump.inputs['Normal'])
        normal_out = bump.outputs['Normal']
    if normal_out is not None:
        nt.links.new(normal_out, bsdf.inputs['Normal'])
    plane.data.materials.append(mat)

    cam_data = bpy.data.cameras.new('cam')
    cam_data.type = 'ORTHO'
    cam_data.ortho_scale = max(w, h)
    cam = bpy.data.objects.new('cam', cam_data)
    cam.location = (0, 0, 5)
    scene.collection.objects.link(cam)
    scene.camera = cam

    # A raking key from the top of the picture (and a little to the left on
    # floors), a dim cool fill, and a low ambient.
    def sun(rot, energy, color):
        d = bpy.data.lights.new('sun', 'SUN')
        d.energy = energy
        d.color = color
        d.angle = math.radians(6)
        o = bpy.data.objects.new('sun', d)
        o.rotation_euler = Euler([math.radians(v) for v in rot])
        scene.collection.objects.link(o)

    if job['kind'] == 'wall':
        sun((-55, 0, 0), job.get('key', 3.4), (1.0, 0.9, 0.78))
    else:
        sun((-40, 0, 35), job.get('key', 3.0), (1.0, 0.9, 0.78))
        sun((30, 0, 200), job.get('fill', 0.5), (0.6, 0.7, 1.0))

    world = bpy.data.worlds.new('w')
    world.use_nodes = True
    world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.5, 0.5, 0.55, 1)
    world.node_tree.nodes['Background'].inputs['Strength'].default_value = job.get('ambient', 0.35)
    scene.world = world

    r = scene.render
    r.engine = 'BLENDER_EEVEE'
    r.resolution_x = round(w * ppm)
    r.resolution_y = round(h * ppm)
    r.resolution_percentage = 100
    r.film_transparent = False
    r.image_settings.file_format = 'PNG'
    r.image_settings.color_mode = 'RGB'
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.exposure = job.get('exposure', 0.0)
    if hasattr(scene.eevee, 'taa_render_samples'):
        scene.eevee.taa_render_samples = 16
    r.filepath = job['out']
    bpy.ops.render.render(write_still=True)
    print('BAKED', job['out'], r.resolution_x, r.resolution_y, flush=True)
