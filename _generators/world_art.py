"""Tiles, parallax backgrounds, bullet sprites and misc textures (cairo)."""
import cairocffi as cairo, math, os, random
from portraits import hexc, mix, darker, smooth_path, ellipse, lin_grad, rad_grad, fill_stroke

ROOT = "/home/claude/lumi/assets"
for d in ("tiles", "bg", "fx"):
    os.makedirs(f"{ROOT}/{d}", exist_ok=True)

T = 48  # texture tile size (drawn at 24 in game)

THEMES = {
    'town': dict(sky=['#ffd6c2', '#f3b8d0', '#b9a7e6'], solid='#d79a83', solid2='#bf7f6e', cap='#fff1dc', capd='#e0c3a6',
                 moss='#9fd49a', far='#c9a8e8', mid='#9c7bb8', near='#5b4a7a', accent='#ffcf5c'),
    'steam': dict(sky=['#d9fbf0', '#a9e3dc', '#7fb6c9'], solid='#5f8f98', solid2='#4b7480', cap='#e3b26a', capd='#b0814a',
                  moss=None, far='#8fc2c8', mid='#5d8f99', near='#33505e', accent='#ff9a5c'),
    'garden': dict(sky=['#ffe7f3', '#ffd0e4', '#b8e2ff'], solid='#b78a73', solid2='#9e735f', cap='#7ddc8e', capd='#4fb36a',
                   moss='#ffb3c8', far='#f4c1dd', mid='#a0d8b3', near='#5fa37a', accent='#ff8fb8'),
    'archive': dict(sky=['#1e1b45', '#2f2a6b', '#5a4a9c'], solid='#5b5590', solid2='#4a447a', cap='#f2c14e', capd='#b88a2e',
                    moss=None, far='#3c3580', mid='#2a2660', near='#17153a', accent='#f2c14e'),
    'heart': dict(sky=['#fff8ec', '#ffe2d6', '#ffc2cc'], solid='#f4ecf2', solid2='#dccfe0', cap='#ffd27a', capd='#e0a84a',
                  moss=None, far='#ffd9de', mid='#f7b5c4', near='#c97a93', accent='#ff4d6d'),
}


def surf(w, h):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h)
    return s, cairo.Context(s)


def rr(cr, x, y, w, h, r):
    cr.new_sub_path()
    cr.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    cr.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    cr.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    cr.arc(x + r, y + r, r, math.pi, 1.5 * math.pi)
    cr.close_path()


