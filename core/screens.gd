## Screens autoload: owns the TABLE and BACKGLASS content viewports and places
## them (plus the DMD) on OS windows according to the layout (D-006, D-013):
##   windowed : 3 separate windows on one monitor (dev default): TABLE centred,
##              BACKGLASS + DMD stacked to its left (D-148)
##   3screen  : TABLE = main window, BACKGLASS and DMD in their own fullscreen windows
##   vr       : a 3D pinball cabinet with the three screens on it, OpenXR when
##              available, else a desktop preview camera (D-164)
##   web      : one browser canvas: TABLE left, BACKGLASS + DMD right (D-173)
##   2screen  : TABLE = main window, DMD framed at the bottom centre of the BACKGLASS
##              (games show their *_2screen backglass art, D-080)
## Games add their nodes to `table` / `backglass` (base coordinates, any render scale).
extends Node

const UI = preload("res://core/ui/ui.gd")
const TouchControls = preload("res://core/touch_controls.gd")
const ScreenView = preload("res://core/screen_view.gd")
const BEZEL_SHADER = preload("res://core/ui/bezel_frame.gdshader")   # D-276
const VrCabinet = preload("res://core/vr_cabinet.gd")
const DMD_SHADER = preload("res://core/shaders/dmd_dots.gdshader")

const TABLE_BASE := Vector2i(1080, 1920)
const BACKGLASS_BASE := Vector2i(1920, 1080)
const TITLE_BAR := 40  # allowance for OS window decorations in windowed mode

var table: SubViewport
var backglass: SubViewport
var current_layout := ""
## True when the DMD is drawn inside the backglass (2 screens, or DMD output =
## backglass). Games then use art composed with room for it (D-080).
var dmd_in_backglass := false
var _outputs: Array[Node] = []


func _ready() -> void:
	table = _make_viewport("TableViewport", TABLE_BASE)
	backglass = _make_viewport("BackglassViewport", BACKGLASS_BASE)


