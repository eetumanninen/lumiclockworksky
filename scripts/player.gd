extends Node2D
## Lumi: custom AABB platformer physics, grappling arm (swing / zip / strike), dash, burst, procedural animation.
##
## How it fits together:
##   level.gd calls update(dt) every frame. update() reads input, then runs ONE
##   state function (_normal, _swing, _zip_anchor, _zip_target or _dash) picked by
##   `state`. Each state sets `vel`, then calls _move() to collide with the tile grid.
##   The grappling hook runs as a separate small state machine (`hook_state`)
##   alongside the body state, because the chain can be in flight while Lumi is
##   still running or jumping normally.
##   Everything is drawn by hand in _draw() (no sprites), which is why there is a
##   large drawing section at the bottom.

const DU = preload("res://scripts/draw_util.gd")
# Body states. Only one is active at a time; update() dispatches on it.
#   NORMAL     - running / jumping / falling / wall sliding
#   SWING      - hanging from the hook like a pendulum
#   ZIP_ANCHOR - being pulled straight to the hook point (dash pressed while swinging)
#   ZIP_TARGET - flying at a grappled enemy or boss to "zip-strike" it
#   DASH       - short invulnerable burst of speed
#   DEAD       - death animation; input is ignored
enum {NORMAL, SWING, ZIP_ANCHOR, ZIP_TARGET, DASH, DEAD}

# --- Tuning values (pixels, seconds, pixels/second) ---
# Half-width / half-height of Lumi's collision box. Position is the box centre.
const HW := 7.0
const HH := 15.0
# Gravity, terminal fall speed, run speed and acceleration on ground (_G) vs air (_A).
# Lower air acceleration makes jumps feel committed but still steerable.
const GRAV := 1500.0
const MAX_FALL := 640.0
const RUN := 235.0
const ACC_G := 2600.0
const ACC_A := 1600.0
const FRIC := 3000.0
# COYOTE: you can still jump this long after walking off a ledge.
# BUFFER: a jump pressed this long BEFORE landing still counts. Both make
# controls feel forgiving rather than frame-perfect.
const JUMP_V := 530.0
const COYOTE := 0.1
const BUFFER := 0.13
# Wall slide speed cap and wall-jump push (X away from the wall, Y upward).
const WALL_SLIDE := 120.0
const WJ_X := 280.0
const WJ_Y := 490.0
# Dash speed, how long it lasts, and cooldown before the next one.
const DASH_SPD := 620.0
const DASH_T := 0.15
const DASH_CD := 0.26
# Hook: max reach, chain travel speed, and how hard left/right "pumps" a swing.
const HOOK_RANGE := 340.0
const HOOK_SPD := 3000.0
const PUMP := 700.0
const MAX_HP := 5
# Invulnerability after a successful zip-strike, and how hard a boss knocks Lumi back.
const STRIKE_GRACE_ENEMY := 0.6
const STRIKE_GRACE_BOSS := 0.3
const BOSS_BOUNCE := 540.0

# Palette for the hand-drawn character.
const C_SKIN := Color("ffe6d8")
const C_HAIR := Color("eef0fa")
const C_HAIR_D := Color("b9b8de")
const C_DRESS := Color("fff4e6")
const C_PINK := Color("ff8fb8")
const C_SCARF := Color("e8384f")
const C_LEG := Color("2f2945")
const C_METAL := Color("5a5f7a")
const C_EYE := Color("2fc4b2")

# Set by level.gd right after creation; gives access to tiles, fx, hud, etc.
var level
var vel := Vector2.ZERO
var state := NORMAL
var facing := 1
# Ground / wall contact flags, refreshed every frame by _move() and _probe_walls().
# was_ground lets us detect the exact frame of landing.
var on_ground := false
var was_ground := false
var on_oneway := false
# Countdown timers (seconds). Each one is decremented at the top of update().
var coyote := 0.0
var jump_buf := 0.0
var wall_dir := 0
var wall_lock := 0.0
# One air dash per jump; refilled on landing, swinging or striking.
var air_dashes := 1
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.RIGHT
# invuln: seconds of damage immunity left. overdrive: 0-100 meter for the Burst.
var invuln := 0.0
var hp := MAX_HP
var overdrive := 0.0
# Last known safe standing spot; used to respawn after spikes or falling off the map.
var safe_pos := Vector2.ZERO
var safe_timer := 0.0
# input_block ignores controls briefly (after respawn / cutscenes).
# drop_t: while > 0 Lumi falls through one-way platforms.
var input_block := 0.0
var drop_t := 0.0

var hook_state := 0  # 0 none, 1 flying, 2 attached, 3 retracting
# hook_goal: where the hook is flying to. hook_target: enemy/boss node, if any.
# hook_kind: "terrain", "ring", "enemy", "bad" (ungrappleable) or "miss".
# anchor + rope_len describe the pendulum while swinging.
var hook_pos := Vector2.ZERO
var hook_goal := Vector2.ZERO
var hook_target = null
var hook_kind := ""
var anchor := Vector2.ZERO
var rope_len := 0.0
# What the cursor is currently pointing at; drives the aim marker and ring highlight.
var aim_ring = null
var aim_kind := ""
var aim_point := Vector2.ZERO
var mouse_world := Vector2.ZERO
var aim_override := Vector2.INF  # used by the test driver only

# --- Animation-only state (affects visuals, never gameplay) ---
# scarf/scarf_prev: a tiny rope simulation (Verlet) for the trailing scarf.
# ghosts: afterimages left behind while dashing / zipping.
var run_ph := 0.0
var squash := Vector2.ONE
var tilt := 0.0
var anim_t := 0.0
var scarf: Array = []
var scarf_prev: Array = []
var ghosts: Array = []
var ghost_t := 0.0
var hurt_flash := 0.0
var dead_t := 0.0
var blink_t := 2.0
var step_t := 0.0
var zip_stuck := 0.0


func _ready() -> void:
	z_index = 5
	_reset_scarf()


## Collision box in world space.
func rect() -> Rect2:
	return Rect2(position.x - HW, position.y - HH, HW * 2.0, HH * 2.0)


## Body centre: used as the "hit point" for bullets.
func core() -> Vector2:
	return position + Vector2(0, -2)


