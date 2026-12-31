"""Sixteen-pixel icons for the HUD: abilities, classes and boons.

    python tools/pixel/icons.py [contact sheet.png]
"""

import math
import sys

from kit import Pix, contact, save_atlas, tone

TAU = 2 * math.pi
K = {
    'a': tone('steel', 1), 'b': tone('steel', 2), 'c': tone('steel', 3),
    'd': tone('steel', 4), 'g': tone('gold', 1), 'G': tone('gold', 2),
    'Y': tone('gold', 3), 'y': tone('gold', 4), 'w': tone('wood', 2),
    'W': tone('wood', 1), 'r': tone('red', 2), 'R': tone('red', 3),
    'q': tone('red', 1), 'o': tone('red', 4), 'v': tone('violet', 2),
    'V': tone('violet', 3), 'u': tone('violet', 4), 'l': tone('blue', 2),
    'L': tone('blue', 3), 'B': tone('blue', 4), 'p': tone('pink', 2),
    'P': tone('pink', 3), 't': tone('teal', 2), 'T': tone('teal', 3),
    'U': tone('teal', 4), 'f': tone('fire', 1), 'F': tone('fire', 2),
    'e': tone('fire', 3), 'E': tone('fire', 4), 'n': tone('green', 2),
    'N': tone('green', 3), 'k': tone('ink', 1), 'S': tone('snow', 4),
}


def art(rows, x=1, y=1):
    p = Pix(16, 16)
    p.grid(x, y, rows, K)
    return p.outline()


def burst(rays, inner, outer, core, a, b):
    p = Pix(16, 16)
    for k in range(rays):
        t = k / rays * TAU
        p.line(7.5 + math.cos(t) * inner, 7.5 + math.sin(t) * inner,
               7.5 + math.cos(t) * outer, 7.5 + math.sin(t) * outer,
               a if k % 2 else b)
    p.ellipse(7.5, 7.5, core, core, b)
    p.ellipse(7, 7, core * .6, core * .6, tone('snow', 4))
    return p.outline()


def rings(cols, gap=False):
    p = Pix(16, 16)
    for i, c in enumerate(cols):
        r = 6 - i * 2
        for k in range(40):
            t = k / 40 * TAU
            if gap and (k + i * 6) % 14 < 4:
                continue
            p.set(7.5 + math.cos(t) * r, 7.5 + math.sin(t) * r, c)
    return p.outline()


