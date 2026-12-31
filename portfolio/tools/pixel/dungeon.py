"""The dungeon's tiles and furniture, packed into `dungeon.webp`.

    python tools/pixel/dungeon.py [contact sheet.png]
"""

import math
import sys

from kit import LINE, RAMP, Pix, contact, rgb, rnd, save_atlas, tone

TAU = 2 * math.pi


# Floors: 64 pixels square, four tiles each way, without a seam ----------------

def flags(ramp, seed, cells=22, moss=None, joint=0, warm=None):
    """Irregular flagstones: every stone its own tone, lit on its upper left
    edge and worn at the corners."""
    n = 64
    g = rnd(seed)
    pts = []
    while len(pts) < cells:
        q = (g.random() * n, g.random() * n)
        if all(min(abs(q[0] - a), n - abs(q[0] - a)) ** 2
               + min(abs(q[1] - b), n - abs(q[1] - b)) ** 2 > 105
               for a, b, _ in pts):
            pts.append((*q, g.choice([1, 2, 2, 2, 3])))

    def owner(x, y):
        best = []
        for k, (a, b, _) in enumerate(pts):
            dx = min(abs(x - a), n - abs(x - a))
            dy = min(abs(y - b), n - abs(y - b))
            # Squarish stones, a little wider than tall.
            d = max(dx * .92, dy * 1.12) + .38 * min(dx, dy)
            best.append((d, k))
        best.sort()
        return best[0][1], best[1][0] - best[0][0]
    own = [[owner(x, y) for x in range(n)] for y in range(n)]
    p = Pix(n, n)
    for y in range(n):
        for x in range(n):
            k, gap = own[y][x]
            if gap < 1.15:
                p.set(x, y, tone(ramp, joint))
                continue
            t = pts[k][2]
            up = own[(y - 2) % n][x][0] != k or own[y][(x - 2) % n][0] != k
            dn = own[(y + 2) % n][x][0] != k or own[y][(x + 2) % n][0] != k
            c = t + (1 if up and not dn else 0) - (1 if dn and not up else 0)
            if g.random() < .035:
                c -= 1
            elif g.random() < .02:
                c += 1
            r = warm if warm and pts[k][2] == 3 else ramp
            p.set(x, y, tone(r, max(1, min(3, c))))
    if moss:
        for _ in range(26):
            x, y = g.randrange(n), g.randrange(n)
            if own[y][x][1] < 2.2:
                for _ in range(5):
                    p.set((x + g.randint(-1, 1)) % n, (y + g.randint(-1, 1)) % n,
                          tone(moss, g.choice([1, 2])))
    return p


def slabs(ramp, seed, seams=False):
    """Sandstone laid in courses, split here and there by seams of fire."""
    n = 64
    g = rnd(seed)
    p = Pix(n, n)
    y = 0
    for row, h in enumerate((11, 9, 12, 10, 12, 10)):
        cuts = sorted({(row * 11 + v + g.randint(-2, 2)) % n
                       for v in (0, 17, 31, 48)})
        for i, a in enumerate(cuts):
            b = cuts[(i + 1) % len(cuts)]
            w = (b - a) % n or n
            t = g.choice([1, 2, 2, 2, 3])
            for j in range(h):
                for k in range(w):
                    c = t
                    if j == h - 1 or k == w - 1:
                        c = 0
                    elif j == 0 or k == 0:
                        c = t + 1
                    elif j == h - 2 or k == w - 2:
                        c = t - 1
                    if 0 < j < h - 2 and g.random() < .05:
                        c -= 1
                    p.set((a + k) % n, y + j, tone(ramp, max(0, min(4, c))))
            if g.random() < .4:
                x, q = a + g.randint(3, max(4, w - 4)), y + 1
                for _ in range(h - 3):
                    p.set(x % n, q, tone(ramp, 0))
                    x += g.choice([-1, 0, 1])
                    q += 1
        y += h
    if seams:
        x, y = 5.0, 40.0
        for i in range(74):
            heat = 3 if i % 9 < 5 else 2
            p.set(x % n, y % n, tone('fire', heat))
            p.set((x + 1) % n, y % n, tone('fire', heat - 1))
            p.set(x % n, (y + 1) % n, tone('fire', 0))
            p.set((x - 1) % n, y % n, tone('clay', 0))
            x += .86
            y += math.sin(i * .5) * 1.1 + g.choice([-.6, 0, .6])
    return p


