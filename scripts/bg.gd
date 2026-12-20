extends CanvasLayer
## Parallax background layers plus ambient particles per theme.
##
## Sits on canvas layer -10, so it's behind the world and doesn't move with
## the camera. Parallax is faked by offsetting each layer by a fraction of the
## camera position (far layer 5%, mid layer 18%). Ambient "motes" look
## different per theme: petals, steam puffs, sparkles, embers or dust.
var level
var far: Texture2D
var mid: Texture2D
var motes := []
var t := 0.0
var node: Node2D


func _ready() -> void:
	layer = -10
	far = Game.tex("bg/%s_far" % level.theme)
	mid = Game.tex("bg/%s_mid" % level.theme)
	node = Node2D.new()
	add_child(node)
	node.draw.connect(_draw_bg)
	for i in 46:
		motes.append({"p": Vector2(randf() * 960, randf() * 540), "s": randf_range(0.5, 1.4), "ph": randf() * TAU, "d": randf_range(0.2, 0.7)})


func _process(delta: float) -> void:
	t += delta
	node.queue_redraw()


## Draws a background image twice side by side so it tiles endlessly as it scrolls.
## Vertical movement is a small, clamped shift.
func _layer(tex: Texture2D, factor: float, cam: Vector2, yfac: float) -> void:
	var sz := Vector2(1072, 604)
	var ox := -fposmod(cam.x * factor, sz.x)
	var wr: Rect2 = level.world_rect()
	var vy: float = clamp((cam.y - wr.get_center().y) * yfac, -32.0, 32.0)
	var oy := -32.0 - vy
	for i in 2:
		node.draw_texture_rect(tex, Rect2(Vector2(ox + i * sz.x, oy), sz), false)


func _draw_bg() -> void:
	var cam: Vector2 = level.cam.center if level.cam else Vector2.ZERO
	_layer(far, 0.05, cam, 0.03)
	_layer(mid, 0.18, cam, 0.08)
	var th: String = level.theme
	var light: Texture2D = Game.tex("fx/light")
	for m in motes:
		var p: Vector2 = m.p
		var s: float = m.s
		var par: float = m.d
		# fposmod wraps particles around the screen edges, so they loop forever.
		var x := fposmod(p.x - cam.x * par * 0.3 + sin(t * 0.5 + m.ph) * 20.0, 1000.0) - 20.0
		var y := p.y
		match th:
			"garden":
				y = fposmod(p.y + t * 30.0 * s - cam.y * par * 0.3, 580.0) - 20.0
				var rot: float = t * 2.0 * s + m.ph
				node.draw_set_transform(Vector2(x, y), rot, Vector2(1.0, 0.55 + 0.45 * sin(t * 3.0 + m.ph)))
				node.draw_circle(Vector2.ZERO, 3.5 * s, Color(1, 0.75, 0.85, 0.8))
				node.draw_set_transform(Vector2.ZERO)
			"steam":
				y = fposmod(p.y - t * 22.0 * s - cam.y * par * 0.3, 600.0) - 30.0
				node.draw_texture_rect(light, Rect2(x - 30 * s, y - 30 * s, 60 * s, 60 * s), false, Color(1, 1, 1, 0.18))
			"archive":
				y = fposmod(p.y - cam.y * par * 0.3, 560.0) - 10.0
				var tw := 0.5 + 0.5 * sin(t * 2.0 * s + m.ph)
				node.draw_texture_rect(Game.tex("fx/sparkle"), Rect2(x - 5 * s, y - 5 * s, 10 * s, 10 * s), false, Color(1, 0.95, 0.7, tw))
			"heart":
				y = fposmod(p.y - t * 18.0 * s - cam.y * par * 0.3, 580.0) - 20.0
				node.draw_circle(Vector2(x, y), 2.0 * s, Color(1, 0.85, 0.5, 0.7))
			_:
				y = fposmod(p.y + sin(t + m.ph) * 10.0 - cam.y * par * 0.3, 560.0) - 10.0
				node.draw_circle(Vector2(x, y), 1.6 * s, Color(1, 0.95, 0.8, 0.6))
