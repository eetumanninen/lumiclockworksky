extends Node
## Global singleton: input map, audio, save data, settings, hitstop/slow-mo, fonts.
##
## Registered as an autoload in project.godot, so it exists before any scene
## and every script can use it as `Game`. It owns things that must survive
## scene changes: settings, save data, music players, and global time effects.
## PROCESS_MODE_ALWAYS keeps it running while the game is paused.

const SAVE_PATH := "user://lumi_save.json"
const TILE := 24.0
# Internal chapter ids (in play order) and their on-screen titles.
const CHAPTERS := ["prologue", "steam", "garden", "archive", "heart"]
const CHAPTER_TITLES := ["Prologue — Lower Town", "Chapter 1 — The Steamworks", "Chapter 2 — Sky Garden",
		"Chapter 3 — The Silent Archive", "Final Chapter — Heart of Halcyon"]

# `data` = progress (saved). `settings` = player options (also saved).
# boss_phase remembers the phase reached per chapter so a retry resumes there.
var data := {"chapter": 0, "checkpoint": -1, "fragments": [], "deaths": 0, "time": 0.0, "cleared": false, "boss_phase": {}}
var settings := {"music": 0.75, "sfx": 0.85, "voice": 0.9, "invincible": false, "game_speed": 1.0, "shake": 1.0, "fullscreen": false}

var main: Node = null
## debug options from command-line user args (after "--"): --shot=path --at=sec --nodialog --boss --x=tiles --y=tiles
var debug := {}
var font_body: Font
var font_bold: Font
var font_title: Font

# Audio players are created once and reused (a "pool"), which avoids
# creating nodes every time a sound plays.
#   _music: two players so tracks can crossfade.
#   _sfx_pool: 20 players used round-robin; _sfx_last throttles repeats.
#   _cache: loaded resources by path, so each file loads only once.
var _music := []
var _music_idx := 0
var current_music := ""
var _sfx_pool := []
var _sfx_next := 0
var _sfx_last := {}
var _voice_players := []
var _voice_idx := 0
var _cache := {}

# End times (in ms) for hitstop and slow-motion effects.
var _hitstop_end := 0
var _slowmo_end := 0
var _slowmo_scale := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Parse "-- --key=value --flag" command-line args into `debug`.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=")
			debug[kv[0]] = kv[1]
		elif a.begins_with("--"):
			debug[a.substr(2)] = true
	_setup_input()
	_setup_audio()
	if debug.has("drive") and ResourceLoader.exists("res://tests/drive.gd"):
		add_child(load("res://tests/drive.gd").new())
	font_body = load("res://assets/fonts/MPLUSRounded1c-Medium.ttf")
	font_bold = load("res://assets/fonts/MPLUSRounded1c-Bold.ttf")
	font_title = load("res://assets/fonts/Fredoka.ttf")
	load_game()
	apply_settings()


# ------------------------------------------------------------------ input
## Creates an input action from scratch. Doing it in code (instead of the
## project settings) keeps all bindings in one readable place.
func _act(action: String, keys: Array, mouse: Array = []) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, 0.2)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in mouse:
		var m := InputEventMouseButton.new()
		m.button_index = b
		InputMap.action_add_event(action, m)
	# gamepad extras (bonus)
	var pad := {"jump": JOY_BUTTON_A, "dash": JOY_BUTTON_RIGHT_SHOULDER, "burst": JOY_BUTTON_Y,
			"interact": JOY_BUTTON_X, "pause": JOY_BUTTON_START, "advance": JOY_BUTTON_A}
	if pad.has(action):
		var j := InputEventJoypadButton.new()
		j.button_index = pad[action]
		InputMap.action_add_event(action, j)


