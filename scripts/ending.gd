extends Node2D
## Ending: the dome opens, credits roll, epilogue at the memorial, stats.
##
## The whole ending is one async script in _run(): each step awaits the
## previous one (dialogue, credits scroll, more dialogue). `scene` tells _draw()
## which backdrop to paint; `st` is time since the current scene started.
## Collecting all 8 memory fragments unlocks a secret epilogue line.

const DialogS = preload("res://scripts/dialogue.gd")
const Story = preload("res://scripts/story.gd")
const DU = preload("res://scripts/draw_util.gd")

var dlg
var scene := "sky"
var t := 0.0
var st := 0.0
var credits: VBoxContainer
var ui: CanvasLayer
var end_box: VBoxContainer
var blink := 0.0
var can_leave := false


func _ready() -> void:
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	dlg = DialogS.new()
	add_child(dlg)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	# Mark the game as beaten so Chapter Select unlocks everything.
	Game.data.cleared = true
	Game.data.chapter = Game.CHAPTERS.size()
	Game.data.checkpoint = -1
	Game.save_game()
	_run()


func _run() -> void:
	await get_tree().create_timer(1.2).timeout
	await dlg.run(Story.D.ending)
	_set_scene("credits")
	_build_credits()
	# Credits scroll for 38s; holding advance speeds them up 6x.
	var dur := 38.0
	var el := 0.0
	while el < dur:
		await get_tree().process_frame
		var d := get_process_delta_time()
		el += d * (6.0 if Input.is_action_pressed("advance") else 1.0)
		credits.position.y = 560.0 - el * 34.0
	credits.queue_free()
	_set_scene("memorial")
	await get_tree().create_timer(1.6).timeout
	await dlg.run(Story.D.epilogue)
	# Secret ending: Lumi's arm blinks (see `blink` in _draw).
	if Game.data.fragments.size() >= 8:
		blink = 1.0
		await get_tree().create_timer(1.4).timeout
		await dlg.run(Story.D.epilogue_secret)
	await get_tree().create_timer(0.8).timeout
	_set_scene("end")
	_build_end()
	await get_tree().create_timer(1.5).timeout
	can_leave = true


func _set_scene(s: String) -> void:
	scene = s
	st = 0.0


func _build_credits() -> void:
	credits = VBoxContainer.new()
	credits.position = Vector2(0, 560)
	credits.size = Vector2(960, 0)
	credits.add_theme_constant_override("separation", 14)
	ui.add_child(credits)
	var rows := [
		["Lumi & the Clockwork Sky", 44, Color.WHITE], ["", 20, Color.WHITE],
		["A tiny game about a girl, her grappling arm,", 20, Color("fff0f6")], ["and a father who held up the sky.", 20, Color("fff0f6")],
		["", 30, Color.WHITE],
		["Design, Story, Code", 16, Color("ff8fb8")], ["Generated with Claude, for you", 22, Color.WHITE], ["", 12, Color.WHITE],
		["Art, Portraits, Music, Voices", 16, Color("ff8fb8")], ["Procedurally drawn & synthesized", 22, Color.WHITE], ["", 12, Color.WHITE],
		["Inspired by", 16, Color("ff8fb8")], ["SANABI  •  Rabi-Ribi  •  Celeste", 22, Color.WHITE], ["", 12, Color.WHITE],
		["Fonts", 16, Color("ff8fb8")], ["M PLUS Rounded 1c  •  Fredoka  (SIL Open Font License)", 18, Color.WHITE], ["", 12, Color.WHITE],
		["Engine", 16, Color("ff8fb8")], ["Godot Engine", 22, Color.WHITE], ["", 40, Color.WHITE],
		["Starring", 16, Color("ff8fb8")], ["Lumi", 22, Color.WHITE], ["Pip", 22, Color.WHITE], ["Steamwarden Kettle", 22, Color.WHITE],
		["Vesper", 22, Color.WHITE], ["Archivist Noor", 22, Color.WHITE], ["and Papa", 22, Color("ffcf5c")], ["", 60, Color.WHITE],
		["Thank you for playing.", 30, Color.WHITE],
	]
	for r in rows:
		var l := Game.make_label(r[0], r[1], r[2], true, 6)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(960, 0)
		if r[1] >= 40:
			l.label_settings.font = Game.font_title
		credits.add_child(l)


