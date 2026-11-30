## Loading-screen animations (D-238), in the spirit of PS2-era loading screens:
## a small looping scene per game on the TABLE, drawn with plain 2D shapes, and
## a matching dot animation on the DMD. Pure drawing code: no assets, so it is
## ready before anything has loaded.
##   racer:    a retro sports car driving a scrolling road (speed lines, puffs);
##             a mini car runs along a track bar to a chequered flag.
##   breakout: a plasma ball bouncing off a paddle, breaking a row of bricks
##             that empties as loading goes on.
##   shmup:    the jet over the sea, shooting down a flight of bandits, one
##             after the other (D-719); a little jet flies its route to the
##             carrier as loading goes on.
##   others:   a pinball bouncing across.
extends Control

const UI = preload("res://core/ui/ui.gd")

var game_id := ""
var accent := Color("ffd23e")
var progress := 0.0          # 0..1
var _t := 0.0


func _init(p_game_id: String, p_accent: Color) -> void:
	game_id = p_game_id
	accent = p_accent
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED   # the tiled dot grid (D-278)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _process(delta: float) -> void:
	_t += minf(delta, 0.1)   # loading can stall a frame; don't jump ahead
	queue_redraw()


func _draw() -> void:
	match game_id:
		"racer":
			_draw_racer()
		"breakout":
			_draw_breakout()
		"shmup":
			_draw_shmup()
		_:
			_draw_pinball()


# --- Turbo Run ---------------------------------------------------------------------------
## The driver and his car (D-240, D-241), as dots on a 128x32 grid: he walks up
## to the director's yellow sports car, gets in, the lights come on and it
## pulls away, then again. Drawn on the DMD and, as a big dot panel, on the TABLE.
const SCENE_LOOP := 6.5
## The driver, 9x19 dots (D-242: a person is taller than a supercar, about 1.8
## to 1.25 m, so 19 dots against the car's 14), walking right: legs apart with
## arms swinging, then passing.
const GUY_A := [
	"...HHH...", "..HHHHH..", "..HSSSS..", "..SSSSS..", "...SSS...", "....S....",
	"..JJJJJ..", ".JJJJJJJ.", "SJJJJJJJ.", "S.JJJJJ.S", "..JJJJJ.S", "..JJJJJ..",
	"..PPPPP..", "..PP.PP..", ".PP...PP.", ".PP...PP.", "PP.....PP", "PP.....PP", "BB.....BBB",
]
const GUY_B := [
	"...HHH...", "..HHHHH..", "..HSSSS..", "..SSSSS..", "...SSS...", "....S....",
	"..JJJJJ..", ".JJJJJJJ.", ".JJJJJJS.", ".JJJJJJ.S", "..JJJJJ..", "..JJJJJ..",
	"..PPPPP..", "...PPP...", "...PPP...", "...PP....", "...PP....", "...PP....", "...BBB...",
]
const SCENE_COLS := {"R": Color(0.95, 0.12, 0.12), "r": Color(0.5, 0.05, 0.05), "W": Color(0.35, 0.65, 1.0),
	"T": Color(1.0, 0.3, 0.3), "Y": Color(1.0, 0.95, 0.6), "K": Color(0.12, 0.12, 0.14), "G": Color(0.65, 0.65, 0.7),
	"H": Color(0.3, 0.18, 0.08), "S": Color(1.0, 0.78, 0.6), "J": Color(0.9, 0.9, 0.95), "P": Color(0.2, 0.35, 0.85),
	"B": Color(0.15, 0.12, 0.1)}


const CAR_DMD := "res://assets/textures/racer/loading_car_dmd.png"   # D-241: the director's car, as dots
static var _car_img: Image


