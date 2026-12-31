"""The crypt under Synapse OS: a floor that is a circuit board, the three
guides, the bookings gone wrong and the departures desk, packed into
`synapse.webp`.

    python tools/pixel/synapse.py [contact sheet.png]
"""

import math
import sys

import numpy as np

import heroes
from kit import LINE, Pix, contact, rnd, save_atlas, tone

TAU = 2 * math.pi
W, H = 384, 216

# The same lines and pads as `Board` in synapse_engine.dart.
TRACE_A = [(36, 50), (36, 62), (116, 62), (116, 108), (52, 108), (52, 162),
           (212, 162), (212, 74), (276, 74), (276, 126), (315, 126)]
TRACE_B = [(164, 44), (164, 162)]
PADS = [(84, 88), (140, 84), (84, 138), (132, 138), (188, 66), (188, 118),
        (244, 102), (244, 146), (300, 92), (300, 162)]


# The floor ----------------------------------------------------------------------

def floor(n=128, seed=5):
    """Dark dressed slabs with hair-thin circuits cut across the joints. It
    tiles every [n] pixels."""
    g = rnd(seed)
    p = Pix(n, n)
    y = 0
    for row in range(8):
        x = -(row % 2) * 12
        cuts = []
        while x < n - (row % 2) * 12:
            w = g.choice([20, 24, 28, 32])
            cuts.append(x)
            x += w
        end = n - (row % 2) * 12
        if end - cuts[-1] < 14:
            cuts.pop()
        for i, a in enumerate(cuts):
            b = cuts[i + 1] if i + 1 < len(cuts) else end
            t = g.choice([1, 1, 1, 2, 2])
            r = g.choice(['night', 'stone', 'stone'])
            for j in range(16):
                for k in range(b - a):
                    c = t
                    if j == 15 or k == b - a - 1:
                        p.set((a + k) % n, y + j, tone('ink', 1))
                        continue
                    if j == 0 or k == 0:
                        c = t + 1
                    elif j == 14 or k == b - a - 2:
                        c = t - 1
                    if g.random() < .03:
                        c -= 1
                    # Chipped corners.
                    if j + k < 2 or (15 - j) + (b - a - 1 - k) < 3:
                        c = 0
                    p.set((a + k) % n, y + j, tone(r, max(0, min(2, c))))
        y += 16

    def cut(x, y, k):
        p.set(x % n, y % n, tone('violet', k))
        q = (y + 1) % n
        if p.get(x % n, q) != tone('violet', k):
            p.set(x % n, q, tone('ink', 1))

    for _ in range(9):
        x, y = g.randrange(n), g.randrange(n)
        dx, dy = g.choice([(1, 0), (0, 1), (-1, 0), (0, -1)])
        lane = g.choice([1, 1, 2, 3])
        path = []
        for _ in range(g.randint(2, 4)):
            for _ in range(g.randint(10, 26)):
                x, y = x + dx, y + dy
                path.append((x, y))
            # Turn through a short slant, as circuits do.
            s = g.choice([-1, 1])
            nx, ny = (0, s) if dx else (s, 0)
            for _ in range(4):
                x, y = x + dx + nx, y + dy + ny
                path.append((x, y))
            dx, dy = (nx, ny) if g.random() < .6 else (dx, dy)
        for m in range(lane):
            for a, b in path:
                cut(a + m * 3, b + m * 3, 1)
            for a, b in (path[0], path[-1]):
                a, b = a + m * 3, b + m * 3
                for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    p.set((a + i) % n, (b + j) % n, tone('violet', 2))
                p.set(a % n, b % n, tone('ink', 0))
    return p


def far(line, xs, ys):
    """Distance from every pixel to a line, and how far along it that is."""
    best = np.full(xs.shape, 1e9)
    along = np.zeros(xs.shape)
    done = 0.0
    for (ax, ay), (bx, by) in zip(line, line[1:]):
        dx, dy = bx - ax, by - ay
        n = math.hypot(dx, dy)
        t = np.clip(((xs - ax) * dx + (ys - ay) * dy) / (n * n), 0, 1)
        d = np.hypot(xs - (ax + t * dx), ys - (ay + t * dy))
        on = d < best
        best = np.where(on, d, best)
        along = np.where(on, done + t * n, along)
        done += n
    return best, along


def board():
    """The whole playfield: floor, traces and pads in one picture."""
    p = Pix(W, H)
    f = floor()
    for y in range(H):
        for x in range(W):
            p.px[x, y] = f.px[x % 128, y % 128]
    ys, xs = np.mgrid[0:H, 0:W].astype(float)
    da, sa = far(TRACE_A, xs, ys)
    db, sb = far(TRACE_B, xs, ys)
    d = np.minimum(da, db)
    s = np.where(da <= db, sa, sb)
    up = np.roll(d, 1, 0)
    side = np.roll(d, 1, 1)
    g = rnd(3)
    for y in range(H):
        for x in range(W):
            k = d[y, x]
            if k > 11:
                continue
            if k > 9.6:
                # The slab is cut back round the copper.
                p.set(x, y, tone('ink', 1))
                continue
            if k > 8.4:
                p.set(x, y, tone('ink', 0))
                continue
            lit = up[y, x] > k or side[y, x] > k
            if k > 7:
                c = tone('earth', 4 if lit else 1)
            elif k > 6:
                c = tone('earth', 2)
            elif k > 2.4:
                # Plates end to end along the run, each with its own wear.
                run = s[y, x] % 16
                c = tone('earth', 2 if g.random() > .06 else 1)
                if run < 1:
                    c = tone('earth', 0)
                elif run < 2:
                    c = tone('earth', 3)
                if 4 < k <= 5:
                    c = tone('earth', 3 if run >= 1 else 1)
            elif k > 1.4:
                c = tone('ink', 1)
            elif k > .6:
                c = tone('violet', 0)
            else:
                c = tone('glow', 0)
            p.set(x, y, c)
    # Where the second line meets the first.
    solder(p, 164, 162)
    for x, y in PADS:
        p.paste(pad(), x - 17, y - 11)
    dais(p, 335, 124)
    return p


