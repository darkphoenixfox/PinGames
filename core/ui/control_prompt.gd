## D-824: one button or key, drawn: a keyboard key, a gamepad's face button
## (PlayStation shapes or Xbox letters), its D-pad, a shoulder or trigger, a
## small capsule (OPTIONS), a cabinet's round arcade button with its name, or a
## touch area. `pressed` shows it held (a tutorial's demo presses them in step).
## Build with `make(token, height)`; the spec comes from core/controls.gd.
extends Control

const Controls = preload("res://core/controls.gd")
const DotText = preload("res://core/ui/dot_text.gd")

var spec := {}
var h := 72.0
var pressed := false:
	set(v):
		if v != pressed:
			pressed = v
			queue_redraw()
var _glow := 0.0


static func make(token: String, height: float = 72.0, dev: String = "") -> Control:
	var p: Control = (load("res://core/ui/control_prompt.gd") as GDScript).new()
	p.spec = Controls.spec(token, dev)
	p.h = height
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size = p._measure()
	return p


func _font_px() -> int:
	var k := 0.26 if str(spec.get("kind", "")) == "cab" else 0.36   # a cabinet button's name sits under it, smaller
	return maxi(12, roundi(h * k / 12.0) * 12)


func _text_w(t: String, px: int) -> float:
	return DotText.font(px).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _measure() -> Vector2:
	var t := str(spec.get("text", ""))
	match str(spec.get("kind", "")):
		"key":
			if spec.has("dir"):
				return Vector2(h * (2.2 if spec.dir == "lr" else (2.2 if spec.dir == "all" else 1.0)), h * (1.0 if spec.dir != "all" else 1.0))
			return Vector2(maxf(h, _text_w(t, _font_px()) + h * 0.6), h)
		"face":
			return Vector2(h, h)
		"dpad":
			return Vector2(h * 1.15, h * 1.15)
		"shoulder":
			return Vector2(maxf(h * 1.3, _text_w(t, _font_px()) + h * 0.6), h * 0.8)
		"pill":
			return Vector2(_text_w(t, _font_px()) + h * 0.7, h * 0.7)
		"cab":
			var w := h * (2.2 if spec.get("pair", false) else 1.0)
			return Vector2(maxf(w, _text_w(t, _font_px()) + 8.0), h + _font_px() * 1.4)
		"touch":
			return Vector2(maxf(h * 1.6, _text_w(t, _font_px()) + h * 0.6), h)
		"tstick":   # D-840
			return Vector2(h * 1.15, h * 1.15)
		"tbtn":
			return Vector2(h, h)
	return Vector2(h, h)


func _process(delta: float) -> void:
	var target := 1.0 if pressed else 0.0
	if absf(_glow - target) > 0.01:
		_glow = move_toward(_glow, target, delta * 8.0)
		queue_redraw()


func _draw() -> void:
	var s := size
	var down := Vector2(0, h * 0.06 * _glow)
	var lit := Color(1.0, 0.85, 0.3).lerp(Color.WHITE, 0.3)
	match str(spec.get("kind", "")):
		"key":
			_keycap(Rect2(Vector2.ZERO, s), down)
		"face":
			_face(s, down)
		"dpad":
			_dpad(s, str(spec.get("dir", "")))
		"shoulder":
			var r := Rect2(Vector2(0, s.y * 0.1) + down, Vector2(s.x, s.y * 0.85))
			_round(r, s.y * 0.3, Color(0.22, 0.23, 0.28).lerp(lit, _glow * 0.6))
			_round(r.grow(-3), s.y * 0.26, Color(0.12, 0.12, 0.16).lerp(lit * 0.6, _glow * 0.6))
			_text(str(spec.get("text", "")), r.get_center(), Color.WHITE)
		"pill":
			var r := Rect2(down, s)
			_round(r, s.y * 0.5, Color(0.25, 0.26, 0.32).lerp(lit, _glow * 0.6))
			_round(r.grow(-3), s.y * 0.5 - 3, Color(0.1, 0.1, 0.14))
			_text(str(spec.get("text", "")), r.get_center(), Color.WHITE)
		"cab":
			_cab(s)
		"touch":
			var r := Rect2(Vector2.ZERO, s)
			_round(r, h * 0.2, Color(0.25, 0.55, 1.0, 0.25 + 0.35 * _glow))
			_round_line(r, h * 0.2, Color(0.4, 0.7, 1.0, 0.9))
			_text(str(spec.get("text", "")), r.get_center(), Color.WHITE)
		"tstick":
			_tstick(s, str(spec.get("dir", "")))
		"tbtn":
			_tbtn(s)
		_:
			pass


