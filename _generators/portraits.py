"""Procedural anime-style portraits for Lumi & the Clockwork Sky (cairo)."""
import cairocffi as cairo, math, os, random

W, H = 420, 500
OUT = "/home/claude/lumi/assets/portraits"
os.makedirs(OUT, exist_ok=True)


def hexc(h, a=1.0):
    h = h.lstrip('#')
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)


def mix(c1, c2, t):
    return tuple(c1[i] * (1 - t) + c2[i] * t for i in range(4))


def darker(c, k=0.55):
    return (c[0] * k, c[1] * k, c[2] * k, c[3])


def smooth_path(cr, pts, closed=True, tension=0.5):
    n = len(pts)
    if n < 2:
        return
    cr.move_to(*pts[0])
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        p0 = pts[(i - 1) % n] if (closed or i > 0) else pts[i]
        p1 = pts[i]
        p2 = pts[(i + 1) % n]
        p3 = pts[(i + 2) % n] if (closed or i + 2 < n) else p2
        c1 = (p1[0] + (p2[0] - p0[0]) * tension / 3, p1[1] + (p2[1] - p0[1]) * tension / 3)
        c2 = (p2[0] - (p3[0] - p1[0]) * tension / 3, p2[1] - (p3[1] - p1[1]) * tension / 3)
        cr.curve_to(*c1, *c2, *p2)
    if closed:
        cr.close_path()


def fill_stroke(cr, fill, line=None, lw=4.0):
    cr.set_source_rgba(*fill)
    if line is not None:
        cr.fill_preserve()
        cr.set_source_rgba(*line)
        cr.set_line_width(lw)
        cr.set_line_join(cairo.LINE_JOIN_ROUND)
        cr.stroke()
    else:
        cr.fill()


def ellipse(cr, x, y, rx, ry, rot=0.0):
    cr.save()
    cr.translate(x, y)
    cr.rotate(rot)
    cr.scale(rx, ry)
    cr.arc(0, 0, 1, 0, 2 * math.pi)
    cr.restore()


def lin_grad(x0, y0, x1, y1, stops):
    g = cairo.LinearGradient(x0, y0, x1, y1)
    for t, c in stops:
        g.add_color_stop_rgba(t, *c)
    return g


def rad_grad(x, y, r0, r1, stops):
    g = cairo.RadialGradient(x, y, r0, x, y, r1)
    for t, c in stops:
        g.add_color_stop_rgba(t, *c)
    return g


INK = hexc('#2a2140')

# ------------------------------------------------------------------ human parts
CX, CY = 210, 215  # head center
HR = 112           # head radius


def face_path(cr):
    pts = [(CX - HR * 0.93, CY - 20), (CX - HR * 0.88, CY + 40), (CX - HR * 0.62, CY + 92),
           (CX - HR * 0.25, CY + 122), (CX, CY + 130), (CX + HR * 0.25, CY + 122),
           (CX + HR * 0.62, CY + 92), (CX + HR * 0.88, CY + 40), (CX + HR * 0.93, CY - 20),
           (CX + HR * 0.7, CY - 95), (CX, CY - 118), (CX - HR * 0.7, CY - 95)]
    smooth_path(cr, pts)


def draw_body(cr, p):
    """Neck, shoulders and outfit."""
    skin = p['skin']
    # neck
    cr.rectangle(CX - 26, CY + 100, 52, 70)
    fill_stroke(cr, mix(skin, hexc('#d9a0a0'), 0.25), INK, 3.5)
    # torso
    top = CY + 150
    pts = [(CX - 60, top), (CX - 150, top + 40), (CX - 185, H + 20), (CX + 185, H + 20),
           (CX + 150, top + 40), (CX + 60, top)]
    smooth_path(cr, pts, tension=0.25)
    cr.set_source(lin_grad(0, top, 0, H, [(0, p['cloth']), (1, darker(p['cloth'], 0.8))]))
    cr.fill_preserve()
    cr.set_source_rgba(*INK)
    cr.set_line_width(4)
    cr.stroke()
    # trim lines
    if p.get('trim'):
        cr.set_source_rgba(*p['trim'])
        cr.set_line_width(7)
        cr.move_to(CX - 4, top + 15)
        cr.line_to(CX - 4, H)
        cr.stroke()
        cr.move_to(CX - 145, top + 60)
        cr.curve_to(CX - 120, top + 50, CX - 90, top + 50, CX - 70, top + 30)
        cr.stroke()
        cr.move_to(CX + 145, top + 60)
        cr.curve_to(CX + 120, top + 50, CX + 90, top + 50, CX + 70, top + 30)
        cr.stroke()