## Where the hook leaves from (the mechanical hand).
func hand_pos() -> Vector2:
	return position + Vector2(facing * 4.0, -5.0)


func freeze_input() -> void:
	input_block = 0.25


func _reset_scarf() -> void:
	scarf.clear()
	scarf_prev.clear()
	for i in 7:
		var p := position + Vector2(-facing * 4.0 * i, -6.0)
		scarf.append(p)
		scarf_prev.append(p)


# ------------------------------------------------------------------ update
## Main per-frame entry point, called by level.gd.
func update(dt: float) -> void:
	anim_t += dt
	if state == DEAD:
		_update_dead(dt)
		queue_redraw()
		return
	# Tick down all timers so states can simply check "> 0".
	invuln = max(0.0, invuln - dt)
	dash_cd = max(0.0, dash_cd - dt)
	wall_lock = max(0.0, wall_lock - dt)
	jump_buf = max(0.0, jump_buf - dt)
	drop_t = max(0.0, drop_t - dt)
	hurt_flash = max(0.0, hurt_flash - dt)
	input_block = max(0.0, input_block - dt)
	# Read input once, unless input is temporarily blocked.
	var can := input_block <= 0.0
	var inp := Vector2.ZERO
	if can:
		inp = Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))
	mouse_world = get_global_mouse_position() if aim_override == Vector2.INF else aim_override
	# Pressed-this-frame actions. The jump is only *buffered* here; the
	# state functions decide whether it can actually happen.
	_update_aim()
	if can:
		if Input.is_action_just_pressed("jump"):
			jump_buf = BUFFER
		if Input.is_action_just_pressed("grapple"):
			_fire_hook()
		if Input.is_action_just_pressed("dash"):
			_try_dash(inp)
		if Input.is_action_just_pressed("burst"):
			_try_burst()
	# The grapple is "hold to stay attached": letting go of the button
	# releases the hook (a zip-strike finishes on its own, though).
	if hook_state in [1, 2] and state != ZIP_TARGET and not Input.is_action_pressed("grapple"):
		_release_hook()
	match state:
		NORMAL:
			_normal(dt, inp)
		SWING:
			_swing(dt, inp)
		ZIP_ANCHOR:
			_zip_anchor(dt)
		ZIP_TARGET:
			_zip_target(dt)
		DASH:
			_dash(dt)
	# Things that run regardless of state.
	_update_hook(dt)
	_hazards(dt)
	_anim(dt, inp)
	queue_redraw()


## Ground/air movement: running, variable-height jumps, wall slide and wall jump.
func _normal(dt: float, inp: Vector2) -> void:
	# Horizontal: accelerate toward the input speed. Right after a wall jump
	# (wall_lock) we keep the current speed so the push-off isn't cancelled.
	var target := inp.x * RUN
	if wall_lock > 0.0:
		target = vel.x
	if on_ground:
		if inp.x == 0.0:
			vel.x = move_toward(vel.x, 0.0, FRIC * dt)
		else:
			vel.x = move_toward(vel.x, target, ACC_G * dt)
	else:
		# In the air, don't brake hard if we're already faster than run speed
		# (e.g. after a swing) - that preserves momentum, which feels great.
		if absf(vel.x) > RUN and signf(vel.x) == signf(inp.x):
			vel.x = move_toward(vel.x, target, 260.0 * dt)
		elif inp.x == 0.0:
			vel.x = move_toward(vel.x, 0.0, (180.0 if absf(vel.x) > RUN else 700.0) * dt)
		else:
			vel.x = move_toward(vel.x, target, ACC_A * dt)
	# Variable jump height: releasing jump early makes gravity much stronger,
	# and gravity is softened near the apex while held, for a floaty peak.
	var g := GRAV
	var held := Input.is_action_pressed("jump") and input_block <= 0.0
	if vel.y < 0.0 and not held:
		g *= 2.3
	elif absf(vel.y) < 70.0 and held:
		g *= 0.55
	vel.y = min(vel.y + g * dt, MAX_FALL)
	# wall slide
	_probe_walls()
	if not on_ground and wall_dir != 0 and int(signf(inp.x)) == wall_dir and vel.y > 0.0:
		vel.y = min(vel.y, WALL_SLIDE)
		step_t -= dt
		if step_t <= 0.0:
			step_t = 0.08
			level.fx.dust(position + Vector2(wall_dir * HW, -4), 1)
	# jumping
	# Priority: drop through a one-way platform (down + jump) >
	# normal/coyote jump > wall jump.
	if jump_buf > 0.0:
		if on_oneway and inp.y > 0.5 and on_ground:
			drop_t = 0.25
			position.y += 2.0
			jump_buf = 0.0
			on_ground = false
		elif on_ground or coyote > 0.0:
			_jump(-JUMP_V)
		elif wall_dir != 0:
			vel = Vector2(-wall_dir * WJ_X, -WJ_Y)
			wall_lock = 0.13
			facing = -wall_dir
			jump_buf = 0.0
			squash = Vector2(0.75, 1.3)
			Game.sfx("jump", -2.0, 1.1)
			level.fx.dust(position + Vector2(wall_dir * HW, 4), 4)
	_move(dt)
	if on_ground and not was_ground:
		_land()
	coyote = COYOTE if on_ground else coyote - dt
	if inp.x != 0.0 and wall_lock <= 0.0:
		facing = int(signf(inp.x))


func _jump(v: float) -> void:
	vel.y = v
	jump_buf = 0.0
	coyote = 0.0
	on_ground = false
	squash = Vector2(0.72, 1.32)
	Game.sfx("jump", -3.0)
	level.fx.dust(position + Vector2(0, HH), 5)


## Squash on landing, scaled by how hard we hit the ground. Also refills the air dash.
func _land() -> void:
	var hard: float = clamp(vel.y / MAX_FALL, 0.0, 1.0)
	squash = Vector2(1.0 + 0.35 * max(hard, 0.4), 1.0 - 0.3 * max(hard, 0.4))
	air_dashes = 1
	Game.sfx("land", -6.0 + hard * 4.0)
	level.fx.dust(position + Vector2(0, HH), 3 + int(hard * 5))