def swirl(cols):
    p = Pix(16, 16)
    for arm in range(3):
        for k in range(14):
            t = k * .24 + arm * TAU / 3
            r = 1 + k * .42
            p.rect(7.5 + math.cos(t) * r, 7.5 + math.sin(t) * r, 1 + (k < 9), 1,
                   cols[min(len(cols) - 1, k // 5)])
    return p.outline()


def stone(k):
    p = Pix(16, 16)
    for i in range(3):
        t = i / 3 * TAU - .5
        p.ellipse(7.5 + math.cos(t) * 4.6, 7.5 + math.sin(t) * 4.4, 2, 2,
                  [tone('teal', 1), tone('teal', 3), tone('teal', 4)])
    p.rect(7, 7, 2, 2, tone('gold', 3))
    return p.outline()


def build():
    return {
        # Vanguard
        'blade': art(['...........dc', '..........dcb', '.........dcb.',
                      '........dcb..', '.......dcb...', '......dcb....',
                      '.....dcb.....', 'Y...dcb......', 'gY.dcb.......',
                      '.gYcb........', '..wGY........', '.w..gY.......',
                      'Y....g.......']),
        'dash': art(['L....B.......', 'LL...BB......', '.LL...BB.....',
                     '..LL...BB....', '...LL...BB...', '....LL...BB..',
                     '...LL...BB...', '..LL...BB....', '.LL...BB.....',
                     'LL...BB......', 'L....B.......'], 2, 2),
        'shield': art(['..cddddddb..', '.cRRRRRRrrb.', 'cRRRRRRRrrrb',
                       'cRRRYYrrrrrb', 'cRRYYYYrrrrb', 'cRRYYYYrrrrb',
                       'cRRRYYrrrrqb', '.cRRRrrrrqb.', '.cRRRrrrqqb.',
                       '..cRRrrqqb..', '...crrqqb...', '....cbbb....'], 2, 2),
        'sun': burst(8, 4, 6.4, 3.4, tone('gold', 2), tone('gold', 3)),
        # Arcanist
        'bolt': art(['.........BSB', '........BSSB', '.......BSSB.',
                     '..l...LSSB..', '...l.LLSB...', '....LLLL....',
                     '...LLLL.l...', '..LLLL...l..', '.vLLL.......',
                     'vVvL........', 'Vvv.........', 'uVv.........'], 2, 2),
        'blink': rings([tone('violet', 2), tone('violet', 3),
                        tone('snow', 4)], True),
        'wave': rings([tone('blue', 2), tone('blue', 3), tone('blue', 4)]),
        'star': art(['......y......', '.....yYy.....', '.....yYY.....',
                     'yyyyyYYYYYYYG', '.yYYYYYYYYYG.', '..yYYYYYYYG..',
                     '...YYYYYYG...', '...YYYYYYG...', '..YYYYGYYYG..',
                     '..YYYG.GYYG..', '.YYG.....GYG.', '.GG.......GG.']),
        # Shadow
        'daggers': art(['d.........d.', 'cd.......dc.', '.cd.....dc..',
                        '..cd...dc...', '...cd.dc....', '....cdc.....',
                        '....dcd.....', '...dc.cd....', 'P.dc...cd.P.',
                        '.Pc.....cP..', '.kP.....Pk..', 'k.P.....P.k.'], 2, 2),
        'moon': art(['....uuuu....', '..uuVVu.....', '.uVVVu......',
                     '.uVVu.......', 'uVVVu.......', 'uVVVu.......',
                     'uVVVVu......', 'vVVVVVu...u.', '.vVVVVVuuuv.',
                     '.vvVVVVVVv..', '..vvvVVvv...', '....vvvv....'], 2, 2),
        'knives': art(['.....d......', '.....dc.....', 'd....dc....d',
                       'dc...dc...dc', '.dc..dc..dc.', '..dc.dc.dc..',
                       '...dcdcdc...', '....PPPP....', '.....kk.....',
                       '.....kk.....', '.....PP.....'], 2, 2),
        'cyclone': swirl([tone('snow', 4), tone('pink', 3), tone('pink', 2)]),
        # Boons
        'vitality': art(['..rR...Rrr..', '.rRoR.RRRrr.', 'rRooRRRRRrrq',
                         'rRoRRRRRRrrq', 'rRRRRRRRRrrq', '.rRRRRRRrrq.',
                         '..rRRRRrrq..', '...rRRrrq...', '....rrrq....',
                         '.....rq.....'], 2, 3),
        'swiftness': art(['....NNNN....', '...NNNNNn...', '..wWNNNnn...',
                          '..wwWNnn....', '..wwwWn.....', '..wwwwW.....',
                          '..wwwwwWWW..', '..wwwwwwwwW.', '..WWWWWWWWW.',
                          '.kk.kk.kk...'], 2, 3),
        'quickstep': art(['Y..Y..Y.....', 'YY.YY.YY....', '.YY.YY.YY...',
                          '..YY.YY.YY..', '...YY.YY.YY.', '....YY.YY.YY',
                          '...GG.GG.GG.', '..GG.GG.GG..', '.GG.GG.GG...',
                          'GG.GG.GG....', 'G..G..G.....'], 2, 2),
        'keenEdge': art(['.....rr.....', '.....rr.....', '...rrrrrr...',
                         '..rr....rr..', '..r..SS..r..', 'rrr.SRRS.rrr',
                         'rrr.SRRS.rrr', '..r..SS..r..', '..rr....rr..',
                         '...rrrrrr...', '.....rr.....', '.....rr.....'], 2, 2),
        'fury': art(['......EEEe..', '.....EEEe...', '....EEEe....',
                     '...EEEe.....', '..EEEeeeee..', '.EEEEEEee...',
                     '....EEee....', '...EEee.....', '...Eee......',
                     '..Eee.......', '..Ee........', '..e.........'], 2, 2),
        'bloodthirst': art(['.....R......', '.....RR.....', '....oRRr....',
                            '....oRRr....', '...oRRRrr...', '..oRRRRrrr..',
                            '..oRRRRrrr..', '.oRRRRRrrrq.', '.oRRRRRrrrq.',
                            '.rRRRRrrrrq.', '..rrrrrrqq..', '...qqqqq....'],
                           2, 2),
        'emberBrand': art(['.....F......', '....FF..F...', '....FeF.F...',
                           '...FFeFFF...', '.F.FeeeFF...', '.FFFeEeeFF..',
                           '.FeeEEEeeF..', '.FeEEEEEeF..', '.FeEEEEEeF..',
                           '..feEEEeF...', '...ffeff....'], 2, 2),
        'stormcall': art(['...LLLLL....', '..LBBBLLLL..', '.LBBLLLLLLl.',
                          'LLLLLLLLLlll', 'lllllllllll.', '....Ee......',
                          '...Ee.......', '..EEEEe.....', '....Ee......',
                          '...Ee.......', '...e........'], 2, 2),
        'wardstones': stone(0),
        'pause': art(['cccc..cccc', 'cbbb..cbbb', 'cbbb..cbbb', 'cbbb..cbbb',
                      'cbbb..cbbb', 'cbbb..cbbb', 'cbbb..cbbb', 'cbbb..cbbb',
                      'baaa..baaa'], 3, 3),
    }


if __name__ == '__main__':
    s = build()
    if len(sys.argv) > 1:
        v = list(s.values())
        contact(sys.argv[1], [v[:12], v[12:]], scale=6)
    else:
        save_atlas('icons', s)