def draw_mech_arm(cr):
    # Lumi's mechanical arm on viewer's right shoulder
    x, y = CX + 150, CY + 205
    cr.save()
    smooth_path(cr, [(x - 30, y - 15), (x + 20, y - 30), (x + 48, y + 10), (x + 40, y + 120),
                     (x - 10, y + 130), (x - 35, y + 40)], tension=0.4)
    cr.set_source(lin_grad(x - 30, 0, x + 50, 0, [(0, hexc('#6b7090')), (0.5, hexc('#4a4e63')), (1, hexc('#2f3245'))]))
    cr.fill_preserve()
    cr.set_source_rgba(*INK)
    cr.set_line_width(4)
    cr.stroke()
    # plating seams + glow line
    cr.set_source_rgba(*hexc('#ff6fa8'))
    cr.set_line_width(4)
    cr.move_to(x - 14, y + 5)
    cr.curve_to(x + 5, y + 40, x + 6, y + 80, x - 4, y + 118)
    cr.stroke()
    cr.set_source(rad_grad(x + 6, y + 4, 0, 22, [(0, hexc('#ffd1e3', 1)), (0.5, hexc('#ff6fa8', 0.8)), (1, hexc('#ff6fa8', 0))]))
    cr.arc(x + 6, y + 4, 22, 0, 6.3)
    cr.fill()
    cr.set_source_rgba(*hexc('#fff0f6'))
    cr.arc(x + 6, y + 4, 6, 0, 6.3)
    cr.fill()
    cr.restore()


def draw_scarf(cr, col):
    top = CY + 130
    # wrap
    smooth_path(cr, [(CX - 78, top + 5), (CX, top - 12), (CX + 78, top + 5), (CX + 84, top + 40),
                     (CX, top + 52), (CX - 84, top + 40)], tension=0.5)
    cr.set_source(lin_grad(0, top - 12, 0, top + 52, [(0, mix(col, hexc('#ffffff'), 0.2)), (1, darker(col, 0.75))]))
    cr.fill_preserve()
    cr.set_source_rgba(*INK)
    cr.set_line_width(4)
    cr.stroke()
    # tail
    smooth_path(cr, [(CX - 40, top + 40), (CX - 10, top + 45), (CX - 30, top + 140), (CX - 60, top + 200),
                     (CX - 85, top + 190), (CX - 62, top + 120)], tension=0.4)
    cr.set_source_rgba(*darker(col, 0.88))
    cr.fill_preserve()
    cr.set_source_rgba(*INK)
    cr.stroke()
    # folds
    cr.set_source_rgba(*darker(col, 0.6))
    cr.set_line_width(2.5)
    for k in range(3):
        cr.move_to(CX - 50 + k * 45, top + 2)
        cr.curve_to(CX - 40 + k * 45, top + 20, CX - 45 + k * 45, top + 30, CX - 52 + k * 45, top + 44)
        cr.stroke()


def draw_face(cr, p):
    skin = p['skin']
    face_path(cr)
    cr.set_source(lin_grad(0, CY - 110, 0, CY + 130, [(0, mix(skin, hexc('#ffffff'), 0.15)), (1, skin)]))
    cr.fill_preserve()
    cr.set_source_rgba(*INK)
    cr.set_line_width(4)
    cr.stroke()
    # ears hint
    for s in (-1, 1):
        ellipse(cr, CX + s * HR * 0.92, CY + 30, 14, 22)
        fill_stroke(cr, mix(skin, hexc('#e8a0a0'), 0.2), INK, 3)