## Calls put(x, y, colour) for every lit dot of the scene at time t.
static func racer_scene(put: Callable, t: float) -> void:
	if _car_img == null:
		var tex := load(CAR_DMD) as Texture2D
		if tex != null:
			_car_img = tex.get_image()
			if _car_img.is_compressed():
				_car_img.decompress()
	var lt := fmod(t, SCENE_LOOP)
	for x in range(0, 128, 2):   # the kerb line
		put.call(x, 29, Color(0.3, 0.3, 0.35))
	var cw := _car_img.get_width() if _car_img != null else 46
	var ch_ := _car_img.get_height() if _car_img != null else 14
	var car_y := 29 - ch_
	var car_x := 76.0
	var lights := lt > 4.0
	if lt > 4.6:   # pulling away, faster and faster
		var d := lt - 4.6
		car_x += d * d * 40.0
		for k in 4:   # exhaust puffs
			put.call(int(car_x) - 2 - k * 3 - int(fmod(lt * 20.0, 3.0)), car_y + ch_ - 3 - k / 2, Color(0.55, 0.55, 0.6))
	if _car_img != null:
		for r in ch_:
			for c in cw:
				var px := _car_img.get_pixel(c, r)
				if px.a > 0.5:
					put.call(int(car_x) + c, car_y + r, Color(px.r, px.g, px.b))
	if lights:   # headlight at the nose, tail light at the back, a beam ahead
		put.call(int(car_x) + cw - 1, car_y + 8, Color(1.0, 1.0, 0.85))
		put.call(int(car_x) + cw - 2, car_y + 8, Color(1.0, 1.0, 0.85))
		put.call(int(car_x), car_y + 6, Color(1.0, 0.15, 0.15))
		put.call(int(car_x) + 1, car_y + 6, Color(1.0, 0.15, 0.15))
		for k in range(1, 8):
			put.call(int(car_x) + cw - 1 + k, car_y + 8 + k / 3, Color(1.0, 0.95, 0.6, 0.65 - k * 0.07))
	# The driver walks in from the left to the door, then he's gone (in).
	var door := int(car_x) + 20
	if lt < 3.6:
		var gx := -9.0 + minf(lt / 3.4, 1.0) * float(door - 7 + 9)
		var walking := lt < 3.4
		var stride := walking and fmod(lt, 0.3) < 0.15
		var frame: Array = GUY_B if stride else GUY_A
		var bob := 1 if stride else 0
		for r in frame.size():
			var row2: String = frame[r]
			for c in row2.length():
				if row2[c] != ".":
					put.call(int(gx) + c, 10 + r - bob, SCENE_COLS[row2[c]])   # feet on the kerb line
	if lt >= 3.4 and lt < 3.9:   # the door swings open for him
		for r in 5:
			put.call(door - r / 2, car_y + 5 + r, Color(0.98, 0.78, 0.15))


func _draw_racer() -> void:
	# D-240: the driver-and-car scene on a dot-matrix panel.
	var pitch := 7.0
	var panel := Rect2(540.0 - 64.0 * pitch, 1040.0, 128.0 * pitch, 32.0 * pitch)
	draw_rect(panel.grow(10.0), Color(0.12, 0.1, 0.1))
	draw_rect(panel, Color(0.03, 0.02, 0.02))
	# D-278: the 4,096 unlit dots are one tiled picture of a dot, and each lit
	# dot a tinted picture, not circles redrawn every frame: those took about
	# 50 ms a frame on a desktop, which slowed the loading itself.
	var dot := _dot_texture()
	draw_texture_rect_region(dot, panel, Rect2(0, 0, 128 * DOT_PX, 32 * DOT_PX), Color(0.09, 0.06, 0.05))
	var lit := Vector2(pitch, pitch) * (0.42 / DOT_FILL)
	racer_scene(func(x: int, y: int, c: Color) -> void:
		if x >= 0 and x < 128 and y >= 0 and y < 32:
			draw_texture_rect(dot, Rect2(panel.position + Vector2(x + 0.5, y + 0.5) * pitch - lit * 0.5, lit), false, c), _t)
	_draw_track_bar(1360.0)


