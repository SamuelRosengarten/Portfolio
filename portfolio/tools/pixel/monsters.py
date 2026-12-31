"""What lives in the dungeon: the Shade, the lantern wisp, the sentinel, the
Hollow Archivist and the hall's beetles.

    python tools/pixel/monsters.py [contact sheet.png]
"""

import math
import sys

from kit import LINE, Pix, contact, rnd, save_sheet, tone

FACING = {0: (1, 0), 1: (0, 1), 3: (0, -1)}


def tones(name, a=0, b=9):
    from kit import RAMP
    return RAMP[name][a:b]


def wave(i, n, amp=1.0, phase=0.0):
    return math.sin((i / n + phase) * 2 * math.pi) * amp


# The Shade: a knee-high clot of ink with lamp-lit eyes ---------------------

def shade(d, step=0.0, squash=0, lunge=0.0, eyes=1, claws=0.0, t=0.0):
    p = Pix(44, 44)
    fx, fy = FACING[d]
    cx, foot = 22, 36 + round(fy * lunge * .5)
    x = cx + round(fx * lunge)
    y = foot - 9 + squash
    # Feet.
    a = step * 3
    if d == 0:
        p.rect(x - 2 + a, foot - 2, 4, 2, tone('ink', 1))
        p.rect(x - 2 - a, foot - 2, 4, 2, tone('ink', 2))
    else:
        p.rect(x - 5, foot - 2 - max(0, round(a)), 3, 2, tone('ink', 2))
        p.rect(x + 2, foot - 2 - max(0, round(-a)), 3, 2, tone('ink', 2))
    # Wisps off the crown.
    for i, (ox, h) in enumerate(((-4, 5), (0, 8), (4, 6))):
        sway = round(math.sin(t * 6.28 + i * 1.7) * 1.4) - round(fx * 2)
        for j in range(h):
            w = max(1, round((1 - j / h) * 3))
            p.rect(x + ox - w // 2 + round(sway * j / h), y - 6 - j, w, 1,
                   tone('violet', 1 if j < h - 2 else 2))
    p.ellipse(x - .5, y, 7.4, 8 - squash * .6,
              [tone('ink', 1), tone('ink', 2), tone('violet', 0),
               tone('violet', 1), tone('violet', 2)])
    # Claws.
    r = 6 + claws * 4
    for side in (-1, 1):
        if d == 0:
            hx, hy = x + side + round(2 + r * .7), y + 1 + side * 2
        elif d == 1:
            hx, hy = x + side * 7, y + 2 + round(claws * 4)
        else:
            hx, hy = x + side * 7, y - round(claws * 4)
        p.rect(hx - 1, hy - 1, 3, 3, tone('violet', 1))
        p.set(hx + side, hy + 2, tone('bone', 3))
        p.set(hx, hy + 2, tone('bone', 2))
    if d != 3 and eyes:
        ex = [x + 2, x + 5] if d == 0 else [x - 4, x + 2]
        for e in ex:
            p.rect(e, y - 3, 2, 3 if eyes > 0 else 1, tone('fire', 3))
            p.set(e, y - 3, tone('fire', 4))
        if claws > .4:
            mx = x + 2 if d == 0 else x - 2
            p.rect(mx, y + 2, 4, 2, tone('crimson', 2))
            p.set(mx, y + 2, tone('bone', 3))
            p.set(mx + 3, y + 2, tone('bone', 3))
    return p.outline()


def shade_moves(d):
    return {
        'idle': (6, True, [shade(d, squash=s, t=i / 4)
                           for i, s in enumerate((0, 0, 1, 1))]),
        'run': (11, True, [shade(d, step=wave(i, 6), squash=-1 if i % 3 == 1
                                 else 0, t=i / 6, lunge=1) for i in range(6)]),
        'attack': (12, False, [
            shade(d, squash=1, lunge=-1, claws=.2),
            shade(d, squash=3, lunge=-3, claws=.5),
            shade(d, squash=3, lunge=-3, claws=.7),
            shade(d, squash=-2, lunge=6, claws=1.2, t=.3),
            shade(d, squash=-1, lunge=7, claws=1.0, t=.5),
            shade(d, lunge=2, claws=.3)]),
        'hit': (12, False, [shade(d, squash=2, lunge=-3, eyes=-1),
                            shade(d, squash=1, lunge=-2, eyes=-1)]),
        'death': (10, False, [puddle(d, i) for i in range(6)]),
    }


