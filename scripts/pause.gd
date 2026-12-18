extends CanvasLayer
## Pause menu.
const MenuS = preload("res://scripts/menu.gd")
var level
var dim: ColorRect
var menu
var title: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	dim = ColorRect.new()
	dim.size = Vector2(960, 540)
	dim.color = Color(0.06, 0.03, 0.12, 0.72)
	add_child(dim)
	title = Game.make_label("Paused", 46, Color.WHITE, true, 10, Color("c2306a"))
	title.label_settings.font = Game.font_title
	title.position = Vector2(80, 70)
	add_child(title)
	menu = MenuS.new()
	menu.position = Vector2(80, 180)
	add_child(menu)
	visible = false


var opened_frame := -1


func open() -> void:
	opened_frame = Engine.get_process_frames()
	visible = true
	level.hud.side_stack.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_main()


var controls_box: Control = null


func _controls() -> void:
	controls_box = MenuS.controls_panel()
	controls_box.position = Vector2(390, 28)
	add_child(controls_box)
	menu.set_items([{"text": "Back", "action": _main}])


func _main() -> void:
	if controls_box != null:
		controls_box.queue_free()
		controls_box = null
	menu.font_size = 26
	menu.spacing = 46.0
	menu.set_items([
		{"text": "Resume", "action": close},
		{"text": "Controls", "action": _controls},
		{"text": "Options", "action": _options},
		{"text": "Retry from checkpoint", "action": _retry},
		{"text": "Quit to title", "action": _quit},
	])


func _options() -> void:
	menu.font_size = 20
	menu.spacing = 34.0
	menu.set_items(MenuS.option_items(_main))


func close() -> void:
	visible = false
	level.hud.side_stack.visible = true
	get_tree().paused = false
	level.player.freeze_input()


func _retry() -> void:
	close()
	level.ending = true
	Game.main.start_chapter(level.chapter_idx, level.current_cp, false)


func _quit() -> void:
	close()
	level.ending = true
	Game.main.goto_title()


func _process(_d: float) -> void:
	if visible and Engine.get_process_frames() != opened_frame and Input.is_action_just_pressed("pause") and menu.items.size() == 5:
		close()