func _make_viewport(vp_name: String, base: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = vp_name
	vp.size = base
	vp.size_2d_override = base
	vp.size_2d_override_stretch = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	return vp


func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Builds the windows for a layout. Safe to call again (e.g. from the Display Setup wizard).
func setup(layout_name: String) -> void:
	for o in _outputs:
		o.queue_free()
	_outputs.clear()
	_placed.clear()   # D-383
	current_layout = layout_name
	backglass.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sink := str(Config.get_value("display", "dmd_sink"))
	dmd_in_backglass = sink != "hardware" and (layout_name == "2screen" or sink == "backglass")
	if layout_name == "vr" or layout_name == "web" or layout_name == "single":
		dmd_in_backglass = false   # VR head / web page show their own DMD panel (D-164, D-173)
	if is_headless():
		print("Screens: headless, layout '%s' not shown" % layout_name)
		return
	match layout_name:
		"vr":
			_setup_vr()
		"web":
			_setup_web()
		"single":
			_setup_single()
		"3screen":
			_setup_cabinet(false)
		"2screen":
			_setup_cabinet(true)
		_:
			if layout_name != "windowed":
				push_warning("Screens: unknown layout '%s', using windowed" % layout_name)
				current_layout = "windowed"
			_setup_windowed()
	if Config.cli.has("dev-screen") or Config.cli.has("dev-offscreen"):
		_dev_place.call_deferred()
	print("Screens: layout '%s' ready" % current_layout)


## D-859: dev runs place their windows now, and again a few frames on: the
## main window is only shown after the first frame, and Windows ignored a move
## made before that (it stayed on the main monitor's top left corner).
func _dev_place() -> void:
	_dev_place_once()
	for i in 3:
		await get_tree().process_frame
	for w in _all_windows():
		var at := w.position
		w.position = at + Vector2i(1, 0)   # (a new value, so the move is really made)
		w.position = at


func _dev_place_once() -> void:
	if Config.cli.has("dev-screen"):
		var want := str(Config.cli["dev-screen"])
		_move_to_screen(int(want) if want.is_valid_int() else -1)
	else:
		_move_offscreen()


## Dev test runs (D-355): every window goes far off the desktop, so a test never
## shows over the director's work. Screenshots read the viewports, not the screen.
func _move_offscreen() -> void:
	for w in _all_windows():
		w.position = Vector2i(-32000, -32000) + Vector2i(w.position.x % 4000, w.position.y % 4000)


## Dev test runs (D-393): every window on monitor `n` (-1 = the first one
## that isn't the main monitor), keeping its place within the monitor it was
## laid out for. Without such a monitor they go off the desktop.
func _move_to_screen(n: int) -> void:
	var main := DisplayServer.get_primary_screen()
	if n < 0:
		for i in DisplayServer.get_screen_count():
			if i != main:
				n = i
				break
	if n < 0 or n >= DisplayServer.get_screen_count() or (n == main and not Config.cli.has("dev-main-ok")):
		_move_offscreen()   # never on the main monitor
		return
	print("Screens: dev windows on monitor %d %s (main is %d)" % [n, DisplayServer.screen_get_usable_rect(n), main])
	var area := DisplayServer.screen_get_usable_rect(n)
	for w in _all_windows():
		# (The windows start off the desktop, so their place is taken from the
		# main monitor's corner.)
		var from := DisplayServer.screen_get_position(_layout_monitor())   # (D-859: where it was laid out)
		var at := area.position + Vector2i(posmod(w.position.x - from.x, 4000), posmod(w.position.y - from.y, 4000))
		# Its title bar stays on that monitor, whatever its size.
		at.x = clampi(at.x, area.position.x, maxi(area.position.x, area.end.x - 200))
		at.y = clampi(at.y, area.position.y + 30, maxi(area.position.y + 30, area.end.y - 100))
		w.position = at


## The monitor the windows are laid out on: the setting's, or (D-859) in a
## dev run the one --dev-screen names (other: the first that isn't the main
## one), so they are never laid out on the main monitor first.
func _layout_monitor() -> int:
	var mon := _clamp_monitor(int(Config.get_value("display", "windowed_monitor")))
	if not Config.cli.has("dev-screen"):
		return mon
	var main := DisplayServer.get_primary_screen()
	var want := str(Config.cli["dev-screen"])
	var n := int(want) if want.is_valid_int() else -1
	if n < 0:
		for i in DisplayServer.get_screen_count():
			if i != main:
				n = i
				break
	if n < 0 or n >= DisplayServer.get_screen_count() or n == main:
		return mon
	return n


func _all_windows() -> Array[Window]:
	var wins: Array[Window] = [get_window()]
	for c in get_window().get_children():
		if c is Window:
			wins.append(c)
	for c in get_children():
		if c is Window:
			wins.append(c)
	return wins


# --- windowed: 3 separate windows side by side on one monitor -----------------
func _setup_windowed() -> void:
	var mon := _layout_monitor()
	var area := DisplayServer.screen_get_usable_rect(mon)
	var h := area.size.y - TITLE_BAR - 8
	# TABLE: portrait 9:16 at full height.
	var table_size := Vector2i(h * 9 / 16, h)
	# BACKGLASS (16:9) above DMD (4:1), same width w:  w*9/16 + TITLE_BAR + w/4 = h
	# D-148: TABLE centred on the monitor, BACKGLASS + DMD stacked beside it;
	# D-197: on its right (was its left).
	var left_space := (area.size.x - table_size.x) / 2 - 16
	var right_w := mini(int((h - TITLE_BAR) * 16.0 / 13.0), left_space)
	var bg_size := Vector2i(right_w, right_w * 9 / 16)
	var dmd_size := Vector2i(right_w, right_w / 4)
	var x0 := area.position.x + (area.size.x - table_size.x) / 2
	var y0 := area.position.y + TITLE_BAR

	var root := get_window()
	root.mode = Window.MODE_WINDOWED
	root.title = "VPin Games - TABLE"
	root.size = table_size
	root.position = Vector2i(x0, y0)
	_recall(root, "windowed_table@%d" % mon)   # D-383
	_scale_render(root.size)
	_add_view(root, table.get_texture(), 0, false)

	var right_x := x0 + table_size.x + 12   # right of the TABLE (D-197)
	var bgw := _make_window("VPin Games - BACKGLASS", Rect2i(Vector2i(right_x, y0), bg_size), false)
	_recall(bgw, "windowed_backglass@%d" % mon)
	_add_view(bgw, backglass.get_texture(), 0, false)
	if dmd_in_backglass:  # preview of the 2-screen cabinet look (D-080)
		_add_framed_dmd(bgw)
		return
	if str(Config.get_value("display", "dmd_sink")) == "hardware":
		return
	var dmw := _make_window("VPin Games - DMD",
		Rect2i(Vector2i(right_x, y0 + bg_size.y + TITLE_BAR), dmd_size), false)
	_recall(dmw, "windowed_dmd@%d" % mon)
	_add_view(dmw, Dmd.texture(), 0, true)


# --- remembered window places (D-383) -----------------------------------------
## In the windowed and single layouts each window comes back where the player
## left it (position, size, maximised), per monitor setting. A window moved or
## resized by hand is stored in the settings about a second after it settles.
## Not in dev runs that place or size the windows themselves, so those stay
## repeatable and never write to the real settings.
const PLACE_DEV_FLAGS := ["dev-offscreen", "dev-screen", "screenshot", "press", "single-size", "single-portrait", "single-preview", "web-preview"]
var _placed: Array = []      # [key, Window]
var _place_seen := {}        # key -> "x,y,w,h,max" as last stored or first seen
var _place_rect := {}        # key -> Rect2i while not maximised
var _place_poll := 0.0
var _place_dirty := -1.0


func _places_on() -> bool:
	if is_headless():
		return false
	for f in PLACE_DEV_FLAGS:
		if Config.cli.has(f):
			return false
	return true


## "x,y,w,h,max" -> [Rect2i, maximised], or [] if it isn't a usable place.
static func parse_place(text: String, screens: Array) -> Array:
	var p := text.split(",")
	if p.size() != 5:
		return []
	for v in p:
		if not v.is_valid_int():
			return []
	var r := Rect2i(int(p[0]), int(p[1]), int(p[2]), int(p[3]))
	if r.size.x < 120 or r.size.y < 40:
		return []
	# Its top strip (what you grab to move it) must still be on a monitor.
	var grip := Rect2i(r.position, Vector2i(r.size.x, 60))
	for sc in screens:
		var seen := (sc as Rect2i).intersection(grip)
		if seen.size.x >= 100 and seen.size.y >= 30:
			return [r, int(p[4]) == 1]
	return []


## Puts `win` back where it was last left, and starts watching it.
func _recall(win: Window, key: String) -> void:
	if not _places_on():
		return
	_placed.append([key, win])
	var screens: Array = []
	for i in DisplayServer.get_screen_count():
		screens.append(DisplayServer.screen_get_usable_rect(i))
	var got := parse_place(str(Config.get_value("windows", key, "")), screens)
	if got.is_empty():
		return
	var r: Rect2i = got[0]
	win.size = r.size
	win.position = r.position
	_place_rect[key] = r
	if got[1]:
		win.mode = Window.MODE_MAXIMIZED


func _process(delta: float) -> void:
	if _placed.is_empty():
		return
	_place_poll -= delta
	if _place_poll <= 0.0:
		_place_poll = 0.5
		for pw in _placed:
			var key: String = pw[0]
			var win := pw[1] as Window
			if not is_instance_valid(win) or win.mode == Window.MODE_MINIMIZED:
				continue
			var big := win.mode == Window.MODE_MAXIMIZED or win.mode == Window.MODE_FULLSCREEN
			if not big:
				_place_rect[key] = Rect2i(win.position, win.size)
			var r: Rect2i = _place_rect.get(key, Rect2i(win.position, win.size))
			var now := "%d,%d,%d,%d,%d" % [r.position.x, r.position.y, r.size.x, r.size.y, 1 if big else 0]
			if not _place_seen.has(key):
				_place_seen[key] = now   # where it opened: nothing to store yet
			elif _place_seen[key] != now:
				_place_seen[key] = now
				Config.set_value("windows", key, now)
				_place_dirty = 1.0
	if _place_dirty > 0.0:
		_place_dirty -= delta
		if _place_dirty <= 0.0:
			Config.save()


# --- web: all three screens on one page (D-173, D-176, D-177) -----------------
## A browser has one canvas. Landscape: the TABLE on the left at full height,
## the BACKGLASS and the DMD stacked on the right. Portrait (phones): the DMD
## above the TABLE, no BACKGLASS. On touch screens the cabinet buttons stand in
## two columns at the left and right edges (core/touch_controls.gd), so the
## screens keep their full height; otherwise the keys are listed.
var _web_page: Control
var _web_portrait := -1
var _touch: TouchControls


func _setup_web() -> void:
	table.size = TABLE_BASE
	var root := get_window()
	if not OS.has_feature("web") and not OS.has_feature("android"):   # desktop preview (--web-preview)
		root.mode = Window.MODE_WINDOWED
		var mon := _layout_monitor()
		var area := DisplayServer.screen_get_usable_rect(mon)
		var want := Vector2i(1280, 720)
		if Config.cli.has("web-portrait"):
			want = Vector2i(450, 900)
		root.size = Vector2i(mini(want.x, area.size.x - 40), mini(want.y, area.size.y - 80))
		root.position = area.position + (area.size - root.size) / 2
	_web_page = Control.new()
	_web_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_web_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_web_page)
	_outputs.append(_web_page)
	_web_portrait = -1
	_web_layout()
	if not root.size_changed.is_connected(_web_layout):
		root.size_changed.connect(_web_layout)


