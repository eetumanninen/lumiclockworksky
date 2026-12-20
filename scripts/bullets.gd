extends Node2D
## Bullet-hell engine: pooled bullets with behaviours (accel, curve, freeze-and-aim, bounce, wave) and lasers.
##
## Why not one Node per bullet? Thousands of bullets can be alive at once;
## a node each would be far too slow. Instead each bullet is a tiny data
## object (class B) in an array, moved in one loop in update() and drawn in
## one _draw() call. Optional fields in B switch on special behaviours, so
## bosses can build complex patterns from simple shoot()/ring()/fan() calls.

# Bullet looks (which texture) and their collision radius (same order).
# MAX caps the bullet count so the worst case stays playable.
enum {ORB, SMALL, STAR, RICE, PETAL, CARD, BIG}
const RADII := [5.0, 3.5, 5.0, 3.5, 4.0, 4.5, 11.0]
const MAX := 1800

# One bullet. Anything left at its default does nothing.
#   accel/min_spd/max_spd - speed up or slow down over time
#   turn                  - curve (radians per second)
#   gravity               - fall like a thrown object
#   stop_at/go_at         - stop at time stop_at, then at go_at relaunch at
#                           go_speed, aimed at the player if go_aim
#   bounce                - bounces left off the boss arena walls
#   wave_amp/wave_freq    - snake side to side
#   spin                  - visual rotation only
#   ghost                 - passes through walls
#   grazed                - already gave graze meter (only once per bullet)
class B:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var kind := 0
	var col := Color.WHITE
	var r := 5.0
	var t := 0.0
	var life := 14.0
	var accel := 0.0
	var max_spd := 2000.0
	var min_spd := 0.0
	var turn := 0.0
	var gravity := 0.0
	var stop_at := -1.0
	var go_at := -1.0
	var go_speed := 220.0
	var go_aim := true
	var went := false
	var bounce := 0
	var wave_amp := 0.0
	var wave_freq := 0.0
	var spin := 0.0
	var rot := 0.0
	var ghost := false
	var grazed := false
	var dead := false

# A laser: shows a thin warning line for `warn` seconds, then is deadly for `dur`.
# ang_vel makes it sweep.
class L:
	var origin := Vector2.ZERO
	var ang := 0.0
	var length := 1600.0
	var width := 14.0
	var warn := 0.8
	var dur := 1.5
	var t := 0.0
	var ang_vel := 0.0
	var col := Color.WHITE
	var fired := false

var level
var list: Array = []
var lasers: Array = []
# Second node drawn with additive blending, behind the bullets, for the soft glow.
var glow: Node2D
var tex := {}


func _ready() -> void:
	z_index = 7
	glow = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = m
	glow.show_behind_parent = true
	add_child(glow)
	glow.draw.connect(_draw_glow)
	for n in ["orb_glow", "orb_ring", "orb_core", "star_ring", "star_core", "rice_ring", "rice_core", "petal_ring", "petal_core", "card_ring", "card_core"]:
		tex[n] = Game.tex("fx/" + n)


# ------------------------------------------------------------------ spawning
## Spawn one bullet. `o` is a dictionary of extra B fields, e.g. {"turn": 1.5}.
## When the pool is full it returns a throwaway bullet so callers can still
## set fields on the result without crashing.
func shoot(pos: Vector2, ang: float, spd: float, kind := ORB, col := Color.WHITE, o := {}) -> B:
	if list.size() >= MAX:
		return B.new()
	var b := B.new()
	b.pos = pos
	b.vel = Vector2.from_angle(ang) * spd
	b.kind = kind
	b.col = col
	b.r = RADII[kind]
	b.rot = ang
	for k in o:
		b.set(k, o[k])
	list.append(b)
	return b


## n bullets evenly spaced around a full circle.
func ring(pos: Vector2, n: int, spd: float, kind := ORB, col := Color.WHITE, off := 0.0, o := {}) -> void:
	for i in n:
		shoot(pos, off + TAU * i / n, spd, kind, col, o)
	Game.sfx("shot", -10.0)


## n bullets spread across an arc of `spread` radians centred on `ang`.
func fan(pos: Vector2, ang: float, n: int, spread: float, spd: float, kind := ORB, col := Color.WHITE, o := {}) -> void:
	for i in n:
		var a := ang
		if n > 1:
			a = ang - spread * 0.5 + spread * i / (n - 1)
		shoot(pos, a, spd, kind, col, o)
	Game.sfx("shot2", -10.0)


## Angle from `from` toward Lumi, for aimed shots.
func aim(from: Vector2) -> float:
	return (level.player.core() - from).angle()


func laser(origin: Vector2, ang: float, warn: float, dur: float, width: float, col: Color, ang_vel := 0.0) -> L:
	var l := L.new()
	l.origin = origin
	l.ang = ang
	l.warn = warn
	l.dur = dur
	l.width = width
	l.col = col
	l.ang_vel = ang_vel
	lasers.append(l)
	Game.sfx("laser_charge", -6.0)
	return l


