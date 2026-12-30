"""Makes assets/dungeon/vfx/noise.webp, the one noise map every shader uses.

    python tools/make_noise.py

A 512 pixel tile that repeats without a seam. Red is cloud (fractal value
noise, spread over the whole range), green is the distance to the nearest
crack of a Voronoi pattern (0 on the crack), blue is ridged noise for veins,
auroras and lava.
"""

import os

import numpy as np
from PIL import Image

N = 512
y, x = np.mgrid[0:N, 0:N] / N


def value(px, seed):
    g = np.random.default_rng(seed).random((px, px))
    gx, gy = x * px, y * px
    xi, yi = gx.astype(int), gy.astype(int)
    fx, fy = gx - xi, gy - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    at = lambda i, j: g[j % px, i % px]
    return ((at(xi, yi) * (1 - fx) + at(xi + 1, yi) * fx) * (1 - fy)
            + (at(xi, yi + 1) * (1 - fx) + at(xi + 1, yi + 1) * fx) * fy)


def fbm(px, octaves, seed, ridged=False):
    total, amp = np.zeros((N, N)), 1.0
    for o in range(octaves):
        n = value(px * 2 ** o, seed + o)
        total += amp * (1 - abs(2 * n - 1) if ridged else n)
        amp *= 0.52
    return total


def spread(a):
    """Flattens the histogram, so a threshold means a share of the area."""
    rank = a.ravel().argsort().argsort()
    return (rank / (a.size - 1)).reshape(a.shape)


cloud = spread(fbm(5, 6, 10))
ridge = fbm(4, 5, 40, ridged=True)
ridge = (ridge - ridge.min()) / (ridge.max() - ridge.min())

# Voronoi: the gap between the nearest and second nearest of 64 points.
k = 8
r = np.random.default_rng(7)
pts = np.array([[(i + r.random()) / k, (j + r.random()) / k]
                for i in range(k) for j in range(k)])
wx = x + (fbm(8, 3, 70) - 0.9) * 0.03
wy = y + (fbm(8, 3, 80) - 0.9) * 0.03
d = []
for px, py in pts:
    dx = abs((wx - px + 0.5) % 1 - 0.5)
    dy = abs((wy - py + 0.5) % 1 - 0.5)
    d.append(np.hypot(dx, dy))
d = np.sort(np.array(d), axis=0)
crack = np.clip((d[1] - d[0]) * k * 1.6, 0, 1)

out = np.dstack([cloud, crack, ridge])
path = os.path.join(os.path.dirname(__file__), '..', 'assets', 'dungeon', 'vfx', 'noise.webp')
Image.fromarray((out * 255).astype(np.uint8)).save(path, quality=90, method=6)
print(os.path.getsize(path))
