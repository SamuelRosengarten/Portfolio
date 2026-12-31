"""The shared pixel-art kit: one palette, one light, one outline.

Every sprite and tile in the game is drawn by the scripts in this folder,
from text grids and small shapes, so the whole game shares one style:

- 16 pixels to a tile, drawn at whole multiples of that on screen;
- light from the upper left, three or four tones to a material, the shadows
  leaning blue and the lights leaning yellow;
- a dark, warm outline round anything that stands on the floor, none on
  tiles.

Every saved picture is twice as tall as its art: the colours on top, and
under them the surface the light falls on (see `relief`). Needs Pillow and
NumPy.
"""

import json
import os
import random

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'pixel')


def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


# Ramps, dark to light. Name them, never write a colour inline.
RAMP = {
    'ink':     ['#140c1c', '#241a30', '#372a47', '#4f4163'],
    'night':   ['#241c40', '#3a3263', '#554c8c', '#7a72b8', '#a9a4dc'],
    'stone':   ['#2b2438', '#453b54', '#625770', '#857a8e', '#aca2ab'],
    'sand':    ['#4a3038', '#74503f', '#a37a4c', '#cfa866', '#eed596'],
    'earth':   ['#2e1a22', '#50302c', '#7a4a35', '#a56b42', '#cd9659'],
    'clay':    ['#291c30', '#443043', '#634650', '#85655f', '#a98a74'],
    'wood':    ['#36202a', '#5a3630', '#85543a', '#b07a48', '#d6a766'],
    'steel':   ['#2c3350', '#4d5c7c', '#7d90a8', '#b3c4ce', '#ecf4f0'],
    'gold':    ['#6b3a26', '#a8642c', '#dd9a35', '#f7cf5b', '#fff3ac'],
    'red':     ['#4d1430', '#86213a', '#c43c43', '#ea6c50', '#f9a977'],
    'crimson': ['#3c1030', '#6b1a3a', '#9c2943', '#c8474f'],
    'green':   ['#17323a', '#24563f', '#3f8347', '#78b04e', '#bcd96a'],
    'teal':    ['#15304a', '#1c5a68', '#2f9088', '#5fc9a4', '#b5f0c3'],
    'blue':    ['#1c2452', '#2c4488', '#3f74c0', '#62aee4', '#aee3f5'],
    'violet':  ['#2a1a4e', '#4b2f86', '#7650c0', '#a784ea', '#d9c0fb'],
    'pink':    ['#4e1c50', '#8c2f70', '#cc4f8c', '#f187a5', '#fcc9c9'],
    'ice':     ['#2b4068', '#4a719c', '#7fabc9', '#b9dbe6', '#f0fbf8'],
    'snow':    ['#6b7fa6', '#9db2cc', '#cadbe6', '#eaf3f3', '#ffffff'],
    'fire':    ['#7a1f2c', '#c8402a', '#f3802f', '#fcc34a', '#fff6bd'],
    'skin':    ['#7a3f3c', '#b56a50', '#e09a70', '#f7c795'],
    'hair':    ['#2d1a26', '#4a2a2b', '#70422f', '#99623a'],
    'bone':    ['#5a4a58', '#8f7f7c', '#c6b79c', '#eee3c0'],
    'water':   ['#1d2a4a', '#25406a', '#31608c', '#5b9ab4'],
    'paper':   ['#8a6a4e', '#c2a071', '#e6cf9c', '#faf0cd'],
}
for _k in RAMP:
    RAMP[_k] = [rgb(c) for c in RAMP[_k]]
CLEAR = (0, 0, 0, 0)
LINE = rgb('#1b1022')


def tone(ramp, i):
    r = RAMP[ramp]
    return r[max(0, min(len(r) - 1, i))]


