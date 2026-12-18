extends Node
## Scene flow: title -> chapters -> ending, with fades.
const TitleS = preload("res://scripts/title.gd")
const LevelS = preload("res://scripts/level.gd")
const EndingS = preload("res://scripts/ending.gd")

var current: Node = null
var fade_layer: CanvasLayer
var fade: ColorRect
var busy := false


func _ready() -> void:
	Game.main = self
	fade_layer = CanvasLayer.new()
	fade_layer.layer = 50
	fade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(fade_layer)
	fade = ColorRect.new()
	fade.size = Vector2(960, 540)
	fade.color = Color(0.04, 0.02, 0.08, 1.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade)
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1 and args[0].begins_with("--chapter="):
		var ch := int(args[0].split("=")[1])
		var cp := -1
		if args.size() >= 2 and args[1].begins_with("--cp="):
			cp = int(args[1].split("=")[1])
		start_chapter(ch, cp, false)
	elif args.size() >= 1 and args[0] == "--ending":
		goto_ending()
	else:
		goto_title()


func fade_out(t := 0.5) -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.color = Color(0.04, 0.02, 0.08, fade.color.a)
	tw.tween_property(fade, "color:a", 1.0, t)
	await tw.finished


func fade_in(t := 0.5) -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(fade, "color:a", 0.0, t)
	await tw.finished


func flash_white(t := 1.0) -> void:
	var tw := create_tween()
	fade.color = Color(1, 1, 1, 0)
	tw.tween_property(fade, "color:a", 1.0, t)
	tw.tween_interval(0.4)
	tw.tween_property(fade, "color:a", 0.0, t * 0.6)
	await get_tree().create_timer(t + 0.4, false).timeout


func _swap(node: Node) -> void:
	if busy:
		return
	busy = true
	await fade_out(0.45)
	get_tree().paused = false
	Game.reset_time()
	if current != null and is_instance_valid(current):
		current.queue_free()
		await get_tree().process_frame
	current = node
	add_child(node)
	move_child(node, 0)
	busy = false
	await fade_in(0.5)


func goto_title() -> void:
	_swap(TitleS.new())


func start_chapter(idx: int, cp: int, intro := false) -> void:
	var l = LevelS.new()
	l.setup(idx, cp, intro)
	Game.data.chapter = idx
	Game.save_game()
	_swap(l)


func goto_ending() -> void:
	_swap(EndingS.new())
