extends Node2D
## A playable chapter: tile world, entities, camera, HUD, dialogue, boss arena.
##
## Lifecycle: main.gd creates this node and calls setup(); _ready() then reads
## the ASCII map for the chapter (levels.gd), builds every child node (tiles,
## player, enemies, bullets, camera, HUD...) and plays the opening dialogue.
## From then on _process() is the single game loop: it calls update(dt) on each
## object in a fixed order instead of letting every node run its own _process().
## That keeps the update order predictable and makes "freeze everything during
## dialogue" a single flag (`frozen`).
## Other scripts reach shared systems through their `level` reference
## (level.player, level.fx, level.bullets, level.cam, level.hud ...).

const DU = preload("res://scripts/draw_util.gd")
const Story = preload("res://scripts/story.gd")
const Levels = preload("res://scripts/levels.gd")
const PlayerS = preload("res://scripts/player.gd")
const BulletsS = preload("res://scripts/bullets.gd")
const FXS = preload("res://scripts/fx.gd")
const EnemyS = preload("res://scripts/enemy.gd")
const PickupS = preload("res://scripts/pickup.gd")
const HudS = preload("res://scripts/hud.gd")
const DialogS = preload("res://scripts/dialogue.gd")
const CamS = preload("res://scripts/cam.gd")
const BGS = preload("res://scripts/bg.gd")
const ChunkS = preload("res://scripts/tile_chunk.gd")
const RingsS = preload("res://scripts/rings.gd")
const PauseS = preload("res://scripts/pause.gd")
# Boss script per boss id.
const BOSSES := {
	"kettle": preload("res://scripts/boss_kettle.gd"),
	"vesper": preload("res://scripts/boss_vesper.gd"),
	"noor": preload("res://scripts/boss_noor.gd"),
	"core": preload("res://scripts/boss_core.gd"),
}
# Which boss each chapter has, and its arena in TILE coordinates (x, y, w, h).
# Entering the arena closes the gates and starts the fight.
const BOSS_INFO := {
	"steam": {"boss": "kettle", "arena": Rect2i(151, 19, 38, 21)},
	"garden": {"boss": "vesper", "arena": Rect2i(171, 2, 38, 20)},
	"archive": {"boss": "noor", "arena": Rect2i(13, 2, 38, 20)},
	"heart": {"boss": "core", "arena": Rect2i(69, 6, 38, 20)},
}
# Visual theme and music track per chapter.
const THEME_OF := {"prologue": "town", "steam": "steam", "garden": "garden", "archive": "archive", "heart": "heart"}
const MUSIC_OF := {"prologue": "town", "steam": "steam", "garden": "garden", "archive": "archive", "heart": "final"}
# Per-theme tile edge/highlight colours, decoration colour, and "tier"
# (0-4, how far into the game we are; used to scale difficulty).
const THEME_COL := {
	"town": {"edge": Color("8a5a5a"), "hi": Color("ffe8d8"), "deco": Color("ffcf5c"), "tier": 0},
	"steam": {"edge": Color("2c4a55"), "hi": Color("c7e8ea"), "deco": Color("ff9a5c"), "tier": 1},
	"garden": {"edge": Color("6b4a3e"), "hi": Color("ffe7f3"), "deco": Color("ff8fb8"), "tier": 2},
	"archive": {"edge": Color("1a1840"), "hi": Color("9a90e0"), "deco": Color("f2c14e"), "tier": 3},
	"heart": {"edge": Color("a07890"), "hi": Color("ffffff"), "deco": Color("ff4d6d"), "tier": 4},
}

# Tile size in pixels, and the tile types stored in `grid`.
#   SOLID  - normal ground, grappleable
#   NOGR   - solid but NOT grappleable (striped blocks)
#   ONEWAY - platform you can jump up through and drop down from
#   SPIKE  - hurts on touch
#   GATE   - boss arena door; solid only while gates_closed
const T := 24.0
enum {EMPTY, SOLID, NOGR, ONEWAY, SPIKE, GATE}

var chapter_idx := 0
var chapter := "prologue"
var theme := "town"
var tier := 0
var start_checkpoint := -1
var play_intro := false

