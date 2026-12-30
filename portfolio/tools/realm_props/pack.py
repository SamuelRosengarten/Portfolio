"""Crops the pictures from render.mjs into assets/dungeon/props.

    python tools/realm_props/pack.py <render dir>

Each prop becomes `<name>.webp`, and `<name>_glow.webp` when parts of it give
off light, on the same crop: the game adds that one on top, undimmed.
"""

import json
import os
import sys

import numpy as np
from PIL import Image

src = sys.argv[1]
dst = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'dungeon', 'props')
SCALE = 4  # rendered at 512 pixels a metre, kept at 128
manifest_path = os.path.join(dst, 'props.json')
manifest = json.load(open(manifest_path))

for name, pivot in json.load(open(os.path.join(src, 'meta.json'))).items():
    base = Image.open(os.path.join(src, name + '.base.png')).convert('RGBA')
    glow = Image.open(os.path.join(src, name + '.glow.png')).convert('RGB')
    size = (base.width // SCALE, base.height // SCALE)
    a = np.asarray(base, float) / 255
    a[..., :3] *= a[..., 3:]
    small = np.dstack([np.asarray(Image.fromarray(a[..., i].astype(np.float32)).resize(size, Image.LANCZOS)) for i in range(4)])
    alpha = np.clip(small[..., 3:], 0, 1)
    rgb = np.clip(small[..., :3] / np.maximum(alpha, 1e-3), 0, 1)
    base = Image.fromarray((np.dstack([rgb, alpha]) * 255).astype(np.uint8), 'RGBA')
    box = base.getchannel('A').point(lambda v: 255 if v > 6 else 0).getbbox()
    box = (max(0, box[0] - 2), max(0, box[1] - 2), min(size[0], box[2] + 2), min(size[1], box[3] + 2))
    base.crop(box).save(os.path.join(dst, name + '.webp'), quality=88, method=6)
    entry = {'pivot': [round(pivot[0] / SCALE - box[0], 2), round(pivot[1] / SCALE - box[1], 2)],
             'meters_per_px': 1 / 128}
    g = np.asarray(glow.resize(size, Image.LANCZOS).crop(box), float) / 255
    if g.max() > 0.1:
        k = g.max(axis=2)
        rgba = np.dstack([g / np.maximum(k[..., None], 1e-3), k])
        Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), 'RGBA').save(
            os.path.join(dst, name + '_glow.webp'), quality=85, method=6)
        entry['glow'] = True
    manifest[name] = entry
json.dump(manifest, open(manifest_path, 'w'), indent=1)