## Remove every bullet and laser (on hit, burst, boss phase change, respawn).
## With sparkle, every other bullet leaves a sparkle (capped for performance).
func clear_all(sparkle: bool) -> void:
	if sparkle and level and level.fx:
		var n := 0
		for b in list:
			n += 1
			if n % 2 == 0 and n < 300:
				level.fx.sparkle(b.pos, b.col)
	list.clear()
	lasers.clear()


func clear_radius(p: Vector2, r: float) -> void:
	for b in list:
		if b.pos.distance_squared_to(p) < r * r:
			b.dead = true
			level.fx.sparkle(b.pos, b.col)


# ------------------------------------------------------------------ simulation
## Moves every bullet, applies its behaviours, removes dead ones and checks
## hits/grazes against Lumi. Survivors are copied into a new array instead of
## removed in place, which is simpler and avoids index shuffling.
func update(dt: float) -> void:
	var pl = level.player
	var pc: Vector2 = pl.core()
	var p_alive: bool = pl.state != pl.DEAD
	var vulnerable: bool = p_alive and pl.invuln <= 0.0 and pl.state != pl.DASH and pl.state != pl.ZIP_TARGET
	var cc: Vector2 = level.cam.center
	var view := Rect2(cc - Vector2(560, 360), Vector2(1120, 720))
	var arena: Rect2 = level.arena if level.boss_state == 1 else Rect2()
	# Remember a hit and apply it after the loop: Lumi should take at most
	# one hit per frame however many bullets overlap her.
	var hurt_by := Vector2.INF
	var keep: Array = []
	for b in list:
		if b.dead:
			continue
		b.t += dt
		if b.stop_at >= 0.0 and b.t >= b.stop_at and not b.went:
			b.vel = b.vel.move_toward(Vector2.ZERO, 1100.0 * dt)
			if b.go_at >= 0.0 and b.t >= b.go_at:
				b.went = true
				var dir: Vector2 = (pc - b.pos).normalized() if b.go_aim else Vector2.from_angle(b.rot)
				b.vel = dir * b.go_speed
				b.rot = dir.angle()
		if b.accel != 0.0:
			var sp: float = clamp(b.vel.length() + b.accel * dt, b.min_spd, b.max_spd)
			if b.vel.length_squared() > 0.0001:
				b.vel = b.vel.normalized() * sp
		if b.turn != 0.0:
			b.vel = b.vel.rotated(b.turn * dt)
		if b.gravity != 0.0:
			b.vel.y += b.gravity * dt
		var mv: Vector2 = b.vel * dt
		if b.wave_amp != 0.0 and b.vel.length_squared() > 1.0:
			var perp: Vector2 = b.vel.normalized().orthogonal()
			mv += perp * cos(b.t * b.wave_freq) * b.wave_amp * b.wave_freq * dt
		b.pos += mv
		b.rot += b.spin * dt
		# Bouncing bullets reflect off the arena edges; others vanish when they
		# hit a wall (after a 0.05s grace so they can spawn inside a boss).
		if b.bounce > 0 and arena.size != Vector2.ZERO:
			if (b.pos.x < arena.position.x + b.r and b.vel.x < 0.0) or (b.pos.x > arena.end.x - b.r and b.vel.x > 0.0):
				b.vel.x = -b.vel.x
				b.bounce -= 1
			if (b.pos.y < arena.position.y + b.r and b.vel.y < 0.0) or (b.pos.y > arena.end.y - b.r and b.vel.y > 0.0):
				b.vel.y = -b.vel.y
				b.bounce -= 1
		elif not b.ghost and b.t > 0.05 and level.solid_at(b.pos):
			if randf() < 0.3:
				level.fx.sparkle(b.pos, b.col)
			continue
		# Off-screen bullets are culled, except near the boss arena.
		if not view.has_point(b.pos) and b.t > 0.3:
			if arena.size == Vector2.ZERO or not arena.grow(200.0).has_point(b.pos):
				continue
		if b.t > b.life:
			continue
		# player collision
		# Collision uses squared distances (avoids a square root per bullet).
		# The hitbox is tiny (radius + 3px) while the graze zone is radius + 20px:
		# bullet-hell convention, so near misses feel fair and are rewarded.
		if p_alive and b.t > 0.06:
			var d2: float = b.pos.distance_squared_to(pc)
			var hr: float = b.r + 3.0
			if d2 < hr * hr and vulnerable:
				hurt_by = b.pos
				continue
			if not b.grazed:
				var gr: float = b.r + 20.0
				if d2 < gr * gr:
					b.grazed = true
					pl.on_graze(b.pos)
		keep.append(b)
	list = keep
	# Lasers: check Lumi's distance from the beam line (cross product = sideways distance).
	var lk: Array = []
	for l in lasers:
		l.t += dt
		l.ang += l.ang_vel * dt
		var active: bool = l.t > l.warn and l.t < l.warn + l.dur
		if active and not l.fired:
			l.fired = true
			Game.sfx("laser", -4.0)
			level.cam.shake(0.25)
		if active and p_alive:
			var dir := Vector2.from_angle(l.ang)
			var v: Vector2 = pc - l.origin
			var along := v.dot(dir)
			if along > 0.0 and along < l.length:
				var perp_d := absf(v.cross(dir))
				if perp_d < l.width * 0.5 + 2.5 and vulnerable:
					hurt_by = pc + dir.orthogonal() * 10.0
				elif perp_d < l.width * 0.5 + 18.0 and randf() < 0.2:
					pl.on_graze(pc)
		if l.t < l.warn + l.dur + 0.25:
			lk.append(l)
	lasers = lk
	if hurt_by != Vector2.INF:
		pl.hurt(hurt_by)
	queue_redraw()
	glow.queue_redraw()


