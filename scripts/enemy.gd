extends Node2D
## City guard machines: turret, drone, spinner. One grapple-strike destroys them.
##
## Enemies are plain Node2Ds updated by level.gd (not physics bodies). They
## only act while near the camera (`active`), so off-screen enemies don't
## fire bullets the player can't see. Bullet difficulty scales with the
## chapter's `tier` (0 in the prologue up to 4 in the final chapter).

const DU = preload("res://scripts/draw_util.gd")
const BS = preload("res://scripts/bullets.gd")

var level
var kind := "turret"
# Duck-typed flags other scripts check: is_enemy marks grapple targets and
# contact damage; pickups share the same fields set to false.
var is_enemy := true
var alive := true
var active := false
var radius := 14.0
# home: spawn point (for resets and to leash drones). mount: which wall a turret is attached to.
var home := Vector2.ZERO
var mount := Vector2.UP
# timer counts down to the next attack; charge (0-1) drives the "about to fire" glow.
var timer := 1.0
var charge := 0.0
var t := 0.0
var ang := 0.0
var spin_a := 0.0
var spin_on := true
var flash := 0.0
var bob_ph := 0.0
var col := Color("ff8fb8")


func _ready() -> void:
	z_index = 4
	bob_ph = randf() * TAU
	timer = randf_range(0.6, 1.6)
	col = {"town": Color("ff8fb8"), "steam": Color("ff9a5c"), "garden": Color("c9a8ff"),
			"archive": Color("6fb0e8"), "heart": Color("ff4d6d")}.get(level.theme, Color("ff8fb8"))


## Runs once the whole level exists, so turrets can look at the tiles around
## them and attach to the nearest floor, ceiling or wall.
func on_level_ready() -> void:
	if kind == "turret":
		var T: float = level.T
		if level.solid_at(position + Vector2(0, T)):
			mount = Vector2.UP
			position.y += 4.0
		elif level.solid_at(position + Vector2(0, -T)):
			mount = Vector2.DOWN
			position.y -= 4.0
		elif level.solid_at(position + Vector2(-T, 0)):
			mount = Vector2.RIGHT
		elif level.solid_at(position + Vector2(T, 0)):
			mount = Vector2.LEFT
		else:
			mount = Vector2.ZERO
		home = position
	radius = 15.0 if kind != "spinner" else 17.0


## Called by level.gd on player respawn: everything comes back.
func reset() -> void:
	alive = true
	position = home
	timer = randf_range(0.8, 1.6)
	charge = 0.0
	visible = true


## Any strike kills in one hit. Returns true so the player knows it was a kill.
func hit(_dir: Vector2) -> bool:
	if not alive:
		return false
	alive = false
	visible = false
	level.fx.explode(position, col, 1.0)
	Game.sfx("explode", -2.0)
	level.player.overdrive = min(100.0, level.player.overdrive + 6.0)
	return true


func update(dt: float) -> void:
	if not alive:
		return
	t += dt
	flash = max(0.0, flash - dt)
	# Only simulate when within roughly one screen of the camera.
	var cc: Vector2 = level.cam.center
	active = absf(position.x - cc.x) < 560.0 and absf(position.y - cc.y) < 360.0
	if not active:
		return
	var pl = level.player
	var pp: Vector2 = pl.core()
	var tier: int = level.tier
	var B = level.bullets
	match kind:
		# Turret: turn smoothly toward Lumi, then fire a fan of orbs.
		# Won't shoot through walls.
		"turret":
			var want := (pp - position).angle()
			ang = lerp_angle(ang, want, 1.0 - exp(-dt * 6.0))
			timer -= dt
			# Glow ramps up during the last 0.45s as a warning to the player.
			if timer < 0.45:
				charge = 1.0 - timer / 0.45
			if timer <= 0.0:
				charge = 0.0
				timer = 1.8 - 0.15 * tier
				if level.line_clear(position, pp) and position.distance_to(pp) < 520.0:
					var n := 3 if tier < 2 else 5
					B.fan(position + Vector2.from_angle(ang) * 14.0, ang, n, 0.18 * n, 175.0 + 15.0 * tier, BS.ORB, col)
					if tier >= 3:
						B.fan(position, ang, 3, 0.4, 120.0, BS.RICE, Color("6ff5ff"))
		"drone":
			# Drone: hover above and to the side of Lumi, but never stray more
			# than 170px from home; fire a ring of bullets periodically.
			bob_ph += dt
			var side := signf(position.x - pp.x)
			if side == 0.0:
				side = 1.0
			var goal := pp + Vector2(side * 150.0, -110.0)
			goal = home + (goal - home).limit_length(170.0)
			# Exponential smoothing: 1 - exp(-dt * k) makes the lerp frame-rate independent.
			position = position.lerp(goal + Vector2(0, sin(bob_ph * 2.5) * 8.0), 1.0 - exp(-dt * 1.4))
			timer -= dt
			if timer < 0.4:
				charge = 1.0 - timer / 0.4
			if timer <= 0.0:
				charge = 0.0
				timer = 2.5 - 0.15 * tier
				if position.distance_to(pp) < 520.0:
					B.ring(position, 10 + tier * 2, 125.0 + 10.0 * tier, BS.SMALL, col, randf() * TAU)
					if tier >= 1:
						B.fan(position, B.aim(position), 3, 0.3, 190.0, BS.RICE, Color("6ff5ff"))
		"spinner":
			# Spinner: alternates between spraying a rotating spiral and resting,
			# which gives the player a window to approach.
			timer -= dt
			if spin_on:
				spin_a += dt * 2.6
				# Fires roughly every 0.11s.
				if fmod(t, 0.11) < dt:
					var arms := 2 + floori(tier / 2.0)
					for i in arms:
						B.shoot(position, spin_a + TAU * i / arms, 115.0 + 8.0 * tier, BS.STAR, col, {"spin": 4.0})
				if timer <= 0.0:
					spin_on = false
					timer = 1.4
			elif timer <= 0.0:
				spin_on = position.distance_to(pp) < 480.0
				timer = 2.6
	queue_redraw()


