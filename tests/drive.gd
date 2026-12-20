extends Node
## Debug-only scripted test driver (enabled with -- --drive=<scenario>). Not used in normal play.
##
## How it works: it fakes button presses with Input.action_press/release and
## overrides the aim point (player.aim_override), then prints the player's
## state twice a second so a run can be checked from the console log.
## Scenarios: edge, walk, grapple, strike, cheese (spam the grapple at a boss),
## bosshit (strike only during windows), boss (auto-hit through a fight),
## ui_title / ui_pause (open the controls panels for screenshots).
var t := 0.0
var scen := ""
var step := 0
var lvl = null
var log_t := 0.0
var marks := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	scen = String(Game.debug.drive)
	print("[drive] scenario ", scen)


## Simulates holding (on) or releasing (off) an input action.
func _press(a: String, on: bool) -> void:
	if on:
		Input.action_press(a)
	else:
		Input.action_release(a)


## The current level, or null when on the title/ending screen.
func _level():
	var m = Game.main
	if m and m.current and m.current.get("player") != null:
		return m.current
	return null


func _process(delta: float) -> void:
	t += delta / maxf(Engine.time_scale, 0.01)
	lvl = _level()
	if scen == "ui_title" and Game.main and Game.main.current and Game.main.current.has_method("_controls") and not marks.has("c"):
		marks.c = true
		Game.main.current._controls()
	if scen == "ui_pause" and lvl != null and not lvl.frozen and t > 3.0 and not marks.has("p"):
		marks.p = true
		lvl.pause_layer.open()
		lvl.pause_layer._controls()
	if lvl == null or lvl.frozen:
		return
	var p = lvl.player
	log_t -= delta
	if log_t <= 0.0:
		log_t = 0.5
		var bs := ""
		if lvl.boss != null and is_instance_valid(lvl.boss):
			bs = " boss hp=%.0f ph=%d" % [lvl.boss.hp, lvl.boss.phase]
		print("[drive] aim=%s hk=%s t=%.1f pos=(%.0f,%.0f) tile=(%d,%d) st=%d hook=%d gnd=%s hp=%d od=%.0f bullets=%d%s" % [p.aim_kind, p.hook_kind, t, p.position.x, p.position.y,
				int(p.position.x / 24), int(p.position.y / 24), p.state, p.hook_state, p.on_ground, p.hp, p.overdrive, lvl.bullets.list.size(), bs])
	match scen:
		"edge":
			_press("right", true)
			if t > 1.0 and t < 3.5:
				print("[edge] t=%.2f pos=(%.1f,%.1f) vel=(%.0f,%.0f) st=%d gnd=%s inv=%.2f safe=(%.0f,%.0f)" % [t, p.position.x, p.position.y, p.vel.x, p.vel.y, p.state, p.on_ground, p.invuln, p.safe_pos.x, p.safe_pos.y])
		"walk":
			_press("right", t > 1.0 and t < 6.0)
			_press("jump", fmod(t, 1.2) < 0.25 and t > 2.0)
		"grapple":
			# from prologue start: run right, grapple the bridge, swing across
			_press("right", t > 0.5)
			_press("jump", fmod(t, 0.8) < 0.3 and not marks.has("g"))
			p.aim_override = Vector2(52 * 24, 11 * 24 + 20)
			if p.position.x > 41 * 24 and not marks.has("g"):
				marks.g = true
				_press("grapple", true)
			if marks.has("g") and p.position.x > 58 * 24:
				_press("grapple", false)
			if t > 9.0:
				_press("grapple", false)
		"strike":
			_press("right", t > 0.5 and t < 1.0)
			var e = null
			var bd := 1e9
			for en in lvl.entities:
				if en.get("is_enemy") and en.alive and en.position.distance_to(p.position) < bd:
					bd = en.position.distance_to(p.position)
					e = en
			if e:
				p.aim_override = e.position
				if fmod(t, 1.0) < 0.02:
					var o: Vector2 = p.hand_pos()
					var aimv: Vector2 = (e.position - o).normalized()
					print("[dbg] e=", e.kind, " pos=", e.position, " active=", e.active, " alive=", e.alive, " clear=", lvl.line_clear(o, e.position), " ray=", lvl.raycast(o, aimv, 340.0))
				_press("grapple", fmod(t, 1.0) < 0.5)
		"cheese":
			Game.settings.invincible = false
			if lvl.boss == null:
				if not marks.has("tp"):
					marks.tp = true
					p.position = lvl.arena.get_center() + Vector2(0, lvl.arena.size.y * 0.5 - 20)
				return
			var bb = lvl.boss
			if not bb.started:
				return
			p.aim_override = bb.position
			_press("grapple", fmod(t, 0.2) < 0.1)
			if fmod(t, 1.0) < delta:
				print("[cheese] t=%.1f boss_hp=%.0f exposed=%s player_hp=%d inv=%.2f st=%d" % [t, bb.hp, bb.exposed, p.hp, p.invuln, p.state])
		"bosshit":
			# real zip-strikes during windows, no invincibility; logs player hp after each strike
			Game.settings.invincible = false
			if lvl.boss == null:
				if not marks.has("tp"):
					marks.tp = true
					p.position = lvl.arena.get_center() + Vector2(0, lvl.arena.size.y * 0.5 - 20)
				return
			var bh = lvl.boss
			if not bh.started:
				return
			p.aim_override = bh.position
			var want: bool = bh.exposed and bh.expose_t < 2.7
			_press("grapple", want)
			if p.state == p.ZIP_TARGET:
				marks.z = true
			if marks.has("z") and p.state == p.NORMAL:
				marks.erase("z")
				marks.after = t
				marks.hp0 = p.hp
			if marks.has("after") and t - float(marks.after) > 1.0:
				print("[bosshit] after strike: boss_hp=%.0f player_hp %d -> %d dist=%.0f" % [bh.hp, int(marks.hp0), p.hp, p.position.distance_to(bh.position)])
				marks.erase("after")
		"boss":
			Game.settings.invincible = true
			if lvl.boss == null:
				if not marks.has("tp"):
					marks.tp = true
					p.position = lvl.arena.get_center() + Vector2(0, lvl.arena.size.y * 0.5 - 20)
				return
			var b = lvl.boss
			if not b.started:
				return
			if b.exposed and b.expose_t < 2.5 and not marks.has("shot") and Game.debug.has("wshot"):
				marks.shot = true
				get_viewport().get_texture().get_image().save_png(String(Game.debug.wshot))
			# strike ~0.6 s into each window
			if b.exposed and b.expose_t < 2.4 and b.alive:
				print("[drive] STRIKE in window, boss hp before=%.0f phase=%d" % [b.hp, b.phase])
				b.hit(Vector2.RIGHT)
			_press("left", fmod(t, 3.0) < 1.5)
			_press("right", fmod(t, 3.0) >= 1.5)
			_press("dash", fmod(t, 0.7) < 0.05)
