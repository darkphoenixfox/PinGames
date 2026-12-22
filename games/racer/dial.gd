## TURBO RUN dashboard dial (D-103), in the director's reference style: an
## arc of segments that start as thin dashes and grow into thick blocks, lit up
## to the current value, with a needle from a ring hub. Used for the
## speedometer and the tachometer. Flat, unantialiased, pixel HUD.
## Numbers sit inside the arc; the red zone (from `red_from`) lights red.
extends Control

const UI = preload("res://core/ui/ui.gd")

const SWEEP_FROM := deg_to_rad(155.0)   # lower left (screen angles, y down)
const SWEEP_TO := deg_to_rad(365.0)     # just past the right
const DIM := Color(0.08, 0.1, 0.15, 0.85)
const RED := Color("ff3b4f")

var radius := 160.0
var segments := 24
var value := 0.0              # 0..1
var red_from := 2.0           # 0..1, > 1 = no red zone
var lit := UI.CYAN
## Perfect-shift band (D-116), 0..1 of the dial; drawn green. Empty = none.
var good_from := 2.0:
	set(v):
		if v != good_from:
			good_from = v
			queue_redraw()
var good_to := 2.0:
	set(v):
		if v != good_to:
			good_to = v
			queue_redraw()
const GOOD := Color("4fff7a")
var labels: Array = []        # [[fraction, text], ...]
## D-197 shift lamp: a round red light inside the dial (`lamp_at`, local
## position; none while it is Vector2.INF). `lamp_on` lights it.
var lamp_at := Vector2.INF:
	set(v):
		lamp_at = v
		queue_redraw()
var lamp_on := false:
	set(v):
		if v != lamp_on:
			lamp_on = v
			queue_redraw()
const LAMP_RADIUS := 18.0
## D-926: HD graphics draw a rendered gauge instead (chrome, glass, a scale of
## its own: `skin`, "tacho" or "speedo"). The pixel modes keep the drawing below.
const HD_DIR := "res://assets/textures/racer/hud/"
const HD_BASE := 864.0 / 768.0 * 1.02    # gauge.png's half size, in outer radii (it has room for a shadow)
const HD_FACE := 1.02                    # the other pictures' half size
var hd := false
var skin := "speedo"
var night := 0.0:             # 0..1: the face goes dark, the scale stays lit
	set(v):
		if hd and absf(v - night) > 0.01:
			night = v
			queue_redraw()
var readout := -1             # HD: the digital number in the window (-1 = none)
var readout_color := Color("9fe8ff")
var _tex := {}
var _arc: ColorRect           # the lit track, between the face and the needle
var _top: Control             # lamp, digits, needle, glass
var _hub := Vector2.ZERO


func setup(r: float, segs: int, label_list: Array, red: float = 2.0, colour: Color = UI.CYAN) -> void:
	radius = r
	segments = segs
	labels = label_list
	red_from = red
	lit = colour
	_hub = Vector2(r + 6.0, r + 6.0)
	custom_minimum_size = _box()
	for l in labels:
		var lab := UI.label(str(l[1]), 24, UI.WHITE)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.custom_minimum_size = Vector2(80, 0)
		var a := _angle(float(l[0]))
		var p := _hub + Vector2(cos(a), sin(a)) * (r * 0.64)
		lab.position = p - Vector2(40, 12)
		lab.set_meta("dial_f", float(l[0]))
		add_child(lab)


## D-291: a smaller (or bigger) dial; its number labels keep their text size.
func set_radius(r: float) -> void:
	radius = r
	_hub = Vector2(r + 6.0, r + 6.0)
	custom_minimum_size = _box()
	size = custom_minimum_size
	_place_hd()
	for c in get_children():
		if c.has_meta("dial_f"):
			(c as Control).position = label_pos(float(c.get_meta("dial_f"))) - Vector2(40, 12)
	queue_redraw()


## The space it takes: the arc's, or in HD the whole round gauge's.
func _box() -> Vector2:
	if hd:
		return Vector2.ONE * (radius + 6.0) * 2.0
	return Vector2(radius * 2.0 + 12.0, radius + 6.0 + radius * sin(PI - SWEEP_FROM) + 30.0)


