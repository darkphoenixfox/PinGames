## D-874: the jukebox: every song in the bundle, grouped by game, played on a
## turntable (scripts/tools/gen_turntable.py). The record's label is the
## game's logo; going to another game's song, the record goes back into its
## sleeve and the next game's sleeve (its backglass on the cover) brings the
## next record out.
## Flippers: choose (held: keep going), the songs and then (D-876) the
## player's keys under them: PREVIOUS, PLAY / PAUSE, NEXT, STOP, RANDOM,
## REPEAT. LAUNCH: play the song chosen (or pause the one playing), or use the
## key chosen. START: play / pause. EXIT: back to the game picker. The keys
## can be touched or clicked too.
extends "res://shell/modes/mode.gd"

const TURNTABLE := "res://assets/models/shell/turntable.glb"
const VINYL := "res://assets/textures/shell/vinyl.png"
const RECORD_SHADER := preload("res://shell/shaders/record.gdshader")
const SLEEVE_SHADER := preload("res://shell/shaders/sleeve.gdshader")
const Visualizer = preload("res://shell/visualizer.gd")
const TransportKey = preload("res://shell/transport_key.gd")
const KEYS := ["prev", "play", "next", "stop", "random", "repeat"]   # D-876
const KEY_NAMES := {"prev": "JUKEBOX_KEY_PREV", "play": "JUKEBOX_KEY_PLAY", "pause": "JUKEBOX_KEY_PAUSE",
	"next": "JUKEBOX_KEY_NEXT", "stop": "JUKEBOX_KEY_STOP", "random": "JUKEBOX_KEY_RANDOM", "repeat": "JUKEBOX_KEY_REPEAT"}
const RESTART_AFTER := 3.0     # PREVIOUS this far into a song starts it again (before: the song before)
const TAP_MAX_MS := 900

const RECORD_R := 1.5          # the record's radius (the platter's is 1.62)
const RECORD_T := 0.02         # its thickness
const LABEL_R := 0.19          # the label, of the record's width (the vinyl art's blue disc is 0.18)
const SPIN := 33.333 / 60.0 * TAU   # rad/s at 33 1/3
const GROOVE := Vector2(1.42, 0.78) # the needle's radius at a song's start and end
const SLEEVE := 3.25           # the sleeve's side
const HOVER := 0.9             # how high over the platter a record changes sleeves
const SLEEVE_OFF := 16.0       # how far left a sleeve waits, out of sight
const REPEAT_WAIT := 0.4       # a flipper held: the first repeat, then every REPEAT_EVERY s
const REPEAT_EVERY := 0.09

## Songs by others (credited on screen as well as in the credits).
const BY := {"legends.ogg": "KLY", "dead_ship_attract.ogg": "YD"}

var _groups: Array = []        # {id, title, logo, color, art (Texture2D or null), tracks: [[path, key]]}
var _rows: Array = []          # [group, track] (track -1: the group's heading)
var _sel := 1
var _playing := -1             # the row playing (or paused), -1 none
var _want := -1                # the row asked for while the record was moving
var _busy := false             # a record or the arm is moving
var _spin := 0.0               # the record's speed now (rad/s)
var _arm_play := 0.0           # the tonearm's turn: at a song's start ...
var _arm_end := 0.0            # ... and end
var _arm_drop := 0.0           # its tilt down onto the record
var _arm_t := 0.0              # 0 at rest, 1 on the record (eased)
var _arm_k := 0.0              # the song's progress (where the needle is)
var _on_platter := false
var _press_ms := {}
var _repeat_t := 0.0

var _deck: Node3D
var _arm: Node3D
var _stylus: Node3D
var _led_mat: BaseMaterial3D
var _record: Node3D
var _record_mat: ShaderMaterial
var _sleeve: Node3D
var _sleeve_mat: ShaderMaterial
var _rest_y := 0.0             # the record's height on the platter
var _centre := Vector3.ZERO    # the platter's centre
var _camera: Camera3D

var _list: Control
var _list_box: Control
var _row_nodes: Array = []
var _cursor: ColorRect
var _scroll := 0.0
var _now_title: Label
var _now_song: Label
var _now_by: Label
var _now_time: Label
var _bar_fill: ColorRect
var _bar: Control
var _bg: Control
var _viz: Control
var _keys: Array = []          # D-876: the player's keys (TransportKey), KEYS' order
var _key_focus := -1           # the key the cursor is on; -1: it is in the songs
var _random := false
var _repeat := false


