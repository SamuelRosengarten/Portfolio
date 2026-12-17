"""Renders a rigged FBX character into directional animation frames.

Run with Blender in the background:

    blender -b -P tools/render_sprites.py -- spec.json

The spec names the skinned model, the animation files to borrow actions
from (exported for the same rig), how many frames to sample from each and
the output folder. Frames are written as <out>/<anim>/<dir>_<frame>.png on
a transparent background, and <out>/meta.json records the cell size and
where the feet land, so the game can stand every frame on the same spot.

Directions follow the game's angles: 0 faces right and 90 faces the
camera. Only the directions in "render_dirs" are drawn; the game mirrors
the rest.

The characters and animations come from Mixamo. The source files are not
kept in this repository; only the rendered frames are.
"""

import json
import math
import os
import sys

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Euler, Vector

spec = json.load(open(sys.argv[sys.argv.index('--') + 1]))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def import_fbx(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path, use_anim=True,
                             automatic_bone_orientation=False,
                             ignore_leaf_bones=False)
    return [o for o in bpy.data.objects if o not in before]


def animation_of(armature):
    """The Mixamo clip a file carries. Some models also bring their bind
    pose as a second action, sometimes as the active one."""
    active = armature.animation_data.action if armature.animation_data else None
    if active and 'mixamo.com' in active.name:
        return active
    for act in bpy.data.actions:
        if 'mixamo.com' in act.name and act not in seen_actions:
            return act
    return active


seen_actions = set()
objs = import_fbx(spec['model'])
rig = next(o for o in objs if o.type == 'ARMATURE')
base_action = animation_of(rig)
seen_actions.update(bpy.data.actions)

# Everything hangs off one root we can turn and scale.
root = bpy.data.objects.new('root', None)
scene.collection.objects.link(root)
for o in objs:
    if o.parent is None:
        o.parent = root

hide = spec.get('hide', [])
for o in objs:
    if o.type == 'MESH' and any(h in o.name for h in hide):
        bpy.data.objects.remove(o, do_unlink=True)


def fcurves(act):
    """Every F-curve of an action, on both the old and layered layouts."""
    if hasattr(act, 'layers') and len(act.layers):
        out = []
        for layer in act.layers:
            for strip in layer.strips:
                for slot in act.slots:
                    bag = strip.channelbag(slot)
                    if bag:
                        out.extend(bag.fcurves)
        return out
    return list(act.fcurves)


# Blades held in the fists, for characters that come without weapons.
for i, w in enumerate(spec.get('blades', [])):
    unit = 1 / rig.matrix_world.to_scale()[0]
    length = w.get('length', 0.42) * unit
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=w.get('width', 0.035) * unit,
                                    radius2=0, depth=length)
    blade = bpy.context.active_object
    blade.name = f'blade{i}'
    blade.scale = (1, 0.28, 1)
    mat = bpy.data.materials.new(f'blade{i}')
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes['Principled BSDF']
    bsdf.inputs['Base Color'].default_value = (0.75, 0.78, 0.8, 1)
    bsdf.inputs['Metallic'].default_value = 1.0
    bsdf.inputs['Roughness'].default_value = 0.22
    if w.get('glow'):
        bsdf.inputs['Emission Color'].default_value = (*w['glow'], 1)
        bsdf.inputs['Emission Strength'].default_value = w.get('glow_strength', 1.5)
    blade.data.materials.append(mat)
    blade.parent = rig
    blade.parent_type = 'BONE'
    blade.parent_bone = w['bone']
    blade.matrix_parent_inverse.identity()
    blade.rotation_euler = [math.radians(v) for v in w.get('rot', (-90, 0, 0))]
    blade.location = Vector(w.get('loc', (0, 0, 0))) * unit + Vector((0, length / 2, 0))
    objs.append(blade)