func _setup_input() -> void:
	_act("left", [KEY_A, KEY_LEFT])
	_act("right", [KEY_D, KEY_RIGHT])
	_act("up", [KEY_W, KEY_UP])
	_act("down", [KEY_S, KEY_DOWN])
	_act("jump", [KEY_SPACE])
	_act("dash", [KEY_SHIFT], [MOUSE_BUTTON_RIGHT])
	_act("grapple", [], [MOUSE_BUTTON_LEFT])
	_act("burst", [KEY_Q, KEY_F], [MOUSE_BUTTON_MIDDLE])
	_act("interact", [KEY_E])
	_act("pause", [KEY_ESCAPE, KEY_P])
	_act("advance", [KEY_SPACE, KEY_ENTER, KEY_E, KEY_Z, KEY_KP_ENTER], [MOUSE_BUTTON_LEFT])
	_act("skip", [KEY_TAB])
	_act("ui_up2", [KEY_W, KEY_UP])
	_act("ui_down2", [KEY_S, KEY_DOWN])
	_act("ui_left2", [KEY_A, KEY_LEFT])
	_act("ui_right2", [KEY_D, KEY_RIGHT])
	_act("ui_ok2", [KEY_SPACE, KEY_ENTER, KEY_E, KEY_Z, KEY_KP_ENTER])
	_act("ui_back2", [KEY_ESCAPE, KEY_X, KEY_BACKSPACE])


# ------------------------------------------------------------------ audio
func _setup_audio() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_music.append(p)
	for i in 20:
		var s := AudioStreamPlayer.new()
		s.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(s)
		_sfx_pool.append(s)
	for i in 3:
		var v := AudioStreamPlayer.new()
		v.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(v)
		_voice_players.append(v)


## Load-once cache for any resource.
func res(path: String) -> Resource:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


## Shortcut: Game.tex("fx/light") -> res://assets/fx/light.png
func tex(path: String) -> Texture2D:
	return res("res://assets/" + path + ".png") as Texture2D


## Crossfades from the current track to `track` ("" = fade to silence).
func play_music(track: String, fade := 1.2) -> void:
	if track == current_music:
		return
	current_music = track
	var old: AudioStreamPlayer = _music[_music_idx]
	_music_idx = 1 - _music_idx
	var nu: AudioStreamPlayer = _music[_music_idx]
	var t := create_tween().set_parallel(true)
	t.tween_property(old, "volume_db", -60.0, fade)
	t.chain().tween_callback(old.stop)
	if track == "":
		return
	var st: AudioStreamOggVorbis = res("res://assets/music/%s.ogg" % track)
	st.loop = true
	nu.stream = st
	nu.volume_db = -50.0
	nu.play()
	var t2 := create_tween()
	t2.tween_property(nu, "volume_db", _db(settings.music), fade)


## Converts a 0-1 volume slider value to decibels (0 would be -infinity dB).
func _db(v: float) -> float:
	return linear_to_db(max(v, 0.0001))