def draw_eyes(cr, p, expr):
    iris = p['eye']
    ey = CY + 30
    for s in (-1, 1):
        ex = CX + s * 47
        cr.save()
        if expr in ('happy',):
            # closed happy arcs
            cr.set_source_rgba(*INK)
            cr.set_line_width(6)
            cr.set_line_cap(cairo.LINE_CAP_ROUND)
            cr.move_to(ex - 24, ey + 8)
            cr.curve_to(ex - 12, ey - 16, ex + 12, ey - 16, ex + 24, ey + 8)
            cr.stroke()
            cr.restore()
            continue
        rx, ry = 25, 33
        if expr == 'surprised':
            ry = 36
        if expr in ('sad', 'cry'):
            ry = 28
        if expr == 'determined':
            ry = 27
        # white
        ellipse(cr, ex, ey, rx, ry)
        cr.set_source_rgba(*hexc('#ffffff'))
        cr.fill()
        # iris
        irx, iry = (rx - 4, ry - 3) if expr != 'surprised' else (rx - 9, ry - 9)
        ellipse(cr, ex + s * 1, ey + 3, irx, iry)
        cr.set_source(lin_grad(0, ey - iry, 0, ey + iry, [(0, darker(iris, 0.35)), (0.55, iris), (1, mix(iris, hexc('#ffffff'), 0.45))]))
        cr.fill()
        # pupil
        ellipse(cr, ex + s * 1, ey + 2, irx * 0.45, iry * 0.5)
        cr.set_source_rgba(*darker(iris, 0.18))
        cr.fill()
        # highlights
        cr.set_source_rgba(1, 1, 1, 0.95)
        ellipse(cr, ex - 8, ey - 10, 7.5, 9)
        cr.fill()
        ellipse(cr, ex + 9, ey + 14, 4, 4)
        cr.fill()
        if expr == 'cry':
            cr.set_source_rgba(1, 1, 1, 0.6)
            ellipse(cr, ex + 2, ey + 22, 14, 4)
            cr.fill()
        # upper lid / lash
        cr.set_source_rgba(*INK)
        cr.set_line_width(7)
        cr.set_line_cap(cairo.LINE_CAP_ROUND)
        if expr == 'determined':
            cr.move_to(ex - s * 28, ey - ry + 8)
            cr.curve_to(ex - s * 10, ey - ry + 2, ex + s * 10, ey - ry + 6, ex + s * 29, ey - ry + 14)
        elif expr in ('sad', 'cry'):
            cr.move_to(ex - s * 28, ey - ry + 12)
            cr.curve_to(ex - s * 10, ey - ry - 2, ex + s * 10, ey - ry - 2, ex + s * 29, ey - ry + 4)
        else:
            cr.move_to(ex - 28, ey - ry + 10)
            cr.curve_to(ex - 14, ey - ry - 6, ex + 14, ey - ry - 6, ex + 28, ey - ry + 10)
        cr.stroke()
        # outer lash flick
        cr.set_line_width(4)
        cr.move_to(ex + s * 27, ey - ry + 10)
        cr.line_to(ex + s * 35, ey - ry + 2)
        cr.stroke()
        # lower lash
        cr.set_line_width(2.5)
        cr.move_to(ex - 14, ey + ry - 2)
        cr.curve_to(ex - 5, ey + ry + 2, ex + 5, ey + ry + 2, ex + 14, ey + ry - 2)
        cr.stroke()
        cr.restore()


def draw_brows(cr, p, expr):
    col = darker(p['hair'], 0.55)
    cr.set_source_rgba(*col)
    cr.set_line_width(5)
    cr.set_line_cap(cairo.LINE_CAP_ROUND)
    by = CY - 18
    for s in (-1, 1):
        bx = CX + s * 47
        if expr in ('sad', 'cry', 'worried'):
            cr.move_to(bx - s * 20, by + 2)
            cr.curve_to(bx - s * 5, by + 2, bx + s * 8, by + 8, bx + s * 22, by + 14)
            # inner raised
            cr.stroke()
            continue
        if expr == 'determined' or expr == 'angry':
            cr.move_to(bx - s * 22, by + 14)
            cr.line_to(bx + s * 22, by + 2)
            cr.stroke()
            continue
        dy = -8 if expr == 'surprised' else 0
        cr.move_to(bx - 20, by + 6 + dy)
        cr.curve_to(bx - 8, by - 2 + dy, bx + 8, by - 2 + dy, bx + 20, by + 5 + dy)
        cr.stroke()


def draw_mouth(cr, expr):
    my = CY + 92
    cr.set_source_rgba(*INK)
    cr.set_line_width(4)
    cr.set_line_cap(cairo.LINE_CAP_ROUND)
    if expr == 'happy':
        cr.move_to(CX - 18, my - 4)
        cr.curve_to(CX - 10, my + 14, CX + 10, my + 14, CX + 18, my - 4)
        cr.close_path()
        cr.set_source_rgba(*hexc('#c9455e'))
        cr.fill_preserve()
        cr.set_source_rgba(*INK)
        cr.stroke()
        ellipse(cr, CX, my + 6, 7, 3)
        cr.set_source_rgba(*hexc('#ff98a8'))
        cr.fill()
    elif expr == 'surprised':
        ellipse(cr, CX, my + 2, 9, 12)
        cr.set_source_rgba(*hexc('#c9455e'))
        cr.fill_preserve()
        cr.set_source_rgba(*INK)
        cr.stroke()
    elif expr in ('sad', 'cry'):
        cr.move_to(CX - 13, my + 6)
        cr.curve_to(CX - 5, my - 4, CX + 5, my - 4, CX + 13, my + 6)
        cr.stroke()
    elif expr == 'determined' or expr == 'angry':
        cr.move_to(CX - 14, my + 2)
        cr.line_to(CX + 14, my - 1)
        cr.stroke()
    elif expr == 'smile':
        cr.move_to(CX - 14, my - 2)
        cr.curve_to(CX - 6, my + 8, CX + 6, my + 8, CX + 14, my - 2)
        cr.stroke()
    else:
        cr.move_to(CX - 9, my)
        cr.curve_to(CX - 3, my + 4, CX + 3, my + 4, CX + 9, my)
        cr.stroke()


