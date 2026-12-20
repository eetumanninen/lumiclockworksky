extends "res://scripts/boss.gd"
## Vesper, Keeper of the Blooms — chapter 2.
##
## Teleports around the arena. `fade` drives her transparency while
## teleporting; `parasol` opens during the later phases.

const LAV := Color("b9a3e8")
const ROSE := Color("ff8fb8")
var parasol := 0.0
var fade := 1.0
var spin := 0.0


func setup() -> void:
	boss_name = "Vesper, Keeper of the Blooms"
	bark_key = "vesper"
	strikes = [3, 3, 3]
	radius = 30.0
	move_k = 3.5
	phases = [
		{"name": "Bloom Sign 「Spring Waltz」", "at": 1.0},
		{"name": "Parasol 「Petal Rain」", "at": 0.64},
		{"name": "Garden 「Thousand Blooms」", "at": 0.32},
	]


func tick(dt: float) -> void:
	spin += dt * (1.0 + parasol * 3.0)


## Fade out, move, fade back in. Returns false if the phase ended mid-teleport.
func teleport(to: Vector2) -> bool:
	level.fx.burst(position, ROSE, 14, 160.0)
	Game.sfx("zip", -6.0, 1.3)
	var tw := create_tween()
	tw.tween_property(self, "fade", 0.0, 0.18)
	if not await wait(0.2): return false
	position = to
	target = to
	level.fx.burst(position, LAV, 14, 160.0)
	var tw2 := create_tween()
	tw2.tween_property(self, "fade", 1.0, 0.2)
	return await wait(0.3)


func run_phase(p: int) -> void:
	match p:
		0:
			# Phase 1: teleport, twin counter-rotating petal spirals, then aimed fans.
			while true:
				if not await teleport(rand_spot()): return
				var a := randf() * TAU
				for i in 46:
					B.shoot(position, a + i * 0.27, 150.0, BS.PETAL, ROSE)
					B.shoot(position, -a - i * 0.27, 120.0, BS.PETAL, LAV)
					if i % 5 == 0:
						Game.sfx("shot2", -12.0)
					if not await wait(0.055): return
				if not await wait(0.3): return
				for k in 3:
					B.fan(position, aim(), 7, 0.9, 200.0, BS.ORB, Color("ffe07a"))
					if not await wait(0.4): return
				if not await wait(0.4): return
				if not await expose(): return
		1:
			# Phase 2: petal rain from the ceiling (snaking via wave_amp),
			# occasional rings, then aimed rice fans.
			if not await teleport(c + Vector2(0, -150)): return
			parasol = 1.0
			while true:
				var dur := 5.5
				var k := 0
				while dur > 0.0:
					var x := randf_range(arena.position.x + 10.0, arena.end.x - 10.0)
					B.shoot(Vector2(x, arena.position.y + 6.0), PI / 2.0 + randf_range(-0.15, 0.15), randf_range(90.0, 130.0), BS.PETAL,
							ROSE if k % 2 == 0 else Color("ffd0dc"), {"wave_amp": 24.0, "wave_freq": 3.0})
					k += 1
					if k % 11 == 0:
						B.ring(position, 16, 150.0, BS.ORB, LAV, randf() * TAU)
					dur -= 0.11
					if not await wait(0.11): return
				target = rand_spot()
				for i in 3:
					B.fan(position, aim(), 9, 1.4, 170.0, BS.RICE, Color("9fd49a"))
					if not await wait(0.35): return
				if not await wait(0.4): return
				parasol = 0.0
				if not await expose(): return
				parasol = 1.0
				target = c + Vector2(randf_range(-220, 220), -150)
		2:
			# Phase 3: four rotating lasers in a cross, petal rings, then
			# flower bursts at random spots.
			if not await teleport(c): return
			parasol = 1.0
			bark(2)
			while true:
				var a0 := randf() * TAU
				var dirv := 1.0 if randf() < 0.5 else -1.0
				for i in 4:
					B.laser(position, a0 + i * PI / 2.0, 1.0, 3.2, 16.0, ROSE, 0.42 * dirv)
				if not await wait(1.0): return
				for k in 5:
					B.ring(position, 14, 120.0, BS.PETAL, LAV, k * 0.22)
					if not await wait(0.6): return
				if not await wait(0.6): return
				# blooms around the arena
				for k in 2:
					for j in 5:
						var p2 := rand_spot(false)
						level.fx.ring(p2, ROSE, 40.0, 0.4)
						B.ring(p2, 10, 100.0, BS.PETAL, ROSE if j % 2 == 0 else Color("ffe07a"), randf() * TAU)
					if not await wait(0.9): return
				if not await expose(): return
				if not await teleport(c + Vector2(randf_range(-150, 150), randf_range(-80, 40))): return


