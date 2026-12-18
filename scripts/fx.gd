extends Node2D
## Particles & impact effects (additive glow layer + normal layer).

enum {DOT, SPARK, RING, SLASH, DUST, SHOCK, STREAK}

class P:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var life := 0.5
	var max_life := 0.5
	var size := 3.0
	var size_end := 0.0
	var col := Color.WHITE
	var kind := 0
	var drag := 0.05
	var grav := 0.0
	var rot := 0.0
	var spin := 0.0

var level
var parts: Array = []
var glow: Node2D
var sparkle_tex: Texture2D
var light_tex: Texture2D


func _ready() -> void:
	z_index = 9
	glow = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = m
	add_child(glow)
	glow.draw.connect(_draw_glow)
	sparkle_tex = Game.tex("fx/sparkle")
	light_tex = Game.tex("fx/light")


func _add(kind: int, pos: Vector2, vel: Vector2, life: float, size: float, col: Color, size_end := 0.0, drag := 0.05, grav := 0.0) -> P:
	var p := P.new()
	p.kind = kind
	p.pos = pos
	p.vel = vel
	p.life = life
	p.max_life = life
	p.size = size
	p.size_end = size_end
	p.col = col
	p.drag = drag
	p.grav = grav
	p.rot = randf() * TAU
	p.spin = randf_range(-6, 6)
	if parts.size() < 1500:
		parts.append(p)
	return p


func dust(pos: Vector2, n := 3) -> void:
	for i in n:
		_add(DUST, pos + Vector2(randf_range(-6, 6), randf_range(-2, 0)), Vector2(randf_range(-60, 60), randf_range(-50, -10)),
				randf_range(0.3, 0.5), randf_range(3, 5), Color(1, 1, 1, 0.75), 7.0, 0.02, -20.0)


func sparks(pos: Vector2, col: Color, n := 6) -> void:
	for i in n:
		var a := randf() * TAU
		_add(STREAK, pos, Vector2.from_angle(a) * randf_range(120, 320), randf_range(0.18, 0.35), 2.2, col, 0.0, 0.01, 300.0)


func burst(pos: Vector2, col: Color, n := 12, spd := 200.0) -> void:
	for i in n:
		var a := randf() * TAU
		_add(DOT, pos, Vector2.from_angle(a) * randf_range(spd * 0.3, spd), randf_range(0.3, 0.7), randf_range(2.5, 5.0), col, 0.0, 0.03, 120.0)
	for i in n / 2:
		var a := randf() * TAU
		_add(SPARK, pos, Vector2.from_angle(a) * randf_range(40, spd * 0.6), randf_range(0.4, 0.8), randf_range(6, 11), col.lightened(0.4), 0.0, 0.02)


func sparkle(pos: Vector2, col: Color) -> void:
	_add(SPARK, pos, Vector2(randf_range(-30, 30), randf_range(-50, -10)), randf_range(0.3, 0.55), randf_range(5, 9), col.lightened(0.3), 0.0, 0.05)


func ring(pos: Vector2, col: Color, r: float, life: float) -> void:
	_add(RING, pos, Vector2.ZERO, life, 4.0, col, r)


func slash(pos: Vector2, ang: float) -> void:
	var p := _add(SLASH, pos, Vector2.ZERO, 0.2, 46.0, Color.WHITE, 60.0)
	p.rot = ang
	p.spin = 0.0
	ring(pos, Color(1, 0.6, 0.8), 52.0, 0.25)
	_add(DOT, pos, Vector2.ZERO, 0.12, 40.0, Color(1, 1, 1, 0.9), 70.0)


func shockwave(pos: Vector2) -> void:
	_add(SHOCK, pos, Vector2.ZERO, 0.7, 10.0, Color(1, 0.7, 0.9), 700.0)
	_add(SHOCK, pos, Vector2.ZERO, 0.5, 10.0, Color(0.6, 1, 1), 480.0)
	burst(pos, Color("ff8fb8"), 30, 420.0)


func explode(pos: Vector2, col: Color, scale := 1.0) -> void:
	burst(pos, col, int(18 * scale), 260.0 * scale)
	sparks(pos, Color.WHITE, int(8 * scale))
	ring(pos, col, 60.0 * scale, 0.35)
	_add(DOT, pos, Vector2.ZERO, 0.18, 30.0 * scale, Color(1, 1, 1, 0.9), 80.0 * scale)
	for i in int(5 * scale):
		_add(DUST, pos + Vector2(randf_range(-14, 14), randf_range(-14, 14)) * scale, Vector2(randf_range(-40, 40), randf_range(-60, -10)),
				randf_range(0.5, 0.9), 8.0 * scale, Color(1, 1, 1, 0.6), 22.0 * scale, 0.03, -30.0)


func update(dt: float) -> void:
	var keep: Array = []
	for p in parts:
		p.life -= dt
		if p.life <= 0.0:
			continue
		p.vel *= pow(p.drag, dt)
		p.vel.y += p.grav * dt
		p.pos += p.vel * dt
		p.rot += p.spin * dt
		keep.append(p)
	parts = keep
	queue_redraw()
	glow.queue_redraw()


func _draw() -> void:
	for p in parts:
		var k: float = p.life / p.max_life
		var s: float = lerpf(p.size_end, p.size, k) if p.size_end > 0.0 else p.size * k
		match p.kind:
			DUST:
				var c: Color = p.col
				c.a *= k
				draw_circle(p.pos, s, c)
			RING:
				var c2: Color = p.col
				c2.a = k
				draw_arc(p.pos, lerpf(p.size_end, p.size, k), 0, TAU, 40, c2, 3.0 * k + 1.0, true)
			SHOCK:
				var c3: Color = p.col
				c3.a = k * 0.9
				draw_arc(p.pos, lerpf(p.size_end, p.size, k), 0, TAU, 72, c3, 14.0 * k + 2.0, true)
			SLASH:
				var r := lerpf(p.size_end, p.size, k)
				draw_set_transform(p.pos, p.rot, Vector2(1.0, 0.45))
				draw_arc(Vector2.ZERO, r, -1.2, 1.2, 24, Color(1, 1, 1, k), 7.0 * k + 1.0, true)
				draw_arc(Vector2.ZERO, r * 0.86, -1.0, 1.0, 24, Color(1, 0.4, 0.6, k), 4.0 * k, true)
				draw_set_transform(Vector2.ZERO)


func _draw_glow() -> void:
	for p in parts:
		var k: float = p.life / p.max_life
		var s: float = lerpf(p.size_end, p.size, k) if p.size_end > 0.0 else p.size * k
		match p.kind:
			DOT:
				var c: Color = p.col
				c.a = k
				if s > 14.0:
					glow.draw_texture_rect(light_tex, Rect2(p.pos - Vector2(s, s), Vector2(s, s) * 2.0), false, c)
				else:
					glow.draw_circle(p.pos, s, c)
			SPARK:
				var c2: Color = p.col
				c2.a = k
				glow.draw_set_transform(p.pos, p.rot, Vector2.ONE)
				glow.draw_texture_rect(sparkle_tex, Rect2(-s, -s, s * 2.0, s * 2.0), false, c2)
				glow.draw_set_transform(Vector2.ZERO)
			STREAK:
				var c3: Color = p.col
				c3.a = k
				glow.draw_line(p.pos, p.pos - p.vel * 0.04, c3, s)