## Hand-drawn look for each enemy type. `charge` brightens the eye/glow as a tell.
func _draw() -> void:
	if not alive:
		return
	var light: Texture2D = Game.tex("fx/light")
	var glow := Color(col.r, col.g, col.b, 0.35 + charge * 0.5)
	draw_texture_rect(light, Rect2(-30, -30, 60, 60), false, glow)
	match kind:
		"turret":
			if mount != Vector2.ZERO:
				var base_rot := mount.angle() + PI / 2.0
				draw_set_transform(Vector2.ZERO, base_rot, Vector2.ONE)
				DU.poly(self, PackedVector2Array([Vector2(-13, 12), Vector2(13, 12), Vector2(9, 3), Vector2(-9, 3)]), Color("4a4e63"), 1.4)
				draw_set_transform(Vector2.ZERO)
			var bd := Vector2.from_angle(ang)
			DU.capsule(self, Vector2.ZERO, bd * 16.0, 7.0, Color("5a5f7a"), 1.4)
			draw_circle(bd * 16.0, 2.6, col.lightened(charge * 0.6))
			DU.circ(self, Vector2.ZERO, 10.0, Color("e9eef8"), 1.5)
			DU.circ(self, bd * 3.0, 5.0, col.lerp(Color.WHITE, charge), 1.0)
			draw_circle(bd * 3.0 + Vector2(-1.5, -1.5), 1.6, Color.WHITE)
		"drone":
			var y := sin(t * 3.0) * 1.5
			var pa := t * 40.0
			draw_line(Vector2(0, -12 + y), Vector2(0, -17 + y), DU.INK, 2.0)
			draw_set_transform(Vector2(0, -18 + y), 0, Vector2(cos(pa), 1))
			DU.capsule(self, Vector2(-11, 0), Vector2(11, 0), 3.0, Color("9fe8ff"), 1.0)
			draw_set_transform(Vector2.ZERO)
			DU.circ(self, Vector2(0, y), 12.0, Color("e9eef8"), 1.5)
			for s in [-1.0, 1.0]:
				DU.poly(self, PackedVector2Array([Vector2(s * 10, -4 + y), Vector2(s * 18, -9 + y), Vector2(s * 15, 4 + y)]), col, 1.2)
			DU.ellipse(self, Vector2(0, 2 + y), 7.5, 6.0, Color("1d2340"), 1.0)
			var pp: Vector2 = level.player.position - position
			var look := pp.normalized() * 2.0
			draw_circle(Vector2(0, 2 + y) + look, 3.2, Color("ff4d6d").lerp(Color.WHITE, charge))
		"spinner":
			var c2 := col if spin_on else col.darkened(0.3)
			DU.gear(self, Vector2.ZERO, 16.0, 10, spin_a, Color("e3b26a"), 1.4)
			for i in 5:
				var a := spin_a * 0.5 + i * TAU / 5.0
				DU.ellipse(self, Vector2.from_angle(a) * 8.0, 6.0, 3.5, c2, 1.0, a)
			DU.circ(self, Vector2.ZERO, 5.0, Color.WHITE, 1.2)