class Pix:
    """A small picture with integer drawing only."""

    def __init__(self, w, h, fill=CLEAR):
        self.im = Image.new('RGBA', (w, h), fill)
        self.px = self.im.load()
        self.w, self.h = w, h

    def set(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if c is not None and 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = c

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[x, y]
        return CLEAR

    def rect(self, x, y, w, h, c):
        for j in range(int(h)):
            for i in range(int(w)):
                self.set(x + i, y + j, c)

    def line(self, x0, y0, x1, y1, c, thick=1):
        x0, y0, x1, y1 = (int(round(v)) for v in (x0, y0, x1, y1))
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        e = dx + dy
        while True:
            for j in range(thick):
                for i in range(thick):
                    self.set(x0 + i, y0 + j, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * e
            if e2 >= dy:
                e += dy
                x0 += sx
            if e2 <= dx:
                e += dx
                y0 += sy

    def ellipse(self, cx, cy, rx, ry, c):
        """A filled ellipse. A list of tones shades it from the upper left,
        dark to light."""
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                nx, ny = (x - cx) / max(rx, .01), (y - cy) / max(ry, .01)
                d = nx * nx + ny * ny
                if d > 1:
                    continue
                if isinstance(c, list):
                    lit = (-nx * .55 - ny * .75) * .55 + (1 - d) * .38 + .32
                    k = max(0, min(len(c) - 1, int(lit * len(c))))
                    self.set(x, y, c[k])
                else:
                    self.set(x, y, c)

    def grid(self, x, y, rows, key, flip=False):
        """Stamps a text grid. [key] maps a letter to a colour; '.' and ' '
        are clear."""
        for j, row in enumerate(rows):
            if flip:
                row = row[::-1]
            for i, ch in enumerate(row):
                if ch in '. ':
                    continue
                self.set(x + i, y + j, key[ch])

    def paste(self, other, x, y, flip=False):
        im = other.im if isinstance(other, Pix) else other
        if flip:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        src = im.load()
        for j in range(im.height):
            for i in range(im.width):
                if src[i, j][3]:
                    self.set(x + i, y + j, src[i, j])

    def outline(self, c=LINE, corners=False):
        """A one pixel line round everything drawn so far."""
        hits = []
        near = [(1, 0), (-1, 0), (0, 1), (0, -1)]
        if corners:
            near += [(1, 1), (-1, 1), (1, -1), (-1, -1)]
        for y in range(self.h):
            for x in range(self.w):
                if self.px[x, y][3]:
                    continue
                if any(self.get(x + i, y + j)[3] for i, j in near):
                    hits.append((x, y))
        for x, y in hits:
            self.px[x, y] = c
        return self

    def copy(self):
        p = Pix(self.w, self.h)
        p.im.paste(self.im)
        p.px = p.im.load()
        return p

    def rotated(self, degrees):
        """Turned about its middle, hard-edged."""
        p = Pix(self.w, self.h)
        p.im = self.im.rotate(degrees, Image.NEAREST)
        p.px = p.im.load()
        return p


# How shiny or bright each colour is, by the ramp it comes from: gloss 0 to 1
# (over about .5 it is metal), or glow 0 to 1 for what gives off light.
GLOSS = {'water': .46, 'steel': .8, 'gold': .9, 'ice': .7, 'blue': .25, 'teal': .15,
         'violet': .15, 'red': .1, 'snow': .2, 'stone': .12, 'sand': .06}
GLOW = {'fire': [0, .35, .7, .95, 1]}
_surface = {}
for _k, _v in GLOSS.items():
    for _c in RAMP[_k]:
        _surface.setdefault(_c[:3], _v * .5)
for _k, _v in GLOW.items():
    for _c, _g in zip(RAMP[_k], _v):
        _surface[_c[:3]] = .5 + _g * .5 if _g else 0
RAMP['glow'] = [rgb(c) for c in ('#5a3cc8', '#7f6bff', '#57d6ff', '#7dffcf',
                                 '#ffffff')]
for _c in RAMP['glow'][:4]:
    _surface[_c[:3]] = .95


def relief(im, solid=False):
    """The surface under a picture, one pixel each: red and green are which
    way it faces (left to right, up to down, half being straight at us), and
    blue is gloss below half and glow above it.

    A figure is taken as swelling from its outline toward its middle, with
    its light tones a little proud of its dark ones. [solid] is for tiles,
    which have no outline to swell from: only their tones count."""
    a = np.asarray(im.convert('RGBA')).astype(np.float32)
    on = a[..., 3] > 0
    lum = (a[..., 0] * .3 + a[..., 1] * .59 + a[..., 2] * .11) / 255
    h = lum * (3.0 if solid else 1.3)
    if not solid:
        # How deep inside the outline, up to six pixels.
        inside = on.copy()
        depth = np.zeros(on.shape, np.float32)
        for _ in range(6):
            depth += inside
            q = np.pad(inside, 1)
            inside = (q[1:-1, 1:-1] & q[:-2, 1:-1] & q[2:, 1:-1]
                      & q[1:-1, :-2] & q[1:-1, 2:])
        h = h + np.sqrt(depth) * 1.5
    h = np.where(on, h, 0)
    q = np.pad(h, 1, mode='wrap' if solid else 'constant')
    dx = (q[1:-1, 2:] - q[1:-1, :-2]) * .5
    dy = (q[2:, 1:-1] - q[:-2, 1:-1]) * .5
    n = np.stack([-dx, -dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    out = np.zeros(a.shape, np.uint8)
    out[..., 0] = np.clip(n[..., 0] * 127 + 128, 0, 255)
    out[..., 1] = np.clip(n[..., 1] * 127 + 128, 0, 255)
    flat = a[..., :3].astype(np.uint8)
    for c in {tuple(int(v) for v in c) for c in flat[on].reshape(-1, 3)}:
        v = _surface.get(c, 0)
        if v:
            out[..., 2][(flat == c).all(-1) & on] = round(v * 255)
    out[..., 3] = np.where(on, 255, 0)
    out[~on] = 0
    return Image.fromarray(out, 'RGBA')


def stacked(im, solid=False, surface=None):
    """The picture with its surface under it."""
    out = Image.new('RGBA', (im.width, im.height * 2), CLEAR)
    out.paste(im, (0, 0))
    out.paste(surface or relief(im, solid), (0, im.height))
    return out


def save_webp(im, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, 'WEBP', lossless=True, quality=100, method=6, exact=False)


def save_sheet(name, anims, pivot, rows=(0, 1, 3)):
    """Writes one character: a picture per move, a row per facing (0 right,
    1 toward us, 3 away; left is right mirrored) and a column per frame.
    [anims] maps a move to (frames per second, loops, {facing: [Pix]})."""
    folder = os.path.join(OUT, 'sprites', name)
    sheet = {'meters_per_px': 0.85 / 16, 'dirs': 4, 'rows': list(rows),
             'anims': {}}
    for anim, (fps, loop, by_dir) in anims.items():
        first = by_dir[rows[0]][0]
        w, h = first.w, first.h
        n = len(by_dir[rows[0]])
        atlas = Image.new('RGBA', (w * n, h * len(rows)), CLEAR)
        under = atlas.copy()
        for r, d in enumerate(rows):
            assert len(by_dir[d]) == n, (name, anim, d)
            for i, f in enumerate(by_dir[d]):
                atlas.paste(f.im, (i * w, r * h))
                under.paste(relief(f.im), (i * w, r * h))
        save_webp(stacked(atlas, surface=under),
                  os.path.join(folder, f'{anim}.webp'))
        sheet['anims'][anim] = {'frames': n, 'fps': fps, 'loop': loop,
                                'cell': [w, h], 'pivot': list(pivot)}
    json.dump(sheet, open(os.path.join(folder, 'sheet.json'), 'w'), indent=1)


def save_atlas(name, sprites, tiles=()):
    """Packs named pictures into one: [sprites] maps a name to a Pix, or to a
    list of same-sized frames, or to (either, (pivot x, pivot y)). Names in
    [tiles] fill their square, so they get a tile's surface. Writes
    <name>.webp and <name>.json, which `PixelAtlas` reads."""
    width, x, y, tall = 512, 0, 0, 0
    placed, meta = [], {}
    items = []
    for key, v in sprites.items():
        frames, pivot = v if isinstance(v, tuple) else (v, None)
        frames = frames if isinstance(frames, list) else [frames]
        items.append((key, frames, pivot))
    items.sort(key=lambda t: -t[1][0].h)
    for key, frames, pivot in items:
        w, h = frames[0].w, frames[0].h
        assert w * len(frames) <= width, key
        if x + w * len(frames) > width:
            x, y, tall = 0, y + tall, 0
        for i, f in enumerate(frames):
            placed.append((f.im, x + i * w, y, key in tiles))
        meta[key] = {'at': [x, y, w, h], 'frames': len(frames),
                     'pivot': list(pivot or (w // 2, h - 1))}
        x += w * len(frames)
        tall = max(tall, h)
    im = Image.new('RGBA', (width, y + tall), CLEAR)
    under = im.copy()
    for f, px, py, solid in placed:
        im.paste(f, (px, py))
        under.paste(relief(f, solid), (px, py))
    save_webp(stacked(im, surface=under), os.path.join(OUT, f'{name}.webp'))
    json.dump(dict(sorted(meta.items())),
              open(os.path.join(OUT, f'{name}.json'), 'w'), indent=0)


def contact(path, rows, scale=4, bg='#3a3148', gap=4):
    """A sheet for looking at: rows of Pix or pictures, enlarged."""
    rows = [[f.im if isinstance(f, Pix) else f for f in r] for r in rows]
    w = max(sum(f.width + gap for f in r) for r in rows) + gap
    h = sum(max(f.height for f in r) + gap for r in rows) + gap
    im = Image.new('RGBA', (w, h), rgb(bg))
    y = gap
    for r in rows:
        x = gap
        for f in r:
            im.alpha_composite(f, (x, y))
            x += f.width + gap
        y += max(f.height for f in r) + gap
    im.resize((w * scale, h * scale), Image.NEAREST).save(path)


def rnd(seed):
    return random.Random(seed)