# Map size in tiles, and the tiles themselves as a flat array:
# tile (x, y) lives at grid[y * w + x]. A flat byte array is compact and fast.
var w := 0
var h := 0
var grid := PackedByteArray()
# Child systems, created in _build_world() / _ready().
var world: Node2D
var player
var bullets
var fx
var cam
var hud
var dlg
var bg
var rings_node
var pause_layer
var gate_node: Node2D
# Everything parsed from the map. `triggers` are invisible zones that start
# dialogue or show hints the first time Lumi walks into them.
var entities: Array = []
var checkpoints: Array = []
var rings: Array = []
var triggers: Array = []
var start_pos := Vector2.ZERO
var boss_spawn := Vector2.ZERO
var gates_closed := false
var arena := Rect2()
var boss = null
# boss_pre_seen: skip the pre-fight dialogue when retrying after a death.
# frozen: pauses gameplay (dialogue, death fade, boss intro) without pausing the tree.
var boss_state := 0  # 0 none, 1 fighting, 2 defeated
var boss_pre_seen := false
var frozen := false
var current_cp := -1
var ending := false
var _textures := {}


## Called by main.gd before the node enters the tree (so before _ready).
func setup(idx: int, cp: int, intro := false) -> void:
	chapter_idx = idx
	chapter = Game.CHAPTERS[idx]
	theme = THEME_OF[chapter]
	tier = THEME_COL[theme].tier
	start_checkpoint = cp
	play_intro = intro


func _ready() -> void:
	# Pre-load this theme's tile textures once rather than every draw call.
	_textures = {
		"solid": Game.tex("tiles/%s_solid" % theme), "cap": Game.tex("tiles/%s_cap" % theme),
		"nogr": Game.tex("tiles/%s_nogr" % theme), "oneway": Game.tex("tiles/%s_oneway" % theme),
		"spike": Game.tex("tiles/%s_spike" % theme),
	}
	bg = BGS.new()
	bg.level = self
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	_parse_map()
	_build_world()
	var vig := CanvasLayer.new()
	vig.layer = 4
	var vt := TextureRect.new()
	vt.texture = Game.tex("fx/vignette")
	vt.size = Vector2(960, 540)
	vt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.add_child(vt)
	add_child(vig)
	hud = HudS.new()
	hud.level = self
	add_child(hud)
	dlg = DialogS.new()
	add_child(dlg)
	pause_layer = PauseS.new()
	pause_layer.level = self
	add_child(pause_layer)
	# Start at the saved checkpoint if there is one (lighting every lantern up
	# to it), otherwise at the map's "P" marker.
	current_cp = start_checkpoint
	if current_cp >= 0 and current_cp < checkpoints.size():
		for i in current_cp + 1:
			checkpoints[i].lit = true
		player.position = checkpoints[current_cp].position + Vector2(0, -4)
	else:
		player.position = start_pos
	# Debug: --x=<tile> --y=<tile> on the command line spawns Lumi there.
	if Game.debug.has("x"):
		player.position = Vector2(float(Game.debug.x) * T, float(Game.debug.y) * T)
	player.safe_pos = player.position
	cam.snap()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Game.reset_time()
	_start_sequence()


## Intro: optional prologue dialogue, chapter title card, then the chapter's
## opening conversation (skipped when resuming from a checkpoint).
func _start_sequence() -> void:
	frozen = true
	if play_intro:
		await dlg.run(Story.D.intro)
	Game.play_music(MUSIC_OF[chapter])
	hud.chapter_card(Game.CHAPTER_TITLES[chapter_idx])
	await get_tree().create_timer(0.6, false).timeout
	if start_checkpoint < 0 and Story.CHAPTER_START.has(chapter):
		await dlg.run(Story.D[Story.CHAPTER_START[chapter]])
		if chapter == "heart":
			Game.play_music("final")
	frozen = false


