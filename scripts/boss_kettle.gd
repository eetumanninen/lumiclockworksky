extends "res://scripts/boss.gd"
## Steamwarden Kettle — chapter 1.
##
## A big teapot. Each phase is one loop: attack sequence -> expose() -> repeat.
## `lid` pops up when firing (purely visual tell).

const COP := Color("d98a52")
var lid := 0.0
var steam_t := 0.0


func setup() -> void:
	boss_name = "Steamwarden Kettle"
	bark_key = "kettle"
	strikes = [3, 3, 3]
	radius = 42.0
	phases = [
		{"name": "Steam Sign 「Boiling Point」", "at": 1.0},
		{"name": "Valve Sign 「Pressure Release」", "at": 0.64},
		{"name": "Whistle 「Overboil Alarm」", "at": 0.32},
	]


## Where the spout is, for aimed shots and steam puffs.
func spout() -> Vector2:
	return position + Vector2(46, -22)


func tick(dt: float) -> void:
	lid = move_toward(lid, 0.0, dt * 4.0)
	steam_t -= dt
	if steam_t <= 0.0 and not dying:
		steam_t = 0.12
		level.fx.dust(spout() + Vector2(4, -4), 1)


func run_phase(p: int) -> void:
	match p:
		0:
			# Phase 1: alternating bursts of rings and aimed fans from the spout.
			while true:
				target = rand_spot()
				if not await wait(0.7): return
				for k in 4:
					lid = 1.0
					# Offsetting each ring's angle (k * 0.2) makes them interlock into a lattice.
					B.ring(position, 16, 140.0, BS.ORB, Color("ff9a5c"), k * 0.2)
					if not await wait(0.42): return
				for k in 3:
					B.fan(spout(), B.aim(spout()), 5, 0.55, 220.0, BS.RICE, Color("6ff5ff"))
					if not await wait(0.32): return
				target = rand_spot()
				if not await wait(0.6): return
				for k in 4:
					lid = 1.0
					B.ring(position, 18, 150.0, BS.ORB, Color("ffb347"), k * 0.17 + 0.1)
					if not await wait(0.4): return
				if not await wait(0.5): return
				if not await expose(): return
		1:
			# Phase 2: hover top centre and fire a double spiral, then rings that
			# freeze mid-air and relaunch at Lumi (stop_at / go_at).
			target = c + Vector2(0, -110)
			if not await wait(0.8): return
			while true:
				var a := randf() * TAU
				for i in 54:
					lid = 1.0
					B.shoot(position, a + i * 0.23, 135.0, BS.ORB, Color("ffb347"))
					B.shoot(position, a + i * 0.23 + PI, 135.0, BS.ORB, Color("ff6d8a"))
					if i % 6 == 0:
						Game.sfx("shot", -12.0)
					if not await wait(0.05): return
				if not await wait(0.4): return
				target = rand_spot()
				for k in 3:
					B.ring(spout(), 12, 260.0, BS.SMALL, Color("bdf3ff"), randf() * TAU,
							{"stop_at": 0.45, "go_at": 1.0, "go_speed": 250.0})
					if not await wait(0.55): return
				if not await wait(0.5): return
				if not await expose(): return
				target = c + Vector2(randf_range(-200, 200), -110)
		2:
			# Phase 3: big bouncing orbs + rings, then floor geysers with one safe gap.
			target = c + Vector2(0, -60)
			bark(2)
			if not await wait(0.8): return
			while true:
				for i in 3:
					B.shoot(position, randf() * TAU, 170.0, BS.BIG, Color("ffcf5c"), {"bounce": 3, "life": 9.0})
				for k in 6:
					lid = 1.0
					B.ring(position, 20, 115.0, BS.ORB, Color("ff9a5c") if k % 2 == 0 else Color("ff6d8a"), k * 0.16)
					if not await wait(0.45): return
				# geysers from the floor, leaving a gap
				var gap := randf_range(arena.position.x + 120.0, arena.end.x - 120.0)
				Game.sfx("warning", -6.0)
				for i in 3:
					var x := arena.position.x + 18.0
					while x < arena.end.x:
						if absf(x - gap) > 66.0:
							B.shoot(Vector2(x, arena.end.y - 4.0), -PI / 2.0, 230.0 + i * 30.0, BS.RICE, Color("bdf3ff"))
						x += 30.0
					if not await wait(0.35): return
				if not await wait(0.4): return
				if not await expose(): return
				target = rand_spot()
				if not await wait(0.4): return


func _draw() -> void:
	_draw_shadow_glow(COP, radius)
	var bob := sin(t * 2.5) * 3.0
	draw_set_transform(Vector2(0, bob), sin(t * 1.7) * 0.05, Vector2.ONE)
	var col := fc(COP)
	# handle
	draw_arc(Vector2(-44, 0), 20.0, PI * 0.5, PI * 1.5, 24, DU.INK, 10.0, true)
	draw_arc(Vector2(-44, 0), 20.0, PI * 0.5, PI * 1.5, 24, fc(Color("6b4a3a")), 6.0, true)
	# spout
	DU.poly(self, PackedVector2Array([Vector2(30, -6), Vector2(56, -32), Vector2(62, -28), Vector2(42, 12)]), col.darkened(0.1), 1.8)
	# body
	DU.ellipse(self, Vector2.ZERO, 46.0, 40.0, col, 2.0)
	DU.ellipse(self, Vector2(-14, -14), 16.0, 10.0, col.lightened(0.35), 0.0)
	draw_arc(Vector2(0, -6), 44.0, PI * 0.15, PI * 0.85, 24, col.darkened(0.4), 4.0, true)
	for i in 7:
		var a := PI * (0.2 + i * 0.1)
		draw_circle(Vector2(cos(a) * 43.0, sin(a) * 37.0 - 4.0), 2.0, Color("ffe0b8"))
	# lid (pops when firing)
	var ly := -40.0 - lid * 10.0
	DU.ellipse(self, Vector2(0, ly), 28.0, 8.0, col.darkened(0.15), 1.8)
	DU.circ(self, Vector2(0, ly - 9), 6.0, fc(Color("6b4a3a")), 1.6)
	# visor
	DU.poly(self, PackedVector2Array([Vector2(-32, -14), Vector2(32, -14), Vector2(28, 6), Vector2(-28, 6)]), Color("1d2340"), 1.6)
	var eye := Color("ffb347") if phase < 2 else Color("ff4d5e")
	if dying:
		eye = Color(0.5, 0.5, 0.6)
	for s in [-1.0, 1.0]:
		if phase >= 1:
			DU.poly(self, PackedVector2Array([Vector2(s * 22, -10), Vector2(s * 6, -3), Vector2(s * 6, 2), Vector2(s * 22, -3)]), eye, 0.0)
		else:
			draw_rect(Rect2(Vector2(s * 14 - 6, -10), Vector2(12, 9)), eye)
	draw_set_transform(Vector2.ZERO)