func _web_layout() -> void:
	if not is_instance_valid(_web_page):
		return
	var win := Vector2(get_window().size)
	if is_instance_valid(_touch):
		_touch.fit(win)
	var portrait := 1 if win.y > win.x else 0
	if portrait == _web_portrait:
		return
	_web_portrait = portrait
	for c in _web_page.get_children():
		c.queue_free()
	_touch = null
	var touch := TouchControls.wanted()
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_web_page.add_child(row)
	var content: BoxContainer = VBoxContainer.new() if portrait == 1 else HBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	var t := ScreenView.new()
	t.texture = table.get_texture()
	if portrait == 1:
		var top := _web_dmd()
		top.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top.size_flags_stretch_ratio = 0.22
		content.add_child(top)
		t.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(t)
	else:
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.size_flags_stretch_ratio = 0.9
		content.add_child(t)
		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_stretch_ratio = 1.6
		right.add_theme_constant_override("separation", 8)
		content.add_child(right)
		var bg := ScreenView.new()
		bg.texture = backglass.get_texture()
		bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bg.size_flags_stretch_ratio = 2.2
		right.add_child(bg)
		var box := _web_dmd()
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.size_flags_stretch_ratio = 0.6
		right.add_child(box)
		if not touch:
			var help := Label.new()
			help.text = tr("WEB_CONTROLS")
			help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			help.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
			help.add_theme_font_size_override("font_size", 16)
			right.add_child(help)
	if not touch:
		row.add_child(content)
		return
	_touch = TouchControls.new()
	_touch.table_view = t
	_web_page.add_child(_touch)
	row.add_child(_touch.left)
	row.add_child(content)
	row.add_child(_touch.right)
	_web_page.add_child(_touch.toggle)   # floats over the top-right corner
	_touch.fit(win)


## The DMD with its dot shader, kept exactly the DMD's shape so the dots never
## cover the margins.
func _web_dmd() -> Control:
	var d := ScreenView.new()
	d.texture = Dmd.texture()
	d.opaque = false   # D-723: its black backing went through the dot shader too, and hid what is behind
	d.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = DMD_SHADER
	mat.set_shader_parameter("dots", Vector2(Dmd.size))
	mat.set_shader_parameter("tint", Dmd.color)
	mat.set_shader_parameter("mono", Dmd.mono)
	d.material = mat
	var box := AspectRatioContainer.new()
	box.ratio = float(Dmd.size.x) / Dmd.size.y
	box.add_child(d)
	return box


# --- single screen: Android and PC (D-251) --------------------------------------
## One screen, no backglass. Portrait: the DMD across the full width at the top,
## the TABLE filling the rest, the touch overlay at the bottom over it.
## Landscape: the DMD centred at the top (half the width of a 16:9 screen), the
## TABLE filling the rest. Touch controls (when wanted and no gamepad is
## connected) are translucent buttons over the game.
var _single_page: Control
var _stereo_page := false   # D-418: the page is the stereo overlay (no black backdrop)
var _single_bg: ColorRect
var _single_portrait := -1
var _single_touch_on := false
var _single_table: Control
var _single_dmd: Control
var _single_dmd_on := true   # D-858: what show_single_dmd last asked for (it may come before the DMD is built)
var _single_bar: Control
## D-254: a game that can draw at any shape (Turbo Run) asks for a flexible
## TABLE: in the single layout it then takes the exact shape of its area
## (landscape: the whole window, the DMD over its top). `table_shape_changed`
## fires when that shape changes; other games keep the fixed 9:16 TABLE.
signal table_shape_changed
var table_flex := false
## D-262: a flexible game that wants the DMD above it, not over it (landscape).
var dmd_above := false
## D-265: landscape with side panels (Tilt Breaker): the game over the whole
## window (its playfield as tall as possible), the DMD in a box on the left and
## the BACKGLASS in a box on the right.
var side_panels := false
var _single_bgv: Control
## D-266: frames round the side panels, tiled from a game's texture.
var panel_frame: Texture2D
## D-267: the play area's half width as a share of the TABLE's width, reported
## by the game (its edges as seen through its camera); panels stay outside it.
var play_half_w := 0.0
var _frame_d: TextureRect
var _frame_b: TextureRect


func set_flexible(on: bool) -> void:
	table_flex = on
	if current_layout == "single" and is_instance_valid(_single_page):
		_place_single(Vector2(get_window().size))
	elif not on and table.size_2d_override != TABLE_BASE:
		table.size_2d_override = TABLE_BASE
		table_shape_changed.emit()