def draw_blush(cr, strength=0.45):
    for s in (-1, 1):
        cr.set_source(rad_grad(CX + s * 62, CY + 72, 0, 30, [(0, hexc('#ff7d9c', strength)), (1, hexc('#ff7d9c', 0))]))
        ellipse(cr, CX + s * 62, CY + 72, 30, 18)
        cr.fill()
        cr.set_source_rgba(*hexc('#ff6688', 0.5))
        cr.set_line_width(2)
        for k in range(3):
            cr.move_to(CX + s * 50 + k * 8 - 4, CY + 76)
            cr.line_to(CX + s * 50 + k * 8 + 2, CY + 68)
            cr.stroke()


def draw_tears(cr):
    for s in (-1, 1):
        x = CX + s * 40
        y = CY + 58
        smooth_path(cr, [(x - 5, y), (x + 5, y), (x + 7, y + 40), (x, y + 60), (x - 7, y + 40)], tension=0.5)
        cr.set_source(lin_grad(0, y, 0, y + 60, [(0, hexc('#bdf3ff', 0.9)), (1, hexc('#7fd8ff', 0.5))]))
        cr.fill_preserve()
        cr.set_source_rgba(*hexc('#4aa8d8', 0.8))
        cr.set_line_width(2)
        cr.stroke()


def hair_back(cr, p):
    col = p['hair']
    style = p['style']
    if style == 'lumi':
        pts = [(CX - 125, CY - 60), (CX - 140, CY + 80), (CX - 128, CY + 230), (CX - 80, CY + 260),
               (CX + 80, CY + 260), (CX + 130, CY + 220), (CX + 142, CY + 80), (CX + 125, CY - 60),
               (CX, CY - 150)]
    elif style == 'noor':
        pts = [(CX - 128, CY - 60), (CX - 150, CY + 120), (CX - 160, H + 10), (CX + 160, H + 10),
               (CX + 150, CY + 120), (CX + 128, CY - 60), (CX, CY - 152)]
    elif style == 'vesper':
        # buns
        for s in (-1, 1):
            ellipse(cr, CX + s * 112, CY - 105, 50, 48)
            cr.set_source(lin_grad(0, CY - 150, 0, CY - 60, [(0, mix(col, hexc('#ffffff'), 0.25)), (1, darker(col, 0.8))]))
            cr.fill_preserve()
            cr.set_source_rgba(*INK)
            cr.set_line_width(4)
            cr.stroke()
        pts = [(CX - 124, CY - 50), (CX - 132, CY + 110), (CX - 100, CY + 150), (CX + 100, CY + 150),
               (CX + 132, CY + 110), (CX + 124, CY - 50), (CX, CY - 148)]
    else:  # papa short
        pts = [(CX - 122, CY - 40), (CX - 128, CY + 60), (CX - 100, CY + 70), (CX + 100, CY + 70),
               (CX + 128, CY + 60), (CX + 122, CY - 40), (CX, CY - 150)]
    smooth_path(cr, pts, tension=0.45)
    cr.set_source(lin_grad(0, CY - 150, 0, CY + 260, [(0, col), (1, darker(col, 0.72))]))
    cr.fill_preserve()
    cr.set_source_rgba(*INK)
    cr.set_line_width(4)
    cr.stroke()


