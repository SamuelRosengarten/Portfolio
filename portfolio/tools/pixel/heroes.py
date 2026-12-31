"""The three heroes and the Archivist: heads from text grids, bodies posed
frame by frame.

    python tools/pixel/heroes.py [contact sheet.png]
"""

import math
import sys

from kit import LINE, Pix, contact, save_sheet, tone

SIZE = 60
CX, FOOT = 30, 43  # the middle, and the row just under the feet


def key_of(cloth, trim, hair='hair'):
    k = {}
    for i, ch in enumerate('abcde'):
        k[ch] = tone('steel', i)
    for i, ch in enumerate('ABCDE'):
        k[ch] = tone(cloth, i)
    for i, ch in enumerate('gGYy'):
        k[ch] = tone('gold', i + 1)
    for i, ch in enumerate('stuv'):
        k[ch] = tone('skin', i)
    for i, ch in enumerate('hHiI'):
        k[ch] = tone(hair, i)
    for i, ch in enumerate('qrRo'):
        k[ch] = tone(trim, i + 1)
    k['k'] = LINE
    k['w'] = tone('snow', 3)
    k['x'] = tone('ink', 0)
    k['z'] = tone('ink', 1)
    k['m'] = tone('fire', 4)
    k['n'] = tone('fire', 3)
    return k


HEADS = {
    # A steel helm with a gold brow and a red plume, the face open.
    'vanguard': {
        1: ['....rRRr....',
            '...qrRRrq...',
            '..bcdeedcb..',
            '.bcdeeeddcb.',
            'abcdeedddcba',
            'gGYYyyYYGGgg',
            'bchhhHHhhhcb',
            'bctuvvvvutcb',
            'bcukvvvvkucb',
            'bctkuvvukucb',
            '.btuuuuuutb.',
            '..bstttusb..'],
        0: ['.rRRr.......',
            'rrRRRRr.....',
            'qr.bcdeedb..',
            'q.bcdeeeddb.',
            '..bcdeeddcb.',
            '..gGYYyyYYGg',
            '..bcchHhhHh.',
            '..bccuvvvvv.',
            '..bcctvvkvv.',
            '..bcctuvkvu.',
            '...bcttuuut.',
            '....bsttts..'],
        3: ['....rRRr....',
            '...qrRRrq...',
            '..bcdrrdcb..',
            '.bcderRddcb.',
            'abcderrddcba',
            'gGYYYrRYYGgg',
            'bccderrdddcb',
            'bccdeqrdddcb',
            'bccdddqdddcb',
            'abccdddddcba',
            '.abccccccba.',
            '..aabbbbaa..'],
    },
    # A wide pointed hat, white hair and beard.
    'arcanist': {
        1: ['.....BC.....',
            '....BCDD....',
            '....BCDDC...',
            '...ABCCDDC..',
            '...gGYYyYg..',
            'ABBCCDDDCCBA',
            'ABBBBCCCBBBA',
            '.Hhtuvvuhi..',
            '.hukvvvvkuI.',
            '.iItuvvutII.',
            '..iIIwwIII..',
            '...iIwwII...'],
        0: ['..BB........',
            '..ABCD......',
            '...ABCDD....',
            '...ABCDDC...',
            '...gGYYyYg..',
            '.ABBCCDDDCBA',
            '.AABBBCCCBB.',
            '..HiItuvvv..',
            '..iIItvkvv..',
            '..HiIuuvvu..',
            '...iIIwwIw..',
            '....iIIwwI..'],
        3: ['.....CB.....',
            '....DCBB....',
            '...CDDCB....',
            '..CDDCCBA...',
            '..gYyYYGg...',
            'ABCCDDDCCBBA',
            'ABBBCCCBBBBA',
            '.HiIIIIIiIH.',
            '.iIIwwIIIIi.',
            '.iIwwIIIIIi.',
            '..iIIIIIIi..',
            '...hiIIih...'],
    },
    # A deep hood, a scarf over the mouth and lit eyes.
    'shadow': {
        1: ['.....CC.....',
            '...BCDDCB...',
            '..BCDDDCCB..',
            '.BCDDCCCCCB.',
            '.BCDCAACCBB.',
            'ABCCAxxACCBA',
            'ABCAxxxxACBA',
            'ABCxuvvuxCBA',
            'ABCxmvvmxCBA',
            'ABCqrRRrqCBA',
            '.ABqrrrrqBA.',
            '..AAqrrqAA..'],
        0: ['.....CC.....',
            '..BBCDDCB...',
            '.BCCDDDDCB..',
            'BBCCDDCCCCB.',
            'ABCCDCCAAxB.',
            '.BCCCCAxxxx.',
            '.ABCCAxxxxx.',
            '.ABCCAxuvmv.',
            '.ABCCAxuvvu.',
            '.ABBCqrRRRr.',
            '..ABBqrrrrq.',
            '...AAqqrrq..'],
        3: ['.....CC.....',
            '...BCDDCB...',
            '..BCDDDDCB..',
            '.BCDDDCCCCB.',
            '.BCDDCCCCCB.',
            'ABCDCCBCCCBA',
            'ABCCCCBCCCBA',
            'ABCCCBBBCCBA',
            'ABBCCBCCCBBA',
            'ABBCCCCCBBBA',
            '.AqrRRRrrqA.',
            '..AqqrrqqA..'],
    },
    # The keeper of the hall: a teal cowl and a long grey beard.
    'archivist': {
        1: ['....BCCB....',
            '..BCDDDCCB..',
            '.BCDDDDCCCB.',
            '.BCDhhhhCCB.',
            'ABCHtuvuHCBA',
            'ABCtuvvvuCBA',
            'ABCkkvvkkCBA',
            'ABCtuvvuuCBA',
            'ABHIIvvIIHBA',
            'ABiIwIIwIiBA',
            '.AiIwwwIIiA.',
            '..iIIwwIIi..'],
    },
}
HEADS['archivist'][0] = HEADS['archivist'][3] = HEADS['archivist'][1]