# Borrow every animation's action, then drop the rig it came with.
actions = {}
for name, a in spec['anims'].items():
    if a['file'] == spec['model']:
        act = base_action
    else:
        new = import_fbx(a['file'])
        arm = next(o for o in new if o.type == 'ARMATURE')
        act = animation_of(arm)
        seen_actions.update(bpy.data.actions)
        for o in new:
            bpy.data.objects.remove(o, do_unlink=True)
    act = act.copy()
    act.name = name
    # Keep the hips over the feet: strip sideways and forward travel.
    if a.get('lock_root', True):
        for fc in fcurves(act):
            if fc.data_path.endswith('Hips"].location') and fc.array_index in (0, 2):
                first = fc.keyframe_points[0].co[1] if len(fc.keyframe_points) else 0
                for kp in fc.keyframe_points:
                    kp.co[1] = first
                    kp.handle_left[1] = first
                    kp.handle_right[1] = first
    actions[name] = act

# Materials: Mixamo exports often come out glossy and half transparent.
for mat in bpy.data.materials:
    if not mat.use_nodes:
        continue
    for n in mat.node_tree.nodes:
        if n.type != 'BSDF_PRINCIPLED':
            continue
        nt = mat.node_tree
        if not n.inputs['Alpha'].links:
            n.inputs['Alpha'].default_value = 1.0
        n.inputs['Roughness'].default_value = spec.get('roughness', 0.5)
        # Metal only where the specular map is bright: armour, not cloth.
        spec_in = n.inputs['Specular IOR Level']
        if spec_in.links:
            mul = nt.nodes.new('ShaderNodeMath')
            mul.operation = 'MULTIPLY'
            mul.inputs[1].default_value = spec.get('metal', 0.8)
            nt.links.new(spec_in.links[0].from_socket, mul.inputs[0])
            nt.links.new(mul.outputs[0], n.inputs['Metallic'])
        else:
            n.inputs['Metallic'].default_value = spec.get('metal_flat', 0.1)
    if hasattr(mat, 'surface_render_method'):
        mat.surface_render_method = 'DITHERED'

for o in objs:
    if o.name in bpy.data.objects and o.type == 'MESH':
        for slot in o.material_slots:
            if slot.material and hasattr(slot.material, 'blend_method'):
                slot.material.blend_method = 'OPAQUE'

# Some exports come in centimetres. Measure the model standing and bring it
# to a believable height, unless it already is one or the spec names one.
bpy.context.view_layer.update()
zs = [(o.matrix_world @ Vector(c)).z for o in bpy.data.objects
      if o.type == 'MESH' for c in o.bound_box]
natural = (max(zs) - min(zs)) if zs else 1.8
want = spec.get('height')
if want is None and not 1.0 < natural < 3.5:
    want = 1.85
fit = want / natural if want else 1.0
print('HEIGHT', round(natural, 3), '->', round(natural * fit, 3), flush=True)

scale = spec.get('scale', 1.0)
root.scale = (scale * fit, scale * fit, scale * fit)

# Camera: orthographic, looking down at the game's three-quarter angle.
elev = math.radians(spec.get('elevation', 50))
height = spec.get('frame_height', 2.9) * scale
look = Vector((0, 0, spec.get('look_z', 0.92) * scale))
cam_data = bpy.data.cameras.new('cam')
cam_data.type = 'ORTHO'
cam_data.ortho_scale = height
cam = bpy.data.objects.new('cam', cam_data)
scene.collection.objects.link(cam)
dist = 30
cam.location = look + Vector((0, -math.cos(elev) * dist, math.sin(elev) * dist))
cam.rotation_euler = (math.pi / 2 - elev, 0, 0)
scene.camera = cam


# Lights: a warm torch key from above, two coloured rims behind, little fill.
# These stay fixed while the character turns, as the dungeon's light does.
def light(name, kind, rot, energy, color, size=8):
    d = bpy.data.lights.new(name, kind)
    d.energy = energy
    d.color = color
    if kind == 'SUN':
        d.angle = math.radians(size)
    o = bpy.data.objects.new(name, d)
    o.rotation_euler = Euler([math.radians(v) for v in rot])
    scene.collection.objects.link(o)


L = spec.get('light', {})
light('key', 'SUN', (42, 0, -28), L.get('key', 3.2), (1.0, 0.82, 0.62))
light('fill', 'SUN', (70, 0, 40), L.get('fill', 0.45), (0.55, 0.62, 0.85))
light('rim_l', 'SUN', (-62, 0, 130), L.get('rim', 5.0), tuple(L.get('rim_l', (0.45, 0.62, 1.0))))
light('rim_r', 'SUN', (-62, 0, -130), L.get('rim', 5.0), tuple(L.get('rim_r', (1.0, 0.45, 0.25))))