func allows_operator_combo() -> bool:
	return true


func enter() -> void:
	portrait_only = false   # lays itself out for the TABLE's shape (as the picker, D-255)
	Screens.show_single_dmd(false)
	if not Screens.table_shape_changed.is_connected(_on_shape):
		Screens.table_shape_changed.connect(_on_shape)
	_collect()
	_build_3d()
	_build_ui()
	# A song of ours already playing (the screen changed shape): back on the record.
	var now := Audio.current_music()
	for i in _rows.size():
		var row: Array = _rows[i]
		if int(row[1]) >= 0 and _track(i)[0] == now:
			_playing = i
			_sel = i
			_load_record(int(row[0]))
			_record.position = _on_platter_pos()
			_record.visible = true
			_on_platter = true
			_arm_t = 1.0
	if _playing < 0:
		Audio.stop_music(0.8)
	_refresh()


# --- the songs ---------------------------------------------------------------------

func _collect() -> void:
	_groups.clear()
	_groups.append({"id": "", "title": tr("JUKEBOX_MAIN"), "logo": load(UI.SHELL_LOGO), "color": UI.YELLOW, "art": null,
		"tracks": [[Audio.MUSIC_PICKER, "JB_MAIN_START_MENU"], [Audio.MUSIC_MAIN, "JB_MAIN_LEGENDS"]]})
	for id in Registry.ids():
		var info := Registry.info(id)
		var tracks: Array = info.get("music", []).filter(func(t): return ResourceLoader.exists(str(t[0])))
		if tracks.is_empty():
			continue
		_groups.append({"id": id, "title": tr(info.title_key), "logo": load(info.logo) if info.has("logo") else null,
			"color": info.get("color", UI.CYAN), "art": Registry.backglass_art(id), "tracks": tracks})
	_rows.clear()
	for g in _groups.size():
		_rows.append([g, -1])
		for t in (_groups[g].tracks as Array).size():
			_rows.append([g, t])


## Every song the jukebox offers (the tests check none is missing).
static func all_tracks() -> Array:
	var out: Array = [Audio.MUSIC_PICKER, Audio.MUSIC_MAIN]
	for id in Registry.ids():
		for t in Registry.info(id).get("music", []):
			out.append(str(t[0]))
	return out


func _track(row: int) -> Array:
	var r: Array = _rows[row]
	return _groups[int(r[0])].tracks[int(r[1])]


# --- the turntable ---------------------------------------------------------------

