"""Makes the dungeon's effect pictures from noise: sword streaks, shock
rings, rune circles, a looping flame, soft glows, smoke, blood and scorch.

    python tools/make_vfx.py assets/dungeon/vfx

Everything is white (or fire-coloured) on a transparent background, so the
game can tint it. The output is deterministic.
"""

import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(11)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def value_noise(x, y, px, py, grid):
    """Smooth noise at (x, y) from a grid that repeats every px by py."""
    xi = np.floor(x).astype(int)
    yi = np.floor(y).astype(int)
    fx = x - xi
    fy = y - yi
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    g = lambda i, j: grid[j % py, i % px]
    top = g(xi, yi) * (1 - fx) + g(xi + 1, yi) * fx
    bottom = g(xi, yi + 1) * (1 - fx) + g(xi + 1, yi + 1) * fx
    return top * (1 - fy) + bottom * fy


def fbm(x, y, px, py, octaves=4):
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        f = 2 ** o
        grid = np.random.default_rng(100 + o).random((py * f, px * f))
        total = total + amp * value_noise(x * f, y * f, px * f, py * f, grid)
        norm += amp
        amp *= 0.55
    return total / norm


def save(name, rgb, alpha, q=82):
    """Writes a WebP from colour (h, w, 3) and alpha (h, w), both 0..1."""
    h, w = alpha.shape
    if np.isscalar(rgb) or np.ndim(rgb) == 1:
        rgb = np.broadcast_to(np.asarray(rgb, float), (h, w, 3))
    a = np.dstack([np.clip(rgb, 0, 1), np.clip(alpha, 0, 1)])
    png = os.path.join(out, name + '.png')
    Image.fromarray((a * 255).astype(np.uint8), 'RGBA').save(png)
    subprocess.run(['cwebp', '-quiet', '-q', str(q), '-alpha_q', '85', '-m', '6', png,
                    '-o', os.path.join(out, name + '.webp')], check=True)
    os.remove(png)


# A sword streak, unrolled: u runs from the tail to the head of the swing,
# v from the outer edge of the blade's path to the inner.
W, H = 512, 128
v, u = np.mgrid[0:H, 0:W].astype(float)
u /= W - 1
v /= H - 1
streak = fbm(u * 3, v * 22, 3, 22, 3)
fine = fbm(u * 8, v * 60, 8, 60, 2)
tail = smooth(0.0, 0.85, u) ** 1.4
head = 1 - smooth(0.965, 1.0, u)
body = (1 - smooth(0.12, 1.0, v)) * smooth(0.0, 0.05, v)
lines = smooth(0.38, 0.75, streak * 0.7 + fine * 0.3)
save('slash', 1.0, tail * head * body * (0.3 + 0.95 * lines))
edge = np.exp(-((v - 0.09) / 0.045) ** 2)
save('slash_core', 1.0, smooth(0.25, 0.95, u) * head * edge * (0.75 + 0.25 * fine))


def polar(size):
    y, x = np.mgrid[0:size, 0:size].astype(float)
    x = (x / (size - 1)) * 2 - 1
    y = (y / (size - 1)) * 2 - 1
    return np.hypot(x, y), (np.arctan2(y, x) / (2 * np.pi)) % 1.0


# A shock ring: a hard bright front with ragged streaks trailing inward.
r, a = polar(384)
rag = fbm(a * 48, r * 5, 48, 8, 3)
front = np.exp(-((r - 0.9) / 0.03) ** 2)
trail = smooth(0.45, 0.9, r) * (1 - smooth(0.9, 0.96, r)) * smooth(0.35, 0.8, rag)
save('ring', 1.0, np.maximum(front * (0.7 + 0.45 * rag), trail * 0.75) * (r < 1))

# A rune circle for spells and boons.
S = 768
img = Image.new('L', (S, S), 0)
d = ImageDraw.Draw(img)
c = S / 2


def circle(rad, width, fill=255):
    d.ellipse([c - rad, c - rad, c + rad, c + rad], outline=fill, width=width)


circle(360, 7)
circle(338, 3)
circle(270, 3)
circle(130, 5)
circle(112, 2)
for i in range(72):
    t = i / 72 * 2 * np.pi
    r0 = 338 if i % 6 else 322
    d.line([c + np.cos(t) * r0, c + np.sin(t) * r0, c + np.cos(t) * 360, c + np.sin(t) * 360],
           fill=255, width=3)
for i in range(16):
    t = (i + 0.5) / 16 * 2 * np.pi
    gx, gy = c + np.cos(t) * 304, c + np.sin(t) * 304
    nodes = [(gx + dx * 13, gy + dy * 17) for dy in (-1, 0, 1) for dx in (-1, 0, 1)]
    for _ in range(4):
        i0, i1 = rng.choice(9, 2, replace=False)
        d.line([nodes[i0], nodes[i1]], fill=255, width=5)
for k in (0, 1):
    pts = []
    for i in range(4):
        t = i / 4 * 2 * np.pi + k * np.pi / 4 - np.pi / 2
        pts.append((c + np.cos(t) * 270, c + np.sin(t) * 270))
    d.polygon(pts, outline=255, width=3)