def solder(p, x, y):
    p.ellipse(x, y, 8, 8, tone('ink', 0))
    p.ellipse(x, y, 7, 7, [tone('gold', 1), tone('gold', 2), tone('gold', 2),
                           tone('gold', 3)])
    p.ellipse(x, y, 4, 4, tone('ink', 1))
    p.ellipse(x, y, 2.4, 2.4, tone('glow', 0))
    p.set(x, y, tone('glow', 1))


def pad():
    """A socket in the floor for a guide to stand on."""
    p = Pix(35, 23)
    cx, cy = 17, 11
    for y in range(23):
        for x in range(35):
            u, v = abs(x - cx), abs(y - cy)
            # An eight-sided plate, seen from above and in front.
            k = max(u / 16, v / 10, (u / 16 + v / 10) / 1.45)
            if k > 1.03:
                continue
            lit = (x - cx) + (y - cy) * 1.3 < 0
            if k > .94:
                c = tone('ink', 0)
            elif k > .82:
                c = tone('gold', 3 if lit else 1)
            elif k > .74:
                c = tone('gold', 1 if lit else 2)
            elif k > .66:
                c = tone('ink', 0)
            else:
                c = tone('stone', 2 if (x + y) % 7 else 1)
                if not lit and k > .56:
                    c = tone('stone', 3)
                elif lit and k > .56:
                    c = tone('stone', 1)
            p.set(x, y, c)
    for x, y in ((17, 1), (17, 21), (1, 11), (33, 11)):
        p.set(x, y, tone('gold', 4))
    p.rect(14, 11, 7, 1, tone('violet', 3))
    p.rect(17, 9, 1, 5, tone('violet', 3))
    return p


def dais(p, cx, cy):
    """Two round steps under the desk."""
    for r, k in ((28, 1), (22, 2)):
        for y in range(-r, r):
            for x in range(-r - 4, r + 5):
                q = math.hypot(x / 1.12, y / .74)
                if q > r:
                    continue
                c = k
                if q > r - 1.2:
                    c = 4 if x + y < 0 else 0
                elif q > r - 2.4:
                    c = k + 1 if x + y < 0 else k - 1
                elif int((math.atan2(y, x) + 9) * 14 / math.pi * 1.01) % 3 == 0 \
                        and q > r - 6:
                    c = k - 1
                p.set(cx + x, cy + y + (2 if k == 1 else 0),
                      tone('stone', max(0, c)))


def wall():
    """The crypt's north wall, 64 wide, with a cable run along it."""
    p = Pix(64, 30)
    g = rnd(4)
    p.rect(0, 0, 64, 30, tone('ink', 1))
    for i in range(64):
        k = i % 32
        p.set(i, 0, tone('stone', 4 if k < 30 else 2))
        p.set(i, 1, tone('stone', 3 if k < 31 else 1))
        p.set(i, 2, tone('stone', 2 if k < 31 else 0))
        p.set(i, 3, tone('stone', 1))
    for row in range(4):
        y = 5 + row * 6
        x = -(row % 2) * 8
        while x < 64:
            t = g.choice([1, 1, 2, 2])
            for j in range(5):
                for i in range(15):
                    c = t + (1 if j == 0 else 0) - (1 if j == 4 or i == 14
                                                    else 0)
                    if g.random() < .05:
                        c -= 1
                    if row == 3:
                        c -= 1
                    p.set((x + i) % 64, y + j,
                          tone('night' if t == 1 else 'stone', max(0, c)))
            x += 16
    for i in range(64):
        sag = round(1.6 * math.sin(i % 32 / 32 * math.pi))
        p.set(i, 9 + sag, tone('violet', 2))
        p.set(i, 10 + sag, tone('violet', 0))
        p.set(i, 12 + sag, tone('teal', 2))
        p.set(i, 13 + sag, tone('teal', 0))
    for x in (0, 32):
        p.rect(x, 7, 3, 8, tone('steel', 2))
        p.rect(x, 7, 1, 8, tone('steel', 3))
        p.rect(x + 2, 7, 1, 8, tone('steel', 0))
    return p


def rock():
    p = Pix(64, 64, tone('ink', 0))
    g = rnd(12)
    for _ in range(40):
        x, y, w = g.randrange(64), g.randrange(64), g.randint(3, 8)
        for i in range(w):
            p.set((x + i) % 64, y, tone('ink', 1))
    return p


# Furniture ----------------------------------------------------------------------

