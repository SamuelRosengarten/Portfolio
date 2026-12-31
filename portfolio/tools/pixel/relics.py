"""The relic each realm drops, and the Archivist's portrait: pictures shown on
their own in cards, so they are saved plain, without a surface.

    python tools/pixel/relics.py [contact sheet.png]
"""

import math
import os
import sys

from heroes import HEADS, key_of
from kit import OUT, Pix, contact, save_webp, tone

TAU = 2 * math.pi


def lantern():
    p = Pix(48, 56)
    for k in range(28):
        a = math.pi + k / 27 * math.pi
        p.rect(23 + math.cos(a) * 11, 14 + math.sin(a) * 11, 2, 2,
               tone('gold', 3 if k < 16 else 2))
    for j, half in enumerate((3, 5, 7, 9, 11, 12)):
        for i in range(-half, half):
            p.set(24 + i, 11 + j, tone('gold', 4 if j == 0 else
                                       3 if i < -2 else 2 if i < 5 else 1))
    for y in range(17, 41):
        for i in range(-11, 11):
            u = abs(i) / 11
            k = 4 if u < .3 and 23 < y < 36 else 3 if u < .65 else 2
            p.set(24 + i, y, tone('fire', k))
        for x in (13, 20, 27, 34):
            p.rect(x, y, 1, 1, tone('gold', 1 if x > 24 else 2))
    p.ellipse(24, 32, 4, 6, tone('fire', 4))
    p.ellipse(24, 27, 2, 5, tone('fire', 4))
    for j, half in enumerate((12, 13, 13, 11, 8)):
        for i in range(-half, half):
            p.set(24 + i, 41 + j, tone('gold', 3 if i < -3 else 2 if i < 5
                                       else 1) if j else tone('gold', 4))
    # A small violet jewel: Synapse's own colour.
    p.rect(22, 42, 4, 3, tone('violet', 3))
    p.set(22, 42, tone('violet', 4))
    return p.outline()


def books():
    p = Pix(56, 52)
    for x, y, r, tilt in ((6, 10, 'blue', 0), (27, 14, 'green', 0)):
        for j in range(33):
            for i in range(22):
                k = 3 if i < 8 else 2
                if i < 3:
                    k = 1
                p.set(x + i, y + j, tone(r, k))
        p.rect(x + 3, y, 19, 1, tone(r, 4))
        p.rect(x + 2, y + 33, 20, 3, tone('paper', 3))
        p.rect(x + 2, y + 34, 20, 1, tone('paper', 1))
        p.rect(x + 1, y + 36, 21, 1, tone(r, 1))
        for a, b, w, h in ((5, 2, 15, 1), (5, 30, 15, 1), (5, 2, 1, 29),
                           (19, 2, 1, 29)):
            p.rect(x + a, y + b, w, h, tone('gold', 3 if h > 1 or b < 9
                                            else 2))
        p.ellipse(x + 12, y + 16, 5, 5, tone('gold', 2))
        p.ellipse(x + 12, y + 16, 3.6, 3.6, tone(r, 1))
        for k in range(8):
            a = k / 8 * TAU
            p.set(x + 12 + math.cos(a) * 2.4, y + 16 + math.sin(a) * 2.4,
                  tone('gold', 4))
    return p.outline()


def compass():
    p = Pix(56, 58)
    for k in range(20):
        a = k / 20 * TAU
        p.rect(27 + math.cos(a) * 4, 6 + math.sin(a) * 4, 2, 2,
               tone('gold', 3))
    p.rect(25, 9, 6, 5, tone('gold', 2))
    p.ellipse(28, 34, 21, 21, [tone('gold', 1), tone('gold', 2),
                               tone('gold', 3), tone('gold', 4)])
    p.ellipse(28, 34, 17, 17, tone('gold', 0))
    p.ellipse(28, 34, 16, 16, tone('paper', 3))
    p.ellipse(29, 35, 14, 14, tone('paper', 2))
    # Ten notches, one for each province.
    for k in range(10):
        a = k / 10 * TAU - math.pi / 2
        p.rect(27.5 + math.cos(a) * 13, 33.5 + math.sin(a) * 13, 2, 2,
               tone('red', 2))
    for j in range(12):
        half = 3 * (1 - j / 12)
        for i in range(-3, 4):
            if abs(i) <= half:
                p.set(28 + i + j * .5, 34 - j, tone('red', 3 if i < 0 else 2))
                p.set(28 + i - j * .5, 34 + j, tone('steel', 3 if i < 0
                                                    else 1))
    p.rect(27, 33, 3, 3, tone('gold', 4))
    p.line(17, 22, 22, 18, tone('snow', 4), 2)
    return p.outline()


def candles():
    p = Pix(56, 56)
    for x, h in ((16, 14), (38, 14)):
        p.rect(x - 2, 38 - h, 5, h, tone('bone', 3))
        p.rect(x + 1, 38 - h, 2, h, tone('bone', 2))
        p.rect(x - 2, 38 - h, 2, 6, tone('snow', 4))
        p.rect(x, 21, 1, 3, tone('ink', 1))
        for j in range(10):
            half = 3 * math.sin((j + 1) / 11 * math.pi) ** .8
            for i in range(-3, 4):
                if abs(i) <= half:
                    p.set(x + i, 21 - j, tone('fire', 4 if abs(i) < 1 and j < 6
                                              else 3 if j < 7 else 2))
        for j, half in enumerate((5, 6, 3, 2, 2, 3, 2, 2, 4, 6, 7, 8)):
            for i in range(-half, half + 1):
                k = 4 if i == -half and j < 2 else 3 if i < 0 else \
                    2 if i < half * .6 else 1
                p.set(x + i, 38 + j, tone('steel', k))
    return p.outline()


def portrait():
    """The Archivist up close: the sprite's own head, a size up."""
    p = Pix(24, 28)
    k = key_of('teal', 'gold', 'snow')
    for j in range(11):
        half = 7 + j * .5
        for i in range(-12, 12):
            if abs(i + .5) <= half:
                p.set(12 + i, 18 + j, tone('teal', 3 if i < -4 else
                                           2 if i < 4 else 1))
    p.rect(11, 20, 2, 8, tone('gold', 3))
    p.grid(6, 7, HEADS['archivist'][1], k)
    for i in (9, 14):
        p.rect(i, 17, 1, 5, tone('snow', 3))
    p.rect(10, 17, 4, 7, tone('snow', 4))
    p.rect(12, 18, 2, 5, tone('snow', 3))
    return p.outline()


if __name__ == '__main__':
    s = {'relic_synapse': lantern(), 'relic_centuries': books(),
         'relic_canada': compass(), 'relic_alef': candles(),
         'portrait_archivist': portrait()}
    if len(sys.argv) > 1:
        contact(sys.argv[1], [list(s.values())], scale=5)
    else:
        for name, p in s.items():
            # Five times over, so it stays sharp however it is fitted.
            im = p.im.resize((p.w * 5, p.h * 5), 0)
            save_webp(im, os.path.join(OUT, f'{name}.webp'))