## Checks for a wall 1.5px to either side (only while airborne) for wall slide/jump.
func _probe_walls() -> void:
	wall_dir = 0
	if on_ground:
		return
	var r := rect()
	r.size.y -= 6.0
	if level.rect_solid(Rect2(r.position + Vector2(1.5, 0), r.size)):
		wall_dir = 1
	elif level.rect_solid(Rect2(r.position - Vector2(1.5, 0), r.size)):
		wall_dir = -1


## Swept AABB movement against the tile grid in small sub-steps.
# Moving in steps of at most 5px stops fast movement from tunnelling through
# thin walls. X and Y are resolved separately so Lumi can slide along surfaces.
# When a step overlaps a solid tile we snap flush to the tile edge.
# Returns true if anything blocked us.
func _move(dt: float) -> bool:
	was_ground = on_ground
	var motion := vel * dt
	var steps: int = int(ceil(maxf(absf(motion.x), absf(motion.y)) / 5.0))
	steps = max(steps, 1)
	var sm := motion / steps
	var blocked := false
	var T: float = level.T
	on_ground = false
	on_oneway = false
	for i in steps:
		if sm.x != 0.0:
			position.x += sm.x
			if level.rect_solid(rect()):
				if sm.x > 0.0:
					position.x = floor((position.x + HW) / T) * T - HW - 0.01
				else:
					position.x = (floor((position.x - HW) / T) + 1.0) * T + HW + 0.01
				vel.x = 0.0
				sm.x = 0.0
				blocked = true
		# One-way platforms are only solid when falling onto them from above,
		# so we remember where our feet were before this step.
		if sm.y != 0.0:
			var prev_bottom := position.y + HH
			position.y += sm.y
			if level.rect_solid(rect()):
				if sm.y > 0.0:
					position.y = floor((position.y + HH) / T) * T - HH - 0.01
					on_ground = true
				else:
					# corner correction when bonking a ledge edge
					var fixed := false
					for off in [3.0, 6.0, 9.0]:
						for s in [-1.0, 1.0]:
							if not fixed and not level.rect_solid(Rect2(rect().position + Vector2(off * s, 0), rect().size)):
								position.x += off * s
								fixed = true
					if fixed:
						continue
					position.y = (floor((position.y - HH) / T) + 1.0) * T + HH + 0.01
				vel.y = 0.0
				sm.y = 0.0
				blocked = true
			elif sm.y > 0.0 and drop_t <= 0.0:
				var top: float = level.oneway_top(rect(), prev_bottom)
				if top < INF:
					position.y = top - HH - 0.01
					vel.y = 0.0
					sm.y = 0.0
					on_ground = true
					on_oneway = true
	# Standing perfectly still produces no downward motion, so probe 1px below
	# to keep on_ground true.
	if not on_ground and vel.y >= 0.0:
		var probe := Rect2(rect().position + Vector2(0, 1.0), rect().size)
		if level.rect_solid(probe):
			on_ground = true
		elif drop_t <= 0.0 and level.oneway_top(probe, position.y + HH) < INF:
			on_ground = true
			on_oneway = true
	return blocked


# ------------------------------------------------------------------ grapple
## Picks what a hook fired from `origin` along direction `aim` would grab.
## Rings and enemies get a "magnetism" corridor (wider with `assist`) so the
## player doesn't need pixel-perfect aim. Enemies win over terrain because
## zip-striking is the main attack.
func _find_target(origin: Vector2, aim: Vector2, assist: float) -> Dictionary:
	var ray: Dictionary = level.raycast(origin, aim, HOOK_RANGE)
	var best := {"kind": "miss", "pos": ray.pos, "node": null, "dist": ray.dist}
	if ray.hit:
		best.kind = "terrain" if ray.tile == level.SOLID else "bad"
	var tbest := {}
	var tdist := INF
	# Rings/enemies: project onto the aim line. `along` is distance down the
	# line, the cross product is distance sideways from it.
	for r in level.rings:
		var v: Vector2 = r - origin
		var along := v.dot(aim)
		if along > 0.0 and along < HOOK_RANGE + 12.0 and absf(v.cross(aim)) < 18.0 + assist and along < tdist:
			if level.line_clear(origin, r):
				tbest = {"kind": "ring", "pos": r, "node": null, "dist": along}
				tdist = along
	var cands: Array = []
	for e in level.entities:
		if e.get("is_enemy") and e.alive and e.active:
			cands.append(e)
	if level.boss != null and is_instance_valid(level.boss) and level.boss.targetable():
		cands.append(level.boss)
	for e in cands:
		var v: Vector2 = e.position - origin
		var along := v.dot(aim)
		var rad: float = e.radius + 12.0 + assist
		if along > 0.0 and along < HOOK_RANGE + e.radius and absf(v.cross(aim)) < rad and along < tdist:
			if level.line_clear(origin, e.position) or v.length() < e.radius + 30.0:
				tbest = {"kind": "enemy", "pos": e.position, "node": e, "dist": along}
				tdist = along
	# Prefer a ring/enemy unless solid terrain is clearly in front of it.
	if not tbest.is_empty():
		if not ray.hit or tdist <= ray.dist + 30.0 or tbest.kind == "enemy":
			return tbest
	return best


## Runs every frame so the aim marker shows what a click would grab.
## Tries exact aim first, then a more generous assisted aim.
func _update_aim() -> void:
	var o := hand_pos()
	var d := mouse_world - o
	if d.length() < 1.0:
		d = Vector2(facing, 0)
	var b := _find_target(o, d.normalized(), 0.0)
	if b.kind == "miss" or b.kind == "bad":
		var b2 := _find_target(o, d.normalized(), 26.0)
		if b2.kind == "ring" or b2.kind == "enemy":
			b = b2
	aim_kind = b.kind
	aim_point = b.pos
	aim_ring = b.pos if b.kind == "ring" else null


## Launches the hook toward whatever _find_target picks.
## The hook flies for a few frames before anything attaches (see _update_hook).
func _fire_hook() -> void:
	if state == ZIP_TARGET or state == DEAD:
		return
	if hook_state == 1 or hook_state == 3:
		return
	if hook_state == 2:
		_detach()
	var o := hand_pos()
	var d := mouse_world - o
	if d.length() < 1.0:
		d = Vector2(facing, 0)
	var b := _find_target(o, d.normalized(), 0.0)
	if b.kind == "miss" or b.kind == "bad":
		var b2 := _find_target(o, d.normalized(), 26.0)
		if b2.kind == "ring" or b2.kind == "enemy":
			b = b2
	hook_state = 1
	hook_pos = o
	hook_kind = b.kind
	hook_goal = b.pos
	hook_target = b.node
	if state == DASH:
		state = NORMAL
		vel *= 0.6
	Game.sfx("grapple_fire", -4.0)
	if absf(d.x) > 4.0:
		facing = int(signf(d.x))