const DOT_PX := 16        # the dot picture: one grid cell
const DOT_FILL := 0.32    # the dot's radius as a share of the cell
static var _dot_tex: ImageTexture


## A white dot in the middle of one transparent grid cell, soft-edged.
static func _dot_texture() -> ImageTexture:
	if _dot_tex == null:
		var img := Image.create(DOT_PX, DOT_PX, false, Image.FORMAT_RGBA8)
		var rad := DOT_PX * DOT_FILL
		for y in DOT_PX:
			for x in DOT_PX:
				var d := Vector2(x + 0.5 - DOT_PX * 0.5, y + 0.5 - DOT_PX * 0.5).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(rad + 0.5 - d, 0.0, 1.0)))
		_dot_tex = ImageTexture.create_from_image(img)
	return _dot_tex


## The first loading scene (D-238): a car on a scrolling road. Kept for reference.
func _draw_racer_road() -> void:
	var cy := 1180.0
	# Sky glow and the road band.
	draw_rect(Rect2(90, cy - 170, 900, 260), Color(0.1, 0.05, 0.18))
	for i in 6:
		draw_rect(Rect2(90, cy - 170 + i * 26, 900, 26), Color(1.0, 0.35, 0.5, 0.05 * (6 - i)))
	draw_rect(Rect2(90, cy + 40, 900, 50), Color(0.2, 0.2, 0.24))
	# Kerbs and dashes scroll by fast.
	var scroll := fmod(_t * 900.0, 120.0)
	for i in 10:
		var x := 90.0 + i * 120.0 - scroll
		if x > 60.0 and x < 990.0:
			draw_rect(Rect2(maxf(x, 90.0), cy + 62, minf(60.0, 990.0 - x), 6), Color(0.95, 0.95, 0.9))
	var kerb := fmod(_t * 900.0, 40.0)
	for i in 25:
		var x := 90.0 + i * 40.0 - kerb
		if x >= 90.0 and x + 20.0 <= 990.0:
			draw_rect(Rect2(x, cy + 40, 20, 6), Color(0.9, 0.15, 0.15))
	# Speed lines.
	for i in 7:
		var ly := cy - 150.0 + i * 24.0
		var lx := 990.0 - fmod(_t * (1300.0 + i * 170.0) + i * 211.0, 1100.0)
		draw_line(Vector2(maxf(lx, 90.0), ly), Vector2(clampf(lx + 120.0, 90.0, 990.0), ly), Color(1, 1, 1, 0.18), 3.0)
	# The car, bobbing on its suspension.
	var bob := sin(_t * 22.0) * 2.5
	var x0 := 400.0
	var y0 := cy + 34.0 + bob
	var body := PackedVector2Array([
		Vector2(x0 - 10, y0 - 22), Vector2(x0 + 6, y0 - 46), Vector2(x0 + 80, y0 - 52),
		Vector2(x0 + 130, y0 - 84), Vector2(x0 + 220, y0 - 86), Vector2(x0 + 268, y0 - 56),
		Vector2(x0 + 300, y0 - 50), Vector2(x0 + 304, y0 - 22),
	])
	draw_colored_polygon(body, accent.darkened(0.15))
	draw_polyline(body + PackedVector2Array([body[0]]), Color(0.05, 0.03, 0.1), 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + 96, y0 - 54), Vector2(x0 + 136, y0 - 78),
		Vector2(x0 + 176, y0 - 78), Vector2(x0 + 176, y0 - 54)]), Color(0.35, 0.65, 0.95))
	draw_colored_polygon(PackedVector2Array([Vector2(x0 + 186, y0 - 54), Vector2(x0 + 186, y0 - 78),
		Vector2(x0 + 214, y0 - 78), Vector2(x0 + 246, y0 - 54)]), Color(0.35, 0.65, 0.95))
	draw_rect(Rect2(x0 - 6, y0 - 40, 26, 8), Color(1.0, 0.2, 0.2))          # tail light
	draw_rect(Rect2(x0 + 284, y0 - 44, 16, 8), Color(1.0, 0.95, 0.7))       # headlight
	draw_line(Vector2(x0 + 8, y0 - 46), Vector2(x0 - 22, y0 - 56), Color(0.05, 0.03, 0.1), 6.0)   # spoiler
	for wx in [x0 + 52.0, x0 + 236.0]:
		draw_circle(Vector2(wx, y0 - 14), 28.0, Color(0.06, 0.06, 0.08))
		draw_circle(Vector2(wx, y0 - 14), 15.0, Color(0.7, 0.7, 0.75))
		for k in 4:   # spinning spokes
			var a := -_t * 30.0 + k * PI * 0.5
			draw_line(Vector2(wx, y0 - 14), Vector2(wx, y0 - 14) + Vector2(cos(a), sin(a)) * 14.0, Color(0.25, 0.25, 0.3), 3.0)
	# Exhaust puffs drifting back.
	for k in 4:
		var age := fmod(_t * 2.0 + k * 0.25, 1.0)
		draw_circle(Vector2(x0 - 20 - age * 160.0, y0 - 20 - age * 20.0), 6.0 + age * 18.0, Color(0.8, 0.8, 0.85, 0.35 * (1.0 - age)))
	_draw_track_bar(1360.0)


