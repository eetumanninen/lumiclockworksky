extends Node2D
## Base class for Wardens.
## Fight loop: the boss is GUARDED while it runs an attack pattern (grapple = clang + knockback).
## When a pattern ends it is EXPOSED for a few seconds; one strike lands a hit and closes the window.
## HP is counted in strikes. Subclasses set `phases` and `strikes` and implement run_phase(p),
## ending each pattern with `if not await expose(): return`.

const DU = preload("res://scripts/draw_util.gd")
const BS = preload("res://scripts/bullets.gd")
const Story = preload("res://scripts/story.gd")
const EXPOSE_TIME := 3.0
const GOLD_GLOW := Color("ffd27a")

var level
var boss_name := "Warden"
var bark_key := ""
var strikes: Array = [3, 3, 3]   # strikes needed per phase
var max_hp := 9.0
var hp := 9.0
var radius := 40.0
var alive := true
var contact := true
var phases: Array = []   # [{name, at}] ; `at` is filled in from `strikes`
var phase := -1
var start_phase := 0
var gen := 0
var target := Vector2.ZERO
var move_k := 2.5
var t := 0.0
var flash := 0.0
var invuln := 0.0
var dying := false
var die_t := 0.0
var c := Vector2.ZERO  # arena centre
var arena := Rect2()
var started := false
var exposed := false
var expose_t := 0.0
var _contact_saved := true
var B
var overlay: Node2D


func _ready() -> void:
	z_index = 8
	B = level.bullets
	arena = level.arena
	c = arena.get_center()
	target = position
	setup()
	# derive phase thresholds from strike counts
	var total := 0
	for s in strikes:
		total += int(s)
	max_hp = float(total)
	var done := 0
	for i in phases.size():
		phases[i].at = float(total - done) / float(total)
		if i < strikes.size():
			done += int(strikes[i])
	hp = max_hp
	overlay = Node2D.new()
	overlay.z_index = 1
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)


func setup() -> void:
	pass


func begin() -> void:
	started = true
	var sp: int = clamp(start_phase, 0, phases.size() - 1)
	hp = max_hp * float(phases[sp].at)
	level.hud.hint("Bosses are shielded. Survive the attack — when the core glows gold, grapple in for a STRIKE!", 6.0)
	enter_phase(sp)


func targetable() -> bool:
	return alive and not dying and started


func is_exposed() -> bool:
	return exposed and alive and not dying


func update(dt: float) -> void:
	t += dt
	flash = max(0.0, flash - dt)
	invuln = max(0.0, invuln - dt)
	if exposed:
		expose_t -= dt
	if dying:
		die_t += dt
		position += Vector2(randf_range(-2, 2), randf_range(-2, 2))
		if fmod(die_t, 0.18) < dt:
			level.fx.explode(position + Vector2(randf_range(-radius, radius), randf_range(-radius, radius)), Color("ffcf5c"), 0.8)
			Game.sfx("explode", -4.0)
	else:
		position = position.lerp(target, 1.0 - exp(-dt * (move_k if not exposed else 1.2)))
	tick(dt)
	queue_redraw()
	overlay.queue_redraw()


func tick(_dt: float) -> void:
	pass


## Called by the player's zip-strike. Only lands while exposed (the player deflects otherwise).
func hit(_dir: Vector2) -> bool:
	if not targetable() or not exposed:
		return false
	_close_window()
	hp -= 1.0
	flash = 0.25
	level.hud.boss_hit()
	level.fx.explode(position, GOLD_GLOW, 1.5)
	level.fx.ring(position, Color.WHITE, radius + 60.0, 0.4)
	Game.sfx("explode", -2.0)
	if hp <= 0.001:
		hp = 0.0
		die()
		return true
	if phase + 1 < phases.size() and hp / max_hp <= float(phases[phase + 1].at) + 0.001:
		enter_phase(phase + 1)
	return false


## The Overdrive Burst only clears bullets now; it no longer damages bosses.
func take_burst() -> void:
	pass


func enter_phase(p: int) -> void:
	_close_window()
	phase = p
	gen += 1
	B.clear_all(true)
	invuln = 1.4
	hp = min(hp, max_hp * float(phases[p].at))
	level.hud.spell(phases[p].name)
	Game.sfx("spell")
	level.cam.shake(0.3)
	level.boss_phase_reached(p)
	if p > 0:
		level.fx.ring(position, Color.WHITE, 120.0, 0.5)
		bark(p - 1)
	run_phase(p)


