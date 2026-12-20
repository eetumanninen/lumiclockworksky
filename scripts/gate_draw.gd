extends Node2D
## Boss arena gates: shimmering energy barrier while closed.
##
## The gate tiles themselves are in level.grid; this node only draws them, and
## only animates while the gates are closed.
var level
var t := 0.0


func _process(delta: float) -> void:
	if level.gates_closed:
		t += delta
		queue_redraw()


func _draw() -> void:
	if not level.gates_closed:
		return
	var T: float = level.T
	for ty in level.h:
		for tx in level.w:
			if level.grid[ty * level.w + tx] == level.GATE:
				var r := Rect2(tx * T, ty * T, T, T)
				draw_rect(r, Color(1.0, 0.45, 0.65, 0.55 + 0.2 * sin(t * 6.0 + ty)))
				draw_rect(r.grow(-4), Color(1, 0.9, 0.95, 0.5))
				for k in 3:
					# Scan lines scroll down the barrier.
					var yy := r.position.y + fposmod(t * 40.0 + k * 8.0, T)
					draw_line(Vector2(r.position.x, yy), Vector2(r.end.x, yy), Color(1, 1, 1, 0.7), 1.5)