def hair_front(cr, p):
    col = p['hair']
    style = p['style']
    shade = darker(col, 0.78)
    rnd = random.Random(hash(style) & 0xffff)
    # cap
    smooth_path(cr, [(CX - 128, CY + 10), (CX - 120, CY - 80), (CX - 60, CY - 140), (CX, CY - 150),
                     (CX + 60, CY - 140), (CX + 120, CY - 80), (CX + 128, CY + 10), (CX + 100, CY - 40),
                     (CX, CY - 60), (CX - 100, CY - 40)], tension=0.35)
    cr.set_source(lin_grad(0, CY - 150, 0, CY, [(0, mix(col, hexc('#ffffff'), 0.2)), (1, col)]))
    cr.fill()
    # bangs: pointed strands
    n = 7 if style != 'papa' else 6
    span = 230
    for i in range(n):
        t = i / (n - 1)
        bx = CX - span / 2 + t * span
        tipy = CY + (8 if style != 'papa' else -25) + rnd.uniform(-10, 18) + (abs(t - 0.5) * 60 if style == 'papa' else 0)
        if style == 'lumi' and i == 2:
            tipy += 18
        w = span / (n - 1) * 0.75
        tipx = bx + rnd.uniform(-10, 10) + (t - 0.5) * 25
        cr.move_to(bx - w, CY - 70)
        cr.curve_to(bx - w * 0.6, CY - 20, tipx - 6, tipy - 25, tipx, tipy)
        cr.curve_to(tipx + 6, tipy - 25, bx + w * 0.6, CY - 20, bx + w, CY - 70)
        cr.close_path()
        cr.set_source(lin_grad(0, CY - 70, 0, tipy, [(0, col), (1, shade)]))
        cr.fill_preserve()
        cr.set_source_rgba(*INK)
        cr.set_line_width(3)
        cr.stroke()
    # side locks
    if style in ('lumi', 'vesper', 'noor'):
        for s in (-1, 1):
            ln = 190 if style == 'lumi' and s == -1 else (120 if style == 'vesper' else 210)
            x0 = CX + s * 112
            cr.move_to(x0 - s * 10, CY - 60)
            cr.curve_to(x0 + s * 22, CY + 20, x0 + s * 18, CY + ln * 0.6, x0 + s * 4, CY + ln)
            cr.curve_to(x0 - s * 18, CY + ln * 0.6, x0 - s * 26, CY + 20, x0 - s * 30, CY - 40)
            cr.close_path()
            cr.set_source(lin_grad(0, CY - 60, 0, CY + ln, [(0, col), (1, shade)]))
            cr.fill_preserve()
            cr.set_source_rgba(*INK)
            cr.set_line_width(3.5)
            cr.stroke()
    # outline of cap
    smooth_path(cr, [(CX - 128, CY + 10), (CX - 120, CY - 80), (CX - 60, CY - 140), (CX, CY - 150),
                     (CX + 60, CY - 140), (CX + 120, CY - 80), (CX + 128, CY + 10)], closed=False, tension=0.35)
    cr.set_source_rgba(*INK)
    cr.set_line_width(4)
    cr.stroke()
    # shine band
    cr.set_source_rgba(1, 1, 1, 0.55)
    cr.set_line_width(7)
    cr.set_line_cap(cairo.LINE_CAP_ROUND)
    for k in range(4):
        a0 = math.pi * (1.18 + k * 0.17)
        cr.arc(CX, CY - 20, 110, a0, a0 + 0.1)
        cr.stroke()
    # ahoge
    if style in ('lumi', 'papa'):
        cr.move_to(CX + 5, CY - 148)
        cr.curve_to(CX + 30, CY - 200, CX + 70, CY - 190, CX + 60, CY - 165)
        cr.curve_to(CX + 50, CY - 185, CX + 25, CY - 180, CX + 18, CY - 146)
        cr.close_path()
        fill_stroke(cr, col, INK, 3)


def gear_pin(cr, x, y, r, col):
    cr.save()
    cr.translate(x, y)
    for i in range(8):
        a = i * math.pi / 4
        cr.save()
        cr.rotate(a)
        cr.rectangle(-r * 0.22, -r * 1.25, r * 0.44, r * 0.5)
        cr.restore()
    cr.arc(0, 0, r, 0, 6.3)
    cr.set_source_rgba(*col)
    cr.fill()
    cr.arc(0, 0, r * 0.4, 0, 6.3)
    cr.set_source_rgba(*darker(col, 0.6))
    cr.fill()
    cr.restore()


def glasses(cr, round_=True):
    cr.set_source_rgba(*hexc('#3a2b2b'))
    cr.set_line_width(4)
    for s in (-1, 1):
        ellipse(cr, CX + s * 47, CY + 30, 36, 33)
        cr.stroke()
        cr.set_source_rgba(1, 1, 1, 0.18)
        ellipse(cr, CX + s * 47, CY + 30, 34, 31)
        cr.fill()
        cr.set_source_rgba(*hexc('#3a2b2b'))
    cr.move_to(CX - 12, CY + 26)
    cr.curve_to(CX - 4, CY + 20, CX + 4, CY + 20, CX + 12, CY + 26)
    cr.stroke()