## D-926: to the rendered gauge or back.
func set_hd(on: bool) -> void:
	if on == hd:
		return
	hd = on
	if on and _arc == null:
		for n in ["gauge", skin, "needle", "needle_shadow", "hub", "lamp_off", "lamp_on", "glass", "digits"]:
			_tex[n] = load(HD_DIR + n + ".png")
		_arc = ColorRect.new()
		_arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load("res://games/racer/shaders/gauge_arc.gdshader")
		m.set_shader_parameter("sweep_from", SWEEP_FROM)
		m.set_shader_parameter("sweep_to", SWEEP_TO)
		_arc.material = m
		add_child(_arc)
		_top = Control.new()
		_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_top.draw.connect(_draw_top)
		add_child(_top)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if on else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	if _arc != null:
		_arc.visible = on
		_top.visible = on
	for c in get_children():
		if c.has_meta("dial_f"):   # (the scale has its own numbers)
			(c as Control).visible = not on
	custom_minimum_size = _box()
	_place_hd()
	queue_redraw()


func _place_hd() -> void:
	if _arc != null:
		_arc.position = Vector2.ZERO
		_arc.size = Vector2.ONE * (radius + 6.0) * 2.0


func set_readout(n: int, col: Color) -> void:
	if n != readout or col != readout_color:
		readout = n
		readout_color = col
		if hd:
			queue_redraw()


func _picture(on: Control, tex: String, half: float, tint := Color.WHITE, at := Vector2.INF) -> void:
	var c := _hub if at == Vector2.INF else at
	on.draw_texture_rect(_tex[tex], Rect2(c - Vector2.ONE * half, Vector2.ONE * half * 2.0), false, tint)


func _draw_hd() -> void:
	var r := radius + 6.0
	var day := lerpf(1.0, 0.62, night)
	_picture(self, "gauge", r * HD_BASE, Color(day, day, day))
	_picture(self, skin, r * HD_FACE)
	var m := _arc.material as ShaderMaterial
	m.set_shader_parameter("value", value)
	m.set_shader_parameter("red_from", red_from)
	m.set_shader_parameter("good_from", good_from)
	m.set_shader_parameter("good_to", good_to)
	m.set_shader_parameter("lit", lit)
	_top.queue_redraw()


## D-926: a glass tube in a steel rim, for HD's bars (nitro, 2P's revs):
## `parts` = [[from, to, colour], ...] in 0..1 of its width, lit up to `v`.
static func draw_tube(on: CanvasItem, box: Rect2, v: float, parts: Array) -> void:
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color(0.02, 0.025, 0.035, 0.92)
	rim.border_color = Color(0.62, 0.66, 0.73)
	rim.set_border_width_all(2)
	rim.set_corner_radius_all(int(box.size.y * 0.5))
	rim.shadow_color = Color(0, 0, 0, 0.4)
	rim.shadow_size = 4
	on.draw_style_box(rim, box)
	var inner := box.grow_individual(-box.size.y * 0.4, -4.0, -box.size.y * 0.4, -4.0)
	for p in parts:
		var a := float(p[0])
		var b := float(p[1])
		var c: Color = p[2]
		for lit_part in [false, true]:
			var to := minf(b, v) if lit_part else b
			if to <= a:
				continue
			var r := Rect2(inner.position + Vector2(inner.size.x * a, 0), Vector2(inner.size.x * (to - a), inner.size.y))
			on.draw_rect(r, c if lit_part else Color(c.darkened(0.78), 0.9))
			if lit_part:   # brightest along its upper middle, as a lit tube
				on.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.2), Vector2(r.size.x, r.size.y * 0.3)), Color(1, 1, 1, 0.45))


func _draw_top() -> void:
	var r := radius + 6.0
	var day := lerpf(1.0, 0.72, night)
	if lamp_at != Vector2.INF:
		var lr := r * 0.125
		var at := _hub + Vector2(0.52, 0.50) * r   # clear of the numbers and the needle
		if lamp_on:
			for k in 4:   # its glow on the face
				_top.draw_circle(at, lr * (1.15 + 0.35 * k), Color(1.0, 0.1, 0.06, 0.13), true, -1.0, true)
		_picture(_top, "lamp_on" if lamp_on else "lamp_off", lr, Color.WHITE if lamp_on else Color(day, day, day), at)
	if readout >= 0:   # three digits in the window, the unlit segments showing faintly
		var h := r * 0.27
		var w := h * 96.0 / 144.0
		var s := str(mini(readout, 999)).lpad(3)
		for i in 3:
			var box := Rect2(_hub + Vector2((i - 1.5) * w * 0.94, r * 0.52 - h * 0.5), Vector2(w, h))
			_top.draw_texture_rect_region(_tex.digits, box, Rect2(960, 0, 96, 144), Color(readout_color, 0.09))
			if s[i] != " ":
				_top.draw_texture_rect_region(_tex.digits, box, Rect2(96 * int(s[i]), 0, 96, 144), readout_color)
	# The needle over its shadow; the hub sits 0.23 of the picture's 1.08 radii along it.
	var k := r / (768.0 / 1.08)
	for p in [["needle_shadow", Vector2(0.018, 0.035) * r], ["needle", Vector2.ZERO]]:
		_top.draw_set_transform(_hub + (p[1] as Vector2), _angle(value), Vector2.ONE * k)
		_top.draw_texture(_tex[p[0]], Vector2(-0.23 / 1.08 * 768.0, -48.0))
	_top.draw_set_transform(Vector2.ZERO)
	_picture(_top, "hub", r * 0.17, Color(day, day, day))
	_picture(_top, "glass", r * HD_FACE, Color(1, 1, 1, lerpf(1.0, 0.45, night)))


