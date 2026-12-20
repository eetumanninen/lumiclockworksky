extends "res://scripts/boss.gd"
## Archivist Noor — chapter 3.
##
## Uses three signature attacks: star rings that freeze then home in
## (_stars), walls of cards with one gap to slip through (_card_wall), and a
## "clock" whose hands are lines of bullets sweeping around (_clock).
## Four phases, the last needing only 2 strikes.

const NAVY := Color("4d5fae")
const GOLD := Color("f2c14e")
var books_a := 0.0
var hand_m := 0.0
var hand_h := 0.0
var clock := false


func setup() -> void:
	boss_name = "Archivist Noor"
	bark_key = "noor"
	strikes = [3, 3, 3, 2]
	radius = 30.0
	move_k = 2.2
	phases = [
		{"name": "Index 「Catalog of Stars」", "at": 1.0},
		{"name": "Archive 「Overdue Notice」", "at": 0.72},
		{"name": "Clock 「Closing Time」", "at": 0.46},
		{"name": "Final Page 「The Last Chapter」", "at": 0.2},
	]


func tick(dt: float) -> void:
	books_a += dt * 1.4


## Ring of stars that pause mid-air, then all relaunch at Lumi.
func _stars(n: int, spd: float, col: Color) -> void:
	B.ring(position, n, spd, BS.STAR, col, randf() * TAU, {"stop_at": 0.55, "go_at": 1.15, "go_speed": 240.0, "spin": 5.0})


## A vertical wall of cards sliding across the arena, with a gap at a random height.
func _card_wall(from_left: bool) -> void:
	var gap := randf_range(arena.position.y + 70.0, arena.end.y - 70.0)
	var x := arena.position.x + 6.0 if from_left else arena.end.x - 6.0
	var y := arena.position.y + 12.0
	Game.sfx("shot2", -6.0)
	while y < arena.end.y:
		if absf(y - gap) > 58.0:
			B.shoot(Vector2(x, y), 0.0 if from_left else PI, 165.0, BS.CARD, GOLD if from_left else Color("e86a7a"))
		y += 22.0


## Rotating clock hands made of bullets. hand_m (minute) and hand_h (hour)
## turn at different speeds; `clock` tells _draw to show the clock face.
## Returns false if interrupted, like wait().
func _clock(dur: float, rate_m: float, rate_h: float) -> bool:
	clock = true
	var tt := 0.0
	while tt < dur:
		hand_m += rate_m * 0.07
		hand_h += rate_h * 0.07
		B.shoot(position, hand_m, 185.0, BS.RICE, Color("6fb0e8"))
		B.shoot(position, hand_m + PI, 185.0, BS.RICE, Color("6fb0e8"))
		B.shoot(position, hand_h, 140.0, BS.ORB, GOLD)
		tt += 0.07
		if not await wait(0.07):
			clock = false
			return false
	clock = false
	return true


func run_phase(p: int) -> void:
	match p:
		0:
			while true:
				target = rand_spot()
				if not await wait(0.6): return
				for k in 3:
					_stars(20, 200.0, Color("fff3a8") if k % 2 == 0 else Color("6fb0e8"))
					if not await wait(0.7): return
				if not await wait(0.6): return
				for k in 2:
					B.fan(position, aim(), 9, 1.2, 190.0, BS.CARD, Color("e86a7a"))
					if not await wait(0.45): return
				if not await wait(0.4): return
				if not await expose(): return
		1:
			target = c + Vector2(0, -130)
			var left := true
			while true:
				for k in 6:
					_card_wall(left)
					left = not left
					if not await wait(0.5): return
					B.fan(position, aim(), 3, 0.35, 210.0, BS.ORB, Color("c39be8"))
					if not await wait(0.6): return
					if k == 2:
						target = c + Vector2(randf_range(-200, 200), -130)
				if not await wait(0.6): return
				if not await expose(): return
		2:
			target = c
			if not await wait(0.8): return
			while true:
				hand_m = aim() + PI
				hand_h = hand_m + PI / 2.0
				if not await _clock(5.0, 1.15, -0.45): return
				B.ring(position, 30, 90.0, BS.SMALL, Color("fff3a8"))
				if not await wait(0.5): return
				_stars(24, 180.0, Color("6fb0e8"))
				if not await wait(0.8): return
				if not await expose(): return
		3:
			target = c + Vector2(0, -80)
			if not await wait(0.8): return
			var left := true
			while true:
				for k in 3:
					_card_wall(left)
					left = not left
					_stars(16, 170.0, Color("fff3a8"))
					if not await wait(1.3): return
				hand_m = randf() * TAU
				hand_h = hand_m + PI
				if not await _clock(3.0, 1.5, -1.5): return
				if not await wait(0.4): return
				if not await expose(): return