def human(name, p, expr):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    cr = cairo.Context(surf)
    hair_back(cr, p)
    draw_body(cr, p)
    if p['style'] == 'lumi':
        draw_mech_arm(cr)
    if p.get('scarf'):
        draw_scarf(cr, p['scarf'])
    if p['style'] == 'vesper':
        # porcelain neck joint
        cr.set_source_rgba(*INK)
        cr.set_line_width(2)
        cr.move_to(CX - 24, CY + 140)
        cr.line_to(CX + 24, CY + 140)
        cr.stroke()
        # collar ruffle
        for i in range(7):
            ellipse(cr, CX - 72 + i * 24, CY + 160, 16, 12)
            fill_stroke(cr, hexc('#ffffff'), INK, 2.5)
        # ribbon
        smooth_path(cr, [(CX, CY + 168), (CX - 40, CY + 150), (CX - 42, CY + 190)], tension=0.2)
        fill_stroke(cr, hexc('#5fc49a'), INK, 3)
        smooth_path(cr, [(CX, CY + 168), (CX + 40, CY + 150), (CX + 42, CY + 190)], tension=0.2)
        fill_stroke(cr, hexc('#5fc49a'), INK, 3)
    if p['style'] == 'noor':
        cr.set_source_rgba(*hexc('#f2c14e'))
        cr.set_line_width(6)
        cr.move_to(CX - 60, CY + 160)
        cr.line_to(CX, CY + 230)
        cr.line_to(CX + 60, CY + 160)
        cr.stroke()
        gear_pin(cr, CX, CY + 232, 10, hexc('#f2c14e'))
    if p['style'] == 'papa':
        # coat collar
        for s in (-1, 1):
            smooth_path(cr, [(CX + s * 40, CY + 150), (CX + s * 95, CY + 170), (CX + s * 40, CY + 260)], tension=0.1)
            fill_stroke(cr, darker(p['cloth'], 0.85), INK, 3.5)
        # pen in pocket
        cr.rectangle(CX + 90, CY + 220, 8, 40)
        fill_stroke(cr, hexc('#e8384f'), INK, 2)
    draw_face(cr, p)
    if p['style'] == 'papa':
        # stubble
        cr.set_source_rgba(*hexc('#6b4a3a', 0.25))
        rnd = random.Random(3)
        for i in range(120):
            a = rnd.uniform(0.15, math.pi - 0.15)
            rr = rnd.uniform(0.75, 1.0)
            x = CX + math.cos(a) * HR * 0.7 * rr
            y = CY + 60 + math.sin(a) * 65 * rr
            cr.arc(x, y, 1.2, 0, 6.3)
            cr.fill()
    draw_eyes(cr, p, expr)
    draw_brows(cr, p, expr)
    # nose
    cr.set_source_rgba(*darker(p['skin'], 0.7))
    cr.set_line_width(2.5)
    cr.move_to(CX + 2, CY + 62)
    cr.line_to(CX - 2, CY + 68)
    cr.stroke()
    draw_mouth(cr, expr)
    if expr in ('happy', 'cry', 'smile', 'neutral', 'surprised', 'sad'):
        draw_blush(cr, 0.55 if expr in ('happy', 'cry') else 0.35)
    if expr == 'cry':
        draw_tears(cr)
    if p.get('glasses'):
        glasses(cr)
    hair_front(cr, p)
    if p['style'] == 'lumi':
        gear_pin(cr, CX - 92, CY - 92, 15, hexc('#ffcf5c'))
    if p['style'] == 'vesper':
        # flower hairpin
        for i in range(5):
            a = i * 2 * math.pi / 5
            ellipse(cr, CX + 100 + math.cos(a) * 12, CY - 70 + math.sin(a) * 12, 10, 10)
            fill_stroke(cr, hexc('#ffb3c8'), INK, 2)
        cr.arc(CX + 100, CY - 70, 6, 0, 6.3)
        cr.set_source_rgba(*hexc('#ffe07a'))
        cr.fill()
    if p.get('glitch'):
        glitchify(surf, p['glitch'])
    surf.write_to_png(f"{OUT}/{name}_{expr}.png")


def glitchify(surf, amount):
    """Tint + scanline + slice displacement for the corrupted Heart Engine."""
    import numpy as np
    surf.flush()
    w, h = surf.get_width(), surf.get_height()
    buf = surf.get_data()
    a = np.ndarray(shape=(h, w, 4), dtype=np.uint8, buffer=buf).copy()
    rnd = np.random.default_rng(7)
    out = a.copy()
    for _ in range(int(14 * amount)):
        y0 = rnd.integers(0, h - 20)
        hh = rnd.integers(4, 18)
        dx = int(rnd.integers(-18, 18) * amount)
        out[y0:y0 + hh] = np.roll(a[y0:y0 + hh], dx, axis=1)
    # chroma split (BGRA)
    out[..., 0] = np.roll(out[..., 0], 4, axis=1)
    out[..., 2] = np.roll(out[..., 2], -4, axis=1)
    out[::3, :, :3] = (out[::3, :, :3] * 0.75).astype(np.uint8)
    np.ndarray(shape=(h, w, 4), dtype=np.uint8, buffer=buf)[:] = out
    surf.mark_dirty()