func _keycap(r: Rect2, down: Vector2) -> void:
	if spec.has("dir") and spec.dir in ["lr", "all"]:
		# Arrow keys: ← → (or the four, in their usual shape).
		var k := h * (0.5 if spec.dir == "all" else 1.0)
		var gap := 4.0
		var cells: Array = []
		if spec.dir == "lr":
			cells = [[Rect2(0, 0, h, h), "left"], [Rect2(h * 1.2, 0, h, h), "right"]]
		else:
			var x0 := (r.size.x - k * 3 - gap * 2) * 0.5
			cells = [[Rect2(x0 + k + gap, 0, k, k - gap * 0.5), "up"], [Rect2(x0, k, k, k), "left"],
				[Rect2(x0 + k + gap, k, k, k), "down"], [Rect2(x0 + (k + gap) * 2, k, k, k), "right"]]
		for c in cells:
			_one_key(c[0], str(c[1]), "")
		return
	_one_key(Rect2(down, r.size), str(spec.get("dir", "")), str(spec.get("text", "")))


func _one_key(r: Rect2, dir: String, text: String) -> void:
	var lit := _glow
	var rad := minf(r.size.x, r.size.y) * 0.16
	_round(r, rad, Color(0.45, 0.46, 0.52).lerp(Color(1.0, 0.8, 0.3), lit * 0.7))
	var top := Rect2(r.position + Vector2(r.size.x * 0.08, r.size.y * 0.06), r.size * Vector2(0.84, 0.74))
	_round(top, rad * 0.8, Color(0.85, 0.86, 0.9).lerp(Color(1.0, 0.95, 0.7), lit * 0.7))
	var ink := Color(0.1, 0.1, 0.14)
	if not dir.is_empty():
		_arrow(top.get_center(), dir, minf(top.size.x, top.size.y) * 0.32, ink)
	else:
		_text(text, top.get_center(), ink)


func _face(s: Vector2, down: Vector2) -> void:
	var c := s * 0.5 + down
	var r := s.x * 0.48
	var col: Color = spec.get("color", Color.WHITE)
	draw_circle(c, r, Color(0.08, 0.08, 0.11))
	draw_circle(c, r, col.lerp(Color.WHITE, 0.2 * _glow), false, maxf(2.0, r * 0.1), true)
	if _glow > 0.0:
		draw_circle(c, r * 0.9, Color(col, 0.35 * _glow))
	var k := r * 0.45
	var w := maxf(2.5, r * 0.14)
	match str(spec.get("shape", "")):
		"cross":
			draw_line(c + Vector2(-k, -k), c + Vector2(k, k), col, w, true)
			draw_line(c + Vector2(-k, k), c + Vector2(k, -k), col, w, true)
		"circle":
			draw_circle(c, k, col, false, w, true)
		"square":
			draw_rect(Rect2(c - Vector2(k, k) * 0.85, Vector2(k, k) * 1.7), col, false, w)
		"triangle":
			var pts := PackedVector2Array([c + Vector2(0, -k), c + Vector2(k * 0.95, k * 0.7), c + Vector2(-k * 0.95, k * 0.7), c + Vector2(0, -k)])
			draw_polyline(pts, col, w, true)
		_:
			_text(str(spec.get("text", "")), c, col)


func _dpad(s: Vector2, dir: String) -> void:
	var c := s * 0.5
	var arm := s.x * 0.32
	var half := s.x * 0.5
	var base := Color(0.2, 0.21, 0.26)
	var lit := Color(1.0, 0.82, 0.3)
	draw_rect(Rect2(c.x - arm * 0.5, 0, arm, s.y), base)
	draw_rect(Rect2(0, c.y - arm * 0.5, s.x, arm), base)
	var arms := {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}
	for d in arms:
		var on: bool = dir == d or (dir == "lr" and d in ["left", "right"]) or dir == "all"
		var v: Vector2 = arms[d]
		var tip := c + v * half * 0.66
		var col := Color(0.55, 0.56, 0.62)
		if on:
			col = Color(0.85, 0.86, 0.9).lerp(lit, _glow)
			var cell := Rect2(c + v * half * 0.5 - Vector2(arm, arm) * 0.5 + v * arm * 0.5, Vector2(arm, arm))
			draw_rect(cell, Color(lit, 0.25 + 0.5 * _glow))
		_arrow(tip, String(d), arm * 0.28, col)