## D-262: the DMD above the game area instead of over it (Tilt Breaker).
func want_side_panels(on: bool, frame_tex: Texture2D = null, owner: Object = null) -> void:
	# D-319: only the one who asked for them takes them away. A game that
	# restarts into itself starts its new copy before the old one is freed.
	if on:
		_panels_owner = owner
	elif owner != null and _panels_owner != null and owner != _panels_owner:
		return
	side_panels = on
	panel_frame = frame_tex
	if not on:
		play_half_w = 0.0
		dmd_over_play = false
		play_left = false
	# D-306: lay the screen out again now. Without this, turning them off
	# (a game quit early, before anything else re-placed the screen) left the
	# DMD and BACKGLASS boxes on the menus and the next game.
	if current_layout == "single" and is_instance_valid(_single_page):
		_place_single(Vector2(get_window().size))


var _panels_owner: Object = null

## D-722: with the side panels on a landscape single screen, the DMD lies over
## the top of the play area (not in the left panel), part see-through.
const DMD_OVER_WIDTH := 0.385   # of the play area's width (D-730; D-722: 0.7, at the top)
const DMD_OVER_SOLID := 0.4     # D-730 (0.75)
const DMD_OVER_FOOT := 0.022    # its gap to the bottom, of the window's height
var dmd_over_play := false
var _over_half := 0.0           # the play area's half width in window px while it is so


## D-723: the DMD's shader writes its own alpha, so the box's `modulate` did nothing.
func _dmd_solid(box: Control, k: float) -> void:
	for c in box.get_children():
		if c is CanvasItem and (c as CanvasItem).material is ShaderMaterial:
			((c as CanvasItem).material as ShaderMaterial).set_shader_parameter("solid", k)


## D-806: the play area on the left of a landscape single screen, the
## BACKGLASS and the DMD one over the other on the right (the game moves its
## own camera to put its play area there: `play_center()`).
var play_left := false


func want_play_left(on: bool) -> void:
	if on == play_left:
		return
	play_left = on
	if current_layout == "single" and is_instance_valid(_single_page):
		_place_single(Vector2(get_window().size))


## D-880: on the touch pad the play area stays centred (the stick and A / B
## need the room beside it), so the play-left layout is for pads and keys only.
func _play_left_on() -> bool:
	return play_left and not _single_touch_on


## Where the play area's middle is, as a share of the window's width (0.5: centred).
func play_center() -> float:
	if not (_play_left_on() and side_panels and current_layout == "single") or play_half_w <= 0.0:
		return 0.5
	# D-836: as far towards the middle as leaves the panels on the right their
	# full height (centred on a wide screen; at the left on a narrow one).
	var win := Vector2(get_window().size)
	if win.x <= 0.0 or win.y <= 0.0:
		return minf(0.5, PLAY_LEFT_GAP + play_half_w)
	var gap := win.x * PLAY_LEFT_GAP
	var th := maxf(4.0, win.y * 0.013)
	var ratio := float(Dmd.size.x) / Dmd.size.y
	var w := (win.y * 0.92 - gap - th * 4.0) / (9.0 / 16.0 + 1.0 / ratio) * PLAY_LEFT_PANELS
	var need := (w + th * 2.0 + gap * 2.0) / win.x
	return minf(0.5, maxf(PLAY_LEFT_GAP + play_half_w, 1.0 - need - play_half_w))


const PLAY_LEFT_PANELS := 0.8   # D-838: the BACKGLASS and DMD beside the play area, 20 % smaller than the most that fits
const PLAY_LEFT_GAP := 0.025   # of the window's width, left of the play area and between it and the panels

## D-821: where the right-hand panels (their frames) start, as a share of the
## window's width; 1.0 when there are none (the game's overlays may use it all).
var panels_x := 1.0
## D-843: the BACKGLASS panel at the window's right edge, frame and all, as
## shares of the window's size; empty when there is none. (The tutorial's
## skip prompt keeps clear of it.)
var right_panel := Rect2()


func want_dmd_over_play(on: bool) -> void:
	dmd_over_play = on
	if current_layout == "single" and is_instance_valid(_single_page):
		_place_single(Vector2(get_window().size))


## How much of the play area's top the DMD covers then, in px of a 1080-wide
## play area (0 when it does not).
func dmd_over_px() -> float:
	if _single_dmd != null and _single_dmd.position.y > get_window().size.y * 0.4:
		return 0.0   # D-730: it is at the bottom: nothing at the top to keep clear of
	if _over_half <= 0.0 or not is_instance_valid(_single_dmd) or not _single_dmd.visible:
		return 0.0
	return (_single_dmd.position.y + _single_dmd.size.y) * 1920.0 / maxf(1.0, float(get_window().size.y))   # D-729: of a 1920-high TABLE


## D-781: the middle of the DMD's height when it lies over the bottom of the
## play area (single screen), of a 1920-high TABLE; -1 when it does not.
func dmd_low_mid() -> float:
	if not is_instance_valid(_single_dmd) or not _single_dmd.visible or _over_half <= 0.0:
		return -1.0
	if _single_dmd.position.y <= get_window().size.y * 0.4:
		return -1.0
	return (_single_dmd.position.y + _single_dmd.size.y * 0.5) * 1920.0 / maxf(1.0, float(get_window().size.y))


## D-267: the game says how wide its play area is (half width / TABLE width).
func set_play_half_width(k: float) -> void:
	if absf(k - play_half_w) > 0.002:
		play_half_w = k
		if current_layout == "single" and is_instance_valid(_single_page):
			_place_single(Vector2(get_window().size))
	if current_layout == "single" and is_instance_valid(_single_page):
		_place_single(Vector2(get_window().size))


## D-314 (director): on a landscape single screen the DMD at the top centre is
## framed as a car's rear-view mirror: a thin dark rounded housing round it,
## a light edge on its glass, and a stalk up to the top of the screen. Not
## with the side panels (Tilt Breaker frames its own, D-266) or in portrait.
var _mirror: Control


func _mirror_rim(dmd_w: float) -> float:
	return maxf(4.0, roundf(dmd_w * 0.025))


func _place_mirror() -> void:
	var d := _single_dmd
	if not is_instance_valid(d) or not is_instance_valid(_single_page):
		return
	var win := Vector2(get_window().size)
	var on := win.x > win.y and d.visible and not side_panels
	if _mirror == null:
		_mirror = MirrorFrame.new()
		_mirror.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_single_page.add_child(_mirror)
	if _mirror.get_index() > d.get_index():
		_single_page.move_child(_mirror, d.get_index())   # under the DMD
	_mirror.visible = on
	if on:
		var rim := _mirror_rim(d.size.x)
		_mirror.position = Vector2.ZERO
		_mirror.size = win
		(_mirror as MirrorFrame).glass = Rect2(d.position, d.size)
		(_mirror as MirrorFrame).rim = rim
		_mirror.queue_redraw()


