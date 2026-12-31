"""The colour tables the lens grades each scene with: a neutral row, the
hall, then one for each realm. 16 slices of 16x16 to a row, blue across the
slices.

    python tools/pixel/tables.py
"""

import os

import numpy as np
from PIL import Image

from kit import OUT, save_webp

# How shadows and lights lean, how rich, how much contrast.
LOOKS = [
    ((0, 0, 0), (0, 0, 0), 1.0, 1.0),                      # neutral
    ((.010, -.004, .034), (.030, .012, -.030), 1.12, 1.05),  # the hall
    ((.012, -.012, .050), (-.010, .010, .030), 1.14, 1.06),  # Synapse
    ((-.004, .006, .030), (.036, .016, -.036), 1.10, 1.03),  # Centuries
    ((-.012, .004, .034), (.010, .012, .010), 1.10, 1.04),   # Canada
    ((.026, -.010, .026), (.026, .008, -.022), 1.06, 1.05),  # Alef
]

rows = []
v = np.linspace(0, 1, 16)
for dark, light, rich, contrast in LOOKS:
    g, b, r = np.meshgrid(v, v, v, indexing='ij')  # row, slice, column
    c = np.stack([r, g, b], -1)
    l = (c * [.3, .59, .11]).sum(-1, keepdims=True)
    c = l + (c - l) * rich
    c = .5 + (c - .5) * contrast
    c = c + np.array(dark) * (1 - l) ** 2 + np.array(light) * l ** 1.5
    rows.append(np.clip(c, 0, 1).reshape(16, 256, 3))
im = (np.concatenate(rows) * 255 + .5).astype(np.uint8)
save_webp(Image.fromarray(im, 'RGB').convert('RGBA'),
          os.path.join(OUT, 'tables.webp'))