# ------------------------------------------------------------------ robots
def pip(expr):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    cr = cairo.Context(surf)
    cx, cy = 210, 260
    # propeller
    cr.set_source_rgba(*INK)
    cr.set_line_width(5)
    cr.move_to(cx, cy - 120)
    cr.line_to(cx, cy - 160)
    cr.stroke()
    for s in (-1, 1):
        ellipse(cr, cx + s * 48, cy - 165, 50, 10, s * 0.08)
        fill_stroke(cr, hexc('#9fe8ff'), INK, 3.5)
    cr.arc(cx, cy - 162, 10, 0, 6.3)
    fill_stroke(cr, hexc('#ff6fa8'), INK, 3)
    # body
    cr.arc(cx, cy, 130, 0, 6.3)
    cr.set_source(rad_grad(cx - 40, cy - 50, 10, 170, [(0, hexc('#ffffff')), (0.7, hexc('#e9eef8')), (1, hexc('#b9c2da'))]))
    cr.fill_preserve()
    cr.set_source_rgba(*INK)
    cr.set_line_width(5)
    cr.stroke()
    # ear fins
    for s in (-1, 1):
        smooth_path(cr, [(cx + s * 120, cy - 40), (cx + s * 170, cy - 70), (cx + s * 160, cy + 10), (cx + s * 125, cy + 30)], tension=0.3)
        fill_stroke(cr, hexc('#ff8fb8'), INK, 4)
    # screen
    ellipse(cr, cx, cy + 5, 92, 74)
    cr.set_source(lin_grad(0, cy - 70, 0, cy + 80, [(0, hexc('#1d2340')), (1, hexc('#2c3766'))]))
    cr.fill_preserve()
    cr.set_source_rgba(*INK)
    cr.stroke()
    eye = hexc('#6ff5ff')
    cr.set_source_rgba(*eye)
    if expr == 'happy':
        cr.set_line_width(14)
        cr.set_line_cap(cairo.LINE_CAP_ROUND)
        cr.arc(cx, cy + 30, 40, math.pi * 1.15, math.pi * 1.85)
        cr.stroke()
    elif expr == 'sad':
        ellipse(cr, cx, cy + 15, 34, 30)
        cr.fill()
        cr.set_source_rgba(*hexc('#1d2340'))
        cr.rectangle(cx - 50, cy - 40, 100, 38)
        cr.fill()
        cr.set_source_rgba(*hexc('#bdf3ff', 0.9))
        ellipse(cr, cx + 30, cy + 55, 6, 10)
        cr.fill()
    elif expr == 'worried':
        ellipse(cr, cx, cy + 8, 30, 38)
        cr.fill()
        cr.set_source_rgba(*hexc('#1d2340'))
        cr.move_to(cx - 50, cy - 50)
        cr.line_to(cx + 50, cy - 50)
        cr.line_to(cx + 50, cy - 18)
        cr.close_path()
        cr.fill()
    else:
        ellipse(cr, cx, cy + 5, 34, 42)
        cr.fill()
        cr.set_source_rgba(1, 1, 1, 0.9)
        ellipse(cr, cx - 10, cy - 12, 10, 12)
        cr.fill()
    # screen glare
    cr.set_source_rgba(1, 1, 1, 0.12)
    ellipse(cr, cx - 30, cy - 30, 40, 16, -0.4)
    cr.fill()
    # cheeks
    for s in (-1, 1):
        cr.set_source(rad_grad(cx + s * 100, cy + 60, 0, 22, [(0, hexc('#ff7d9c', 0.6)), (1, hexc('#ff7d9c', 0))]))
        cr.arc(cx + s * 100, cy + 60, 22, 0, 6.3)
        cr.fill()
    surf.write_to_png(f"{OUT}/pip_{expr}.png")


