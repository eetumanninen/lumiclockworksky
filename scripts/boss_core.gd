extends "res://scripts/boss.gd"
## The Heart of Halcyon — Papa's fear, and finally Papa himself.
##
## The final boss. Phases 1-3 are "fears"; phase 4 is the emotional turn:
## the boss becomes Papa, stops dealing contact damage, the music softens and
## the attacks slow down into gentle heart patterns. `calm` (0 -> 1) blends the
## visuals from angry red to soft pink during that last phase.

const RED := Color("ff4d6d")
const GOLDC := Color("ffd27a")
var ring_a := 0.0
var calm := 0.0
var lullaby_i := 0


func setup() -> void:
	boss_name = "Heart of Halcyon"
	bark_key = "core"
	strikes = [3, 3, 3, 2]
	radius = 38.0
	move_k = 1.8
	phases = [
		{"name": "Fear 「Don't Fall」", "at": 1.0},
		{"name": "Fear 「Don't Leave」", "at": 0.75},
		{"name": "Fear 「Don't Forget」", "at": 0.5},
		{"name": "Lullaby 「Good Morning, Lumi」", "at": 0.22},
	]


func tick(dt: float) -> void:
	ring_a += dt * (1.6 - calm * 1.2)
	if phase == 3:
		calm = move_toward(calm, 1.0, dt * 0.5)


## Phase 4 overrides the normal phase change: no "spell" sound or bark, a
## soft white flash instead, the HUD name changes to "Papa", and the title
## theme plays. Other phases use the base class version.
func enter_phase(p: int) -> void:
	if p == 3:
		_close_window()
		boss_name = "Papa"
		level.hud.boss_name.text = "Papa"
		contact = false
		Game.play_music("title", 2.5)
		phase = p
		gen += 1
		B.clear_all(true)
		invuln = 2.0
		hp = min(hp, max_hp * float(phases[p].at))
		level.hud.spell(phases[p].name)
		level.boss_phase_reached(p)
		level.hud.flash(Color(1, 0.95, 0.9, 0.8), 1.2)
		run_phase(p)
		return
	super.enter_phase(p)


## Fires bullets in a heart shape: each point on the heart outline becomes a
## bullet whose speed is scaled by its distance from the centre, so the shape
## keeps growing outward without distorting.
func _heart(spd: float, col: Color, n := 28) -> void:
	var pts := DU.heart_pts(Vector2.ZERO, 1.0)
	for i in range(0, pts.size(), max(1, floori(32.0 / n))):
		var v: Vector2 = pts[i]
		B.shoot(position, v.angle(), spd * v.length(), BS.ORB, col)
	Game.sfx("shot", -8.0)


