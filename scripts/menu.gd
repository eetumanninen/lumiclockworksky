extends Control
## Keyboard + mouse menu. Items: {text, type: button|slider|toggle|choice, action, get, set, options}
##
## A reusable vertical menu used by the title and pause screens. Instead of
## one Button node per entry, each item is a dictionary. Getter/setter
## callables (`get` / `set`) let a slider or toggle read and write a setting
## directly, so option screens are just data (see option_items below).
## Left/right changes values; OK activates buttons.

var items: Array = []
var labels: Array = []
var sel := 0
var t := 0.0
var font_size := 24
var spacing := 44.0
var width := 360.0
var enabled := true
var _last_mouse := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Replaces the menu's entries and creates one label per item.
func set_items(arr: Array) -> void:
	for l in labels:
		l.queue_free()
	labels.clear()
	items = arr
	sel = 0
	for i in items.size():
		var l := Game.make_label("", font_size, Color.WHITE, true, 6)
		l.position = Vector2(26, i * spacing)
		add_child(l)
		labels.append(l)
	_refresh()


## Label text for an item, including the current value (e.g. "Music  ‹ ■■■□ ›").
func _value_text(it: Dictionary) -> String:
	match it.get("type", "button"):
		"slider":
			var v: float = it.get.call()
			var bars := int(round(v * 10.0))
			return "%s   ‹ %s%s ›" % [it.text, "■".repeat(bars), "□".repeat(10 - bars)]
		"toggle":
			return "%s   ‹ %s ›" % [it.text, "ON" if it.get.call() else "OFF"]
		"choice":
			return "%s   ‹ %s ›" % [it.text, str(it.get.call())]
	return it.text


## Re-colours the selected entry and redraws the highlight bar.
func _refresh() -> void:
	for i in labels.size():
		var l: Label = labels[i]
		l.text = _value_text(items[i])
		var on := i == sel
		l.label_settings.font_color = Color("fff0f6") if on else Color(0.85, 0.82, 0.95)
		l.label_settings.outline_color = Color("c2306a") if on else Color(0.12, 0.08, 0.22)
	queue_redraw()


## Left/right on a slider/toggle/choice: change the value, apply and save it right away.
func _adjust(dir: int) -> void:
	var it: Dictionary = items[sel]
	match it.get("type", "button"):
		"slider":
			it.set.call(clamp(snappedf(it.get.call() + 0.1 * dir, 0.1), 0.0, 1.0))
		"toggle":
			it.set.call(not it.get.call())
		"choice":
			var opts: Array = it.options
			var i := opts.find(it.get.call())
			it.set.call(opts[(i + dir + opts.size()) % opts.size()])
		_:
			return
	Game.sfx("menu_move", -4.0)
	Game.apply_settings()
	Game.save_game()
	_refresh()


## OK pressed: run a button's action, or step a value forward.
func _activate() -> void:
	var it: Dictionary = items[sel]
	match it.get("type", "button"):
		"button":
			Game.sfx("menu_ok", -2.0)
			it.action.call()
		_:
			_adjust(1)


func _process(delta: float) -> void:
	t += delta
	if not visible or not enabled or items.is_empty():
		return
	if Input.is_action_just_pressed("ui_down2"):
		sel = (sel + 1) % items.size()
		Game.sfx("menu_move", -6.0)
		_refresh()
	elif Input.is_action_just_pressed("ui_up2"):
		sel = (sel - 1 + items.size()) % items.size()
		Game.sfx("menu_move", -6.0)
		_refresh()
	elif Input.is_action_just_pressed("ui_left2"):
		_adjust(-1)
	elif Input.is_action_just_pressed("ui_right2"):
		_adjust(1)
	elif Input.is_action_just_pressed("ui_ok2"):
		_activate()
		return
	# Mouse: hover selects (only when the mouse actually moved, so keyboard
	# selection isn't overridden by a still cursor); click activates.
	# mouse
	var m := get_local_mouse_position()
	if m != _last_mouse:
		_last_mouse = m
		for i in labels.size():
			var r := Rect2(Vector2(0, i * spacing - 4), Vector2(width + 120, spacing - 4))
			if r.has_point(m) and sel != i:
				sel = i
				Game.sfx("menu_move", -8.0)
				_refresh()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not _was_down:
		var r2 := Rect2(Vector2(0, sel * spacing - 4), Vector2(width + 120, spacing - 4))
		if r2.has_point(m):
			_activate()
	_was_down = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	queue_redraw()