func _build_3d() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	# D-875: the canvas under layer 0 (the visualizer, over a dark fill) is the background.
	env.environment.background_mode = Environment.BG_CANVAS
	env.environment.background_canvas_max_layer = -1
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.52, 0.6)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.glow_enabled = false
	env.environment.glow_hdr_threshold = 1.2
	add_table(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58, -28, 0)
	key.light_energy = 1.5
	key.shadow_enabled = true
	add_table(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-25, 150, 0)
	rim.light_energy = 0.7
	add_table(rim)
	var spot := OmniLight3D.new()   # a warm glow over the record
	spot.position = Vector3(-0.5, 4.0, 1.0)
	spot.omni_range = 9.0
	spot.light_energy = 1.2
	spot.light_color = Color(1.0, 0.9, 0.75)
	add_table(spot)

	_deck = (load(TURNTABLE) as PackedScene).instantiate()
	add_table(_deck)
	_arm = _deck.find_child("tonearm", true, false) as Node3D
	_stylus = _deck.find_child("stylus", true, false) as Node3D
	var mark := _deck.find_child("record", true, false) as Node3D
	var led := _deck.find_child("led", true, false)
	for m in ([led] if led is MeshInstance3D else []) + (led.find_children("*", "MeshInstance3D", true, false) if led else []):
		var mi := m as MeshInstance3D
		var lm := mi.get_active_material(0)
		if lm is BaseMaterial3D:
			_led_mat = (lm as BaseMaterial3D).duplicate()
			_led_mat.emission_enabled = true
			_led_mat.emission = Color(1.0, 0.15, 0.08)
			mi.set_surface_override_material(0, _led_mat)
	_centre = mark.global_position
	_rest_y = _centre.y + RECORD_T * 0.5

	# The record: a thin black edge, and its face (the vinyl art).
	_record = Node3D.new()
	add_table(_record)
	var edge := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RECORD_R * 0.985
	cm.bottom_radius = RECORD_R * 0.985
	cm.height = RECORD_T
	cm.radial_segments = 64
	cm.rings = 1
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.03, 0.03, 0.035)
	black.roughness = 0.35
	cm.material = black
	edge.mesh = cm
	_record.add_child(edge)
	var face := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * RECORD_R * 2.0
	_record_mat = ShaderMaterial.new()
	_record_mat.shader = RECORD_SHADER
	_record_mat.set_shader_parameter("vinyl", load(VINYL))
	_record_mat.set_shader_parameter("label_r", LABEL_R)
	pm.material = _record_mat
	face.mesh = pm
	face.position.y = RECORD_T * 0.5 + 0.002
	_record.add_child(face)
	_record.visible = false

	# The sleeve: a flat dark box, its cover on top; the record comes out of its right side.
	_sleeve = Node3D.new()
	add_table(_sleeve)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(SLEEVE, 0.07, SLEEVE)
	var card := StandardMaterial3D.new()
	card.albedo_color = Color(0.08, 0.08, 0.1)
	card.roughness = 0.8
	bm.material = card
	body.mesh = bm
	_sleeve.add_child(body)
	var cover := MeshInstance3D.new()
	var cp := PlaneMesh.new()
	cp.size = Vector2.ONE * SLEEVE
	_sleeve_mat = ShaderMaterial.new()
	_sleeve_mat.shader = SLEEVE_SHADER
	cp.material = _sleeve_mat
	cover.mesh = cp
	cover.position.y = 0.036
	_sleeve.add_child(cover)
	_sleeve.position = _sleeve_out()

	_camera = Camera3D.new()
	_camera.fov = 32.0
	add_table(_camera)
	_camera.current = true
	_measure_arm()


## Where the needle goes: the tonearm's turns that put it at the start and
## the end of the grooves, and its tilt down onto the record (found by trying:
## the model says where the stylus is, not which way the arm swings).
func _measure_arm() -> void:
	var r0 := _needle_r(0.0)
	var dir := -1.0 if _needle_r(-0.05) < r0 else 1.0
	_arm_play = _turn_for(GROOVE.x, dir)
	_arm_end = _turn_for(GROOVE.y, dir)
	# The tilt: as far as brings the needle down to the record's top.
	_arm.rotation.y = _arm_play
	var top := _rest_y + RECORD_T * 0.5 + 0.005
	var y0 := _stylus_pos().y
	_arm.rotation.x = 0.05
	var sgn := 1.0 if _stylus_pos().y < y0 else -1.0
	_arm.rotation.x = 0.0
	var lo := 0.0
	var hi := 0.4
	for i in 30:
		var mid := (lo + hi) * 0.5
		_arm.rotation.x = mid * sgn
		if _stylus_pos().y > top:
			lo = mid
		else:
			hi = mid
	_arm_drop = lo * sgn
	_arm.rotation = Vector3.ZERO


func _stylus_pos() -> Vector3:
	return _stylus.global_position


func _needle_r(turn: float) -> float:
	_arm.rotation.y = turn
	var p := _stylus_pos()
	_arm.rotation.y = 0.0
	return Vector2(p.x - _centre.x, p.z - _centre.z).length()


func _turn_for(radius: float, dir: float) -> float:
	var t := 0.0
	for i in 400:   # out from the rest to the first place the needle is that far in
		t += dir * 0.005
		if _needle_r(t) <= radius:
			return t
	return t


func _on_platter_pos() -> Vector3:
	return Vector3(_centre.x, _rest_y, _centre.z)


func _sleeve_out() -> Vector3:
	return Vector3(_centre.x - SLEEVE_OFF, _rest_y + HOVER, _centre.z)


