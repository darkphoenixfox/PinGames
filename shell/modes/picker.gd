## Game picker. Flippers choose, Launch/Start play, Exit asks to quit the app
## (Launch/Start = yes, Exit/flipper/timeout = no — D-031).
## Start/Launch/Exit act on *release* and only after a short press, so holding
## Start+Exit (or Exit) for the operator menu never triggers them (D-024).
## When the app was launched with --game, the picker is locked to that game
## (play again / quit to the frontend).
extends "res://shell/modes/mode.gd"

const ScoreTable = preload("res://core/util/score_table.gd")
const SystemChecks = preload("res://core/system_checks.gd")
const TAP_MAX_MS := 900
## D-874: the jukebox: last in the row of games, a record with the shell's logo on its label.
const JUKEBOX := "jukebox"
const VINYL := "res://assets/textures/shell/vinyl.png"
const RECORD_2D := preload("res://shell/shaders/record_2d.gdshader")
var _disc: TextureRect
const QUIT_CONFIRM_SECONDS := 5.0

var locked_game := ""
var _open_quit := false
var _quit_left := 0.0
var _quit_overlay: Control
var _ids: Array = []
var _index := 0
var _labels: Array[Control] = []  # per game: logo TextureRect, or styled name Label
var _hiscore: Label
var _credits: Label
var _bg_title: Label
var _bg_fill: ColorRect
## Logo sizes in the list (D-063): selected vs other entries.
const LOGO_SELECTED := Vector2(700, 540)
const LOGO_OTHER := Vector2(400, 300)
var _bg_logo: TextureRect
## D-690: the sliding row of games.
const SLIDE_RATE := 10.0       # how fast it settles
const SLIDE_GAP := 40.0        # between one logo and the next
var _strip: Control
var _big := LOGO_SELECTED
var _small := LOGO_OTHER
var _slide := 0.0              # where the row is (a game's place in the list, unwrapped)
var _slide_to := 0.0
var _bg_art: TextureRect  # the selected game's backglass (D-088)
var _press_ms := {}
var _idle := 0.0


func _init(p_locked_game: String = "", start_index: int = 0, open_quit_confirm: bool = false) -> void:
	locked_game = p_locked_game
	_index = start_index
	_open_quit = open_quit_confirm


func allows_operator_combo() -> bool:
	return true


func enter() -> void:
	portrait_only = false   # D-255: lays itself out for the TABLE's shape
	Screens.show_single_dmd(false)   # D-858: no DMD on one screen here (shell/main.gd puts it back)
	if not Screens.table_shape_changed.is_connected(_on_shape):
		Screens.table_shape_changed.connect(_on_shape)
	_ids = [locked_game] if not locked_game.is_empty() else Registry.ids() + [JUKEBOX]
	_index = clampi(_index, 0, _ids.size() - 1)
	add_table(UI.fill(UI.DARK))
	var col := UI.vstack(40)
	add_table(col)
	# Shell text in the shell's styled fonts (D-186): gold marquee titles, chrome headings.
	col.add_child(UI.shell_logo(170.0 if Screens.table_base().x > Screens.table_base().y else 300.0))   # D-490: the logo (was the title text)
	col.add_child(UI.styled_label(tr("PICKER_TITLE") if locked_game.is_empty() else tr("PICKER_PLAY_AGAIN"),
		UI.SHELL_TEXT_FONT, 1))
	col.add_child(UI.spacer(10))
	_labels.clear()
	var land := Screens.table_base().x > Screens.table_base().y
	col.offset_top = Screens.dmd_cover()   # D-255: clear of the DMD over the top
	if land:
		col.add_theme_constant_override("separation", 18)
	# D-690: the games are a row that slides: the chosen one in the middle,
	# big, its neighbours smaller and dim to either side, the rest off the
	# edges. The row goes round (after the last comes the first).
	_big = Vector2(580, 410) if land else LOGO_SELECTED
	_small = Vector2(420, 300) if land else LOGO_OTHER
	_strip = Control.new()
	_strip.custom_minimum_size = Vector2(0, _big.y)
	_strip.size_flags_horizontal = Control.SIZE_FILL
	_strip.clip_contents = true
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_strip)
	var list := _strip
	_slide = float(_index)
	_slide_to = _slide
	for id in _ids:
		if id == JUKEBOX:
			var jb := _jukebox_item()
			list.add_child(jb)
			_labels.append(jb)
			continue
		# A game's logo replaces its name in the list; otherwise its styled title.
		var info := Registry.info(id)
		var font: String = info.get("font", "")
		var item: Control
		if info.has("logo"):
			item = _logo_rect(LOGO_OTHER)
			(item as TextureRect).texture = load(info.logo)
		elif not font.is_empty():
			item = UI.styled_label(tr(info.title_key), font, 2)
		else:
			item = UI.label(tr(info.title_key), 78)
		if item is Label:
			(item as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		list.add_child(item)
		_labels.append(item)
	col.add_child(UI.spacer(10 if land else 30))
	_hiscore = UI.styled_label("", UI.SHELL_TEXT_FONT, 1)
	col.add_child(_hiscore)
	col.add_child(UI.spacer(10 if land else 60))
	_credits = UI.styled_label("", UI.SHELL_TITLE_FONT, 1)
	col.add_child(_credits)
	# Windows Sticky/Filter Keys shortcuts can freeze the Shift flippers (D-070).
	for w in SystemChecks.warnings():
		var warn := UI.label(tr(w), 36, UI.RED)
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(warn)
	if not SystemChecks.warnings().is_empty():
		var how := UI.label(tr("SYS_WARN_HOWTO"), 24, UI.YELLOW)
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(how)
	var hint := UI.label(tr("PICKER_HINT"), 36, UI.GREY)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)

	_bg_fill = add_backglass(UI.fill(UI.DARK)) as ColorRect
	_bg_logo = _logo_rect(Vector2.ZERO)
	_bg_logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_logo.offset_left = 120
	_bg_logo.offset_right = -120
	_bg_logo.offset_top = 60
	_bg_logo.offset_bottom = -60
	add_backglass(_bg_logo)
	_bg_art = Registry.backglass_rect(PlaceholderTexture2D.new())
	add_backglass(_bg_art)
	_bg_title = UI.styled_label("", UI.SHELL_TITLE_FONT, 4)
	_bg_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bg_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_backglass(_bg_title)

	Credits.changed.connect(_refresh)
	Audio.play_music(Audio.MUSIC_PICKER)   # D-308
	_refresh()
	if _open_quit:
		_show_quit_confirm()