class MirrorFrame extends Control:
	var glass := Rect2()
	var rim := 6.0

	func _draw() -> void:
		var r := glass.grow(rim)
		var c := glass.get_center()
		# A minimal stalk up to the windscreen (the top of the screen).
		draw_rect(Rect2(c.x - rim * 0.4, 0.0, rim * 0.8, r.position.y + rim), Color("16181d"))
		# Housing: a dark rounded shell, lit along its top edge.
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("16181d")
		sb.set_corner_radius_all(int(rim * 2.2))
		sb.border_color = Color("2c3039")
		sb.set_border_width_all(int(maxf(1.0, rim * 0.25)))
		sb.border_width_top = int(maxf(1.0, rim * 0.4))
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = int(rim)
		sb.shadow_offset = Vector2(0, rim * 0.4)
		draw_style_box(sb, r)
		# The glass's edge: a thin light line just round the DMD.
		draw_rect(glass.grow(1.0), Color(0.75, 0.8, 0.88, 0.45), false, 1.0)


## D-291: hides the single screen's DMD box (a 2-player game shows its own).
## D-858: the TABLE then takes the room it left (the game picker hides it).
func show_single_dmd(on: bool) -> void:
	_single_dmd_on = on
	if is_instance_valid(_single_dmd):
		if _single_dmd.visible == on:
			return
		_single_dmd.visible = on
	_place_mirror()   # D-314
	if current_layout == "single" and is_instance_valid(_single_page):
		_place_single(Vector2(get_window().size))


func want_dmd_above(on: bool) -> void:
	dmd_above = on
	if current_layout == "single" and is_instance_valid(_single_page):
		_place_single(Vector2(get_window().size))


## D-255: a game that needs the 9:16 TABLE (Tilt Breaker's portrait playfield).
func want_portrait_table(on: bool) -> void:
	if current_layout == "single":
		set_flexible(not on)


## D-255: how much of the TABLE's top the DMD covers (base px), 0 if it doesn't.
func dmd_cover() -> float:
	if current_layout != "single" or not table_flex or dmd_above or side_panels:
		return 0.0
	if is_instance_valid(_single_dmd) and not _single_dmd.visible:
		return 0.0   # D-858: hidden (the game picker)
	var b := Vector2(table_base())
	if b.y >= b.x:
		return 0.0   # portrait: the DMD sits above the TABLE
	return minf(b.x, b.y * 16.0 / 9.0) * 0.25 / (float(Dmd.size.x) / Dmd.size.y) + 10.0


## The TABLE's base size (its 2D coordinates): TABLE_BASE, or the flexible shape.
func table_base() -> Vector2i:
	return table.size_2d_override


func _setup_single() -> void:
	table.size = TABLE_BASE
	table_flex = true   # D-255: every screen takes the area's shape; 9:16 games ask
	var root := get_window()
	if not OS.has_feature("android") and not OS.has_feature("web"):   # the page owns the canvas (D-270)
		root.mode = Window.MODE_WINDOWED
		root.title = "VPin Games"
		var mon := _layout_monitor()
		var area := DisplayServer.screen_get_usable_rect(mon)
		var want := Vector2i(1280, 720)
		if Config.cli.has("single-portrait"):
			want = Vector2i(450, 960)
		if Config.cli.has("single-size"):   # dev: --single-size=547x780, any screen shape (D-280)
			var wh := str(Config.cli["single-size"]).split("x")
			if wh.size() == 2:
				want = Vector2i(int(wh[0]), int(wh[1]))
		root.size = Vector2i(mini(want.x, area.size.x - 40), mini(want.y, area.size.y - 80))
		root.position = area.position + (area.size - root.size) / 2
		if Config.cli.has("single-size"):   # D-859: a dev size is kept whole, from the monitor's top left
			root.size = want
			root.position = area.position + Vector2i(0, 30)
		_recall(root, "single@%d" % mon)   # D-383
	_single_page = Control.new()
	_single_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_single_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_single_page)
	_outputs.append(_single_page)
	_single_portrait = -1
	_single_layout()
	Stereo.attach(_single_page)   # D-418: no-op unless stereo is on
	if not root.size_changed.is_connected(_single_layout):
		root.size_changed.connect(_single_layout)
	if not Input.joy_connection_changed.is_connected(_on_joy_changed):
		Input.joy_connection_changed.connect(_on_joy_changed)


func _on_joy_changed(_device: int, _connected: bool) -> void:
	if current_layout == "single":
		_single_portrait = -1   # rebuild: a gamepad hides the touch overlay
		_single_layout()


func _single_layout() -> void:
	if not is_instance_valid(_single_page):
		return
	var win := Vector2(get_window().size)
	var portrait := 1 if win.y > win.x else 0
	var touch := TouchControls.wanted() and (Input.get_connected_joypads().is_empty() or Config.cli.has("touch"))
	if portrait == _single_portrait and touch == _single_touch_on:
		_place_single(win)
		return
	_single_portrait = portrait
	_single_touch_on = touch
	for c in _single_page.get_children():
		_single_page.remove_child(c)   # gone now, not at the end of the frame
		c.queue_free()
	_touch = null
	_single_bar = null
	var bg := ColorRect.new()
	bg.color = Color.TRANSPARENT if _stereo_page else Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_single_page.add_child(bg)
	_single_bg = bg
	var t := ScreenView.new()
	t.name = "Table"
	t.opaque = not _stereo_page
	t.texture = table.get_texture()
	_single_page.add_child(t)
	_single_table = t
	for i in 2:   # D-266: frames, behind the panels
		var fr := TextureRect.new()
		fr.stretch_mode = TextureRect.STRETCH_SCALE   # D-276: the bezel shader tiles it
		fr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		var fm := ShaderMaterial.new()
		fm.shader = BEZEL_SHADER
		fr.material = fm
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fr.visible = false
		_single_page.add_child(fr)
		if i == 0:
			_frame_d = fr
		else:
			_frame_b = fr
	var bgv := ScreenView.new()   # D-265: the BACKGLASS, shown with side panels
	bgv.texture = backglass.get_texture()
	bgv.visible = false
	_single_page.add_child(bgv)
	_single_bgv = bgv
	var d := _web_dmd()
	d.name = "Dmd"
	_single_page.add_child(d)
	_single_dmd = d
	d.visible = _single_dmd_on
	if touch:
		_touch = TouchControls.new()
		_touch.table_view = t
		_touch.overlay = true
		_single_page.add_child(_touch)
		_single_page.add_child(_touch.pad)   # D-840: the virtual gamepad
		_single_page.add_child(_touch.toggle)
	_place_single(win)