func _load_record(g: int) -> void:
	var grp: Dictionary = _groups[g]
	var accent: Color = grp.color
	_record_mat.set_shader_parameter("label_color", accent.darkened(0.78))
	_record_mat.set_shader_parameter("ring_color", accent)
	var logo: Texture2D = grp.logo
	_record_mat.set_shader_parameter("logo", logo)
	_record_mat.set_shader_parameter("logo_half", _fit(logo, LABEL_R * 0.86))
	var art: Texture2D = grp.art
	_sleeve_mat.set_shader_parameter("has_art", art != null)
	if art != null:
		_sleeve_mat.set_shader_parameter("art", art)
		var a := float(art.get_width()) / maxf(1.0, art.get_height())
		_sleeve_mat.set_shader_parameter("art_scale", Vector2(1.0 / a, 1.0) if a > 1.0 else Vector2(1.0, a))
	_sleeve_mat.set_shader_parameter("logo", logo)
	_sleeve_mat.set_shader_parameter("logo_half", _fit(logo, 0.42))
	_sleeve_mat.set_shader_parameter("bg_color", accent.darkened(0.85))
	_record.set_meta("group", g)


## Half the size of `tex` fitted inside a circle of radius `r` (UV), keeping its shape.
func _fit(tex: Texture2D, r: float) -> Vector2:
	if tex == null:
		return Vector2(0.001, 0.001)
	var a := float(tex.get_width()) / maxf(1.0, tex.get_height())
	var hy := r / sqrt(a * a + 1.0)
	return Vector2(hy * a, hy)


# --- playing -------------------------------------------------------------------

func _choose(row: int) -> void:
	if int(_rows[row][1]) < 0:
		return
	if row == _playing and not _busy:   # the one playing: pause, or play on
		var paused := not Audio.music_paused()
		Audio.pause_music(paused)
		Audio.sfx("select")
		_refresh()
		return
	if _busy:
		_want = row
		return
	Audio.sfx("select")
	_play_row(row)