func run_phase(_p: int) -> void:
	pass


func wait(s: float) -> bool:
	var g := gen
	await get_tree().create_timer(s, false).timeout
	return is_instance_valid(self) and g == gen and alive and not dying


## Opens a vulnerability window at the end of a pattern. Returns false if the phase changed
## (or the boss died) so the caller's pattern loop should stop.
func expose() -> bool:
	if not alive or dying:
		return false
	var g := gen
	exposed = true
	expose_t = EXPOSE_TIME
	_contact_saved = contact
	contact = false
	target = position + Vector2(0, 26)
	Game.sfx("pickup", 0.0, 1.25)
	level.fx.ring(position, GOLD_GLOW, radius + 50.0, 0.5)
	while exposed and expose_t > 0.0:
		if not await wait(0.05):
			_close_window()
			return false
	_close_window()
	if g != gen:
		return false
	return await wait(0.6)


func _close_window() -> void:
	if exposed:
		exposed = false
		contact = _contact_saved


func bark(i: int) -> void:
	var arr: Array = Story.BARKS.get(bark_key, [])
	if i >= 0 and i < arr.size():
		level.hud.bark(arr[i])


func die() -> void:
	alive = false
	dying = true
	gen += 1
	contact = false
	exposed = false
	B.clear_all(true)
	Game.sfx("boss_die")
	Game.slowmo(0.25, 900)
	level.cam.shake(1.0)
	level.hud.flash(Color(1, 1, 1, 0.7), 0.6)
	level.boss_defeated()


func aim() -> float:
	return B.aim(position)


func rand_spot(top := true) -> Vector2:
	var r := arena.grow(-90.0)
	var y := randf_range(r.position.y, r.position.y + r.size.y * (0.45 if top else 1.0))
	return Vector2(randf_range(r.position.x, r.end.x), y)


# hit flash helper for subclasses
func fc(col: Color) -> Color:
	if flash > 0.0:
		return col.lerp(Color.WHITE, 0.8)
	if dying:
		return col.lerp(Color(1, 0.4, 0.4), 0.3 + 0.3 * sin(t * 30.0))
	return col


func _draw_shadow_glow(col: Color, r: float) -> void:
	var light: Texture2D = Game.tex("fx/light")
	draw_texture_rect(light, Rect2(Vector2(-r, -r) * 1.6, Vector2(r, r) * 3.2), false, Color(col.r, col.g, col.b, 0.45))


## Shield bubble while guarded, pulsing golden core while exposed.
func _draw_overlay() -> void:
	if not started or dying or not alive:
		return
	var o := overlay
	var r := radius + 16.0
	if exposed:
		var k: float = clamp(expose_t / EXPOSE_TIME, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(t * 14.0)
		var light: Texture2D = Game.tex("fx/light")
		o.draw_texture_rect(light, Rect2(Vector2(-r, -r) * 1.8, Vector2(r, r) * 3.6), false, Color(1, 0.85, 0.4, 0.5 + 0.3 * pulse))
		o.draw_arc(Vector2.ZERO, r + 6.0 * pulse, 0, TAU, 48, Color(1, 0.85, 0.4, 0.9), 4.0, true)
		# countdown ring
		o.draw_arc(Vector2.ZERO, r + 14.0, -PI / 2.0, -PI / 2.0 + TAU * k, 48, Color.WHITE, 3.0, true)
		o.draw_circle(Vector2.ZERO, 9.0 + 3.0 * pulse, Color(1, 0.95, 0.7, 0.95))
		o.draw_circle(Vector2.ZERO, 5.0, Color.WHITE)
	else:
		var a := 0.2 + 0.06 * sin(t * 3.0)
		o.draw_circle(Vector2.ZERO, r, Color(0.65, 0.85, 1.0, a * 0.45))
		var hexp := PackedVector2Array()
		for i in 7:
			var ang := t * 0.4 + i * TAU / 6.0
			hexp.append(Vector2.from_angle(ang) * (r + 4.0))
		o.draw_polyline(hexp, Color(0.8, 0.92, 1.0, 0.55), 2.5, true)
		for i in 6:
			var ang2 := -t * 0.7 + i * TAU / 6.0
			o.draw_arc(Vector2.ZERO, r - 4.0, ang2, ang2 + 0.5, 10, Color(1, 1, 1, 0.45), 2.0, true)