# ---------------------------------------------------------------- tiles
def tiles(name, th):
    rnd = random.Random(name)
    solid, solid2 = hexc(th['solid']), hexc(th['solid2'])
    # 4 interior variants strip
    s, cr = surf(T * 4, T)
    for v in range(4):
        x0 = v * T
        cr.rectangle(x0, 0, T, T)
        cr.set_source(lin_grad(0, 0, 0, T, [(0, solid), (1, mix(solid, solid2, 0.6))]))
        cr.fill()
        if name in ('town',):
            # bricks
            cr.set_source_rgba(*darker(solid, 0.8))
            cr.set_line_width(2)
            for row in range(3):
                y = row * 16
                cr.move_to(x0, y + 16)
                cr.line_to(x0 + T, y + 16)
                cr.stroke()
                off = 12 if row % 2 else 36
                cr.move_to(x0 + off, y)
                cr.line_to(x0 + off, y + 16)
                cr.stroke()
            cr.set_source_rgba(1, 1, 1, 0.12)
            cr.rectangle(x0 + 3, 3, 20, 4)
            cr.fill()
        elif name == 'steam':
            rr(cr, x0 + 3, 3, T - 6, T - 6, 6)
            cr.set_source_rgba(*darker(solid, 0.75))
            cr.set_line_width(2.5)
            cr.stroke()
            for (dx, dy) in ((9, 9), (T - 9, 9), (9, T - 9), (T - 9, T - 9)):
                cr.arc(x0 + dx, dy, 3, 0, 6.3)
                cr.set_source_rgba(*hexc('#c7e8ea'))
                cr.fill()
            if v == 2:
                cr.set_source_rgba(*hexc('#ff9a5c', 0.8))
                cr.rectangle(x0 + 14, 20, 20, 6)
                cr.fill()
        elif name == 'garden':
            for k in range(6):
                cr.arc(x0 + rnd.uniform(5, T - 5), rnd.uniform(5, T - 5), rnd.uniform(2, 5), 0, 6.3)
                cr.set_source_rgba(*darker(solid, rnd.uniform(0.75, 0.9)))
                cr.fill()
            if v == 3:
                cr.set_source_rgba(*hexc('#7a5a4a'))
                cr.set_line_width(3)
                cr.move_to(x0 + 10, 30)
                cr.curve_to(x0 + 20, 20, x0 + 30, 40, x0 + 40, 26)
                cr.stroke()
        elif name == 'archive':
            # book spines
            x = x0 + 2
            cols = ['#e86a7a', '#6fb0e8', '#f2c14e', '#8ad1a0', '#c39be8']
            while x < x0 + T - 6:
                w = rnd.randint(5, 9)
                hgt = rnd.randint(30, 40)
                cr.rectangle(x, T - 4 - hgt, w, hgt)
                cr.set_source_rgba(*hexc(rnd.choice(cols), 0.85))
                cr.fill()
                cr.set_source_rgba(1, 1, 1, 0.35)
                cr.rectangle(x + 1, T - hgt + 2, w - 2, 2)
                cr.fill()
                x += w + 1
            cr.set_source_rgba(*darker(solid, 0.7))
            cr.rectangle(x0, T - 4, T, 4)
            cr.fill()
        elif name == 'heart':
            cr.set_source_rgba(*hexc('#e0a84a', 0.55))
            cr.set_line_width(1.5)
            cr.move_to(x0 + rnd.uniform(0, T), 0)
            cr.curve_to(x0 + rnd.uniform(0, T), 16, x0 + rnd.uniform(0, T), 32, x0 + rnd.uniform(0, T), T)
            cr.stroke()
            cr.set_source_rgba(*hexc('#ff6d8a', 0.35))
            cr.move_to(x0, rnd.uniform(10, 40))
            cr.line_to(x0 + T, rnd.uniform(10, 40))
            cr.stroke()
        # subtle inner shading
        cr.rectangle(x0, 0, T, T)
        cr.set_source(rad_grad(x0 + T / 2, T / 2, 4, T * 0.8, [(0, (1, 1, 1, 0.05)), (1, (0, 0, 0, 0.12))]))
        cr.fill()
    s.write_to_png(f"{ROOT}/tiles/{name}_solid.png")

    # top cap: 48 x 30 (overlaps 12px above tile)
    s, cr = surf(T * 2, 30)
    cap, capd = hexc(th['cap']), hexc(th['capd'])
    for v in range(2):
        x0 = v * T
        if name == 'garden':
            # grass with blades
            cr.rectangle(x0, 14, T, 12)
            cr.set_source(lin_grad(0, 14, 0, 26, [(0, cap), (1, capd)]))
            cr.fill()
            for k in range(9):
                bx = x0 + k * 6 + rnd.uniform(-1, 1)
                hh = rnd.uniform(6, 13)
                cr.move_to(bx - 3, 16)
                cr.line_to(bx, 16 - hh)
                cr.line_to(bx + 3, 16)
                cr.close_path()
                cr.set_source_rgba(*mix(cap, hexc('#ffffff'), rnd.uniform(0, 0.3)))
                cr.fill()
            if v == 1:
                for k in range(2):
                    fx = x0 + rnd.uniform(8, 40)
                    for i in range(5):
                        a = i * 1.2566
                        cr.arc(fx + math.cos(a) * 3, 8 + math.sin(a) * 3, 2.6, 0, 6.3)
                        cr.set_source_rgba(*hexc(th['moss']))
                        cr.fill()
                    cr.arc(fx, 8, 1.8, 0, 6.3)
                    cr.set_source_rgba(*hexc('#ffe07a'))
                    cr.fill()
        else:
            cr.rectangle(x0, 12, T, 10)
            cr.set_source(lin_grad(0, 12, 0, 22, [(0, mix(cap, hexc('#ffffff'), 0.35)), (0.4, cap), (1, capd)]))
            cr.fill()
            cr.set_source_rgba(*darker(capd, 0.7))
            cr.set_line_width(2)
            cr.move_to(x0, 22)
            cr.line_to(x0 + T, 22)
            cr.stroke()
            if name == 'steam':
                for dx in (8, 40):
                    cr.arc(x0 + dx, 17, 2.2, 0, 6.3)
                    cr.set_source_rgba(*darker(capd, 0.6))
                    cr.fill()
            if name == 'town' and th['moss']:
                for k in range(3):
                    ellipse(cr, x0 + rnd.uniform(4, 44), 13, rnd.uniform(4, 9), 3)
                    cr.set_source_rgba(*hexc(th['moss'], 0.9))
                    cr.fill()
            if name == 'archive' or name == 'heart':
                cr.set_source_rgba(1, 1, 1, 0.5)
                cr.rectangle(x0, 13, T, 2)
                cr.fill()
    s.write_to_png(f"{ROOT}/tiles/{name}_cap.png")

    # non-grapple block: dark with hazard stripes
    s, cr = surf(T, T)
    base = mix(darker(solid, 0.45), hexc('#30304a'), 0.6)
    cr.rectangle(0, 0, T, T)
    cr.set_source_rgba(*base)
    cr.fill()
    cr.save()
    cr.rectangle(0, 0, T, 8)
    cr.clip()
    for i in range(-2, 8):
        cr.move_to(i * 12, 8)
        cr.line_to(i * 12 + 6, 0)
        cr.line_to(i * 12 + 12, 0)
        cr.line_to(i * 12 + 6, 8)
        cr.close_path()
        cr.set_source_rgba(*hexc('#ffcf5c'))
        cr.fill()
    cr.restore()
    rr(cr, 6, 14, T - 12, T - 20, 4)
    cr.set_source_rgba(1, 1, 1, 0.08)
    cr.fill()
    cr.set_source_rgba(0, 0, 0, 0.35)
    cr.rectangle(0, T - 4, T, 4)
    cr.fill()
    s.write_to_png(f"{ROOT}/tiles/{name}_nogr.png")

    # one-way platform 48x20
    s, cr = surf(T, 20)
    rr(cr, 1, 2, T - 2, 10, 4)
    cr.set_source(lin_grad(0, 2, 0, 12, [(0, mix(cap, hexc('#ffffff'), 0.3)), (1, capd)]))
    cr.fill_preserve()
    cr.set_source_rgba(*darker(capd, 0.6))
    cr.set_line_width(2)
    cr.stroke()
    for dx in (8, 40):
        cr.move_to(dx, 12)
        cr.line_to(dx + 4, 20)
        cr.set_source_rgba(*darker(capd, 0.6))
        cr.set_line_width(3)
        cr.stroke()
    s.write_to_png(f"{ROOT}/tiles/{name}_oneway.png")

    # spikes 48x48 (pointing up, occupy bottom 28px)
    s, cr = surf(T, T)
    for i in range(4):
        x = i * 12
        cr.move_to(x + 1, T)
        cr.line_to(x + 6, T - 28)
        cr.line_to(x + 11, T)
        cr.close_path()
        cr.set_source(lin_grad(x, 0, x + 12, 0, [(0, hexc('#f3f0ff')), (0.5, hexc('#b8b3d8')), (1, hexc('#7d77a8'))]))
        cr.fill_preserve()
        cr.set_source_rgba(*hexc('#2a2140'))
        cr.set_line_width(2)
        cr.stroke()
        cr.arc(x + 6, T - 26, 2, 0, 6.3)
        cr.set_source_rgba(*hexc(th['accent']))
        cr.fill()
    s.write_to_png(f"{ROOT}/tiles/{name}_spike.png")