func _play_row(row: int) -> void:
	_busy = true
	_want = -1
	var g := int(_rows[row][0])
	var tw := create_tween()
	if _playing >= 0:
		Audio.stop_music(0.4)
	_playing = row
	_refresh()
	if _on_platter:
		tw.tween_property(self, "_arm_t", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	var same := _on_platter and int(_record.get_meta("group", -1)) == g
	if not same:
		if _on_platter:   # the record up, its sleeve over it, and away
			tw.tween_callback(func(): _on_platter = false)
			tw.tween_property(_record, "position:y", _rest_y + HOVER, 0.45).set_trans(Tween.TRANS_SINE)
			tw.tween_property(_sleeve, "position", _sleeve_hover(), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func(): _record.visible = false)
			tw.tween_property(_sleeve, "position", _sleeve_out(), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		# The next game's sleeve, its record inside; it comes in, and slides away from the record.
		tw.tween_callback(func():
			_load_record(g)
			_record.position = _sleeve_hover()
			_record.rotation = Vector3.ZERO
			_record.visible = false)
		tw.tween_property(_sleeve, "position", _sleeve_hover(), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): _record.visible = true)
		tw.tween_interval(0.15)
		tw.tween_property(_sleeve, "position", _sleeve_out(), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(_record, "position:x", _centre.x + 0.4, 0.35).set_delay(0.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_record, "position", _on_platter_pos(), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func(): _on_platter = true)
	tw.tween_callback(func():
		_arm_k = 0.0
		Audio.play_music(_track(row)[0], 0.1, true, false))
	tw.tween_property(self, "_arm_t", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		_busy = false
		if _want >= 0 and _want != _playing:
			_play_row(_want))


## D-878: a game's record is its album: its songs are tracks one after the
## other from the edge in, so the needle drops where the song playing starts
## and runs through its own band of grooves (0 the edge, 1 the last groove).
func _groove_k() -> float:
	var row := _playing if _playing >= 0 else _sel
	if row < 0 or int(_rows[row][1]) < 0:
		return 0.0
	var n := maxf(1.0, float((_groups[int(_rows[row][0])].tracks as Array).size()))
	return clampf((float(_rows[row][1]) + _arm_k) / n, 0.0, 1.0)


func _sleeve_hover() -> Vector3:
	return Vector3(_centre.x, _rest_y + HOVER, _centre.z)


func _process(delta: float) -> void:
	var playing: bool = _playing >= 0 and not _busy and Audio.current_music() == _track(_playing)[0]
	var turning: bool = _on_platter and (playing and not Audio.music_paused() or (_busy and _arm_t > 0.0))
	_spin = move_toward(_spin, SPIN if turning else 0.0, delta * SPIN * (1.2 if turning else 0.8))
	if _record != null and _record.visible:
		_record.rotation.y -= _spin * delta   # clockwise, seen from above
	# The needle follows the song in.
	if playing:
		var length := Audio.music_length()
		_arm_k = clampf(Audio.music_position() / length, 0.0, 1.0) if length > 0.0 else 0.0
		if not Audio.music_playing() and not Audio.music_paused():
			_next()   # it ran out: the next one
	if _arm != null:
		var turn := lerpf(_arm_play, _arm_end, _groove_k())
		_arm.rotation.y = turn * _arm_t
		_arm.rotation.x = _arm_drop * clampf((_arm_t - 0.75) * 4.0, 0.0, 1.0)
	if _led_mat:
		_led_mat.emission_energy_multiplier = 3.0 if playing and not Audio.music_paused() else 0.15
	_lay_list(delta)
	_tick_now()
	# A flipper held: keep going.
	for a in [&"flip_l", &"flip_r", &"magna_l", &"magna_r"]:
		var held := CabinetInput.held_time(a)
		if held > REPEAT_WAIT:
			_repeat_t -= delta
			if _repeat_t <= 0.0:
				_repeat_t = REPEAT_EVERY
				_move(-1 if a in [&"flip_l", &"magna_l"] else 1)
			break


## A song ran out: the same again (REPEAT), any other (RANDOM), or the next.
func _next() -> void:
	if _repeat:
		_play_row(_playing)
		return
	var from := _playing
	var r := _song_after(from, 1)
	if _random:
		var songs: Array = []
		for i in _rows.size():
			if int(_rows[i][1]) >= 0 and i != from:
				songs.append(i)
		r = songs.pick_random()
	_sel = r
	_play_row(r)


func on_action(action: StringName, pressed: bool) -> void:
	if pressed:
		_press_ms[action] = Time.get_ticks_msec()
		match action:
			&"flip_l", &"magna_l":
				_repeat_t = REPEAT_EVERY
				_move(-1)
			&"flip_r", &"magna_r":
				_repeat_t = REPEAT_EVERY
				_move(1)
			&"launch":
				if _key_focus >= 0:
					_use_key(KEYS[_key_focus])
				else:
					_choose(_sel)
		return
	var held := Time.get_ticks_msec() - int(_press_ms.get(action, 0))
	_press_ms.erase(action)
	if held > TAP_MAX_MS or (action == &"start" and CabinetInput.is_down(&"exit")) \
			or (action == &"exit" and CabinetInput.is_down(&"start")):
		return
	match action:
		&"start":
			_use_key("play")
		&"exit", &"back":
			Audio.sfx("back")
			Audio.stop_music(0.0)   # (the menu starts its own song, even if it was ours)
			shell.goto_picker()


## D-876: one cursor goes down the songs, on along the keys under them, and round.
func _move(d: int) -> void:
	Audio.sfx("move")
	if _key_focus >= 0:
		_key_focus += d
		if _key_focus >= KEYS.size():   # past the last key: the first song
			_key_focus = -1
			_sel = _song_after(-1, 1)
		elif _key_focus < 0:            # before the first key: the last song
			_key_focus = -1
			_sel = _song_after(_rows.size(), -1)
		_refresh()
		return
	var r := _song_after(_sel, d)
	if (d > 0 and r <= _sel) or (d < 0 and r >= _sel):   # went round: onto the keys
		_key_focus = 0 if d > 0 else KEYS.size() - 1
	else:
		_sel = r
	_refresh()


## The next song row from `row` (not a heading), going `d`, round the list.
func _song_after(row: int, d: int) -> int:
	var r := row
	for i in _rows.size() + 1:
		r = posmod(r + d, _rows.size())
		if int(_rows[r][1]) >= 0:
			return r
	return row


## D-876: a key used.
func _use_key(k: String) -> void:
	var i := KEYS.find(k)
	if i >= 0 and i < _keys.size():
		(_keys[i] as Control).call("flash")
	match k:
		"play":
			if _playing >= 0:
				_choose(_playing)   # pause, or play on
			else:
				_choose(_sel)
		"stop":
			_stop()
		"prev":
			if _playing >= 0 and Audio.music_position() > RESTART_AFTER:
				Audio.sfx("select")
				_go(_playing)
			else:
				_skip(-1)
		"next":
			_skip(1)
		"random":
			_random = not _random
			Audio.sfx("select")
		"repeat":
			_repeat = not _repeat
			Audio.sfx("select")
	_refresh()


## The song before or after the one playing (or chosen); any other at random with RANDOM on.
func _skip(d: int) -> void:
	var from := _playing if _playing >= 0 else _sel
	var r := _song_after(from, d)
	if _random:
		var songs: Array = []
		for i in _rows.size():
			if int(_rows[i][1]) >= 0 and i != from:
				songs.append(i)
		r = songs.pick_random()
	Audio.sfx("select")
	_sel = r
	_go(r)


## Play `row`: now, or once the record has stopped moving.
func _go(row: int) -> void:
	if _busy:
		_want = row
	else:
		_play_row(row)


## STOP: the song ends, the arm goes back to its rest; the record stays on the platter.
func _stop() -> void:
	if _playing < 0:
		return
	Audio.sfx("back")
	Audio.stop_music(0.3)
	_sel = _playing
	_playing = -1
	_want = -1
	if not _busy:
		create_tween().tween_property(self, "_arm_t", 0.0, 0.6).set_trans(Tween.TRANS_SINE)


# --- the screens -----------------------------------------------------------------

func _land() -> bool:
	var b := Screens.table_base()
	return b.x > b.y


func _build_ui() -> void:
	var b := Vector2(Screens.table_base())
	var land := _land()
	# The side with the songs: the right half on a wide screen, the lower part on a tall one.
	var panel := Rect2(b.x * 0.5, 0.0, b.x * 0.5, b.y) if land else Rect2(0.0, b.y * 0.47, b.x, b.y * 0.53)
	var pad := 36.0
	# D-875: the visualizer, behind the turntable (Environment.BG_CANVAS draws it).
	var back_layer := CanvasLayer.new()
	back_layer.layer = -1
	add_table(back_layer)
	var dark := ColorRect.new()
	dark.color = Color(0.035, 0.035, 0.06)
	dark.size = b
	back_layer.add_child(dark)
	_viz = Visualizer.new()
	_viz.size = b
	back_layer.add_child(_viz)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_table(root)
	var head := UI.styled_label(tr("JUKEBOX_TITLE"), UI.SHELL_TITLE_FONT, 2)
	head.position = Vector2(0, 24)
	head.size = Vector2(b.x if not land else b.x * 0.5, 0)
	root.add_child(head)
	# Now playing.
	var now_win := _window()   # D-875: on a see-through window, as the list
	now_win.position = panel.position + Vector2(pad, pad if land else 0.0) - Vector2(16, 14)
	now_win.size = Vector2(panel.size.x - pad * 2.0 + 32.0, 196.0)
	root.add_child(now_win)
	var now := VBoxContainer.new()
	now.add_theme_constant_override("separation", 8)
	now.position = panel.position + Vector2(pad, pad if land else 0.0)
	now.size = Vector2(panel.size.x - pad * 2.0, 0)
	root.add_child(now)
	_now_title = UI.label("", 24, UI.GREY, HORIZONTAL_ALIGNMENT_LEFT)
	now.add_child(_now_title)
	_now_song = UI.label("", 48, UI.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_now_song.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_now_song.clip_text = true
	now.add_child(_now_song)
	_now_by = UI.label("", 24, UI.GREY, HORIZONTAL_ALIGNMENT_LEFT)
	now.add_child(_now_by)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 20)
	now.add_child(line)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 12)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.12)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.add_child(back)
	_bar_fill = ColorRect.new()
	_bar_fill.color = UI.YELLOW
	_bar_fill.size = Vector2(0, 12)
	_bar.add_child(_bar_fill)
	line.add_child(_bar)
	_now_time = UI.label("0:00 / 0:00", 24, UI.WHITE)
	line.add_child(_now_time)
	# The songs, grouped under their games; the list scrolls to keep the chosen one in the middle.
	var top := panel.position.y + (pad + 210.0 if land else 190.0)
	var keys_h := clampf(panel.size.x / 6.0, 96.0, 150.0) + 30.0   # D-876: the player's keys under the songs
	var bottom := panel.end.y - keys_h - 40.0
	var list_win := _window()   # D-875: the songs on a see-through window
	list_win.position = Vector2(panel.position.x + pad, top) - Vector2(10, 10)
	list_win.size = Vector2(panel.size.x - pad * 2.0, bottom - top) + Vector2(20, 20)
	root.add_child(list_win)
	_list_box = Control.new()
	_list_box.clip_contents = true
	_list_box.position = Vector2(panel.position.x + pad, top)
	_list_box.size = Vector2(panel.size.x - pad * 2.0, bottom - top)
	root.add_child(_list_box)
	_cursor = ColorRect.new()
	_cursor.color = Color(1, 1, 1, 0.12)
	_list_box.add_child(_cursor)
	_list = Control.new()
	_list_box.add_child(_list)
	_row_nodes.clear()
	var y := 12.0
	for i in _rows.size():
		var row: Array = _rows[i]
		var grp: Dictionary = _groups[int(row[0])]
		var l: Label
		if int(row[1]) < 0:
			if i > 0:
				y += 18.0
			l = UI.label(str(grp.title), 36, grp.color, HORIZONTAL_ALIGNMENT_LEFT)
			l.position = Vector2(16, y)
			y += 54.0
		else:
			var key: String = _groups[int(row[0])].tracks[int(row[1])][1]
			l = UI.label("%02d  %s" % [int(row[1]) + 1, tr(key)], 24, UI.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
			l.position = Vector2(40, y)
			y += 44.0
		l.size = Vector2(_list_box.size.x - 56.0, 40)
		l.clip_text = true
		_list.add_child(l)
		_row_nodes.append(l)
	# D-876: the player's keys, on their own see-through window (they took the place of the hint).
	var keys_win := _window()
	keys_win.position = Vector2(panel.position.x + pad - 10.0, bottom + 20.0)
	keys_win.size = Vector2(panel.size.x - pad * 2.0 + 20.0, keys_h)
	root.add_child(keys_win)
	_keys.clear()
	var kw := (keys_win.size.x - 24.0) / KEYS.size()
	var text_px := 24 if kw >= 130.0 else 12
	for i in KEYS.size():
		var k := TransportKey.new()
		k.setup(KEYS[i], tr(KEY_NAMES[KEYS[i]]), text_px)
		k.position = Vector2(12.0 + i * kw, 10.0)
		k.size = Vector2(kw, keys_h - 20.0)
		var key_name: String = KEYS[i]
		k.pressed_cb = func():
			_key_focus = KEYS.find(key_name)
			_use_key(key_name)
		keys_win.add_child(k)
		_keys.append(k)
	_scroll = _target_scroll()
	_place_camera()
	# The BACKGLASS: the playing game's art (or the shell's logo).
	_bg = Control.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_backglass(_bg)


## The turntable in its part of the TABLE: the left half on a wide screen, the top on a tall one.
## D-875: a see-through window: dark glass, a light edge, round corners.
func _window() -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.045, 0.09, 0.58)
	sb.border_color = Color(1, 1, 1, 0.16)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 12
	p.add_theme_stylebox_override("panel", sb)
	return p


