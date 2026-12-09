## D-876: one of the jukebox's player keys: its icon drawn here (the pixel
## font has no such signs), its name under it. `focused`: the cursor is on it
## (a light frame); `lit`: a mode that is on (RANDOM, REPEAT), in `accent`.
## A click or a touch on it calls `pressed_cb`.
extends Control

const UI = preload("res://core/ui/ui.gd")

var kind := "play"             # prev, play, pause, next, stop, random, repeat
var focused := false
var lit := false
var accent := Color(1.0, 0.82, 0.24)
var pressed_cb: Callable
var _name: Label
var _flash := 0.0


func setup(p_kind: String, text: String, text_px: int) -> void:
	kind = p_kind
	mouse_filter = Control.MOUSE_FILTER_STOP
	_name = UI.label(text, text_px, UI.GREY)
	_name.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_name.offset_top = -text_px - 6
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name)


func set_text(text: String) -> void:
	_name.text = text


## The key was used (by the cursor or a touch): a short flash.
func flash() -> void:
	_flash = 1.0


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		accept_event()
		if pressed_cb.is_valid():
			pressed_cb.call()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 4.0)
	UI.set_color(_name, accent if lit else (UI.WHITE if focused else UI.GREY))
	queue_redraw()


func _draw() -> void:
	var text_h := _name.size.y + 6.0 if _name else 0.0
	var box := Rect2(Vector2.ZERO, Vector2(size.x, size.y - text_h))
	var c := box.get_center()
	var s := minf(box.size.x, box.size.y) * 0.5 * 0.62   # the icon's half size
	# The key itself: a dark rounded cap, its frame lit when focused.
	var cap := StyleBoxFlat.new()
	cap.bg_color = Color(1, 1, 1, 0.06 + 0.18 * _flash)
	cap.set_corner_radius_all(int(box.size.y * 0.22))
	cap.border_color = Color(1, 1, 1, 0.75) if focused else Color(1, 1, 1, 0.14)
	cap.set_border_width_all(3 if focused else 2)
	draw_style_box(cap, box.grow(-4.0))
	var col: Color = accent if lit else (Color.WHITE if focused else Color(0.82, 0.84, 0.9))
	match kind:
		"play":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.7, -s), c + Vector2(s, 0), c + Vector2(-s * 0.7, s)]), col)
		"pause":
			draw_rect(Rect2(c + Vector2(-s * 0.75, -s), Vector2(s * 0.55, s * 2.0)), col)
			draw_rect(Rect2(c + Vector2(s * 0.2, -s), Vector2(s * 0.55, s * 2.0)), col)
		"stop":
			draw_rect(Rect2(c - Vector2(s, s) * 0.85, Vector2(s, s) * 1.7), col)
		"prev", "next":   # two triangles to a bar (mirrored for PREVIOUS)
			var d := -1.0 if kind == "prev" else 1.0
			for k in 2:
				var x0 := -s + k * s * 0.85
				draw_colored_polygon(PackedVector2Array([c + Vector2(d * x0, -s * 0.8), c + Vector2(d * (x0 + s * 0.85), 0.0),
					c + Vector2(d * x0, s * 0.8)]), col)
			var bx := s * 0.7 if d > 0.0 else -s * 0.92
			draw_rect(Rect2(c + Vector2(bx, -s * 0.8), Vector2(s * 0.22, s * 1.6)), col)
		"random":   # two arrows crossing
			var w := maxf(3.0, s * 0.2)
			var a0 := c + Vector2(-s, s * 0.6)
			var a1 := c + Vector2(s * 0.7, -s * 0.6)
			var b0 := c + Vector2(-s, -s * 0.6)
			var b1 := c + Vector2(s * 0.7, s * 0.6)
			draw_line(a0, a1, col, w)
			draw_line(b0, b1, col, w)
			for p in [a1, b1]:
				var dir: Vector2 = ((p as Vector2) - (a0 if p == a1 else b0)).normalized()
				var n := Vector2(-dir.y, dir.x)
				draw_colored_polygon(PackedVector2Array([p + dir * s * 0.45, p + n * s * 0.35, p - n * s * 0.35]), col)
		"repeat":   # a loop with an arrowhead
			var w2 := maxf(3.0, s * 0.2)
			draw_arc(c, s * 0.8, deg_to_rad(-60.0), deg_to_rad(240.0), 24, col, w2)
			var end := c + Vector2.from_angle(deg_to_rad(-60.0)) * s * 0.8
			var t := Vector2.from_angle(deg_to_rad(-60.0) - PI * 0.5)   # along the arc, at its start, backwards
			var nn := Vector2(-t.y, t.x)
			draw_colored_polygon(PackedVector2Array([end - t * s * 0.45, end + nn * s * 0.38, end - nn * s * 0.38]), col)