func _draw() -> void:
	modulate.a = fade
	_draw_shadow_glow(LAV, 40.0)
	var bob := sin(t * 2.0) * 4.0
	draw_set_transform(Vector2(0, bob), 0, Vector2(1.5, 1.5))
	var hair := fc(LAV)
	var dress := fc(Color("2f2b3a"))
	# parasol (behind)
	if parasol > 0.0:
		var pc := Vector2(14, -34)
		var pts := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			pts.append(pc + Vector2(cos(a) * 26.0, sin(a) * 14.0))
		pts.append(pc)
		DU.poly(self, pts, fc(Color("ffd0dc")), 1.4)
		for i in 6:
			var a2 := PI + PI * (i + 0.5) / 6.0 + sin(spin) * 0.05
			draw_line(pc, pc + Vector2(cos(a2) * 26.0, sin(a2) * 14.0), Color("ff8fb8"), 1.2)
		draw_line(pc, pc + Vector2(0, 26), DU.INK, 2.0)
	# buns
	DU.circ(self, Vector2(-11, -31), 6.5, hair)
	DU.circ(self, Vector2(11, -31), 6.5, hair)
	DU.circ(self, Vector2(0, -24), 11.0, hair)
	# dress (bell)
	DU.poly(self, PackedVector2Array([Vector2(-6, -14), Vector2(6, -14), Vector2(15, 6), Vector2(-15, 6)]), dress, 1.4)
	draw_line(Vector2(-14, 4), Vector2(14, 4), Color("5fc49a"), 2.0)
	DU.poly(self, PackedVector2Array([Vector2(-6, -14), Vector2(6, -14), Vector2(4, -6), Vector2(-4, -6)]), fc(Color.WHITE), 1.0)
	# legs float
	DU.capsule(self, Vector2(-4, 6), Vector2(-5, 14), 3.0, fc(Color("fff1f0")), 1.0)
	DU.capsule(self, Vector2(4, 6), Vector2(5, 14), 3.0, fc(Color("fff1f0")), 1.0)
	# arms
	DU.capsule(self, Vector2(-6, -12), Vector2(-12, -2 + sin(t * 3.0) * 2.0), 3.0, fc(Color("fff1f0")), 1.0)
	DU.capsule(self, Vector2(6, -12), Vector2(13, -8), 3.0, fc(Color("fff1f0")), 1.0)
	# head
	DU.circ(self, Vector2(0, -22), 8.5, fc(Color("fff1f0")))
	for s in [-1.0, 1.0]:
		DU.ellipse(self, Vector2(s * 3.4, -21), 1.5, 2.2, fc(Color("e0607e")), 0.7)
	DU.poly(self, PackedVector2Array([Vector2(-9, -23), Vector2(-8, -30), Vector2(0, -33), Vector2(8, -30), Vector2(9, -23),
			Vector2(5, -27), Vector2(2, -24), Vector2(-1, -28), Vector2(-5, -24)]), hair, 1.1)
	draw_line(Vector2(-3, -15), Vector2(3, -15), DU.INK, 0.8)
	for i in 5:
		var a3 := i * TAU / 5.0
		draw_circle(Vector2(8, -29) + Vector2(cos(a3), sin(a3)) * 2.4, 1.6, Color("ffb3c8"))
	draw_set_transform(Vector2.ZERO)
