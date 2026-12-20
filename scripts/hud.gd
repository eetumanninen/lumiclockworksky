extends CanvasLayer
## In-game HUD.
##
## Two kinds of HUD elements:
##   - Text/panels (hints, chapter card, spell name, boss barks, fragment log)
##     are regular Control nodes built once in _ready() and faded in/out by
##     simple countdown timers in _process().
##   - Hearts, overdrive meter, boss bar and crosshair are drawn by hand every
##     frame in _draw_hud(), since they change constantly.
## Other scripts call the small "api" functions (hint, spell, bark, flash...).

const DU = preload("res://scripts/draw_util.gd")
const Story = preload("res://scripts/story.gd")

var level
var canvas: Node2D
var t := 0.0
var boss = null
# boss_lag: the white "recent damage" bar that slowly catches up with real HP.
var boss_lag := 1.0
var boss_shake := 0.0
var meter_shake := 0.0
# shown_hp + heart_pop: detect lost hearts so they can play a little pop animation.
var shown_hp := 5
var heart_pop := []

var hint_panel: PanelContainer
var side_stack: VBoxContainer
var hint_label: Label
var hint_t := 0.0
var card_label: Label
var card_sub: Label
var spell_label: Label
var spell_t := 0.0
var boss_name: Label
var bark_box: PanelContainer
var bark_portrait: TextureRect
var bark_name: Label
var bark_text: Label
var bark_t := 0.0
var bark_full := ""
var bark_shown := 0.0
var bark_who := ""
var frag_panel: PanelContainer
var frag_label: Label
var frag_t := 0.0
var flash_rect: ColorRect
var burst_label: Label
var expose_label: Label


func _ready() -> void:
	layer = 10
	canvas = Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_draw_hud)
	# hint
	hint_panel = _panel(Color(0.1, 0.07, 0.2, 0.78), Color("ff8fb8"))
	hint_label = Game.make_label("", 14, Color.WHITE, false, 0)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size = Vector2(300, 0)
	hint_panel.add_child(hint_label)
	hint_panel.modulate.a = 0.0
	hint_panel.visible = false
	# top-left stack under the hearts / meter for hints and memory logs
	side_stack = VBoxContainer.new()
	side_stack.position = Vector2(14, 84)
	side_stack.add_theme_constant_override("separation", 8)
	side_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side_stack)
	side_stack.add_child(hint_panel)
	# chapter card
	card_label = Game.make_label("", 40, Color.WHITE, true, 10, Color("2a2140"))
	card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_label.size = Vector2(960, 60)
	card_label.position = Vector2(0, 200)
	card_label.label_settings.font = Game.font_title
	card_label.modulate.a = 0.0
	add_child(card_label)
	# spell banner
	spell_label = Game.make_label("", 22, Color("fff0f6"), true, 8, Color("8a2050"))
	spell_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	spell_label.size = Vector2(600, 40)
	spell_label.position = Vector2(340, 64)
	spell_label.modulate.a = 0.0
	add_child(spell_label)
	boss_name = Game.make_label("", 16, Color.WHITE, true, 6)
	boss_name.position = Vector2(230, 6)
	boss_name.visible = false
	add_child(boss_name)
	burst_label = Game.make_label("Q  BURST!", 14, Color("fff0f6"), true, 5, Color("8a2050"))
	burst_label.position = Vector2(184, 47)
	burst_label.visible = false
	add_child(burst_label)
	expose_label = Game.make_label("✦ OPENING — STRIKE! ✦", 28, Color("fff6d0"), true, 11, Color("5a2a08"))
	expose_label.label_settings.font = Game.font_title
	expose_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expose_label.size = Vector2(960, 40)
	expose_label.position = Vector2(0, 92)
	expose_label.visible = false
	add_child(expose_label)
	# bark
	bark_box = _panel(Color(0.08, 0.06, 0.16, 0.85), Color("6ff5ff"))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	bark_portrait = TextureRect.new()
	bark_portrait.custom_minimum_size = Vector2(64, 64)
	bark_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bark_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var clip := Control.new()
	clip.custom_minimum_size = Vector2(64, 64)
	clip.clip_contents = true
	clip.add_child(bark_portrait)
	bark_portrait.size = Vector2(110, 130)
	bark_portrait.position = Vector2(-23, -22)
	hb.add_child(clip)
	var vb := VBoxContainer.new()
	bark_name = Game.make_label("", 15, Color("6ff5ff"), true, 4)
	bark_text = Game.make_label("", 16, Color.WHITE, false, 0)
	bark_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bark_text.custom_minimum_size = Vector2(300, 0)
	vb.add_child(bark_name)
	vb.add_child(bark_text)
	hb.add_child(vb)
	bark_box.add_child(hb)
	bark_box.position = Vector2(16, 440)
	bark_box.modulate.a = 0.0
	add_child(bark_box)
	# fragment popup
	frag_panel = _panel(Color(0.06, 0.08, 0.16, 0.9), Color("bdf3ff"))
	var fv := VBoxContainer.new()
	var ft := Game.make_label("✦ MEMORY FRAGMENT   (E to close)", 12, Color("bdf3ff"), true, 4)
	frag_label = Game.make_label("", 14, Color.WHITE, false, 0)
	frag_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	frag_label.custom_minimum_size = Vector2(300, 0)
	fv.add_child(ft)
	fv.add_child(frag_label)
	frag_panel.add_child(fv)
	frag_panel.modulate.a = 0.0
	frag_panel.visible = false
	side_stack.add_child(frag_panel)
	flash_rect = ColorRect.new()
	flash_rect.size = Vector2(960, 540)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1, 1, 1, 0)
	add_child(flash_rect)
	shown_hp = level.player.hp if level.player else 5