LOOKS = {
    'vanguard': dict(cloth='blue', trim='red', hair='hair', leg='steel',
                     arm='steel', robe=False),
    'arcanist': dict(cloth='violet', trim='gold', hair='snow', leg='violet',
                     arm='violet', robe=True),
    'shadow': dict(cloth='night', trim='pink', hair='hair', leg='night',
                   arm='night', robe=False),
    'archivist': dict(cloth='teal', trim='gold', hair='snow', leg='teal',
                      arm='teal', robe=True),
}


def sword(p, x, y, deg, length=13):
    """A blade from the hand, pointing [deg] (0 right, 90 down)."""
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    nx, ny = -s, c
    for i in range(3, length):
        for w in (0, 1):
            t = 4 if w == 0 else 2
            if i >= length - 1 and w:
                continue
            p.set(x + c * i + nx * w * .9, y + s * i + ny * w * .9,
                  tone('steel', t if i < length - 2 else 4))
    for k in (-2, -1, 0, 1, 2):
        p.set(x + c * 2.4 + nx * k, y + s * 2.4 + ny * k,
              tone('gold', 3 if k < 1 else 2))
    p.set(x + c, y + s, tone('wood', 1))
    p.set(x, y, tone('wood', 2))
    p.set(x - c, y - s, tone('gold', 2))


