"""Level builder -> res://scripts/levels.gd (+ preview PNGs).
Legend:  # solid (grapple)  X solid (no grapple)  = one-way  ^ spikes  o ring
P start  C checkpoint  T turret  D drone  Y spinner  H heart  M memory fragment
E exit   G boss gate  B boss spawn  1-9 story triggers
"""
from PIL import Image, ImageDraw


class Map:
    def __init__(s, w, h):
        s.w, s.h = w, h
        s.g = [[' '] * w for _ in range(h)]

    def rect(s, x0, y0, x1, y1, ch='#'):
        for y in range(max(0, y0), min(s.h, y1 + 1)):
            for x in range(max(0, x0), min(s.w, x1 + 1)):
                s.g[y][x] = ch

    def put(s, x, y, ch):
        s.g[y][x] = ch

    def plat(s, x0, x1, y):
        s.rect(x0, y, x1, y, '=')

    def text(s):
        return "\n".join("".join(r) for r in s.g)


# --------------------------------------------------------------- prologue
def prologue():
    m = Map(160, 24)
    m.rect(0, 0, 1, 23)
    m.rect(0, 20, 159, 23)
    m.put(5, 19, 'P')
    m.put(9, 19, '1')
    m.rect(12, 18, 14, 19)
    m.rect(18, 17, 21, 19)
    m.rect(27, 20, 31, 22, ' ')
    m.rect(27, 22, 31, 22, '^')
    m.put(36, 19, '2')
    m.rect(44, 10, 62, 11)           # overhead bridge
    m.rect(46, 20, 60, 22, ' ')
    m.rect(46, 22, 60, 22, '^')
    m.put(64, 19, 'C')
    m.put(70, 19, '3')
    m.rect(76, 20, 95, 22, ' ')
    m.rect(76, 22, 95, 22, '^')
    for (x, y) in ((80, 13), (86, 12), (92, 13)):
        m.put(x, y, 'o')
    m.put(99, 19, '4')
    m.put(110, 19, 'T')
    m.put(117, 19, 'C')
    m.put(119, 19, '5')
    m.put(125, 12, 'D')
    m.put(131, 9, 'D')
    m.put(130, 19, '6')
    m.rect(135, 6, 135, 15)          # pillar
    m.rect(140, 6, 159, 23)          # cliff
    m.put(146, 5, 'M')
    m.put(150, 5, '7')
    m.put(156, 5, 'E')
    return m


# --------------------------------------------------------------- chapter 1 : steamworks
def steam():
    m = Map(190, 44)
    m.rect(0, 0, 1, 43)
    m.rect(0, 40, 75, 43)
    m.put(3, 39, 'P')
    m.rect(0, 26, 60, 28)             # factory roof (ceiling)
    m.rect(42, 26, 47, 28, 'X')
    m.plat(10, 14, 36)
    m.plat(17, 21, 32)
    m.put(24, 39, '1')
    m.rect(31, 39, 58, 39, '^')
    m.put(50, 29, 'T')
    m.put(36, 32, 'Y')
    m.put(62, 39, 'C')
    m.put(68, 39, '2')
    # vertical shaft
    m.rect(74, 10, 74, 36)
    m.rect(87, 10, 87, 43)
    m.rect(74, 40, 87, 43)
    for i, y in enumerate(range(36, 10, -4)):
        if i % 2 == 0:
            m.plat(76, 80, y)
        else:
            m.plat(81, 85, y)
    m.put(81, 27, 'o')
    m.put(80, 15, 'o')
    m.put(81, 22, 'Y')
    m.put(78, 33, 'M')
    # upper catwalk
    m.rect(74, 0, 140, 1)
    m.rect(87, 10, 97, 11)
    m.rect(105, 10, 118, 11)
    m.rect(124, 10, 140, 11)
    m.rect(88, 41, 140, 43, '^')
    m.rect(88, 42, 140, 43)
    m.rect(88, 41, 140, 41, '^')
    m.put(101, 5, 'o')
    m.put(121, 5, 'o')
    m.put(101, 8, 'M')
    m.put(92, 9, 'C')
    m.put(100, 6, 'D')
    m.put(113, 4, 'D')
    m.put(108, 9, 'C')
    m.put(116, 9, 'T')
    m.put(130, 9, 'T')
    m.rect(129, 2, 133, 2, 'X')
    # descent
    m.rect(140, 40, 150, 43)
    m.plat(142, 146, 20)
    m.plat(144, 148, 30)
    m.put(145, 39, 'C')
    # arena  (interior 151..188 x 19..39)
    m.rect(150, 16, 189, 18)
    m.rect(150, 16, 150, 36)
    m.rect(150, 37, 150, 39, 'G')
    m.rect(189, 16, 189, 43)
    m.rect(150, 40, 189, 43)
    for (x, y) in ((160, 28), (179, 28), (169, 24)):
        m.put(x, y, 'o')
    m.plat(156, 160, 34)
    m.plat(178, 182, 34)
    m.put(169, 27, 'B')
    return m