## Hook state machine: 1 = flying, 2 = attached, 3 = retracting back to the hand.
func _update_hook(dt: float) -> void:
	if hook_state == 1:
		# Homing: chase the enemy as it moves; give up if it died.
		if hook_kind == "enemy":
			if hook_target == null or not is_instance_valid(hook_target) or not hook_target.alive:
				hook_state = 3
				return
			hook_goal = hook_target.position
		var d := hook_goal - hook_pos
		var step := HOOK_SPD * dt
		if d.length() <= step:
			hook_pos = hook_goal
			_hook_arrive()
		else:
			hook_pos += d.normalized() * step
	elif hook_state == 2:
		if state == ZIP_TARGET and hook_target != null and is_instance_valid(hook_target):
			hook_pos = hook_target.position
		else:
			hook_pos = anchor
	elif hook_state == 3:
		var d := hand_pos() - hook_pos
		var step := HOOK_SPD * 1.2 * dt
		if d.length() <= step:
			hook_state = 0
		else:
			hook_pos += d.normalized() * step


## The hook reached its goal. Terrain/rings start a swing, enemies start a
## zip-strike, and striped "bad" blocks just clang off.
func _hook_arrive() -> void:
	match hook_kind:
		"terrain", "ring":
			hook_state = 2
			anchor = hook_goal
			rope_len = max(28.0, position.distance_to(anchor))
			state = SWING
			air_dashes = 1
			Game.sfx("grapple_hit", -3.0)
			level.fx.sparks(anchor, Color("ffcf5c"), 6)
		"enemy":
			if hook_target != null and is_instance_valid(hook_target) and hook_target.alive:
				hook_state = 2
				state = ZIP_TARGET
				zip_stuck = 0.0
				Game.sfx("zip")
			else:
				hook_state = 3
		"bad":
			hook_state = 3
			Game.sfx("clang", -6.0)
			level.fx.sparks(hook_goal, Color("c8c8e0"), 5)
		_:
			hook_state = 3


## Grapple button released. Letting go of a swing gives a small speed boost
## (and extra lift when rising) to reward well-timed releases.
func _release_hook() -> void:
	if hook_state == 1:
		hook_state = 3
		return
	if state == SWING:
		_detach()
		vel *= 1.06
		if vel.y < 0.0:
			vel.y -= 50.0
	elif state == ZIP_ANCHOR:
		pass
	elif hook_state == 2:
		_detach()


func _detach() -> void:
	if hook_state != 0:
		hook_state = 3
	hook_target = null
	if state in [SWING, ZIP_ANCHOR, ZIP_TARGET]:
		state = NORMAL


## Pendulum swing. Gravity and steering are applied freely, then if Lumi
## ends up beyond the rope length she is pulled back onto the circle and the
## outward part of her velocity is removed. That "constraint" approach is
## simpler and more stable than real pendulum maths.
func _swing(dt: float, inp: Vector2) -> void:
	vel.y += GRAV * dt
	var d := position - anchor
	var dist := d.length()
	var n: Vector2 = d / maxf(dist, 0.001)
	# Tangent = direction along the swing arc; left/right input pumps along it.
	var tang := Vector2(-n.y, n.x)
	if tang.x < 0.0:
		tang = -tang
	vel += tang * inp.x * PUMP * dt
	# Up/down reels the chain in or out.
	if inp.y < -0.3:
		rope_len = max(26.0, rope_len - 280.0 * dt)
	elif inp.y > 0.3:
		rope_len = min(HOOK_RANGE + 20.0, rope_len + 220.0 * dt)
	vel = vel.limit_length(1050.0)
	# Jumping off a swing: big upward fling, keeps horizontal momentum.
	if jump_buf > 0.0:
		_detach()
		vel.y = min(vel.y, 0.0) - 400.0
		vel.x *= 1.12
		air_dashes = 1
		jump_buf = 0.0
		squash = Vector2(0.75, 1.3)
		Game.sfx("jump", -2.0, 1.15)
		level.fx.sparks(position, C_PINK, 6)
		_move(dt)
		return
	_move(dt)
	d = position - anchor
	dist = d.length()
	if dist > rope_len and dist > 0.001:
		n = d / dist
		var target := anchor + n * rope_len
		# Don't pull Lumi into a wall while enforcing the rope length.
		var save := position
		position = target
		if level.rect_solid(rect()):
			position = save
		var vr := vel.dot(n)
		if vr > 0.0:
			vel -= n * vr
	if absf(vel.x) > 30.0:
		facing = int(signf(vel.x))
	if on_ground and not was_ground:
		_land()


## Dash pressed while swinging: fly straight to the anchor, then pop upward.
## zip_stuck bails out if a wall stops us from getting there.
func _zip_anchor(dt: float) -> void:
	var d := anchor - position
	var dir := d.normalized()
	vel = dir * 800.0
	_spawn_ghost(dt, 0.025)
	var before := position
	_move(dt)
	if position.distance_to(before) < 1.0:
		zip_stuck += dt
	if d.length() < 30.0 or zip_stuck > 0.08:
		_detach()
		vel = dir * 360.0 + Vector2(0, -260.0)
		air_dashes = 1
		zip_stuck = 0.0


## Flying at a grappled enemy/boss. Briefly invulnerable so the attack can't
## be interrupted; strikes once close enough.
func _zip_target(dt: float) -> void:
	if hook_target == null or not is_instance_valid(hook_target) or not hook_target.alive:
		_detach()
		return
	var t = hook_target
	var d: Vector2 = t.position - position
	var dir := d.normalized()
	vel = dir * 980.0
	invuln = max(invuln, 0.12)
	_spawn_ghost(dt, 0.02)
	var before := position
	_move(dt)
	if position.distance_to(before) < 1.0:
		zip_stuck += dt
		if zip_stuck > 0.12:
			_detach()
			return
	if position.distance_to(t.position) < t.radius + 16.0:
		_strike(t, dir)