def rack(seed, tall=34):
    """A server cabinet shaped like a headstone."""
    w = 22
    p = Pix(w + 4, tall + 5)
    g = rnd(seed)
    y0 = 2
    for j in range(tall):
        half = w / 2
        if j < 6:
            half = w / 2 * math.sqrt(1 - ((6 - j) / 7) ** 2)
        for i in range(-w // 2, w // 2):
            if abs(i + .5) > half:
                continue
            c = 2
            if i < -half + 2 or j < 2:
                c = 3
            if i > half - 3:
                c = 1
            if j < 1:
                c = 4
            p.set(w // 2 + 2 + i, y0 + j, tone('stone', c))
    # A small mark cut into the crown.
    for x, y in ((0, 0), (-1, 1), (1, 1), (0, 2)):
        p.set(w // 2 + 2 + x, y0 + 3 + y, tone('violet', 3))
    p.rect(5, y0 + 8, w - 6, tall - 11, tone('ink', 0))
    y = y0 + 9
    while y < y0 + tall - 6:
        p.rect(6, y, w - 8, 4, tone('steel', 0))
        p.rect(6, y, w - 8, 1, tone('steel', 1))
        for k in range(3):
            p.rect(7 + k * 2, y + 2, 1, 1, tone('ink', 0))
        for k in range(3):
            if g.random() < .75:
                p.set(14 + k * 2, y + 2, tone('glow', g.choice([1, 2, 2, 3])))
        y += 5
    p.rect(1, y0 + tall - 3, w + 2, 3, tone('stone', 2))
    p.rect(1, y0 + tall - 3, w + 2, 1, tone('stone', 4))
    p.rect(1, y0 + tall - 1, w + 2, 1, tone('stone', 0))
    return p.outline()


def coil():
    """A heap of cable."""
    p = Pix(24, 16)
    for r, a, b in ((8, 'violet', 2), (6, 'violet', 1), (4, 'violet', 3)):
        for i in range(40):
            t = i / 40 * TAU
            x, y = 11 + math.cos(t) * r, 10 + math.sin(t) * r * .45
            p.set(x, y - (8 - r) * .5, tone(a, b))
            p.set(x, y + 1 - (8 - r) * .5, tone(a, b - 1))
    p.line(18, 11, 22, 13, tone('violet', 2))
    p.rect(21, 12, 2, 2, tone('gold', 3))
    return p.outline()


def chip():
    """A slab of black stone with gold legs, sunk in the floor."""
    p = Pix(24, 18)
    for i in range(5):
        p.rect(4 + i * 4, 1, 2, 16, tone('gold', 2))
        p.rect(4 + i * 4, 1, 1, 16, tone('gold', 3))
    p.rect(2, 3, 20, 11, tone('ink', 1))
    p.rect(2, 3, 20, 1, tone('ink', 3))
    p.rect(2, 3, 1, 11, tone('ink', 2))
    p.rect(2, 14, 20, 1, tone('ink', 0))
    p.rect(5, 6, 9, 1, tone('violet', 2))
    p.rect(5, 8, 6, 1, tone('violet', 1))
    p.set(18, 11, tone('glow', 2))
    return p


def gate(f, is_open=True):
    """An arch the bookings come out of."""
    p = Pix(42, 46)
    cx, cy = 20.5, 20
    for y in range(44):
        for x in range(42):
            dx, dy = x - cx, min(0, y - cy)
            r = math.hypot(dx, dy)
            if r < 13:
                if not is_open:
                    c = tone('ink', 1 if (y % 6) and (x + y // 6 * 5) % 10
                             else 0)
                    p.set(x, y, c)
                    continue
                a = math.atan2(y - 24, dx) + f / 6 * TAU / 3
                q = math.hypot(dx, (y - 24) * .8)
                v = math.sin(a * 3 + q * .55)
                if v > .8:
                    c = tone('glow', 1)
                elif v > .4:
                    c = tone('violet', 2)
                elif v > -.3 or q > 12:
                    c = tone('violet', 1)
                else:
                    c = tone('violet', 0)
                if q < 3.4:
                    c = tone('ink', 0)
                p.set(x, y, c)
            elif r < 19:
                lit = -dx * .6 - dy * .7 + 3
                c = 3 if lit > 8 else 2 if lit > -3 else 1
                if r > 18 or r < 14:
                    c = max(0, c - 1)
                ang = math.atan2(dy, dx)
                joint = (abs((ang * 7 / math.pi) % 1) < .09) if y < cy \
                    else (y - 20) % 8 == 0
                p.set(x, y, tone('stone', 0 if joint else c))
    p.rect(1, 41, 13, 4, tone('stone', 2))
    p.rect(28, 41, 13, 4, tone('stone', 1))
    p.rect(1, 41, 13, 1, tone('stone', 4))
    p.rect(28, 41, 13, 1, tone('stone', 3))
    # A torn booking pinned to the keystone.
    p.rect(17, 0, 8, 7, tone('paper', 3))
    p.rect(17, 5, 8, 1, tone('paper', 1))
    p.rect(17, 0, 8, 2, tone('red', 2))
    p.line(19, 3, 22, 5, tone('red', 2))
    p.line(22, 3, 19, 5, tone('red', 2))
    return p.outline()


def desk(f, dark=False):
    """The departures desk: a counter, the board behind it and the lantern
    over both."""
    p = Pix(56, 66)
    glowing = not dark
    # The board on two posts.
    for x in (8, 45):
        p.rect(x, 14, 3, 34, tone('wood', 2))
        p.rect(x, 14, 1, 34, tone('wood', 3))
        p.rect(x + 2, 14, 1, 34, tone('wood', 1))
    p.rect(4, 12, 48, 24, tone('wood', 1))
    p.rect(4, 12, 48, 1, tone('gold', 3))
    p.rect(4, 35, 48, 1, tone('gold', 1))
    p.rect(4, 12, 1, 24, tone('gold', 3))
    p.rect(51, 12, 1, 24, tone('gold', 1))
    p.rect(6, 14, 44, 20, tone('ink', 0))
    g = rnd(8)
    for r in range(4):
        y = 16 + r * 5
        x = 8
        for w in (g.randint(3, 4), g.randint(8, 12), g.randint(5, 8)):
            for i in range(w):
                if (i * 5 + r * 3) % 7 != 6:
                    k = 3 if x < 12 else 2
                    c = tone('fire', k) if glowing else tone('ink', 2)
                    p.rect(x + i, y, 1, 2, c)
            x += w + 3
        ok = glowing and (f + r) % 4 != 0
        p.rect(45, y, 3, 2, tone('glow', 3) if ok else tone('ink', 2))
    # The counter.
    for j in range(17):
        for i in range(50):
            c = 2 if (i + 2) % 9 else 1
            if j == 0:
                c = 4
            elif j < 3:
                c = 3
            elif j == 3 or j == 16:
                c = 0
            p.set(3 + i, 44 + j, tone('wood', c))
    p.rect(3, 48, 50, 1, tone('gold', 1))
    p.rect(23, 50, 10, 8, tone('gold', 1))
    p.rect(24, 51, 8, 6, tone('violet', 1))
    for x, y in ((28, 51), (33, 51), (29, 52), (32, 52), (30, 53), (31, 53),
                 (30, 54), (31, 54), (29, 55), (32, 55), (28, 56), (33, 56)):
        p.set(x - 3, y, tone('gold', 3))
    # A bell and a stack of papers on the counter.
    p.ellipse(13, 42, 3.4, 2.6, [tone('gold', 1), tone('gold', 2),
                                 tone('gold', 3), tone('gold', 4)])
    p.rect(9, 43, 9, 1, tone('gold', 1))
    p.set(13, 38, tone('gold', 3))
    for i in range(3):
        p.rect(40 + i % 2, 42 - i * 2, 9, 2, tone('paper', 3 - i % 2))
        p.rect(40 + i % 2, 43 - i * 2, 9, 1, tone('paper', 1))
    p.outline()
    # The lantern hangs in front of it all.
    q = Pix(56, 66)
    q.rect(30, 0, 2, 4, tone('gold', 2))
    q.rect(27, 4, 8, 1, tone('gold', 3))
    q.rect(25, 5, 12, 2, tone('gold', 2))
    q.rect(25, 5, 5, 1, tone('gold', 4))
    q.rect(26, 7, 10, 11, tone('gold', 1))
    if glowing:
        q.rect(27, 7, 8, 11, tone('fire', 2))
        lantern_flame(q, 31, 16, f)
    else:
        q.rect(27, 7, 8, 11, tone('ink', 1))
    q.rect(26, 7, 1, 11, tone('gold', 3))
    q.rect(35, 7, 1, 11, tone('gold', 1))
    q.rect(25, 18, 12, 2, tone('gold', 2))
    q.rect(27, 20, 8, 1, tone('gold', 1))
    q.outline()
    p.paste(q, -3, 0)
    return p


def lantern_flame(p, x, y, f):
    a = f / 4 * TAU
    for j in range(8):
        half = [2, 3, 3, 2.4, 2, 1.4, 1, .5][j]
        sx = math.sin(a + j * .7) * j * .16
        for i in range(-3, 4):
            if abs(i) <= half:
                p.set(x + i + sx - .5, y - j,
                      tone('fire', 4 if abs(i) < half * .6 and j < 5 else 3))


# The guides -----------------------------------------------------------------------

heroes.HEADS['lea'] = {
    1: ['....BCCB....',
        '..BCDEDDCB..',
        '..CDEDDDDC..',
        '..CDDYYDDC..',
        '.wwwwwwwwww.',
        '.HiuvvvvuiH.',
        '.iiuvvvvuiH.',
        '.iukvvvvkuH.',
        '.HukvvvvkuhH',
        '.hiuvvvvuihI',
        '..httuuuth.i',
        '....stts...H'],
    0: ['...BCDCB....',
        '..BCDEDDC...',
        '..CDEDDDDB..',
        '..CDDDDDYC..',
        '..CCCCCwwwww',
        '.HiIiHuvvv..',
        'HiiHiituvvv.',
        'IiHhiHtvkvv.',
        'iH.hHhtvkvu.',
        'H...htuuvv..',
        '....htttuu..',
        '.....stts...'],
}
heroes.HEADS['marc'] = {
    1: ['.....wo.....',
        '....wwwo....',
        '...qrRRqq...',
        '..qrRRRrrq..',
        '..rRRRrrrq..',
        '.wowowowowo.',
        '..huvvvvuh..',
        '.tukvvvvkut.',
        '.hukvvvvkuh.',
        '.hHituutiHh.',
        '..hHiiiiHh..',
        '...hhHHhh...'],
}
heroes.HEADS['marc'][0] = heroes.HEADS['marc'][1]
heroes.HEADS['amira'] = {
    1: ['...hHhHHh...',
        '..HiHHiHHh..',
        '.hHHiHHiHHh.',
        '.HGYYyYYYGH.',
        'hHhHiHHihHhh',
        'HhtuuuuuuthH',
        'hHukuuuukuHh',
        'HhtkuuuuktHh',
        'hHtuuuuuutHh',
        '.HhtuuuuthH.',
        '.hHsttttsHh.',
        '..h..ss..h..'],
    0: ['..hHhHHh....',
        '.HiHHiHHHh..',
        'hHHiHHiHHHh.',
        'HHGYYyYYYYG.',
        'hHhHiHHhuu..',
        'HhHHhHtuuuu.',
        'hHhHHhtukuu.',
        'HhHhHhtukuu.',
        'hHHhHhtuuut.',
        '.HhHh.tuuu..',
        '.hHh..stt...',
        '..h....s....'],
}
heroes.LOOKS['lea'] = dict(cloth='red', trim='gold', hair='earth', leg='blue',
                           arm='red', robe=False)
heroes.LOOKS['marc'] = dict(cloth='green', trim='blue', hair='hair',
                            leg='wood', arm='green', robe=False)
heroes.LOOKS['amira'] = dict(cloth='teal', trim='gold', hair='hair',
                             leg='teal', arm='teal', robe=True)
FOOT, CX = heroes.FOOT, heroes.CX
PLINTH = [3, 6, 9]


def stub(p, x, y, lit=False):
    """One ticket, held."""
    p.rect(x, y, 5, 3, tone('paper', 3))
    p.rect(x, y + 2, 5, 1, tone('paper', 1))
    p.set(x + 3, y, tone('red', 2))
    p.set(x + 3, y + 1, tone('red', 2))
    if lit:
        p.rect(x, y, 5, 1, tone('glow', 2))


def bell(p, x, y, swing, level):
    """A hand bell hanging from (x, y); bigger with each level."""
    r = 3 + level * .8
    n = 5 + level
    for j in range(n):
        half = r * (.45 + .55 * (j / (n - 1)) ** 1.4)
        ox = round(swing * j * .45)
        for i in range(-6, 7):
            if abs(i) > half:
                continue
            c = 4 if i == -1 and j < n - 1 else 3 if i < 1 else 2
            if j == n - 1:
                c = 1 if i > 0 else 2
            p.set(x + i + ox, y + j, tone('gold', c))
    p.rect(x + round(swing * n * .45), y + n, 2, 1,
           tone('steel', 3))
    p.rect(x - 1, y - 2, 3, 2, tone('wood', 1))


def lamp(p, x, y, f, level):
    """Amira's lantern, hanging from (x, y)."""
    w = 5 + level
    h = 5 + level
    a = x - w // 2
    p.rect(x, y - 2, 1, 2, tone('gold', 3))
    p.rect(a, y, w, 1, tone('gold', 3))
    p.rect(a, y + 1, w, h, tone('gold', 1))
    p.rect(a + 1, y + 1, w - 2, h, tone('fire', 3))
    p.rect(a + 2, y + 2 - f % 2, max(1, w - 4), h - 1, tone('fire', 4))
    p.rect(a, y + 1 + h, w, 1, tone('gold', 2))
    if level > 1:
        p.set(x, y - 3, tone('glow', 2))


def cape(who, level, x, top, sway, side):
    """The top level wears one."""
    p = Pix(60, 60)
    r = {'lea': 'crimson', 'marc': 'wood', 'amira': 'violet'}[who]
    for j in range(13):
        half = 5 + j * .3
        for i in range(-10, 11):
            if abs(i + .5) > half:
                continue
            if side and i > 1:
                continue
            dx = round(sway * j * .1) - (j // 4 if side else 0)
            c = 2 if i % 3 else 1
            if j == 12:
                p.set(x + i + dx, top + j, tone('gold', 3))
            else:
                p.set(x + i + dx, top + j, tone(r, c))
    return p.outline()


def guide(who, level, pose, i):
    """One frame, cropped to 44 by 46 with the feet on (22, 41)."""
    bob = [0, 0, 1, 1][i]
    kw = dict(bob=bob)
    d = 1
    crouch = 0
    lean = 0
    if pose == 'idle':
        kw['hand'] = {'lea': (-6, 5), 'marc': (-7, 4), 'amira': (-7, 3)}[who]
    elif who == 'lea':
        d = 0
        hand = [(-6, 1), (-7, -3), (8, 1), (5, 4)][i]
        lean = [-1, 1, 2, 1][i]
        kw = dict(hand=hand, off=(-2, 4), step=[-.3, .5, .8, .3][i])
    elif who == 'marc':
        hand = [(-6, -5), (-7, -8), (-7, -2), (-7, 3)][i]
        crouch = [0, -1, 2, 1][i]
        kw = dict(hand=hand, off=(5, [2, 0, 5, 5][i]))
    else:
        d = 0
        kw = dict(hand=(8, 0 + i % 2), off=(-1, 5), bob=i // 2)
        lean = 1
    p = heroes.hero(who, d, crouch=crouch, lean=lean, **kw)
    top = FOOT - 14 + kw.get('bob', 0) + crouch
    x = CX + lean
    hx, hy = x + kw['hand'][0], top + kw['hand'][1]

    # Badges of rank: gold shoulders, then a cape.
    if level > 0:
        q = Pix(60, 60)
        for s in ((-5, 3) if d == 1 else (-2,)):
            q.rect(x + s, top, 3, 2, tone('gold', 3))
            q.rect(x + s, top + 1, 3, 1, tone('gold', 1))
        p.paste(q, 0, 0)
    if level > 1:
        under = cape(who, level, x, top + 1, math.sin(i / 4 * TAU), d == 0)
        under.paste(p, 0, 0)
        p = under

    held = Pix(60, 60)
    if who == 'lea':
        if pose == 'idle':
            for k in range(1 + level):
                stub(held, hx - 3 - k, hy + 1 - k * 2, level == 2 and k == 2)
        elif i < 2:
            stub(held, hx - 3, hy - 3, level == 2)
        # The satchel.
        bag = Pix(60, 60)
        bx = x + 2 if d == 1 else x - 5
        bag.rect(bx, top + 6, 5, 4, tone('wood', 3))
        bag.rect(bx, top + 6, 5, 2, tone('wood', 4))
        bag.set(bx + 2, top + 8, tone('gold', 3))
        bag.outline()
        p.paste(bag, 0, 0)
        p.line(x - 3, top + 1, x + 3, top + 6, tone('wood', 3))
    elif who == 'marc':
        sw = [0, 0, 0, 0][i] if pose == 'idle' else [-1.4, 1.4, -1.6, 1][i]
        bell(held, hx + 1, hy + 3, sw, level)
    else:
        lamp(held, hx + 1, hy + 3, i, level)
    held.outline()
    p.paste(held, 0, 0)
    hands = Pix(60, 60)
    hands.rect(hx, hy, 2, 2, tone('skin', 2 if who == 'amira' else 3))
    p.paste(hands, 0, 0)

    out = Pix(44, 46)
    out.im.paste(p.im.crop((8, 2, 52, 48)))
    out.px = out.im.load()
    return out


def plinth(level):
    """What a guide stands on: a slab, a dressed block, then gilded stone
    with light running round it. The pivot is the middle of its foot."""
    h = PLINTH[level]
    w = [22, 24, 26][level]
    p = Pix(32, 24)
    cx, top = 15.5, 6

    def off(x, y):
        u, v = abs(x - cx) / (w / 2), abs(y - top) / 5.4
        return max(u, v, (u + v) / 1.42)
    for y in range(24):
        for x in range(32):
            k = off(x, y)
            if k <= 1:
                up = (x - cx) * .6 + (y - top) * 1.4 < 0
                c = 2
                if k > .8:
                    c = 4 if up else 3
                elif k > .66:
                    c = 1 if up else 3
                p.set(x, y, tone('stone', c))
                continue
            # The front hangs down from the near edge of the top.
            for d in range(1, h + 1):
                if off(x, y - d) <= 1 and y > top:
                    break
            else:
                continue
            u = (x - cx) / (w / 2)
            c = tone('stone', 2 if u < -.35 else 1 if u < .45 else 0)
            if level > 0 and d <= 2:
                c = tone('gold', 3 if u < .1 else 2)
            if level > 1 and d == h - 2 and x // 2 % 3:
                c = tone('glow', 2)
            p.set(x, y, c)
    return p.outline()


# The bookings gone wrong ------------------------------------------------------------

def duplicate(f, small=False):
    """A ticket with legs and a temper; behind it, its own copy."""
    p = Pix(28, 28)
    a = f / 4 * TAU
    hop = [0, -1, 0, -1][f]
    foot = 24
    w, h = (9, 10) if small else (13, 14)
    x0, y0 = 14 - w // 2, foot - 3 - h + hop

    def paper(q, x, y, ramp, k=0):
        for j in range(h):
            for i in range(w):
                notch = (j % 3 == 1) and i in (0, w - 1)
                if notch:
                    continue
                c = 3 if i + j < w else 2
                if j == h - 1 or i == w - 1:
                    c = 1
                q.set(x + i, y + j, tone(ramp, c + k))

    if not small:
        ghost = Pix(28, 28)
        paper(ghost, x0 - 3, y0 - 3 + (f % 2), 'violet')
        ghost.outline()
        p.paste(ghost, 0, 0)
    q = Pix(28, 28)
    s = math.sin(a)
    for side, k in ((-1, s), (1, -s)):
        lx = 14 + side * (2 if small else 3)
        q.rect(lx - 1 + round(k * 2), foot - 3 - (1 if k > .3 else 0), 2, 3,
               tone('ink', 3))
        q.rect(lx - 1 + round(k * 2), foot - 1 - (1 if k > .3 else 0), 3, 1,
               tone('red', 1))
    paper(q, x0, y0, 'paper')
    # A red band on top and a stub line.
    q.rect(x0 + 1, y0, w - 2, 2 if small else 3, tone('red', 2))
    q.rect(x0 + 1, y0, w - 3, 1, tone('red', 3))
    if not small:
        for i in range(1, w - 1, 2):
            q.set(x0 + i, y0 + h - 2, tone('paper', 0))
    # Sunk eyes under a scowl, and a jagged mouth.
    if small:
        for ex in (x0 + 2, x0 + 6):
            q.rect(ex, y0 + 4, 2, 3, LINE)
            q.set(ex + 1, y0 + 5, tone('fire', 3))
    else:
        for ex in (x0 + 3, x0 + 8):
            q.rect(ex, y0 + 5, 3, 3, LINE)
            q.rect(ex + 1, y0 + 6, 1, 1, tone('fire', 3))
        q.set(x0 + 2, y0 + 4, LINE)
        q.set(x0 + 3, y0 + 4, LINE)
        q.set(x0 + 10, y0 + 4, LINE)
        q.set(x0 + 11, y0 + 4, LINE)
        for i in range(6):
            q.set(x0 + 4 + i, y0 + 10 + i % 2, LINE)
    q.outline()
    p.paste(q, 0, 0)
    return p


def late(f):
    """An alarm clock on beetle legs, always running."""
    p = Pix(28, 26)
    foot = 23
    s = [1, 0, -1, 0][f]
    hop = [0, -1, 0, -1][f]
    legs = Pix(28, 26)
    for i, x in enumerate((8, 13, 18)):
        k = s if i % 2 else -s
        legs.line(x, 17, x + k * 3 - 1, foot - 1, tone('steel', 1), 2)
        legs.rect(x + k * 3 - 1, foot - 1, 3, 1, tone('steel', 2))
    legs.outline()
    p.paste(legs, 0, 0)
    q = Pix(28, 26)
    y = 12 + hop
    # Two bells and a hammer.
    for x in (8, 18):
        q.ellipse(x, y - 8, 3, 2.4, [tone('gold', 1), tone('gold', 2),
                                     tone('gold', 3), tone('gold', 4)])
    q.rect(13 + s, y - 10, 1, 3, tone('steel', 3))
    q.ellipse(13, y, 8.4, 8, [tone('blue', 0), tone('blue', 1),
                              tone('blue', 2), tone('blue', 3)])
    q.ellipse(14, y, 6, 6, tone('snow', 3))
    for x, yy in ((14, y - 5), (14, y + 5), (9, y), (19, y)):
        q.set(x, yy, tone('ink', 2))
    # The hands are its frown.
    q.line(14, y + 1, 11, y - 2, tone('red', 2))
    q.line(14, y + 1, 18, y - 3, tone('red', 2))
    q.rect(11, y, 2, 2, LINE)
    q.rect(16, y, 2, 2, LINE)
    q.set(12, y, tone('fire', 3))
    q.set(17, y, tone('fire', 3))
    q.rect(12, y + 4, 4, 1, LINE)
    q.outline()
    p.paste(q, 0, 0)
    # Lines of haste behind it.
    for k in range(3):
        if (f + k) % 2:
            p.rect(0, 8 + k * 5, 3, 1, tone('snow', 2))
    return p


def overbook(f):
    """A suitcase packed for far too many, walking on its corners."""
    p = Pix(44, 42)
    foot = 38
    s = [1, 0, -1, 0][f]
    bob = [0, 1, 0, 1][f]
    for x, k in ((13, s), (26, -s)):
        lift = 2 if k > 0 else 0
        for j in range(6):
            for i in range(7):
                c = 3 if i == 0 or j == 0 else 1 if i > 4 or j > 4 else 2
                p.set(x + i + k, foot - 6 - lift + j, tone('steel', c))
    y0, x0, w, h = 10 + bob, 7, 31, 23
    # Shirts and papers bursting from the seam.
    for x, r, n in ((10, 'pink', 4), (16, 'paper', 6), (22, 'teal', 4),
                    (29, 'paper', 5)):
        p.rect(x, y0 - n + 2, 5, n, tone(r, 3))
        p.rect(x + 4, y0 - n + 2, 1, n, tone(r, 1))
    for j in range(h):
        bulge = 1 if 4 < j < h - 4 else 0
        for i in range(-bulge, w + bulge):
            if (i in (0, w - 1)) and j in (0, h - 1):
                continue
            c = 2
            if j < 2 or i < 2:
                c = 3
            if j > h - 3 or i > w - 3:
                c = 1
            p.set(x0 + i, y0 + j, tone('wood', c))
    # The mouth of the case, with two eyes in the dark.
    for i in range(w - 4):
        dy = round(math.sin(i / (w - 5) * math.pi) * 1.4)
        p.rect(x0 + 2 + i, y0 + 7 - dy, 1, 4 + dy, tone('ink', 0))
        if i % 3 == 0:
            p.set(x0 + 2 + i, y0 + 7 - dy, tone('bone', 3))
            p.set(x0 + 3 + i, y0 + 10, tone('bone', 2))
    for x in (17, 27):
        p.rect(x, y0 + 7, 3, 2, tone('fire', 3))
        p.set(x + 1, y0 + 7, tone('fire', 4))
    # Straps, buckles, iron corners, a sticker.
    for x in (12, 31):
        p.rect(x, y0 + 11, 3, h - 12, tone('red', 1))
        p.rect(x, y0 + 11, 1, h - 12, tone('red', 2))
        p.rect(x - 1, y0 + 13, 5, 4, tone('gold', 3))
        p.rect(x, y0 + 14, 3, 2, tone('gold', 1))
    for x, y in ((x0, y0), (x0 + w - 4, y0), (x0, y0 + h - 4),
                 (x0 + w - 4, y0 + h - 4)):
        p.rect(x, y, 4, 4, tone('steel', 3))
        p.rect(x + 1, y + 1, 3, 3, tone('steel', 2))
        p.set(x + 1, y + 1, tone('steel', 4))
    p.ellipse(23, y0 + 16, 3.4, 3, tone('teal', 3))
    p.rect(21, y0 + 16, 5, 1, tone('snow', 4))
    # Arms.
    q = Pix(44, 42)
    for x, k in ((2, s), (37, -s)):
        for j in range(9):
            for i in range(5):
                c = 3 if i == 0 or j == 0 else 1 if i == 4 or j == 8 else 2
                q.set(x + i, y0 + 10 + j + k * 2, tone('steel', c))
    q.outline()
    p.outline()
    p.paste(q, 0, 0)
    return p


def booking(f, ramp, eye):
    """Half of the Double-Booking: a calendar page with a shroud under it.
    The same day is ringed on both."""
    p = Pix(56, 66)
    t = f / 6
    bob = round(math.sin(t * TAU) * 1.5)
    cx, y0 = 28, 9 + bob
    # The shroud, wide and torn.
    for j in range(24):
        half = 12 + j * .22 - max(0, j - 17) * .5
        for i in range(-20, 21):
            if abs(i + .5) > half:
                continue
            if j > 15 and (i * 5 + 40 + round(t * 6) * 2) % 8 < (j - 15) * .8:
                continue
            u = (i + half) / (2 * half)
            c = 3 if u < .2 else 2 if u < .6 else 1
            if (i + round(math.sin(t * TAU + j * .3) * 1.4)) % 6 == 0:
                c -= 1
            sx = round(math.sin(t * TAU + j * .22) * j * .09)
            p.set(cx + i + sx, y0 + 30 + j, tone(ramp, c))
    # The page.
    w, h = 34, 34
    x0 = cx - w // 2
    for j in range(h):
        for i in range(w):
            if j > h - 4 and (i * 3 + j) % 7 == 0:
                continue
            c = 3
            if i > w - 3 or j > h - 3:
                c = 1
            elif i > w - 6:
                c = 2
            p.set(x0 + i, y0 + j, tone('paper', c))
    p.rect(x0, y0, w, 7, tone(ramp, 2))
    p.rect(x0, y0, w, 1, tone(ramp, 4))
    p.rect(x0, y0 + 6, w, 1, tone(ramp, 1))
    # Days, one of them ringed twice over.
    for r in range(2):
        for k in range(6):
            x, y = x0 + 3 + k * 5, y0 + 23 + r * 5
            p.rect(x, y, 3, 3, tone('paper', 1))
            p.set(x, y, tone('paper', 2))
    p.rect(x0 + 17, y0 + 22, 5, 5, tone('red', 2))
    p.rect(x0 + 18, y0 + 23, 3, 3, tone('red', 3))
    p.outline()
    # Rings of wire along the top.
    for k in range(5):
        x = x0 + 4 + k * 6
        p.rect(x, y0 - 3, 2, 6, tone('steel', 3))
        p.rect(x + 1, y0 - 3, 1, 6, tone('steel', 1))
        p.set(x, y0 - 3, tone('steel', 4))
    # The face: two holes with light in them and a torn mouth.
    for s in (-1, 1):
        ex = cx + s * 7
        p.ellipse(ex, y0 + 13, 4, 4, tone('ink', 0))
        p.line(ex - s * 4, y0 + 10, ex + s * 4, y0 + 8, tone('ink', 0), 2)
        p.rect(ex - 1 - (s < 0), y0 + 12, 3, 3, tone(*eye))
        p.set(ex, y0 + 13, tone('fire', 4))
    for i in range(-5, 6):
        p.rect(cx + i, y0 + 18 + (i % 2), 1, 2, tone('ink', 0))
    # Hands.
    q = Pix(56, 66)
    for s in (-1, 1):
        lift = round(math.sin(t * TAU + s) * 2)
        hx, hy = cx + s * 21, y0 + 25 + lift
        q.line(cx + s * 16, y0 + 20, hx, hy, tone(ramp, 2 if s < 0 else 1), 3)
        q.ellipse(hx + 1, hy + 2, 3, 3, [tone('bone', 1), tone('bone', 2),
                                         tone('bone', 3)])
        for k in (-2, 1, 3):
            q.rect(hx + k, hy + 4, 1, 4, tone('bone', 3))
    q.outline()
    p.paste(q, 0, 0)
    return p


# Small things -------------------------------------------------------------------------

def ticket(f):
    p = Pix(12, 12)
    a = f / 4 * math.pi
    c, s = math.cos(a), math.sin(a)
    for i in range(-3, 4):
        for j in range(-1, 2):
            k = tone('red', 2) if i == 1 else tone('paper', 3 if j < 1 else 2)
            p.set(6 + i * c - j * s, 6 + i * s + j * c, k)
    return p.outline()


GLYPHS = {
    '0': 'xxx x.x x.x x.x xxx', '1': '.x. xx. .x. .x. xxx',
    '2': 'xxx ..x xxx x.. xxx', '3': 'xxx ..x xxx ..x xxx',
    '4': 'x.x x.x xxx ..x ..x', '5': 'xxx x.. xxx ..x xxx',
    '6': 'xxx x.. xxx x.x xxx', '7': 'xxx ..x ..x .x. .x.',
    '8': 'xxx x.x xxx x.x xxx', '9': 'xxx x.x xxx ..x xxx',
    '+': '... .x. xxx .x. ...',
}


def digit(ch):
    p = Pix(5, 7)
    for j, row in enumerate(GLYPHS[ch].split()):
        for i, c in enumerate(row):
            if c == 'x':
                p.set(1 + i, 1 + j, tone('gold', 4 if j < 2 else 3))
    return p.outline(corners=True)


def build():
    s = {
        'board': (board(), (0, 0)),
        'floor': (floor(), (0, 0)),
        'wall': (wall(), (0, 0)),
        'rock': (rock(), (0, 0)),
        'rack_0': (rack(1), (13, 36)),
        'rack_1': (rack(5), (13, 36)),
        'rack_2': (rack(9, 28), (13, 30)),
        'coil': (coil(), (11, 13)),
        'chip': (chip(), (12, 9)),
        'gate': ([gate(f) for f in range(6)], (21, 44)),
        'gate_shut': (gate(0, False), (21, 44)),
        'desk': ([desk(f) for f in range(4)], (28, 61)),
        'desk_dark': (desk(0, True), (28, 61)),
        'duplicate': ([duplicate(f) for f in range(4)], (14, 24)),
        'copy': ([duplicate(f, True) for f in range(4)], (14, 24)),
        'late': ([late(f) for f in range(4)], (14, 23)),
        'overbook': ([overbook(f) for f in range(4)], (22, 38)),
        'boss_a': ([booking(f, 'violet', ('fire', 3)) for f in range(6)],
                   (28, 62)),
        'boss_b': ([booking(f, 'pink', ('glow', 2)) for f in range(6)],
                   (28, 62)),
        'ticket': ([ticket(f) for f in range(4)], (6, 6)),
        'digits': [digit(c) for c in GLYPHS],
    }
    for lv in range(3):
        s[f'plinth_{lv}'] = (plinth(lv), (16, 6 + PLINTH[lv]))
        for who in ('lea', 'marc', 'amira'):
            for pose in ('idle', 'act'):
                s[f'{who}_{lv}_{pose}'] = (
                    [guide(who, lv, pose, i) for i in range(4)], (22, 41))
    return s


if __name__ == '__main__':
    s = build()
    if len(sys.argv) > 1:
        small, row, w = [], [], 0
        for k, v in s.items():
            if k == 'board':
                continue
            v = v[0] if isinstance(v, tuple) else v
            for f in (v if isinstance(v, list) else [v]):
                if w + f.w > 440:
                    small.append(row)
                    row, w = [], 0
                row.append(f)
                w += f.w + 4
        contact(sys.argv[1], small + [row], scale=4)
        contact(sys.argv[1].replace('.png', '_board.png'), [[s['board'][0]]],
                scale=4)
    else:
        save_atlas('synapse', s, tiles={'board', 'floor', 'wall', 'rock',
                                        'chip'})