## D-418: the single-screen page is drawn as the stereo overlay: no black
## backdrop and no black behind the TABLE, so each eye's 3D shows through.
func set_stereo_page(on: bool) -> void:
	_stereo_page = on
	if is_instance_valid(_single_bg):
		_single_bg.color = Color.TRANSPARENT if on else Color.BLACK
	if is_instance_valid(_single_table):
		_single_table.opaque = not on


## D-418: where a rectangle of the TABLE (base coordinates; null = all of it)
## is drawn in the single-screen window, as ScreenView fits the TABLE.
func table_rect_in_window(r: Variant = null) -> Rect2:
	var base := Vector2(table.size_2d_override)
	var rect: Rect2 = r if r != null else Rect2(Vector2.ZERO, base)
	var t := _single_table
	if not is_instance_valid(t) or base.x <= 0.0:
		return rect
	var s := minf(t.size.x / base.x, t.size.y / base.y)
	var origin := t.position + t.size * 0.5 - base * s * 0.5
	return Rect2(origin + rect.position * s, rect.size * s)


## D-254: the flexible TABLE takes its area's shape: base 1080 wide in portrait,
## 1080 high in landscape; rendered at the area's own pixels (at most 2x base).
func _shape_table(area: Vector2) -> void:
	var base := TABLE_BASE
	if table_flex and area.x > 1.0 and area.y > 1.0:
		if area.y >= area.x:
			base = Vector2i(1080, roundi(1080.0 * area.y / area.x))
		else:
			base = Vector2i(roundi(1080.0 * area.x / area.y), 1080)
		table.size = Vector2i(mini(roundi(area.x), base.x * 2), mini(roundi(area.y), base.y * 2))
	else:
		table.size = TABLE_BASE
	if table.size_2d_override != base:
		table.size_2d_override = base
		table_shape_changed.emit()
	if is_instance_valid(_single_table):
		_single_table.queue_redraw()   # draw the TABLE at its new shape


