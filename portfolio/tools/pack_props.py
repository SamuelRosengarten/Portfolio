"""Crops the pictures from render_props.py and writes them as WebP.

    python tools/pack_props.py <render dir> <asset dir>
"""

import json
import os
import subprocess
import sys

from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
meta = json.load(open(os.path.join(src, 'props.json')))
os.makedirs(dst, exist_ok=True)
out = {}
for name, m in meta.items():
    im = Image.open(os.path.join(src, name + '.png'))
    box = im.getchannel('A').point(lambda v: 255 if v > 6 else 0).getbbox()
    x0, y0 = max(0, box[0] - 2), max(0, box[1] - 2)
    x1, y1 = min(im.width, box[2] + 2), min(im.height, box[3] + 2)
    im = im.crop((x0, y0, x1, y1))
    tmp = os.path.join(dst, name + '.png')
    im.save(tmp)
    subprocess.run(['cwebp', '-quiet', '-q', '80', '-alpha_q', '70', '-m', '6', '-sharp_yuv',
                    tmp, '-o', os.path.join(dst, name + '.webp')], check=True)
    os.remove(tmp)
    out[name] = {'pivot': [round(m['pivot'][0] - x0, 2), round(m['pivot'][1] - y0, 2)],
                 'meters_per_px': m['meters_per_px']}
json.dump(out, open(os.path.join(dst, 'props.json'), 'w'), indent=1)
print(dst, sum(os.path.getsize(os.path.join(dst, f)) for f in os.listdir(dst)) // 1024, 'KB')
