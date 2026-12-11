## The touch overlay as a virtual gamepad (D-840): a sliding analog stick at
## the bottom left, A and B at the bottom right, and BACK and START at the
## vertical middle of the left and right edges (D-841). Frosted glass: a dark see-through fill, a
## thin bright rim, the letters in white; a held button fills with its colour
## and glows.
## The stick floats: a touch anywhere in the lower left of the screen puts it
## under the finger, and a finger that slides past its rim drags the base along
## (it never loses the finger). Let go, it glides back to its resting place.
## It drives the same actions as a real pad's stick (D-560): flip_l / flip_r /
## up / down past half way, and `CabinetInput.touch_stick` for the games that
## read it as an analog axis (steer_axis, lift_axis). A = LAUNCH (Cross),
## B = BACK (Circle), START = START, BACK = EXIT (Triangle: leaves a game,
## asking first).
## Sizes follow the screen's short side; the controls keep out of the
## display's cut-outs and rounded corners (the safe area).
## The owner (core/touch_controls.gd) presses and releases the actions:
## `changed(action, on)`.
extends Control

signal changed(action: StringName, on: bool)

const FONT = preload("res://assets/fonts/pinpixel.ttf")   # solid, crisp at multiples of 12 (D-060)

const DEAD := 0.15        # the stick's dead zone (a share of its throw)
const ON := 0.5           # a direction is pressed past this ...
const OFF := 0.4          # ... and let go under this
const FULL := 0.8         # D-880: the throw that counts as full (a share of the base's radius)
const KNOB := 0.46        # the knob's radius, a share of the base's
const RIM := Color(1, 1, 1)
const GLASS := Color(0.04, 0.06, 0.1)
const STICK_TINT := Color(0.35, 0.65, 1.0)
const A_TINT := Color(0.3, 0.88, 0.55)
const B_TINT := Color(1.0, 0.38, 0.38)
const PILL_TINT := Color(0.75, 0.78, 0.86)
const MOUSE := -100       # pointer id of mouse clicks (--touch on a PC)

## [action, label key, colour]; their places come from `_place()`.
const BUTTONS := [
	[&"launch", "TOUCH_A", A_TINT],
	[&"back", "TOUCH_B", B_TINT],
	[&"exit", "TOUCH_BACK", PILL_TINT],
	[&"start", "TOUCH_START", PILL_TINT],
]

var hint := 0.0:          # 0 at rest .. 1 shown brighter (show_hint)
	set(v):
		hint = v
		queue_redraw()
var _r := 100.0           # the stick base's radius
var _rest := Vector2.ZERO # where the stick waits
var _base := Vector2.ZERO
var _knob := Vector2.ZERO # the knob's offset from the base, at most _r
var _stick_finger := -1000
var _stick_lit := 0.0
var _dirs := {&"flip_l": false, &"flip_r": false, &"up": false, &"down": false}
var _btn := {}            # action -> {"c": centre, "r": radius (or "rect" for a pill), "text", "tint", "lit"}
var _fingers := {}        # pointer index -> action held by it (buttons)
var _font_px := 24
var _tween: Tween
var _glide: Tween          # the stick going back to rest


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for b in BUTTONS:
		_btn[b[0]] = {"c": Vector2.ZERO, "r": 0.0, "rect": Rect2(), "text": tr(b[1]), "tint": b[2], "lit": 0.0}
	resized.connect(_place)


## Brighter for a few seconds (a game starting), then back to rest.
func show_hint() -> void:
	if _tween != null:
		_tween.kill()
	if not is_inside_tree():
		return
	_tween = create_tween()
	_tween.tween_property(self, "hint", 1.0, 0.25)
	_tween.tween_interval(3.0)
	_tween.tween_property(self, "hint", 0.0, 0.6)


## The display's cut-outs and rounded corners, as insets from the window's
## edges (left, top, right, bottom). Zero where the window isn't the screen.
func _insets() -> Array:
	if not (OS.has_feature("android") or OS.has_feature("web")):
		return [0.0, 0.0, 0.0, 0.0]
	var win := get_window()
	if win == null:
		return [0.0, 0.0, 0.0, 0.0]
	var screen := Vector2(DisplayServer.screen_get_size(win.current_screen))
	if not Vector2(win.size).is_equal_approx(screen):
		return [0.0, 0.0, 0.0, 0.0]
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return [0.0, 0.0, 0.0, 0.0]
	return [maxf(0.0, safe.position.x), maxf(0.0, safe.position.y),
		maxf(0.0, screen.x - safe.end.x), maxf(0.0, screen.y - safe.end.y)]