## Positions the DMD, the TABLE and the touch overlay for the window size.
func _place_single(win: Vector2) -> void:
	var d := _single_dmd
	var t := _single_table
	if not is_instance_valid(d) or not is_instance_valid(t):
		return
	_place_mirror.call_deferred()
	_dmd_solid(d, 1.0)
	_over_half = 0.0
	panels_x = 1.0
	right_panel = Rect2()
	var ratio := float(Dmd.size.x) / Dmd.size.y
	var shown := d.visible   # D-858: a hidden DMD leaves no room taken
	if win.y > win.x:
		var dh := win.x / ratio if shown else 0.0
		d.position = Vector2.ZERO
		d.size = Vector2(win.x, dh)
		t.position = Vector2(0, dh)
		t.size = Vector2(win.x, win.y - dh)
	else:
		# A quarter of the width of a 16:9 screen, centred at the top (D-255: was half).
		var dw := minf(win.x, win.y * 16.0 / 9.0) * 0.25
		var dh := dw / ratio
		d.position = Vector2((win.x - dw) * 0.5, 0)
		d.size = Vector2(dw, dh)
		# D-314: framed as the car's rear-view mirror, hung a little down.
		d.position.y = _mirror_rim(dw)
		for n in [_single_bgv, _frame_d, _frame_b]:
			if is_instance_valid(n):
				n.visible = false
		if table_flex and side_panels:
			# D-265/D-266: the game over the whole window. Each panel is centred
			# in the space beside the playfield (9:16 of the height, centred),
			# both on the same middle line, each in a frame.
			t.position = Vector2.ZERO
			t.size = win
			# D-267: the space beside the play area as the game reports it,
			# less a gap; each panel and its frame fit inside it.
			var half := win.x * play_half_w if play_half_w > 0.0 else win.y * 9.0 / 32.0
			var tight := _single_touch_on and not _play_left_on()   # D-881
			var gap := 0.0 if tight else win.x * 0.025
			var th := maxf(8.0, win.y * 0.026)   # D-276: thicker, for the bezel
			if tight:
				th = 0.0
			if _play_left_on():
				th = maxf(4.0, win.y * 0.013)   # D-806: half as thick
			var side_w := maxf(win.x * 0.5 - half - gap, 1.0)
			var room := maxf(side_w - th * 2.0 - win.x * 0.02, 1.0)
			if tight:   # D-881: no border and no empty space: the whole width beside the play area
				room = maxf(side_w, 1.0)
			var mid_y := win.y * 0.4
			var lw := minf(win.x * 0.26, room)
			if tight:
				lw = minf(room, win.y * 0.5 * ratio)
			var dsz := Vector2(lw, lw / ratio)
			d.position = Vector2(side_w * 0.5 - dsz.x * 0.5, mid_y - dsz.y * 0.5)
			d.size = dsz
			_over_half = 0.0
			if dmd_over_play:
				# D-722: the DMD over the top of the play area: 70 % of its width,
				# centred, three quarters solid. No frame; the left panel stays empty.
				var ow := half * 2.0 * DMD_OVER_WIDTH
				d.size = Vector2(ow, ow / ratio)
				# D-730: at the bottom, between the bombs' panel and the shield's.
				d.position = Vector2((win.x - ow) * 0.5, win.y * (1.0 - DMD_OVER_FOOT) - ow / ratio)
				_dmd_solid(d, DMD_OVER_SOLID)
				_over_half = half
			var bw := minf(win.x * 0.27, room)   # 10 % bigger than D-265
			if tight:
				bw = minf(room, win.y * 0.55 * 16.0 / 9.0)
			var bsz := Vector2(bw, bw * 9.0 / 16.0)
			var bpos := Vector2(win.x - side_w * 0.5 - bsz.x * 0.5, mid_y - bsz.y * 0.5)
			if _play_left_on() and not dmd_over_play:
				# D-806: everything right of the play area, the BACKGLASS over the
				# DMD, as wide as they can be (the same width), in the middle of it.
				var x0 := win.x * (play_center() + play_half_w) + gap
				var cw := maxf(win.x - x0 - gap - th * 2.0, 1.0)
				var between := gap
				var tall_k := 9.0 / 16.0 + 1.0 / ratio   # height per unit of width, the two together
				var w := minf(cw, (win.y * 0.92 - between - th * 4.0) / tall_k * PLAY_LEFT_PANELS)   # D-838
				bsz = Vector2(w, w * 9.0 / 16.0)
				dsz = Vector2(w, w / ratio)
				var top := (win.y - (bsz.y + dsz.y + between + th * 4.0)) * 0.5 + th
				var cx := x0 + th + cw * 0.5
				bpos = Vector2(cx - w * 0.5, top)
				d.position = Vector2(cx - w * 0.5, top + bsz.y + th * 2.0 + between)
				d.size = dsz
				panels_x = (bpos.x - th) / maxf(win.x, 1.0)   # D-821
			if is_instance_valid(_single_bgv):
				_single_bgv.position = bpos
				_single_bgv.size = bsz
				_single_bgv.visible = not dmd_over_play   # D-722: no BACKGLASS then
				if _single_bgv.visible:
					var framed := Rect2(bpos, bsz).grow(th)
					right_panel = Rect2(framed.position / win, framed.size / win)
			if panel_frame != null and not tight:
				for pair in ([] if dmd_over_play else [[_frame_d, Rect2(d.position, dsz)], [_frame_b, Rect2(bpos, bsz)]]):
					var fr: TextureRect = pair[0]
					var r: Rect2 = pair[1]
					fr.texture = panel_frame
					fr.position = r.position - Vector2(th, th)
					fr.size = r.size + Vector2(th, th) * 2.0
					fr.visible = true
					var fmat := fr.material as ShaderMaterial
					fmat.set_shader_parameter("rect_size", fr.size)
					fmat.set_shader_parameter("thickness", th)
					fmat.set_shader_parameter("tile_px", th * 3.0)
		elif table_flex and not dmd_above:   # the game fills the window, the DMD over its top (D-254)
			t.position = Vector2.ZERO
			t.size = win
		else:
			if not shown:
				dh = 0.0
			t.position = Vector2(0, dh)
			t.size = Vector2(win.x, win.y - dh)
	_shape_table(t.size)
	# D-278: one screen shows the BACKGLASS only in the side-panel layout;
	# otherwise it isn't drawn at all (a full 1920x1080 pass saved each frame).
	var bg_shown := is_instance_valid(_single_bgv) and _single_bgv.visible
	backglass.render_target_update_mode = SubViewport.UPDATE_ALWAYS if bg_shown else SubViewport.UPDATE_DISABLED
	var bar := _single_bar
	if is_instance_valid(_touch) and _touch.overlay:
		_touch.fit(win)   # D-840: the pad fills the page and lays itself out
	if is_instance_valid(bar) and is_instance_valid(_touch):
		_touch.fit(win)
		var bh := win.y * (0.42 if win.y > win.x else 0.6)
		bar.position = Vector2(0, win.y - bh)
		bar.size = Vector2(win.x, bh)


# --- vr: a 3D cabinet with the screens on it (D-164) ----------------------------
func _setup_vr() -> void:
	table.size = TABLE_BASE   # full resolution: it's read up close
	var root := get_window()
	if OS.has_feature("android"):
		_vr_cabinet()   # the headset owns the display (D-170)
		return
	root.mode = Window.MODE_WINDOWED
	root.title = "VPin Games - VR"
	var mon := _layout_monitor()
	var area := DisplayServer.screen_get_usable_rect(mon)
	root.size = Vector2i(mini(1280, area.size.x - 40), mini(720, area.size.y - 80))
	root.position = area.position + (area.size - root.size) / 2
	_vr_cabinet()


func _vr_cabinet() -> void:
	var cab := VrCabinet.new()
	cab.name = "VrCabinet"
	add_child(cab)
	_outputs.append(cab)
	cab.build(table.get_texture(), backglass.get_texture(), Dmd.texture())


# --- cabinet: fullscreen windows on separate monitors -------------------------
func _setup_cabinet(_two_screens: bool) -> void:
	var t_mon := _clamp_monitor(int(Config.get_value("display", "table_monitor")))
	var b_mon := _clamp_monitor(int(Config.get_value("display", "backglass_monitor")))
	var t_rect := _monitor_rect(t_mon)
	var t_rot := int(Config.get_value("display", "table_rotation"))
	if t_rot < 0:
		t_rot = 270 if t_rect.size.x > t_rect.size.y else 0
	_scale_render(Vector2i(t_rect.size.y, t_rect.size.x) if t_rot % 180 != 0 else t_rect.size)

	var root := get_window()
	root.mode = Window.MODE_WINDOWED
	root.title = "VPin Games"
	root.position = t_rect.position
	root.size = t_rect.size
	root.mode = Window.MODE_FULLSCREEN
	_add_view(root, table.get_texture(), t_rot, false)

	var bgw := _make_window("VPin Games Backglass", _monitor_rect(b_mon), true)
	var b_view := _add_view(bgw, backglass.get_texture(),
		int(Config.get_value("display", "backglass_rotation")), false)

	var sink := str(Config.get_value("display", "dmd_sink"))
	if sink == "hardware":
		return
	if dmd_in_backglass:
		_add_framed_dmd(bgw)
		return
	var d_mon := _clamp_monitor(int(Config.get_value("display", "dmd_monitor")))
	var dmw := _make_window("VPin Games DMD", _monitor_rect(d_mon), true)
	_add_view(dmw, Dmd.texture(), int(Config.get_value("display", "dmd_rotation")), true)