def puddle(d, i):
    if i < 2:
        return shade(d, squash=2 + i * 2, eyes=-1)
    p = Pix(44, 44)
    r = [9, 10, 9, 7][i - 2]
    p.ellipse(22, 34, r, [3, 2.2, 1.8, 1.2][i - 2],
              [tone('ink', 1), tone('ink', 2), tone('violet', 1)])
    if i < 5:
        g = rnd(i)
        for _ in range(8 - i):
            p.rect(22 + g.randint(-9, 9), 34 - g.randint(3, 5 + i * 4), 2, 2,
                   tone('violet', 1))
    return p.outline()


# The lantern wisp: a hooded rag that floats and throws light ----------------

def wisp(d, t=0.0, raise_=0.0, lean=0, glow=0, eyes=1):
    p = Pix(44, 52)
    fx, fy = FACING[d]
    cx = 22 + lean * fx
    y = 24 + round(math.sin(t * 6.28) * 1.2) + round(fy * lean * .4)
    # The rag, torn at the hem.
    for j in range(16):
        half = 5.2 + j * .12 - max(0, j - 12) * .7
        for i in range(-8, 9):
            if abs(i + .5) > half:
                continue
            if j > 11 and (i + round(t * 4)) % 4 == 0:
                continue
            c = 3 if i < -2 else (2 if i < 2 else 1)
            sx = round(math.sin(t * 6.28 + j * .45) * j * .12 - fx * j * .16)
            p.set(cx + i + sx, y + j, tone('teal', c))
    p.ellipse(cx - .5, y - 3, 6.3, 6.4, tones('teal', 1, 5))
    if d != 3:
        ox = 2 if d == 0 else 0
        p.ellipse(cx - .5 + ox, y - 2, 4, 3.8, tone('ink', 0))
        if eyes:
            for e in ((cx + 1, cx + 4) if d == 0 else (cx - 3, cx + 1)):
                p.rect(e, y - 3, 2, 2, tone('teal', 4))
    # Sleeve and lantern.
    lx = cx + (9 if d == 0 else -9 if d == 1 else 8)
    ly = y + 4 - round(raise_ * 10)
    p.line(cx + (3 if d == 0 else -4 if d == 1 else 3), y + 3, lx, ly - 3,
           tone('teal', 2), 2)
    p.rect(lx - 2, ly - 1, 5, 6, tone('gold', 1))
    p.rect(lx - 1, ly, 3, 4, tone('fire', 3))
    p.set(lx, ly + 1, tone('fire', 4))
    p.set(lx, ly + 2, tone('fire', 4))
    p.rect(lx - 1, ly - 2, 3, 1, tone('gold', 3))
    p.outline()
    if glow:
        for k in range(8):
            a = k * math.pi / 4 + t
            for r in (6, 6 + glow):
                p.set(lx + math.cos(a) * r, ly + 2 + math.sin(a) * r,
                      tone('fire', 3 if k % 2 else 4))
    return p


def wisp_moves(d):
    def fade(i):
        q = wisp(d, t=i * .1, eyes=0)
        g = rnd(i + 3)
        for y in range(q.h):
            for x in range(q.w):
                if g.random() < i / 5.5:
                    q.px[x, y] = (0, 0, 0, 0)
        return q
    return {
        'idle': (6, True, [wisp(d, t=i / 6) for i in range(6)]),
        'run': (8, True, [wisp(d, t=i / 6, lean=2) for i in range(6)]),
        'attack': (12, False, [wisp(d, t=0, raise_=.3, glow=1),
                               wisp(d, t=.1, raise_=.8, glow=2),
                               wisp(d, t=.2, raise_=1, glow=4),
                               wisp(d, t=.3, raise_=.4, lean=3, glow=3),
                               wisp(d, t=.4, raise_=.1, lean=2, glow=1)]),
        'hit': (12, False, [wisp(d, t=.2, lean=-3, eyes=0),
                            wisp(d, t=.3, lean=-2, eyes=0)]),
        'death': (10, False, [fade(i) for i in range(6)]),
    }


# The sentinel: sandstone blocks that got up ---------------------------------