# --------------------------------------------------------------- chapter 2 : sky garden
def garden():
    m = Map(210, 36)
    m.rect(0, 26, 18, 35)
    m.rect(0, 0, 1, 25)
    m.put(4, 25, 'P')
    m.put(12, 25, '1')
    m.put(22, 14, 'o')
    m.rect(26, 24, 36, 27)
    m.put(33, 23, 'H')
    m.put(42, 12, 'o')
    m.put(48, 14, 'o')
    m.rect(52, 22, 64, 25)
    m.put(55, 21, 'C')
    m.put(61, 12, 'D')
    for (x, y) in ((70, 10), (77, 13), (84, 9), (91, 12), (98, 8), (105, 11)):
        m.put(x, y, 'o')
    m.put(80, 20, 'D')
    m.put(96, 18, 'D')
    m.rect(86, 23, 90, 24)
    m.put(88, 22, 'Y')
    m.put(98, 4, 'M')
    m.rect(112, 20, 126, 24)
    m.put(114, 19, 'C')
    m.put(120, 19, 'M')
    m.put(124, 19, '2')
    m.rect(128, 3, 160, 5)
    m.rect(140, 3, 146, 5, 'X')
    m.put(135, 6, 'T')
    m.put(153, 6, 'T')
    m.put(148, 14, 'D')
    m.rect(162, 22, 170, 35)
    m.put(164, 21, 'C')
    m.put(166, 21, 'H')
    # arena interior 171..208 x 2..21
    m.rect(170, 0, 209, 1)
    m.rect(170, 0, 170, 18)
    m.rect(170, 19, 170, 21, 'G')
    m.rect(209, 0, 209, 35)
    m.rect(170, 22, 209, 35)
    for (x, y) in ((180, 10), (199, 10), (189, 6)):
        m.put(x, y, 'o')
    m.plat(176, 181, 16)
    m.plat(196, 201, 16)
    m.put(189, 10, 'B')
    return m


# --------------------------------------------------------------- chapter 3 : archive (vertical)
def archive():
    m = Map(64, 110)
    m.rect(0, 0, 1, 109)
    m.rect(62, 0, 63, 109)
    m.rect(0, 106, 63, 109)
    m.put(6, 105, 'P')
    m.put(12, 105, '1')
    floors = [(94, 'R'), (82, 'L'), (70, 'R'), (58, 'L'), (46, 'R'), (34, 'L')]
    prev = 106
    for i, (fy, side) in enumerate(floors):
        if side == 'R':
            m.rect(2, fy, 49, fy + 1)
            xs = [(52, 57), (56, 60), (51, 55)]
        else:
            m.rect(14, fy, 61, fy + 1)
            xs = [(4, 9), (8, 12), (3, 7)]
        # zig-zag steps inside the band below the opening
        for k, dy in enumerate((3, 6, 9)):
            a, b = xs[k]
            m.plat(a, b, prev - dy)
        # checkpoint on top of each floor near start
        cx = 20 if side == 'R' else 40
        if i in (1, 3, 5):
            m.put(cx, fy - 1, 'C')
        prev = fy
    # enemies per band
    m.put(30, 100, 'Y')
    m.put(40, 88, 'T')
    m.put(25, 76, 'D')
    m.put(35, 64, 'Y')
    m.put(10, 64, 'D')
    m.put(45, 52, 'Y')
    m.put(20, 52, 'T')
    m.put(30, 40, 'D')
    m.put(50, 40, 'D')
    m.put(28, 30, 'Y')
    m.put(56, 75, 'M')
    m.put(6, 51, 'M')
    m.put(30, 69, 'H')
    m.put(36, 45, 'H')
    m.put(30, 81, '2')
    # band 7 below the arena
    m.plat(13, 20, 28)
    m.put(40, 33, 'C')
    # arena: interior 13..50 x 2..21, floor 22-23 with gate gap 14..19
    m.rect(2, 22, 61, 23)
    m.rect(14, 22, 19, 23, 'G')
    m.rect(2, 0, 12, 21)
    m.rect(51, 0, 61, 21)
    m.rect(13, 0, 50, 1)
    m.put(16, 17, 'o')
    for (x, y) in ((22, 9), (41, 9), (31, 5)):
        m.put(x, y, 'o')
    m.plat(18, 23, 15)
    m.plat(40, 45, 15)
    m.put(31, 9, 'B')
    return m


