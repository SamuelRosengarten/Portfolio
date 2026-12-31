"""The road across Canada: five kinds of country, each a sky and two ranges
that wrap round, and everything that stands by the road or drives on it.

    python tools/pixel/canada.py [contact sheet.png]
"""

import math
import sys

from kit import LINE, Pix, contact, rgb, rnd, save_atlas, tone

W = 384
TAU = 2 * math.pi


def mix(a, b, k):
    return tuple(round(a[i] + (b[i] - a[i]) * k) for i in range(3)) + (255,)


def sky(stops, seed, clouds=None, sun=None, stars=False, aurora=False):
    """Bands of colour, dithered into one another a row at a time."""
    h = 120
    p = Pix(W, h)
    stops = [rgb(c) for c in stops]
    n = len(stops) - 1
    for y in range(h):
        f = y / (h - 1) * n
        k = min(n - 1, int(f))
        t = f - k
        for x in range(W):
            d = ((x % 2) * 2 + (y % 2) * 3 - (x % 2) * (y % 2) * 4 + .5) / 4
            # Five steps between each pair of colours.
            s = min(5, int(t * 5 + d * .9)) / 5
            p.px[x, y] = mix(stops[k], stops[k + 1], s)
    g = rnd(seed)
    if stars:
        for _ in range(110):
            x, y = g.randrange(W), g.randrange(88)
            p.set(x, y, tone('snow', g.choice([2, 3, 4])))
            if g.random() < .12:
                for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    p.set((x + a) % W, y + b, tone('snow', 0))
    if aurora:
        for band, (c0, c1, base, amp) in enumerate((
                ('#1f7a5c', '#5ff0a8', 46, 12), ('#35408f', '#8f7bf0', 34, 9))):
            for x in range(W):
                a = x / W * TAU
                y0 = base + math.sin(a * 2 + band) * amp \
                    + math.sin(a * 5 + band * 2) * 4
                tall = 26 + math.sin(a * 7 + band) * 8 + math.sin(a * 17) * 5
                for j in range(int(tall)):
                    k = 1 - j / tall
                    if (x + int(y0 - j)) % 2 and k < .55:
                        continue
                    if k < .22 and (x // 2 + j) % 2:
                        continue
                    y = int(y0 - j)
                    p.set(x, y, mix(p.get(x, y), mix(rgb(c0), rgb(c1), k),
                                    .25 + .6 * k))
    if sun:
        x, y, r, c = sun
        for k, m in ((r * 2.1, .16), (r * 1.55, .3)):
            for j in range(int(-k), int(k) + 1):
                for i in range(int(-k), int(k) + 1):
                    if i * i + j * j < k * k and (i + j) % 2 == 0:
                        q = p.get((x + i) % W, y + j)
                        if q[3]:
                            p.set((x + i) % W, y + j, mix(q, rgb(c), m * 1.6))
        p.ellipse(x, y, r, r, rgb(c))
        p.ellipse(x - 1, y - 1, r * .72, r * .72, tone('fire', 4))
    if clouds:
        light, dark = (rgb(c) for c in clouds)
        for _ in range(9):
            x, y = g.randrange(W), g.randint(10, 78)
            w = g.randint(16, 42) * (0.6 + y / 120)
            puffs = [(g.uniform(-w / 2, w / 2), g.uniform(3, 7))
                     for _ in range(6)]
            for px, r in puffs:
                for j in range(-8, 3):
                    for i in range(-12, 13):
                        if (i / (r * 1.7)) ** 2 + (j / r) ** 2 < 1 and j <= 1:
                            up = j < -r * .15
                            p.set((x + px + i) % W, y + j,
                                  light if up else dark)
    return p


def ridge(seed, h, rough, base, amp, harmonics=6):
    """A skyline that meets itself at the edges."""
    g = rnd(seed)
    ph = [(g.random() * TAU, g.uniform(.5, 1)) for _ in range(harmonics)]
    out = []
    for x in range(W):
        v = 0
        for k, (p, a) in enumerate(ph):
            v += math.sin(x / W * TAU * (k * 2 + 2) + p) * a / (k * rough + 1)
        out.append(base + v * amp)
    return out


def mountains(ramp, seed, snow=True, h=64, base=26, amp=13):
    """Peaks lit from the left, with snow down their gullies."""
    p = Pix(W, h)
    g = rnd(seed)
    peaks = sorted((g.randrange(W), g.uniform(.45, 1)) for _ in range(13))
    top = []
    who = []
    for x in range(W):
        best, k = 0, 0
        for i, (a, s) in enumerate(peaks):
            d = min(abs(x - a), W - abs(x - a))
            v = s * (h - 6) - d * (1.05 + .25 * (i % 3))
            v += math.sin(x * .9 + i) * 1.2 + math.sin(x * .37 + i * 2) * 1.6
            if v > best:
                best, k = v, i
        top.append(max(best, 6 + math.sin(x / W * TAU * 6) * 2))
        who.append(k)
    c = [rgb(v) if isinstance(v, str) else v for v in ramp]
    for x in range(W):
        a, s = peaks[who[x]]
        side = (x - a + W // 2) % W - W // 2
        t = top[x]
        for j in range(int(t)):
            y = h - 1 - j
            up = j / (s * h)
            face = side + math.sin(j * .55 + who[x]) * 2.4 + (j % 3) - 1
            k = 2 if face < 0 else 1
            if (x + j * 2) % 9 == 0:
                k -= 1
            if snow and up > .52 + .09 * math.sin(x * .8) + .05 * (x % 3):
                k = 4 if face < 0 else 3
            p.set(x, y, c[max(0, k)])
    return p


def hills(ramp, seed, h=44, base=22, amp=9, trees=None, rows=None):
    p = Pix(W, h)
    c = [rgb(v) if isinstance(v, str) else v for v in ramp]
    g = rnd(seed)
    line = ridge(seed, h, .8, base, amp)
    for x in range(W):
        up = line[(x - 2) % W] < line[x]
        for j in range(int(line[x])):
            y = h - 1 - j
            deep = line[x] - j
            k = 3 if deep < 2 else 2 if deep < 8 + (x % 5) else 1
            if not up and deep < 5:
                k -= 1
            if rows and int(deep + math.sin(x * .06) * 3) % 5 == 0:
                k -= 1
            p.set(x, y, c[max(0, k)])
    if trees:
        t = [rgb(v) if isinstance(v, str) else v for v in trees]
        for _ in range(130):
            x = g.randrange(W)
            y = h - line[x] + g.randint(0, 12)
            s = g.randint(4, 9)
            col = t[g.randrange(len(t))]
            dark = mix(col, rgb('#141a30'), .4)
            for j in range(s):
                half = j * .42
                for i in range(-3, 4):
                    if abs(i) <= half:
                        p.set((x + i) % W, y - s + j + 2,
                              col if i <= 0 else dark)
    return p


LANDS = {
    # sky, clouds, sun, far range, near hills
    'rockies': (
        sky(['#3f7fd0', '#69a9e6', '#a5d2f0', '#dcecec'], 1,
            ('#ffffff', '#c4dcee')),
        mountains(['#38507e', '#4d6c9a', '#7b9cc0', '#c0d6e6', '#f4fafa'], 4),
        hills(['#1d4a48', '#27614c', '#357a4e', '#58964f'], 3,
              trees=['#1f5a48', '#2c7050', '#3f8347'])),
    'prairies': (
        sky(['#4a6fc4', '#8a96d6', '#f0b48c', '#fbd98a'], 2,
            ('#ffe9c8', '#e8a88c'), (286, 88, 13, '#ffe08a')),
        hills(['#8a6a5e', '#a88258', '#c49a58', '#dcb462'], 8, h=30, base=13,
              amp=3),
        hills(['#a8772c', '#c4912f', '#dfb040', '#f3cd5e'], 5, h=26, base=13,
              amp=4, rows=True)),
    'shield': (
        sky(['#4166b8', '#7ba0dc', '#c4c8dc', '#f3dcc0'], 3,
            ('#fff4e4', '#d8c4cc')),
        hills(['#4c5a86', '#5e6e98', '#7886a8', '#909cb8'], 11, h=40, base=22,
              amp=10),
        hills(['#5a3034', '#7c3f34', '#a4552f', '#c97a35'], 9,
              trees=['#c43c43', '#ea7c3c', '#f0b03c', '#3f8347', '#a4442f'])),
    'maritimes': (
        sky(['#3a88c4', '#6cb6de', '#a8dcea', '#e4f4ec'], 4,
            ('#ffffff', '#bfdfe8')),
        None,
        hills(['#1f5a52', '#2d7556', '#4c9458', '#86b65c'], 14, h=38, base=17,
              amp=8, trees=['#2a6a50', '#35805a'])),
    'north': (
        sky(['#0c1030', '#141c48', '#22346a', '#3c5c8c'], 5, stars=True,
            aurora=True),
        mountains(['#1c2a50', '#27396a', '#3f5a8c', '#7fa0c4', '#cfe2ee'], 9),
        hills(['#33507c', '#5476a0', '#8fb0cc', '#d6e8f0'], 2,
              trees=['#1c3a4c', '#24485a', '#8fb0cc'])),
}


def sea():
    """The Atlantic where the far hills would be, with an island or two."""
    p = Pix(W, 34)
    for y in range(34):
        for x in range(W):
            k = 2 if y < 6 else 1
            if (x + y * y * 5) % 37 < 9 - y * .2 and y % 3 == 1:
                k = 3 if y < 16 else 2
            if y == 0:
                k = 4
            p.px[x, y] = tone('blue', k)
    for a, w in ((60, 34), (210, 52), (330, 26)):
        for i in range(w):
            h = math.sin(i / w * math.pi) * 9 + math.sin(i * .9) * 1
            for j in range(int(h)):
                p.set((a + i) % W, 6 - j, tone('teal', 2 if j > h - 3 else 1))
    return p


# By the road ------------------------------------------------------------------

def spruce(snow=False, seed=1):
    p = Pix(48, 78)
    p.rect(22, 66, 5, 10, tone('wood', 1))
    p.rect(22, 66, 2, 10, tone('wood', 2))
    g = rnd(seed)
    for tier in range(6):
        y0 = 4 + tier * 10
        half = 5 + tier * 3.2
        for j in range(17):
            w = half * (j / 16) ** .85
            for i in range(-24, 24):
                if abs(i + .5) > w + (g.random() < .3):
                    continue
                k = 3 if i < -w * .35 else 2 if i < w * .3 else 1
                if j > 13:
                    k -= 1
                c = tone('green', k)
                if snow and j < 9 - abs(i) * .15 + 2 and i < w * .55 \
                        and (j > 1 or tier == 0):
                    c = tone('snow', 3 if i < 0 else 2)
                p.set(24 + i, y0 + j, c)
    return p.outline()


def maple(ramp, seed):
    p = Pix(64, 76)
    p.rect(29, 48, 6, 26, tone('wood', 2))
    p.rect(33, 48, 2, 26, tone('wood', 1))
    p.line(31, 52, 20, 40, tone('wood', 1), 2)
    p.line(33, 52, 44, 40, tone('wood', 1), 2)
    g = rnd(seed)
    blobs = [(32, 22, 16), (18, 32, 12), (46, 32, 12), (24, 14, 11),
             (41, 15, 11), (32, 38, 14)]
    for x, y, r in blobs:
        p.ellipse(x, y, r, r * .85, ramp[:3])
    for _ in range(150):
        x, y, r = g.choice(blobs)
        a, d = g.random() * TAU, math.sqrt(g.random()) * r
        i, j = x + math.cos(a) * d, y + math.sin(a) * d * .85
        lit = (32 - i) * .02 + (26 - j) * .03 + g.random() * .6
        c = ramp[max(0, min(4, int(1.6 + lit * 2.4)))]
        p.rect(i, j, 3, 2, c)
        p.set(i + 1, j - 1, c)
    return p.outline()


def rock(snow=False):
    p = Pix(44, 28)
    p.ellipse(18, 17, 15, 10, [tone('stone', k) for k in range(5)])
    p.ellipse(31, 20, 10, 7, [tone('stone', k) for k in range(4)])
    p.line(12, 12, 18, 20, tone('stone', 1))
    p.line(24, 14, 22, 24, tone('stone', 0))
    if snow:
        p.ellipse(16, 10, 11, 4, tone('snow', 3))
        p.ellipse(31, 15, 7, 2.4, tone('snow', 3))
    return p.outline()


def inukshuk():
    p = Pix(48, 54)

    def slab(x, y, w, h):
        for j in range(h):
            for i in range(w):
                k = 4 if j == 0 else 3 if i < w * .4 else 2
                if j == h - 1:
                    k = 1
                p.set(x + i, y + j, tone('stone', k))
    slab(13, 36, 8, 15)
    slab(27, 36, 8, 15)
    slab(10, 29, 28, 7)
    slab(3, 20, 42, 8)
    slab(16, 12, 16, 8)
    slab(18, 3, 11, 9)
    return p.outline()


def elevator():
    """A prairie grain elevator."""
    p = Pix(56, 92)
    for y in range(26, 90):
        for x in range(8, 48):
            k = 3 if x < 22 else 2 if x < 40 else 1
            if x % 5 == 0:
                k -= 1
            p.set(x, y, tone('red', k))
    for j in range(16):
        w = 10 + j
        for i in range(-w, w):
            p.set(28 + i, 10 + j, tone('steel', 2 if i < 0 else 1))
    p.rect(20, 4, 16, 14, tone('red', 2))
    p.rect(20, 4, 6, 14, tone('red', 3))
    for j in range(5):
        p.rect(18 + j, 3 - j + 1, 20 - 2 * j, 1, tone('steel', 2))
    p.rect(12, 40, 26, 8, tone('paper', 3))
    for i in range(6):
        p.rect(14 + i * 4, 42, 2, 4, tone('red', 1))
    p.rect(20, 72, 14, 18, tone('ink', 1))
    p.rect(20, 72, 14, 1, tone('wood', 3))
    return p.outline()


def bale():
    p = Pix(28, 22)
    p.ellipse(13, 12, 10, 8.5, [tone('gold', 0), tone('gold', 1),
                                tone('gold', 2), tone('gold', 3)])
    for r in (7, 4.4, 2):
        for k in range(26):
            a = k / 26 * TAU
            p.set(12 + math.cos(a) * r, 12 + math.sin(a) * r * .88,
                  tone('gold', 1))
    return p.outline()


def lighthouse():
    p = Pix(44, 96)
    for y in range(24, 90):
        half = 8 + (y - 24) * .10
        band = ((y - 24) // 13) % 2 == 0
        for i in range(-16, 16):
            if abs(i + .5) > half:
                continue
            u = (i + half) / (2 * half)
            k = 3 if u < .3 else 2 if u < .7 else 1
            p.set(22 + i, y, tone('snow' if band else 'red',
                                  k + (1 if band else 0)))
    p.rect(11, 21, 22, 3, tone('steel', 1))
    p.rect(11, 21, 22, 1, tone('steel', 3))
    p.rect(15, 11, 14, 10, tone('fire', 3))
    p.rect(18, 12, 6, 8, tone('fire', 4))
    for x in (15, 21, 28):
        p.rect(x, 11, 1, 10, tone('steel', 1))
    for j in range(7):
        p.rect(14 + j, 10 - j, 16 - 2 * j, 1, tone('red', 2))
    p.rect(18, 76, 8, 14, tone('ink', 1))
    p.rect(20, 40, 4, 6, tone('ink', 1))
    p.rect(10, 89, 24, 4, tone('stone', 2))
    return p.outline()


def house(ramp):
    """A clapboard house from the Newfoundland shore."""
    p = Pix(58, 56)
    for y in range(22, 52):
        for x in range(8, 50):
            k = 3 if x < 24 else 2
            if y % 3 == 0:
                k -= 1
            p.set(x, y, tone(ramp, k))
    for j in range(16):
        p.rect(5 + j, 22 - j, 48 - 2 * j, 1, tone('ink', 2 if j % 3 else 1))
    for x, y in ((13, 27), (37, 27), (13, 39)):
        p.rect(x, y, 8, 8, tone('snow', 4))
        p.rect(x + 1, y + 1, 6, 6, tone('fire', 3))
        p.rect(x + 4, y + 1, 1, 6, tone('snow', 3))
    p.rect(34, 38, 9, 14, tone('wood', 1))
    p.rect(35, 39, 7, 13, tone('wood', 3))
    p.rect(41, 45, 1, 2, tone('gold', 3))
    return p.outline()


def sign():
    """A province sign; its letters are drawn in the game."""
    p = Pix(72, 58)
    p.rect(12, 34, 3, 22, tone('steel', 1))
    p.rect(57, 34, 3, 22, tone('steel', 1))
    p.rect(3, 4, 66, 32, tone('snow', 4))
    p.rect(5, 6, 62, 28, tone('green', 1))
    p.rect(5, 6, 62, 2, tone('green', 2))
    p.grid(31, 11, ['....a....', '..a.a.a..', '.aaaaaaa.', 'aaaaaaaaa',
                    '.aaaaaaa.', '..aaaaa..', '....a....', '....a....'],
           {'a': tone('snow', 4)})
    p.rect(15, 25, 42, 3, tone('snow', 3))
    return p.outline()


def arch():
    """The finish: a banner between two posts."""
    p = Pix(256, 96)
    for x in (6, 242):
        for y in range(10, 94):
            band = (y // 8) % 2
            p.rect(x, y, 8, 1, tone('red' if band else 'snow', 3))
            p.rect(x + 6, y, 2, 1, tone('red' if band else 'snow', 1))
    for y in range(8, 34):
        for x in range(4, 252):
            chk = ((x // 6) + (y // 6)) % 2
            edge = y < 14 or y >= 28
            c = (tone('ink', 0) if chk else tone('snow', 4)) if edge \
                else tone('red', 2)
            p.set(x, y, c)
    for i, (rows) in enumerate((['aaaaa', 'a....', 'aaa..', 'a....', 'a....'],
                                ['aaaaa', '..a..', '..a..', '..a..', 'aaaaa'],
                                ['a...a', 'aa..a', 'a.a.a', 'a..aa', 'a...a'])):
        for j, row in enumerate(rows):
            for k, ch in enumerate(row):
                if ch == 'a':
                    p.rect(92 + i * 28 + k * 4, 15 + j * 2.4, 4, 3,
                           tone('snow', 4))
    return p.outline()


# On the road ---------------------------------------------------------------------

def car(ramp, turn, brake=False, rack=False):
    """A little hatchback from behind, turning left (-1) or right (1)."""
    p = Pix(64, 48)
    x0 = 32 + turn * 2
    c = [tone(ramp, k) for k in range(5)]
    # Wheels.
    for s in (-1, 1):
        x = 32 + s * 17 - 4
        p.rect(x, 33, 8, 11, tone('ink', 0))
        p.rect(x + 1, 34, 3, 9, tone('ink', 2))
    # Lower body.
    for y in range(22, 40):
        half = 21 if y > 24 else 19 + (y - 22) * .7
        for i in range(-24, 24):
            if abs(i + .5) > half:
                continue
            u = (i + half) / (2 * half)
            k = 3 if u < .3 else 2 if u < .8 else 1
            if y < 24:
                k += 1
            if y > 36:
                k -= 1
            p.set(32 + i, y, c[max(0, min(4, k))])
    # The cabin leans into the bend.
    for y in range(7, 23):
        half = 12 + (y - 7) * .42
        sh = turn * (22 - y) * .16
        for i in range(-22, 22):
            if abs(i + .5) > half:
                continue
            u = (i + half) / (2 * half)
            p.set(x0 + i + sh, y, c[3 if u < .3 else 2 if u < .8 else 1])
        if 10 <= y < 21:
            g = half - 3
            for i in range(-20, 20):
                if abs(i + .5) > g:
                    continue
                k = 1 if y < 14 else 2
                if -g + 3 < i + (y - 10) * .7 < -g + 8:
                    k = 4
                p.set(x0 + i + sh, y, tone('blue', k))
    p.rect(x0 - 11 + round(turn * 2.4), 7, 22, 2, c[4])
    if rack:
        p.rect(x0 - 13 + turn * 3, 4, 26, 2, tone('steel', 1))
        p.rect(x0 - 11 + turn * 3, 0, 11, 5, tone('wood', 3))
        p.rect(x0 + 1 + turn * 3, 1, 10, 4, tone('teal', 2))
        p.rect(x0 - 7 + turn * 3, 0, 2, 5, tone('wood', 1))
    # Lamps, plate and bumper.
    for s in (-1, 1):
        x = 32 + s * 17 - 3
        p.rect(x, 26, 6, 4, tone('fire', 1) if brake else tone('red', 2))
        p.rect(x + 1, 27, 3, 2, tone('fire', 3) if brake else tone('red', 3))
    p.rect(26, 27, 12, 6, tone('snow', 4))
    p.rect(28, 29, 8, 2, tone('blue', 1))
    p.rect(12, 34, 40, 3, tone('steel', 2))
    p.rect(12, 34, 40, 1, tone('steel', 3))
    p.rect(20, 38, 4, 3, tone('ink', 1))
    return p.outline()


def plow():
    """The Black-Ice Warden's rig: a great frosted plough, from behind."""
    p = Pix(96, 88)
    for s in (-1, 1):
        x = 48 + s * 30 - 7
        p.rect(x, 62, 14, 20, tone('ink', 0))
        p.rect(x + 2, 64, 5, 16, tone('ink', 2))
    for y in range(26, 72):
        half = 36 if y > 34 else 30 + (y - 26) * .7
        for i in range(-38, 38):
            if abs(i + .5) > half:
                continue
            u = (i + half) / (2 * half)
            k = 3 if u < .25 else 2 if u < .8 else 1
            if y in (27, 48, 70):
                k += 1
            p.set(48 + i, y, tone('ice', k))
    for y in range(6, 28):
        half = 20 + (y - 6) * .3
        for i in range(-30, 30):
            if abs(i + .5) > half:
                continue
            p.set(48 + i, y, tone('ice', 2 if i < 4 else 1))
    p.rect(32, 11, 32, 13, tone('ink', 0))
    # Two cold eyes in the cab.
    for x in (39, 53):
        p.rect(x, 15, 5, 4, tone('glow', 2))
        p.rect(x + 1, 16, 2, 2, tone('glow', 4))
    # Icicles, a beacon and the salt chute that throws ice.
    g = rnd(3)
    for x in range(13, 84, 4):
        h = g.randint(3, 11)
        for j in range(h):
            p.rect(x, 72 + j, 2 if j < h * .5 else 1, 1, tone('ice', 4))
    p.rect(44, 1, 8, 5, tone('glow', 2))
    p.rect(46, 2, 3, 2, tone('glow', 4))
    p.rect(38, 50, 20, 16, tone('steel', 1))
    p.rect(40, 52, 16, 12, tone('ink', 0))
    p.rect(41, 60, 14, 4, tone('ice', 3))
    for x in (16, 74):
        p.rect(x, 40, 7, 5, tone('red', 2))
        p.rect(x + 1, 41, 4, 3, tone('red', 3))
    for i in range(12):
        x = 12 + i * 6
        p.rect(x, 25 if i in (0, 11) else 24 - (i % 2), 5, 3, tone('snow', 4))
    return p.outline()


def moose(f):
    p = Pix(64, 60)
    d, m, l = tone('wood', 0), tone('wood', 1), tone('wood', 2)
    s = [0, 2, 0, -2][f]
    for x, k in ((18, s), (24, -s), (40, -s), (45, s)):
        p.rect(x, 36, 4, 18, m if k >= 0 else d)
        p.rect(x + k * .5, 46, 3, 10, tone('bone', 1))
        p.rect(x + k * .5, 55, 4, 2, tone('ink', 0))
    p.ellipse(32, 30, 17, 10, [d, m, l, tone('wood', 3)])
    p.ellipse(44, 25, 9, 9, [d, m, l, tone('wood', 3)])
    p.line(48, 24, 54, 18, l, 5)
    p.ellipse(56, 18, 5, 4.4, [d, m, l])
    p.ellipse(60, 21, 3.4, 3, [m, l, tone('wood', 3)])
    p.rect(56, 24, 2, 5, d)
    p.set(56, 16, LINE)
    # Broad antlers, one palm either side of the head.
    p.grid(38, 2, ['b.b.b..........b.b.b', 'bbb.bb........bb.bbb',
                   '.bbbbbb......bbbbbb.', '..aabbbb....bbbbaa..',
                   '....aabbb..bbbaa....', '.......aabbaa.......',
                   '.........aa.........'],
           {'a': tone('bone', 1), 'b': tone('bone', 3)})
    return p.outline()


def cone():
    p = Pix(22, 26)
    for j in range(18):
        half = 1.5 + j * .36
        for i in range(-8, 9):
            if abs(i) > half:
                continue
            band = 5 <= j < 8 or 11 <= j < 14
            c = tone('snow', 4 if i < 0 else 2) if band else \
                tone('red', 3 if i < 1 else 2)
            p.set(10 + i, 3 + j, c)
    p.rect(2, 21, 18, 3, tone('red', 2))
    p.rect(2, 21, 18, 1, tone('red', 3))
    return p.outline()


def camera(f):
    p = Pix(30, 30)
    y = 7 + [0, 1, 2, 1][f]
    p.rect(4, y + 3, 22, 14, tone('ink', 2))
    p.rect(4, y + 3, 22, 4, tone('steel', 3))
    p.rect(9, y, 9, 3, tone('steel', 2))
    p.ellipse(15, y + 10.5, 6, 6, tone('steel', 3))
    p.ellipse(15, y + 10.5, 4.6, 4.6, [tone('blue', 0), tone('blue', 1),
                                       tone('blue', 3), tone('blue', 4)])
    p.rect(22, y + 4, 2, 2, tone('fire', 3))
    return p.outline(tone('gold', 3)).outline()


def syrup(f):
    """A tin of maple syrup: a burst of speed."""
    p = Pix(26, 32)
    y = 4 + [0, 1, 2, 1][f]
    for j in range(20):
        for i in range(16):
            u = i / 16
            k = 3 if .1 < u < .35 else 2 if u < .75 else 1
            p.set(5 + i, y + 3 + j, tone('red', k))
    p.rect(5, y + 3, 16, 2, tone('steel', 3))
    p.rect(5, y + 21, 16, 2, tone('steel', 2))
    p.rect(8, y, 10, 3, tone('steel', 2))
    p.rect(6, y + 8, 14, 10, tone('paper', 3))
    p.grid(8, y + 9, ['....a....', '..a.a.a..', '.aaaaaaa.', 'aaaaaaaaa',
                      '.aaaaaaa.', '..aaaaa..', '....a....'],
           {'a': tone('red', 2)})
    return p.outline(tone('gold', 3)).outline()


def ice():
    p = Pix(64, 18)
    p.ellipse(31, 8, 28, 7, tone('ice', 3))
    p.ellipse(29, 8, 23, 5, tone('ice', 2))
    p.line(16, 8, 30, 6, tone('ice', 4))
    p.line(34, 11, 46, 9, tone('ice', 4))
    p.line(24, 10, 30, 12, tone('ice', 1))
    return p


def build():
    s = {}
    for k, (a, far, near) in LANDS.items():
        s[f'{k}_sky'] = (a, (0, 0))
        s[f'{k}_far'] = (far or sea(), (0, 0))
        s[f'{k}_near'] = (near, (0, 0))
    red = [tone('red', k) for k in range(5)]
    gold = [tone('gold', k) for k in range(5)]
    fall = [rgb(c) for c in ('#7a2f2c', '#b04a2c', '#dc7430', '#f0a03c',
                             '#f8cc64')]
    green = [tone('green', k) for k in range(5)]
    foot = lambda p: (p, (p.w // 2, p.h - 3))
    s |= {
        'spruce_0': foot(spruce()),
        'spruce_snow': foot(spruce(True, 2)),
        'maple_red': foot(maple(red, 1)),
        'maple_gold': foot(maple(gold, 2)),
        'maple_orange': foot(maple(fall, 3)),
        'maple_green': foot(maple(green, 4)),
        'rock': foot(rock()),
        'rock_snow': foot(rock(True)),
        'inukshuk': foot(inukshuk()),
        'elevator': foot(elevator()),
        'bale': foot(bale()),
        'lighthouse': foot(lighthouse()),
        'house_red': foot(house('red')),
        'house_blue': foot(house('blue')),
        'house_gold': foot(house('gold')),
        'sign': foot(sign()),
        'arch': foot(arch()),
        'plow': foot(plow()),
        'cone': foot(cone()),
        'ice': (ice(), (32, 9)),
    }
    f4 = lambda fn: [fn(i) for i in range(4)]
    s['moose'] = (f4(moose), (32, 57))
    s['camera'] = (f4(camera), (15, 28))
    s['syrup'] = (f4(syrup), (13, 30))
    s['car'] = ([car('red', t, rack=True) for t in (-1, 0, 1)]
                + [car('red', 0, True, True)], (32, 44))
    for r in ('blue', 'teal', 'gold', 'violet', 'green'):
        s[f'car_{r}'] = ([car(r, t) for t in (-1, 0, 1)], (32, 44))
    return s


if __name__ == '__main__':
    s = build()
    if len(sys.argv) > 1:
        rows, row, w = [], [], 0
        for k, v in s.items():
            v = v[0]
            for f in (v[:4] if isinstance(v, list) else [v]):
                if w + f.w > 780:
                    rows.append(row)
                    row, w = [], 0
                row.append(f)
                w += f.w + 4
        contact(sys.argv[1], rows + [row], scale=2)
    else:
        save_atlas('canada', s, tiles={k for k in s if k.endswith(
            ('_sky', '_far', '_near'))})
