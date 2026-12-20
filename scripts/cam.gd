extends Camera2D
## Smooth follow camera with look-ahead, arena lock and trauma-based shake.
##
## Instead of Godot's built-in smoothing, the camera computes everything in
## update(dt), called by level.gd:
##   - Look-ahead: shifts toward where Lumi is moving so you see what's coming.
##   - Arena lock: during a boss fight it centres on the arena and zooms to fit.
##   - Clamp: never shows outside the level bounds.
##   - Shake: "trauma" (0-1) decays over time; shake strength is trauma squared,
##     so small hits barely shake and big hits shake a lot.
## `center` is the smooth position; shake is added on top of it.
var level
var lock := Rect2()
var trauma := 0.0
var look := Vector2.ZERO
var center := Vector2.ZERO
# Half the viewport size in pixels (960x540 / 2).
const HALF := Vector2(480, 270)


func _ready() -> void:
	position_smoothing_enabled = false
	ignore_rotation = true


## Where the camera wants to be this frame.
func _goal() -> Vector2:
	if lock.size != Vector2.ZERO:
		return lock.get_center()
	var p = level.player
	var want := Vector2(clamp(p.vel.x * 0.22, -140.0, 140.0), clamp(p.vel.y * 0.12, -60.0, 90.0))
	look = look.lerp(want, 0.04)
	return p.position + look + Vector2(0, -30)


var zoom_goal := 1.3


## Keeps the view inside the level, accounting for zoom.
func _clamp(g: Vector2) -> Vector2:
	if lock.size != Vector2.ZERO:
		return g
	var r: Rect2 = level.world_rect()
	var half := HALF / zoom.x
	var out := g
	out.x = clamp(g.x, r.position.x + half.x, maxf(r.position.x + half.x, r.end.x - half.x))
	out.y = clamp(g.y, r.position.y + half.y, maxf(r.position.y + half.y, r.end.y - half.y))
	return out


## Zoom 1.2 normally; in a boss arena, zoom so the whole arena fits on screen.
func _zoom_goal() -> float:
	if lock.size != Vector2.ZERO:
		return minf(960.0 / (lock.size.x + 48.0), 540.0 / (lock.size.y + 40.0))
	return 1.2


## Jump to the goal instantly (level start, respawn) instead of gliding.
func snap() -> void:
	zoom = Vector2.ONE * _zoom_goal()
	look = Vector2.ZERO
	center = _clamp(_goal())
	position = center


func update(dt: float) -> void:
	var zg := _zoom_goal()
	# 1 - exp(-dt * k) gives frame-rate independent smoothing.
	# The camera follows tightly while exploring and more gently in a boss arena.
	var z := lerpf(zoom.x, zg, 1.0 - exp(-dt * 3.0))
	zoom = Vector2(z, z)
	var g := _clamp(_goal())
	var k := 1.0 - exp(-dt * (9.0 if lock.size == Vector2.ZERO else 4.0))
	center = center.lerp(g, k)
	var s: float = trauma * trauma * 16.0 * float(Game.settings.shake)
	position = center + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * s
	trauma = max(0.0, trauma - dt * 1.8)


## Add screen shake; the largest recent shake wins rather than adding up.
func shake(amount: float) -> void:
	trauma = clamp(max(trauma, amount), 0.0, 1.0)
