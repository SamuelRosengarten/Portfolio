"""Packs the frames from render_sprites.py into one WebP atlas per animation.

    python tools/pack_sprites.py <render dir> <asset dir> [scale]

Every frame of a clip is cropped to the box that holds the character in
all of that clip's frames, so the feet stay on the same spot. Each
atlas has one row per rendered direction and one column per frame. The
asset dir gets the atlases and a sheet.json the game reads. Needs Pillow,
and cwebp on the path.
"""

import json
import os
import subprocess
import sys

from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
scale = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
quality = os.environ.get('WEBP_Q', '72')
alpha_quality = os.environ.get('WEBP_ALPHA_Q', '50')
meta = json.load(open(os.path.join(src, 'meta.json')))
size = meta['size']
dirs = meta['render_dirs']

px, py = meta['pivot']
os.makedirs(dst, exist_ok=True)
sheet = {
    # How many metres of the scene one atlas pixel covers.
    'meters_per_px': meta['meters'] / (size * scale),
    'dirs': meta['dirs'],
    'rows': dirs,
    'anims': {},
}
total = 0
clipped = []
for name, a in meta['anims'].items():
    n = a['frames']
    frames = {}
    # The box that holds every frame of this clip, kept symmetric around
    # the feet so a mirrored frame lines up with an unmirrored one.
    x0, y0, x1, y1 = size, size, 0, 0
    for d in dirs:
        for i in range(n):
            im = Image.open(os.path.join(src, name, f'{d}_{i}.png'))
            frames[d, i] = im
            alpha = im.getchannel('A').point(lambda v: 255 if v > 8 else 0)
            box = alpha.getbbox()
            if not box:
                continue
            x0, y0 = min(x0, box[0]), min(y0, box[1])
            x1, y1 = max(x1, box[2]), max(y1, box[3])
            if box[0] == 0 or box[1] == 0 or box[2] == size or box[3] == size:
                clipped.append(f'{name} {d}_{i}')
    half = max(px - x0, x1 - px) + 2
    x0, x1 = int(max(0, px - half)), int(min(size, px + half + 0.999))
    y0, y1 = int(max(0, y0 - 2)), int(min(size, y1 + 2))
    cw, ch = x1 - x0, y1 - y0
    ow, oh = round(cw * scale), round(ch * scale)
    atlas = Image.new('RGBA', (ow * n, oh * len(dirs)), (0, 0, 0, 0))
    for row, d in enumerate(dirs):
        for i in range(n):
            im = frames[d, i].crop((x0, y0, x1, y1))
            if scale != 1.0:
                im = im.resize((ow, oh), Image.LANCZOS)
            atlas.paste(im, (i * ow, row * oh))
    tmp = os.path.join(dst, f'{name}.png')
    out = os.path.join(dst, f'{name}.webp')
    atlas.save(tmp)
    subprocess.run(['cwebp', '-quiet', '-q', quality, '-alpha_q', alpha_quality, '-m', '6',
                    '-sharp_yuv', tmp, '-o', out], check=True)
    os.remove(tmp)
    total += os.path.getsize(out)
    sheet['anims'][name] = {
        'frames': n, 'fps': a['fps'], 'loop': a['loop'],
        'cell': [ow, oh],
        # Where the feet are inside a cell, in atlas pixels.
        'pivot': [round((px - x0) * scale, 2), round((py - y0) * scale, 2)],
    }
    print(f'  {name}: {ow}x{oh} x {n}, {atlas.width}x{atlas.height}')

json.dump(sheet, open(os.path.join(dst, 'sheet.json'), 'w'), indent=1)
if clipped:
    print('TOUCHES THE EDGE:', len(clipped), clipped[:6])
print(f'{dst}: {total // 1024} KB')