# ------------------------------------------------------------------ map
## Turns the ASCII map into the tile grid and spawns objects.
## Map legend:
##   #  solid       X  solid, not grappleable   =  one-way platform
##   ^  spikes      G  boss gate                P  player start
##   o  grapple ring    B  boss spawn           C  checkpoint lantern
##   H  heart       M  memory fragment          E  chapter exit
##   T/D/Y  turret / drone / spinner enemies
##   1-9  story trigger (looked up in story.gd TRIGGERS for this chapter)
func _parse_map() -> void:
	var text: String = Levels.MAPS[chapter]
	text = text.trim_prefix("\n").trim_suffix("\n")
	var lines := text.split("\n")
	h = lines.size()
	w = 0
	for l in lines:
		w = max(w, l.length())
	grid.resize(w * h)
	grid.fill(EMPTY)
	# Memory fragments get their global ids in the order they appear in the map.
	var frag_ids: Array = Story.CHAPTER_FRAGMENTS.get(chapter, [])
	var frag_i := 0
	var trig: Dictionary = Story.TRIGGERS.get(chapter, {})
	for y in h:
		var l: String = lines[y]
		for x in l.length():
			var c := l[x]
			# Centre of this tile in pixels.
			var p := Vector2(x * T + T * 0.5, y * T + T * 0.5)
			match c:
				"#": grid[y * w + x] = SOLID
				"X": grid[y * w + x] = NOGR
				"=": grid[y * w + x] = ONEWAY
				"^": grid[y * w + x] = SPIKE
				"G": grid[y * w + x] = GATE
				"P": start_pos = p + Vector2(0, -3)
				"o": rings.append(p)
				"B": boss_spawn = p
				"C":
					var cp = PickupS.new()
					cp.kind = "checkpoint"
					cp.position = p
					cp.index = checkpoints.size()
					checkpoints.append(cp)
					entities.append(cp)
				"H", "M", "E":
					var pk = PickupS.new()
					pk.kind = {"H": "heart", "M": "fragment", "E": "exit"}[c]
					pk.position = p
					if c == "M":
						pk.index = frag_ids[frag_i] if frag_i < frag_ids.size() else 0
						frag_i += 1
					entities.append(pk)
				"T", "D", "Y":
					var e = EnemyS.new()
					e.kind = {"T": "turret", "D": "drone", "Y": "spinner"}[c]
					e.position = p
					e.home = p
					entities.append(e)
				_:
					# Triggers are a tall column (10 tiles up, 3 down) so they fire
					# no matter how high Lumi jumps or swings past.
					if c >= "1" and c <= "9" and trig.has(c):
						var r := Rect2(x * T - T * 0.5, (y - 10) * T, T * 2.0, T * 13.0)
						triggers.append({"rect": r, "data": trig[c], "fired": false})
	if BOSS_INFO.has(chapter):
		var a: Rect2i = BOSS_INFO[chapter].arena
		arena = Rect2(a.position.x * T, a.position.y * T, a.size.x * T, a.size.y * T)


## Creates all child nodes. Add order is draw order: tiles, gates, rings,
## pickups/enemies, player, bullets, effects.
func _build_world() -> void:
	# Tiles are drawn in 24x24-tile chunks. Each chunk draws once and is then
	# cached by Godot, which is much cheaper than redrawing the whole map.
	var cs := 24
	for cy in range(0, h, cs):
		for cx in range(0, w, cs):
			var ch = ChunkS.new()
			ch.level = self
			ch.r = Rect2i(cx, cy, min(cs, w - cx), min(cs, h - cy))
			world.add_child(ch)
	gate_node = preload("res://scripts/gate_draw.gd").new()
	gate_node.level = self
	world.add_child(gate_node)
	rings_node = RingsS.new()
	rings_node.level = self
	world.add_child(rings_node)
	for e in entities:
		e.level = self
		world.add_child(e)
	player = PlayerS.new()
	player.level = self
	world.add_child(player)
	bullets = BulletsS.new()
	bullets.level = self
	world.add_child(bullets)
	fx = FXS.new()
	fx.level = self
	world.add_child(fx)
	cam = CamS.new()
	cam.level = self
	world.add_child(cam)
	cam.make_current()
	for e in entities:
		if e.has_method("on_level_ready"):
			e.on_level_ready()


# ------------------------------------------------------------------ tile queries
## Tile lookup with safe edges: off the left/right is a wall (keeps Lumi in
## the level), above/below is empty (so she can jump above the top or fall out).
func tile(tx: int, ty: int) -> int:
	if tx < 0 or tx >= w:
		return SOLID
	if ty < 0 or ty >= h:
		return EMPTY
	return grid[ty * w + tx]


