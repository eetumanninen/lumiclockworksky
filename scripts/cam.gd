extends Camera2D
## Smooth follow camera with look-ahead, arena lock and trauma-based shake.
var level
var lock := Rect2()
var trauma := 0.0
var look := Vector2.ZERO
var center := Vector2.ZERO
const HALF := Vector2(480, 270)


func _ready() -> void:
	position_smoothing_enabled = false
	ignore_rotation = true


func _goal() -> Vector2:
	if lock.size != Vector2.ZERO:
		return lock.get_center()
	var p = level.player
	var want := Vector2(clamp(p.vel.x * 0.22, -140.0, 140.0), clamp(p.vel.y * 0.12, -60.0, 90.0))
	look = look.lerp(want, 0.04)
	return p.position + look + Vector2(0, -30)


var zoom_goal := 1.3


func _clamp(g: Vector2) -> Vector2:
	if lock.size != Vector2.ZERO:
		return g
	var r: Rect2 = level.world_rect()
	var half := HALF / zoom.x
	var out := g
	out.x = clamp(g.x, r.position.x + half.x, maxf(r.position.x + half.x, r.end.x - half.x))
	out.y = clamp(g.y, r.position.y + half.y, maxf(r.position.y + half.y, r.end.y - half.y))
	return out


func _zoom_goal() -> float:
	if lock.size != Vector2.ZERO:
		return minf(960.0 / (lock.size.x + 48.0), 540.0 / (lock.size.y + 40.0))
	return 1.2


func snap() -> void:
	zoom = Vector2.ONE * _zoom_goal()
	look = Vector2.ZERO
	center = _clamp(_goal())
	position = center


func update(dt: float) -> void:
	var zg := _zoom_goal()
	var z := lerpf(zoom.x, zg, 1.0 - exp(-dt * 3.0))
	zoom = Vector2(z, z)
	var g := _clamp(_goal())
	var k := 1.0 - exp(-dt * (9.0 if lock.size == Vector2.ZERO else 4.0))
	center = center.lerp(g, k)
	var s: float = trauma * trauma * 16.0 * float(Game.settings.shake)
	position = center + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * s
	trauma = max(0.0, trauma - dt * 1.8)


func shake(amount: float) -> void:
	trauma = clamp(max(trauma, amount), 0.0, 1.0)