func _draw() -> void:
	_draw_shadow_glow(GOLD, 42.0)
	var bob := sin(t * 1.6) * 4.0
	# Books behind her (upper half of the orbit) are drawn first, the rest
	# last, so they appear to circle around her in 3D.
	# orbiting books
	for i in 5:
		var a := books_a + i * TAU / 5.0
		var p := Vector2(cos(a) * 58.0, sin(a) * 22.0 + bob - 10.0)
		if sin(a) < 0.0:
			_book(p, i)
	draw_set_transform(Vector2(0, bob), 0, Vector2(2.1, 2.1))
	var hair := fc(NAVY)
	DU.poly(self, PackedVector2Array([Vector2(-11, -26), Vector2(11, -26), Vector2(14, 6), Vector2(-14, 6)]), hair, 1.3)
	DU.poly(self, PackedVector2Array([Vector2(-8, -12), Vector2(8, -12), Vector2(13, 12), Vector2(-13, 12)]), fc(Color("2f5577")), 1.3)
	draw_line(Vector2(-6, -10), Vector2(0, 0), GOLD, 1.6)
	draw_line(Vector2(6, -10), Vector2(0, 0), GOLD, 1.6)
	DU.capsule(self, Vector2(-8, -9), Vector2(-14, 1), 3.2, fc(Color("2f5577")), 1.0)
	DU.capsule(self, Vector2(8, -9), Vector2(14, 1), 3.2, fc(Color("2f5577")), 1.0)
	DU.circ(self, Vector2(0, -21), 8.5, fc(Color("f3dccb")))
	for s in [-1.0, 1.0]:
		draw_arc(Vector2(s * 3.5, -20), 2.8, 0, TAU, 16, Color("3a2b2b"), 1.0, true)
		draw_circle(Vector2(s * 3.5, -20), 1.3, fc(Color("f2b53e")))
	DU.poly(self, PackedVector2Array([Vector2(-9.5, -20), Vector2(-9, -28), Vector2(0, -31), Vector2(9, -28), Vector2(9.5, -20),
			Vector2(5, -25), Vector2(0, -23), Vector2(-5, -25)]), hair, 1.1)
	draw_set_transform(Vector2.ZERO)
	if clock:
		draw_line(Vector2.ZERO, Vector2.from_angle(hand_m) * 70.0, Color(0.5, 0.75, 1.0, 0.7), 4.0)
		draw_line(Vector2.ZERO, Vector2.from_angle(hand_h) * 46.0, Color(1.0, 0.85, 0.4, 0.8), 6.0)
		draw_arc(Vector2.ZERO, 80.0, 0, TAU, 60, Color(1, 0.9, 0.6, 0.35), 2.0, true)
	for i in 5:
		var a2 := books_a + i * TAU / 5.0
		var p2 := Vector2(cos(a2) * 58.0, sin(a2) * 22.0 + bob - 10.0)
		if sin(a2) >= 0.0:
			_book(p2, i)


func _book(p: Vector2, i: int) -> void:
	var cols := [Color("e86a7a"), Color("6fb0e8"), Color("8ad1a0"), Color("c39be8"), Color("f2c14e")]
	var col: Color = cols[i % 5]
	draw_set_transform(p, sin(t * 2.0 + i) * 0.4, Vector2.ONE)
	DU.poly(self, PackedVector2Array([Vector2(-8, -6), Vector2(8, -6), Vector2(8, 6), Vector2(-8, 6)]), fc(col), 1.2)
	draw_rect(Rect2(-6, -4, 12, 8), Color(1, 1, 1, 0.85))
	draw_line(Vector2(0, -6), Vector2(0, 6), DU.INK, 1.0)
	draw_set_transform(Vector2.ZERO)