func hub() -> Vector2:
	return _hub


## Where a label at dial fraction `f` sits (local).
func label_pos(f: float) -> Vector2:
	var a := _angle(f)
	return _hub + Vector2(cos(a), sin(a)) * (radius * 0.64)


## A point on the arc's segments at fraction `f` (local), for pointing at it.
func arc_point(f: float) -> Vector2:
	var a := _angle(f)
	return _hub + Vector2(cos(a), sin(a)) * (radius * 0.9)


func set_value(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if is_equal_approx(v, value):
		return
	value = v
	queue_redraw()


func _angle(f: float) -> float:
	return lerpf(SWEEP_FROM, SWEEP_TO, f)


func _draw() -> void:
	if hd:
		_draw_hd()
		return
	var step := (SWEEP_TO - SWEEP_FROM) / segments
	for i in segments:
		var f := (i + 0.5) / segments
		# Thin short dashes at the low end, thick long blocks at the top end.
		var k := clampf((f - 0.15) / 0.85, 0.0, 1.0)
		var depth := radius * lerpf(0.06, 0.2, k)
		var gap := step * lerpf(0.55, 0.2, k)
		var a0 := SWEEP_FROM + i * step + gap * 0.5
		var a1 := SWEEP_FROM + (i + 1) * step - gap * 0.5
		var r0 := radius - depth
		var on := value >= (float(i) + 0.5) / segments
		var col := DIM
		var good := f >= good_from and f < good_to
		if on:
			col = RED if f >= red_from else (GOOD if good else lit)
		elif f >= red_from:
			col = RED.darkened(0.7)
		elif good:
			col = GOOD.darkened(0.65)
		draw_colored_polygon(PackedVector2Array([
			_hub + Vector2(cos(a0), sin(a0)) * r0, _hub + Vector2(cos(a0), sin(a0)) * radius,
			_hub + Vector2(cos(a1), sin(a1)) * radius, _hub + Vector2(cos(a1), sin(a1)) * r0]), col)
	# Shift lamp (D-197): a chrome ring, dark red glass when off; burning red
	# with a glow when on.
	if lamp_at != Vector2.INF:
		var lamp_r := LAMP_RADIUS * clampf(radius / 150.0, 0.6, 1.0)   # (smaller dials, D-291)
		draw_circle(lamp_at, lamp_r + 3.0, Color(0.55, 0.57, 0.62), true, -1.0, false)
		draw_circle(lamp_at, lamp_r, Color(0.08, 0.02, 0.03), true, -1.0, false)
		if lamp_on:
			draw_circle(lamp_at, lamp_r * 1.9, Color(1.0, 0.15, 0.1, 0.25), true, -1.0, false)
			draw_circle(lamp_at, lamp_r, Color("ff2a2a"), true, -1.0, false)
			draw_circle(lamp_at + Vector2(-5, -5), lamp_r * 0.45, Color(1.0, 0.75, 0.7), true, -1.0, false)
		else:
			draw_circle(lamp_at, lamp_r - 2.0, Color(0.32, 0.05, 0.06), true, -1.0, false)
			draw_circle(lamp_at + Vector2(-5, -5), lamp_r * 0.3, Color(0.6, 0.3, 0.32), true, -1.0, false)
	# Needle: a tapered blade from the hub, plus the ring hub.
	var a := _angle(value)
	var dir := Vector2(cos(a), sin(a))
	var side := Vector2(-dir.y, dir.x)
	var hr := radius * 0.07
	var tip := _hub + dir * radius * 0.9
	draw_colored_polygon(PackedVector2Array([_hub + side * hr * 0.8, tip, _hub - side * hr * 0.8]), UI.WHITE)
	draw_circle(_hub, hr * 1.4, UI.WHITE, true, -1.0, false)
	draw_circle(_hub, hr * 0.7, Color(0.05, 0.05, 0.08), true, -1.0, false)
