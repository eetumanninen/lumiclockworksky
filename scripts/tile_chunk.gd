extends Node2D
## Draws one static block of tiles (redrawn only when needed).
var level
var r := Rect2i()


func _draw() -> void:
	level.draw_tiles(self, r)