# The world is what metal reflects: warm torchlight above, dark below.
world = bpy.data.worlds.new('w')
world.use_nodes = True
wn = world.node_tree
bg = wn.nodes['Background']
coord = wn.nodes.new('ShaderNodeTexCoord')
sep = wn.nodes.new('ShaderNodeSeparateXYZ')
ramp = wn.nodes.new('ShaderNodeValToRGB')
wn.links.new(coord.outputs['Generated'], sep.inputs[0])
wn.links.new(sep.outputs['Z'], ramp.inputs['Fac'])
ramp.color_ramp.elements[0].position = 0.35
ramp.color_ramp.elements[0].color = (0.04, 0.04, 0.06, 1)
ramp.color_ramp.elements[1].position = 0.9
ramp.color_ramp.elements[1].color = (1.0, 0.8, 0.6, 1)
wn.links.new(ramp.outputs['Color'], bg.inputs['Color'])
bg.inputs['Strength'].default_value = L.get('ambient', 0.8)
scene.world = world

size = spec.get('size', 256)
r = scene.render
r.engine = 'BLENDER_EEVEE'
r.resolution_x = size
r.resolution_y = size
r.resolution_percentage = 100
r.film_transparent = True
r.image_settings.file_format = 'PNG'
r.image_settings.color_mode = 'RGBA'
r.filter_size = 1.0
scene.view_settings.view_transform = 'AgX' if spec.get('agx') else 'Standard'
scene.view_settings.look = 'None'
scene.view_settings.exposure = spec.get('exposure', 0.0)
ee = scene.eevee
for attr, val in (('taa_render_samples', 48), ('use_shadows', True),
                  ('use_raytracing', True), ('fast_gi_distance', 1.0)):
    if hasattr(ee, attr):
        setattr(ee, attr, val)

# Where the feet (the root) land, in pixels from the top left.
bpy.context.view_layer.update()
fx, fy, _ = world_to_camera_view(scene, cam, Vector((0, 0, 0)))
pivot = [round(fx * size, 2), round((1 - fy) * size, 2)]

out = spec['out']
os.makedirs(out, exist_ok=True)

ad = rig.animation_data or rig.animation_data_create()
for t in list(ad.nla_tracks):
    ad.nla_tracks.remove(t)

dirs = spec.get('dirs', 8)
render_dirs = spec.get('render_dirs', list(range(dirs)))
meta = {'size': size, 'pivot': pivot, 'dirs': dirs, 'meters': height,
        'render_dirs': render_dirs, 'anims': {}}
only = spec.get('only')

for name, a in spec['anims'].items():
    if only and name not in only:
        continue
    act = actions[name]
    ad.action = act
    if hasattr(ad, 'action_slot') and len(getattr(act, 'slots', [])):
        ad.action_slot = act.slots[0]
    start, end = act.frame_range
    lo, hi = a.get('range', [0.0, 1.0])
    s0 = start + (end - start) * lo
    s1 = start + (end - start) * hi
    n = a['frames']
    loop = a.get('loop', True)
    os.makedirs(os.path.join(out, name), exist_ok=True)
    for d in render_dirs:
        ga = 2 * math.pi * d / dirs
        # The model faces -Y (toward the camera) at yaw 0.
        root.rotation_euler = (0, 0, math.pi / 2 - ga)
        for i in range(n):
            span = s1 - s0
            f = s0 + (span * i / n if loop else span * i / max(1, n - 1))
            scene.frame_set(int(math.floor(f)), subframe=f - math.floor(f))
            r.filepath = os.path.join(out, name, f'{d}_{i}.png')
            bpy.ops.render.render(write_still=True)
    meta['anims'][name] = {'frames': n, 'fps': a.get('fps', 12), 'loop': loop}
    print('DONE', name, flush=True)

json.dump(meta, open(os.path.join(out, 'meta.json'), 'w'), indent=1)