def dagger(p, x, y, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    for i in range(1, 8):
        p.set(x + c * i, y + s * i, tone('steel', 4 if i > 3 else 3))
    for i in range(2, 5):
        p.set(x + c * i - s, y + s * i + c, tone('steel', 2))
    p.set(x - s, y + c, tone('pink', 3))
    p.set(x + s, y - c, tone('pink', 3))
    p.set(x, y, tone('ink', 3))


def staff(p, x, y, deg, glow=0):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    for i in range(-9, 11):
        p.set(x + c * i, y + s * i, tone('wood', 3 if i % 5 else 2))
        p.set(x + c * i - s * .9, y + s * i + c * .9, tone('wood', 1))
    ox, oy = x + c * 13, y + s * 13
    p.ellipse(ox, oy, 2.6, 2.6, [tone('blue', 2), tone('blue', 3),
                                 tone('blue', 4), tone('snow', 4)])
    if glow:
        for d in range(4):
            t = math.radians(45 + 90 * d)
            p.set(ox + math.cos(t) * (3 + glow), oy + math.sin(t) * (3 + glow),
                  tone('blue', 4))
    p.set(x + c * 10 - s * 2, y + s * 10 + c * 2, tone('gold', 3))
    p.set(x + c * 10 + s * 2, y + s * 10 - c * 2, tone('gold', 3))


def shield(p, x, y, facing):
    """A round-topped shield; seen edge-on from the side."""
    if facing == 0:
        rows = ['cdb', 'dRc', 'dRc', 'drc', 'dYc', 'drc', 'cqb', '.b.']
    elif facing == 1:
        rows = ['.cddc.', 'cRRRRb', 'dRYYrb', 'dRYYrb', 'crRrqb', '.crqb.',
                '..cb..']
    else:
        rows = ['.bccb.', 'bWVVWb', 'bVWWVb', 'bVWWVb', 'bWVVWb', '.bVVb.',
                '..bb..']
    k = key_of('blue', 'red')
    k['W'], k['V'] = tone('wood', 2), tone('wood', 1)
    p.grid(x, y, rows, k)


def hero(name, d, step=0.0, bob=0, lean=0, hand=None, off=None, weapon=None,
         weapon2=None, crouch=0, tuck=False, glow=0, guard=None, tilt=0,
         eyes=True, head_dy=0):
    """One frame. [step] swings the legs (-1..1); [hand] and [off] are where
    the hands are, from the chest; [weapon] is the angle it points."""
    look = LOOKS[name]
    k = key_of(look['cloth'], look['trim'], look['hair'])
    body = Pix(SIZE, SIZE)
    front, back = Pix(SIZE, SIZE), Pix(SIZE, SIZE)
    cloth, leg, arm = look['cloth'], look['leg'], look['arm']

    top = FOOT - 14 + bob + crouch
    x = CX + lean

    # Legs.
    lh = 6 - max(0, crouch)
    ltop = FOOT - lh
    if look['robe']:
        sway = round(step * 1.4)
        for j in range(ltop - 1, FOOT):
            f = (j - ltop + 1) / max(1, lh)
            half = 4 + f * 1.8
            for i in range(-6, 6):
                if -half <= i + .5 <= half:
                    c = 2 if i < -1 else (3 if i < 1 else (2 if i < 3 else 1))
                    if (i + sway) % 4 == 0:
                        c -= 1
                    body.set(x + i + (round(sway * f * .7)), j,
                             tone(cloth, c))
            if j == FOOT - 1:
                for i in range(-6, 6):
                    if -half <= i + .5 <= half:
                        body.set(x + i + round(sway * .7), j,
                                 tone(look['trim'], 2))
        if d != 3:
            body.rect(x - 4 + max(0, -sway), FOOT - 1, 2, 1, tone('wood', 1))
            body.rect(x + 2 + min(0, -sway), FOOT - 1, 2, 1, tone('wood', 1))
    elif d == 0:
        a = round(step * 4)
        for off_x, shade in ((-a, 1), (a, 2)):
            lift = 1 if (off_x > 1) and abs(step) > .3 else 0
            for j in range(ltop, FOOT - 2 - lift):
                f = (j - ltop) / max(1, lh)
                body.rect(x - 2 + round(off_x * f), j, 4, 1,
                          tone(leg, shade))
                body.set(x - 2 + round(off_x * f), j, tone(leg, shade - 1))
            body.rect(x - 2 + off_x, FOOT - 2 - lift, 5, 2, tone('wood', shade))
            body.rect(x - 2 + off_x, FOOT - 1 - lift, 5, 1,
                      tone('wood', shade - 1))
    else:
        a = step * 2.4
        for side, dy in ((-1, max(0, a)), (1, max(0, -a))):
            lx = x - 4 if side < 0 else x + 1
            dy = round(dy)
            body.rect(lx, ltop, 3, lh - 2 - dy, tone(leg, 2))
            body.rect(lx + 2, ltop, 1, lh - 2 - dy, tone(leg, 1))
            body.rect(lx, FOOT - 2 - dy, 3, 2, tone('wood', 2))
            body.rect(lx, FOOT - 1 - dy, 3, 1, tone('wood', 1))

    # Torso.
    tw = 6 if d == 0 else 8
    for j in range(8):
        half = tw / 2 + (0.0 if j < 6 else 0)
        for i in range(-4, 4):
            if not -half <= i < half:
                continue
            c = 3 if i < -1 else (2 if i < 2 else 1)
            if j == 0:
                c = min(4, c + 1)
            body.set(x + i, top + j, tone(cloth, c))
    if name == 'vanguard':
        # Mail at the shoulders, a gold device on the tabard, a belt.
        for i in (-4, -3, 2, 3) if d != 0 else (-3, 2):
            body.rect(x + i, top, 1, 3, tone('steel', 3 if i < 0 else 2))
        if d == 1:
            body.grid(x - 2, top + 2, ['.Y..', 'YyY.', '.Y..'], k)
        body.rect(x - tw // 2, top + 6, tw, 1, tone('wood', 1))
        body.set(x - (0 if d == 0 else 1), top + 6, tone('gold', 3))
    elif name == 'shadow':
        body.line(x - 3, top + 1, x + 2, top + 5, tone('pink', 1))
        body.rect(x - tw // 2, top + 6, tw, 1, tone('pink', 1))
        body.set(x, top + 6, tone('steel', 3))
    else:
        if d != 3:
            body.rect(x - 1, top + 2, 1, 7, tone('gold', 3))
            body.rect(x, top + 2, 1, 7, tone('gold', 2))
        body.rect(x - tw // 2, top + 6, tw, 1, tone('gold', 1))

    # A cape, seen from behind and trailing from the side.
    if name == 'vanguard':
        if d == 3:
            for j in range(12):
                half = 4 + j * .16
                for i in range(-6, 6):
                    if -half <= i + .5 <= half:
                        c = 2 if (i + round(step)) % 3 else 1
                        body.set(x + i, top + j, tone('red', c + (j < 2)))
        elif d == 0:
            for j in range(12):
                w = 2 + round(j * (.18 + abs(step) * .22))
                for i in range(w):
                    back.set(x - 3 - i, top + 1 + j,
                             tone('red', 2 if i < w - 1 else 1))
    if name == 'shadow' and d != 1:
        n = 7 if d == 0 else 5
        for i in range(n):
            y = top - 1 + round(math.sin(i * .9 + step * 3) * 1.1) + i // 3
            if d == 0:
                back.rect(x - 4 - i, y, 1, 2, tone('pink', 2 if i < 4 else 1))
            else:
                front.rect(x + 1 + (i % 2), top + i, 2, 1, tone('pink', 2))

    # Arms: from the shoulder to wherever the hand is.
    def limb(p, sx, hx, hy, shade):
        p.line(sx, top + 1, x + hx, top + hy, tone(arm, shade), thick=2)
        p.rect(x + hx, top + hy, 2, 2, tone('skin', 3 if shade > 1 else 2)
               if name != 'vanguard' else tone('steel', 3))

    swing = round(step * 2.2)
    if d == 0:
        h = hand or (0 + swing, 5)
        o = off or (0 - swing, 5)
        limb(back, x, o[0], o[1], 1)
        near, far = front, back
        nsx, fsx = x - 1, x
    elif d == 1:
        h = hand or (-6, 5 + (swing > 0))
        o = off or (4, 5 + (swing < 0))
        limb(front, x + 4 - 1, o[0], o[1], 1)
        near, far = front, front
        nsx = x - 5
    else:
        h = hand or (4, 5 + (swing > 0))
        o = off or (-6, 5 + (swing < 0))
        limb(back, x - 5, o[0], o[1], 2)
        near, far = back, back
        nsx = x + 3

    held = Pix(SIZE, SIZE)
    if weapon is not None:
        hx, hy = x + h[0], top + h[1]
        if name == 'vanguard':
            sword(held, hx, hy, weapon)
        elif name == 'shadow':
            dagger(held, hx, hy, weapon)
        elif name == 'arcanist':
            staff(held, hx, hy, weapon, glow)
        else:
            staff(held, hx, hy, weapon, glow)
    limb(near, nsx, h[0], h[1], 2)
    if weapon2 is not None:
        dagger(held, x + o[0], top + o[1], weapon2)
    held.outline()

    # The head.
    head = Pix(SIZE, SIZE)
    head.grid(x - 6, top - 11 + head_dy, HEADS[name][d], k)
    if not eyes and d != 3:
        for (i, j) in [(i, j) for j in range(SIZE) for i in range(SIZE)]:
            if head.get(i, j) in (LINE, tone('fire', 4)):
                head.set(i, j, tone('skin', 1))

    out = Pix(SIZE, SIZE)
    if weapon is not None and d == 3:
        out.paste(held, 0, 0)
    solid = Pix(SIZE, SIZE)
    solid.paste(back, 0, 0)
    if d == 3:
        solid.outline()
    solid.paste(body, 0, 0)
    solid.paste(head, 0, 0)
    if d != 3:
        # Arms sit over the body with their own edge, or they vanish in it.
        edge = front.copy().outline(tone(cloth, 0))
        for y in range(SIZE):
            for i in range(SIZE):
                c = edge.get(i, y)
                if c[3] and (front.get(i, y)[3] or solid.get(i, y)[3]) \
                        and head.get(i, y)[3] == 0:
                    solid.set(i, y, c)
    else:
        solid.paste(front, 0, 0)
    if name == 'vanguard' and guard is not False:
        g = guard or {0: (-5, 1), 1: (3, 2), 3: (-8, 2)}[d]
        if d == 0 and guard is None:
            pass
        else:
            sh = Pix(SIZE, SIZE)
            shield(sh, x + g[0], top + g[1], d)
            sh.outline()
            solid.paste(sh, 0, 0)
    solid.outline()
    out.paste(solid, 0, 0)
    if weapon is not None and d != 3:
        out.paste(held, 0, 0)
        hands = Pix(SIZE, SIZE)
        c = tone('skin', 3) if name != 'vanguard' else tone('steel', 3)
        hands.rect(x + h[0], top + h[1], 2, 2, c)
        out.paste(hands, 0, 0)
    if tilt:
        out = out.rotated(tilt)
    return out


def rest(name, d):
    """Where the weapon sits when nothing is happening."""
    if name == 'vanguard':
        return {0: 60, 1: 118, 3: 62}[d]
    if name == 'shadow':
        return {0: 50, 1: 130, 3: 50}[d]
    return -90


def frames(name, move, d):
    two = name == 'shadow'
    r = rest(name, d)
    grip = {0: (6, 5), 1: (-8, 4), 3: (6, 4)}[d] if name == 'arcanist' \
        else None
    r2 = {0: 60, 1: 50, 3: 130}[d] if two else None
    st = name in ('arcanist', 'archivist')

    if move == 'idle':
        out = []
        for i in range(4):
            b = [0, 0, 1, 1][i]
            out.append(hero(name, d, bob=b, weapon=r, weapon2=r2,
                            hand=grip, glow=1 if st and i % 2 else 0))
        return out
    if move == 'run':
        out = []
        for i in range(8):
            s = math.sin(i / 8 * 2 * math.pi)
            b = -1 if i % 4 in (1, 2) else 0
            out.append(hero(name, d, step=s, bob=b, weapon=r, weapon2=r2,
                            hand=grip))
        return out
    f = {0: 0, 1: 90, 3: -90}[d]  # the way it faces, in degrees
    fx = {0: (1, 0), 1: (0, 1), 3: (0, -1)}[d]

    def at(reach, side=0, base=3):
        """A hand [reach] forward and [side] across."""
        if d == 0:
            return (reach, base + side)
        if d == 1:
            return (-1 - side, base + 1 + reach // 2)
        return (0 + side, base - 1 - reach // 2)

    if move in ('atk1', 'atk2'):
        if st:
            hands = [(at(0, -2), -120 + f * .3), (at(3), f - 30),
                     (at(6), f), (at(6), f), (at(3), f - 40)]
            return [hero(name, d, hand=h, weapon=a, glow=[0, 1, 3, 2, 0][i],
                         lean=[-1, 0, 1, 1, 0][i] * fx[0])
                    for i, (h, a) in enumerate(hands)]
        turn = 1 if move == 'atk1' else -1
        sweep = [-125, -95, 5, 70, 95]
        reach = [(-1, -2), (1, -3), (6, 0), (4, 2), (2, 3)]
        out = []
        for i in range(5):
            h = at(reach[i][0], reach[i][1] * turn)
            kw = {}
            if two:
                kw = dict(weapon2=f - sweep[i] * turn,
                          off=at(reach[i][0] - 1, -reach[i][1] * turn))
            out.append(hero(name, d, hand=h, weapon=f + sweep[i] * turn,
                            lean=[-1, -1, 2, 2, 1][i] * fx[0],
                            bob=[0, 0, 1, 1, 0][i] * (1 if d != 3 else -1),
                            step=[0, -.3, .8, .8, .4][i], **kw))
        return out
    if move == 'atk3':
        out = []
        for i in range(6):
            rr = [-3, -4, 5, 9, 8, 3][i]
            kw = dict(weapon2=f + 12, off=at(max(-2, rr - 3), 2)) if two \
                else {}
            out.append(hero(name, d, hand=at(rr), weapon=f,
                            lean=[-2, -2, 2, 3, 3, 1][i] * fx[0],
                            bob=[1, 1, 0, 0, 0, 0][i],
                            step=[-.5, -.6, .9, 1, 1, .4][i],
                            glow=[1, 2, 3, 3, 2, 0][i], **kw))
        return out
    if move == 'dash':
        out = []
        for i in range(4):
            out.append(hero(name, d, step=[.7, 1, 1, .5][i], crouch=2,
                            lean=[1, 3, 3, 1][i] * fx[0],
                            weapon=f + 180 if not st else f + 150,
                            weapon2=f + 200 if two else None,
                            hand=at(-3, 1), off=at(-4, 0) if two else None))
        return out
    if move == 'bash':
        out = []
        for i in range(5):
            rr = [-1, -2, 6, 6, 2][i]
            kw = {}
            if name == 'vanguard':
                g = {0: (rr + 1, 0), 1: (-3, 1 + rr // 2),
                     3: (-3, -4 - rr // 2)}[d]
                kw = dict(guard=g, weapon=r)
            elif two:
                kw = dict(weapon=f - 50 + i * 12, weapon2=f + 50 - i * 12,
                          hand=at(rr, -2), off=at(rr, 2))
            else:
                kw = dict(weapon=-90, hand=at(3, [0, -3, 1, 1, 0][i]),
                          glow=[0, 1, 3, 3, 1][i])
            out.append(hero(name, d, lean=[-1, -2, 2, 2, 1][i] * fx[0],
                            step=[0, -.4, .9, .9, .3][i],
                            crouch=[0, 1, 0, 0, 0][i], **kw))
        return out
    if move == 'ult':
        out = []
        for i in range(7):
            up = [1, 0, -1, -2, -2, -1, 0][i]
            out.append(hero(name, d, bob=up, crouch=[2, 1, 0, 0, 0, 0, 1][i],
                            hand=at(0, 0, base=[4, 1, -3, -6, -6, -3, 3][i]),
                            off=at(0, 0, base=[4, 1, -3, -6, -6, -3, 3][i])
                            if two else None,
                            weapon=-90, weapon2=-70 if two else None,
                            guard=None, glow=[0, 1, 2, 4, 5, 3, 1][i]))
        return out
    if move == 'hit':
        return [hero(name, d, lean=-2 * fx[0], bob=1, weapon=r + 25,
                     weapon2=r2, step=-.5, eyes=False),
                hero(name, d, lean=-3 * fx[0], bob=1, weapon=r + 40,
                     weapon2=r2, step=-.7, eyes=False),
                hero(name, d, lean=-1 * fx[0], weapon=r, weapon2=r2)]
    if move == 'death':
        out = []
        for i in range(6):
            if i < 3:
                out.append(hero(name, d, crouch=[1, 3, 4][i], bob=i,
                                weapon=r + 20 * i, weapon2=r2, eyes=False))
            else:
                t = [55, 85, 90][i - 3]
                p = hero(name, d, crouch=1, eyes=False, guard=False)
                q = p.rotated(t)
                m = Pix(SIZE, SIZE)
                # Lay it on the floor at the feet.
                rows = [y for y in range(SIZE)
                        if any(q.get(j, y)[3] for j in range(SIZE))]
                m.paste(q, 0, FOOT + 1 - rows[-1])
                out.append(m)
        return out
    raise KeyError(move)


MOVES = [('idle', 5, True), ('run', 14, True), ('atk1', 16, False),
         ('atk2', 16, False), ('atk3', 16, False), ('dash', 16, False),
         ('bash', 14, False), ('ult', 12, False), ('hit', 12, False),
         ('death', 10, False)]


def build(name):
    if name == 'archivist':
        idle = [hero(name, 1, bob=b, weapon=-90, hand=(-8, 4), glow=g)
                for b, g in ((0, 0), (0, 1), (1, 1), (1, 0))]
        talk = [hero(name, 1, bob=b, weapon=-90, hand=(-8, h), glow=g)
                for b, h, g in ((0, 3, 0), (0, 1, 1), (1, 0, 2), (0, 1, 1),
                                (0, 3, 0), (1, 4, 0))]
        return {'idle': (4, True, {0: idle, 1: idle, 3: idle}),
                'talk': (7, True, {0: talk, 1: talk, 3: talk})}
    return {m: (fps, loop, {d: frames(name, m, d) for d in (0, 1, 3)})
            for m, fps, loop in MOVES}


if __name__ == '__main__':
    look = sys.argv[1] if len(sys.argv) > 1 else None
    rows = []
    for n in LOOKS:
        a = build(n)
        if look:
            for m in ('idle', 'run', 'atk1', 'atk3', 'bash', 'death'):
                if m in a:
                    rows.append([f for d in (1, 0, 3)
                                 for f in a[m][2][d][:5]])
        else:
            save_sheet(n, a, (CX, FOOT))
    if look:
        contact(look, rows, scale=2)
