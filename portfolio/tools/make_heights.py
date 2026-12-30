"""Derives a relief map for every stone texture in assets/dungeon/env.

    python tools/make_heights.py

The world shader (shaders/world.frag) lights the stone per pixel, so it needs
to know which way each pixel leans. The baked textures only kept their colour,
so this reads the relief back out of it: fine grain, stones and broad swells
are separated with wrap-around blurs (the textures tile), and the slow drift
in brightness is thrown away so that only the shape is left.

Writes `<name>_h.webp` next to each texture, grey, at half its size: 128
pixels per tile, the resolution the shader samples at.
"""

import glob
import os

import numpy as np
from PIL import Image

here = os.path.join(os.path.dirname(__file__), '..', 'assets', 'dungeon', 'env')


def blur(a, sigma):
    """A Gaussian blur that wraps round the edges, done in frequency space."""
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    fx = np.fft.fftfreq(a.shape[1])[None, :]
    k = np.exp(-2 * (np.pi * sigma) ** 2 * (fx ** 2 + fy ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def unit(a):
    a = a - a.mean()
    return a / (a.std() + 1e-6)


for path in sorted(glob.glob(os.path.join(here, '*.webp'))):
    name = os.path.splitext(os.path.basename(path))[0]
    if name.endswith('_h') or name == 'top':
        continue
    img = Image.open(path).convert('L')
    img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
    lum = np.asarray(img, float) / 255
    fine = unit(blur(lum, 0.7) - blur(lum, 2.5))
    stone = unit(blur(lum, 1.6) - blur(lum, 9))
    broad = unit(blur(lum, 5) - blur(lum, 28))
    h = 0.22 * fine + 0.55 * stone + 0.45 * broad
    # Joints cut deep and stone faces stay fairly level.
    h = np.tanh(unit(h) * 0.75)
    h = (h - h.min()) / (h.max() - h.min())
    Image.fromarray((h * 255).astype(np.uint8)).convert('RGB').save(
        os.path.join(here, name + '_h.webp'), quality=88, method=6)
    print(name, img.size, os.path.getsize(os.path.join(here, name + '_h.webp')))
