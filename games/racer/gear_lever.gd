## TURBO RUN gear lever (D-110): a top-down shift gate on the dashboard with
## H at the top and L at the bottom. The knob slides along the slot in a few
## stepped frames when the gear changes (sprite-like, D-098). Flat pixel HUD
## drawing; the lit position's letter is bright, the other dim.
## D-933: with the sequential box it is a gear indicator instead: the gear's
## number in the title font over a ladder of lamps, and an arrow at a change.
extends Control

const UI = preload("res://core/ui/ui.gd")

const W := 150.0
const H := 210.0
const SLOT_TOP := 50.0
const SLOT_BOTTOM := 160.0
const KNOB_R := 26.0
const STEPS := 3.0            # frames of knob travel
const TRAVEL_TIME := 0.12     # s
const FLASH := 0.25           # s the arrow shows after a change (D-933)

## D-926: in HD, a rendered shifter: a picture for each of its positions, H first.
const HD_SHEET := "res://assets/textures/racer/hud/shifter.png"
const HD_FRAMES := 9
const HD_TRAVEL := 0.15       # s

var hd := false
var night := 0.0:
	set(v):
		if hd and absf(v - night) > 0.01:
			night = v
			queue_redraw()
var _sheet: Texture2D
var high := false             # current gear
var _pos := 1.0               # 0 = H (top), 1 = L (bottom)
var _h_label: Label
var _l_label: Label
var _count := 0               # D-933: gears of the sequential box; 0: the H/L gate
var _gear := 0
var _up := true
var _flash := 0.0
var _number: Label


func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	_h_label = _letter(tr("RC_GEAR_H"), SLOT_TOP)
	_l_label = _letter(tr("RC_GEAR_L"), SLOT_BOTTOM)
	_refresh_letters()


func _letter(text: String, y: float) -> Label:
	var l := UI.label(text, 36, UI.GREY)
	l.position = Vector2(W * 0.5 + 34.0, y - 22.0)
	add_child(l)
	return l


func set_hd(on: bool) -> void:
	if on == hd:
		return
	hd = on
	if on and _sheet == null:
		_sheet = load(HD_SHEET)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if on else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_refresh_letters()
	queue_redraw()


## D-933: the sequential box's indicator (`count` gears, `gear` from 0), or,
## with `count` 0, the H/L gate again.
func set_sequential(count: int, gear: int = 0) -> void:
	if count != _count:
		_count = count
		_gear = gear
		_flash = 0.0
		if count > 0 and _number == null:
			_number = UI.styled_label("1", "metal", 3)
			_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_number.size = Vector2(90.0, 120.0)
			_number.position = Vector2(48.0, 58.0)
			add_child(_number)
		if _number != null:
			_number.visible = count > 0
			_number.text = str(gear + 1)
		_refresh_letters()
		queue_redraw()
	elif count > 0 and gear != _gear:
		_up = gear > _gear
		_gear = gear
		_flash = FLASH
		_number.text = str(gear + 1)
		queue_redraw()


func set_gear(is_high: bool) -> void:
	if is_high != high:
		high = is_high
		_refresh_letters()


## Jump straight to L with no travel (D-155): the SHIFT hint loop restarts
## without showing a downshift.
func snap_low() -> void:
	high = false
	_pos = 1.0
	_refresh_letters()
	queue_redraw()


func _refresh_letters() -> void:
	if _h_label == null:
		return
	_h_label.visible = not hd and _count == 0   # (HD: they are on the plate)
	_l_label.visible = not hd and _count == 0
	UI.set_color(_h_label, UI.WHITE if high else UI.GREY)
	UI.set_color(_l_label, UI.YELLOW if not high else UI.GREY)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		queue_redraw()
	var target := 0.0 if high else 1.0
	if _pos != target:
		_pos = move_toward(_pos, target, delta / (HD_TRAVEL if hd else TRAVEL_TIME))
		queue_redraw()


func _draw_sequential() -> void:
	draw_rect(Rect2(8, 24, W - 16, H - 48), Color(0.0, 0.0, 0.02, 0.6))
	draw_rect(Rect2(8, 24, W - 16, H - 48), UI.GREY, false, 3.0)
	var step := (H - 68.0) / _count
	for i in _count:   # first gear at the bottom
		var col := Color(0.16, 0.18, 0.22)
		if i <= _gear:
			col = UI.WHITE if i == _count - 1 else UI.YELLOW
		draw_rect(Rect2(20, H - 34.0 - step * (i + 1) + 2.0, 24, step - 4.0), col)
	if _flash > 0.0:
		var x := 93.0
		var y := 42.0 if _up else H - 42.0
		var d := 12.0 if _up else -12.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 18, y + d), Vector2(x, y - d), Vector2(x + 18, y + d)]), UI.CYAN)


func _draw() -> void:
	if _count > 0:
		_draw_sequential()
		return
	if hd:
		var cell := Vector2(_sheet.get_width() / float(HD_FRAMES), _sheet.get_height())
		var wide := H * cell.x / cell.y
		var day := lerpf(1.0, 0.72, night)
		draw_texture_rect_region(_sheet, Rect2((W - wide) * 0.5, 0.0, wide, H),
			Rect2(Vector2(cell.x * roundi(_pos * (HD_FRAMES - 1)), 0.0), cell), Color(day, day, day))
		return
	# No plate (D-149): just the gate slot, outlined so it reads on the road.
	var cx := W * 0.5 - 10.0
	draw_rect(Rect2(cx - 12, SLOT_TOP - 12, 24, SLOT_BOTTOM - SLOT_TOP + 24), UI.GREY)
	draw_rect(Rect2(cx - 9, SLOT_TOP - 9, 18, SLOT_BOTTOM - SLOT_TOP + 18), Color(0.0, 0.0, 0.02))
	for y in [SLOT_TOP, SLOT_BOTTOM]:
		draw_rect(Rect2(cx + 16, y - 3, 14, 6), UI.GREY)
	# Knob: stepped travel between the two positions
	var p := roundf(_pos * STEPS) / STEPS
	var ky := lerpf(SLOT_TOP, SLOT_BOTTOM, p)
	var col := UI.YELLOW if not high else UI.WHITE
	draw_circle(Vector2(cx, ky + 4), KNOB_R, Color(0, 0, 0, 0.5), true, -1.0, false)
	draw_circle(Vector2(cx, ky), KNOB_R, col.darkened(0.45), true, -1.0, false)
	draw_circle(Vector2(cx - 3, ky - 3), KNOB_R - 6, col, true, -1.0, false)
	draw_circle(Vector2(cx - 9, ky - 9), 6, Color(1, 1, 1, 0.9), true, -1.0, false)