## Progress as a little race: a track line, a chequered flag at the end and a
## mini car moving along it.
func _draw_track_bar(y: float) -> void:
	var a := 160.0
	var b := 920.0
	draw_line(Vector2(a, y), Vector2(b, y), Color(0.3, 0.3, 0.38), 10.0)
	draw_line(Vector2(a, y), Vector2(lerpf(a, b, progress), y), accent, 10.0)
	for r in 3:
		for c in 3:
			draw_rect(Rect2(b + 8 + c * 10, y - 34 + r * 10, 10, 10), Color.WHITE if (r + c) % 2 == 0 else Color.BLACK)
	draw_line(Vector2(b + 8, y - 34), Vector2(b + 8, y + 10), Color(0.8, 0.8, 0.85), 3.0)
	var mx := lerpf(a, b, progress)
	draw_rect(Rect2(mx - 18, y - 22, 36, 14), accent)
	draw_circle(Vector2(mx - 10, y - 6), 5.0, Color(0.1, 0.1, 0.12))
	draw_circle(Vector2(mx + 10, y - 6), 5.0, Color(0.1, 0.1, 0.12))


# --- Tilt Breaker ------------------------------------------------------------------------
func _draw_breakout() -> void:
	var box := Rect2(140, 960, 800, 420)
	draw_rect(box, Color(0.03, 0.02, 0.08))
	draw_rect(box, accent.darkened(0.3), false, 4.0)
	# Bricks: they go as loading goes on.
	var cols := 10
	var left := cols - int(progress * cols)
	for i in cols:
		if i >= left:
			continue
		var hue := float(i) / cols
		var bc := Color.from_hsv(0.55 + hue * 0.45, 0.7, 0.95)
		draw_rect(Rect2(box.position.x + 20 + i * 76, box.position.y + 30, 70, 30), bc)
		draw_rect(Rect2(box.position.x + 20 + i * 76, box.position.y + 30, 70, 8), bc.lightened(0.4))
	# The ball: a bounce pattern inside the box (two incommensurate speeds).
	var w := box.size.x - 60.0
	var h := box.size.y - 150.0
	var bx := box.position.x + 30.0 + absf(fmod(_t * 520.0, w * 2.0) - w)
	var by := box.position.y + 80.0 + absf(fmod(_t * 430.0, h * 2.0) - h)
	for k in 5:   # trail
		var tt := _t - k * 0.025
		var tx := box.position.x + 30.0 + absf(fmod(tt * 520.0, w * 2.0) - w)
		var ty := box.position.y + 80.0 + absf(fmod(tt * 430.0, h * 2.0) - h)
		draw_circle(Vector2(tx, ty), 14.0 - k * 2.0, Color(0.4, 0.8, 1.0, 0.25 - k * 0.04))
	draw_circle(Vector2(bx, by), 15.0, Color(0.55, 0.9, 1.0))
	draw_circle(Vector2(bx - 4, by - 4), 6.0, Color.WHITE)
	# The paddle follows the ball.
	var px := clampf(bx, box.position.x + 90.0, box.end.x - 90.0)
	draw_rect(Rect2(px - 80, box.end.y - 40, 160, 18), accent)
	draw_rect(Rect2(px - 80, box.end.y - 40, 160, 6), accent.lightened(0.4))
	_draw_plain_bar(1440.0)


