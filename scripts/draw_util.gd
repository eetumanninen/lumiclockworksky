extends RefCounted
## Static drawing helpers for outlined, cel-shaded vector art.

const INK := Color("2a2140")


static func circ(ci: CanvasItem, c: Vector2, r: float, col: Color, ow := 1.4, ink := INK) -> void:
	if ow > 0.0:
		ci.draw_circle(c, r + ow, ink)
	ci.draw_circle(c, r, col)


static func capsule(ci: CanvasItem, a: Vector2, b: Vector2, w: float, col: Color, ow := 1.4, ink := INK) -> void:
	if ow > 0.0:
		ci.draw_line(a, b, ink, w + ow * 2.0)
		ci.draw_circle(a, w * 0.5 + ow, ink)
		ci.draw_circle(b, w * 0.5 + ow, ink)
	ci.draw_line(a, b, col, w)
	ci.draw_circle(a, w * 0.5, col)
	ci.draw_circle(b, w * 0.5, col)


static func poly(ci: CanvasItem, pts: PackedVector2Array, col: Color, ow := 1.4, ink := INK) -> void:
	ci.draw_colored_polygon(pts, col)
	if ow > 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, ink, ow, true)


static func ellipse_pts(c: Vector2, rx: float, ry: float, n := 20, rot := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return p


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, ow := 1.2, rot := 0.0) -> void:
	poly(ci, ellipse_pts(c, rx, ry, 22, rot), col, ow)


static func heart_pts(c: Vector2, s: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 32:
		var t := TAU * i / 32.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		p.append(c + Vector2(x, y) * s / 16.0)
	return p


static func star_pts(c: Vector2, r: float, inner := 0.45, n := 5, rot := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n * 2:
		var a := -PI / 2 + rot + i * PI / n
		var rr := r if i % 2 == 0 else r * inner
		p.append(c + Vector2(cos(a), sin(a)) * rr)
	return p


static func ring(ci: CanvasItem, c: Vector2, r: float, w: float, col: Color, n := 48) -> void:
	ci.draw_arc(c, r, 0, TAU, n, col, w, true)


static func gear(ci: CanvasItem, c: Vector2, r: float, teeth: int, rot: float, col: Color, ow := 1.4) -> void:
	var p := PackedVector2Array()
	for i in teeth * 4:
		var a := rot + TAU * i / (teeth * 4)
		var rr := r if (i % 4) in [1, 2] else r * 0.8
		p.append(c + Vector2(cos(a), sin(a)) * rr)
	poly(ci, p, col, ow)
	ci.draw_circle(c, r * 0.32, col.darkened(0.4))