def block(p, x, y, w, h, ramp='sand', k=0):
    for j in range(h):
        for i in range(w):
            c = 2
            if j == 0 or i == 0:
                c = 3
            if j == 0 and i < w - 1:
                c = 4 if i < w // 2 else 3
            if j == h - 1 or i == w - 1:
                c = 1
            p.set(x + i, y + j, tone(ramp, c + k))


def sentinel(d, step=0.0, bob=0, arms=(0, 0), lean=0, lit=2, fall=0):
    p = Pix(64, 64)
    fx, fy = FACING[d]
    x = 32 + round(lean * fx)
    foot = 54
    top = foot - 25 + bob + fall + round(lean * fy * .5)
    a = step * 3
    if d == 0:
        block(p, x - 4 + round(a), foot - 7, 7, 7, k=0)
        block(p, x - 4 - round(a), foot - 7, 7, 7, k=-1)
    else:
        block(p, x - 9, foot - 7 - max(0, round(a)), 7, 7)
        block(p, x + 2, foot - 7 - max(0, round(-a)), 7, 7, k=-1)
    w = 16 if d == 0 else 22
    far = Pix(64, 64)
    near = Pix(64, 64)
    la, ra = arms
    if d == 0:
        block(far, x - 3 + round(ra * 1.1), top + 4 + round(-abs(ra) * .3), 7,
              13, k=-1)
        block(near, x - 4 + round(la * 1.1), top + 5 + round(-abs(la) * .3), 8,
              14)
        near.rect(x - 4 + round(la * 1.1), top + 14 + round(-abs(la) * .3), 8,
                  1, tone('sand', 0))
    else:
        for s, v in ((-1, la), (1, ra)):
            q = near
            block(q, x + (-18 if s < 0 else 11), top + 5 - round(v), 7, 13,
                  k=0 if s < 0 else -1)
            q.rect(x + (-18 if s < 0 else 11), top + 13 - round(v), 7, 1,
                   tone('sand', 0))
    p.paste(far, 0, 0)
    block(p, x - w // 2, top + 2, w, 17)
    # Courses, cracks, and moss in the joints.
    p.rect(x - w // 2 + 1, top + 7, w - 2, 1, tone('sand', 1))
    p.rect(x - w // 2 + 1, top + 13, w - 2, 1, tone('sand', 1))
    for i, r in ((-5, 3), (4, 3), (-1, 8), (-7, 14), (5, 14)):
        p.rect(x + i, top + r, 1, 5 if r > 3 else 4, tone('sand', 1))
        p.rect(x + i + 1, top + r, 1, 3, tone('sand', 3))
    p.line(x - w // 2 + 2, top + 13, x - w // 2 + 6, top + 16,
           tone('sand', 0))
    p.line(x + 3, top + 4, x + 5, top + 8, tone('sand', 1))
    for i in range(0, w, 1):
        if (i * 7) % 5 < 2:
            p.rect(x - w // 2 + i, top + 2, 1, 1 + i % 2, tone('green', 3))
    # The head, sunk between the shoulders.
    hx = x - 5 + (4 if d == 0 else 0)
    block(p, hx, top - 5, 11, 9)
    p.rect(hx, top + 3, 11, 1, tone('sand', 0))
    if d != 3:
        g = [tone('fire', 0), tone('fire', 2), tone('fire', 3),
             tone('fire', 4)][lit]
        ex = hx + (4 if d == 0 else 2)
        p.rect(ex, top - 2, 7, 3, tone('sand', 0))
        p.rect(ex + 1, top - 1, 2, 1, g)
        p.rect(ex + 5, top - 1, 1 if d == 0 else 2, 1, g)
        if d == 1:
            # The rune on its chest.
            for i, j in ((-3, 0), (-2, 1), (-1, 2), (0, 3), (1, 4), (2, 5),
                         (2, 0), (2, 1), (1, 2), (-2, 3), (-3, 4), (-3, 5)):
                p.set(x + i, top + 8 + j, g)
    p.paste(near.outline(tone('sand', 0)), 0, 0)
    return p.outline()


def rubble(d, i):
    if i < 2:
        return sentinel(d, bob=i * 2, lit=0, arms=(-i, -i))
    p = Pix(64, 64)
    g = rnd(11)
    for n in range(9):
        w, h = g.randint(5, 9), g.randint(4, 7)
        dx = (g.random() - .5) * (18 + i * 5)
        up = max(0, (4 - i)) * g.random() * 7
        block(p, round(32 + dx - w / 2), round(54 - h - up - (n % 3)), w, h,
              k=-(n % 2))
    return p.outline()


def sentinel_moves(d):
    return {
        'idle': (4, True, [sentinel(d, bob=b, lit=l)
                           for b, l in ((0, 2), (0, 2), (1, 3), (1, 2))]),
        'run': (8, True, [sentinel(d, step=wave(i, 6),
                                   bob=-1 if i % 3 == 1 else 0,
                                   arms=(wave(i, 6, -3), wave(i, 6, 3)))
                          for i in range(6)]),
        'attack': (10, False, [
            sentinel(d, arms=(-3, -3) if d == 0 else (4, 4), lean=-1, lit=3),
            sentinel(d, arms=(-6, -6) if d == 0 else (10, 10), lean=-2,
                     bob=-1, lit=3),
            sentinel(d, arms=(-7, -7) if d == 0 else (12, 12), lean=-2,
                     bob=-1, lit=3),
            sentinel(d, arms=(11, 11) if d == 0 else (-6, -6), lean=4, bob=2,
                     lit=3),
            sentinel(d, arms=(12, 12) if d == 0 else (-7, -7), lean=4, bob=3,
                     lit=3),
            sentinel(d, arms=(5, 5) if d == 0 else (-2, -2), lean=1, bob=1)]),
        'hit': (12, False, [sentinel(d, lean=-3, bob=1, lit=0),
                            sentinel(d, lean=-2, lit=1)]),
        'death': (9, False, [rubble(d, i) for i in range(6)]),
    }


# The Hollow Archivist: a robe with nobody in it -----------------------------

def hollow(d, t=0.0, arms=0.0, lean=0, eyes=2, pages=3, sink=0, spread=1.0):
    W, H = 88, 88
    p = Pix(W, H)
    fx, fy = FACING[d]
    cx = 44 + round(lean * fx)
    foot = 76
    top = foot - 44 + sink + round(math.sin(t * 6.28) * 1.5) \
        + round(lean * fy * .5)
    robe = ['#1f1030', '#3d1638', '#661e40', '#93304a', '#c4504f']
    from kit import rgb
    robe = [rgb(c) for c in robe]
    # The robe, wide at the hem and torn there.
    for j in range(44 - sink):
        f = j / 44
        half = (8 + 11 * f ** .8 + math.sin(j * .5 + t * 6.28) * .5) * spread
        sway = round(math.sin(t * 6.28 + j * .09) * f * 2 - fx * f * 5)
        for i in range(-26, 27):
            if abs(i + .5) > half:
                continue
            if j > 38 - sink and (i * 5 + 3) % 7 < (j - 38 + sink):
                continue
            u = (i + half) / (2 * half)
            c = 3 if u < .22 else 2 if u < .6 else 1
            if (i + round(j * .12)) % 6 == 0:
                c -= 1
            p.set(cx + i + sway, top + j, robe[max(0, c)])
    # A gold stole down the front with marks on it.
    if d != 3:
        ox = 3 if d == 0 else 0
        for s in ((-5, 3) if d == 1 else (2,)):
            for j in range(4, 34 - sink):
                sway = round(math.sin(t * 6.28 + j * .09) * j / 44 * 2
                             - fx * j / 44 * 5)
                p.rect(cx + s + ox + sway, top + j, 3, 1,
                       tone('gold', 2 if j % 6 else 1))
                if j % 6 == 3:
                    p.set(cx + s + ox + 1 + sway, top + j, tone('crimson', 0))
    # Shoulders.
    p.ellipse(cx - 9, top + 5, 7, 5, robe[1:5])
    p.ellipse(cx + 9, top + 5, 7, 5, robe[0:4])
    for s in (-1, 1):
        p.rect(cx + s * 9 - 6, top + 8, 12, 1, tone('gold', 2))
    # The hood and the dark in it.
    p.ellipse(cx, top - 4, 11, 12, robe)
    if d != 3:
        ox = 4 if d == 0 else 0
        p.ellipse(cx + ox, top - 2, 7.4, 8.4, tone('gold', 1))
        p.ellipse(cx + ox, top - 2, 6.6, 7.6, tone('ink', 0))
        if eyes:
            c = tone('fire', 3 if eyes == 2 else 1)
            for e in ((cx + 3, cx + 8) if d == 0 else (cx - 5, cx + 2)):
                p.rect(e, top - 4, 3, 3, c)
                p.rect(e + 1, top - 4, 1, 2, tone('fire', 4 if eyes == 2
                                                  else 2))
                p.set(e + 1, top - 6 - round(t * 4) % 2, tone('fire', 2))
    # A ring of candles for a crown.
    for i, c in enumerate((-8, -4, 0, 4, 8)):
        y = top - 15 + round(c * c * .06)
        p.rect(cx + c - 1, y, 2, 4, tone('bone', 3))
        p.set(cx + c, y + 1, tone('bone', 1))
        flick = (i + round(t * 6)) % 2
        p.rect(cx + c - 1, y - 2 - flick, 2, 2 + flick, tone('fire', 3))
        p.set(cx + c - 1, y - 2 - flick, tone('fire', 4))
    p.rect(cx - 9, top - 9, 19, 2, tone('gold', 2))
    p.rect(cx - 9, top - 9, 10, 1, tone('gold', 3))
    p.outline()
    # Sleeves and bone hands, up as [arms] goes to 1.
    q = Pix(W, H)
    for s in (-1, 1):
        if d == 0:
            sx, sy = cx + s * 4, top + 9
            hx = cx + 10 + round(8 * arms) + s * 2
            hy = top + 20 - round(20 * arms) + s
        else:
            sx, sy = cx + s * 12, top + 8
            hx = cx + s * round(18 + 5 * arms)
            hy = top + 22 - round(26 * arms)
        for k in range(12):
            f = k / 11
            r = 2.6 + f * 2.4
            q.ellipse(sx + (hx - sx) * f, sy + (hy - sy) * f, r, r,
                      robe[2 if s < 0 else 1])
        q.rect(hx - 3, hy + 3, 7, 1, tone('gold', 2))
        q.ellipse(hx + .5, hy - 1, 2.6, 2.4, tones('bone', 1, 4))
        for f in (-2, 0, 2):
            q.rect(hx + f, hy - 5 + abs(f) // 2, 1, 3, tone('bone', 3))
    q.outline()
    if d == 3:
        q.paste(p, 0, 0)
        p = q
    else:
        p.paste(q, 0, 0)
    # Loose pages going round it.
    for i in range(pages):
        a = t * 6.28 + i * 6.28 / pages
        px = cx + math.cos(a) * 25
        py = top + 14 + math.sin(a) * 7
        if math.sin(a) < -.2 and p.get(px, py)[3]:
            continue
        w = 3 + round(abs(math.cos(a)) * 2)
        pg = Pix(W, H)
        pg.rect(px - w // 2, py - 3, w, 6, tone('paper', 3))
        pg.rect(px - w // 2, py + 2, w, 1, tone('paper', 1))
        pg.rect(px - w // 2 + 1, py - 1, max(1, w - 2), 1, tone('paper', 1))
        pg.outline()
        p.paste(pg, 0, 0)
    return p


def hollow_moves(d):
    def fall(i):
        q = hollow(d, t=i * .08, eyes=1 if i < 2 else 0, pages=0,
                   sink=[0, 4, 12, 22, 30, 34][i],
                   spread=1 + i * .09)
        g = rnd(i)
        for _ in range(i * 4):
            q.rect(44 + g.randint(-26, 26), 74 - g.randint(0, 12 + i * 8), 3,
                   2, tone('paper', 2 + g.randint(0, 1)))
        return q
    return {
        'idle': (7, True, [hollow(d, t=i / 8, arms=.12 * (1 + wave(i, 8)))
                           for i in range(8)]),
        'run': (9, True, [hollow(d, t=i / 8, lean=4, arms=.15)
                          for i in range(8)]),
        'attack': (10, False, [hollow(d, t=.05, arms=.4, lean=-1),
                               hollow(d, t=.1, arms=.8, lean=-2),
                               hollow(d, t=.15, arms=1.0, lean=-3),
                               hollow(d, t=.2, arms=1.05, lean=-3),
                               hollow(d, t=.3, arms=-.1, lean=7),
                               hollow(d, t=.35, arms=-.2, lean=7),
                               hollow(d, t=.4, arms=.05, lean=2)]),
        'hit': (12, False, [hollow(d, t=.1, lean=-3, eyes=1),
                            hollow(d, t=.15, lean=-2, eyes=1)]),
        'death': (7, False, [fall(i) for i in range(6)]),
        'spawn': (10, False, [hollow(d, t=i * .1, sink=s, pages=0,
                                     eyes=0 if i < 3 else 2)
                              for i, s in enumerate((34, 28, 18, 8, 2, 0))]),
    }


# A beetle, harmless ----------------------------------------------------------

def beetle(d, step=0, squash=0, flip=False, eyes=1):
    p = Pix(28, 24)
    x, y = 14, 15 + squash
    legs = tone('ink', 1)
    for i, s in enumerate((-3, 0, 3)):
        w = (step + i) % 2
        if d == 0:
            p.line(x + s, y + 2, x + s - 1 + w * 2, y + 5 - squash, legs)
        else:
            for side in (-1, 1):
                p.line(x + side * 4, y + s * .6, x + side * (6 + w),
                       y + s + 1, legs)
    if d == 0:
        p.ellipse(x - 1, y, 6, 4.4 - squash * .8, tones('green', 0, 5))
        p.line(x - 1, y - 3, x - 4, y + 1, tone('green', 0))
        p.ellipse(x + 5, y + 1, 2.4, 2.4, tones('ink', 1, 4))
        p.set(x + 6, y, tone('fire', 4) if eyes else tone('ink', 0))
        p.line(x + 6, y - 2, x + 8, y - 4, legs)
    else:
        hy = y + 4 if d == 1 else y - 5
        p.ellipse(x - .5, hy, 3, 2.4, tones('ink', 1, 4))
        p.ellipse(x - .5, y - (1 if d == 1 else -1), 5.4, 5 - squash,
                  tones('green', 0, 5))
        p.line(x, y - 5, x, y + 3, tone('green', 0))
        p.set(x - 3, y - 2, tone('gold', 3))
        p.set(x + 3, y, tone('gold', 2))
        if d == 1:
            p.set(x - 2, hy + 1, tone('fire', 4) if eyes else legs)
            p.set(x + 1, hy + 1, tone('fire', 4) if eyes else legs)
        s = 1 if d == 1 else -1
        p.line(x - 2, hy + s * 2, x - 4, hy + s * 4, legs)
        p.line(x + 1, hy + s * 2, x + 3, hy + s * 4, legs)
    return p.outline()


def beetle_moves(d):
    def splat(i):
        p = Pix(28, 24)
        g = rnd(5)
        p.ellipse(14, 18, 5 + i, 2, tone('green', 1))
        for _ in range(5):
            p.rect(14 + (g.random() - .5) * (10 + i * 5),
                   17 - g.random() * i * 4, 2, 2, tone('green', 3))
        return p.outline()
    return {
        'idle': (4, True, [beetle(d), beetle(d), beetle(d, squash=1),
                           beetle(d)]),
        'run': (12, True, [beetle(d, step=i) for i in range(4)]),
        'attack': (8, False, [beetle(d)] * 2),
        'hit': (12, False, [beetle(d, squash=2, eyes=0)] * 2),
        'death': (12, False, [beetle(d, squash=2, eyes=0)] +
                  [splat(i) for i in range(3)]),
    }


ALL = {
    'shade': (shade_moves, (22, 36)),
    'wisp': (wisp_moves, (22, 46)),
    'sentinel': (sentinel_moves, (32, 54)),
    'hollow': (hollow_moves, (44, 76)),
    'beetle': (beetle_moves, (14, 20)),
}

if __name__ == '__main__':
    look = sys.argv[1] if len(sys.argv) > 1 else None
    rows = []
    for name, (moves, pivot) in ALL.items():
        by = {d: moves(d) for d in (0, 1, 3)}
        if look:
            for m in by[1]:
                rows.append([f for d in (1, 0, 3) for f in by[d][m][2][:6]])
        else:
            save_sheet(name, {m: (by[1][m][0], by[1][m][1],
                                  {d: by[d][m][2] for d in by})
                              for m in by[1]}, pivot)
    if look:
        contact(look, rows, scale=2)
