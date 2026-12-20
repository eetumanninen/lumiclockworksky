extends CanvasLayer
## Visual-novel style dialogue with portraits, typewriter text and Celeste-style voice babble.
##
## Usage: `await dlg.run(Story.D.some_scene)`. A scene is an array of lines,
## each [speaker, expression, text]. The expression picks the portrait file
## (assets/portraits/<speaker>_<expression>.png). Speaker "narr" shows
## centred narration on a dark screen instead of the text box. Lines whose
## first entry starts with "!" are commands (e.g. ["!music", "sad"]).
## process_mode ALWAYS lets dialogue run while the game is paused/frozen.

signal finished

const Story = preload("res://scripts/story.gd")

var active := false
var bars_top: ColorRect
var bars_bot: ColorRect
var dim: ColorRect
var box: PanelContainer
var name_plate: PanelContainer
var name_label: Label
var text_label: Label
var arrow: Label
var narr_label: Label
# Two portrait slots: 0 = left, 1 = right (story.gd SIDE decides who goes where).
var portraits := []   # [left, right] TextureRect
var port_who := ["", ""]
var hint_label: Label

# Current scene, the line index, and typewriter progress (`shown` is fractional
# so the reveal speed is independent of the frame rate).
var lines: Array = []
var idx := 0
var full := ""
var shown := 0.0
var typing := false
var pause_t := 0.0
var who := ""
var narr := false
var t := 0.0
var speaking_side := 0
var skip_all := false
var _box_sb: StyleBoxFlat


