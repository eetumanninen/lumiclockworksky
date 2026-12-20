extends Node2D
## Grapple rings floating in the air.
##
## All rings are drawn by this single node (positions come from level.rings).
## The ring Lumi is aiming at is highlighted white.
const DU = preload("res://scripts/draw_util.gd")
var level
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var light: Texture2D = Game.tex("fx/light")
	var target = level.player.aim_ring if level.player else null
	for p in level.rings:
		var hot: bool = target != null and target == p
		var c := Color("ffcf5c") if not hot else Color("ffffff")
		# Offset the pulse by x position so rings don't all throb in sync.
		var pulse := 1.0 + 0.08 * sin(t * 4.0 + p.x * 0.01)
		draw_texture_rect(light, Rect2(p - Vector2(28, 28) * pulse, Vector2(56, 56) * pulse), false, Color(1, 0.85, 0.5, 0.55 if not hot else 0.9))
		draw_arc(p, 11.0 * pulse, 0, TAU, 32, DU.INK, 6.0, true)
		draw_arc(p, 11.0 * pulse, 0, TAU, 32, c, 3.5, true)
		for i in 4:
			var a := t * 1.5 + i * PI / 2.0
			draw_circle(p + Vector2(cos(a), sin(a)) * 11.0 * pulse, 2.2, Color("ff8fb8"))
		draw_circle(p, 3.0, Color(1, 1, 1, 0.9))