func _build_end() -> void:
	end_box = VBoxContainer.new()
	end_box.position = Vector2(0, 150)
	end_box.size = Vector2(960, 300)
	end_box.add_theme_constant_override("separation", 12)
	ui.add_child(end_box)
	var tsec := int(float(Game.data.time))
	var rows := [
		["THE END", 64, Color.WHITE],
		["Time  %d:%02d:%02d" % [floori(tsec / 3600.0), floori(tsec / 60.0) % 60, tsec % 60], 22, Color("fff0f6")],
		["Retries  %d" % int(Game.data.deaths), 22, Color("fff0f6")],
		["Memories  %d / 8" % Game.data.fragments.size(), 22, Color("bdf3ff")],
		["", 20, Color.WHITE],
		["press any key", 16, Color(1, 1, 1, 0.7)],
	]
	for r in rows:
		var l := Game.make_label(r[0], r[1], r[2], true, 8, Color("6a3a8a"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(960, 0)
		if r[1] >= 40:
			l.label_settings.font = Game.font_title
		end_box.add_child(l)
	end_box.modulate.a = 0.0
	create_tween().tween_property(end_box, "modulate:a", 1.0, 1.5)


## After the stats appear, any key or click returns to the title.
func _input(e: InputEvent) -> void:
	if can_leave and (e is InputEventKey or e is InputEventMouseButton) and e.is_pressed():
		can_leave = false
		Game.main.goto_title()


func _process(delta: float) -> void:
	t += delta
	st += delta
	queue_redraw()


## Draws a horizontally scrolling, tiling background.
func _bg(bg_name: String, speed: float, a := 1.0) -> void:
	var sz := Vector2(1072, 604)
	var tex: Texture2D = Game.tex("bg/" + bg_name)
	var ox := -fposmod(t * speed, sz.x)
	for i in 2:
		draw_texture_rect(tex, Rect2(Vector2(ox + i * sz.x, -32), sz), false, Color(1, 1, 1, a))


func _draw() -> void:
	match scene:
		"sky":
			_bg("heart_far", 4.0)
			var k: float = clamp(st / 6.0, 0.0, 1.0)
			# light pouring in
			var light: Texture2D = Game.tex("fx/light")
			draw_texture_rect(light, Rect2(480 - 500 * k - 100, -300, 1000 * k + 200, 900), false, Color(1, 1, 0.9, 0.7 * k))
			# ship rising away
			var sp := Vector2(200 + st * 26.0, 420 - st * 22.0)
			draw_texture_rect(light, Rect2(sp - Vector2(40, 40), Vector2(80, 80)), false, Color(1, 0.9, 0.7, 0.8))
			DU.poly(self, PackedVector2Array([sp + Vector2(-22, 0), sp + Vector2(22, 0), sp + Vector2(14, 8), sp + Vector2(-14, 8)]), Color("fff4e6"), 1.4)
			DU.ellipse(self, sp + Vector2(0, -12), 26.0, 10.0, Color("ffd0dc"), 1.4)
			draw_rect(Rect2(0, 0, 960, 540), Color(1, 1, 1, max(0.0, 1.0 - st * 0.4)))
		"credits":
			_bg("garden_far", 6.0)
			_bg("garden_mid", 16.0)
			draw_rect(Rect2(0, 0, 960, 540), Color(0.1, 0.05, 0.2, 0.55))
		"memorial", "end":
			_bg("garden_far", 3.0)
			# hill
			DU.ellipse(self, Vector2(480, 640), 640.0, 230.0, Color("7ddc8e"), 0.0)
			DU.ellipse(self, Vector2(480, 650), 600.0, 210.0, Color("5fc47a"), 0.0)
			# flowers
			# Fixed seed: the same flowers appear in the same places every frame.
			var rnd := RandomNumberGenerator.new()
			rnd.seed = 7
			for i in 40:
				var p := Vector2(rnd.randf_range(120, 840), rnd.randf_range(440, 530))
				var sw := sin(t * 2.0 + i) * 2.0
				draw_line(p, p + Vector2(sw, -12), Color("3f9a5a"), 1.5)
				for j in 5:
					var a := j * TAU / 5.0
					draw_circle(p + Vector2(sw, -13) + Vector2(cos(a), sin(a)) * 3.2, 2.6, Color("ffe07a"))
				draw_circle(p + Vector2(sw, -13), 1.8, Color("ff9a5c"))
			# memorial pole with Papa's scarf
			var top := Vector2(560, 300)
			draw_line(Vector2(560, 440), top, DU.INK, 6.0)
			draw_line(Vector2(560, 440), top, Color("8a6a5a"), 3.5)
			DU.gear(self, top, 12.0, 8, t * 0.4, Color("e0a84a"), 1.4)
			var pts := PackedVector2Array()
			for i in 12:
				pts.append(top + Vector2(10 + i * 9.0, 12 + i * 2.0 + sin(t * 4.0 - i * 0.7) * (2.0 + i * 0.8)))
			draw_polyline(pts, DU.INK, 9.0, true)
			draw_polyline(pts, Color("e8384f"), 6.0, true)
			# Lumi seen from behind
			var lp := Vector2(470, 452)
			DU.capsule(self, lp + Vector2(-3, -8), lp + Vector2(-4, 4), 5.0, Color("2f2945"))
			DU.capsule(self, lp + Vector2(3, -8), lp + Vector2(4, 4), 5.0, Color("2f2945"))
			DU.poly(self, PackedVector2Array([lp + Vector2(-7, -30), lp + Vector2(7, -30), lp + Vector2(10, -10), lp + Vector2(-10, -10)]), Color("fff4e6"), 1.4)
			DU.capsule(self, lp + Vector2(7, -26), lp + Vector2(12, -12), 6.0, Color("5a5f7a"), 1.3)
			var glow := 0.0
			# Two quick blinks every 1.6 seconds, like a signal.
			if blink > 0.0:
				glow = 1.0 if fmod(st, 1.6) < 0.12 or (fmod(st, 1.6) > 0.25 and fmod(st, 1.6) < 0.37) else 0.0
			draw_circle(lp + Vector2(12, -12), 2.5 + glow * 2.0, Color(1, 0.5, 0.75, 0.6 + glow * 0.4))
			if glow > 0.0:
				draw_texture_rect(Game.tex("fx/light"), Rect2(lp + Vector2(-8, -32), Vector2(40, 40)), false, Color(1, 0.5, 0.75, 0.8))
			DU.circ(self, lp + Vector2(0, -42), 13.0, Color("eef0fa"))
			DU.poly(self, PackedVector2Array([lp + Vector2(-10, -44), lp + Vector2(-16, -24), lp + Vector2(-8, -30)]), Color("b9b8de"), 1.2)
			DU.capsule(self, lp + Vector2(-7, -31), lp + Vector2(7, -31), 5.0, Color("e8384f"), 1.2)
			var sc := PackedVector2Array()
			for i in 6:
				sc.append(lp + Vector2(-4 - i * 6.0, -30 + i * 2.0 + sin(t * 5.0 - i) * (1.0 + i * 0.6)))
			draw_polyline(sc, Color("e8384f"), 4.0, true)
			if scene == "end":
				draw_rect(Rect2(0, 0, 960, 540), Color(0.1, 0.05, 0.2, 0.5))