## Plays a sound effect with a small random pitch variation so repeated
## sounds don't feel robotic. The same sound can't restart within 35 ms,
## which stops 50 bullets firing at once from becoming one deafening blast.
func sfx(sound: String, vol := 0.0, pitch := 1.0, rand := 0.06) -> void:
	var now := Time.get_ticks_msec()
	if _sfx_last.get(sound, -1000) > now - 35:
		return
	_sfx_last[sound] = now
	var p: AudioStreamPlayer = _sfx_pool[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_pool.size()
	p.stream = res("res://assets/sfx/%s.ogg" % sound)
	p.volume_db = _db(settings.sfx) + vol
	p.pitch_scale = pitch * randf_range(1.0 - rand, 1.0 + rand)
	p.play()


## Plays one random syllable of a character's "babble" voice (8 per character).
func voice(who: String) -> void:
	if who == "":
		return
	var p: AudioStreamPlayer = _voice_players[_voice_idx]
	_voice_idx = (_voice_idx + 1) % _voice_players.size()
	p.stream = res("res://assets/voice/%s_%d.ogg" % [who, randi() % 8])
	p.volume_db = _db(settings.voice) - 2.0
	p.pitch_scale = randf_range(0.94, 1.08)
	p.play()


func apply_settings() -> void:
	for p in _music:
		if p.playing:
			p.volume_db = _db(settings.music)
	if settings.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


# ------------------------------------------------------------------ time effects
## Hitstop: near-freeze the game for a few milliseconds on impact. It makes
## hits feel heavy. Multiple calls extend it rather than stacking.
func hitstop(ms: int) -> void:
	_hitstop_end = max(_hitstop_end, Time.get_ticks_msec() + ms)


## Slow motion for `ms` milliseconds (scale 0.35 = 35% speed).
func slowmo(scale: float, ms: int) -> void:
	_slowmo_scale = scale
	_slowmo_end = Time.get_ticks_msec() + ms


# Debug: count real time for --quit=<sec> and --shot=<path> --at=<sec,sec...>
# (auto screenshots), used for automated testing.
var _dbg_t := 0.0
var _dbg_shots := 0


func _process(_d: float) -> void:
	if debug.has("quit"):
		_dbg_t += _d / maxf(Engine.time_scale, 0.01)
		if _dbg_t >= float(debug.quit):
			get_tree().quit()
	if debug.has("shot"):
		_dbg_t += _d / maxf(Engine.time_scale, 0.01)
		var ats: PackedStringArray = String(debug.get("at", "3")).split(",")
		if _dbg_shots < ats.size() and _dbg_t >= float(ats[_dbg_shots]):
			var img := get_viewport().get_texture().get_image()
			img.save_png(String(debug.shot).replace(".png", "_%d.png" % _dbg_shots))
			_dbg_shots += 1
			if _dbg_shots >= ats.size():
				get_tree().quit()
	# Every frame, decide the global game speed: user setting x hitstop/slow-mo.
	# Engine.time_scale slows everything that uses delta (physics, tweens, timers).
	var now := Time.get_ticks_msec()
	var ts: float = settings.game_speed
	if now < _hitstop_end:
		ts = 0.03
	elif now < _slowmo_end:
		ts *= _slowmo_scale
	Engine.time_scale = ts


func reset_time() -> void:
	_hitstop_end = 0
	_slowmo_end = 0
	Engine.time_scale = settings.game_speed


# ------------------------------------------------------------------ save
func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"data": data, "settings": settings}))


## Merges the saved file over the defaults, so saves from older versions that
## are missing newer keys still load. JSON stores numbers as floats, so a few
## values are converted back to int.
func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var j = JSON.parse_string(f.get_as_text())
	if typeof(j) != TYPE_DICTIONARY:
		return
	if j.has("data"):
		for k in j.data:
			data[k] = j.data[k]
	if j.has("settings"):
		for k in j.settings:
			settings[k] = j.settings[k]
	data.chapter = int(data.chapter)
	data.checkpoint = int(data.checkpoint)


## A "real" save exists once the player has gotten past the very start.
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) and (data.chapter > 0 or data.checkpoint >= 0)


## Keeps the "cleared" flag so Chapter Select stays unlocked after beating the game.
func new_game() -> void:
	data = {"chapter": 0, "checkpoint": -1, "fragments": [], "deaths": 0, "time": 0.0, "cleared": data.get("cleared", false), "boss_phase": {}}
	save_game()


## Returns false if this fragment was already collected.
func add_fragment(id: int) -> bool:
	if id in data.fragments:
		return false
	data.fragments.append(id)
	save_game()
	return true


func has_fragment(id: int) -> bool:
	for f in data.fragments:
		if int(f) == id:
			return true
	return false


## Creates a styled Label (font, size, colour, outline) in one call.
func make_label(text: String, size: int, color := Color.WHITE, bold := true, outline := 6, outline_col := Color(0.12, 0.08, 0.22)) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font_bold if bold else font_body
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = outline_col
	l.label_settings = ls
	return l