# --------------------------------------------------------------- final : heart
def heart():
    m = Map(110, 30)
    m.rect(0, 0, 1, 29)
    m.rect(0, 26, 67, 29)
    m.put(4, 25, 'P')
    m.put(8, 25, '1')
    m.rect(0, 10, 67, 12)
    m.rect(22, 10, 27, 12, 'X')
    m.rect(40, 10, 44, 12, 'X')
    m.rect(11, 26, 20, 27, ' ')
    m.rect(11, 27, 20, 27, '^')
    m.rect(11, 28, 20, 29)
    m.put(25, 18, 'Y')
    m.put(46, 19, 'Y')
    m.put(34, 25, 'T')
    m.put(56, 13, 'T')
    m.put(30, 25, 'C')
    m.rect(36, 23, 39, 25, 'X')
    m.plat(48, 52, 18)
    m.put(50, 17, 'M')
    m.put(62, 25, 'C')
    m.put(64, 25, '2')
    # arena interior 69..106 x 6..25
    m.rect(68, 0, 107, 5)
    m.rect(68, 0, 68, 22)
    m.rect(68, 23, 68, 25, 'G')
    m.rect(107, 0, 107, 29)
    m.rect(68, 26, 107, 29)
    for (x, y) in ((78, 15), (97, 15), (87, 10)):
        m.put(x, y, 'o')
    m.plat(74, 79, 20)
    m.plat(95, 100, 20)
    m.put(87, 13, 'B')
    return m


LEVELS = [
    ('prologue', 'town', 'town', prologue, None),
    ('steam', 'steam', 'steam', steam, dict(boss='kettle', arena=(151, 19, 188, 39))),
    ('garden', 'garden', 'garden', garden, dict(boss='vesper', arena=(171, 2, 208, 21))),
    ('archive', 'archive', 'archive', archive, dict(boss='noor', arena=(13, 2, 50, 21))),
    ('heart', 'heart', 'final', heart, dict(boss='core', arena=(69, 6, 106, 25))),
]

COLORS = {'#': (120, 100, 140), 'X': (60, 60, 80), '=': (220, 180, 100), '^': (255, 80, 80), 'o': (255, 200, 0),
          'P': (0, 255, 0), 'C': (0, 200, 255), 'T': (255, 0, 255), 'D': (255, 100, 200), 'Y': (255, 140, 0),
          'H': (255, 0, 100), 'M': (255, 255, 255), 'E': (0, 255, 120), 'G': (150, 150, 0), 'B': (255, 0, 0)}

if __name__ == '__main__':
    out = ['# Generated by gen/levels.py — level layouts', 'extends RefCounted', '', 'const MAPS := {']
    for name, theme, music, fn, boss in LEVELS:
        m = fn()
        out.append(f'\t"{name}": """')
        out.append(m.text())
        out.append('""",')
        im = Image.new('RGB', (m.w * 4, m.h * 4), (250, 240, 245))
        d = ImageDraw.Draw(im)
        for y in range(m.h):
            for x in range(m.w):
                c = m.g[y][x]
                if c != ' ':
                    col = COLORS.get(c, (0, 0, 0))
                    d.rectangle([x * 4, y * 4, x * 4 + 3, y * 4 + 3], fill=col)
        im.save(f'/tmp/map_{name}.png')
    out.append('}')
    open('/home/claude/lumi/scripts/levels.gd', 'w').write("\n".join(out) + "\n")
    print('levels written')