## Grappled into a guarded boss: clang, bounce away, no damage and no invulnerability.
# Used when the boss is guarded (is_exposed() is false), so players learn to
# wait for an opening instead of spamming the grapple.
func _deflect(t, dir: Vector2) -> void:
	Game.sfx("clang")
	Game.hitstop(40)
	level.cam.shake(0.25)
	level.fx.sparks(t.position - dir * t.radius, Color(0.8, 0.88, 1.0), 10)
	level.fx.ring(t.position, Color(0.7, 0.85, 1.0), t.radius + 24.0, 0.25)
	_detach()
	state = NORMAL
	vel = -dir * 430.0 + Vector2(0, -170.0)
	squash = Vector2(1.25, 0.8)
	invuln = 0.0


## Zip-strike landed. Lots of "game feel" here: hitstop (tiny freeze),
## screen shake, slash effect and a bounce away from the target.
func _strike(t, dir: Vector2) -> void:
	# Only bosses define is_exposed(); that's how bosses and enemies are told apart.
	if t.has_method("is_exposed") and not t.is_exposed():
		_deflect(t, dir)
		return
	var killed: bool = t.hit(dir)
	Game.hitstop(110 if killed else 70)
	level.cam.shake(0.5 if killed else 0.38)
	level.fx.slash(t.position, dir.angle())
	level.fx.sparks(t.position, Color.WHITE, 10)
	Game.sfx("strike")
	Game.sfx("slash", -3.0)
	overdrive = min(100.0, overdrive + 8.0)
	_detach()
	state = NORMAL
	if t.has_method("is_exposed"):
		# bosses: knock Lumi straight back away from the body so she clears its hitbox
		vel = -dir.normalized() * BOSS_BOUNCE + Vector2(0, -280.0)
	else:
		vel = Vector2(-signf(dir.x) * 210.0 if absf(dir.x) > 0.2 else 0.0, -450.0)
	air_dashes = 1
	# grace after a strike: longer for regular enemies so the bounce-off can't be punished,
	# short for bosses (their windows are one hit each, so this can't be spammed either way)
	var grace := STRIKE_GRACE_BOSS if t.has_method("is_exposed") else STRIKE_GRACE_ENEMY
	invuln = max(invuln, grace)
	squash = Vector2(0.7, 1.35)


## Dash button. While swinging it becomes a zip to the anchor instead.
func _try_dash(inp: Vector2) -> void:
	if dash_cd > 0.0 or state == ZIP_TARGET or state == ZIP_ANCHOR:
		return
	if state == SWING:
		state = ZIP_ANCHOR
		zip_stuck = 0.0
		dash_cd = DASH_CD
		Game.sfx("zip")
		return
	if not on_ground:
		if air_dashes <= 0:
			return
		air_dashes -= 1
	var d := inp
	if d.length() < 0.2:
		d = Vector2(facing, 0)
	d = d.normalized()
	if hook_state != 0:
		_detach()
	state = DASH
	dash_t = DASH_T
	dash_dir = d
	dash_cd = DASH_CD
	invuln = max(invuln, DASH_T + 0.1)
	Game.sfx("dash", -2.0)
	level.fx.ring(position, C_PINK, 26.0, 0.25)
	if absf(d.x) > 0.1:
		facing = int(signf(d.x))


## Fixed-speed dash. A jump during a grounded dash turns into a long "dash jump".
func _dash(dt: float) -> void:
	vel = dash_dir * DASH_SPD
	_spawn_ghost(dt, 0.022)
	_move(dt)
	dash_t -= dt
	if jump_buf > 0.0 and (on_ground or coyote > 0.0):
		state = NORMAL
		vel.x = dash_dir.x * DASH_SPD * 0.75
		_jump(-JUMP_V * 0.95)
		return
	if dash_t <= 0.0:
		# Bleed off speed at the end so the dash doesn't feel like sliding on ice.
		state = NORMAL
		vel *= 0.45
		if dash_dir.y < 0.0:
			vel.y *= 0.7


## Overdrive Burst: clears all bullets, hits nearby enemies, damages the boss.
## Only usable with a full meter, which is filled by grazing bullets and striking.
func _try_burst() -> void:
	if overdrive < 100.0:
		level.hud.meter_nudge()
		return
	overdrive = 0.0
	level.bullets.clear_all(true)
	level.fx.shockwave(position)
	Game.sfx("burst")
	Game.slowmo(0.35, 450)
	level.cam.shake(0.75)
	level.hud.flash(Color(1, 0.9, 1, 0.8), 0.35)
	invuln = max(invuln, 1.3)
	for e in level.entities:
		if e.get("is_enemy") and e.alive and e.position.distance_to(position) < 380.0:
			e.hit((e.position - position).normalized())
	if level.boss != null and is_instance_valid(level.boss) and level.boss.alive:
		level.boss.take_burst()


## Called by bullets.gd when a bullet passes close without hitting (a "graze").
func on_graze(p: Vector2) -> void:
	overdrive = min(100.0, overdrive + 3.5)
	level.fx.sparkle(p, Color(1, 1, 1))
	Game.sfx("graze", -8.0)


# ------------------------------------------------------------------ damage
## Hit by an enemy, contact or bullet. Ignored while invulnerable, dashing or zip-striking.
func hurt(src: Vector2) -> void:
	if invuln > 0.0 or state == DEAD or state == DASH or state == ZIP_TARGET:
		return
	if not Game.settings.invincible:
		hp -= 1
	invuln = 1.6
	hurt_flash = 0.25
	_detach()
	state = NORMAL
	var away := signf(position.x - src.x)
	if away == 0.0:
		away = -facing
	vel = Vector2(away * 230.0, -300.0)
	Game.hitstop(120)
	level.cam.shake(0.6)
	Game.sfx("hurt")
	level.hud.flash(Color(1, 0.2, 0.35, 0.45), 0.3)
	# Clear nearby bullets so one mistake doesn't chain into several hits.
	level.bullets.clear_radius(position, 100.0)
	level.fx.burst(position, C_PINK, 10, 160.0)
	if hp <= 0:
		_die()