img = img.resize((384, 384), Image.LANCZOS)
core = np.asarray(img, float) / 255
halo = np.asarray(img.filter(ImageFilter.GaussianBlur(6)), float) / 255
save('rune', 1.0, np.maximum(core, halo * 1.6))

# A soft glow and a puff of smoke.
r, a = polar(64)
save('glow', 1.0, np.exp(-(r / 0.42) ** 2) * (1 - smooth(0.85, 1.0, r)))
r, a = polar(128)
y, x = np.mgrid[0:128, 0:128] / 128.0
puff = fbm(x * 5, y * 5, 8, 8, 4)
save('smoke', 1.0, (1 - smooth(0.25, 0.95, r + (puff - 0.5) * 0.9)) * (0.35 + 0.65 * puff))

# A looping flame: noise scrolling upward through a teardrop, 16 frames.
FW, FH, N = 96, 144, 16
sheet = np.zeros((FH * 2, FW * (N // 2), 4))
ramp_x = np.array([0.0, 0.18, 0.4, 0.66, 0.86, 1.0])
ramp = np.array([[0.25, 0.0, 0.0], [0.65, 0.07, 0.01], [1.0, 0.3, 0.02],
                 [1.0, 0.62, 0.1], [1.0, 0.87, 0.42], [1.0, 0.97, 0.82]])
y, x = np.mgrid[0:FH, 0:FW].astype(float)
x = (x - FW / 2) / (FW / 2)
up = 1 - y / (FH - 1)  # 0 at the foot, 1 at the top
for f in range(N):
    shift = f / N * 8
    n = fbm((x + 1) * 2.2, (1 - up) * 3.4 + shift, 8, 8, 3)
    n2 = fbm((x + 1) * 3.6 + 4, (1 - up) * 5 + shift, 8, 8, 2)
    sway = (n2 - 0.5) * 0.55 * up
    width = 0.66 * np.sqrt(np.clip(up / 0.22, 0, 1)) * np.clip(1 - up, 0, 1) ** 0.75 + 0.02
    shape = 1 - smooth(0.35, 1.25, np.abs(x + sway) / width)
    heat = shape * (1.35 - up * 0.75) - (1 - n) * (0.35 + up * 1.15)
    heat = np.clip(heat * 1.12, 0, 0.93) * smooth(0.0, 0.07, up)
    col = np.dstack([np.interp(heat, ramp_x, ramp[:, k]) for k in range(3)])
    frame = np.dstack([col, smooth(0.02, 0.4, heat)])
    row, colm = divmod(f, N // 2)
    sheet[row * FH:(row + 1) * FH, colm * FW:(colm + 1) * FW] = frame
save('flame', sheet[..., :3], sheet[..., 3], q=80)

# Blood: four splashes, side by side.
S = 128
splats = np.zeros((S, S * 4))
for k in range(4):
    img = Image.new('L', (S * 4, S * 4), 0)
    d = ImageDraw.Draw(img)
    c = S * 2
    for _ in range(14):
        dx, dy = rng.normal(0, S * 0.3, 2)
        rad = rng.uniform(S * 0.14, S * 0.42)
        d.ellipse([c + dx - rad, c + dy - rad, c + dx + rad, c + dy + rad], fill=255)
    for _ in range(60):
        t = rng.uniform(0, 2 * np.pi)
        dist = rng.uniform(S * 0.6, S * 1.8)
        rad = rng.uniform(S * 0.015, S * 0.09) * (1.9 - dist / S) + 1
        px, py = c + np.cos(t) * dist, c + np.sin(t) * dist
        d.ellipse([px - rad, py - rad, px + rad, py + rad], fill=255)
        if rng.random() < 0.3:
            d.line([c + np.cos(t) * S * 0.4, c + np.sin(t) * S * 0.4, px, py],
                   fill=255, width=int(max(2, rad * 0.8)))
    img = img.filter(ImageFilter.GaussianBlur(3)).resize((S, S), Image.LANCZOS)
    a = np.asarray(img, float) / 255
    y, x = np.mgrid[0:S, 0:S] / S
    grain = fbm(x * 9 + k, y * 9, 16, 16, 3)
    splats[:, k * S:(k + 1) * S] = smooth(0.25, 0.65, a) * (0.55 + 0.45 * grain)
save('blood', 1.0, splats)

# A scorch mark: ragged soot with a few cracks.
r, a = polar(256)
ragged = fbm(a * 24, r * 4, 24, 8, 4)
y, x = np.mgrid[0:256, 0:256] / 256.0
soot = fbm(x * 10, y * 10, 16, 16, 4)
mark = (1 - smooth(0.3, 0.95, r + (ragged - 0.5) * 0.75)) * (0.4 + 0.7 * soot)
save('scorch', 1.0, mark)

# Broad, soft variation in brightness that tiles seamlessly. Laid over the
# floor at two scales it hides the stone's own repeat.
y, x = np.mgrid[0:512, 0:512] / 512.0
broad = fbm(x * 6, y * 6, 6, 6, 4)
broad = (broad - broad.min()) / (broad.max() - broad.min())
shade = 0.7 + 0.3 * smooth(0.12, 0.88, broad)
save('macro', np.dstack([shade] * 3), np.ones_like(shade), q=70)

total = sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out))
print(out, total // 1024, 'KB')