## Builds the dialogue UI once: dimmer, cinematic letterbox bars, two portraits,
## text box with name plate, the "next" arrow and the narration label.
func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	dim = ColorRect.new()
	dim.size = Vector2(960, 540)
	dim.color = Color(0.04, 0.02, 0.08, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	bars_top = ColorRect.new()
	bars_top.color = Color(0.03, 0.02, 0.06)
	bars_top.size = Vector2(960, 0)
	add_child(bars_top)
	bars_bot = ColorRect.new()
	bars_bot.color = Color(0.03, 0.02, 0.06)
	bars_bot.size = Vector2(960, 0)
	bars_bot.position = Vector2(0, 540)
	add_child(bars_bot)
	for i in 2:
		var portrait_rect := TextureRect.new()
		portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		portrait_rect.size = Vector2(290, 345)
		portrait_rect.flip_h = i == 1 and false
		portrait_rect.modulate.a = 0.0
		portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(portrait_rect)
		portraits.append(portrait_rect)
	portraits[0].position = Vector2(20, 120)
	portraits[1].position = Vector2(650, 120)
	box = PanelContainer.new()
	_box_sb = StyleBoxFlat.new()
	_box_sb.bg_color = Color(0.09, 0.06, 0.18, 0.92)
	_box_sb.border_color = Color("ff8fb8")
	_box_sb.set_border_width_all(3)
	_box_sb.set_corner_radius_all(16)
	_box_sb.content_margin_left = 26
	_box_sb.content_margin_right = 26
	_box_sb.content_margin_top = 18
	_box_sb.content_margin_bottom = 14
	_box_sb.shadow_color = Color(0, 0, 0, 0.4)
	_box_sb.shadow_size = 8
	box.add_theme_stylebox_override("panel", _box_sb)
	box.position = Vector2(60, 392)
	box.custom_minimum_size = Vector2(840, 124)
	box.size = Vector2(840, 124)
	box.modulate.a = 0.0
	text_label = Game.make_label("", 21, Color.WHITE, false, 0)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	text_label.custom_minimum_size = Vector2(788, 88)
	box.add_child(text_label)
	add_child(box)
	name_plate = PanelContainer.new()
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color("ff8fb8")
	nsb.set_corner_radius_all(10)
	nsb.content_margin_left = 16
	nsb.content_margin_right = 16
	nsb.content_margin_top = 3
	nsb.content_margin_bottom = 3
	name_plate.add_theme_stylebox_override("panel", nsb)
	name_label = Game.make_label("", 19, Color.WHITE, true, 5, Color("2a2140"))
	name_plate.add_child(name_label)
	name_plate.position = Vector2(84, 374)
	name_plate.modulate.a = 0.0
	add_child(name_plate)
	arrow = Game.make_label("▼", 16, Color("ff8fb8"), true, 0)
	arrow.position = Vector2(866, 488)
	arrow.visible = false
	add_child(arrow)
	narr_label = Game.make_label("", 24, Color.WHITE, false, 0)
	narr_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	narr_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	narr_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	narr_label.size = Vector2(760, 200)
	narr_label.position = Vector2(100, 170)
	narr_label.modulate.a = 0.0
	add_child(narr_label)
	hint_label = Game.make_label("SPACE / CLICK: next    TAB: skip", 12, Color(1, 1, 1, 0.5), false, 0)
	hint_label.position = Vector2(760, 522)
	hint_label.visible = false
	add_child(hint_label)


## Plays a whole scene and returns when it's finished (awaits the `finished` signal).
func run(seq: Array) -> void:
	# Debug flag to skip all dialogue for automated testing.
	if Game.debug.has("nodialog"):
		await get_tree().process_frame
		return
	lines = seq
	idx = -1
	active = true
	skip_all = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	hint_label.visible = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(bars_top, "size:y", 44.0, 0.35).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(bars_bot, "size:y", 44.0, 0.35).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(bars_bot, "position:y", 496.0, 0.35).set_trans(Tween.TRANS_CUBIC)
	_next()
	await finished


func _close() -> void:
	active = false
	typing = false
	hint_label.visible = false
	arrow.visible = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(bars_top, "size:y", 0.0, 0.3)
	tw.tween_property(bars_bot, "size:y", 0.0, 0.3)
	tw.tween_property(bars_bot, "position:y", 540.0, 0.3)
	tw.tween_property(box, "modulate:a", 0.0, 0.2)
	tw.tween_property(name_plate, "modulate:a", 0.0, 0.2)
	tw.tween_property(narr_label, "modulate:a", 0.0, 0.3)
	tw.tween_property(dim, "color:a", 0.0, 0.4)
	for p in portraits:
		tw.tween_property(p, "modulate:a", 0.0, 0.25)
	port_who = ["", ""]
	finished.emit()


## Advances to the next line: runs any "!" commands first, then sets up the
## text, name plate colour, portrait slide-in and dims the listener's portrait.
func _next() -> void:
	idx += 1
	while idx < lines.size() and String(lines[idx][0]).begins_with("!"):
		var cmd: Array = lines[idx]
		match String(cmd[0]):
			"!music":
				Game.play_music(cmd[1], 1.5)
			"!sfx":
				Game.sfx(cmd[1])
		idx += 1
	if idx >= lines.size():
		_close()
		return
	var l: Array = lines[idx]
	who = l[0]
	full = l[2]
	shown = 0.0
	typing = true
	pause_t = 0.0
	narr = who == "narr"
	arrow.visible = false
	var tw := create_tween().set_parallel(true)
	if narr:
		tw.tween_property(dim, "color:a", 0.88, 0.5)
		tw.tween_property(box, "modulate:a", 0.0, 0.2)
		tw.tween_property(name_plate, "modulate:a", 0.0, 0.2)
		for p in portraits:
			tw.tween_property(p, "modulate:a", 0.0, 0.3)
		port_who = ["", ""]
		narr_label.text = full
		narr_label.visible_characters = 0
		tw.tween_property(narr_label, "modulate:a", 1.0, 0.4)
		return
	tw.tween_property(dim, "color:a", 0.25, 0.4)
	tw.tween_property(narr_label, "modulate:a", 0.0, 0.2)
	tw.tween_property(box, "modulate:a", 1.0, 0.2)
	tw.tween_property(name_plate, "modulate:a", 1.0, 0.2)
	var col: Color = Story.COLORS.get(who, Color.WHITE)
	_box_sb.border_color = col
	(name_plate.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = col.darkened(0.15)
	name_label.text = Story.NAMES.get(who, who)
	text_label.text = full
	text_label.visible_characters = 0
	# Slide the portrait in only when a new character takes this side.
	var side: int = Story.SIDE.get(who, 1)
	speaking_side = side
	name_plate.position.x = 84.0 if side == 0 else 876.0 - max(name_plate.size.x, 120.0)
	var path := "res://assets/portraits/%s_%s.png" % [who, l[1]]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	var pr: TextureRect = portraits[side]
	var entering: bool = port_who[side] != who
	pr.texture = tex
	pr.flip_h = side == 1 and who in ["vesper", "noor", "papa", "core"]
	port_who[side] = who
	var base_x := 20.0 if side == 0 else 650.0
	if entering:
		pr.position.x = base_x + (-60.0 if side == 0 else 60.0)
		pr.modulate.a = 0.0
		tw.tween_property(pr, "position:x", base_x, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(pr, "modulate", Color(1, 1, 1, 1), 0.2)
	var other: TextureRect = portraits[1 - side]
	if port_who[1 - side] != "":
		tw.tween_property(other, "modulate", Color(0.55, 0.52, 0.65, 1), 0.2)
	# pop
	pr.pivot_offset = pr.size * Vector2(0.5, 1.0)
	pr.scale = Vector2(1.0, 1.0)
	var tw2 := create_tween()
	tw2.tween_property(pr, "scale", Vector2(1.03, 0.97), 0.06)
	tw2.tween_property(pr, "scale", Vector2(1.0, 1.0), 0.12)


## Typewriter effect with natural pauses after sentence ends and commas.
## Advance: first press completes the line, second press goes to the next one.
func _process(delta: float) -> void:
	if not active:
		return
	t += delta
	# Real-time delta so typing speed isn't affected by slow-mo.
	var rd: float = delta / maxf(Engine.time_scale, 0.05)
	# Tab skips the rest of the scene, but still applies any music change so
	# the game ends up in the right state.
	if Input.is_action_just_pressed("skip"):
		skip_all = true
	if skip_all:
		# run remaining commands (music) then close
		for i in range(idx + 1, lines.size()):
			if String(lines[i][0]) == "!music":
				Game.play_music(lines[i][1], 1.0)
		idx = lines.size()
		_close()
		return
	var lbl: Label = narr_label if narr else text_label
	if typing:
		if pause_t > 0.0:
			pause_t -= rd
		else:
			var before := int(shown)
			shown += rd * (34.0 if narr else 48.0)
			var n := int(shown)
			if n >= full.length():
				n = full.length()
				typing = false
			lbl.visible_characters = n
			for i in range(before, n):
				var ch := full[i]
				if ch in [".", "!", "?"] and i + 1 < full.length() and full[i + 1] == " ":
					pause_t = 0.22
					shown = float(i + 1)
					lbl.visible_characters = i + 1
					break
				elif ch == ",":
					pause_t = 0.09
					shown = float(i + 1)
					lbl.visible_characters = i + 1
					break
				elif ch != " " and (i % 3 == 0):
					Game.voice("narrator" if narr else who)
		# idle bob on the speaker
		if not narr:
			var pr: TextureRect = portraits[speaking_side]
			pr.position.y = 120.0 + sin(t * 14.0) * 1.5
	else:
		arrow.visible = true
		arrow.position.y = 488.0 + sin(t * 6.0) * 3.0
		if narr:
			arrow.position = Vector2(470, 400 + sin(t * 6.0) * 3.0)
		else:
			arrow.position.x = 866
			portraits[speaking_side].position.y = lerpf(portraits[speaking_side].position.y, 120.0, 0.2)
	if Input.is_action_just_pressed("advance"):
		if typing:
			typing = false
			pause_t = 0.0
			lbl.visible_characters = -1
			shown = full.length()
		else:
			Game.sfx("menu_move", -10.0, 1.3)
			_next()