func _draw_plain_bar(y: float) -> void:
	draw_rect(Rect2(236, y, 608, 28), Color(0.15, 0.15, 0.2))
	draw_rect(Rect2(240, y + 4, 600 * progress, 20), accent)


# --- Redline Zero (D-719) ----------------------------------------------------------------
## The jet over the sea, as dots on a 128x32 grid (the DMD's own sprites of the
## game's models): clouds drift by, bandits come in from the right one after
## the other, its fire reaches each and it blows up. Drawn on the DMD and, as
## a big dot panel, on the TABLE.
const JET_LOOP := 6.0
const JET_SPRITES := "res://assets/textures/shmup/dmd/%s.png"
const JET_RED := Color(1.0, 0.2, 0.22)
static var _jet_imgs := {}


static func _jet_img(sprite: String) -> Image:
	if not _jet_imgs.has(sprite):
		var img: Image = null
		var tex := load(JET_SPRITES % sprite) as Texture2D
		if tex != null:
			img = tex.get_image()
			if img.is_compressed():
				img.decompress()
		_jet_imgs[sprite] = img
	return _jet_imgs[sprite]


static func _jet_put(put: Callable, sprite: String, x: int, y: int, flip := false, glow := 0.0) -> void:
	var img := _jet_img(sprite)
	if img == null:
		return
	var w := img.get_width()
	for r in img.get_height():
		for c in w:
			var px := img.get_pixel(c, r)
			if px.a > 0.5:
				put.call(x + (w - 1 - c if flip else c), y + r, Color(px.r, px.g, px.b).lerp(Color(1.0, 0.8, 0.4), glow))


static func _jet_hash(n: float) -> float:
	return fposmod(sin(n * 127.1) * 43758.5453, 1.0)