# ---------------------------------------------------------------- backgrounds
BW, BH = 1920, 1080


def wrap_draw(fn, x, *a):
    for off in (-BW, 0, BW):
        fn(x + off, *a)


def cloud(cr, x, y, s, col):
    for (dx, dy, r) in [(0, 0, 60), (60, -20, 70), (130, 0, 55), (60, 20, 60), (-50, 15, 40), (180, 18, 38)]:
        cr.arc(x + dx * s, y + dy * s, r * s, 0, 6.3)
    cr.set_source_rgba(*col)
    cr.fill()


def dome(cr, th):
    # The glass sky-dome of Halcyon: big arcs and lattice
    cr.set_line_width(4)
    col = (1, 1, 1, 0.22) if th is not THEMES['archive'] else (0.8, 0.85, 1, 0.18)
    cr.set_source_rgba(*col)
    for k in range(5):
        cr.arc(BW / 2, BH * 1.6, BH * (1.2 + k * 0.18), math.pi * 1.05, math.pi * 1.95)
        cr.stroke()
    cr.set_line_width(2.5)
    for k in range(-8, 9):
        a = math.pi * 1.5 + k * 0.11
        cr.move_to(BW / 2 + math.cos(a) * BH * 1.2, BH * 1.6 + math.sin(a) * BH * 1.2)
        cr.line_to(BW / 2 + math.cos(a) * BH * 1.92, BH * 1.6 + math.sin(a) * BH * 1.92)
        cr.stroke()