func _place_camera() -> void:
	var b := Vector2(Screens.table_base())
	var aspect := b.x / b.y
	var target := Vector3(0.0, 0.3, 0.15)
	var pitch := deg_to_rad(52.0)
	var half_v := tan(deg_to_rad(_camera.fov) * 0.5)
	var half_h := half_v * aspect
	var dist: float
	if _land():   # it fills the left half's height
		dist = 3.6 / half_v
		dist = maxf(dist, 3.3 / (half_h * 0.5))
	else:         # it fills the width, in the top part
		dist = 3.0 / half_h
	_camera.position = target + Vector3(0.0, sin(pitch), cos(pitch)) * dist
	_camera.look_at(target)
	if _land():
		_camera.h_offset = half_h * dist * 0.5
		_camera.v_offset = 0.0
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = -half_v * dist * 0.48


func _target_scroll() -> float:
	if _row_nodes.is_empty():
		return 0.0
	var l: Label = _row_nodes[_sel]
	var want := l.position.y + 20.0 - _list_box.size.y * 0.5
	var last: Label = _row_nodes[-1]
	return clampf(want, 0.0, maxf(0.0, last.position.y + 60.0 - _list_box.size.y))


func _lay_list(delta: float) -> void:
	if _list == null:
		return
	_scroll = lerpf(_scroll, _target_scroll(), minf(1.0, delta * 12.0))
	_list.position.y = -_scroll
	var l: Label = _row_nodes[_sel]
	_cursor.visible = _key_focus < 0   # (D-876: on a key, the key shows it)
	_cursor.position = Vector2(24, l.position.y - _scroll - 4.0)
	_cursor.size = Vector2(_list_box.size.x - 40.0, 40)