func is_solid_t(t: int) -> bool:
	return t == SOLID or t == NOGR or (t == GATE and gates_closed)


func solid_at(p: Vector2) -> bool:
	return is_solid_t(tile(floori(p.x / T), floori(p.y / T)))


## True if any tile under the rectangle is solid. Used for all collision.
## The -0.001 keeps a box that exactly touches a tile edge from counting it.
func rect_solid(r: Rect2) -> bool:
	var x0 := floori(r.position.x / T)
	var x1 := floori((r.end.x - 0.001) / T)
	var y0 := floori(r.position.y / T)
	var y1 := floori((r.end.y - 0.001) / T)
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			if is_solid_t(tile(tx, ty)):
				return true
	return false


## returns the top y of a one-way platform the rect's bottom crosses (only from above), or INF
func oneway_top(r: Rect2, prev_bottom: float) -> float:
	var x0 := floori(r.position.x / T)
	var x1 := floori((r.end.x - 0.001) / T)
	var ty := floori((r.end.y - 0.001) / T)
	for tx in range(x0, x1 + 1):
		if tile(tx, ty) == ONEWAY:
			var top := ty * T
			if prev_bottom <= top + 0.5:
				return top
	return INF


func rect_spike(r: Rect2) -> bool:
	# Shrink 3px on each side so brushing the edge of a spike is forgiving.
	var x0 := floori((r.position.x + 3) / T)
	var x1 := floori((r.end.x - 3.001) / T)
	var y0 := floori(r.position.y / T)
	var y1 := floori((r.end.y - 0.001) / T)
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			if tile(tx, ty) == SPIKE:
				var st := spike_dir(tx, ty)
				# Only the pointy half of the tile hurts.
				var hz := Rect2(tx * T + 2, ty * T + 12, T - 4, 12) if st > 0 else Rect2(tx * T + 2, ty * T, T - 4, 12)
				if hz.intersects(r):
					return true
	return false


## Spikes point away from whatever they're attached to: up if there's ground
## below, down if hanging from a ceiling.
func spike_dir(tx: int, ty: int) -> int:
	if is_solid_t(tile(tx, ty + 1)):
		return 1
	if is_solid_t(tile(tx, ty - 1)):
		return -1
	return 1


## grid raycast; returns {hit, pos, tile, dist, normal}
## This is the "DDA" grid walk: step from tile boundary to tile boundary along
## the ray, so we check exactly the tiles it passes through (never skipping
## one, never checking one twice). Used by the grapple and line-of-sight checks.
## tdx/tdy = ray distance to cross one whole tile; tmx/tmy = distance to the next
## vertical/horizontal tile edge.
func raycast(from: Vector2, dir: Vector2, max_len: float) -> Dictionary:
	var x := floori(from.x / T)
	var y := floori(from.y / T)
	if is_solid_t(tile(x, y)):
		return {"hit": true, "pos": from, "tile": tile(x, y), "dist": 0.0, "normal": -dir}
	var sx := 1 if dir.x > 0 else -1
	var sy := 1 if dir.y > 0 else -1
	var tdx := absf(T / dir.x) if absf(dir.x) > 1e-6 else INF
	var tdy := absf(T / dir.y) if absf(dir.y) > 1e-6 else INF
	var tmx := INF
	var tmy := INF
	if absf(dir.x) > 1e-6:
		tmx = (((x + 1) * T - from.x) / dir.x) if dir.x > 0 else ((from.x - x * T) / -dir.x)
	if absf(dir.y) > 1e-6:
		tmy = (((y + 1) * T - from.y) / dir.y) if dir.y > 0 else ((from.y - y * T) / -dir.y)
	var t := 0.0
	var normal := Vector2.ZERO
	for i in 400:
		if tmx < tmy:
			x += sx
			t = tmx
			tmx += tdx
			normal = Vector2(-sx, 0)
		else:
			y += sy
			t = tmy
			tmy += tdy
			normal = Vector2(0, -sy)
		if t > max_len:
			break
		var tt := tile(x, y)
		if is_solid_t(tt):
			return {"hit": true, "pos": from + dir * t, "tile": tt, "dist": t, "normal": normal}
	return {"hit": false, "pos": from + dir * max_len, "tile": EMPTY, "dist": max_len, "normal": Vector2.ZERO}