def kettle(expr):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    cr = cairo.Context(surf)
    cx, cy = 210, 290
    copper = hexc('#d98a52')
    # spout
    smooth_path(cr, [(cx + 120, cy - 10), (cx + 190, cy - 90), (cx + 205, cy - 80), (cx + 150, cy + 40)], tension=0.3)
    fill_stroke(cr, darker(copper, 0.9), INK, 5)
    # handle
    cr.set_source_rgba(*INK)
    cr.set_line_width(24)
    cr.arc(cx - 140, cy, 60, math.pi * 0.5, math.pi * 1.5)
    cr.stroke()
    cr.set_source_rgba(*hexc('#6b4a3a'))
    cr.set_line_width(16)
    cr.arc(cx - 140, cy, 60, math.pi * 0.5, math.pi * 1.5)
    cr.stroke()
    # body
    ellipse(cr, cx, cy, 150, 135)
    cr.set_source(rad_grad(cx - 50, cy - 60, 10, 190, [(0, hexc('#ffd2a8')), (0.45, copper), (1, darker(copper, 0.6))]))
    cr.fill_preserve()
    cr.set_source_rgba(*INK)
    cr.set_line_width(5)
    cr.stroke()
    # rivets band
    cr.set_source_rgba(*darker(copper, 0.55))
    cr.set_line_width(10)
    cr.move_to(cx - 145, cy + 40)
    cr.curve_to(cx - 60, cy + 70, cx + 60, cy + 70, cx + 145, cy + 40)
    cr.stroke()
    for i in range(9):
        t = i / 8
        x = cx - 130 + t * 260
        y = cy + 48 + math.sin(t * math.pi) * 18
        cr.arc(x, y, 5, 0, 6.3)
        cr.set_source_rgba(*hexc('#ffe0b8'))
        cr.fill()
    # lid
    ellipse(cr, cx, cy - 128, 90, 26)
    fill_stroke(cr, darker(copper, 0.85), INK, 5)
    cr.arc(cx, cy - 155, 20, 0, 6.3)
    fill_stroke(cr, hexc('#6b4a3a'), INK, 4)
    # visor
    smooth_path(cr, [(cx - 110, cy - 40), (cx + 110, cy - 40), (cx + 100, cy + 20), (cx - 100, cy + 20)], tension=0.15)
    fill_stroke(cr, hexc('#1d2340'), INK, 4)
    eye = hexc('#ffb347') if expr != 'angry' else hexc('#ff4d5e')
    cr.set_source_rgba(*eye)
    for s in (-1, 1):
        if expr == 'angry':
            cr.move_to(cx + s * 70, cy - 25)
            cr.line_to(cx + s * 20, cy - 5)
            cr.line_to(cx + s * 20, cy + 8)
            cr.line_to(cx + s * 70, cy - 8)
            cr.close_path()
            cr.fill()
        elif expr == 'sad':
            cr.rectangle(cx + s * 45 - 22, cy - 2, 44, 10)
            cr.fill()
        else:
            cr.rectangle(cx + s * 45 - 20, cy - 22, 40, 26)
            cr.fill()
    # steam puffs
    cr.set_source_rgba(1, 1, 1, 0.8)
    for i, (dx, dy, r) in enumerate([(200, -110, 20), (220, -140, 26), (205, -180, 30)]):
        cr.arc(cx + dx, cy + dy, r, 0, 6.3)
        cr.fill()
    surf.write_to_png(f"{OUT}/kettle_{expr}.png")


SKIN = hexc('#ffe6d8')
CHARS = {
    'lumi': dict(style='lumi', skin=SKIN, hair=hexc('#eef0fa'), eye=hexc('#2fc4b2'), cloth=hexc('#fff4e6'),
                 trim=hexc('#ff8fb8'), scarf=hexc('#e8384f')),
    'papa': dict(style='papa', skin=hexc('#f6d8c4'), hair=hexc('#7a5440'), eye=hexc('#c98a3a'), cloth=hexc('#8d8a6a'),
                 trim=None, glasses=True),
    'core': dict(style='papa', skin=hexc('#d8f2ff'), hair=hexc('#7a5440'), eye=hexc('#ff4d5e'), cloth=hexc('#3c4466'),
                 trim=hexc('#ff4d5e'), glasses=True, glitch=1.0),
    'vesper': dict(style='vesper', skin=hexc('#fff1f0'), hair=hexc('#b9a3e8'), eye=hexc('#e0607e'), cloth=hexc('#2f2b3a'),
                   trim=hexc('#5fc49a')),
    'noor': dict(style='noor', skin=hexc('#f3dccb'), hair=hexc('#34417a'), eye=hexc('#f2b53e'), cloth=hexc('#25405a'),
                 trim=hexc('#f2c14e'), glasses=True),
}
EXPRS = {
    'lumi': ['neutral', 'happy', 'sad', 'surprised', 'determined', 'cry'],
    'papa': ['smile', 'sad', 'cry'],
    'core': ['angry', 'smile'],
    'vesper': ['smile', 'sad', 'angry'],
    'noor': ['neutral', 'sad', 'surprised'],
}

if __name__ == '__main__':
    for n, exprs in EXPRS.items():
        for e in exprs:
            human(n, CHARS[n], e)
    for e in ['neutral', 'happy', 'sad', 'worried']:
        pip(e)
    for e in ['neutral', 'angry', 'sad']:
        kettle(e)
    print('portraits done')