func _tick_now() -> void:
	if _now_time == null:
		return
	var length := Audio.music_length() if _playing >= 0 else 0.0
	var pos := Audio.music_position() if _playing >= 0 else 0.0
	_now_time.text = "%s / %s" % [_clock(pos), _clock(length)]
	_bar_fill.size = Vector2(_bar.size.x * (clampf(pos / length, 0.0, 1.0) if length > 0.0 else 0.0), 12)


func _clock(s: float) -> String:
	var t := int(s)
	return "%d:%02d" % [t / 60, t % 60]


func _refresh() -> void:
	for i in _row_nodes.size():
		var l: Label = _row_nodes[i]
		if int(_rows[i][1]) < 0:
			continue
		var on := i == _playing
		UI.set_color(l, UI.YELLOW if on else (UI.WHITE if i == _sel else Color(0.75, 0.75, 0.8)))
	var row := _playing if _playing >= 0 else _sel
	var grp: Dictionary = _groups[int(_rows[row][0])]
	var tr_key: String = _track(row)[1] if int(_rows[row][1]) >= 0 else ""
	if _playing < 0:
		_now_title.text = tr("JUKEBOX_STOPPED")
	else:
		_now_title.text = "%s  -  %s" % [tr("JUKEBOX_PAUSED") if Audio.music_paused() else tr("JUKEBOX_NOW_PLAYING"), grp.title]
	_now_song.text = tr(tr_key) if _playing >= 0 else ""
	var by: String = BY.get(str(_track(row)[0]).get_file(), "") if _playing >= 0 else ""
	_now_by.text = tr("JUKEBOX_BY") % by if not by.is_empty() else ""
	_bar_fill.color = grp.color
	if _viz != null:
		_viz.color = grp.color
	for i in _keys.size():   # D-876
		var k = _keys[i]
		k.focused = i == _key_focus
		k.accent = grp.color
		if KEYS[i] == "play":
			k.kind = "pause" if _playing >= 0 and not Audio.music_paused() else "play"
			k.set_text(tr(KEY_NAMES[k.kind]))
		k.lit = (KEYS[i] == "random" and _random) or (KEYS[i] == "repeat" and _repeat)
	_show_backglass(grp)
	Dmd.show_text(tr("JUKEBOX_TITLE"), tr(tr_key) if _playing >= 0 else tr("JUKEBOX_STOPPED"), Dmd.YELLOW, Dmd.WHITE)


var _bg_group := -2


func _show_backglass(grp: Dictionary) -> void:
	var g := _groups.find(grp)
	if g == _bg_group or _bg == null:
		return
	_bg_group = g
	for c in _bg.get_children():
		c.queue_free()
	var fill := UI.fill((grp.color as Color).darkened(0.85))
	_bg.add_child(fill)
	if grp.art != null:
		_bg.add_child(Registry.backglass_rect(grp.art))
	elif grp.logo != null:
		var r := TextureRect.new()
		r.texture = grp.logo
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.offset_left = 200
		r.offset_right = -200
		r.offset_top = 150
		r.offset_bottom = -150
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_bg.add_child(r)


func _on_shape() -> void:
	if is_inside_tree():
		Screens.table_shape_changed.disconnect(_on_shape)
		shell.switch_to(get_script().new())


func _exit_tree() -> void:
	if Screens.table_shape_changed.is_connected(_on_shape):
		Screens.table_shape_changed.disconnect(_on_shape)
	super._exit_tree()