## Spikes / falling out of the world: lose a heart and teleport back to safe_pos.
func _hazard_hit() -> void:
	if not Game.settings.invincible:
		hp -= 1
		Game.sfx("hurt")
		level.hud.flash(Color(1, 0.2, 0.35, 0.45), 0.3)
		level.cam.shake(0.5)
	if hp <= 0:
		_die()
		return
	level.fx.burst(position, C_PINK, 8, 120.0)
	_detach()
	state = NORMAL
	position = safe_pos
	vel = Vector2.ZERO
	invuln = max(invuln, 1.2)
	_reset_scarf()
	level.fx.burst(position, Color.WHITE, 8, 80.0)


## Per-frame hazard checks: spikes, falling off the map, touching enemies/boss,
## and remembering the last safe place to stand.
func _hazards(dt: float) -> void:
	if state == DEAD:
		return
	var r := rect()
	if level.rect_spike(r):
		_hazard_hit()
		return
	if position.y > level.h * level.T + 80.0:
		_hazard_hit()
		return
	# contact damage
	if invuln <= 0.0 and state != ZIP_TARGET:
		for e in level.entities:
			if e.get("is_enemy") and e.alive and e.active and position.distance_to(e.position) < e.radius + 8.0:
				hurt(e.position)
				break
		var b = level.boss
		if b != null and is_instance_valid(b) and b.alive and b.contact and position.distance_to(b.position) < b.radius + 4.0:
			hurt(b.position)
	# Only save a spot after standing on solid ground for 0.15s, with both feet
	# supported and no spikes within 24px - otherwise the respawn point could be
	# on a ledge edge or right next to the hazard that just hurt us.
	# safe ground tracking
	var feet_y := position.y + HH + 3.0
	var supported: bool = level.solid_at(Vector2(position.x - HW + 1.0, feet_y)) and level.solid_at(Vector2(position.x + HW - 1.0, feet_y))
	if on_ground and state == NORMAL and not on_oneway and supported:
		var wide := r.grow_individual(24.0, 0, 24.0, 8.0)
		if not level.rect_spike(wide):
			safe_timer += dt
			if safe_timer > 0.15:
				safe_pos = position
		else:
			safe_timer = 0.0
	else:
		safe_timer = 0.0


## Out of hearts: play the death spin and tell the level to handle respawn.
func _die() -> void:
	hp = 0
	state = DEAD
	dead_t = 0.0
	hook_state = 0
	vel = Vector2(-facing * 120.0, -420.0)
	Game.slowmo(0.3, 700)
	Game.sfx("explode")
	level.cam.shake(0.8)
	level.fx.burst(position, C_PINK, 26, 260.0)
	level.fx.burst(position, Color.WHITE, 14, 180.0)
	level.player_died()


func _update_dead(dt: float) -> void:
	dead_t += dt
	vel.y += GRAV * 0.8 * dt
	position += vel * dt
	tilt += dt * 9.0 * -facing


## Called by level.gd to put Lumi back at a checkpoint with full health.
func respawn(p: Vector2) -> void:
	position = p
	vel = Vector2.ZERO
	state = NORMAL
	hp = MAX_HP
	invuln = 1.2
	hook_state = 0
	hook_target = null
	tilt = 0.0
	safe_pos = p
	ghosts.clear()
	_reset_scarf()
	input_block = 0.3


# ------------------------------------------------------------------ animation
## Leaves an afterimage every `every` seconds (pass a huge value to disable).
func _spawn_ghost(dt: float, every: float) -> void:
	ghost_t -= dt
	if ghost_t <= 0.0:
		ghost_t = every
		ghosts.append({"p": position, "f": facing, "life": 0.28, "tilt": tilt})


## Purely visual: squash-and-stretch easing, body tilt, blinking, afterimages, scarf.
func _anim(dt: float, _inp: Vector2) -> void:
	squash = squash.lerp(Vector2.ONE, 1.0 - exp(-dt * 14.0))
	var want_tilt := 0.0
	match state:
		NORMAL:
			if on_ground:
				want_tilt = clamp(vel.x / 1800.0, -0.12, 0.12)
				run_ph += absf(vel.x) * dt * 0.055
				if absf(vel.x) > 40.0:
					step_t -= dt
					if step_t <= 0.0:
						step_t = 0.24
						level.fx.dust(position + Vector2(-facing * 4, HH), 1)
			else:
				want_tilt = clamp(vel.x / 2200.0, -0.25, 0.25)
		SWING:
			var d := anchor - position
			want_tilt = clamp(d.angle() + PI / 2.0, -1.2, 1.2)
			_spawn_ghost(dt, 0.06 if vel.length() > 500.0 else 99.0)
		DASH, ZIP_ANCHOR, ZIP_TARGET:
			want_tilt = clamp(vel.x / 1500.0, -0.5, 0.5)
	tilt = lerp_angle(tilt, want_tilt, 1.0 - exp(-dt * 12.0))
	blink_t -= dt
	if blink_t < -0.12:
		blink_t = randf_range(2.0, 4.5)
	for g in ghosts:
		g.life -= dt
	ghosts = ghosts.filter(func(g): return g.life > 0.0)
	_scarf_update(dt)


## Scarf physics: Verlet integration (velocity = position - previous position),
## then a few passes pulling each segment back to max 4.2px from its neighbour.
## Cheap, and gives a convincing cloth trail.
func _scarf_update(dt: float) -> void:
	var root := position + Vector2(-facing * 2.0, -7.0 * squash.y)
	if scarf.is_empty():
		_reset_scarf()
	scarf[0] = root
	scarf_prev[0] = root
	var g := Vector2(0, 420.0) * dt * dt
	for i in range(1, scarf.size()):
		var p: Vector2 = scarf[i]
		var v: Vector2 = (p - scarf_prev[i]) * 0.9
		scarf_prev[i] = p
		var flutter := Vector2(sin(anim_t * 11.0 + i * 0.9), cos(anim_t * 7.0 + i)) * 0.12
		scarf[i] = p + v + g + flutter + Vector2(-facing * 0.08, 0)
	for k in 3:
		for i in range(1, scarf.size()):
			var a: Vector2 = scarf[i - 1]
			var b: Vector2 = scarf[i]
			var d := b - a
			var l := d.length()
			if l > 4.2:
				scarf[i] = a + d / l * 4.2


