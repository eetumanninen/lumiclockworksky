extends Node2D
## Title screen.
##
## Background, petals and floating portraits are animated in _process/_draw.
## The menu content changes depending on the save: "Continue" only with a
## save, "Chapter Select" only once a chapter has been finished.

const MenuS = preload("res://scripts/menu.gd")
const DU = preload("res://scripts/draw_util.gd")

var t := 0.0
var far: Texture2D
var mid: Texture2D
var portrait: TextureRect
var menu
var petals := []
var logo: Label
var sub: Label
var footer: Label
var ui: CanvasLayer


func _ready() -> void:
	far = Game.tex("bg/town_far")
	mid = Game.tex("bg/town_mid")
	for i in 40:
		petals.append({"p": Vector2(randf() * 960, randf() * 540), "s": randf_range(0.6, 1.4), "ph": randf() * TAU})
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	portrait = TextureRect.new()
	portrait.texture = Game.tex("portraits/lumi_happy")
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	portrait.size = Vector2(400, 476)
	portrait.position = Vector2(560, 70)
	ui.add_child(portrait)
	var pip := TextureRect.new()
	pip.texture = Game.tex("portraits/pip_happy")
	pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	pip.size = Vector2(130, 155)
	pip.position = Vector2(820, 60)
	pip.name = "Pip"
	ui.add_child(pip)
	logo = Game.make_label("Lumi", 104, Color.WHITE, true, 18, Color("e8384f"))
	logo.label_settings.font = Game.font_title
	logo.label_settings.shadow_color = Color(0.3, 0.1, 0.3, 0.5)
	logo.label_settings.shadow_offset = Vector2(4, 6)
	logo.label_settings.shadow_size = 2
	logo.position = Vector2(62, 22)
	ui.add_child(logo)
	sub = Game.make_label("& the Clockwork Sky", 34, Color("fff0f6"), true, 10, Color("6a3a8a"))
	sub.label_settings.font = Game.font_title
	sub.position = Vector2(80, 150)
	ui.add_child(sub)
	footer = Game.make_label("A/D move  •  SPACE jump  •  MOUSE aim  •  CLICK grapple  •  SHIFT/RMB dash  •  Q burst  •  ESC pause", 13, Color(1, 1, 1, 0.85), false, 4)
	footer.position = Vector2(40, 512)
	ui.add_child(footer)
	menu = MenuS.new()
	menu.position = Vector2(64, 236)
	ui.add_child(menu)
	_main_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.reset_time()
	Game.play_music("title")


var controls_box: Control = null


func _controls() -> void:
	controls_box = MenuS.controls_panel()
	controls_box.position = Vector2(410, 28)
	ui.add_child(controls_box)
	portrait.visible = false
	menu.font_size = 26
	menu.spacing = 46.0
	menu.set_items([{"text": "Back", "action": _main_menu}])


func _main_menu() -> void:
	if controls_box != null:
		controls_box.queue_free()
		controls_box = null
	portrait.visible = true
	var items := []
	# Show the chapter name without its subtitle, e.g. "Continue — Chapter 1".
	if Game.has_save() and int(Game.data.chapter) < Game.CHAPTERS.size():
		items.append({"text": "Continue — " + Game.CHAPTER_TITLES[int(Game.data.chapter)].split(" — ")[0], "action": _continue})
	items.append({"text": "New Game", "action": _new_game})
	if int(Game.data.get("max_chapter", 0)) > 0 or bool(Game.data.get("cleared", false)):
		items.append({"text": "Chapter Select", "action": _chapters})
	items.append({"text": "Controls", "action": _controls})
	items.append({"text": "Options", "action": _options})
	items.append({"text": "Quit", "action": func(): get_tree().quit()})
	menu.font_size = 26
	menu.spacing = 46.0
	menu.set_items(items)


func _continue() -> void:
	menu.enabled = false
	Game.main.start_chapter(int(Game.data.chapter), int(Game.data.checkpoint), false)


## Wipes progress (keeps the "cleared" flag) and starts the prologue with its intro.
func _new_game() -> void:
	menu.enabled = false
	Game.new_game()
	Game.main.start_chapter(0, -1, true)


## Lists every chapter reached so far (all of them after beating the game).
func _chapters() -> void:
	var items := []
	var mx: int = int(Game.data.get("max_chapter", 0))
	if bool(Game.data.get("cleared", false)):
		mx = Game.CHAPTERS.size() - 1
	mx = min(mx, Game.CHAPTERS.size() - 1)
	for i in mx + 1:
		items.append({"text": Game.CHAPTER_TITLES[i], "action": _start_ch.bind(i)})
	items.append({"text": "Back", "action": _main_menu})
	menu.font_size = 22
	menu.spacing = 40.0
	menu.set_items(items)


func _start_ch(idx: int) -> void:
	menu.enabled = false
	Game.data.chapter = idx
	Game.data.checkpoint = -1
	Game.data.boss_phase = {}
	Game.main.start_chapter(idx, -1, false)


func _options() -> void:
	menu.font_size = 20
	menu.spacing = 34.0
	menu.set_items(MenuS.option_items(_main_menu))


func _process(delta: float) -> void:
	t += delta
	portrait.position.y = 70.0 + sin(t * 1.4) * 5.0
	var pip: TextureRect = ui.get_node("Pip")
	pip.position = Vector2(820 + sin(t * 0.9) * 10.0, 60 + sin(t * 2.2) * 8.0)
	logo.rotation = sin(t * 1.2) * 0.015
	queue_redraw()


## Two scrolling background layers at different speeds give a parallax effect.
func _draw() -> void:
	var sz := Vector2(1072, 604)
	var ox := -fposmod(t * 8.0, sz.x)
	for i in 2:
		draw_texture_rect(far, Rect2(Vector2(ox + i * sz.x, -32), sz), false)
	var ox2 := -fposmod(t * 22.0, sz.x)
	for i in 2:
		draw_texture_rect(mid, Rect2(Vector2(ox2 + i * sz.x, -20), sz), false)
	draw_rect(Rect2(0, 0, 960, 540), Color(0.15, 0.08, 0.25, 0.25))
	for p in petals:
		var pos: Vector2 = p.p
		var x := fposmod(pos.x + t * 26.0 * p.s + sin(t + p.ph) * 20.0, 1000.0) - 20.0
		var y := fposmod(pos.y + t * 34.0 * p.s, 580.0) - 20.0
		draw_set_transform(Vector2(x, y), t * 2.0 + p.ph, Vector2(1.0, 0.5 + 0.5 * sin(t * 3.0 + p.ph)))
		draw_circle(Vector2.ZERO, 4.0 * p.s, Color(1, 0.78, 0.88, 0.85))
		draw_set_transform(Vector2.ZERO)
	# menu backdrop
	draw_rect(Rect2(40, 222, 420, 260), Color(0.1, 0.06, 0.2, 0.45))