# ------------------------------------------------------------------ drawing
## For each bullet type: [outline texture, core texture, size multiplier, rotate to face movement?]
func _kind_tex(k: int) -> Array:
	match k:
		STAR:
			return [tex.star_ring, tex.star_core, 2.7, false]
		RICE:
			return [tex.rice_ring, tex.rice_core, 2.6, true]
		PETAL:
			return [tex.petal_ring, tex.petal_core, 2.7, true]
		CARD:
			return [tex.card_ring, tex.card_core, 2.6, true]
		_:
			return [tex.orb_ring, tex.orb_core, 2.6, false]


func _draw_glow() -> void:
	var g: Texture2D = tex.orb_glow
	for b in list:
		var s: float = b.r * 5.0
		var c: Color = b.col
		c.a = 0.5
		glow.draw_texture_rect(g, Rect2(b.pos - Vector2(s, s) * 0.5, Vector2(s, s)), false, c)
	for l in lasers:
		var dir := Vector2.from_angle(l.ang)
		var a: Vector2 = l.origin
		var e: Vector2 = l.origin + dir * l.length
		if l.t > l.warn:
			var k: float = clamp((l.t - l.warn) / 0.08, 0.0, 1.0) * clamp((l.warn + l.dur + 0.25 - l.t) / 0.25, 0.0, 1.0)
			var c: Color = l.col
			c.a = 0.45 * k
			glow.draw_line(a, e, c, l.width * 2.6 * k)


## Lasers first, then bullets on top. Each bullet = dark shadow ring + coloured
## ring + white core, which keeps them readable against any background.
func _draw() -> void:
	for l in lasers:
		var dir := Vector2.from_angle(l.ang)
		var a: Vector2 = l.origin
		var e: Vector2 = l.origin + dir * l.length
		if l.t <= l.warn:
			var pulse := 0.35 + 0.35 * sin(l.t * 30.0)
			var c: Color = l.col
			c.a = pulse
			draw_line(a, e, c, 1.5 + 2.0 * (l.t / l.warn))
		else:
			var k: float = clamp((l.t - l.warn) / 0.08, 0.0, 1.0) * clamp((l.warn + l.dur + 0.25 - l.t) / 0.25, 0.0, 1.0)
			draw_line(a, e, l.col, l.width * k)
			draw_line(a, e, Color(1, 1, 1, 0.95), l.width * 0.45 * k)
			draw_circle(a, l.width * 0.8 * k, Color.WHITE)
	for b in list:
		var spec := _kind_tex(b.kind)
		var ring_t: Texture2D = spec[0]
		var core_t: Texture2D = spec[1]
		var size_mult: float = spec[2]
		var oriented: bool = spec[3]
		# Bullets grow in over 0.08s so newly spawned ones don't just "pop" in.
		var appear: float = clamp(b.t / 0.08, 0.3, 1.0)
		var sz: float = b.r * size_mult * 2.0 * appear
		var rot: float = b.rot
		if oriented and b.vel.length_squared() > 1.0:
			rot = b.vel.angle()
		var ring_sz := Vector2(sz, sz)
		if ring_t == tex.rice_ring or ring_t == tex.petal_ring:
			ring_sz = Vector2(sz * 1.4, sz * 0.7)
		draw_set_transform(b.pos, rot, Vector2.ONE)
		draw_texture_rect(ring_t, Rect2(-ring_sz * 0.58, ring_sz * 1.16), false, Color(0.12, 0.05, 0.22, 0.6))
		draw_texture_rect(ring_t, Rect2(-ring_sz * 0.5, ring_sz), false, b.col)
		draw_texture_rect(core_t, Rect2(-ring_sz * 0.5, ring_sz), false, Color(1, 1, 1, 0.95))
	draw_set_transform(Vector2.ZERO)