# ------------------------------------------------------------------ drawing
## Draw order (back to front): afterimages, aim marker, chain, scarf, body.
## The body is drawn in a transformed space: origin at the feet, flipped by
## `facing`, tilted and squashed - so _draw_body can always draw facing right.
func _draw() -> void:
	# afterimages
	for g in ghosts:
		var a: float = g.life / 0.28
		var o: Vector2 = g.p - position
		var c := Color(1.0, 0.55, 0.75, 0.45 * a)
		draw_set_transform(o + Vector2(0, HH), g.tilt, Vector2(g.f, 1))
		draw_circle(Vector2(0, -30), 10.0, c)
		draw_colored_polygon(PackedVector2Array([Vector2(-6, -22), Vector2(6, -22), Vector2(8, -9), Vector2(-8, -9)]), c)
		draw_line(Vector2(-2, -10), Vector2(-4, 0), c, 4.0)
		draw_line(Vector2(2, -10), Vector2(4, 0), c, 4.0)
	draw_set_transform(Vector2.ZERO)
	# aim marker
	if state != DEAD and not level.frozen and aim_kind != "" and hook_state == 0:
		var ap := aim_point - position
		var col := Color(0.44, 0.96, 1.0, 0.85) if aim_kind in ["terrain", "ring"] else (Color(1.0, 0.3, 0.43, 0.7) if aim_kind == "enemy" else Color(1, 1, 1, 0.25))
		if aim_kind != "miss":
			var s := 5.0 + sin(anim_t * 10.0)
			draw_polyline(PackedVector2Array([ap + Vector2(0, -s), ap + Vector2(s, 0), ap + Vector2(0, s), ap + Vector2(-s, 0), ap + Vector2(0, -s)]), col, 2.0, true)
		if aim_kind == "enemy":
			draw_arc(ap, 18.0 + sin(anim_t * 12.0) * 2.0, 0, TAU, 24, col, 2.0, true)
	# chain
	if hook_state != 0:
		_draw_chain(hand_pos() - position, hook_pos - position)
	# scarf (world space)
	_draw_scarf()
	var blinking := invuln > 0.0 and state != DASH and state != DEAD and fmod(anim_t, 0.14) < 0.06
	modulate.a = 0.35 if blinking else 1.0
	if state == DEAD:
		modulate.a = max(0.0, 1.0 - dead_t * 1.2)
	draw_set_transform(Vector2(0, HH), tilt, Vector2(facing * squash.x, squash.y) * 1.12)
	_draw_body()
	if hurt_flash > 0.0:
		draw_circle(Vector2(0, -22), 20.0, Color(1, 1, 1, hurt_flash * 2.5))
	draw_set_transform(Vector2.ZERO)


## Chain made of alternating link rectangles plus a claw at the tip.
func _draw_chain(a: Vector2, b: Vector2) -> void:
	var d := b - a
	var l := d.length()
	if l < 1.0:
		return
	var dir := d / l
	draw_line(a, b, DU.INK, 3.6, true)
	draw_line(a, b, Color("8a8fb0"), 1.8, true)
	var n := int(l / 7.0)
	for i in n:
		var p := a + dir * (i * 7.0 + 3.5)
		var rot := dir.angle() + (PI / 2.0 if i % 2 == 0 else 0.0)
		draw_set_transform(p, rot, Vector2.ONE)
		draw_rect(Rect2(-2.5, -1.3, 5, 2.6), Color("c9cde6") if i % 2 == 0 else Color("7a7fa0"))
		draw_set_transform(Vector2.ZERO)
	# claw
	var perp := Vector2(-dir.y, dir.x)
	DU.poly(self, PackedVector2Array([b + dir * 6.0, b - dir * 3.0 + perp * 5.0, b - dir * 1.0, b - dir * 3.0 - perp * 5.0]), C_PINK, 1.2)
	draw_circle(b, 2.0, Color.WHITE)


func _draw_scarf() -> void:
	if scarf.size() < 2:
		return
	var pts := PackedVector2Array()
	for p in scarf:
		pts.append(p - position)
	for i in range(pts.size() - 1):
		var w := lerpf(6.0, 2.6, float(i) / pts.size())
		draw_line(pts[i], pts[i + 1], DU.INK, w + 2.6)
		draw_circle(pts[i + 1], (w + 2.6) * 0.5, DU.INK)
	for i in range(pts.size() - 1):
		var w := lerpf(6.0, 2.6, float(i) / pts.size())
		draw_line(pts[i], pts[i + 1], C_SCARF, w)
		draw_circle(pts[i + 1], w * 0.5, C_SCARF.lightened(0.08 * (i % 2)))


## Aim angle in the body's local (tilted, possibly mirrored) space, so the
## mechanical arm visually points at the cursor/hook.
func _local_aim_angle() -> float:
	var target := mouse_world
	if hook_state != 0:
		target = hook_pos
	var v := (target - hand_pos()).rotated(-tilt)
	if facing < 0:
		v.x = -v.x
	return v.angle()


