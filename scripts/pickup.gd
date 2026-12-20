extends Node2D
## Checkpoint lanterns, hearts, memory fragments and the chapter exit.
##
## Like enemies, pickups are updated by level.gd. They check the distance to
## Lumi each frame rather than using physics areas. The is_enemy/alive fields
## exist only so generic loops over level.entities can safely skip them.

const DU = preload("res://scripts/draw_util.gd")

var level
var kind := "heart"
# index: checkpoint number, or memory fragment id (for fragments).
var index := 0
var lit := false
var taken := false
var t := 0.0
var is_enemy := false
var alive := false


func _ready() -> void:
	z_index = 3
	t = randf() * 5.0
	# Fragments already collected on an earlier run show as faded "ghosts".
	if kind == "fragment" and Game.has_fragment(index):
		taken = true


## Pickups don't respawn when the player dies; nothing to reset.
func reset() -> void:
	pass


func update(dt: float) -> void:
	t += dt
	# Skip anything far off-screen (no redraw, no collision check).
	var cc: Vector2 = level.cam.center
	if absf(position.x - cc.x) > 600.0 or absf(position.y - cc.y) > 400.0:
		return
	queue_redraw()
	var pl = level.player
	if pl.state == pl.DEAD:
		return
	var near: bool = pl.position.distance_to(position) < 26.0
	match kind:
		"checkpoint":
			# Lanterns save progress and refill all hearts.
			if near and level.current_cp != index:
				lit = true
				level.activate_checkpoint(self)
				pl.hp = pl.MAX_HP
				Game.sfx("checkpoint")
				level.fx.burst(position + Vector2(0, -18), Color("ffcf5c"), 16, 160.0)
				level.fx.ring(position + Vector2(0, -18), Color("ffe7a8"), 60.0, 0.5)
				level.hud.hint("Checkpoint — hearts restored", 2.0)
		"heart":
			# Hearts are left alone at full health, so they're still there when needed.
			if near and not taken and pl.hp < pl.MAX_HP:
				taken = true
				pl.hp = min(pl.MAX_HP, pl.hp + 2)
				Game.sfx("heal")
				level.fx.burst(position, Color("ff6d8a"), 14, 140.0)
		"fragment":
			if near and not taken:
				taken = true
				Game.add_fragment(index)
				Game.sfx("fragment")
				level.fx.burst(position, Color("bdf3ff"), 20, 170.0)
				level.fx.ring(position, Color("bdf3ff"), 70.0, 0.6)
				level.hud.fragment(index)
		"exit":
			if near and not taken:
				taken = true
				level.complete_chapter()


func _draw() -> void:
	var light: Texture2D = Game.tex("fx/light")
	match kind:
		"checkpoint":
			var flame := Vector2(0, -26)
			draw_line(Vector2(0, 12), Vector2(0, -14), DU.INK, 4.0)
			draw_line(Vector2(0, 12), Vector2(0, -14), Color("8a6a5a"), 2.0)
			DU.poly(self, PackedVector2Array([Vector2(-8, -16), Vector2(8, -16), Vector2(6, -34), Vector2(-6, -34)]), Color(1, 1, 1, 0.35) if not lit else Color(1, 0.92, 0.7, 0.6), 1.4)
			draw_rect(Rect2(-9, -37, 18, 4), Color("5b4a7a"))
			if lit:
				var f := 1.0 + 0.15 * sin(t * 12.0)
				draw_texture_rect(light, Rect2(flame - Vector2(36, 36) * f, Vector2(72, 72) * f), false, Color(1, 0.8, 0.4, 0.75))
				draw_circle(flame, 5.0 * f, Color("ffcf5c"))
				draw_circle(flame + Vector2(0, -1), 2.6 * f, Color.WHITE)
			else:
				draw_circle(flame, 3.0, Color(0.6, 0.6, 0.8, 0.8))
		"heart":
			if taken:
				return
			var y := sin(t * 3.0) * 3.0
			var s := 1.0 + 0.08 * sin(t * 6.0)
			draw_texture_rect(light, Rect2(Vector2(-24, -24 + y), Vector2(48, 48)), false, Color(1, 0.4, 0.55, 0.5))
			DU.poly(self, DU.heart_pts(Vector2(0, y), 9.0 * s), Color("ff6d8a"), 1.6)
			draw_circle(Vector2(-3, -3 + y), 2.0, Color(1, 1, 1, 0.8))
		"fragment":
			var y2 := sin(t * 2.0) * 4.0
			var a := 0.35 if taken else 1.0
			draw_texture_rect(light, Rect2(Vector2(-30, -30 + y2), Vector2(60, 60)), false, Color(0.6, 0.95, 1.0, 0.6 * a))
			var rot := sin(t * 1.5) * 0.3
			draw_set_transform(Vector2(0, y2), rot, Vector2.ONE)
			DU.poly(self, PackedVector2Array([Vector2(0, -13), Vector2(9, 0), Vector2(0, 13), Vector2(-9, 0)]), Color(0.75, 0.95, 1.0, a), 1.5)
			draw_line(Vector2(0, -13), Vector2(0, 13), Color(1, 1, 1, 0.8 * a), 1.2)
			draw_set_transform(Vector2.ZERO)
			for i in 3:
				var aa := t * 2.0 + i * TAU / 3.0
				draw_circle(Vector2(cos(aa) * 16.0, sin(aa) * 6.0 + y2), 1.6, Color(1, 1, 1, 0.8 * a))
		"exit":
			var p := 1.0 + 0.06 * sin(t * 3.0)
			draw_texture_rect(light, Rect2(Vector2(-50, -70) * p, Vector2(100, 120) * p), false, Color(1, 0.9, 0.6, 0.7))
			DU.poly(self, PackedVector2Array([Vector2(-14, 12), Vector2(-14, -22), Vector2(0, -34), Vector2(14, -22), Vector2(14, 12)]), Color(1, 0.95, 0.85, 0.9), 2.0)
			for i in 4:
				var yy := fposmod(t * 30.0 + i * 10.0, 40.0)
				draw_line(Vector2(-10, 10 - yy), Vector2(10, 10 - yy), Color(1, 0.8, 0.5, 0.6), 1.5)