# Starts true so a click that opened this menu doesn't also activate an item.
var _was_down := true


## Highlight bar + bouncing diamond cursor behind the selected item.
func _draw() -> void:
	if items.is_empty() or not enabled:
		return
	var y := sel * spacing
	var w: float = width
	if sel < labels.size():
		w = (labels[sel] as Label).size.x + 40.0
	var r := Rect2(Vector2(6, y - 2), Vector2(w, font_size + 16))
	draw_rect(r, Color(1, 0.56, 0.72, 0.28))
	draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color("ff8fb8"))
	var sx := 12.0 + sin(t * 6.0) * 2.0
	var c := Vector2(sx, y + font_size * 0.5 + 6)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(5, 0), c + Vector2(0, 6), c + Vector2(-5, 0)]), Color("fff0f6"))


## The Options screen as data. Shared by title and pause menus; `back_cb`
## is what "Back" does in each context.
static func option_items(back_cb: Callable) -> Array:
	var s: Dictionary = Game.settings
	return [
		{"text": "Music", "type": "slider", "get": func(): return float(s.music), "set": func(v): s.music = v},
		{"text": "Sound FX", "type": "slider", "get": func(): return float(s.sfx), "set": func(v): s.sfx = v},
		{"text": "Voices", "type": "slider", "get": func(): return float(s.voice), "set": func(v): s.voice = v},
		{"text": "Screen shake", "type": "slider", "get": func(): return float(s.shake), "set": func(v): s.shake = v},
		{"text": "Game speed", "type": "choice", "options": ["100%", "85%", "70%"],
				"get": func(): return {1.0: "100%", 0.85: "85%", 0.7: "70%"}.get(snappedf(float(s.game_speed), 0.05), "100%"),
				"set": func(v): s.game_speed = {"100%": 1.0, "85%": 0.85, "70%": 0.7}[v]},
		{"text": "Assist: invincible", "type": "toggle", "get": func(): return bool(s.invincible), "set": func(v): s.invincible = v},
		{"text": "Fullscreen", "type": "toggle", "get": func(): return bool(s.fullscreen), "set": func(v): s.fullscreen = v},
		{"text": "Back", "type": "button", "action": back_cb},
	]


# Rows for the controls panel: [action, keys].
const CONTROLS := [
	["Move", "A / D"],
	["Jump  (hold for higher)", "Space"],
	["Drop through a platform", "S + Space"],
	["Wall-jump", "Space while sliding on a wall"],
	["Aim", "Mouse"],
	["Grapple & swing", "Hold Left Click, release to fly"],
	["Reel chain in / out", "W / S while hooked"],
	["Grapple-jump", "Space while hooked"],
	["Zip to the anchor", "Shift / Right Click while hooked"],
	["Dash  (invincible)", "Shift / Right Click"],
	["Zip-strike", "Grapple an enemy"],
	["Overdrive Burst", "Q when the meter is full"],
	["Close memory log", "E"],
	["Pause", "Esc"],
]


## A panel listing every control, used by the title and pause menus.
static func controls_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.06, 0.18, 0.92)
	sb.border_color = Color("ff8fb8")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var title := Game.make_label("Controls", 22, Color.WHITE, true, 8, Color("c2306a"))
	title.label_settings.font = Game.font_title
	v.add_child(title)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 1)
	for row in CONTROLS:
		g.add_child(Game.make_label(row[0], 14, Color("fff0f6"), true, 0))
		g.add_child(Game.make_label(row[1], 14, Color("6ff5ff"), false, 0))
	v.add_child(g)
	var tip := Game.make_label("Tip: brushing past bullets charges Overdrive.\nBosses: survive the pattern, strike when the core glows gold.", 13, Color(1, 1, 1, 0.75), false, 0)
	v.add_child(tip)
	p.add_child(v)
	return p