def tower(cr, x, base, w, h, col, windows=None, rnd=None):
    cr.rectangle(x, base - h, w, h)
    cr.set_source_rgba(*col)
    cr.fill()
    # roof
    cr.move_to(x - 8, base - h)
    cr.line_to(x + w / 2, base - h - w * 0.7)
    cr.line_to(x + w + 8, base - h)
    cr.close_path()
    cr.fill()
    if windows:
        for wy in range(int(base - h + 20), int(base - 20), 34):
            for wx in range(int(x + 10), int(x + w - 14), 22):
                if rnd.random() < 0.6:
                    rr(cr, wx, wy, 10, 16, 4)
                    cr.set_source_rgba(*windows)
                    cr.fill()


def bg(name, th):
    rnd = random.Random(name + 'bg')
    sky = [hexc(c) for c in th['sky']]
    far, mid, near = hexc(th['far']), hexc(th['mid']), hexc(th['near'])
    # ---- far
    s, cr = surf(BW, BH)
    cr.rectangle(0, 0, BW, BH)
    cr.set_source(lin_grad(0, 0, 0, BH, [(0, sky[2]), (0.55, sky[1]), (1, sky[0])]))
    cr.fill()
    if name == 'archive':
        for i in range(500):
            x, y = rnd.uniform(0, BW), rnd.uniform(0, BH * 0.85)
            r = rnd.choice([1, 1, 1.5, 2, 3])
            cr.arc(x, y, r, 0, 6.3)
            cr.set_source_rgba(1, 1, 0.9, rnd.uniform(0.3, 0.9))
            cr.fill()
        # giant clock face
        cx, cy = BW * 0.5, BH * 0.42
        cr.arc(cx, cy, 300, 0, 6.3)
        cr.set_source_rgba(*hexc('#f2c14e', 0.12))
        cr.fill()
        cr.set_line_width(6)
        cr.arc(cx, cy, 300, 0, 6.3)
        cr.set_source_rgba(*hexc('#f2c14e', 0.35))
        cr.stroke()
        for i in range(12):
            a = i * math.pi / 6
            cr.move_to(cx + math.cos(a) * 250, cy + math.sin(a) * 250)
            cr.line_to(cx + math.cos(a) * 285, cy + math.sin(a) * 285)
            cr.stroke()
        cr.set_line_width(10)
        cr.move_to(cx, cy)
        cr.line_to(cx + 120, cy - 140)
        cr.stroke()
        cr.move_to(cx, cy)
        cr.line_to(cx - 30, cy + 210)
        cr.stroke()
    elif name == 'heart':
        cx, cy = BW / 2, BH * 0.35
        for i in range(24):
            a = i * math.pi / 12
            cr.move_to(cx, cy)
            cr.line_to(cx + math.cos(a - 0.06) * 2000, cy + math.sin(a - 0.06) * 2000)
            cr.line_to(cx + math.cos(a + 0.06) * 2000, cy + math.sin(a + 0.06) * 2000)
            cr.close_path()
            cr.set_source_rgba(1, 1, 1, 0.18)
            cr.fill()
        cr.arc(cx, cy, 380, 0, 6.3)
        cr.set_source(rad_grad(cx, cy, 0, 380, [(0, (1, 1, 1, 0.9)), (0.3, hexc('#ffd27a', 0.5)), (1, hexc('#ffd27a', 0))]))
        cr.fill()
    else:
        # sun glow
        cr.arc(BW * 0.7, BH * 0.3, 400, 0, 6.3)
        cr.set_source(rad_grad(BW * 0.7, BH * 0.3, 0, 400, [(0, (1, 1, 0.95, 0.75)), (1, (1, 1, 0.95, 0))]))
        cr.fill()
        for i in range(6):
            wrap_draw(lambda x, y, sc: cloud(cr, x, y, sc, (1, 1, 1, 0.55)), rnd.uniform(0, BW),
                      rnd.uniform(BH * 0.1, BH * 0.55), rnd.uniform(0.6, 1.3))
    dome(cr, th)
    # distant silhouettes
    base = BH * 0.92
    if name in ('town', 'steam', 'heart'):
        x = 0
        while x < BW:
            w = rnd.uniform(50, 120)
            h = rnd.uniform(150, 420)
            tower(cr, x, base, w, h, mix(far, sky[1], 0.35))
            x += w + rnd.uniform(10, 60)
    if name == 'garden':
        for i in range(5):
            x = rnd.uniform(0, BW)
            y = rnd.uniform(BH * 0.35, BH * 0.7)
            w = rnd.uniform(160, 320)

            def island(x, y=y, w=w):
                smooth_path(cr, [(x - w / 2, y), (x + w / 2, y), (x + w * 0.2, y + w * 0.5), (x - w * 0.1, y + w * 0.55)], tension=0.5)
                cr.set_source_rgba(*mix(far, sky[1], 0.2))
                cr.fill()
                for k in range(3):
                    cr.arc(x - w * 0.25 + k * w * 0.25, y - 30, w * 0.16, 0, 6.3)
                    cr.set_source_rgba(*mix(hexc('#a0d8b3'), sky[1], 0.45))
                    cr.fill()
            wrap_draw(island, x)
    cr.rectangle(0, base, BW, BH - base)
    cr.set_source_rgba(*mix(far, sky[1], 0.35))
    cr.fill()
    s.write_to_png(f"{ROOT}/bg/{name}_far.png")

    # ---- mid (transparent)
    s, cr = surf(BW, BH)
    base = BH
    if name == 'town':
        x = 0
        while x < BW:
            w = rnd.uniform(100, 200)
            h = rnd.uniform(200, 460)
            tower(cr, x, base, w, h, mid, windows=hexc('#ffe7a8', 0.85), rnd=rnd)
            x += w + rnd.uniform(0, 40)
    elif name == 'steam':
        for i in range(7):
            x = i * BW / 7 + rnd.uniform(0, 80)
            h = rnd.uniform(400, 800)
            cr.rectangle(x, BH - h, 70, h)
            cr.set_source_rgba(*mid)
            cr.fill()
            cr.rectangle(x - 10, BH - h, 90, 26)
            cr.fill()
            for k in range(3):
                cr.arc(x + 35 + k * 30, BH - h - 50 - k * 50, 40 + k * 15, 0, 6.3)
                cr.set_source_rgba(1, 1, 1, 0.25)
                cr.fill()
        # gears
        for i in range(4):
            gx, gy, r = rnd.uniform(0, BW), rnd.uniform(BH * 0.4, BH * 0.8), rnd.uniform(90, 170)

            def gear(x, gy=gy, r=r):
                cr.save()
                cr.translate(x, gy)
                for j in range(12):
                    cr.save()
                    cr.rotate(j * math.pi / 6)
                    cr.rectangle(-r * 0.12, -r * 1.18, r * 0.24, r * 0.3)
                    cr.restore()
                cr.arc(0, 0, r, 0, 6.3)
                cr.set_source_rgba(*mix(mid, sky[1], 0.25))
                cr.fill()
                cr.arc(0, 0, r * 0.35, 0, 6.3)
                cr.set_source_rgba(*sky[1])
                cr.fill()
                cr.restore()
            wrap_draw(gear, gx)
        # pipes
        cr.set_line_width(28)
        cr.set_source_rgba(*darker(mid, 0.85))
        cr.move_to(0, BH * 0.7)
        cr.line_to(BW * 0.3, BH * 0.7)
        cr.line_to(BW * 0.3, BH * 0.5)
        cr.line_to(BW * 0.75, BH * 0.5)
        cr.line_to(BW * 0.75, BH * 0.8)
        cr.line_to(BW, BH * 0.8)
        cr.stroke()
    elif name == 'garden':
        for i in range(14):
            x = rnd.uniform(0, BW)
            h = rnd.uniform(250, 520)

            def tree(x, h=h):
                cr.rectangle(x - 12, BH - h, 24, h)
                cr.set_source_rgba(*hexc('#c79c8a'))
                cr.fill()
                for k in range(5):
                    cr.arc(x + rnd.uniform(-90, 90), BH - h + rnd.uniform(-60, 40), rnd.uniform(60, 100), 0, 6.3)
                    cr.set_source_rgba(*mix(hexc('#ffc6dc'), hexc('#ffffff'), rnd.uniform(0, 0.3)))
                    cr.fill()
            wrap_draw(tree, x)
        # hedge arches
        cr.rectangle(0, BH - 120, BW, 120)
        cr.set_source_rgba(*mid)
        cr.fill()
        for i in range(10):
            cr.arc(i * BW / 10 + 96, BH - 120, 70, math.pi, 0)
            cr.fill()
    elif name == 'archive':
        x = 0
        while x < BW:
            w = rnd.uniform(140, 260)
            h = rnd.uniform(500, 900)
            cr.rectangle(x, BH - h, w, h)
            cr.set_source_rgba(*mid)
            cr.fill()
            for sy in range(int(BH - h + 30), BH, 70):
                cr.rectangle(x + 8, sy, w - 16, 6)
                cr.set_source_rgba(*hexc('#f2c14e', 0.25))
                cr.fill()
                bx = x + 12
                while bx < x + w - 20:
                    bw = rnd.randint(8, 18)
                    cr.rectangle(bx, sy - rnd.randint(30, 50), bw, 40)
                    cr.set_source_rgba(*mix(mid, hexc(rnd.choice(['#e86a7a', '#6fb0e8', '#8ad1a0'])), 0.35))
                    cr.fill()
                    bx += bw + 2
            x += w + rnd.uniform(40, 120)
    elif name == 'heart':
        for k in range(6):
            cx = rnd.uniform(0, BW)
            r = rnd.uniform(150, 300)

            def ring(x, r=r):
                cr.set_line_width(18)
                cr.arc(x, BH * 0.55, r, 0, 6.3)
                cr.set_source_rgba(*hexc('#ffd27a', 0.35))
                cr.stroke()
                cr.set_line_width(4)
                cr.arc(x, BH * 0.55, r + 22, 0, 6.3)
                cr.set_source_rgba(1, 1, 1, 0.4)
                cr.stroke()
            wrap_draw(ring, cx)
        cr.rectangle(0, BH - 160, BW, 160)
        cr.set_source_rgba(*mid)
        cr.fill()
    s.write_to_png(f"{ROOT}/bg/{name}_mid.png")


