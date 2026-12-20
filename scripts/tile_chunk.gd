extends Node2D
## Draws one static block of tiles (redrawn only when needed).
##
## Godot caches what a node drew until queue_redraw() is called. Splitting the
## map into chunks means the tiles are drawn once, not every frame.
## `r` is this chunk's area in tile coordinates.
var level
var r := Rect2i()


func _draw() -> void:
	level.draw_tiles(self, r)