## Rounded, bordered panel style shared by hint / bark / fragment boxes.
func _panel(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 6
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# ------------------------------------------------------------------ api
## Show a tip in the top-left for `dur` seconds.
func hint(text: String, dur := 7.0) -> void:
	hint_label.text = text
	hint_t = dur


## Big chapter title that slides up, holds, then fades out.
func chapter_card(text: String) -> void:
	card_label.text = text
	var tw := create_tween()
	card_label.position.y = 220
	tw.tween_property(card_label, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_property(card_label, "position:y", 200.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.8)
	tw.tween_property(card_label, "modulate:a", 0.0, 0.8)


## Attack-pattern name banner at the start of each boss phase.
func spell(text: String) -> void:
	spell_label.text = "✦ " + text + " ✦"
	spell_t = 3.2
	spell_label.position.x = 420
	var tw := create_tween()
	tw.tween_property(spell_label, "position:x", 340.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func boss_bar_show(b) -> void:
	boss = b
	boss_lag = 1.0
	boss_name.text = b.boss_name
	boss_name.visible = true


func boss_bar_hide() -> void:
	boss = null
	boss_name.visible = false


func boss_hit() -> void:
	boss_shake = 0.25


## Shake the meter + soft sound when Burst is pressed without a full meter.
func meter_nudge() -> void:
	meter_shake = 0.3
	Game.sfx("menu_move", -6.0, 0.6)


## Full-screen colour flash that fades out (damage, burst, boss death).
func flash(c: Color, dur: float) -> void:
	flash_rect.color = c
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, dur)


## Short boss line with portrait, typed out over time.
## `line` is [speaker, expression, text], same format as story.gd dialogue.
func bark(line: Array) -> void:
	bark_who = line[0]
	bark_name.text = Story.NAMES.get(bark_who, "")
	bark_name.label_settings.font_color = Story.COLORS.get(bark_who, Color.WHITE)
	var path := "res://assets/portraits/%s_%s.png" % [bark_who, line[1]]
	bark_portrait.texture = load(path) if ResourceLoader.exists(path) else null
	bark_full = line[2]
	bark_shown = 0.0
	bark_text.text = ""
	bark_t = 3.2 + bark_full.length() * 0.035


## Shows the text of a newly found memory fragment.
func fragment(id: int) -> void:
	frag_label.text = Story.FRAGMENTS[id] if id < Story.FRAGMENTS.size() else ""
	frag_t = 9.0
	Game.voice("papa")


# ------------------------------------------------------------------ per-frame
func _process(delta: float) -> void:
	t += delta
	# Real-time delta: undo Engine.time_scale so HUD timers run at normal speed
	# during slow-mo and hitstop.
	var rd: float = delta / maxf(Engine.time_scale, 0.05)
	hint_t -= rd
	hint_panel.modulate.a = move_toward(hint_panel.modulate.a, 1.0 if hint_t > 0.0 else 0.0, rd * 4.0)
	hint_panel.visible = hint_panel.modulate.a > 0.01
	spell_t -= rd
	spell_label.modulate.a = move_toward(spell_label.modulate.a, 1.0 if spell_t > 0.0 else 0.0, rd * 3.0)
	# bark typing
	bark_t -= rd
	bark_box.modulate.a = move_toward(bark_box.modulate.a, 1.0 if bark_t > 0.0 else 0.0, rd * 5.0)
	if bark_t > 0.0 and int(bark_shown) < bark_full.length():
		var before := int(bark_shown)
		bark_shown += rd * 50.0
		bark_text.text = bark_full.substr(0, int(bark_shown))
		# A babble "voice" blip every 3 letters.
		if floori(bark_shown / 3.0) != floori(before / 3.0):
			Game.voice(bark_who)
	frag_t -= rd
	if frag_t > 0.0 and Input.is_action_just_pressed("interact"):
		frag_t = 0.0
	frag_panel.modulate.a = move_toward(frag_panel.modulate.a, 1.0 if frag_t > 0.0 else 0.0, rd * 3.0)
	frag_panel.visible = frag_panel.modulate.a > 0.01
	boss_shake = max(0.0, boss_shake - rd)
	meter_shake = max(0.0, meter_shake - rd)
	if boss != null and is_instance_valid(boss):
		# Damage bar drains toward the real HP at a fixed rate.
		boss_lag = move_toward(boss_lag, boss.hp / boss.max_hp, rd * 0.35)
		expose_label.visible = boss.exposed
		var pulse := 0.5 + 0.5 * sin(t * 12.0)
		expose_label.modulate.a = 0.65 + 0.35 * pulse
		expose_label.scale = Vector2.ONE * (1.0 + 0.04 * pulse)
		expose_label.pivot_offset = Vector2(480, 20)
	else:
		expose_label.visible = false
	var pl = level.player
	if pl:
		burst_label.visible = pl.overdrive >= 100.0
		burst_label.modulate.a = 0.6 + 0.4 * sin(t * 8.0)
		# One pop animation per heart just lost.
		if pl.hp < shown_hp:
			for i in range(pl.hp, shown_hp):
				heart_pop.append({"i": i, "t": 0.4})
		shown_hp = pl.hp
	for hp_ in heart_pop:
		hp_.t -= rd
	heart_pop = heart_pop.filter(func(x): return x.t > 0.0)
	var cursor_hidden: bool = level.dlg.active or level.frozen or get_tree().paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (get_tree().paused or level.ending) else Input.MOUSE_MODE_HIDDEN
	canvas.visible = true
	canvas.set_meta("cursor_hidden", cursor_hidden)
	canvas.queue_redraw()


## Drawn every frame on `canvas`: hearts, overdrive meter, fragment counter,
## boss bar and the custom crosshair.
func _draw_hud() -> void:
	var pl = level.player
	if pl == null:
		return
	var c := canvas
	# hearts
	for i in pl.MAX_HP:
		var p := Vector2(30 + i * 30, 28)
		var full: bool = i < pl.hp
		var s := 11.0
		# Hearts throb when you're down to the last two.
		if full and pl.hp <= 2:
			s += sin(t * 9.0) * 1.2
		if full:
			DU.poly(c, DU.heart_pts(p, s), Color("ff6d8a"), 2.0)
			c.draw_circle(p + Vector2(-4, -4), 2.4, Color(1, 1, 1, 0.8))
		else:
			DU.poly(c, DU.heart_pts(p, s), Color(0.2, 0.15, 0.3, 0.6), 2.0)
	for hp_ in heart_pop:
		var p2 := Vector2(30 + hp_.i * 30, 28)
		var k: float = hp_.t / 0.4
		DU.poly(c, DU.heart_pts(p2 + Vector2(0, -(1.0 - k) * 14.0), 11.0 * (1.0 + (1.0 - k) * 0.8)), Color(1, 0.6, 0.7, k), 0.0)
	if Game.settings.invincible:
		c.draw_string(Game.font_body, Vector2(186, 34), "∞", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.8))
	# overdrive meter
	var mx := 18.0 + (sin(t * 60.0) * 3.0 * meter_shake / 0.3)
	var mr := Rect2(mx, 48, 160, 12)
	var full_m: bool = pl.overdrive >= 100.0
	c.draw_rect(mr.grow(2), DU.INK)
	c.draw_rect(mr, Color(0.15, 0.1, 0.25))
	var fw: float = mr.size.x * pl.overdrive / 100.0
	var fc := Color("ff8fb8").lerp(Color("6ff5ff"), pl.overdrive / 100.0)
	if full_m:
		fc = Color.WHITE.lerp(Color("ff8fb8"), 0.5 + 0.5 * sin(t * 10.0))
	c.draw_rect(Rect2(mr.position, Vector2(fw, mr.size.y)), fc)
	c.draw_rect(Rect2(mr.position, Vector2(fw, 4)), Color(1, 1, 1, 0.4))
	c.draw_string(Game.font_bold, Vector2(mx, 76), "OVERDRIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.75))
	# fragments counter
	var got: int = Game.data.fragments.size()
	c.draw_string(Game.font_bold, Vector2(880, 30), "✦ %d/8" % got, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("bdf3ff"))
	# boss bar
	if boss != null and is_instance_valid(boss):
		var sh := Vector2(randf_range(-2, 2), randf_range(-2, 2)) * (boss_shake / 0.25)
		var br := Rect2(Vector2(230, 30) + sh, Vector2(500, 14))
		c.draw_rect(br.grow(3), DU.INK)
		c.draw_rect(br, Color(0.2, 0.1, 0.2))
		var frac: float = clamp(boss.hp / boss.max_hp, 0.0, 1.0)
		c.draw_rect(Rect2(br.position, Vector2(br.size.x * boss_lag, br.size.y)), Color(1, 1, 1, 0.8))
		var bar_col := Color("ff4d6d")
		if boss.exposed:
			bar_col = Color("ffcf5c").lerp(Color.WHITE, 0.5 + 0.5 * sin(t * 14.0))
		c.draw_rect(Rect2(br.position, Vector2(br.size.x * frac, br.size.y)), bar_col)
		# one notch per remaining strike
		var n := int(round(boss.max_hp))
		for k in range(1, n):
			var nx: float = br.position.x + br.size.x * k / n
			c.draw_line(Vector2(nx, br.position.y), Vector2(nx, br.end.y), Color(0, 0, 0, 0.35), 1.0)
		if boss.exposed:
			var tk: float = clamp(boss.expose_t / boss.EXPOSE_TIME, 0.0, 1.0)
			c.draw_rect(Rect2(br.position + Vector2(0, br.size.y + 5), Vector2(br.size.x * tk, 4)), Color("fff3c0"))
		c.draw_rect(Rect2(br.position, Vector2(br.size.x * frac, 4)), Color(1, 1, 1, 0.35))
		# Gold ticks mark where the next phases begin.
		for ph in boss.phases:
			var at: float = ph.at
			if at < 1.0:
				var x: float = br.position.x + br.size.x * at
				c.draw_line(Vector2(x, br.position.y - 3), Vector2(x, br.end.y + 3), Color("ffcf5c"), 2.0)
	# crosshair
	# Crosshair colour tells the player what a grapple would hit:
	# cyan = swingable, red = enemy, grey = can't grapple, faint = nothing in range.
	if not canvas.get_meta("cursor_hidden", false):
		var m := get_viewport().get_mouse_position()
		var col := Color.WHITE
		match pl.aim_kind:
			"terrain", "ring":
				col = Color("6ff5ff")
			"enemy":
				col = Color("ff4d6d")
			"bad":
				col = Color(0.6, 0.6, 0.7)
			_:
				col = Color(1, 1, 1, 0.6)
		var r := 9.0 + sin(t * 6.0) * 0.8
		c.draw_arc(m, r, 0, TAU, 28, DU.INK, 4.0, true)
		c.draw_arc(m, r, 0, TAU, 28, col, 2.0, true)
		for k in 4:
			var d := Vector2.from_angle(k * PI / 2.0 + PI / 4.0)
			c.draw_line(m + d * (r + 2), m + d * (r + 7), col, 2.0, true)
		c.draw_circle(m, 1.6, col)