func run_phase(p: int) -> void:
	match p:
		0:
			# Phase 1 "Don't Fall": rings, aimed fans, then falling rain.
			while true:
				target = rand_spot()
				if not await wait(0.6): return
				for k in 4:
					B.ring(position, 22, 150.0, BS.ORB, RED if k % 2 == 0 else GOLDC, k * 0.14)
					if not await wait(0.38): return
				for k in 3:
					B.fan(position, aim(), 7, 0.8, 240.0, BS.RICE, Color("6ff5ff"))
					if not await wait(0.28): return
				# falling rain
				for k in 18:
					var x := randf_range(arena.position.x, arena.end.x)
					B.shoot(Vector2(x, arena.position.y + 4.0), PI / 2.0, 0.0, BS.ORB, Color("ffb3c8"), {"accel": 260.0, "max_spd": 300.0})
					if not await wait(0.06): return
				if not await wait(0.6): return
				if not await expose(): return
		1:
			# Phase 2 "Don't Leave": rotating lasers plus petal spirals.
			target = c + Vector2(0, -40)
			if not await wait(0.8): return
			while true:
				var a0 := randf() * TAU
				for i in 3:
					B.laser(position, a0 + i * TAU / 3.0, 1.0, 3.6, 18.0, RED, 0.5)
				if not await wait(1.0): return
				var a := randf() * TAU
				for i in 60:
					B.shoot(position, a + i * 0.25, 140.0, BS.PETAL, Color("ff8fb8"))
					if i % 3 == 0:
						B.shoot(position, -a - i * 0.25, 110.0, BS.PETAL, GOLDC)
					if not await wait(0.045): return
				if not await wait(0.6): return
				target = c + Vector2(randf_range(-220, 220), randf_range(-120, 40))
				for k in 2:
					for j in 4:
						B.ring(rand_spot(false), 10, 100.0, BS.PETAL, RED, randf() * TAU)
					if not await wait(0.8): return
				if not await expose(): return
		2:
			# Phase 3 "Don't Forget": homing stars, a 3-armed sweep, then a card wall.
			target = c
			if not await wait(0.8): return
			while true:
				for k in 3:
					B.ring(position, 22, 210.0, BS.STAR, Color("fff3a8"), randf() * TAU, {"stop_at": 0.5, "go_at": 1.05, "go_speed": 250.0, "spin": 5.0})
					if not await wait(0.6): return
				var hm := aim() + PI
				var tt := 0.0
				while tt < 4.0:
					hm += 1.3 * 0.07
					for s in 3:
						B.shoot(position, hm + s * TAU / 3.0, 175.0, BS.RICE, Color("6fb0e8"))
					tt += 0.07
					if not await wait(0.07): return
				# walls of memory
				var gap := randf_range(arena.position.y + 70.0, arena.end.y - 70.0)
				var y := arena.position.y + 10.0
				while y < arena.end.y:
					if absf(y - gap) > 60.0:
						B.shoot(Vector2(arena.position.x + 6.0, y), 0.0, 160.0, BS.CARD, GOLDC)
					y += 22.0
				if not await wait(1.0): return
				if not await expose(): return
		3:
			# Phase 4 "Lullaby": slow hearts while Papa's lines appear on the HUD.
			target = c + Vector2(0, -20)
			if not await wait(1.5): return
			while true:
				if lullaby_i < 5:
					level.hud.bark(Story.BARKS.papa_lullaby[lullaby_i])
					lullaby_i += 1
				for k in 3:
					_heart(70.0, Color("ffb3c8") if k % 2 == 0 else Color("fff3a8"))
					if not await wait(1.3): return
				B.ring(position, 16, 70.0, BS.PETAL, Color("ffd0dc"), randf() * TAU)
				if not await wait(1.0): return
				if not await expose(): return
				target = c + Vector2(randf_range(-160, 160), randf_range(-80, 20))


func _draw() -> void:
	var base := RED.lerp(Color("ffd0dc"), calm)
	_draw_shadow_glow(base.lerp(GOLDC, 0.3), 50.0)
	# Heartbeat: sin^8 makes a sharp, short pulse instead of a smooth wobble.
	var beat := 1.0 + 0.06 * pow(maxf(0.0, sin(t * 4.0)), 8.0) * (1.0 - calm * 0.5)
	# rotating rings
	for i in 3:
		var r := 52.0 + i * 12.0
		var a := ring_a * (1.0 if i % 2 == 0 else -1.3) + i
		draw_arc(Vector2.ZERO, r, a, a + PI * 1.3, 32, DU.INK, 6.0, true)
		draw_arc(Vector2.ZERO, r, a, a + PI * 1.3, 32, fc(GOLDC.lerp(Color.WHITE, calm * 0.5)), 3.0, true)
		draw_circle(Vector2.from_angle(a) * r, 4.0, fc(base))
	# gears
	DU.gear(self, Vector2(-34, -30), 13.0, 9, ring_a, fc(Color("e0a84a")), 1.4)
	DU.gear(self, Vector2(36, -26), 10.0, 8, -ring_a * 1.3, fc(Color("e0a84a")), 1.4)
	# heart crystal
	var hp_pts := DU.heart_pts(Vector2(0, 2), 34.0 * beat)
	DU.poly(self, hp_pts, fc(base), 2.2)
	DU.poly(self, DU.heart_pts(Vector2(-8, -6), 12.0 * beat), fc(base.lightened(0.45)), 0.0)
	# eye / face
	if calm < 0.5:
		DU.ellipse(self, Vector2(0, 2), 12.0, 8.0, Color("1d2340"), 1.2)
		draw_circle(Vector2(0, 2) + (level.player.position - position).normalized() * 3.0, 4.0, Color("ffe7a8"))
	else:
		# gentle closed eyes + smile
		for s in [-1.0, 1.0]:
			draw_arc(Vector2(s * 8.0, 0), 4.0, PI * 1.1, PI * 1.9, 10, DU.INK, 2.0, true)
		draw_arc(Vector2(0, 8), 5.0, PI * 0.15, PI * 0.85, 10, DU.INK, 2.0, true)
	# glitch slices when angry
	if calm < 0.3 and fmod(t, 1.7) < 0.12:
		draw_rect(Rect2(-40, randf_range(-30, 30), 80, 4), Color(0.4, 1, 1, 0.6))