## Draws Lumi from simple shapes. First picks limb angles for the current pose
## (la/lb = front/back leg, arm_b = back arm), then layers parts back to front.
func _draw_body() -> void:
	# pose
	var la := 0.0
	var lb := 0.0
	var arm_b := 0.3
	var bob := 0.0
	var in_air := not on_ground and state == NORMAL
	if state == NORMAL and on_ground:
		if absf(vel.x) > 30.0:
			la = sin(run_ph) * 0.85
			lb = -la
			arm_b = -la * 0.9 + 0.2
			bob = -absf(cos(run_ph)) * 1.6
		else:
			bob = sin(anim_t * 3.0) * 0.6
			la = 0.08
			lb = -0.08
	elif in_air:
		if vel.y < 0.0:
			la = 0.7
			lb = -0.25
			arm_b = -1.2
		else:
			la = 0.35
			lb = -0.55
			arm_b = -2.0 + sin(anim_t * 14.0) * 0.2
		if wall_dir != 0:
			la = 0.6
			lb = 0.2
	elif state == SWING:
		la = -0.3 + vel.x * 0.0004 * facing
		lb = -0.6
		arm_b = 0.6
	elif state in [DASH, ZIP_ANCHOR, ZIP_TARGET]:
		la = -0.9
		lb = -0.5
		arm_b = -2.4
	elif state == DEAD:
		la = 0.8
		lb = -0.8
	var hip := Vector2(0, -11 + bob)
	# back leg
	var fb := hip + Vector2(-1.5, 0) + Vector2(sin(lb), cos(lb)) * 10.0
	DU.capsule(self, hip + Vector2(-1.5, 0), fb, 4.6, C_LEG.darkened(0.15))
	DU.circ(self, fb + Vector2(1.0, 0.5), 2.8, C_PINK.darkened(0.15), 1.2)
	# back arm (flesh arm)
	var sh_b := Vector2(-3, -20 + bob)
	var hb := sh_b + Vector2(sin(arm_b), cos(arm_b)) * 9.0
	DU.capsule(self, sh_b, hb, 3.6, C_DRESS.darkened(0.12))
	DU.circ(self, hb, 2.0, C_SKIN, 1.0)
	# hair back + side tail
	var sway := sin(anim_t * 4.0) * 2.0 - vel.x * 0.006
	DU.circ(self, Vector2(-1.5, -31 + bob), 12.0, C_HAIR_D)
	var tail := PackedVector2Array([Vector2(-9, -33 + bob), Vector2(-15 - absf(sway), -22 + bob), Vector2(-14 - sway * 1.5, -10 + bob),
			Vector2(-10 - sway, -14 + bob), Vector2(-6, -26 + bob)])
	DU.poly(self, tail, C_HAIR_D, 1.3)
	# front leg
	var ff := hip + Vector2(1.5, 0) + Vector2(sin(la), cos(la)) * 10.0
	DU.capsule(self, hip + Vector2(1.5, 0), ff, 4.6, C_LEG)
	DU.circ(self, ff + Vector2(1.2, 0.5), 3.0, C_PINK, 1.2)
	# body / dress
	var dress := PackedVector2Array([Vector2(-5, -23 + bob), Vector2(5, -23 + bob), Vector2(8.5, -9 + bob), Vector2(-8.5, -9 + bob)])
	DU.poly(self, dress, C_DRESS, 1.4)
	draw_line(Vector2(-8.2, -10.5 + bob), Vector2(8.2, -10.5 + bob), C_PINK, 2.2)
	draw_line(Vector2(0, -22 + bob), Vector2(0, -11 + bob), C_PINK, 1.2)
	# scarf wrap at neck
	DU.capsule(self, Vector2(-5, -22.5 + bob), Vector2(5, -22.5 + bob), 4.5, C_SCARF, 1.2)
	# head
	var hc := Vector2(0.5, -31 + bob)
	DU.circ(self, hc, 9.6, C_SKIN, 1.4)
	# face
	var blink := blink_t < 0.0 or state == DEAD
	for ex in [3.0, 7.6]:
		var e := hc + Vector2(ex - 2.0, 1.2)
		if blink:
			draw_line(e + Vector2(-1.6, 0), e + Vector2(1.6, 0), DU.INK, 1.4)
		elif hurt_flash > 0.0:
			draw_line(e + Vector2(-1.6, -1.4), e + Vector2(1.6, 1.4), DU.INK, 1.3)
			draw_line(e + Vector2(-1.6, 1.4), e + Vector2(1.6, -1.4), DU.INK, 1.3)
		else:
			DU.ellipse(self, e, 1.7, 2.5, C_EYE, 0.8)
			draw_circle(e + Vector2(-0.5, -0.9), 0.8, Color.WHITE)
	draw_circle(hc + Vector2(1.0, 5.0), 1.6, Color(1, 0.5, 0.6, 0.45))
	draw_circle(hc + Vector2(7.5, 5.0), 1.6, Color(1, 0.5, 0.6, 0.45))
	# bangs
	var bangs := PackedVector2Array([hc + Vector2(-10, -1), hc + Vector2(-9, -8), hc + Vector2(-3, -11.5), hc + Vector2(5, -11), hc + Vector2(10, -5),
			hc + Vector2(10.5, 0), hc + Vector2(8, -3), hc + Vector2(6.5, 1), hc + Vector2(4.5, -4), hc + Vector2(2, 0.5),
			hc + Vector2(0, -4), hc + Vector2(-3, 1), hc + Vector2(-5, -3)])
	DU.poly(self, bangs, C_HAIR, 1.3)
	draw_line(hc + Vector2(-5, -8), hc + Vector2(2, -9.5), Color(1, 1, 1, 0.8), 1.4)
	# ahoge
	var ah := hc + Vector2(1, -11)
	draw_polyline(PackedVector2Array([ah, ah + Vector2(3, -5), ah + Vector2(7, -5 + sin(anim_t * 5.0))]), DU.INK, 3.0, true)
	draw_polyline(PackedVector2Array([ah, ah + Vector2(3, -5), ah + Vector2(7, -5 + sin(anim_t * 5.0))]), C_HAIR, 1.6, true)
	# gear pin
	DU.gear(self, hc + Vector2(-6, -8), 2.8, 6, anim_t, Color("ffcf5c"), 0.8)
	# mechanical arm (front, aims at target while grappling)
	var sh := Vector2(5.0, -20 + bob)
	var ang := 1.2
	if hook_state != 0 or state == ZIP_TARGET:
		ang = _local_aim_angle()
	elif state == DASH:
		ang = 2.6
	elif in_air:
		ang = -0.9 if vel.y < 0 else 2.2
	elif state == NORMAL and on_ground and absf(vel.x) > 30.0:
		ang = PI / 2.0 - 0.35 + la * 0.9
	else:
		ang = PI / 2.0 - 0.55 + sin(anim_t * 3.0) * 0.05
	var el := sh + Vector2.from_angle(ang) * 6.0
	var hnd := el + Vector2.from_angle(ang) * 6.5
	DU.capsule(self, sh, el, 5.2, C_METAL, 1.3)
	DU.capsule(self, el, hnd, 4.6, C_METAL.lightened(0.15), 1.3)
	draw_circle(el, 1.6, C_PINK)
	var glow := 0.6 + 0.4 * sin(anim_t * 6.0)
	draw_circle(sh, 2.0, Color(1, 0.55, 0.75, glow))
	var cl := Vector2.from_angle(ang)
	var cp := Vector2(-cl.y, cl.x)
	DU.poly(self, PackedVector2Array([hnd + cp * 2.8, hnd + cl * 4.0, hnd - cp * 2.8, hnd - cl * 1.0]), Color("3d4157"), 1.0)