## Lays the controls out for this window: larger on a phone held upright
## (the short side is the width), all clear of the edges and of each other.
func _place() -> void:
	var w := size.x
	var h := size.y
	if w <= 1.0 or h <= 1.0:
		return
	var portrait := h > w
	var s := minf(w, h)
	var ins := _insets()
	var m := roundf(s * 0.045)
	var left: float = m + ins[0]
	var right: float = w - m - ins[2]
	var bottom: float = h - m - ins[3]
	_r = roundf(clampf(s * (0.1 if portrait else 0.092), 40.0, 190.0))   # D-880: smaller, so a short slide reaches the full throw
	_rest = Vector2(left + _r * 1.1, bottom - _r * 1.1)
	if _stick_finger == -1000:
		_base = _rest
	var ra := roundf(clampf(s * (0.088 if portrait else 0.08), 34.0, 170.0))
	# A low and in from the edge, B up and to its right (a pad's A and B).
	var b_c := Vector2(right - ra * 1.05, bottom - ra * 2.55)
	var a_c := b_c + Vector2(-ra * 1.95, ra * 1.5)
	_btn[&"launch"].c = a_c
	_btn[&"launch"].r = ra
	_btn[&"back"].c = b_c
	_btn[&"back"].r = ra
	# D-841: BACK and START: small, quiet capsules at the vertical middle of
	# the left and right edges (the bottom middle is where some DMDs are).
	var ph := roundf(clampf(s * 0.062, 32.0, 96.0))
	_font_px = maxi(12, int(ph * 0.5 / 12.0) * 12)
	var text_w := 0.0
	for act in [&"exit", &"start"]:
		text_w = maxf(text_w, FONT.get_string_size(str(_btn[act].text), HORIZONTAL_ALIGNMENT_LEFT, -1, _font_px).x)
	var pw := maxf(text_w + ph * 0.9, ph * 2.4)
	var py := roundf(h * 0.5 - ph * 0.5)
	_btn[&"exit"].rect = Rect2(Vector2(left, py), Vector2(pw, ph))
	_btn[&"start"].rect = Rect2(Vector2(right - pw, py), Vector2(pw, ph))
	for act in [&"exit", &"start"]:
		_btn[act].c = (_btn[act].rect as Rect2).get_center()
	queue_redraw()


# --- input ---------------------------------------------------------------------

