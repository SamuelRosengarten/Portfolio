"""Shared Centuries, the platformer: the archivist, the tiles and furniture
of four eras, and the Paradox Wraith, packed into `centuries.webp`; the
skies and landscapes behind them go into `centuries_back.webp`.

    python tools/pixel/centuries.py [folder for contact sheets]
"""

import math
import os
import sys

from kit import CLEAR, LINE, RAMP, Pix, contact, rgb, rnd, save_atlas, tone

TAU = 2 * math.pi

# The stones of each era, dark to light, quieter than the things on them.
for _k, _v in {
    'mud':   ['#3d2433', '#5f3a3c', '#85553f', '#ab7650', '#d6a469', '#f0cd8e'],
    'lime':  ['#3b3a4e', '#5d5a64', '#847d78', '#aba08c', '#d1c6a4', '#efe7c6'],
    'brick': ['#38203c', '#5a3048', '#80484c', '#a86853', '#cf9264', '#ecc088'],
    'quay':  ['#23263f', '#363c56', '#4c546c', '#667086', '#8894a0', '#bcc6c2'],
    'void':  ['#170f30', '#2a1c4e', '#41306e', '#5e4a94', '#8a74bc', '#bba8dd'],
}.items():
    RAMP[_k] = [rgb(c) for c in _v]
STONE = ['mud', 'lime', 'brick', 'quay', 'void']


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


# The archivist -------------------------------------------------------------------

SIZE, MID, FOOT = 40, 20, 35

HEAD = ['....sSSSS.....',
        '...sSSSSSS....',
        '...sSSSSSS....',
        '...rrRRRRr....',
        '.sssSSSSSSSSs.',
        '...hhhhtuv....',
        '..hhhHtuvv....',
        '..hhhtuvkv....',
        '..hhHtuvkvv...',
        '...hHtuuvv....',
        '....httuu.....']
HEAD_HURT = HEAD[:7] + ['..hhhtukvk....',
                        '..hhHtuvkvv...'] + HEAD[9:]