func on_action(action: StringName, pressed: bool) -> void:
	_idle = 0.0
	if pressed:
		_press_ms[action] = Time.get_ticks_msec()
		if _quit_left > 0.0:
			if action in [&"flip_l", &"flip_r", &"magna_l", &"magna_r", &"back"]:
				_hide_quit_confirm()
			return
		match action:
			&"flip_l", &"magna_l":
				_move(-1)
			&"flip_r", &"magna_r":
				_move(1)
		return
	# Release: only short taps count, and not while the other combo button is held.
	var held := Time.get_ticks_msec() - int(_press_ms.get(action, 0))
	_press_ms.erase(action)
	if held > TAP_MAX_MS or (action == &"start" and CabinetInput.is_down(&"exit")) \
			or (action == &"exit" and CabinetInput.is_down(&"start")):
		return
	if _quit_left > 0.0:
		match action:
			&"launch", &"start":
				Audio.sfx("back")
				get_tree().quit()
			&"exit":
				_hide_quit_confirm()
		return
	match action:
		&"launch", &"start":
			if _ids[_index] == JUKEBOX:
				Audio.sfx("select")
				shell.open_jukebox()
			elif shell.start_game(_ids[_index]) and locked_game.is_empty():
				# D-818: remembered for the next run (only a game started from the menu).
				Config.set_value("operator", "last_game", _ids[_index])
				Config.save()
		&"exit":
			_show_quit_confirm()


## D-690: where each game's logo is in the sliding row, and how big.
func _lay_strip(delta: float) -> void:
	if _strip == null:
		return
	_slide = lerpf(_slide, _slide_to, minf(1.0, delta * SLIDE_RATE)) if absf(_slide_to - _slide) > 0.002 else _slide_to
	var n := _labels.size()
	var mid := _strip.size * 0.5
	for i in n:
		var rel := float(i) - _slide
		if n > 1:
			rel = wrapf(rel, -n * 0.5, n * 0.5)
		var near := clampf(1.0 - absf(rel), 0.0, 1.0)   # 1 in the middle, 0 a place or more away
		var box := _small.lerp(_big, near)
		var item := _labels[i]
		item.custom_minimum_size = Vector2.ZERO
		item.size = box
		item.position = Vector2(mid.x + rel * (_big.x + _small.x) * 0.5 + rel * SLIDE_GAP - box.x * 0.5, mid.y - box.y * 0.5)
		item.modulate = Color(0.45, 0.45, 0.5).lerp(Color.WHITE, near)


func _process(delta: float) -> void:
	_lay_strip(delta)
	if _disc != null:   # D-874: the record turns while it is the one chosen
		_disc.pivot_offset = _disc.size * 0.5
		if _ids[_index] == JUKEBOX:
			_disc.rotation -= delta * 33.333 / 60.0 * TAU * 0.5
	_idle += delta
	if _quit_left > 0.0:
		_quit_left -= delta
		if _quit_left <= 0.0:
			_hide_quit_confirm()
		return
	if locked_game.is_empty() and _idle >= float(Config.get_value("operator", "attract_delay")):
		shell.goto_attract()