## A finger went down, moved or lifted (TouchControls passes every event on).
func handle(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		return _finger(t.index, t.position, t.pressed, true)
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		return _finger(d.index, d.position, true, false)
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			return _finger(MOUSE, mb.position, mb.pressed, true)
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION \
			and (_stick_finger == MOUSE or _fingers.has(MOUSE)):
		return _finger(MOUSE, (event as InputEventMouseMotion).position, true, false)
	return false


func _finger(index: int, pos: Vector2, down: bool, edge: bool) -> bool:
	pos -= global_position
	if index == _stick_finger:
		if down:
			_drag_stick(pos)
		else:
			_end_stick()
		return true
	var before: StringName = _fingers.get(index, &"")
	var now: StringName = _button_at(pos) if down else &""
	if edge and down and now == &"" and before == &"" and _in_stick_zone(pos):
		_start_stick(index, pos)
		return true
	if not edge and before == &"" and now != &"":
		now = &""   # a finger sliding in from the game area doesn't press
	if now == before:
		return now != &""
	if before != &"":
		_fingers.erase(index)
		if not _fingers.values().has(before):
			_set_button(before, false)
	if now != &"":
		_fingers[index] = now
		_set_button(now, true)
		if index != MOUSE:
			Input.vibrate_handheld(12)
	return true


func _button_at(pos: Vector2) -> StringName:
	for act in _btn:
		var b: Dictionary = _btn[act]
		if (b.rect as Rect2).has_area():
			if (b.rect as Rect2).grow((b.rect as Rect2).size.y * 0.25).has_point(pos):
				return act
		elif pos.distance_to(b.c) <= float(b.r) * 1.25:   # a generous target
			return act
	return &""


## The stick answers anywhere on the left of the bottom part of the screen.
func _in_stick_zone(pos: Vector2) -> bool:
	var top := size.y * (0.45 if size.y > size.x else 0.3)
	return pos.x < size.x * 0.5 and pos.y > top


func _start_stick(index: int, pos: Vector2) -> void:
	if _tween != null and hint > 0.0:   # touched: the hint goes
		_tween.kill()
		_tween = create_tween()
		_tween.tween_property(self, "hint", 0.0, 0.4)
	if _glide != null:
		_glide.kill()
	_stick_finger = index
	_base = _clamp_base(pos)
	_knob = pos - _base
	_stick_lit = 1.0
	_stick_value()


func _drag_stick(pos: Vector2) -> void:
	var off := pos - _base
	if off.length() > _r:   # sliding: the base follows the finger
		_base = _clamp_base(pos - off.normalized() * _r)
		off = pos - _base
	_knob = off.limit_length(_r)
	_stick_value()


func _end_stick() -> void:
	_stick_finger = -1000
	_knob = Vector2.ZERO
	_stick_lit = 0.0
	_stick_value()
	if not is_inside_tree():
		_base = _rest
		return
	if _glide != null:
		_glide.kill()
	_glide = create_tween()   # glide back to rest
	_glide.tween_method(func(p: Vector2):
		_base = p
		queue_redraw(), _base, _rest, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _clamp_base(p: Vector2) -> Vector2:
	var e := _r * 1.02
	return Vector2(clampf(p.x, e, size.x - e), clampf(p.y, e, size.y - e))


## The knob's place as the pad's stick: the analog value (dead zone taken
## out, rescaled), and the four directions as buttons.
func _stick_value() -> void:
	var v := _knob / (_r * FULL)   # D-880: full deflection a little before the rim
	if v.length() > 1.0:
		v = v.normalized()
	var l := v.length()
	var out := Vector2.ZERO
	if l > DEAD:
		out = v / l * minf(1.0, (l - DEAD) / (1.0 - DEAD))
	CabinetInput.touch_stick = out
	_dir(&"flip_l", -out.x)
	_dir(&"flip_r", out.x)
	_dir(&"up", -out.y)
	_dir(&"down", out.y)
	queue_redraw()


func _dir(action: StringName, k: float) -> void:
	var on: bool = k > (OFF if _dirs[action] else ON)
	if on != _dirs[action]:
		_dirs[action] = on
		changed.emit(action, on)


func _set_button(action: StringName, on: bool) -> void:
	changed.emit(action, on)
	var b: Dictionary = _btn[action]
	if b.has("tw") and b.tw != null:
		(b.tw as Tween).kill()
	if not is_inside_tree():
		b.lit = 1.0 if on else 0.0
		return
	var tw := create_tween()
	b.tw = tw
	tw.tween_method(func(k: float):
		b.lit = k
		queue_redraw(), float(b.lit), 1.0 if on else 0.0, 0.05 if on else 0.16)


## Everything let go (hidden, or leaving): no action stays held.
func reset() -> void:
	for idx in _fingers.keys():
		var act: StringName = _fingers[idx]
		_fingers.erase(idx)
		if not _fingers.values().has(act):
			_set_button(act, false)
	if _stick_finger != -1000:
		_end_stick()
	CabinetInput.touch_stick = Vector2.ZERO


func _exit_tree() -> void:
	CabinetInput.touch_stick = Vector2.ZERO


# --- drawing -------------------------------------------------------------------

func _draw() -> void:
	var rest_a := lerpf(1.0, 1.6, hint)   # brighter while the hint shows
	_draw_stick(rest_a)
	for act in _btn:
		var b: Dictionary = _btn[act]
		if (b.rect as Rect2).has_area():
			_draw_pill(b, rest_a)
		else:
			_draw_disc(b, rest_a)


## A soft glow: rings of the colour fading outwards.
func _glow(c: Vector2, r: float, tint: Color, k: float) -> void:
	if k <= 0.01:
		return
	for i in 6:
		var t := float(i + 1) / 6.0
		draw_circle(c, r * (1.0 + 0.32 * t), Color(tint, 0.07 * k * (1.0 - t * 0.8)), true, -1.0, true)


func _disc(c: Vector2, r: float, tint: Color, lit: float, a: float) -> void:
	# A faint shadow, the frosted fill (tinted while held), a thin rim, and a
	# bright arc along the top edge.
	draw_circle(c + Vector2(0, r * 0.06), r * 1.02, Color(0, 0, 0, 0.14 * a), true, -1.0, true)
	draw_circle(c, r, Color(GLASS, 0.26 * a).lerp(Color(tint, 0.5), lit), true, -1.0, true)
	draw_circle(c, r * 0.86, Color(1, 1, 1, 0.035 * a + 0.08 * lit), true, -1.0, true)
	var wdt := maxf(1.5, r * 0.045)
	draw_arc(c, r - wdt * 0.5, 0.0, TAU, 64, Color(RIM, 0.3 * a + 0.55 * lit), wdt, true)
	draw_arc(c, r * 0.9, PI * 1.15, PI * 1.85, 24, Color(1, 1, 1, 0.12 * a + 0.2 * lit), maxf(1.0, wdt * 0.8), true)


func _draw_disc(b: Dictionary, a: float) -> void:
	var lit := float(b.lit)
	var r := float(b.r) * (1.0 - 0.06 * lit)
	var c: Vector2 = b.c
	var tint: Color = b.tint
	_glow(c, r, tint, lit)
	_disc(c, r, tint, lit, a)
	# The letter: white, its own colour faintly round it at rest.
	var px := maxi(12, int(r * 0.9 / 12.0) * 12)
	var col := Color(tint.lerp(Color.WHITE, 0.45), 0.8 * a).lerp(Color.WHITE, lit)
	_text(str(b.text), c, col, px)


func _draw_pill(b: Dictionary, a: float) -> void:
	var lit := float(b.lit)
	var r: Rect2 = b.rect
	r = r.grow(-r.size.y * 0.04 * lit)
	var rad := r.size.y * 0.5
	var tint: Color = b.tint
	if lit > 0.01:
		for i in 4:
			var t := float(i + 1) / 4.0
			_capsule(r.grow(rad * 0.35 * t), rad * (1.0 + 0.35 * t), Color(tint, 0.08 * lit * (1.0 - t * 0.8)))
	_capsule(Rect2(r.position + Vector2(0, rad * 0.12), r.size), rad, Color(0, 0, 0, 0.06 * a * (1.0 - lit)))
	_capsule(r, rad, Color(GLASS, 0.14 * a).lerp(Color(tint, 0.5), lit))   # D-841: quieter at rest
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(RIM, 0.16 * a + 0.69 * lit)
	sb.set_border_width_all(int(maxf(1.0, rad * 0.09)))
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)
	_text(str(b.text), r.get_center(), Color(1, 1, 1, 0.42 * a).lerp(Color.WHITE, lit), _font_px)


func _capsule(r: Rect2, rad: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _draw_stick(a: float) -> void:
	var held := _stick_finger != -1000
	var base_a := a * (1.0 if held else 0.75)
	var c := _base
	# The base: a large frosted ring with four quiet arrowheads, the one the
	# stick points to lit.
	draw_circle(c, _r, Color(GLASS, 0.2 * base_a), true, -1.0, true)
	var wdt := maxf(1.5, _r * 0.03)
	draw_arc(c, _r - wdt * 0.5, 0.0, TAU, 96, Color(RIM, 0.24 * base_a), wdt, true)
	draw_arc(c, _r * 0.62, 0.0, TAU, 72, Color(RIM, 0.06 * base_a), maxf(1.0, wdt * 0.6), true)
	var marks := {&"up": Vector2.UP, &"down": Vector2.DOWN, &"flip_l": Vector2.LEFT, &"flip_r": Vector2.RIGHT}
	for act in marks:
		var d: Vector2 = marks[act]
		var on: bool = _dirs[act]
		var p := c + d * _r * 0.8
		var k := _r * 0.09
		var side := Vector2(-d.y, d.x)
		var col := Color(STICK_TINT.lerp(Color.WHITE, 0.5), 0.9) if on else Color(1, 1, 1, 0.28 * base_a)
		draw_colored_polygon(PackedVector2Array([p + d * k, p - d * k * 0.6 + side * k * 1.1, p - d * k * 0.6 - side * k * 1.1]), col)
	# The knob.
	var kc := c + _knob
	var kr := _r * KNOB
	_glow(kc, kr, STICK_TINT, _stick_lit)
	_disc(kc, kr, STICK_TINT, _stick_lit * 0.8, a)


func _text(t: String, c: Vector2, col: Color, px: int) -> void:
	if t.is_empty():
		return
	var sz := FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var o := Vector2(roundf(c.x - sz.x * 0.5), roundf(c.y - sz.y * 0.5 + FONT.get_ascent(px)))
	draw_string(FONT, o + Vector2(0, px / 12.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, col.a * 0.35))   # a soft drop
	draw_string(FONT, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