func _cab(s: Vector2) -> void:
	var col: Color = spec.get("color", Color.WHITE)
	var px := _font_px()
	var r := h * 0.44
	var centres := [Vector2(s.x * 0.5, h * 0.5)]
	if spec.get("pair", false):
		centres = [Vector2(s.x * 0.5 - h * 0.6, h * 0.5), Vector2(s.x * 0.5 + h * 0.6, h * 0.5)]
	for c in centres:
		var cc: Vector2 = c + Vector2(0, h * 0.05 * _glow)
		draw_circle(c + Vector2(0, h * 0.06), r, Color(0.03, 0.03, 0.05))
		draw_circle(cc, r, Color(0.55, 0.56, 0.6))
		draw_circle(cc, r * 0.82, col.darkened(0.35 - 0.35 * _glow))
		draw_circle(cc - Vector2(r * 0.2, r * 0.25), r * 0.4, Color(1, 1, 1, 0.25 + 0.25 * _glow))
		if _glow > 0.0:
			draw_circle(cc, r * 1.15, Color(col, 0.25 * _glow), false, 4.0, true)
	_text(str(spec.get("text", "")), Vector2(s.x * 0.5, h + px * 0.75), Color.WHITE, px)


func _arrow(c: Vector2, dir: String, k: float, col: Color) -> void:
	var v := {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}.get(dir, Vector2.RIGHT) as Vector2
	var p := Vector2(-v.y, v.x)
	draw_colored_polygon(PackedVector2Array([c + v * k, c - v * k * 0.7 + p * k, c - v * k * 0.7 - p * k]), col)


func _text(t: String, c: Vector2, col: Color, px: int = -1) -> void:
	if t.is_empty():
		return
	if px < 0:
		px = _font_px()
	var f := DotText.font(px)
	var sz := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	draw_string(f, Vector2(c.x - sz.x * 0.5, c.y - sz.y * 0.5 + f.get_ascent(px)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## D-840: the touch overlay's stick: a glass ring, its knob pushed the way
## shown (both ways for "lr", all four for "all": a ghost knob each way).
func _tstick(s: Vector2, dir: String) -> void:
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.48
	var blue := Color(0.35, 0.65, 1.0)
	draw_circle(c, r, Color(0.04, 0.06, 0.1, 0.55), true, -1.0, true)
	draw_arc(c, r - 1.5, 0.0, TAU, 64, Color(1, 1, 1, 0.55), 3.0, true)
	var dirs := {"left": [Vector2.LEFT], "right": [Vector2.RIGHT], "up": [Vector2.UP], "down": [Vector2.DOWN],
		"lr": [Vector2.LEFT, Vector2.RIGHT], "all": [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]}
	var ds: Array = dirs.get(dir, [])
	for d in ds:   # the arrowheads the way to push
		var p := c + (d as Vector2) * r * 0.78
		var k := r * 0.13
		var side := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([p + d * k, p - d * k * 0.6 + side * k * 1.1, p - d * k * 0.6 - side * k * 1.1]),
			Color(1, 1, 1, 0.85))
	var kr := r * 0.46
	var push := r * 0.32 * _glow
	if ds.size() == 1:
		c += (ds[0] as Vector2) * push
	var lit := Color(0.85, 0.88, 0.95).lerp(blue, _glow)
	draw_circle(c, kr, Color(lit, 0.85), true, -1.0, true)
	draw_arc(c, kr - 1.0, 0.0, TAU, 40, Color(1, 1, 1, 0.9), 2.0, true)


## D-840: a touch A / B button: a glass disc with its letter, in its colour.
func _tbtn(s: Vector2) -> void:
	var c := s * 0.5
	var r := minf(s.x, s.y) * 0.48 * (1.0 - 0.06 * _glow)
	var col: Color = spec.get("color", Color.WHITE)
	if _glow > 0.01:
		draw_circle(c, r * 1.18, Color(col, 0.25 * _glow), true, -1.0, true)
	draw_circle(c, r, Color(0.04, 0.06, 0.1, 0.6).lerp(Color(col, 0.75), _glow), true, -1.0, true)
	draw_arc(c, r - 1.5, 0.0, TAU, 48, Color(col.lerp(Color.WHITE, 0.5), 0.95), 3.0, true)
	_text(str(spec.get("text", "")), c, col.lerp(Color.WHITE, 0.55 + 0.45 * _glow), maxi(12, roundi(h * 0.5 / 12.0) * 12))


func _round(r: Rect2, rad: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(maxf(rad, 0.0)))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _round_line(r: Rect2, rad: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(rad))
	draw_style_box(sb, r)