# ---------------------------------------------------------------- fx textures
def fx():
    # orb glow (white, tinted in engine)
    s, cr = surf(64, 64)
    cr.arc(32, 32, 32, 0, 6.3)
    cr.set_source(rad_grad(32, 32, 0, 32, [(0, (1, 1, 1, 1)), (0.35, (1, 1, 1, 0.9)), (0.55, (1, 1, 1, 0.35)), (1, (1, 1, 1, 0))]))
    cr.fill()
    s.write_to_png(f"{ROOT}/fx/orb_glow.png")
    # orb ring (solid colored ring w/ white center drawn separately)
    s, cr = surf(64, 64)
    cr.arc(32, 32, 26, 0, 6.3)
    cr.set_source_rgba(1, 1, 1, 1)
    cr.fill()
    s.write_to_png(f"{ROOT}/fx/orb_ring.png")
    s, cr = surf(64, 64)
    cr.arc(32, 32, 16, 0, 6.3)
    cr.set_source(rad_grad(28, 28, 0, 16, [(0, (1, 1, 1, 1)), (0.8, (1, 1, 1, 1)), (1, (0.9, 0.9, 1, 1))]))
    cr.fill()
    s.write_to_png(f"{ROOT}/fx/orb_core.png")
    # star
    for nm, inner, col in (('star_ring', 0.45, (1, 1, 1, 1)), ('star_core', 0.45, (1, 1, 1, 1))):
        s, cr = surf(64, 64)
        R = 30 if nm == 'star_ring' else 17
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            r = R if i % 2 == 0 else R * inner
            pts.append((32 + math.cos(a) * r, 32 + math.sin(a) * r))
        cr.move_to(*pts[0])
        for p in pts[1:]:
            cr.line_to(*p)
        cr.close_path()
        cr.set_source_rgba(*col)
        cr.set_line_join(cairo.LINE_JOIN_ROUND)
        cr.set_line_width(4)
        cr.fill_preserve()
        cr.stroke()
        s.write_to_png(f"{ROOT}/fx/{nm}.png")
    # rice (elongated, pointing right)
    for nm, (rx, ry) in (('rice_ring', (30, 14)), ('rice_core', (20, 7))):
        s, cr = surf(64, 32)
        ellipse(cr, 32, 16, rx, ry)
        cr.set_source_rgba(1, 1, 1, 1)
        cr.fill()
        s.write_to_png(f"{ROOT}/fx/{nm}.png")
    # petal (pointing right)
    for nm, sc in (('petal_ring', 1.0), ('petal_core', 0.6)):
        s, cr = surf(64, 32)
        cr.move_to(32 - 28 * sc, 16)
        cr.curve_to(32 - 10 * sc, 16 - 18 * sc, 32 + 20 * sc, 16 - 14 * sc, 32 + 28 * sc, 16)
        cr.curve_to(32 + 20 * sc, 16 + 14 * sc, 32 - 10 * sc, 16 + 18 * sc, 32 - 28 * sc, 16)
        cr.set_source_rgba(1, 1, 1, 1)
        cr.fill()
        s.write_to_png(f"{ROOT}/fx/{nm}.png")
    # card / page
    for nm, (w, h) in (('card_ring', (40, 54)), ('card_core', (26, 40))):
        s, cr = surf(64, 64)
        rr(cr, 32 - w / 2, 32 - h / 2, w, h, 5)
        cr.set_source_rgba(1, 1, 1, 1)
        cr.fill()
        s.write_to_png(f"{ROOT}/fx/{nm}.png")
    # soft light
    s, cr = surf(128, 128)
    cr.arc(64, 64, 64, 0, 6.3)
    cr.set_source(rad_grad(64, 64, 0, 64, [(0, (1, 1, 1, 0.9)), (0.3, (1, 1, 1, 0.45)), (1, (1, 1, 1, 0))]))
    cr.fill()
    s.write_to_png(f"{ROOT}/fx/light.png")
    # vignette
    s, cr = surf(960, 540)
    g = cairo.RadialGradient(480, 270, 200, 480, 270, 620)
    g.add_color_stop_rgba(0, 0, 0, 0, 0)
    g.add_color_stop_rgba(1, 0.1, 0.05, 0.2, 0.55)
    cr.rectangle(0, 0, 960, 540)
    cr.set_source(g)
    cr.fill()
    s.write_to_png(f"{ROOT}/fx/vignette.png")
    # sparkle (4-point)
    s, cr = surf(32, 32)
    cr.move_to(16, 0)
    cr.curve_to(17, 14, 18, 15, 32, 16)
    cr.curve_to(18, 17, 17, 18, 16, 32)
    cr.curve_to(15, 18, 14, 17, 0, 16)
    cr.curve_to(14, 15, 15, 14, 16, 0)
    cr.set_source_rgba(1, 1, 1, 1)
    cr.fill()
    s.write_to_png(f"{ROOT}/fx/sparkle.png")


if __name__ == '__main__':
    for n, th in THEMES.items():
        tiles(n, th)
        bg(n, th)
    fx()
    print('world art done')