## The DMD inside the backglass window (D-080): full-screen art behind, the DMD
## at its dot aspect centred in the `dmd_region` box, in a bezel frame.
func _add_framed_dmd(win: Window) -> void:
	var r := str(Config.get_value("display", "dmd_region")).split_floats(",")
	if r.size() != 4:
		r = PackedFloat64Array([0.2, 0.755, 0.6, 0.216])
	var ws := Vector2(win.size)
	var box := Rect2(r[0] * ws.x, r[1] * ws.y, r[2] * ws.x, r[3] * ws.y)
	var aspect := float(Dmd.size.x) / float(Dmd.size.y)
	var dsize := Vector2(box.size.x, box.size.x / aspect)
	if dsize.y > box.size.y:
		dsize = Vector2(box.size.y * aspect, box.size.y)
	var drect := Rect2(box.get_center() - dsize * 0.5, dsize)
	var u := ws.y / 1080.0  # frame sizes in backglass base pixels
	# Outer bezel: gunmetal with a dark drop shadow.
	var bezel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0)
	sb.border_color = Color(0.2, 0.23, 0.29)
	sb.set_border_width_all(int(round(10 * u)))
	sb.set_corner_radius_all(int(round(10 * u)))
	sb.shadow_color = Color(0, 0, 0, 0.75)
	sb.shadow_size = int(round(14 * u))
	sb.anti_aliasing = true
	bezel.add_theme_stylebox_override("panel", sb)
	bezel.position = drect.position - Vector2(16, 16) * u
	bezel.size = drect.size + Vector2(32, 32) * u
	win.add_child(bezel)
	# Bright bevel on the bezel's outer edge.
	var bevel := Panel.new()
	var bv := StyleBoxFlat.new()
	bv.draw_center = false
	bv.border_color = Color(0.55, 0.6, 0.7)
	bv.set_border_width_all(maxi(1, int(round(2 * u))))
	bv.set_corner_radius_all(int(round(10 * u)))
	bv.anti_aliasing = true
	bevel.add_theme_stylebox_override("panel", bv)
	bevel.position = bezel.position
	bevel.size = bezel.size
	win.add_child(bevel)
	# Thin glowing inner trim around the glass.
	var trim := Panel.new()
	var tb := StyleBoxFlat.new()
	tb.draw_center = false
	tb.border_color = Color(0.3, 0.75, 1.0, 0.85)
	tb.set_border_width_all(maxi(1, int(round(2 * u))))
	tb.set_corner_radius_all(int(round(3 * u)))
	tb.shadow_color = Color(0.3, 0.75, 1.0, 0.35)
	tb.shadow_size = int(round(5 * u))
	trim.add_theme_stylebox_override("panel", tb)
	trim.position = drect.position - Vector2(5, 5) * u
	trim.size = drect.size + Vector2(10, 10) * u
	win.add_child(trim)
	var dv := _add_view(win, Dmd.texture(), 0, true)
	dv.set_anchors_preset(Control.PRESET_TOP_LEFT)
	dv.position = drect.position
	dv.size = drect.size


# --- helpers ------------------------------------------------------------------
func _make_window(title: String, rect: Rect2i, borderless: bool) -> Window:
	var w := Window.new()
	w.title = title
	w.position = rect.position
	w.size = rect.size
	w.borderless = borderless
	w.unfocusable = true  # keyboard focus stays on the TABLE window
	w.close_requested.connect(func(): pass)  # only the Exit button quits
	add_child(w)
	_outputs.append(w)
	return w


func _add_view(win: Window, tex: Texture2D, rot: int, dmd: bool) -> Control:
	var v: Control = ScreenView.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.texture = tex
	v.rotation_deg = rot
	if dmd:
		v.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var mat := ShaderMaterial.new()
		mat.shader = DMD_SHADER
		mat.set_shader_parameter("dots", Vector2(Dmd.size))
		mat.set_shader_parameter("tint", Dmd.color)
		mat.set_shader_parameter("mono", Dmd.mono)
		v.material = mat
	if win == get_window():
		add_child(v)  # Screens itself lives in the root window
		_outputs.append(v)
	else:
		win.add_child(v)  # freed together with its window
	return v


## Shows a big number on every monitor for a few seconds (Display Setup wizard).
## Numbers are 1-based, matching the operator menu.
func identify_monitors(seconds: float = 4.0) -> void:
	if is_headless():
		return
	for i in DisplayServer.get_screen_count():
		var r := _monitor_rect(i)
		var sz := Vector2i(560, 380)
		var w := Window.new()
		w.title = "VPin Games monitor %d" % (i + 1)
		w.borderless = true
		w.always_on_top = true
		w.unfocusable = true
		w.position = r.position + (r.size - sz) / 2
		w.size = sz
		var bg := ColorRect.new()
		bg.color = Color("ffd23e")
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		w.add_child(bg)
		var l := Label.new()
		l.text = "%d\n%dx%d" % [i + 1, r.size.x, r.size.y]
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 110)
		l.add_theme_color_override("font_color", Color.BLACK)
		w.add_child(l)
		add_child(w)
		get_tree().create_timer(seconds).timeout.connect(w.queue_free)


func monitor_count() -> int:
	return DisplayServer.get_screen_count()


func monitor_size(i: int) -> Vector2i:
	return DisplayServer.screen_get_size(i)


## Sets the TABLE internal resolution to match the output (render_scale=auto) or a fixed factor.
func _scale_render(output_px: Vector2i) -> void:
	var setting := str(Config.get_value("display", "render_scale"))
	var s := 1.0
	if setting == "auto":
		s = clampf(minf(float(output_px.x) / TABLE_BASE.x, float(output_px.y) / TABLE_BASE.y), 0.5, 2.0)
	elif setting.is_valid_float():
		s = clampf(setting.to_float(), 0.25, 2.0)
	table.size = Vector2i(roundi(TABLE_BASE.x * s), roundi(TABLE_BASE.y * s))


func _monitor_rect(i: int) -> Rect2i:
	return Rect2i(DisplayServer.screen_get_position(i), DisplayServer.screen_get_size(i))


func _clamp_monitor(i: int) -> int:
	return clampi(i, 0, DisplayServer.get_screen_count() - 1)