## Calls put(x, y, colour) for every lit dot of the scene at time t.
static func shmup_scene(put: Callable, t: float) -> void:
	var lt := fmod(t, JET_LOOP)
	# The sea, running by, and two clouds.
	for x in range(0, 128):
		if _jet_hash(floorf(x + t * 36.0)) > 0.72:
			put.call(x, 30 + (int(x + t * 36.0) % 2), Color(0.1, 0.3, 0.62))
	for i in 2:
		var cx := int(fposmod(150.0 + i * 74.0 - t * (9.0 + i * 4.0), 170.0)) - 22
		var cy := 3 + i * 15
		for r in 3:
			for c in range(4 if r == 0 else 0, 12 if r == 0 else 16):
				put.call(cx + c, cy + r, Color(0.2, 0.22, 0.28))
	# The jet, riding the air.
	var jx := 6
	var jy := 9 + int(roundf(sin(t * 2.4) * 2.0))
	for k in 6:   # its flame
		if _jet_hash(k + floorf(t * 30.0)) > 0.25:
			put.call(jx - 1 - k, jy + 5, Color(1.0, 0.95, 0.7) if k < 2 else (Color(1.0, 0.6, 0.15) if k < 4 else JET_RED))
	_jet_put(put, "hero", jx, jy)
	# Three bandits, one after the other: in from the right, hit, gone.
	for i in 3:
		var t0 := 0.4 + i * 1.8
		var k := lt - t0
		if k < 0.0 or k > 1.7:
			continue
		var by: int = [4, 18, 10][i]
		var bx := 132.0 - k * 46.0
		var hit_at := 0.95
		if k < hit_at + 0.06:
			_jet_put(put, "bandit", int(bx), by, true, 1.0 if k > hit_at - 0.08 else 0.0)
		else:   # it blows up: a ring opening out, and its white heart
			var e := (k - hit_at) / 0.7
			var ex := 132.0 - hit_at * 46.0 + 10.0
			var ey := by + 4.0
			var rad := 2.0 + e * 11.0
			for n in 22:
				var a := TAU * n / 22.0 + i
				if _jet_hash(n + i * 9.0) > e * 0.9:
					put.call(int(ex + cos(a) * rad * 1.3), int(ey + sin(a) * rad * 0.75), Color(1.0, 0.95, 0.6) if e < 0.3 else (Color(1.0, 0.55, 0.12) if e < 0.65 else Color(0.35, 0.33, 0.36)))
			if e < 0.35:
				for dy in range(-2, 3):
					for dx in range(-3, 4):
						if dx * dx + dy * dy * 2 < 10:
							put.call(int(ex) + dx, int(ey) + dy, Color.WHITE)
		# The jet's fire, towards it, while it is there to be hit.
		if k > 0.15 and k < hit_at:
			var gun := Vector2(jx + 31.0, jy + 6.0)
			var aim := Vector2(132.0 - hit_at * 46.0 + 6.0, by + 4.0)
			for n in 5:
				var f := fposmod(k * 2.6 + n * 0.2, 1.0)
				var at := gun.lerp(aim, f)
				if at.x < bx:
					put.call(int(at.x), int(at.y), JET_RED)
					put.call(int(at.x) + 1, int(at.y), Color.WHITE)
					put.call(int(at.x) + 2, int(at.y), JET_RED)


func _draw_shmup() -> void:
	var pitch := 7.0
	var panel := Rect2(540.0 - 64.0 * pitch, 1040.0, 128.0 * pitch, 32.0 * pitch)
	draw_rect(panel.grow(10.0), Color(0.1, 0.1, 0.13))
	draw_rect(panel, Color(0.02, 0.02, 0.04))
	var dot := _dot_texture()
	draw_texture_rect_region(dot, panel, Rect2(0, 0, 128 * DOT_PX, 32 * DOT_PX), Color(0.05, 0.06, 0.09))
	var lit := Vector2(pitch, pitch) * (0.42 / DOT_FILL)
	shmup_scene(func(x: int, y: int, c: Color) -> void:
		if x >= 0 and x < 128 and y >= 0 and y < 32:
			draw_texture_rect(dot, Rect2(panel.position + Vector2(x + 0.5, y + 0.5) * pitch - lit * 0.5, lit), false, c), _t)
	_draw_flight_bar(1360.0)