func _show_quit_confirm() -> void:
	if OS.has_feature("web"):
		return   # a browser page can't quit; closing the tab does that (D-176)
	_quit_left = QUIT_CONFIRM_SECONDS
	if _quit_overlay == null:
		_quit_overlay = add_table(UI.fill(Color(0, 0, 0, 0.88))) as Control
		var col := UI.vstack(50)
		col.add_child(UI.styled_label(tr("QUIT_CONFIRM"), UI.SHELL_TITLE_FONT, 2))
		var hint := UI.styled_label(tr("QUIT_HINT"), UI.SHELL_TEXT_FONT, 1)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(hint)
		_quit_overlay.add_child(col)
	_quit_overlay.visible = true
	Audio.sfx("error")
	Dmd.show_text(tr("QUIT_CONFIRM"), tr("DMD_QUIT_HINT"), Dmd.YELLOW, Dmd.WHITE)


func _hide_quit_confirm() -> void:
	_quit_left = 0.0
	if _quit_overlay:
		_quit_overlay.visible = false
	Audio.sfx("back")
	_refresh()


func _move(d: int) -> void:
	if _ids.size() <= 1:
		return
	_index = posmod(_index + d, _ids.size())
	_slide_to += d   # D-690: the row slides one place (it goes round)
	Audio.sfx("move")
	_refresh()


func _logo_rect(min_size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.custom_minimum_size = min_size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return r


## The screen changed shape: build the picker again for it (D-255).
func _on_shape() -> void:
	if is_inside_tree():
		Screens.table_shape_changed.disconnect(_on_shape)
		shell.switch_to(get_script().new(locked_game, _index))


func _exit_tree() -> void:
	if Screens.table_shape_changed.is_connected(_on_shape):
		Screens.table_shape_changed.disconnect(_on_shape)
	super._exit_tree()


func selected_index() -> int:
	return _index


## D-874: the jukebox's place in the row: a record, JUKEBOX under it.
func _jukebox_item() -> Control:
	var item := Control.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# D-875: a soft glow behind it: black on the dark menu was hard to see.
	var glow := TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	g.colors = PackedColorArray([Color(0.4, 0.6, 1.0, 0.9), Color(0.6, 0.35, 1.0, 0.55), Color(0.45, 0.2, 0.95, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	glow.texture = gt
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.offset_bottom = -50
	glow.offset_top = -20
	glow.offset_left = -20
	glow.offset_right = 20
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.add_child(glow)
	_disc = TextureRect.new()
	_disc.texture = load(VINYL)
	_disc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_disc.offset_bottom = -70
	_disc.offset_left = 50
	_disc.offset_right = -50
	_disc.offset_top = 50
	_disc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_disc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_disc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := ShaderMaterial.new()
	m.shader = RECORD_2D
	var logo: Texture2D = load(UI.SHELL_LOGO)
	m.set_shader_parameter("logo", logo)
	var a := float(logo.get_width()) / maxf(1.0, logo.get_height())
	var hy := 0.165 / sqrt(a * a + 1.0)
	m.set_shader_parameter("logo_half", Vector2(hy * a, hy))
	_disc.material = m
	item.add_child(_disc)
	var name_l := UI.styled_label(tr("JUKEBOX_TITLE"), UI.SHELL_TITLE_FONT, 1)
	name_l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_l.offset_top = -64
	item.add_child(name_l)
	return item


func _refresh() -> void:
	var id: String = _ids[_index]
	if id == JUKEBOX:
		_refresh_jukebox()
		return
	var info := Registry.info(id)
	var accent: Color = info.get("color", UI.CYAN)
	for i in _labels.size():
		var sel := i == _index
		var item := _labels[i]
		if item is Label:
			(item as Label).text = ("> %s <" if sel else "%s") % tr(Registry.info(_ids[i]).title_key)
	var best: Array = HighScores.get_table(HighScores.shown_table(id))[0]
	_hiscore.text = tr("PICKER_HISCORE") % [best[0], ScoreTable.format_score(int(best[1]))]
	_credits.text = Credits.status_text()
	_bg_title.text = tr(info.title_key)
	UI.set_color(_bg_title, accent)
	_bg_fill.color = accent.darkened(0.85)
	# Backglass shows the game's own backglass art; logo or title only as fallback.
	var art := Registry.backglass_art(id)
	_bg_art.texture = art
	_bg_art.visible = art != null
	var logo: Texture2D = load(info.logo) if info.has("logo") and art == null else null
	_bg_logo.texture = logo
	_bg_title.visible = art == null and logo == null
	if info.has("dmd_logo"):
		Dmd.show_image(load(info.dmd_logo))
	else:
		Dmd.show_text(tr(info.title_key), Credits.status_text(), accent, Dmd.DIM)


func _refresh_jukebox() -> void:
	_hiscore.text = tr("JUKEBOX_PICKER_LINE")
	_credits.text = Credits.status_text()
	_bg_art.visible = false
	_bg_logo.texture = load(VINYL)
	_bg_title.visible = false
	_bg_fill.color = UI.DARK
	Dmd.show_text(tr("JUKEBOX_TITLE"), tr("JUKEBOX_PICKER_LINE"), Dmd.YELLOW, Dmd.WHITE)