def pool(w, h, seed, ramp='water'):
    """Standing water, or ice: the light finds it by its colour."""
    p = Pix(w, h)
    g = rnd(seed)
    blobs = [(w * (.3 + .4 * g.random()), h * (.35 + .3 * g.random()),
              w * (.18 + .13 * g.random()), h * (.2 + .14 * g.random()))
             for _ in range(5)]
    for y in range(h):
        for x in range(w):
            d = min((((x - a) / r) ** 2 + ((y - b) / s) ** 2)
                    for a, b, r, s in blobs)
            if d < 1:
                p.set(x, y, tone(ramp, 1 if d < .75 else 0))
    for _ in range(3):
        x, y = g.randint(4, w - 9), g.randint(3, h - 4)
        for i in range(4):
            if p.get(x + i, y)[3]:
                p.set(x + i, y, tone(ramp, 2))
    return p


# Walls: 64 wide and a tile and a half tall --------------------------------------

def bricks(ramp, seed, cap, moss=None, carve=False):
    p = Pix(64, 24)
    g = rnd(seed)
    p.rect(0, 0, 64, 24, tone(ramp, 0))
    for row in range(4):
        y = 5 + row * 5
        x = -(row % 2) * 5
        while x < 64:
            w = 10
            t = g.choice([1, 2, 2, 3])
            for j in range(4 if row < 3 else 4):
                for i in range(w - 1):
                    c = t
                    if j == 0:
                        c = t + 1
                    if j == 3 or i == w - 2:
                        c = t - 1
                    if g.random() < .05:
                        c -= 1
                    # Darker toward the foot, where the damp gathers.
                    if row == 3:
                        c -= 1
                    p.set((x + i) % 64, y + j, tone(ramp, max(0, min(4, c))))
            x += w
    # The coping along the top, one long dressed stone after another.
    for i in range(64):
        k = i % 16
        p.set(i, 0, tone(cap, 4 if k < 14 else 3))
        p.set(i, 1, tone(cap, 3 if k < 15 else 1))
        p.set(i, 2, tone(cap, 2 if k < 15 else 1))
        p.set(i, 3, tone(cap, 1))
        p.set(i, 4, tone(ramp, 0))
    if carve:
        for k in range(4):
            x = 5 + k * 16
            p.grid(x, 9, ['.a...a', 'a.a..a', 'a..a.a', '.a..a.'],
                   {'a': tone(ramp, 0)})
            p.grid(x + 1, 10, ['.a...a'], {'a': tone(ramp, 4)})
    if moss:
        for _ in range(9):
            x = g.randrange(64)
            for j in range(g.randint(2, 6)):
                p.set(x, 4 + j, tone(moss, 2 if j < 2 else 1))
                p.set((x + 1) % 64, 4 + j // 2, tone(moss, 3))
    return p


def rock(ramp, seed):
    """The rough top of the walls: dark, so the rooms stand out."""
    p = Pix(64, 64)
    g = rnd(seed)
    p.rect(0, 0, 64, 64, tone(ramp, 0))
    for _ in range(46):
        x, y, w = g.randrange(64), g.randrange(64), g.randint(3, 8)
        for i in range(w):
            p.set((x + i) % 64, y, tone(ramp, 1))
            if i < w - 2:
                p.set((x + i) % 64, (y - 1) % 64, tone(ramp, 1))
    return p


# Furniture ----------------------------------------------------------------------

def flame(p, x, y, f, size=1.0):
    """A flame standing on (x, y), frame [f] of 6."""
    a = f / 6 * TAU
    h = 7 * size + math.sin(a) * 1.4
    for j in range(int(h)):
        k = j / h
        half = (1 - k) ** .7 * 2.6 * size + (.5 if j == 1 else 0)
        sx = math.sin(a + j * .8) * k * 1.6
        for i in range(-4, 5):
            if abs(i) > half:
                continue
            c = 4 if abs(i) < half * .35 and k < .5 else \
                3 if abs(i) < half * .7 and k < .75 else 2
            p.set(x + i + sx, y - j, tone('fire', c))
    if f % 3 == 0:
        p.set(x + math.sin(a) * 2, y - h - 2, tone('fire', 3))


def torch(f):
    p = Pix(14, 24)
    p.rect(6, 14, 2, 6, tone('wood', 2))
    p.rect(7, 14, 1, 6, tone('wood', 1))
    p.rect(4, 12, 6, 2, tone('steel', 1))
    p.rect(4, 12, 6, 1, tone('steel', 2))
    p.rect(5, 18, 4, 1, tone('steel', 1))
    p.outline()
    flame(p, 6.5, 11, f, 1.0)
    return p


def brazier(f):
    p = Pix(24, 34)
    for a, b in ((7, 4), (16, 19)):
        p.line(a + (2 if a < 12 else -2), 21, b, 31, tone('steel', 1), 2)
    p.line(11, 21, 11, 29, tone('steel', 0), 2)
    for j, half in enumerate((8, 8, 7, 6, 4)):
        for i in range(-half, half):
            c = 3 if i < -half + 3 else 2 if i < 2 else 1
            p.set(12 + i, 17 + j, tone('steel', c if j else min(4, c + 1)))
    p.rect(6, 17, 12, 1, tone('fire', 1))
    for i in range(6, 18, 2):
        p.set(i, 16, tone('earth', 0))
    p.outline()
    flame(p, 9, 16, (f + 2) % 6, 1.1)
    flame(p, 14.5, 16, (f + 4) % 6, 1.0)
    flame(p, 12, 16, f, 1.7)
    return p


def pillar(ramp, trim):
    p = Pix(26, 48)
    for y in range(7, 41):
        for i in range(-7, 7):
            u = (i + 7) / 14
            c = 3 if .12 < u < .34 else 2 if u < .62 else 1
            if i in (-4, -1, 2, 5):
                c -= 1
            if u < .08:
                c = 2
            p.set(13 + i, y, tone(ramp, c))
    for y in (18, 29):
        p.rect(6, y, 14, 1, tone(ramp, 0))
        p.rect(6, y + 1, 14, 1, tone(ramp, 3))
    for y, w in ((2, 20), (3, 20), (4, 18), (5, 16), (6, 16),
                 (40, 16), (41, 18), (42, 20), (43, 20), (44, 20)):
        for i in range(w):
            u = i / w
            c = 4 if y in (2, 40) else 3 if u < .4 else 2 if u < .75 else 1
            if y in (6, 44):
                c = 1
            p.set(13 - w // 2 + i, y, tone(ramp, c))
    p.rect(5, 6, 16, 1, tone(trim, 2))
    p.rect(6, 39, 14, 1, tone(trim, 1))
    return p.outline()


def chest(is_open):
    p = Pix(26, 28)
    y = 14
    for j in range(9):
        for i in range(20):
            c = 3 if j < 2 else 2
            if i % 5 == 4 or j == 8:
                c = 1
            p.set(3 + i, y + j, tone('wood', c))
    for x in (3, 11, 21):
        p.rect(x, y, 2, 9, tone('gold', 2))
        p.rect(x, y, 1, 9, tone('gold', 3))
    p.rect(3, y, 20, 1, tone('gold', 1))
    if is_open:
        for j in range(6):
            for i in range(20):
                p.set(3 + i, y - 9 + j, tone('wood', 1 if j else 2))
        for x in (3, 11, 21):
            p.rect(x, y - 9, 2, 6, tone('gold', 1))
        p.rect(4, y - 3, 18, 3, tone('ink', 0))
        g = rnd(4)
        for i in range(18):
            h = 1 + round(math.sin(i / 17 * math.pi) * 2)
            for j in range(h):
                p.set(4 + i, y - j, tone('gold', g.choice([2, 3, 3, 4])))
        for x, r in ((8, 'red'), (14, 'teal'), (18, 'blue')):
            p.rect(x, y - 3, 2, 2, tone(r, 3))
            p.set(x, y - 3, tone(r, 4))
    else:
        for j in range(7):
            w = 20 if j > 1 else 18
            for i in range(w):
                c = 4 if j == 1 else 3 if j < 4 else 2
                if i % 5 == 4:
                    c -= 1
                p.set(13 - w // 2 + i, y - 7 + j, tone('wood', c))
        for x in (3, 11, 21):
            p.rect(x, y - 7 + (0 if x == 11 else 1), 2, 7, tone('gold', 2))
            p.rect(x, y - 7 + (0 if x == 11 else 1), 1, 7, tone('gold', 3))
        p.rect(10, y - 1, 5, 5, tone('gold', 3))
        p.rect(10, y + 3, 5, 1, tone('gold', 1))
        p.rect(12, y + 1, 1, 2, tone('ink', 0))
    return p.outline()


def crystal(f):
    p = Pix(28, 50)
    a = f / 8 * TAU
    # The plinth.
    for j, w in enumerate((14, 16, 14, 12, 12, 12, 16, 18, 18)):
        for i in range(w):
            c = 3 if i < w * .35 else 2 if i < w * .7 else 1
            if j in (0, 6):
                c += 1
            p.set(14 - w // 2 + i, 38 + j, tone('stone', c))
    p.rect(8, 41, 12, 1, tone('gold', 2))
    y = 6 + round(math.sin(a) * 1.5)
    # The stone, eight faces turning.
    r = ['#8c2f70', '#cc4f8c', '#f187a5', '#fcc9c9', '#ffffff']
    q = Pix(28, 50)
    for j in range(26):
        half = 7.5 * min(j / 9, (25 - j) / 16) + .5
        for i in range(-9, 9):
            if abs(i + .5) > half:
                continue
            u = (i + half) / (2 * half)
            face = int(u * 3 + math.sin(a) * .8) % 4
            c = [3, 2, 1, 2][face] if j < 9 else [2, 1, 0, 1][face]
            if abs(j - 9) < 1:
                c = 3
            q.set(14 + i, y + j, rgb(r[c]))
    q.set(11, y + 7, rgb(r[4]))
    q.set(10, y + 8, rgb(r[4]))
    q.set(11, y + 8, rgb(r[4]))
    q.outline(rgb('#4e1c50'))
    p.outline()
    p.paste(q, 0, 0)
    for k in range(3):
        t = a + k * TAU / 3
        x, yy = 14 + math.cos(t) * 11, y + 13 + math.sin(t) * 4
        p.set(x, yy, rgb('#fcc9c9'))
        p.set(x, yy - 1, rgb('#ffffff'))
    return p


def gate():
    """The stone arch round a portal; its heart is left open."""
    p = Pix(46, 52)
    cx, cy = 22.5, 23
    for y in range(52):
        for x in range(46):
            dx, dy = x - cx, (y - cy) * .97
            r = math.hypot(dx, dy)
            if 15 <= r < 21.5:
                a = math.atan2(dy, dx)
                joint = abs(((a + math.pi) / TAU * 16) % 1) < .10
                lit = (-dx * .5 - dy * .8) / r
                c = 2 + (1 if lit > .35 else 0) - (1 if lit < -.4 else 0)
                if r > 20.4:
                    c += 1 if lit > 0 else -1
                if r < 16:
                    c -= 1
                if joint:
                    c = 0
                p.set(x, y, tone('stone', max(0, min(4, c))))
    for j, w in enumerate((30, 34, 34, 38, 38, 38)):
        for i in range(w):
            u = i / w
            c = 4 if j in (0, 3) else 3 if u < .35 else 2 if u < .75 else 1
            if j in (2, 5):
                c = 1
            p.set(cx - w / 2 + i + .5, 43 + j, tone('stone', c))
    # Studs of gold round the ring, and a keystone.
    for k in range(8):
        a = k / 8 * TAU + TAU / 16
        x, y = cx + math.cos(a) * 18, cy + math.sin(a) * 18.4
        p.rect(x, y, 2, 2, tone('gold', 3))
        p.set(x + 1, y + 1, tone('gold', 1))
    p.grid(18, 0, ['..yYYG..', '.yYYYGG.', '.YYYYGG.', '.YYYGGg.',
                   '..YGGg..'],
           {'y': tone('gold', 4), 'Y': tone('gold', 3), 'G': tone('gold', 2),
            'g': tone('gold', 1)})
    return p.outline()


def lock():
    p = Pix(14, 16)
    p.ellipse(6.5, 6, 4, 5, tone('steel', 3))
    p.ellipse(6.5, 6, 2, 3, (0, 0, 0, 0))
    p.rect(2, 7, 10, 7, tone('gold', 2))
    p.rect(2, 7, 10, 1, tone('gold', 4))
    p.rect(2, 7, 1, 7, tone('gold', 3))
    p.rect(2, 13, 10, 1, tone('gold', 1))
    p.rect(6, 9, 2, 3, tone('ink', 0))
    return p.outline()


def barrel():
    p = Pix(18, 24)
    for j in range(18):
        half = 6 + (1 if 3 < j < 14 else 0)
        for i in range(-half, half):
            u = (i + half) / (2 * half)
            c = 3 if .15 < u < .4 else 2 if u < .7 else 1
            if (i + 20) % 4 == 0:
                c -= 1
            p.set(9 + i, 4 + j, tone('wood', c))
        if j in (3, 4, 13, 14):
            for i in range(-half, half):
                u = (i + half) / (2 * half)
                p.set(9 + i, 4 + j, tone('steel', 3 if u < .35 else 1))
    p.ellipse(8.5, 4, 6, 2, tone('wood', 3))
    p.ellipse(8.5, 4, 4.4, 1.2, tone('wood', 1))
    return p.outline()


def crate():
    p = Pix(20, 22)
    p.rect(2, 3, 16, 5, tone('wood', 4))
    p.rect(3, 4, 14, 3, tone('wood', 3))
    for i in (6, 10, 14):
        p.rect(i, 4, 1, 3, tone('wood', 2))
    p.rect(2, 8, 16, 11, tone('wood', 2))
    for y in (11, 15):
        p.rect(3, y, 14, 1, tone('wood', 1))
    p.line(4, 10, 14, 17, tone('wood', 3), 2)
    p.rect(2, 8, 16, 1, tone('wood', 3))
    p.rect(2, 8, 2, 11, tone('wood', 3))
    p.rect(16, 8, 2, 11, tone('wood', 1))
    p.rect(2, 18, 16, 1, tone('wood', 1))
    return p.outline()


def shelf(seed):
    """A bookcase against the wall."""
    p = Pix(28, 36)
    g = rnd(seed)
    p.rect(2, 2, 24, 32, tone('wood', 1))
    p.rect(2, 2, 24, 2, tone('wood', 4))
    p.rect(2, 4, 24, 1, tone('wood', 2))
    p.rect(2, 4, 2, 30, tone('wood', 3))
    p.rect(24, 4, 2, 30, tone('wood', 2))
    for s in range(3):
        y = 6 + s * 9
        p.rect(4, y, 20, 8, tone('ink', 0))
        x = 4
        while x < 23:
            w = g.choice([1, 2, 2, 3])
            h = g.randint(5, 7)
            r = g.choice(['red', 'blue', 'green', 'teal', 'gold', 'violet',
                          'paper'])
            if g.random() < .12:
                x += 2
                continue
            for i in range(min(w, 24 - x)):
                p.rect(x + i, y + 8 - h, 1, h, tone(r, 3 if i == 0 else 2))
            if w > 1:
                p.set(x, y + 10 - h, tone('gold', 3))
            x += w
        p.rect(3, y + 8, 22, 1, tone('wood', 3))
    return p.outline()


def books():
    p = Pix(20, 16)
    for x, y, w, r in ((3, 11, 13, 'red'), (5, 8, 11, 'blue'),
                       (4, 5, 10, 'green')):
        p.rect(x, y, w, 3, tone(r, 2))
        p.rect(x, y, w, 1, tone(r, 3))
        p.rect(x + w - 2, y + 1, 2, 1, tone('paper', 3))
        p.set(x + 2, y + 1, tone('gold', 3))
    return p.outline()


def candles(f):
    p = Pix(18, 20)
    for i, (x, h) in enumerate(((4, 5), (9, 8), (13, 4))):
        p.rect(x, 17 - h, 3, h, tone('bone', 3))
        p.rect(x + 2, 17 - h, 1, h, tone('bone', 2))
        p.set(x, 18 - h, tone('bone', 2))
    p.outline()
    for i, (x, h) in enumerate(((4, 5), (9, 8), (13, 4))):
        b = (f + i) % 3
        p.rect(x + 1, 14 - h - (b == 1), 1, 2 + (b == 1), tone('fire', 4))
        p.set(x + 1 + (b == 2), 13 - h - (b == 1), tone('fire', 3))
    return p


def jar(ramp='earth'):
    p = Pix(18, 22)
    for j, half in enumerate((3, 3, 2, 3, 5, 6, 7, 7, 7, 7, 6, 6, 5, 4, 4)):
        for i in range(-half, half):
            u = (i + half) / (2 * half)
            c = 4 if .18 < u < .32 and 4 < j < 9 else 3 if u < .45 else \
                2 if u < .75 else 1
            p.set(9 + i, 4 + j, tone(ramp, c))
        if j in (7, 8):
            for i in range(-half, half):
                if (i + j) % 3 == 0:
                    p.set(9 + i, 4 + j, tone('paper', 2))
    p.rect(7, 4, 4, 1, tone('ink', 0))
    return p.outline()


def stele():
    """A standing stone with an Alef cut into it, still hot."""
    p = Pix(26, 48)
    for y in range(6, 44):
        half = 9 if y > 12 else round(9 * math.sqrt(1 - ((12 - y) / 7) ** 2))
        for i in range(-half, half):
            u = (i + half) / (2 * half)
            c = 3 if u < .22 else 2 if u < .8 else 1
            p.set(13 + i, y, tone('sand', c))
    for x, y in ((6, 20), (17, 33), (9, 38), (18, 14)):
        p.line(x, y, x + 2, y + 3, tone('sand', 0))
    p.rect(3, 40, 20, 4, tone('sand', 3))
    p.rect(3, 43, 20, 1, tone('sand', 1))
    p.outline()
    a = ['m......m', 'mm....mm', '.mm...m.', 'nmmm.mm.', 'n..mmm..', 'n...mm..',
         'n...nmm.', 'nn..n.mm', 'nn..nn.m']
    p.grid(9, 16, a, {'m': tone('fire', 3), 'n': tone('fire', 2)})
    return p


def dummy():
    p = Pix(26, 34)
    p.rect(12, 22, 3, 10, tone('wood', 2))
    p.rect(14, 22, 1, 10, tone('wood', 1))
    p.rect(4, 14, 19, 3, tone('wood', 3))
    p.rect(4, 16, 19, 1, tone('wood', 1))
    p.ellipse(13, 17, 6, 7.5, [tone('paper', 0), tone('paper', 1),
                               tone('paper', 2), tone('paper', 2)])
    p.ellipse(13, 7, 5, 5, [tone('paper', 0), tone('paper', 1),
                            tone('paper', 2), tone('paper', 3)])
    p.rect(8, 12, 10, 1, tone('red', 2))
    p.ellipse(13, 18, 3.4, 3.4, tone('red', 2))
    p.ellipse(13, 18, 2.2, 2.2, tone('paper', 3))
    p.ellipse(13, 18, 1, 1, tone('red', 2))
    for x in (10, 15):
        p.set(x, 6, LINE)
        p.set(x + 1, 7, LINE)
        p.set(x, 7, LINE)
    return p.outline()


def spikes(f):
    """A gate of iron spikes, rising: frame 0 down, 4 up."""
    p = Pix(16, 28)
    h = [0, 5, 11, 17, 20][f]
    for x in (2, 7, 12):
        p.rect(x - 1, 24, 4, 2, tone('ink', 0))
        for j in range(h):
            w = 1 if j > h - 4 else 2
            p.rect(x, 24 - j, w, 1, tone('steel', 3))
            if w > 1:
                p.set(x + 1, 24 - j, tone('steel', 1))
        if h > 8:
            p.set(x, 24 - h, tone('steel', 4))
    if h > 10:
        p.rect(0, 26 - h // 2, 16, 2, tone('steel', 2))
        p.rect(0, 27 - h // 2, 16, 1, tone('steel', 0))
    return p.outline() if h else p


def coin(f):
    p = Pix(12, 12)
    w = [4.4, 3.4, 1.6, .6, 1.6, 3.4][f]
    p.ellipse(5.5, 5.5, w, 4.4, tone('gold', 2))
    if w > 1:
        p.ellipse(5.2, 5.2, w - 1, 3.2, tone('gold', 3))
        p.set(5 - w * .4, 3, tone('gold', 4))
        p.set(5 - w * .4, 4, tone('gold', 4))
        if w > 3:
            p.rect(5, 4, 2, 4, tone('gold', 1))
    return p.outline(tone('gold', 0))


def heart(k):
    p = Pix(13, 12)
    rows = ['.rr...rr.', 'rRRr.rRRq', 'RoRRrRRRq', 'RoRRRRRRq', 'rRRRRRRrq',
            '.rRRRRrq.', '..rRRrq..', '...rrq...', '....q....']
    r = 'red' if k else 'ink'
    p.grid(2, 1, rows, {'q': tone(r, 1), 'r': tone(r, 2), 'R': tone(r, 3),
                        'o': tone('snow', 4) if k else tone(r, 3)})
    return p.outline()


def banner(cloth, sign):
    p = Pix(16, 28)
    p.rect(1, 2, 14, 2, tone('wood', 3))
    p.rect(1, 3, 14, 1, tone('wood', 1))
    p.set(0, 2, tone('gold', 3))
    p.set(15, 2, tone('gold', 2))
    for j in range(20):
        for i in range(12):
            if j > 16 and abs(i - 5.5) < (j - 16) * 1.6:
                continue
            c = 3 if i % 5 == 1 else 2 if i % 5 < 4 else 1
            p.set(2 + i, 4 + j, tone(cloth, c))
    p.rect(2, 4, 1, 19, tone('gold', 2))
    p.rect(13, 4, 1, 19, tone('gold', 1))
    p.grid(8 - len(sign[0]) // 2, 8, sign,
           {'a': tone('gold', 3), 'b': tone('gold', 4), 'c': tone('gold', 2)})
    return p.outline()


SIGNS = {
    'hub': ('red', ['...b...', '..bab..', '.baaab.', 'baaaaac', '.aaaac.',
                    '..aac..', '...c...']),
    'synapse': ('violet', ['b.....a', '.a...a.', '..aba..', '..bab..',
                           '..aba..', '.a...a.', 'a.....c']),
    'centuries': ('blue', ['baaaaac', '.b...c.', '..b.c..', '...a...',
                           '..b.c..', '.baaac.', 'baaaaac']),
    'canada': ('red', ['...b...', '.b.a.c.', 'baaaaac', '.aaaac.',
                       'baaaaac', '...a...', '...c...']),
    'alef': ('earth', ['b.....a', '.b...a.', '.bb.aa.', 'b..aa..', 'b...a..',
                       'b...ba.', 'b....ba']),
}


def rug(w, h):
    """The runner down the hall, a tile tall and tiling downward."""
    p = Pix(w, h)
    for y in range(h):
        for x in range(w):
            c = 2 if (x + y) % 2 else 1
            p.set(x, y, tone('crimson', c))
    for x, r in ((0, 1), (1, 3), (2, 2), (w - 3, 2), (w - 2, 3), (w - 1, 1)):
        for y in range(h):
            p.set(x, y, tone('gold', r) if y % 4 or x in (0, w - 1)
                  else tone('gold', 1))
    m = w // 2
    for y in range(h):
        d = abs(y - h // 2)
        for x in range(w):
            k = abs(x - m + .5) + d
            if 5 < k < 6.6:
                p.set(x, y, tone('gold', 2))
            elif k < 2.6:
                p.set(x, y, tone('gold', 3))
    return p


def small(seed, kind):
    """Scatter for the floor: pebbles, bones, tufts, mushrooms."""
    p = Pix(16, 12)
    g = rnd(seed)
    if kind == 'pebbles':
        for _ in range(3):
            x, y = g.randint(3, 11), g.randint(5, 9)
            p.ellipse(x, y, g.choice([1.4, 2.2]), 1.4,
                      [tone('stone', 1), tone('stone', 2), tone('stone', 3)])
    elif kind == 'bones':
        p.line(3, 8, 10, 6, tone('bone', 2), 1)
        p.line(3, 9, 10, 7, tone('bone', 1), 1)
        for x, y in ((2, 7), (2, 9), (11, 5), (11, 7)):
            p.set(x, y, tone('bone', 3))
        p.ellipse(12, 8, 2, 2, tone('bone', 3))
        p.set(12, 8, LINE)
    elif kind == 'tuft':
        for i in range(6):
            x = 4 + i * 1.5
            p.line(x, 10, x + g.randint(-2, 2), 10 - g.randint(3, 6),
                   tone('green', g.choice([1, 2, 3])))
        return p
    else:
        for x, h, r in ((5, 5, 2.6), (10, 3, 1.8)):
            p.rect(x, 10 - h, 2, h, tone('bone', 3))
            p.ellipse(x + .5, 10 - h, r, 1.7, [tone('teal', 1), tone('teal', 2),
                                               tone('teal', 3), tone('teal', 4)])
    return p.outline()


def build():
    s = {
        'hub_floor': flags('stone', 7, moss='green', warm='stone'),
        'alef_floor': slabs('clay', 3),
        'alef_floor_hot': slabs('clay', 3, seams=True),
        'hub_wall': bricks('stone', 5, 'stone', moss='green'),
        'alef_wall': bricks('clay', 8, 'sand', carve=True),
        'hub_rock': rock('ink', 2),
        'alef_rock': rock('ink', 6),
        'rug': rug(24, 16),
        'pool_0': pool(56, 30, 1),
        'pool_1': pool(40, 24, 5),
        'torch': ([torch(f) for f in range(6)], (7, 20)),
        'brazier': ([brazier(f) for f in range(6)], (12, 31)),
        'hub_pillar': (pillar('stone', 'gold'), (13, 44)),
        'alef_pillar': (stele(), (13, 43)),
        'chest': (chest(False), (13, 23)),
        'chest_open': (chest(True), (13, 23)),
        'crystal': ([crystal(f) for f in range(8)], (14, 46)),
        'gate': (gate(), (23, 48)),
        'lock': (lock(), (7, 8)),
        'barrel': (barrel(), (9, 21)),
        'crate': (crate(), (10, 18)),
        'shelf_0': (shelf(1), (14, 33)),
        'shelf_1': (shelf(9), (14, 33)),
        'books': (books(), (10, 13)),
        'candles': ([candles(f) for f in range(3)], (9, 16)),
        'jar': (jar(), (9, 18)),
        'jar_blue': (jar('blue'), (9, 18)),
        'dummy': (dummy(), (13, 31)),
        'spikes': ([spikes(f) for f in range(5)], (8, 25)),
        'coin': ([coin(f) for f in range(6)], (6, 10)),
        'heart': (heart(1), (6, 9)),
        'heart_empty': (heart(0), (6, 9)),
        'pebbles_0': small(1, 'pebbles'),
        'pebbles_1': small(5, 'pebbles'),
        'bones': small(2, 'bones'),
        'tuft_0': small(3, 'tuft'),
        'tuft_1': small(8, 'tuft'),
        'mushrooms': small(4, 'mushrooms'),
    }
    for k, (cloth, sign) in SIGNS.items():
        s[f'banner_{k}'] = (banner(cloth, sign), (8, 2))
    return s


TILES = {'hub_floor', 'alef_floor', 'alef_floor_hot', 'hub_wall', 'alef_wall',
         'hub_rock', 'alef_rock', 'rug', 'pool_0', 'pool_1'}

if __name__ == '__main__':
    s = build()
    if len(sys.argv) > 1:
        rows, row, w = [], [], 0
        for k, v in s.items():
            v = v[0] if isinstance(v, tuple) else v
            for f in (v[:3] if isinstance(v, list) else [v]):
                if w + f.w > 330:
                    rows.append(row)
                    row, w = [], 0
                row.append(f)
                w += f.w + 4
        contact(sys.argv[1], rows + [row], scale=4)
    else:
        save_atlas('dungeon', s, tiles=TILES)