def archivist(step=None, bob=0, crouch=0, lean=0, scarf=0.0, blow=0, arm=0,
              face=HEAD, lift=None, up=False):
    """One frame, facing right. [step] is how far round the stride is, or
    None to stand; [blow] lifts the scarf's tail; [arm] swings the arms;
    [lift] tucks the feet up by that much, left and right."""
    k = {'s': tone('sand', 3), 'S': tone('sand', 4), 'r': tone('red', 1),
         'R': tone('red', 2), 'h': tone('hair', 0), 'H': tone('hair', 1),
         't': tone('skin', 1), 'u': tone('skin', 2), 'v': tone('skin', 3),
         'k': LINE}
    p = Pix(SIZE, SIZE)
    hip = FOOT - 6 + crouch + bob
    x = MID
    # Legs, the far one darker.
    for side, dark in ((1, 1), (0, 0)):
        if step is None:
            fx, fy = (2, 0) if side else (-2, 0)
            if lift:
                fy = -lift[side]
                fx += (2, -1)[side]
        else:
            a = step + math.pi * side
            fx = math.sin(a) * 5.5
            fy = -max(0, math.cos(a)) * 3.4
        c = tone('wood', 1 - dark)
        fx, fy = round(fx), round(fy)
        p.line(x - 1 + lean // 2, hip, x - 1 + fx, FOOT - 2 + fy, c, 3)
        p.rect(x - 2 + fx, FOOT - 2 + fy, 5, 2, tone('earth', 2 - dark))
        p.rect(x - 2 + fx, FOOT - 1 + fy, 5, 1, tone('earth', 1 - dark))
    top = hip - 8
    x += lean
    # The far arm.
    p.line(x + 1, top + 2, x + 2 - round(arm * 4), top + 6, tone('blue', 1), 2)
    # The coat, flaring a little at the hem.
    for j in range(9):
        half = 3 + (1 if j > 6 else 0)
        for i in range(-half, half + 1):
            c = 3 if i < -1 else 2 if i < 2 else 1
            if j == 8:
                c -= 1
            p.set(x + i - (1 if j > 6 and step is not None else 0), top + j,
                  tone('blue', c))
    p.rect(x - 3, top + 5, 7, 1, tone('wood', 1))
    p.set(x + 1, top + 5, tone('gold', 3))
    # The satchel and its strap, a scroll sticking out.
    p.line(x + 2, top, x - 3, top + 5, tone('wood', 2))
    p.rect(x - 6, top + 5, 5, 4, tone('wood', 2))
    p.rect(x - 6, top + 5, 5, 1, tone('wood', 4))
    p.rect(x - 6, top + 2, 2, 3, tone('paper', 3))
    p.set(x - 5, top + 2, tone('paper', 1))
    # The near arm.
    if up:
        p.line(x, top + 2, x + 3, top - 5, tone('blue', 3), 2)
        p.rect(x + 3, top - 7, 2, 2, tone('skin', 3))
    else:
        hx = x + round(arm * 5)
        hy = top + 7 - round(abs(arm) * 2)
        p.line(x - 1, top + 2, hx, hy, tone('blue', 3), 2)
        p.rect(hx, hy, 2, 2, tone('skin', 3))
    head = Pix(SIZE, SIZE)
    head.grid(x - 6, top - 11, face, k)
    p.outline()
    p.paste(head.outline(), 0, 0)
    # The scarf over all of it, its tail in the wind.
    s = Pix(SIZE, SIZE)
    s.rect(x - 3, top - 1, 7, 2, tone('red', 3))
    s.rect(x - 3, top, 7, 1, tone('red', 2))
    n = 8 if blow or step is not None else 5
    for i in range(n):
        y = top + math.sin(scarf + i * .9) * (.5 + i * .16) \
            + i * (.75 if not blow and step is None else .18) - blow * i * .5
        s.set(x - 4 - i, y, tone('red', 3))
        s.set(x - 4 - i, y + 1, tone('red', 2 if i < n - 1 else 1))
    p.paste(s.outline(), 0, 0)
    return p


def archivists():
    pivot = (MID, FOOT)
    run = [archivist(step=TAU * i / 8, bob=(0, -1, -1, 0)[i % 4], lean=1,
                     scarf=i * TAU / 8, arm=-math.sin(TAU * i / 8))
           for i in range(8)]
    idle = [archivist(crouch=(0, 0, 1, 1)[i], scarf=i * TAU / 4)
            for i in range(4)]
    return {
        'hero_idle': (idle, pivot),
        'hero_run': (run, pivot),
        'hero_jump': ([archivist(crouch=-1, scarf=i * 3, blow=-1, arm=.8,
                                 lift=(0, 3)) for i in range(2)], pivot),
        'hero_fall': ([archivist(scarf=i * 3, blow=2, arm=-.8, lift=(3, 1))
                       for i in range(2)], pivot),
        'hero_land': ([archivist(crouch=3, scarf=0, arm=.5),
                       archivist(crouch=2, scarf=1, arm=.2)], pivot),
        'hero_dash': ([archivist(step=1.9, lean=3, crouch=2, scarf=i * 2.6,
                                 arm=-1) for i in range(2)], pivot),
        'hero_hurt': (archivist(crouch=1, lean=-2, blow=1, arm=.9,
                                face=HEAD_HURT, lift=(2, 4)), pivot),
        'hero_cheer': ([archivist(crouch=(1, 0, -1, 0)[i], scarf=i * 1.6,
                                  up=True) for i in range(4)], pivot),
    }


# The things in the way, and the things worth finding -----------------------------

def moth(f):
    """A moth folded out of a page."""
    p = Pix(24, 20)
    up = (5, 2, -2, 1)[f]
    for side in (-1, 1):
        for i in range(8):
            y = 9 - up * i / 6
            tall = 7 - abs(i - 3) * .9
            for j in range(int(tall)):
                c = 3 if side < 0 else 2
                if j == int(tall) - 1 or i == 7:
                    c = 1
                if j == 2 and i % 3 != 2:
                    c = 1 if side < 0 else 0
                p.set(12 + side * (i + 1) - (side < 0), y + j - 2,
                      tone('paper', c))
    p.rect(11, 7, 2, 8, tone('wood', 1))
    p.rect(11, 7, 1, 8, tone('wood', 2))
    p.set(10, 5, tone('wood', 1))
    p.set(13, 5, tone('wood', 1))
    p.set(11, 8, tone('red', 3))
    return p.outline()


def ink(f):
    """A blot that has crept off its page."""
    p = Pix(24, 18)
    s = (0, 1, 2, 1)[f]
    w, h = 8 + s * .6, 9 - s
    for y in range(int(16 - h), 17):
        t = (16 - y) / h
        half = w * math.sqrt(max(0, 1 - t * t * .96))
        for i in range(-12, 13):
            if abs(i) > half:
                continue
            u = i / max(1, half)
            c = 3 if u < -.2 and t > .45 else 2 if u < .3 and t > .2 else 1
            p.set(12 + i, y, tone('ink', c) if c < 3 else tone('violet', 1))
    p.rect(8, 16 - h + 2, 3, 1, tone('violet', 3))
    p.set(7, 16 - h + 3, tone('violet', 3))
    for x in (11, 15):
        p.rect(x, 16 - h + 4, 2, 3, tone('snow', 3))
        p.set(x, 16 - h + 5, LINE)
    p.set(3 - s % 2, 16, tone('ink', 1))
    p.set(21 + s % 2, 16, tone('ink', 1))
    return p.outline()


def page(f):
    p = Pix(18, 20)
    half = (6, 5, 2, 1, 2, 5)[f]
    for j in range(13):
        for i in range(-half, half):
            c = 3 if i < half - 2 else 2
            if j == 12 or i == half - 1:
                c = 1
            if half > 2 and j in (3, 5, 7, 9) and -half < i < half - 2:
                c = 1 if (i * 7 + j * 3) % 5 else 3
            p.set(9 + i, 3 + j, tone('paper', c))
    if half > 4:
        p.rect(9 - half + 1, 4, 2, 2, tone('red', 3))
        p.set(9 + half - 1, 3, CLEAR)
        p.set(9 + half - 2, 4, tone('paper', 0))
    return p.outline()


def clock(f):
    """A pocket clock, tumbling: the hands turn, its light stays."""
    p = Pix(20, 20)
    p.ellipse(10, 10, 8, 8, [tone('gold', i) for i in (0, 1, 2, 3)])
    p.ellipse(10, 10, 5.6, 5.6, tone('paper', 3))
    p.ellipse(10.8, 11, 4.4, 4.4, tone('paper', 2))
    for k in range(4):
        a = k * TAU / 4
        p.set(10 + math.cos(a) * 5, 10 + math.sin(a) * 5, tone('wood', 1))
    a = f * TAU / 8
    p.line(10, 10, 10 + math.cos(a) * 4, 10 + math.sin(a) * 4, tone('ink', 1))
    p.line(10, 10, 10 + math.cos(-a * 2) * 2.6, 10 + math.sin(-a * 2) * 2.6,
           tone('red', 2))
    p.set(10 + math.cos(a) * 8, 10 + math.sin(a) * 8, tone('gold', 4))
    return p.outline()


def spikes():
    p = Pix(16, 14)
    for i, h in enumerate((9, 11, 8, 10)):
        x = i * 4
        for j in range(h):
            w = max(1, round((j + 1) / h * 3.4))
            for q in range(w):
                c = 4 if q == 0 and j < h - 2 else 2 if q < w - 1 else 1
                p.set(x + 2 - w // 2 + q, 13 - h + j, tone('steel', c))
    p.rect(0, 12, 16, 2, tone('steel', 0))
    p.rect(0, 12, 16, 1, tone('steel', 1))
    return p.outline()


# Lanterns ----------------------------------------------------------------------

def lick(p, x, y, f, h, w):
    """A flame standing on (x, y), frame [f] of 4."""
    a = f / 4 * TAU
    tall = h + math.sin(a)
    for j in range(int(tall)):
        k = j / tall
        half = (1 - k) ** .7 * w
        sway = math.sin(a + j * .8) * k * 1.3
        for i in range(-5, 6):
            if abs(i) <= half:
                c = 4 if abs(i) < half * .5 and k < .5 else \
                    3 if k < .75 else 2
                p.set(x + i + sway, y - j, tone('fire', c))


def lantern(f):
    """A checkpoint: a post with a glass lamp. [f] is a frame, or None while
    it is dark."""
    p = Pix(20, 38)
    p.rect(9, 15, 2, 19, tone('wood', 2))
    p.rect(10, 15, 1, 19, tone('wood', 1))
    p.rect(6, 34, 8, 2, tone('stone', 2))
    p.rect(6, 34, 8, 1, tone('stone', 3))
    p.rect(5, 3, 10, 2, tone('gold', 2))
    p.rect(5, 3, 7, 1, tone('gold', 3))
    p.rect(8, 1, 4, 2, tone('gold', 1))
    p.rect(5, 14, 10, 2, tone('gold', 1))
    p.rect(5, 14, 7, 1, tone('gold', 2))
    p.rect(6, 5, 8, 9, tone('ink', 1) if f is None else tone('fire', 1))
    if f is None:
        p.rect(7, 6, 1, 5, tone('ink', 3))
        p.rect(9, 11, 2, 3, tone('bone', 1))
    p.rect(5, 5, 1, 9, tone('gold', 2))
    p.rect(14, 5, 1, 9, tone('gold', 1))
    p.outline()
    if f is not None:
        lick(p, 9.5, 13, f, 8, 3)
    return p


def great(f):
    """The lantern a claim lights: a tall brass lamp on a stepped foot."""
    p = Pix(44, 78)
    for j, w in ((70, 26), (71, 28), (72, 28), (73, 30), (74, 30)):
        for i in range(w):
            p.set(22 - w // 2 + i, j, tone('stone', 3 if j in (70, 73) else
                                           2 if i < w * .6 else 1))
    for j in range(44, 70):
        half = 3 if 48 < j < 66 else 5
        for i in range(-half, half):
            c = 3 if i < -half + 2 else 2 if i < half - 2 else 1
            p.set(22 + i, j, tone('gold', c))
    # The lamp: six panes under a pointed roof.
    for j in range(12):
        half = 3 + j * 1.05
        for i in range(-int(half), int(half) + 1):
            c = 3 if i < -half * .3 else 2 if i < half * .4 else 1
            p.set(22 + i, 6 + j, tone('gold', c))
    p.rect(21, 1, 2, 5, tone('gold', 3))
    p.ellipse(22, 3, 2, 2, [tone('gold', i) for i in (1, 2, 3, 4)])
    p.rect(8, 18, 28, 2, tone('gold', 1))
    p.rect(9, 20, 26, 22, tone('ink', 1) if f is None else tone('fire', 1))
    p.rect(8, 42, 28, 3, tone('gold', 2))
    p.rect(8, 42, 18, 1, tone('gold', 4))
    if f is not None:
        for j in range(20):
            for i in range(24):
                d = math.hypot((i - 11.5) / 13, (j - 11) / 13)
                if d < .85:
                    p.set(10 + i, 21 + j, tone('fire', 2))
        lick(p, 21.5, 41, f, 18, 6.5)
    else:
        p.rect(20, 34, 4, 8, tone('bone', 1))
        for q in range(6):
            p.set(12 + q, 30 - q, tone('ink', 3))
    for x in (8, 17, 26, 35):
        p.rect(x, 20, 1, 22, tone('gold', 2 if x < 20 else 1))
    return p.outline()


# What to stand on ---------------------------------------------------------------

def stones(ramp, seed, quiet=0):
    """Squared blocks in courses, 64 pixels without a seam."""
    n = 64
    g = rnd(seed)
    p = Pix(n, n)
    for row in range(8):
        y = row * 8
        x = (row % 2) * 7 + g.randint(0, 3)
        end = x + n
        while x < end:
            w = min(g.choice([10, 12, 14, 16]), end - x)
            if end - x - w < 6:
                w = end - x
            t = g.choice([1, 2, 2, 2, 3]) - quiet
            for j in range(8):
                for i in range(w):
                    c = t
                    if j == 7 or i == w - 1:
                        c = 0
                    elif j == 0 or i == 0:
                        c = t + 1
                    elif j == 6:
                        c = t - 1
                    elif g.random() < .06:
                        c = t - 1
                    p.set((x + i) % n, y + j, tone(ramp, max(0, c)))
            if g.random() < .16:
                q = x + g.randint(3, max(3, w - 4))
                for j in range(1, 6):
                    p.set(q % n, y + j, tone(ramp, 0))
                    q += g.choice([-1, 0, 1])
            x += w
    return p


def cobbles(ramp, seed):
    p = Pix(64, 64)
    g = rnd(seed)
    p.rect(0, 0, 64, 64, tone(ramp, 0))
    for row in range(8):
        x = (row % 2) * 5
        while x < 64 + (row % 2) * 5:
            w = 10 if x < 54 + (row % 2) * 5 else 64 + (row % 2) * 5 - x
            t = g.choice([1, 2, 2, 2])
            for j in range(7):
                for i in range(w - 1):
                    if (j in (0, 6)) and i in (0, w - 2):
                        continue
                    c = t + 1 if j == 0 or i == 0 and j < 5 else \
                        t - 1 if j == 6 or i == w - 2 else t
                    p.set((x + i) % 64, row * 8 + j, tone(ramp, max(0, c)))
            x += w
    return p


def cap(era, seed):
    """The walked-on edge along the top of the ground: 64 by 20, the ground's
    own line at row 6 and a little growth above it."""
    p = Pix(64, 20)
    g = rnd(seed)
    r = STONE[era]
    if era == 0:
        # Blown sand, running down between the stones.
        for x in range(64):
            d = 3 + round(1.4 * math.sin(x / 64 * TAU * 3)
                          + 1.2 * math.sin(x / 64 * TAU * 7 + 1))
            for j in range(d + 2):
                c = 4 if j < 2 else 3 if j < d else 2
                p.set(x, 6 + j, tone('sand', c))
            if g.random() < .12:
                p.set(x, 7 + g.randint(0, 2), tone('sand', 3))
    elif era == 1:
        for x in range(64):
            d = 3 + round(1.2 * math.sin(x / 64 * TAU * 4)
                          + 1.5 * math.sin(x / 64 * TAU * 9 + 2))
            for j in range(max(2, d) + 2):
                c = 4 if j == 0 else 3 if j < 2 else 2 if j < d else 1
                p.set(x, 6 + j, tone('green', c))
            if g.random() < .42:
                h = g.randint(1, 4)
                for j in range(h):
                    p.set(x, 5 - j, tone('green', 3 if j < h - 1 else 4))
            if g.random() < .06:
                p.set(x, 4, tone(g.choice(['red', 'snow', 'gold']), 3))
    elif era == 2:
        # A course of glazed tiles.
        p.rect(0, 6, 64, 2, tone(r, 5))
        p.rect(0, 8, 64, 1, tone(r, 3))
        for x in range(64):
            for j in range(6):
                k = x % 8
                d = abs(k - 3.5) + abs(j - 2.5)
                c = tone('teal', 3) if d < 1.6 else \
                    tone('blue', 2) if d < 3.2 else tone('blue', 1)
                if d >= 4.6:
                    c = tone('gold', 3)
                p.set(x, 9 + j, c)
        p.rect(0, 15, 64, 1, tone(r, 1))
    elif era == 3:
        # Planks over the quay stones.
        for i in range(8):
            t = g.choice([2, 3, 3])
            p.rect(i * 8, 6, 8, 5, tone('wood', t))
            p.rect(i * 8, 6, 8, 1, tone('wood', t + 1))
            p.rect(i * 8 + 7, 6, 1, 5, tone('wood', 0))
            p.rect(i * 8, 10, 8, 1, tone('wood', 1))
            p.set(i * 8 + 1, 8, tone('steel', 3))
            if i % 4 == 1:
                p.rect(i * 8 + 2, 11, 4, 7, tone('wood', 1))
                p.rect(i * 8 + 2, 11, 1, 7, tone('wood', 2))
    else:
        p.rect(0, 6, 64, 2, tone(r, 5))
        p.rect(0, 8, 64, 3, tone(r, 3))
        p.rect(0, 11, 64, 1, tone(r, 0))
        for x in range(0, 64, 8):
            p.rect(x + 3, 8, 2, 2, tone('gold', 3))
            p.set(x + 7, 9, tone(r, 1))
    return p


def side(era, right):
    """The end of a run of ground: a dark line, and light on the left."""
    p = Pix(16, 16)
    r = STONE[era]
    if right:
        p.rect(15, 0, 1, 16, tone(r, 0))
        p.rect(13, 0, 2, 16, tone(r, 1))
    else:
        p.rect(0, 0, 1, 16, tone(r, 0))
        p.rect(1, 0, 1, 16, tone(r, 5))
        p.rect(2, 0, 1, 16, tone(r, 4))
    return p


def ledge(era):
    """A one-way ledge, 48 wide: left end, middle, right end."""
    p = Pix(48, 14)
    r = STONE[era] if era != 3 else 'wood'
    lit = 5 if era != 3 else 4
    for x in range(1, 47):
        p.set(x, 1, tone(r, lit))
        for j in range(2, 7):
            c = 3 if j < 5 else 2
            if x % 16 == 15:
                c = 1
            p.set(x, j, tone(r, c))
        p.set(x, 7, tone(r, 1))
    for x, s in ((4, 1), (43, -1)):
        for j in range(5):
            p.rect(x if s > 0 else x - 4 + j, 8 + j, 5 - j, 1, tone(r, 2))
    trim = ('red', 'green', 'teal', 'gold', 'gold')[era]
    p.rect(1, 3, 46, 1, tone(trim, 2))
    for x in range(3, 46, 4):
        p.set(x, 3, tone(trim, 3))
    p.outline()
    return p


def crumble(era, f):
    p = Pix(18, 16)
    r = STONE[era]
    for j in range(11):
        for i in range(14):
            c = 5 if j == 0 else 4 if i == 0 or j == 1 else 2 if \
                (j > 8 or i > 11) else 3
            p.set(2 + i, 2 + j, tone(r, c))
    g = rnd(5 + era)
    for k in range(2 + f * 2):
        x, y = 4 + (k * 5) % 11, 3
        for _ in range(4 + f * 2):
            if y < 13:
                p.set(x, y, tone(r, 0))
            x = max(3, min(14, x + g.choice([-1, 0, 1])))
            y += 1
    for k in range(f * 3):
        p.set(2 + g.randrange(14), 12 - (k % 2), CLEAR)
    return p.outline()


def awning(f):
    """A market awning, stretched on two poles. 1 is pressed, 2 springs."""
    p = Pix(56, 34)
    top = 12
    for x in (7, 47):
        p.rect(x, top + 2, 2, 19, tone('wood', 3))
        p.rect(x + 1, top + 2, 1, 19, tone('wood', 1))
    sag = (1.5, 6, -5)[f]
    for i in range(48):
        u = i / 47 * 2 - 1
        y = top + round(sag * (1 - u * u))
        c = 'red' if (i // 6) % 2 == 0 else 'paper'
        for j in range(5):
            t = (4 if c == 'red' else 3) if j == 0 else 3 if j < 3 else 2
            p.set(4 + i, y + j, tone(c, t))
        if (i % 6) not in (0, 5):
            p.set(4 + i, y + 5, tone(c, 2))
        if (i % 6) in (2, 3):
            p.set(4 + i, y + 6, tone(c, 1))
    return p.outline()


def lift():
    """A platform on ropes: planks bound in brass."""
    p = Pix(54, 16)
    for i in range(50):
        c = 4 if i % 10 < 8 else 1
        p.set(2 + i, 2, tone('wood', c))
        for j in range(3, 8):
            t = 3 if j < 5 else 2
            p.set(2 + i, j, tone('wood', t if i % 10 < 9 else 1))
    for x in (2, 24, 47):
        p.rect(x, 2, 5, 6, tone('gold', 2))
        p.rect(x, 2, 5, 1, tone('gold', 4))
        p.rect(x + 4, 3, 1, 5, tone('gold', 1))
    return p.outline()


def boat():
    """A harbour lighter: flat deck, round belly."""
    p = Pix(60, 24)
    for i in range(48):
        p.set(6 + i, 4, tone('wood', 4 if i % 8 < 7 else 2))
        p.set(6 + i, 5, tone('wood', 3 if i % 8 < 7 else 1))
    for j in range(13):
        half = 28 - (j / 13) ** 2.2 * 14
        for i in range(-int(half), int(half)):
            c = 3 if j < 2 else 2 if j < 8 else 1
            if j == 3:
                p.set(30 + i, 6 + j, tone('red', 2 if i < 8 else 1))
                continue
            if j % 4 == 1:
                c -= 1
            p.set(30 + i, 6 + j, tone('wood', max(0, c - (i > 14))))
    p.rect(2, 3, 4, 5, tone('wood', 3))
    p.rect(54, 3, 4, 5, tone('wood', 2))
    p.set(3, 3, tone('gold', 3))
    p.set(56, 3, tone('gold', 3))
    return p.outline()


def tilt(f):
    """A slab on a pivot, [f] steps of slope down to the right."""
    p = Pix(72, 44)
    for i in range(-32, 32):
        y = 14 + round(i * f * .06)
        for j in range(9):
            c = 5 if j == 0 else 3 if j < 5 else 2 if j < 8 else 0
            if abs(i) > 29:
                c = min(5, c + 1)
            p.set(36 + i, y + j, tone('void', c))
        if i % 8 in (2, 3, 4):
            p.set(36 + i, y + 3, tone('gold', 3))
        if i % 8 == 3:
            p.set(36 + i, y + 2, tone('gold', 4))
            p.set(36 + i, y + 4, tone('gold', 2))
    p.ellipse(36, 22, 5, 5, [tone('gold', i) for i in (0, 1, 2, 3)])
    p.ellipse(36, 22, 2, 2, tone('ink', 1))
    return p.outline()


def plinth(era):
    """Three tiles tall: a capital to land on, a plate for its label."""
    p = Pix(56, 54)
    r = STONE[era]
    for j in range(8, 48):
        for i in range(-15, 15):
            u = (i + 15) / 30
            c = 3 if .08 < u < .35 else 2 if u < .7 else 1
            if i % 5 == 0:
                c -= 1
            p.set(28 + i, j, tone(r, c))
    for j, w in ((3, 46), (4, 46), (5, 44), (6, 40), (7, 34), (46, 34),
                 (47, 38), (48, 40), (49, 40), (50, 40)):
        for i in range(w):
            u = i / w
            c = 5 if j in (3, 46) else 4 if u < .3 else 3 if u < .75 else 2
            if j in (7, 50):
                c = 1
            p.set(28 - w // 2 + i, j, tone(r, c))
    # The plate.
    p.rect(3, 12, 50, 14, tone('gold', 1))
    p.rect(3, 12, 50, 1, tone('gold', 3))
    p.rect(4, 13, 48, 12, tone('ink', 0))
    return p.outline()


def tablet():
    """The sealed claim: a slab broad enough to read from."""
    w, h = 208, 64
    p = Pix(w, h)
    g = rnd(8)
    for y in range(3, h - 3):
        for x in range(3, w - 3):
            corner = min(x - 3, w - 4 - x) + min(y - 3, h - 4 - y)
            if corner < 2:
                continue
            c = 2
            if y < 6 or x < 6:
                c = 4
            elif y > h - 8 or x > w - 8:
                c = 1
            elif 8 < x < w - 9 and 8 < y < h - 11:
                c = 0
            p.set(x, y, tone('lime', c) if c else tone('ink', 1))
    p.rect(8, 8, w - 16, 1, tone('ink', 0))
    p.rect(8, 8, 1, h - 18, tone('ink', 0))
    for x in range(12, w - 12, 6):
        p.rect(x, h - 9, 3, 1, tone('gold', 2))
    for x, y in ((6, 6), (w - 8, 6), (6, h - 9), (w - 8, h - 9)):
        p.rect(x, y, 3, 3, tone('gold', 3))
        p.set(x, y, tone('gold', 4))
    for _ in range(5):
        x, y = g.choice([4, w - 6]), g.randint(12, h - 16)
        for _ in range(4):
            p.set(x, y, tone('lime', 0))
            x += g.choice([-1, 0, 1])
            y += 1
    return p.outline()


def gate():
    """The slab in a doorway: four tiles of carved stone, an open book."""
    p = Pix(24, 66)
    for y in range(1, 65):
        for x in range(2, 22):
            c = 4 if x == 2 or y == 1 else 1 if x > 19 or y > 62 else 2
            if y % 16 == 0:
                c = 1
            p.set(x, y, tone('steel', c if c < 4 else 3))
    p.rect(4, 4, 16, 1, tone('gold', 2))
    p.rect(4, 60, 16, 1, tone('gold', 2))
    p.grid(5, 25, ['..YY...YY.....',
                   '.YyyY.YyyY....',
                   'YyyyyYyyyyY...',
                   'YygyyYyygyY...',
                   'YyyyyYyyyyY...',
                   'YygyyYyygyY...',
                   'YyyyyYyyyyY...',
                   '.YYYYgYYYY....',
                   '.....g........'],
           {'Y': tone('gold', 3), 'y': tone('paper', 3), 'g': tone('gold', 1)})
    return p.outline()


# Scenery ------------------------------------------------------------------------

def palm():
    p = Pix(64, 78)
    for j in range(52):
        x = 30 + math.sin(j / 52 * 1.5) * 5
        c = 3 if j % 4 < 2 else 2
        p.rect(x, 74 - j, 4 if j < 6 else 3, 1, tone('earth', c))
        p.set(x + 3, 74 - j, tone('earth', 1))
    for a, n, t in ((200, 24, 1), (340, 24, 1), (225, 22, 2), (315, 22, 2),
                    (180, 21, 2), (0, 21, 2), (250, 17, 3), (290, 17, 3)):
        r = math.radians(a)
        for i in range(n):
            x = 36 + math.cos(r) * i
            y = 21 + math.sin(r) * i * .8 + (i / n) ** 2 * 15
            for j in range(3 + (i % 2) * 2):
                if i > 2:
                    p.set(x - math.copysign(j * .4, math.cos(r)), y + j,
                          tone('green', t if j else t + 1))
            p.set(x, y, tone('green', min(4, t + 1)))
    for x, y in ((33, 24), (37, 25), (35, 27)):
        p.rect(x, y, 2, 3, tone('gold', 1))
        p.set(x, y, tone('gold', 2))
    return p.outline()


def bush(w, h, trunk, leaf, seed, fruit=None, crown=.62):
    """A tree: a knotted trunk and leaves in rounded masses."""
    p = Pix(w, h)
    g = rnd(seed)
    base = h - 3
    top = h * crown
    for side in (-1, 0, 1):
        for j in range(int(h - top) + 6):
            k = j / (h - top + 6)
            x = w / 2 + side * (k ** 1.4) * w * .2 \
                + math.sin(j * .5 + side) * 1.1
            t = 3 if (j + side) % 5 else 1
            p.rect(x - 2 + k, base - j, max(1, 4 - k * 2.6), 1,
                   tone(trunk, t - (side > 0)))
    blobs = sorted(((w * (.22 + .56 * g.random()),
                     h * (.16 + (crown - .22) * g.random()),
                     w * (.13 + .08 * g.random())) for _ in range(13)),
                   key=lambda b: b[1], reverse=True)
    for cx, cy, r in blobs:
        for y in range(int(cy - r), int(cy + r) + 1):
            for x in range(int(cx - r - 1), int(cx + r) + 2):
                nx, ny = (x - cx) / r, (y - cy) / r * 1.2
                d = nx * nx + ny * ny + g.random() * .22
                if d > 1:
                    continue
                lit = -nx * .5 - ny * .8
                c = 3 if lit > .45 else 2 if lit > -.15 else 1
                if g.random() < .08:
                    c += 1
                p.set(x, y, tone(leaf, c))
    if fruit:
        for _ in range(9):
            x, y = w * (.2 + .6 * g.random()), h * (.16 + .34 * g.random())
            if p.get(x, y)[3]:
                p.rect(x, y, 2, 2, tone(fruit, 2))
                p.set(x, y, tone(fruit, 3))
    return p.outline()


def cypress():
    p = Pix(24, 74)
    g = rnd(3)
    p.rect(11, 64, 3, 7, tone('wood', 1))
    for y in range(3, 66):
        k = (y - 3) / 63
        half = 8.5 * math.sin(min(1, k * 1.25) * math.pi * .55) * \
            (1 if k < .86 else 1 - (k - .86) * 3)
        for i in range(-10, 11):
            if abs(i) > half + g.random() * .9 - .4:
                continue
            c = 2 if i < -half * .2 else 1
            if (y + i * 2) % 7 == 0:
                c += 1
            p.set(12 + i, y, tone('green', c))
    return p.outline()


def scroll(p, x, y, dim=0):
    """A rolled scroll seen from its end, five pixels across."""
    p.rect(x + 1, y, 3, 5, tone('paper', 2 - dim))
    p.rect(x, y + 1, 5, 3, tone('paper', 2 - dim))
    p.rect(x + 1, y, 2, 1, tone('paper', 3 - dim))
    p.rect(x + 1, y + 4, 3, 1, tone('paper', max(0, 1 - dim)))
    p.set(x + 2, y + 2, tone('wood', 1))
    p.set(x + 3, y + 2, tone('wood', 2))


def rack(kind):
    """A bookcase of its age: clay tablets, scrolls, books or a cabinet."""
    p = Pix(48, 46)
    g = rnd(20 + kind)
    frame = ('mud', 'lime', 'wood', 'wood')[kind]
    hi = 5 if kind < 2 else 4
    p.rect(3, 3, 42, 41, tone(frame, hi - 2))
    p.rect(3, 3, 42, 2, tone(frame, hi))
    p.rect(3, 3, 2, 41, tone(frame, hi - 1))
    p.rect(43, 5, 2, 39, tone(frame, 1))
    for s in range(3):
        y = 7 + s * 12
        p.rect(6, y, 36, 10, tone('ink', 0))
        p.rect(6, y, 36, 1, LINE)
        x = 7
        while x < 40:
            if kind == 0:
                w, h = g.choice([5, 6, 7]), g.randint(5, 8)
                if x + w > 42:
                    break
                p.rect(x, y + 10 - h, w, h, tone('earth', 3))
                p.rect(x, y + 10 - h, w, 1, tone('earth', 4))
                p.rect(x + w - 1, y + 10 - h, 1, h, tone('earth', 2))
                for q in range(2, h - 1, 2):
                    for i in range(1, w - 1):
                        if g.random() < .7:
                            p.set(x + i, y + 10 - h + q, tone('earth', 1))
                x += w + g.choice([0, 1, 1, 3])
            elif kind == 1:
                if g.random() < .85:
                    scroll(p, x, y + 5)
                    if g.random() < .55:
                        scroll(p, x, y)
                x += 6
            else:
                w = g.choice([2, 3, 3, 4])
                h = g.randint(6, 9)
                if x + w > 42:
                    break
                if g.random() < .1:
                    x += 3
                    continue
                r = g.choice(['red', 'blue', 'green', 'teal', 'gold',
                              'violet', 'crimson'])
                p.rect(x, y + 10 - h, w, h, tone(r, 2))
                p.rect(x, y + 10 - h, 1, h, tone(r, 3))
                p.rect(x + w - 1, y + 10 - h, 1, h, tone(r, 1))
                p.rect(x, y + 12 - h, w, 1, tone('gold', 3))
                x += w
        p.rect(4, y + 10, 40, 2, tone(frame, hi - 1))
        p.rect(4, y + 11, 40, 1, tone(frame, 1))
    return p.outline()


def arch(era):
    """A doorway left standing, with nothing behind it but the view."""
    w, h = 72, 76
    p = Pix(w, h)
    r = STONE[era]
    g = rnd(era + 40)
    cx, spring = w / 2, 34
    for y in range(4, h - 2):
        for x in range(4, w - 4):
            i = x - cx + .5
            if era == 0:
                # Stepped mudbrick.
                open_ = abs(i) < 19 - max(0, (spring - y) // 4 * 4)
            elif era == 1:
                open_ = abs(i) < 19 and (y > spring or
                                         i * i + (y - spring) ** 2 < 361)
            else:
                # A pointed arch: two arcs that meet.
                q = abs(i) + 9
                open_ = abs(i) < 19 and (y > spring or
                                         q * q + (y - spring) ** 2 < 784)
            if open_ and y > 12:
                continue
            # The break: more is left on one side than the other.
            if y < 10 + 5 * math.sin(x * .21 + era) + (x / w) * 14 * (era == 1):
                continue
            c = 3
            row = y // 7
            if y % 7 == 0 or (x + row * 6) % 13 == 0:
                c = 1
            elif y % 7 == 1:
                c = 4
            elif g.random() < .08:
                c = 2
            if x > cx + 24:
                c -= 1
            p.set(x, y, tone(r, c))
    for x0 in (4, w - 18):
        p.rect(x0 - 1, spring + 1, 16, 3, tone(r, 5))
        p.rect(x0 - 1, spring + 3, 16, 1, tone(r, 1))
        if era == 2:
            for q in range(4):
                p.rect(x0 + 1 + q * 3, spring + 6, 2, 3, tone('teal', 3))
                p.rect(x0 + 1 + q * 3, spring + 8, 2, 1, tone('blue', 2))
    return p.outline()


def column(era):
    p = Pix(28, 70)
    r = STONE[era]
    slim = era == 2
    half = 5 if slim else 7
    for y in range(9, 62):
        for i in range(-half, half):
            u = (i + half) / (2 * half)
            c = 4 if .1 < u < .3 else 3 if u < .6 else 2 if u < .85 else 1
            if not slim and era and i % 3 == 0:
                c -= 1
            p.set(14 + i, y, tone(r, c))
        if era == 0 and y % 9 == 0:
            p.rect(14 - half, y, 2 * half, 1, tone(r, 1))
    for y, w in ((3, 22), (4, 22), (5, 20), (6, 18), (7, 16), (8, 14),
                 (61, 16), (62, 18), (63, 20), (64, 22), (65, 22), (66, 22)):
        for i in range(w):
            u = i / w
            p.set(14 - w // 2 + i, y, tone(r, 5 if y in (3, 61) else
                                           4 if u < .35 else 3 if u < .75
                                           else 2))
    if slim:
        for y in (12, 56):
            p.rect(9, y, 10, 2, tone('teal', 3))
            p.rect(9, y + 1, 10, 1, tone('blue', 2))
    if era == 1:
        # Broken short: it has stood a while.
        for x in range(28):
            for y in range(int(12 + 4 * math.sin(x * .8))):
                p.set(x, y, CLEAR)
    return p.outline()


def pots(era):
    """What was left standing about: jars, or a barrel."""
    p = Pix(32, 28)
    ramp = ('earth', 'bone', 'blue', 'wood')[era]
    if era == 3:
        for y in range(6, 26):
            half = 8 + (1.6 if 10 < y < 22 else 0)
            for i in range(-int(half), int(half)):
                c = 3 if i < -3 else 2 if i < 4 else 1
                if i % 4 == 0:
                    c -= 1
                if y in (10, 11, 20, 21):
                    p.set(16 + i, y, tone('steel', c))
                else:
                    p.set(16 + i, y, tone('wood', c))
        p.rect(9, 6, 14, 1, tone('wood', 4))
        return p.outline()
    for cx, s in ((11, 1.0), (22, .72)):
        tall = 20 * s
        for j in range(int(tall)):
            k = j / tall
            half = (3 if k < .18 else 3 + 5.6 * math.sin((k - .1) * 3.1)) * s
            for i in range(-int(half), int(half) + 1):
                u = i / max(1, half)
                c = 3 if u < -.25 else 2 if u < .45 else 1
                if .42 < k < .56:
                    c = min(3, c + 1) if (i + j) % 3 else 0
                p.set(cx + i, 25 - tall + j, tone(ramp, c))
        p.rect(cx - 3 * s, 25 - tall, 6 * s, 1, tone(ramp, 0))
    return p.outline()


def crates():
    p = Pix(56, 44)
    for x, y, s in ((4, 22, 20), (25, 22, 20), (13, 3, 19)):
        for j in range(s):
            for i in range(s):
                rim = min(i, j, s - 1 - i, s - 1 - j) < 2
                c = 3 if rim else 2
                if not rim and i % 4 == 0:
                    c = 1
                if abs(i - j) < 2 and not rim:
                    c = 3
                if j == 0 or i == 0:
                    c = 4
                if j == s - 1 or i == s - 1:
                    c = 1
                p.set(x + i, y + j, tone('wood', c))
        p.rect(x + s // 2 - 2, y + s // 2 - 2, 5, 4, tone('paper', 2))
    # A coil of rope.
    for k in range(3):
        p.rect(46, 38 - k * 2, 8, 2, tone('sand', 3 if k % 2 else 2))
    return p.outline()


def lamp(f):
    """A brass lamp on a chain, hung from above."""
    p = Pix(20, 32)
    for y in range(0, 12):
        p.set(10, y, tone('gold', 1 + y % 2))
    p.rect(7, 12, 6, 2, tone('gold', 3))
    for j in range(9):
        half = 3 + 3.4 * math.sin((j + 1) / 10 * math.pi)
        for i in range(-int(half), int(half) + 1):
            c = 3 if i < 0 else 2
            if (i + j) % 3 == 0:
                c -= 1
            p.set(10 + i, 14 + j, tone('gold', c))
    p.rect(8, 23, 4, 2, tone('gold', 1))
    p.outline()
    for x, y in ((8, 17), (11, 16), (13, 18), (9, 20), (12, 20), (6, 18)):
        p.set(x, y, tone('fire', 4 if (x + f) % 3 else 3))
        p.set(x, y + 1, tone('fire', 3))
    return p


def tuft(era, k):
    p = Pix(16, 12)
    g = rnd(era * 7 + k)
    if era == 0:
        for i in range(3 + k):
            x, r = 3 + g.randrange(10), g.randint(1, 2)
            p.rect(x, 11 - r, r + 1, r, tone('mud', 3))
            p.set(x, 11 - r, tone('mud', 5))
        for i in range(k * 2):
            p.line(4 + i * 3, 10, 2 + i * 4, 4, tone('sand', 2))
    elif era == 1:
        for i in range(7):
            x = 2 + i * 2
            p.line(x, 11, x + g.randint(-2, 2), 11 - g.randint(3, 8),
                   tone('green', g.choice([1, 2, 3])))
        if k:
            for i in range(3):
                x, y = 3 + i * 4, 3 + g.randrange(4)
                p.rect(x, y, 2, 2, tone(('red', 'violet', 'snow')[k % 3], 3))
    elif era == 2:
        p.rect(5, 8, 7, 3, tone('brick', 3))
        p.rect(4, 7, 9, 1, tone('brick', 5))
        for i in range(4):
            p.line(8, 7, 3 + i * 3, 2 + g.randrange(3), tone('green', 2 + i % 2))
        p.set(5, 3, tone('pink', 3))
        p.set(10, 2, tone('pink', 3))
    elif era == 3:
        for i in range(3):
            p.rect(3, 9 - i * 2, 10, 2, tone('sand', 1 + i % 2))
            p.set(3 + i, 9 - i * 2, tone('sand', 3))
    else:
        for i in range(4):
            x = 2 + i * 3
            p.rect(x, 11 - g.randint(1, 4), 2, 4, tone('void', 3 + i % 2))
    return p


def bay(era):
    """One bay of the reading hall behind a claim: 64 wide, 120 tall, in the
    shade so what stands before it reads."""
    p = Pix(64, 120)
    r = STONE[era]
    g = rnd(era + 70)
    spring = 44
    for y in range(120):
        for x in range(64):
            i = x - 31.5
            if era == 0:
                open_ = abs(i) < 24 - max(0, (spring - y) // 6 * 5)
            elif era == 1:
                open_ = abs(i) < 24 and (y > spring or
                                         i * i + (y - spring) ** 2 < 576)
            elif era == 2:
                q = abs(i) + 10
                open_ = abs(i) < 24 and (y > spring or
                                         q * q + (y - spring) ** 2 < 1156)
            else:
                open_ = abs(i) < 24 and y > 16
            if open_:
                continue
            c = 1
            row = y // 8
            if y % 8 == 0 or (x + row * 7) % 16 == 0:
                c = 0
            elif y % 8 == 1:
                c = 2
            if y < 3:
                c = 3 if y == 0 else 2
            p.set(x, y, tone(r, c))
    # A moulding round the opening, lit from the left.
    q = p.copy()
    for y in range(3, 120):
        for x in range(64):
            if q.get(x, y)[3]:
                if not q.get(x + 1, y)[3] and x < 63:
                    p.set(x, y, tone(r, 3))
                elif not q.get(x - 1, y)[3] and x > 0:
                    p.set(x, y, tone(r, 0))
                elif not q.get(x, y + 1)[3] and y < 119:
                    p.set(x, y, tone(r, 0))
    # Shelves in its lower half, the sky above them.
    for s in range(3):
        y = 72 + s * 16
        p.rect(8, y, 48, 14, tone('ink', 0))
        x = 9
        while x < 53:
            if era == 0:
                w, h = g.choice([6, 7, 8]), g.randint(7, 10)
                a, b = tone('earth', 2), tone('earth', 1)
            elif era == 1:
                w, h = 6, 5
            else:
                w, h = g.choice([3, 4, 5]), g.randint(8, 12)
                n = g.choice(['crimson', 'blue', 'green', 'teal', 'violet',
                              'earth'])
                a, b = tone(n, 2 if n != 'blue' else 1), tone(n, 1)
            if x + w > 56:
                break
            if g.random() < .12:
                x += 4
                continue
            if era == 1:
                if g.random() < .85:
                    scroll(p, x, y + 8, 1)
                    if g.random() < .5:
                        scroll(p, x, y + 3, 1)
            else:
                p.rect(x, y + 14 - h, w - 1, h, b)
                p.rect(x, y + 14 - h, 1, h, a)
                p.rect(x, y + 16 - h, w - 1, 1, a)
            x += w
        p.rect(7, y + 13, 50, 2, tone(r, 2))
        p.rect(7, y + 15, 50, 1, tone(r, 0))
    p.rect(7, 70, 50, 2, tone(r, 3))
    return p


# The Wraith ---------------------------------------------------------------------

GLASS = 96  # inside height; the neck is halfway


def bulb(j):
    """Half the glass's width, [j] rows down. The painter fills it with sand
    by the same rule."""
    u = abs(j - GLASS / 2) / (GLASS / 2)
    if u < .8:
        return 2.5 + 31.5 * math.sin(math.pi / 2 * u / .8) ** 1.25
    return 34 - (u - .8) * 22


def hourglass(front):
    """The back is its dark inside; the front is brass, posts and shine."""
    w, h = 104, 132
    p = Pix(w, h)
    cx, top = w / 2, 18
    if not front:
        for j in range(GLASS):
            half = bulb(j)
            for i in range(-int(half), int(half) + 1):
                u = abs(i) / half
                p.set(cx + i, top + j, tone('ink', 0) if u < .7 else
                      tone('ink', 1))
        return p
    for x, c in ((8, 3), (91, 2)):
        for y in range(16, h - 16):
            t = c - (y % 24 in (0, 1))
            wide = 5 if y % 24 in (10, 11, 12, 13) else 3
            for i in range(wide):
                p.set(x + 1 + i - (wide - 3) // 2, y,
                      tone('gold', max(0, t - (i > 1))))
    for y0, flip in ((3, False), (h - 18, True)):
        for j in range(15):
            q = 14 - j if flip else j
            half = 46 if q < 5 else 42 if q < 9 else 46 - (q - 9) * 1.5
            for i in range(-int(half), int(half)):
                u = (i + half) / (2 * half)
                c = 4 if .12 < u < .24 else 3 if u < .45 else 2 if u < .8 else 1
                if j in (0, 5, 9):
                    c = min(4, c + 1)
                if j in (4, 8, 14):
                    c = max(0, c - 2)
                p.set(cx + i, y0 + j, tone('gold', c))
        for i in range(-3, 4):
            p.ellipse(cx + i * 12, y0 + 7, 2.4, 1.6,
                      tone('violet', 3 if i % 2 else 2))
            p.set(cx + i * 12 - 1, y0 + 6, tone('violet', 4))
    p.outline()
    for j in range(GLASS):
        half = round(bulb(j))
        near = round(bulb(max(0, min(GLASS - 1, j + (1 if j < 48 else -1)))))
        for s in (-1, 1):
            for i in range(max(1, abs(half - near)) + 1):
                p.set(cx + s * (half - i), top + j,
                      tone('ice', 3 if s < 0 else 1))
        if 8 < j < 34 or 62 < j < 84:
            p.set(cx - half + 5, top + j, tone('ice', 4))
            if j % 3:
                p.set(cx - half + 6, top + j, tone('ice', 3))
            p.set(cx + half - 4, top + j, tone('ice', 1))
    return p


def rubble(k):
    """What time has torn loose: arch, column, books, drifting."""
    if k == 0:
        return arch(1)
    if k == 1:
        return column(0)
    return rack(2)


# Small marks for the panels above the stage --------------------------------------

def heart(full):
    p = Pix(13, 12)
    r = 'red' if full else 'ink'
    p.grid(2, 1, ['.rr...rr.', 'rRRr.rRRq', 'RoRRrRRRq', 'RoRRRRRRq',
                  'rRRRRRRrq', '.rRRRRrq.', '..rRRrq..', '...rrq...',
                  '....q....'],
           {'q': tone(r, 1), 'r': tone(r, 2), 'R': tone(r, 3),
            'o': tone('snow', 4) if full else tone(r, 3)})
    return p.outline()


def mark(lit):
    p = Pix(11, 14)
    p.rect(2, 2, 7, 1, tone('gold', 3 if lit else 1))
    p.rect(4, 1, 3, 1, tone('gold', 2 if lit else 0))
    p.rect(2, 11, 7, 1, tone('gold', 3 if lit else 1))
    p.rect(3, 3, 5, 8, tone('fire', 3) if lit else tone('ink', 1))
    if lit:
        p.rect(4, 5, 3, 5, tone('fire', 4))
    return p.outline()


# The backdrops -------------------------------------------------------------------

WIDE = 512
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


class Round(Pix):
    """A strip whose right edge meets its left."""

    def set(self, x, y, c):
        super().set(int(round(x)) % self.w, y, c)

    def get(self, x, y):
        return super().get(int(x) % self.w, y)


def sky(stops):
    """Bands of colour dithered into one another. [stops] are (share of the
    height, colour)."""
    w, h = 64, 256
    p = Pix(w, h)
    stops = [(a, rgb(c)) for a, c in stops]
    steps = 7
    for y in range(h):
        k = y / (h - 1)
        n = max(i for i in range(len(stops) - 1) if stops[i][0] <= k)
        (a, ca), (b, cb) = stops[n], stops[n + 1]
        t = min(1, (k - a) / (b - a)) * steps
        for x in range(w):
            q = int(t) + (1 if t % 1 > (BAYER[y % 4][x % 4] + .5) / 16 else 0)
            p.set(x, y, mix(ca, cb, min(q, steps) / steps))
    return p


def ridge(p, seed, base, amp, tones, haze, rough=5, deep=60):
    """Hills right across the strip, lit on the left of every slope and
    fading into the haze at their feet."""
    g = rnd(seed)
    waves = [(k, g.random() * TAU, 1 / (k ** .85)) for k in
             range(1, rough + 1)] + [(k, g.random() * TAU, .10) for k in
                                     (11, 17, 23)]
    high = [base - amp * sum(a * math.sin(x / p.w * TAU * k + f)
                             for k, f, a in waves) for x in range(p.w)]
    for x in range(p.w):
        slope = high[(x + 3) % p.w] - high[x - 3]
        for y in range(max(0, round(high[x])), p.h):
            d = y - high[x]
            c = 2 if slope < -1.2 else 1 if slope < 1.4 else 0
            if d < 2:
                c = min(len(tones) - 1, c + 1)
            elif d > 7 + 4 * math.sin(x * .11) + BAYER[y % 4][x % 4] * .5:
                c = 1
            t = max(0, min(.85, d / deep))
            t = round(t * 6 + BAYER[y % 4][x % 4] / 16 - .5) / 6
            p.set(x, y, mix(tones[c], haze, max(0, t)))
    return high


def wall(p, x, base, w, h, t, windows=0, g=None, lights=None, roof=True):
    """A plain building: lit face, shaded side."""
    x = int(x)
    dark = max(2, w // 4)
    for j in range(int(h)):
        for i in range(int(w)):
            c = 2 if i < w - dark else 1
            if i == 0 or j == 0 and roof:
                c = 3
            p.set(x + i, base - h + j, t[c])
    for k in range(windows):
        wx = x + 2 + g.randrange(max(1, w - dark - 4))
        wy = base - h + 3 + g.randrange(max(1, int(h) - 7))
        p.rect(wx, wy, 2, 3, t[0])
        if lights is not None and g.random() < .5:
            lights.rect(wx, wy, 2, 3, tone('fire', 3))


def dome(p, cx, base, r, t, neck=3):
    """A plain dome on a drum, with a plain point."""
    wall(p, cx - r + 1, base, 2 * r - 2, neck, t)
    base -= neck
    for y in range(-r, 1):
        for x in range(-r, r + 1):
            if x * x + y * y * .95 > r * r + 1:
                continue
            u = (x + y * -.4) / r
            c = 3 if x < -r * .35 and y > -r * .8 else 2 if u < .45 else 1
            p.set(cx + x, base + y, t[c])
    for j in range(max(2, r // 3)):
        p.set(cx, base - r - 1 - j, t[2])


def tower(p, x, base, w, h, t, cap_=1):
    """A slim tower with a gallery and a small round cap."""
    wall(p, x, base, w, h, t)
    y = base - h
    p.rect(x - 1, y + 5, w + 2, 2, t[3])
    p.rect(x - 1, y + 7, w + 2, 1, t[0])
    p.rect(x + w // 2 - 1, y + 1, 2, 3, t[0])
    if cap_:
        r = max(2, w // 2 + 1)
        for j in range(r + 1):
            half = math.sqrt(max(0, r * r - j * j))
            for i in range(-int(half), int(half) + 1):
                p.set(x + w // 2 + i, y - j, t[3 if i < 0 else 2])
        p.set(x + w // 2, y - r - 1, t[2])


def far_palm(p, x, base, h, t):
    for j in range(h):
        p.set(x + math.sin(j / h * 1.4) * 2.5, base - j, t[1])
        if h > 18:
            p.set(x + 1 + math.sin(j / h * 1.4) * 2.5, base - j, t[0])
    cx, cy = x + 2.5, base - h
    n = max(5, h // 3)
    for a in (-2.9, -2.2, -1.2, -.35, .1, 3.3):
        for i in range(n):
            y = cy + math.sin(a) * i * .7 + (i / n) ** 2 * n * .7
            p.set(cx + math.cos(a) * i, y, t[2 if a < -.9 else 1])
            p.set(cx + math.cos(a) * i, y + 1, t[1 if a < -.9 else 0])


def far_tree(p, x, base, r, t, g):
    p.rect(x, base - r, 2, r, t[0])
    for _ in range(5):
        cx, cy = x + g.uniform(-r, r) * .7, base - r - g.random() * r
        q = r * g.uniform(.5, .75)
        for y in range(int(cy - q), int(cy + q) + 1):
            for i in range(int(cx - q), int(cx + q) + 1):
                d = ((i - cx) ** 2 + ((y - cy) * 1.25) ** 2) / (q * q)
                if d < 1:
                    p.set(i, y, t[2 if (cx - i) * .5 + (cy - y) > q * .2 else
                                  1 if d < .8 else 0])


def far_cypress(p, x, base, h, t):
    for j in range(h):
        half = math.sin(min(1, j / h * 1.2 + .08) * math.pi * .62) * h * .13
        half = half if j < h * .9 else half * .6
        for i in range(-int(half) - 1, int(half) + 1):
            p.set(x + i, base - h + j, t[1 if i < 0 else 0])


def ship(p, x, base, s, t, sails=True):
    """A trading ship at rest: hull, masts, plain sails."""
    for j in range(int(9 * s)):
        half = (22 - (j / (9 * s)) ** 2 * 7) * s
        for i in range(-int(half), int(half)):
            p.set(x + i, base - 9 * s + j, t[2 if j < 2 else 1 if i < 6 else 0])
    p.rect(x - 24 * s, base - 14 * s, 9 * s, 6 * s, t[1])
    p.rect(x - 24 * s, base - 14 * s, 9 * s, 1, t[3])
    p.line(x + 20 * s, base - 9 * s, x + 32 * s, base - 16 * s, t[1])
    for mx, tall in ((-9, 40), (8, 34)):
        p.rect(x + mx * s, base - (9 + tall) * s, max(1, s), tall * s, t[1])
        for k, wide in ((.92, 9), (.52, 12)):
            y = base - (9 + tall * k) * s
            p.rect(x + (mx - wide) * s, y, 2 * wide * s, 1, t[0])
            if sails:
                for j in range(int(tall * .3 * s)):
                    b = math.sin(j / (tall * .3 * s) * math.pi) * 2 * s
                    for i in range(int(2 * wide * s * .9)):
                        p.set(x + (mx - wide * .9) * s + i + b, y + 1 + j,
                              t[3 if i < wide * s else 2])
        p.line(x + mx * s, base - (9 + tall) * s, x + 21 * s, base - 9 * s,
               t[0])


def tones(*c):
    return [rgb(v) for v in c]


def backs():
    """Three strips for each era, far to near, and the lit windows that go
    over the near ones."""
    out = {}

    def strip(name, h, haze):
        p = Round(WIDE, h)
        out[name] = p
        return p, rgb(haze)

    # Dawn over the desert.
    p, z = strip('far0', 84, '#f3c6a0')
    ridge(p, 3, 34, 11, tones('#b7899c', '#c799a0', '#dcaea6', '#efc4b0'), z)
    ridge(p, 9, 52, 8, tones('#b27d8c', '#c78e90', '#dda694', '#f0c0a0'), z)
    p, z = strip('mid0', 96, '#dba37e')
    t = tones('#83566a', '#a06c70', '#c28a78', '#e4b288')
    h = ridge(p, 14, 52, 7, t, z, 3, 90)
    g = rnd(2)
    for x0, n in ((70, 3), (330, 4)):
        # A stepped tower over a town of mudbrick.
        for k in range(n):
            w = 58 - k * 13
            wall(p, x0 - w // 2, 60 - k * 9, w, 10, t)
        for k in range(9):
            w = g.randint(9, 17)
            wall(p, x0 - 70 + k * 15 + g.randint(-3, 3), 64 + g.randint(0, 4),
                 w, g.randint(8, 17), t, 2, g)
    for x in (24, 128, 180, 206, 256, 420, 438, 480):
        far_palm(p, x, h[x] + 6, g.randint(15, 22), t)
    p, z = strip('near0', 104, '#8c5a58')
    t = tones('#4d3350', '#6a4256', '#91595a', '#c4845f')
    h = ridge(p, 27, 58, 9, t, z, 3, 80)
    for x, w, tall in ((52, 34, 24), (92, 22, 34), (300, 40, 22), (346, 24, 31),
                       (376, 30, 18)):
        wall(p, x, h[x] + 12, w, tall + 8, t, 3, g)
        for i in range(0, w, 6):
            p.rect(x + i, h[x] + 4 - tall - 2, 3, 2, t[2])
    for x in (20, 140, 168, 236, 274, 430, 470, 488):
        far_palm(p, x, h[x] + 5, g.randint(26, 40), t)

    # Noon on the terraces.
    p, z = strip('far1', 84, '#d5e6dc')
    ridge(p, 5, 30, 13, tones('#93b4d2', '#a5c3da', '#bcd4e0', '#d3e4e6'), z)
    ridge(p, 6, 54, 8, tones('#8fb3bf', '#a3c3c4', '#bad4c8', '#d4e4d0'), z)
    p, z = strip('mid1', 96, '#c4d8b4')
    t = tones('#6f988c', '#86ac8e', '#a4c396', '#cadba8')
    h = ridge(p, 31, 50, 11, t, z, 3, 90)
    s = tones('#8b9a9c', '#a9b2a6', '#cbcbb2', '#e8e3c6')
    for k in range(17):
        # A walled town along the crown of a hill.
        x = 176 + k * 9
        wall(p, x, h[x % WIDE] + 16, 10, 20 + (k % 4 == 0) * 9, s)
        if k % 2 == 0:
            p.rect(x + 2, h[x % WIDE] - 6 - (k % 4 == 0) * 9, 4, 3, s[2])
    for k in range(10):
        x = 186 + k * 13
        wall(p, x, h[x] - 1, g.randint(8, 13), g.randint(10, 19), s, 2, g)
    for k in range(5):
        for x in range(0, WIDE, 2):
            if 150 < x < 350 and k < 2:
                continue
            p.set(x, h[x] + 12 + k * 9 + math.sin(x * .05 + k) * 2, s[1])
    for x in (12, 30, 44, 96, 120, 372, 392, 440, 462, 490):
        far_cypress(p, x, round(h[x]) + 5, g.randint(16, 24), t)
    p, z = strip('near1', 104, '#5d8a5c')
    t = tones('#33605a', '#4a7d5e', '#6f9f63', '#a5c476')
    h = ridge(p, 44, 58, 8, t, z, 3, 90)
    s = tones('#5c6a68', '#848a7c', '#aeae94', '#d6d2ae')
    for k in range(3):
        for x in range(WIDE):
            y = h[x] + 10 + k * 14 + math.sin(x / WIDE * TAU * 3 + k) * 3
            for j in range(5):
                edge = (x + (j // 3) * 4 + k * 5) % 9 == 0 or j == 4
                p.set(x, y + j, s[0 if edge else 2 if j == 0 else 1])
    for k in range(26):
        x = (k * 41 + g.randint(-8, 8)) % WIDE
        far_tree(p, x, round(h[x]) + 6 + (k % 3) * 14, g.randint(8, 13),
                 tones('#2c5450', '#477559', '#86a878', '#a5c476'), g)

    # Sunset on the river city.
    p, z = strip('far2', 84, '#f0a07c')
    ridge(p, 8, 60, 5, tones('#b8667e', '#c8747c', '#dc8a7c', '#efa482'), z, 3)
    t = tones('#a85c7c', '#ba687e', '#cf7c7e', '#e89a82')
    for k in range(40):
        x = k * 13 + g.randint(-3, 3)
        wall(p, x, 66, g.randint(8, 15), g.randint(8, 24), t)
    for x, r in ((60, 13), (188, 9), (300, 15), (430, 10)):
        dome(p, x, 50, r, t, 5)
    for x, tall in ((34, 48), (90, 44), (214, 40), (268, 52), (334, 52),
                    (468, 42)):
        tower(p, x, 66, 5, tall, t)
    p, z = strip('mid2', 100, '#b4647a')
    t = tones('#663a70', '#804a78', '#a65e7c', '#de8a7c')
    p.rect(0, 74, WIDE, 26, z)
    for k in range(32):
        x = k * 16 + g.randint(-4, 4)
        wall(p, x, 78, g.randint(12, 21), g.randint(14, 36), t, 2, g)
    for x, r in ((108, 17), (250, 12), (392, 20)):
        wall(p, x - r - 4, 78, 2 * r + 8, 28, t)
        dome(p, x, 50, r, t, 5)
    for x, tall in ((74, 66), (140, 58), (286, 62), (352, 70), (430, 70)):
        tower(p, x, 78, 7, tall, t)
    for x in range(0, WIDE, 3):
        for j in range(5):
            if g.random() < .4:
                p.rect(x, 80 + j * 4, g.randint(2, 6), 1,
                       tone('gold', 2) if g.random() < .16 else t[2])
    p, z = strip('near2', 108, '#4b2c60')
    lights = Round(WIDE, 108)
    out['lit2'] = lights
    t = tones('#33214f', '#48295e', '#66386a', '#a65670')
    # An arcade along the water, and a great wheel lifting it.
    p.rect(0, 62, WIDE, 46, t[1])
    p.rect(0, 60, WIDE, 2, t[3])
    p.rect(0, 62, WIDE, 2, t[2])
    for k in range(16):
        x = k * 32
        for j in range(66, 100):
            for i in range(-11, 12):
                q = abs(i) + 5
                if j > 80 or q * q + (j - 80) ** 2 < 256:
                    p.set(x + 16 + i, j, t[0])
        p.rect(x - 1, 64, 2, 40, t[2])
        if k % 2:
            lights.rect(x + 15, 80, 3, 4, tone('fire', 3))
            lights.rect(x + 16, 81, 1, 2, tone('fire', 4))
            p.rect(x + 16, 68, 1, 12, t[2])
    for x, w, tall in ((14, 40, 26), (70, 30, 38), (218, 44, 30),
                       (276, 28, 20), (420, 46, 34)):
        wall(p, x, 60, w, tall, t, 5, g, lights)
    dome(p, 240, 30, 15, t, 4)
    dome(p, 442, 26, 13, t, 4)
    tower(p, 200, 60, 8, 54, t)
    for r in (33, 32, 24):
        for k in range(260):
            a = k / 260 * TAU
            p.set(352 + math.cos(a) * r, 56 + math.sin(a) * r, t[2])
    for k in range(12):
        a = k / 12 * TAU
        p.line(352, 56, 352 + math.cos(a) * 32, 56 + math.sin(a) * 32, t[2])
        p.rect(350 + math.cos(a) * 34, 54 + math.sin(a) * 34, 4, 4, t[3])
    for x in (120, 134, 306, 398, 496):
        far_palm(p, x, 62, g.randint(30, 44), t)

    # The harbour by moonlight.
    p, z = strip('far3', 84, '#7b98b4')
    ridge(p, 12, 38, 8, tones('#51709a', '#6080a6', '#7592b2', '#8fa9c0'), z)
    p.rect(0, 56, WIDE, 28, rgb('#5a789e'))
    p.rect(0, 56, WIDE, 1, rgb('#9db4c6'))
    for _ in range(150):
        y = 58 + int(26 * g.random() ** 1.4)
        p.rect(g.randrange(WIDE), y, g.randint(3, 6 + (y - 56) // 2), 1,
               rgb(g.choice(['#7391b2', '#8aa5be', '#4c6a92'])))
    p, z = strip('mid3', 100, '#3f5a86')
    t = tones('#2b426e', '#375180', '#4c6a96', '#8aa4bf')
    for x, s in ((60, 1.15), (210, .8), (330, 1.3), (462, .9)):
        ship(p, x, 78, s, t)
    p.rect(0, 78, WIDE, 22, t[0])
    for _ in range(170):
        y = 78 + int(22 * g.random())
        p.rect(g.randrange(WIDE), y, g.randint(4, 14), 1,
               t[g.choice([1, 1, 2])])
    p, z = strip('near3', 108, '#1a2450')
    lights = Round(WIDE, 108)
    out['lit3'] = lights
    t = tones('#141c3e', '#1f2b56', '#2e3f72', '#5570a0')
    for x, r, y in ((150, 17, 44), (404, 14, 50)):
        wall(p, x - r - 2, 100, 2 * r + 4, 100 - y, t)
        dome(p, x, y, r, t, 5)
    tower(p, 118, 100, 7, 92, t)
    tower(p, 432, 100, 7, 86, t)
    for k in range(19):
        x = k * 27 + g.randint(-4, 4)
        w, tall = g.randint(24, 34), g.randint(34, 64)
        wall(p, x, 108, w, tall, t, 7, g, lights)
        # Tiled roofs, some pitched, some with an upper room leaning out.
        if k % 3 == 0:
            for j in range(9):
                p.rect(x - 2 + j * 1.6, 108 - tall - j, w + 4 - j * 3.2, 1,
                       t[3 if j == 8 else 2 if j % 2 else 1])
        elif k % 3 == 1:
            p.rect(x + 4, 108 - tall - 9, 5, 9, t[1])
            p.rect(x + 3, 108 - tall - 10, 7, 1, t[3])
        else:
            p.rect(x - 3, 108 - tall + 12, w * .6, 14, t[2])
            p.rect(x - 3, 108 - tall + 11, w * .6, 1, t[3])
            p.rect(x - 3, 108 - tall + 26, w * .6, 1, t[0])
            lights.rect(x + 1, 108 - tall + 16, 3, 5, tone('fire', 3))
            lights.rect(x + 7, 108 - tall + 16, 3, 5, tone('fire', 2))

    # Outside time: what is left, adrift.
    p, z = strip('far4', 84, '#4c2f74')
    ridge(p, 15, 48, 14, tones('#38235e', '#432a6a', '#533678', '#6c4a90'), z)
    p, z = strip('mid4', 100, '#3a2460')
    t = tones('#2a1a4c', '#38245e', '#4b3274', '#7a5ca4')
    for x, y, r in ((70, 52, 32), (250, 40, 22), (400, 58, 38)):
        # Broken clock faces, each as big as a house.
        for q in range(1200):
            a = q / 1200 * TAU
            if math.sin(a * 2 + x) > .86:
                continue
            for w in range(5):
                p.set(x + math.cos(a) * (r - w), y + math.sin(a) * (r - w),
                      t[3 if w == 0 else 2 if w < 3 else 1])
        for k in range(12):
            a = k / 12 * TAU
            p.line(x + math.cos(a) * (r - 6), y + math.sin(a) * (r - 6),
                   x + math.cos(a) * (r - 10), y + math.sin(a) * (r - 10), t[3])
        p.line(x, y, x + r * .5, y - r * .3, t[3], 2)
        p.line(x, y, x - r * .1, y - r * .66, t[3])
    p, z = strip('near4', 108, '#1f1240')
    t = tones('#1c1138', '#281a4a', '#382560', '#604688')
    for x, y, w in ((40, 70, 60), (170, 56, 44), (290, 78, 70), (430, 62, 52)):
        # Islands of floor with a wall or two still on them.
        for i in range(-w // 2, w // 2):
            d = (1 - (abs(i) / (w / 2)) ** 1.6) * w * .42 + g.random() * 3
            for j in range(int(d)):
                p.set(x + i, y + j, t[3 if j == 0 else 2 if j < 3 else
                                      1 if i < 0 else 0])
        wall(p, x - w // 3, y, w // 5, 34, t)
        wall(p, x + w // 7, y, w // 5, 22, t)
        p.rect(x - w // 3, y - 36, w * .62, 4, t[2])
        p.rect(x - w // 3, y - 37, w * .62, 1, t[3])
    return out


def cloud(seed, w=120, h=34):
    """Round heads piled on a flat foot, lit from the upper left."""
    p = Pix(w, h)
    g = rnd(seed)
    foot = h - 6
    puffs = []
    n = w // 11
    for i in range(n):
        u = (i + .5) / n
        r = (h * .16 + h * .30 * math.sin(u * math.pi) ** 1.3
             * g.uniform(.65, 1.15))
        puffs.append((w * (.1 + .8 * u) + g.uniform(-3, 3),
                      foot - r * g.uniform(.5, 1.0), r))
    puffs.sort(key=lambda q: q[1])
    for cx, cy, r in puffs:
        for y in range(h):
            for x in range(w):
                nx, ny = (x - cx) / (r * 1.25), (y - cy) / r
                d = nx * nx + ny * ny
                if d > 1 or y > foot:
                    continue
                lit = -nx * .5 - ny * .8
                c = 4 if lit > .35 else 3 if lit > -.15 else 2
                p.set(x, y, tone('snow', c))
    for x in range(w):
        for y in range(foot - 3, foot + 1):
            if p.get(x, y)[3]:
                deep = (y - foot + 3) + BAYER[y % 4][x % 4] / 16
                p.set(x, y, tone('snow', 1 if deep > 2 else 2))
    return p


def build():
    s = dict(archivists())
    s.update({
        'moth': ([moth(f) for f in range(4)], (12, 17)),
        'ink': ([ink(f) for f in range(4)], (12, 17)),
        'page': ([page(f) for f in range(6)], (9, 10)),
        'clock': ([clock(f) for f in range(8)], (10, 10)),
        'spikes': (spikes(), (8, 13)),
        'lantern': (lantern(None), (10, 36)),
        'lantern_lit': ([lantern(f) for f in range(4)], (10, 36)),
        'great': (great(None), (22, 75)),
        'great_lit': ([great(f) for f in range(4)], (22, 75)),
        'awning': ([awning(f) for f in range(3)], (28, 12)),
        'lift': (lift(), (27, 2)),
        'boat': (boat(), (30, 4)),
        'tilt': ([tilt(f) for f in range(6)], (36, 14)),
        'tablet': (tablet(), (104, 32)),
        'gate': (gate(), (12, 65)),
        'glass_back': (hourglass(False), (52, 66)),
        'glass': (hourglass(True), (52, 66)),
        'lamp': ([lamp(f) for f in range(3)], (10, 0)),
        'heart': heart(True), 'heart_gone': heart(False),
        'mark': mark(False), 'mark_lit': mark(True),
        'Y0': (palm(), (32, 75)),
        'Y1': (bush(72, 68, 'wood', 'green', 11), (36, 66)),
        'Y2': (bush(56, 60, 'wood', 'green', 4, 'gold'), (28, 58)),
        'Y3': (cypress(), (12, 71)),
        'B3': (crates(), (28, 42)),
    })
    for e in range(4):
        s[f'H{e}'] = (rack(e), (24, 44))
        s[f'J{e}'] = (pots(e), (16, 25))
        s[f'bay{e}'] = (bay(e), (0, 119))
        s[f'plinth{e}'] = (plinth(e), (28, 3))
        s[f'crumble{e}'] = ([crumble(e, f) for f in range(3)], (9, 2))
    for e in range(3):
        s[f'O{e}'] = (arch(e), (36, 74))
        s[f'I{e}'] = (column(e), (14, 67))
    solid = []
    for e in range(5):
        s[f'fill{e}'] = (cobbles('quay', 5) if e == 3 else
                         stones(STONE[e], 30 + e, 0))
        s[f'cap{e}'] = cap(e, 60 + e)
        s[f'left{e}'] = side(e, False)
        s[f'right{e}'] = side(e, True)
        s[f'ledge{e}'] = ledge(e)
        s[f'tuft{e}'] = ([tuft(e, k) for k in range(3)], (8, 11))
        solid += [f'fill{e}', f'cap{e}', f'left{e}', f'right{e}']
    back = {
        'sky0': sky([(0, '#4a4a80'), (.22, '#80688f'), (.42, '#d08a86'),
                     (.58, '#f2b482'), (.72, '#ffe0a4'), (1, '#ffe9b8')]),
        'sky1': sky([(0, '#4e8fcc'), (.3, '#79b2de'), (.55, '#aad3e4'),
                     (.75, '#dcecdc'), (1, '#e8f0d8')]),
        'sky2': sky([(0, '#3a2a62'), (.2, '#6b3a74'), (.4, '#b8506e'),
                     (.58, '#ee7c58'), (.72, '#ffb866'), (1, '#ffcf84')]),
        'sky3': sky([(0, '#0e1636'), (.25, '#18264f'), (.5, '#2c4676'),
                     (.7, '#51739c'), (1, '#7c9ab4')]),
        'sky4': sky([(0, '#130a2a'), (.3, '#24123f'), (.55, '#43205c'),
                     (.75, '#6b3370'), (1, '#8a4a7c')]),
        'cloud0': cloud(3), 'cloud1': cloud(12, 76, 24),
        'cloud2': cloud(21, 164, 42),
    }
    back.update({k: (v, (0, 0)) for k, v in backs().items()})
    return s, solid, back


if __name__ == '__main__':
    sprites, solid, back = build()
    save_atlas('centuries', sprites, solid)
    save_atlas('centuries_back', back)
    if len(sys.argv) > 1:
        out = sys.argv[1]
        os.makedirs(out, exist_ok=True)

        def fr(k):
            v = sprites[k]
            v = v[0] if isinstance(v, tuple) else v
            return v if isinstance(v, list) else [v]

        def rows(*names):
            return [sum((fr(n) for n in r.split()), []) for r in names]
        contact(os.path.join(out, 'c1.png'), rows(
            'hero_idle hero_run', 'hero_jump hero_fall hero_land hero_dash '
            'hero_hurt hero_cheer', 'moth ink page heart heart_gone mark '
            'mark_lit', 'clock spikes lamp crumble0 crumble1',
            'lantern lantern_lit great great_lit',
            'awning lift boat', 'gate tablet'), 4)
        contact(os.path.join(out, 'c2.png'), rows(
            'fill0 fill1 fill2 fill3 fill4', 'cap0 cap1 cap2 cap3 cap4',
            'ledge0 ledge1 ledge2 ledge3 ledge4 tuft0 tuft1 tuft2',
            'Y0 Y1 Y2 Y3 B3 J0 J1 J2 J3', 'H0 H1 H2 H3 O0 O1 O2',
            'I0 I1 I2 plinth0 plinth1 plinth2 plinth3', 'tilt',
            ), 3)
        contact(os.path.join(out, 'c3.png'), rows(
            'bay0 bay1 bay2 bay3 glass_back glass'), 4)
        pic = {k: (v[0] if isinstance(v, tuple) else v) for k, v in
               back.items()}
        scenes = []
        for e in range(5):
            im = Pix(WIDE, 216)
            for x in range(0, WIDE, 64):
                im.im.paste(pic[f'sky{e}'].im, (x, -20))
            for n, y in (('far', 96), ('mid', 104), ('near', 112)):
                v = pic[f'{n}{e}'].im
                im.im.alpha_composite(v, (0, y))
                if n == 'near' and f'lit{e}' in pic:
                    im.im.alpha_composite(pic[f'lit{e}'].im, (0, y))
            scenes.append([im])
        contact(os.path.join(out, 'c4.png'), scenes, 2)