## Progress as a flight home: a dashed route, the carrier at its end and a
## little jet flying along it.
func _draw_flight_bar(y: float) -> void:
	var a := 160.0
	var b := 880.0
	var mx := lerpf(a, b, progress)
	var x := a
	while x < b:
		draw_line(Vector2(x, y), Vector2(minf(x + 14.0, b), y), accent if x < mx else Color(0.3, 0.3, 0.38), 6.0)
		x += 24.0
	# The carrier: its hull, its deck and its island.
	draw_colored_polygon(PackedVector2Array([Vector2(b + 6, y + 6), Vector2(b + 96, y + 6), Vector2(b + 84, y + 22), Vector2(b + 16, y + 22)]), Color(0.45, 0.47, 0.52))
	draw_rect(Rect2(b + 2, y, 100, 6), Color(0.75, 0.77, 0.82))
	draw_rect(Rect2(b + 66, y - 16, 16, 16), Color(0.6, 0.62, 0.68))
	draw_rect(Rect2(b + 72, y - 26, 3, 10), Color(0.6, 0.62, 0.68))
	# The jet: fuselage, wing, fin, and its flame.
	var jy := y - 20.0 + sin(_t * 5.0) * 3.0
	draw_colored_polygon(PackedVector2Array([Vector2(mx + 26, jy), Vector2(mx - 18, jy - 6), Vector2(mx - 18, jy + 6)]), Color(0.78, 0.8, 0.86))
	draw_colored_polygon(PackedVector2Array([Vector2(mx + 2, jy), Vector2(mx - 14, jy + 14), Vector2(mx - 6, jy)]), Color(0.55, 0.57, 0.63))
	draw_colored_polygon(PackedVector2Array([Vector2(mx - 10, jy - 4), Vector2(mx - 20, jy - 16), Vector2(mx - 18, jy - 4)]), accent)
	draw_colored_polygon(PackedVector2Array([Vector2(mx - 18, jy - 4), Vector2(mx - 30 - fmod(_t * 60.0, 8.0), jy), Vector2(mx - 18, jy + 4)]), Color(1.0, 0.7, 0.25))


# --- any other game ----------------------------------------------------------------------
func _draw_pinball() -> void:
	var bx := 540.0 + sin(_t * 2.1) * 300.0
	var by := 1180.0 - absf(sin(_t * 4.2)) * 200.0
	draw_circle(Vector2(bx, by + 6), 30.0, Color(0, 0, 0, 0.4))
	draw_circle(Vector2(bx, by), 30.0, Color(0.75, 0.78, 0.82))
	draw_circle(Vector2(bx - 9, by - 9), 10.0, Color.WHITE)
	_draw_plain_bar(1440.0)


# --- DMD ---------------------------------------------------------------------------------
## The matching DMD animation, for Dmd.play: (painter, seconds) -> void.
static func dmd_anim(id: String, color: Color) -> Callable:
	match id:
		"racer":
			return func(p, t: float) -> void:
				# D-240: the driver walks up to the red car and drives off.
				racer_scene(func(x: int, y: int, c: Color) -> void: p.dot(x, y, c), t)
				p.text("LOADING", 2, 2, 1, Color(1.0, 0.82, 0.24) if fmod(t, 1.0) < 0.7 else Color(0.5, 0.4, 0.12))
		"breakout":
			return func(p, t: float) -> void:
				var w: float = p.width
				var bricks := 12
				var gone := int(fmod(t * 1.5, bricks + 4))
				for i in bricks:
					if i < gone:
						continue
					p.block(4 + i * 10, 1, 8, 2, Color.from_hsv(0.55 + i * 0.035, 0.7, 1.0))
				var bx := 2.0 + absf(fmod(t * 60.0, (w - 4.0) * 2.0) - (w - 4.0))
				var by := 5.0 + absf(fmod(t * 40.0, 44.0) - 22.0)
				p.disc(bx, by, 1.2, Color(0.55, 0.9, 1.0))
				var px := clampf(bx - 7.0, 0.0, w - 14.0)
				p.block(px, 30, 14, 1, color)
				p.text_center("LOADING", 12, 1, Color(1.0, 1.0, 1.0, 0.85 if fmod(t, 1.0) < 0.7 else 0.35))
		"shmup":
			return func(p, t: float) -> void:
				# D-719: the jet shoots down a flight of bandits.
				shmup_scene(func(x: int, y: int, c: Color) -> void: p.dot(x, y, c), t)
				p.text("LOADING", 84, 25, 1, Color(1.0, 0.3, 0.3) if fmod(t, 1.0) < 0.7 else Color(0.45, 0.12, 0.12))
	return func(p, t: float) -> void:
		p.text_center("LOADING", 12, 1, color)
		p.disc(64.0 + sin(t * 3.0) * 50.0, 25.0, 2.0, Color(0.8, 0.8, 0.85))