## True if nothing solid blocks the straight line from a to b.
func line_clear(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var l := d.length()
	if l < 1.0:
		return true
	return not raycast(a, d / l, l - 2.0).hit


func world_rect() -> Rect2:
	return Rect2(0, 0, w * T, h * T)


# ------------------------------------------------------------------ main loop
## The game loop. dt is capped at 1/30s so a lag spike can't make things
## move far enough to pass through walls.
func _process(delta: float) -> void:
	var dt: float = min(delta, 1.0 / 30.0)
	if not frozen:
		Game.data.time = float(Game.data.time) + delta
		player.update(dt)
		for e in entities:
			e.update(dt)
		if boss != null and is_instance_valid(boss):
			boss.update(dt)
		bullets.update(dt)
		_check_triggers()
		_check_arena()
	fx.update(dt)
	cam.update(dt)
	# Pause works even while frozen, but not during dialogue or a chapter change.
	if Input.is_action_just_pressed("pause") and not dlg.active and not ending:
		pause_layer.open()


## Fires each story trigger once when Lumi first overlaps it.
func _check_triggers() -> void:
	var pr: Rect2 = player.rect()
	for t in triggers:
		if t.fired or not t.rect.intersects(pr):
			continue
		t.fired = true
		var d: Dictionary = t.data
		if d.has("dialog"):
			_trigger_dialog(d)
		elif d.has("hint"):
			hud.hint(d.hint)


func _trigger_dialog(d: Dictionary) -> void:
	frozen = true
	player.freeze_input()
	await dlg.run(Story.D[d.dialog])
	frozen = false
	if d.has("hint"):
		hud.hint(d.hint)


func run_dialog(id: String) -> void:
	frozen = true
	player.freeze_input()
	await dlg.run(Story.D[id])
	frozen = false


# ------------------------------------------------------------------ checkpoints / respawn
## Called by a lantern pickup when touched; saves progress there.
func activate_checkpoint(cp) -> void:
	if current_cp == cp.index:
		return
	current_cp = cp.index
	Game.data.chapter = chapter_idx
	Game.data.checkpoint = cp.index
	Game.save_game()


## Called by the player on death: wait, fade out, respawn, fade back in.
func player_died() -> void:
	Game.data.deaths = int(Game.data.deaths) + 1
	frozen = true
	await get_tree().create_timer(0.9, false).timeout
	await Game.main.fade_out(0.35)
	_respawn()
	await Game.main.fade_in(0.35)
	frozen = false


## Reset the world to the last checkpoint. A boss in progress is removed
## entirely and the arena re-opens; walking back in restarts it (from the
## saved phase, see boss_phase_reached).
func _respawn() -> void:
	bullets.clear_all(false)
	var p := start_pos
	if current_cp >= 0 and current_cp < checkpoints.size():
		p = checkpoints[current_cp].position + Vector2(0, -4)
	player.respawn(p)
	for e in entities:
		if e.has_method("reset"):
			e.reset()
	if boss_state == 1 and boss != null:
		boss.queue_free()
		boss = null
		boss_state = 0
		gates_closed = false
		gate_node.queue_redraw()
		cam.lock = Rect2()
		hud.boss_bar_hide()
		Game.play_music(MUSIC_OF[chapter])
	cam.snap()
	Game.reset_time()


# ------------------------------------------------------------------ boss arena
## Starts the boss fight once Lumi is fully inside the arena (not still in a doorway).
func _check_arena() -> void:
	if boss_state != 0 or arena.size == Vector2.ZERO:
		return
	var p: Vector2 = player.position
	var inner := arena.grow_individual(-T * 1.2, 0, -T * 1.2, 0)
	if inner.has_point(p) and p.y < arena.end.y and p.y > arena.position.y:
		_start_boss()


## Close the gates, lock the camera to the arena, spawn the boss.
func _start_boss() -> void:
	boss_state = 1
	frozen = true
	player.freeze_input()
	gates_closed = true
	gate_node.queue_redraw()
	Game.sfx("door")
	cam.shake(0.4)
	# push the player out of gate tiles if needed
	for i in 30:
		if not rect_solid(player.rect()):
			break
		player.position += (arena.get_center() - player.position).normalized() * 3.0
	cam.lock = arena
	bullets.clear_all(false)
	var info: Dictionary = BOSS_INFO[chapter]
	boss = BOSSES[info.boss].new()
	boss.level = self
	boss.position = boss_spawn
	boss.start_phase = int(Game.data.boss_phase.get(chapter, 0))
	world.add_child(boss)
	world.move_child(boss, player.get_index())
	await get_tree().create_timer(0.7, false).timeout
	if not boss_pre_seen:
		boss_pre_seen = true
		await dlg.run(Story.D[info.boss + "_pre"])
	Game.play_music("boss" if info.boss != "core" else "final")
	hud.boss_bar_show(boss)
	frozen = false
	boss.begin()


## Bosses call this on each phase change; dying later resumes from that phase
## so players don't have to replay the whole fight.
func boss_phase_reached(p: int) -> void:
	Game.data.boss_phase[chapter] = p
	Game.save_game()


## Boss beaten: clear bullets, let the moment breathe, play the closing
## dialogue, then move on.
func boss_defeated() -> void:
	boss_state = 2
	bullets.clear_all(true)
	hud.boss_bar_hide()
	# Lock input and make Lumi invulnerable while the explosion plays out.
	Game.data.boss_phase.erase(chapter)
	player.input_block = 3.0
	player.invuln = 4.0
	Game.play_music("")
	await get_tree().create_timer(2.2, false).timeout
	frozen = true
	var info: Dictionary = BOSS_INFO[chapter]
	if info.boss == "core":
		await Game.main.flash_white(1.5)
		await dlg.run(Story.D.core_post)
		complete_chapter()
		return
	await dlg.run(Story.D[info.boss + "_post"])
	if is_instance_valid(boss):
		boss.queue_free()
	complete_chapter()


## Saves progress and loads the next chapter (or the ending after the last one).
func complete_chapter() -> void:
	if ending:
		return
	ending = true
	frozen = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.data.chapter = chapter_idx + 1
	Game.data.checkpoint = -1
	Game.data["max_chapter"] = max(int(Game.data.get("max_chapter", 0)), min(chapter_idx + 1, Game.CHAPTERS.size() - 1))
	Game.save_game()
	if chapter_idx + 1 >= Game.CHAPTERS.size():
		Game.main.goto_ending()
	else:
		Game.main.start_chapter(chapter_idx + 1, -1)


# ------------------------------------------------------------------ tile drawing (called by chunks)
## Called by each tile_chunk.gd node to draw its rectangle of tiles.
## Draws only edges facing empty space, so connected blocks look like one shape.
func draw_tiles(ci: CanvasItem, r: Rect2i) -> void:
	var tc: Dictionary = THEME_COL[theme]
	var edge: Color = tc.edge
	var rnd := RandomNumberGenerator.new()
	for ty in range(r.position.y, r.end.y):
		for tx in range(r.position.x, r.end.x):
			var t := tile(tx, ty)
			var x := tx * T
			var y := ty * T
			match t:
				SOLID, NOGR:
					# Pick one of 4 texture variants from the tile position, so the
					# pattern looks random but is the same every redraw.
					var v := (tx * 7 + ty * 13) % 4
					if t == SOLID:
						ci.draw_texture_rect_region(_textures.solid, Rect2(x, y, T, T), Rect2(v * 48, 0, 48, 48))
					else:
						ci.draw_texture_rect(_textures.nogr, Rect2(x, y, T, T), false)
					var up := is_solid_t(tile(tx, ty - 1))
					var dn := is_solid_t(tile(tx, ty + 1))
					var lf := is_solid_t(tile(tx - 1, ty))
					var rt := is_solid_t(tile(tx + 1, ty))
					if not dn:
						ci.draw_rect(Rect2(x, y + T - 3, T, 3), edge)
					if not lf:
						ci.draw_rect(Rect2(x, y, 2, T), edge)
					if not rt:
						ci.draw_rect(Rect2(x + T - 2, y, 2, T), edge)
					if not up:
						if t == SOLID:
							ci.draw_texture_rect_region(_textures.cap, Rect2(x, y - 6, T, 15), Rect2(((tx * 3) % 2) * 48, 0, 48, 30))
						else:
							ci.draw_rect(Rect2(x, y, T, 2), Color(1, 1, 1, 0.25))
				ONEWAY:
					ci.draw_texture_rect(_textures.oneway, Rect2(x, y, T, 10), false)
				SPIKE:
					if spike_dir(tx, ty) > 0:
						ci.draw_texture_rect(_textures.spike, Rect2(x, y, T, T), false)
					else:
						ci.draw_set_transform(Vector2(x, y + T), 0, Vector2(1, -1))
						ci.draw_texture_rect(_textures.spike, Rect2(0, 0, T, T), false)
						ci.draw_set_transform(Vector2.ZERO)
				EMPTY:
					# decorations on top of exposed ground
					if is_solid_t(tile(tx, ty + 1)) and tile(tx, ty + 1) == SOLID:
						# Seed from the tile position so decorations stay put on redraw.
						rnd.seed = tx * 92821 + ty * 7919
						if rnd.randf() < 0.22:
							_draw_deco(ci, Vector2(x + T * 0.5, y + T), rnd, tc.deco)


## Small per-theme props (lamps, plants, gears, flowers, books, crystals).
func _draw_deco(ci: CanvasItem, p: Vector2, rnd: RandomNumberGenerator, _col: Color) -> void:
	var k := rnd.randi() % 3
	match theme:
		"town":
			if k == 0:
				ci.draw_line(p + Vector2(0, -4), p + Vector2(0, -30), Color("5b4a7a"), 2.0)
				ci.draw_circle(p + Vector2(0, -32), 4.0, Color("ffcf5c"))
				ci.draw_texture_rect(Game.tex("fx/light"), Rect2(p + Vector2(-18, -50), Vector2(36, 36)), false, Color(1, 0.85, 0.5, 0.5))
			else:
				for i in 3:
					ci.draw_circle(p + Vector2(-5 + i * 5, -3 - (i % 2) * 2), 3.0, Color("9fd49a"))
				if k == 1:
					ci.draw_circle(p + Vector2(0, -7), 2.2, Color("ff8fb8"))
		"steam":
			if k == 0:
				ci.draw_rect(Rect2(p + Vector2(-4, -26), Vector2(8, 26)), Color("4b7480"))
				ci.draw_rect(Rect2(p + Vector2(-7, -28), Vector2(14, 5)), Color("e3b26a"))
			elif k == 1:
				DU.gear(ci, p + Vector2(0, -8), 7.0, 8, rnd.randf() * TAU, Color("c08a4a"), 1.0)
		"garden":
			var c: Color = [Color("ff8fb8"), Color("ffe07a"), Color("c9a8ff")][k]
			ci.draw_line(p, p + Vector2(0, -12), Color("4fb36a"), 1.5)
			for i in 5:
				var a := i * TAU / 5.0
				ci.draw_circle(p + Vector2(0, -13) + Vector2(cos(a), sin(a)) * 3.0, 2.4, c)
			ci.draw_circle(p + Vector2(0, -13), 1.6, Color("fff6c0"))
		"archive":
			if k == 0:
				ci.draw_rect(Rect2(p + Vector2(-2, -12), Vector2(4, 12)), Color("f3ead8"))
				ci.draw_circle(p + Vector2(0, -15), 2.5, Color("ffcf5c"))
				ci.draw_texture_rect(Game.tex("fx/light"), Rect2(p + Vector2(-16, -31), Vector2(32, 32)), false, Color(1, 0.8, 0.4, 0.45))
			elif k == 1:
				for i in 3:
					ci.draw_rect(Rect2(p + Vector2(-8 + i, -5 - i * 4), Vector2(16, 4)), [Color("e86a7a"), Color("6fb0e8"), Color("8ad1a0")][i])
		"heart":
			if k != 2:
				DU.poly(ci, PackedVector2Array([p + Vector2(-4, 0), p + Vector2(0, -16 - k * 6), p + Vector2(4, 0)]), Color("ffd0dc"), 1.0, Color("c97a93"))
