## REDLINE ZERO DMD scenes (D-653). Each event of the game is a small scene in
## 128x32 dots: the jet, the carrier, the bosses and the enemies are dot
## sprites rendered from the game's own models
## (scripts/tools/render_shmup_dmd.py), the rest is drawn here. The game plays
## them with Dmd.play(Callable(anims, name).bindv(args), DURATIONS[name]).
## Pure drawing: texts arrive already translated.
extends RefCounted

const SPRITES := "res://assets/textures/shmup/dmd/%s.png"

const DURATIONS := {
	"takeoff": 2.8,
	"pickup": 1.4,
	"medal": 0.7,
	"bomb": 0.9,
	"bomb_blast": 1.6,
	"no_bombs": 0.9,
	"hit": 0.45,
	"shield_lost": 1.2,
	"dead": 2.4,
	"weapon_down": 1.3,
	"shield_up": 1.6,
	"warning": 3.0,
	"boss_dead": 3.4,
	"approach": 3.2,
	"landed": 2.8,
	"game_over": 4.5,
	"roll": 0.65,
	"beam": 1.7,
	"wingman_lost": 1.0,
	"flight_down": 1.1,
	"kill": 0.85,
}

## Which scene may cut in on which: a higher one always does, an equal one
## does unless both are 0 (the small ones never cut each other short).
const PRIORITY := {
	"hit": 0, "medal": 0, "roll": 0, "kill": 0,
	"pickup": 1, "flight_down": 1, "wingman_lost": 1, "no_bombs": 1, "weapon_down": 1, "shield_up": 1,
	"bomb": 2, "bomb_blast": 2, "shield_lost": 2, "beam": 2,
	"takeoff": 3, "warning": 3, "boss_dead": 3, "dead": 3, "approach": 3, "landed": 3,
	"game_over": 4,
}

const WHITE := Color(1, 1, 1)
const YELLOW := Color("ffd23e")
const ORANGE := Color("ff8a2a")
const RED := Color("ff3b4f")
const CYAN := Color("3ec7ff")
const GREEN := Color("4fff7a")
const BLUE := Color("2a6bd8")
const SEA := Color("15408f")
const DIM := Color(0.35, 0.35, 0.4)
const DARK := Color(0.12, 0.12, 0.16)
const SMOKE := Color(0.3, 0.3, 0.33)

const BOSS_SPRITE := {"battleship": "battleship", "fortress": "fortress", "desert_tank": "desert_tank", "mecha_tank": "mecha_tank", "hovertank": "hovertank", "flying_wing": "wing", "heli_boss": "heli_boss", "citadel": "citadel"}
const GROUND_BOSSES := ["fortress", "desert_tank", "mecha_tank", "hovertank"]   # D-718 (the hovertank was drawn in the air)
const KILL_SPRITE := {"bomber": "bomber", "gunboat": "gunboat", "raider": "raider_side", "tank": "tank",
	"artillery": "gun", "heli": "heli"}
## What stands on each land, beside the runway.
const LAND_SPRITE := {"desert": "palm", "jungle": "palm", "forest": "pine", "city": "ruin", "snow": "crag", "metro": "ruin"}
const LAND_COLOUR := {"desert": Color("c9a05a"), "jungle": Color("2f8f3a"), "forest": Color("3d7a2e"),
	"city": Color("6a6a70"), "snow": Color("dfe8f5"), "metro": Color("55585f")}

var jet := "hero"   # D-775: the sprite of the jet being flown ("hero", "lance"); its top view is that + "_top"
var _dots := {}   # name -> {w, h, x: PackedInt32Array, y: PackedInt32Array, c: PackedColorArray, deck: int}


# --- helpers ------------------------------------------------------------------------
func _blink(t: float, period: float) -> bool:
	return fmod(t, period) < period * 0.6


func _rand(i: float) -> float:
	var v := sin(i * 12.9898 + 4.1) * 43758.5453
	return v - floorf(v)


## A sprite's lit dots, read once.
func _sprite(name: String) -> Dictionary:
	if not _dots.has(name):
		var img: Image = (load(SPRITES % name) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var xs := PackedInt32Array()
		var ys := PackedInt32Array()
		var cs := PackedColorArray()
		var deck := 0
		var widest := 0
		for r in img.get_height():
			var n := 0
			for c in img.get_width():
				var px := img.get_pixel(c, r)
				if px.a < 0.5:
					continue
				n += 1
				xs.append(c)
				ys.append(r)
				cs.append(Color(px.r, px.g, px.b))
			if n > widest + 6:   # the first row that is much the widest: a ship's deck
				widest = n
				deck = r
		_dots[name] = {"w": img.get_width(), "h": img.get_height(), "x": xs, "y": ys, "c": cs, "deck": deck}
	return _dots[name]


func _w(name: String) -> int:
	return int(_sprite(name).w)


func _h(name: String) -> int:
	return int(_sprite(name).h)


## A sprite with its top-left at (x, y). `flip`: mirrored left to right.
## `tint`, `mix`: its colours drawn towards `tint` (1 = a silhouette).
## `rows`: only its first `rows` rows (a ship going under); `squash`: its
## width about its middle (1 whole, 0 edge-on, -1 mirrored: a roll).
func _spr(p, name: String, x: float, y: float, flip := false, tint := WHITE, mix := 0.0, rows := 999, squash := 1.0) -> void:
	var s := _sprite(name)
	var w := int(s.w)
	var xs: PackedInt32Array = s.x
	var ys: PackedInt32Array = s.y
	var cs: PackedColorArray = s.c
	var half := (w - 1) * 0.5
	for i in xs.size():
		if ys[i] >= rows:
			continue
		var c := float(xs[i])
		if flip:
			c = w - 1 - c
		if squash != 1.0:
			c = half + (c - half) * squash
		var col := cs[i]
		if mix > 0.0:
			col = col.lerp(tint, mix)
		p.dot(x + roundf(c), y + ys[i], col)


## A sprite turned `angle` (rad, clockwise on screen) about its middle at (cx, cy).
func _rot(p, name: String, cx: float, cy: float, angle: float, tint := WHITE, mix := 0.0) -> void:
	var s := _sprite(name)
	var xs: PackedInt32Array = s.x
	var ys: PackedInt32Array = s.y
	var cs: PackedColorArray = s.c
	var hw := (int(s.w) - 1) * 0.5
	var hh := (int(s.h) - 1) * 0.5
	var ca := cos(angle)
	var sa := sin(angle)
	for i in xs.size():
		var dx := xs[i] - hw
		var dy := ys[i] - hh
		var col := cs[i]
		if mix > 0.0:
			col = col.lerp(tint, mix)
		var px := cx + dx * ca - dy * sa
		var py := cy + dx * sa + dy * ca
		p.dot(roundf(px), roundf(py), col)
		if absf(sa) > 0.2 and absf(ca) > 0.2:   # turned: fill the holes a turned grid leaves
			p.dot(roundf(px) + 1, roundf(py), col)


## An explosion at (cx, cy), `k` 0..1 through its life, `r` its size.
func _burst(p, cx: float, cy: float, k: float, r: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var grow := 1.0 - pow(1.0 - minf(k * 1.6, 1.0), 2.0)
	if k < 0.55:
		p.disc(cx, cy, r * grow, RED if k > 0.4 else ORANGE)
		p.disc(cx, cy, r * grow * 0.68, ORANGE if k > 0.4 else YELLOW)
		if k < 0.3:
			p.disc(cx, cy, r * grow * 0.4, WHITE)
	else:   # it thins to smoke
		var n := int(r * 3.0)
		for i in n:
			var a := TAU * _rand(i + cx)
			var d := r * (0.3 + 0.9 * _rand(i * 3.0 + cy))
			if _rand(i * 7.0 + floorf(k * 20.0)) > (k - 0.55) * 2.0:
				p.dot(cx + cos(a) * d, cy + sin(a) * d * 0.8 - (k - 0.55) * 6.0, SMOKE if i % 3 else DIM)
	for i in 7:   # pieces thrown out
		var a2 := TAU * (i / 7.0) + cx
		var d2 := r * (0.5 + k * 1.6)
		p.dot(cx + cos(a2) * d2, cy + sin(a2) * d2 * 0.7 + k * k * 5.0, YELLOW if k < 0.5 else ORANGE)


func _sea(p, t: float, y: int) -> void:
	for x in 128:
		for r in range(y, 32):
			var ph := int(x + t * (10.0 + (r - y) * 6.0) + r * 3)
			var crest := ph % 9 < 3 and r == y
			p.dot(x, r, CYAN if crest else (BLUE if (ph + r) % 5 < 2 else SEA))


func _ground(p, t: float, y: int, col: Color, speed := 30.0) -> void:
	for x in 128:
		for r in range(y, 32):
			var ph := int(x + t * speed)
			p.dot(x, r, col if (ph * 7 + r * 13) % 11 < 7 else col.darkened(0.35))


## A few clouds drifting left.
func _clouds(p, t: float, speed := 14.0, top := 2, bottom := 24) -> void:
	for i in 4:
		var x := fposmod(_rand(i) * 160.0 - t * speed * (0.6 + 0.4 * _rand(i + 9.0)), 170.0) - 20.0
		var y := top + _rand(i + 3.0) * (bottom - top)
		var w := 9.0 + _rand(i + 5.0) * 9.0
		p.block(x, y, w, 1, DARK.lightened(0.12))
		p.block(x + 2, y - 1, w - 5, 1, DARK.lightened(0.08))


## Lines of speed, drawn right to left.
func _speed(p, t: float, n := 7, col := DARK) -> void:
	for i in n:
		var x := 128.0 - fposmod(t * (90.0 + 60.0 * _rand(i)) + _rand(i + 2.0) * 128.0, 150.0)
		p.block(x, 2 + int(_rand(i + 4.0) * 27.0), 5 + int(_rand(i + 6.0) * 6.0), 1, col)


## The jet's flame, behind (x, y) (its tail), flickering. D-765: `angle`:
## the jet's, as `_rot` turns it (its nose up: negative): the flame goes out
## straight behind it.
func _flame(p, x: float, y: float, t: float, length := 7.0, angle := 0.0) -> void:
	var n := int(length + 2.0 * sin(t * 50.0))
	var back := Vector2(-cos(angle), -sin(angle))
	var across := Vector2(-back.y, back.x)
	for i in n:
		var at: Vector2 = Vector2(x, y) + back * (1 + i)
		p.dot(roundf(at.x), roundf(at.y), WHITE if i < 2 else (YELLOW if i < n / 2 else ORANGE))
	for sd in [-1.0, 1.0]:
		var at: Vector2 = Vector2(x, y) + back + across * float(sd)
		p.dot(roundf(at.x), roundf(at.y), YELLOW)


func _hazard(p, t: float, y: int, dir := 1.0) -> void:
	for x in 128:
		var on := int(floorf((x + t * 26.0 * dir) / 4.0)) % 2 == 0
		for r in 3:
			var xx := x + (r if dir > 0 else -r)
			p.dot(xx, y + r, YELLOW if on else DARK)


func _title(p, text: String, y: float, t: float, col: Color, scale := 1) -> void:
	if _blink(t, 0.22):
		p.text_center(text, y, scale, col)


func _title_right(p, text: String, y: float, t: float, col: Color) -> void:
	if _blink(t, 0.22):
		p.text(text, 126 - p.text_width(text), y, 1, col)


## The carrier (its deck `deck_y` rows from the top) or a runway on `land`,
## its left end at x. Returns the row the jet's wheels stand on.
func _zone(p, t: float, x: float, carrier: bool, land: String) -> int:
	if carrier:
		_sea(p, t, 29)
		var y := 30 - _h("carrier")
		_spr(p, "carrier", x, y)
		return y + int(_sprite("carrier").deck)
	var col: Color = LAND_COLOUR.get(land, LAND_COLOUR["desert"])
	_ground(p, 0.0, 28, col, 0.0)
	var prop: String = LAND_SPRITE.get(land, "palm")
	for i in 3:
		_spr(p, prop, x + 96.0 - i * 47.0 + _rand(i) * 9.0, 28 - _h(prop))
	p.block(x, 26, 86, 2, DIM)   # the runway
	for i in 9:
		p.block(x + 4 + i * 9, 26, 4, 1, WHITE)
	p.block(x, 25, 2, 1, RED)
	p.block(x + 84, 25, 2, 1, GREEN)
	return 26


## D-775: the middle row of the jet's side sprite (where `_rot` turns it), and
## its nozzle from there (and from the sprite's middle column, 15).
const JET_NOZZLE := {"hero": Vector2(-13.5, 1.5), "lance": Vector2(-14.5, 0.0)}


func _jet_mid() -> float:
	return _h(jet) * 0.5


# --- scenes -------------------------------------------------------------------------
## Stage start: the jet runs down the deck (or the runway) and climbs away.
func takeoff(p, t: float, title: String, sub: String, carrier: bool, land: String) -> void:
	var slide := maxf(0.0, t - 1.25) * 95.0   # the scene falls behind once it is off
	var deck := _zone(p, t, 4.0 - slide, carrier, land)
	var hy := float(deck - _h(jet))
	var run := clampf(t / 1.25, 0.0, 1.0)
	var x := 8.0 + 34.0 * run * run
	var y := hy
	var climb := 0.0   # D-765: its nose up, as it is drawn turned
	if t > 1.25:
		var k := t - 1.25
		x += k * 26.0
		y = maxf(9.0, hy - 15.0 * (1.0 - pow(1.0 - minf(k / 1.2, 1.0), 2.0)))
		climb = -0.22 * minf(k * 3.0, 1.0)
		_rot(p, jet, x + 15.0, y + _jet_mid(), climb)
	else:
		_spr(p, jet, x, y)
		if t > 0.2:   # deck smoke behind it
			for i in 5:
				p.dot(x - 8 - i * 3 - fmod(t * 30.0, 3.0), y + 6 - (i % 2), SMOKE)
	if t > 0.15:
		# D-765: from its nozzle (the sprite's (1, 5), 13.5 and 1.5 from where
		# `_rot` turns it), turned with it, straight out behind it.
		# D-775: each jet's own (`JET_NOZZLE`).
		var off: Vector2 = JET_NOZZLE[jet]
		var nz := off.rotated(climb) + Vector2(x + 15.0, y + _jet_mid()) if t > 1.25 else Vector2(x + 15.0 + off.x - 0.5, y + _jet_mid() + off.y - 0.5)
		_flame(p, nz.x, nz.y, t, 5.0 + 6.0 * run, climb)
	if t < 2.2 or _blink(t, 0.2):
		p.text_center(title, 1, 1, YELLOW)
	if t > 1.7:
		p.text_center(sub, 22, 1, WHITE)


## A pick-up: the capsule comes in, the jet takes it, and what it gives shows.
func pickup(p, t: float, kind: String, text: String, col: Color) -> void:
	_clouds(p, t, 30.0)
	_speed(p, t, 5)
	var jx := 12.0
	var jy := 13.0 + roundf(sin(t * 5.0))
	var got := t >= 0.45
	if got:
		var k := t - 0.45
		match kind:
			"P":   # a wider gun: three streams
				for i in 3:
					var dy := (i - 1) * minf(k * 14.0, 5.0)
					for n in 5:
						var bx := jx + 32.0 + fposmod(k * 150.0 + n * 19.0, 92.0)
						p.block(bx, jy + 4.0 + dy * (bx - jx - 30.0) / 60.0, 4, 1, WHITE if n % 2 else RED)   # D-718: the jet's fire is red (D-693)
			"D":   # D-884: the blue gun: one thick line
				for n in 5:
					var bx := jx + 32.0 + fposmod(k * 150.0 + n * 19.0, 92.0)
					p.block(bx, jy + 3.0, 5, 3, col if n % 2 else WHITE)
			"G":   # D-884: the green gun: shots that curve in towards a target
				for i in 3:
					var side := float(i - 1)
					for n in 4:
						var bx := jx + 32.0 + fposmod(k * 150.0 + n * 23.0, 92.0)
						var curve := (bx - jx - 30.0) / 60.0
						p.block(bx, jy + 4.0 + side * 6.0 * (1.0 - clampf(curve, 0.0, 1.0)), 3, 1, col if n % 2 else WHITE)
			"S":   # the shield closes round it
				var a1 := minf(k / 0.4, 1.0) * TAU
				for i in 44:
					var a := TAU * i / 44.0
					if a <= a1 and (k < 0.5 or (i + int(t * 20.0)) % 4 != 0):
						p.dot(jx + 15.0 + cos(a) * 19.0, jy + 4.0 + sin(a) * 8.0, col if i % 3 else WHITE)
			"H":   # homing missiles away
				for i in 2:
					var side := -1.0 if i == 0 else 1.0
					var mx := jx + 14.0 + k * 95.0
					var my := jy + 5.0 + side * (4.0 + 5.0 * sin(minf(k * 3.0, 1.0) * PI * 0.5)) - side * k * 4.0
					p.block(mx, my, 5, 1, WHITE)
					p.dot(mx + 5, my, RED)
					for n in int(minf(k * 40.0, 22.0)):
						p.dot(mx - 1 - n * 2, my + (n % 2) * side, ORANGE if n < 3 else SMOKE)
			"K":   # two drones fall in beside it
				var slide := 1.0 - pow(1.0 - minf(k / 0.5, 1.0), 2.0)
				_spr(p, "drone_red", lerpf(-16.0, jx - 2.0, slide), jy - 8.0)
				_spr(p, "drone_red", lerpf(-16.0, jx - 2.0, slide), jy + 10.0)
			"B":   # a bomb on the rack
				_spr(p, "bomb", jx + 9.0, minf(jy + 9.0, lerpf(31.0, jy + 9.0, minf(k * 4.0, 1.0))), false, RED, 0.6)   # D-718: red (D-688)
				if _blink(t, 0.14):
					p.ring(jx + 14.0, jy + 11.0, 8.0, col, 0.5)
			_:   # a spare jet
				_spr(p, jet, jx + 8.0, jy - 10.0, false, col, 0.5 if _blink(t, 0.14) else 0.0)
	else:   # the capsule, turning, with its letter
		var cx := lerpf(124.0, jx + 30.0, pow(t / 0.45, 0.8))
		var cy := jy + 4.0 + sin(t * 14.0) * 2.0
		p.disc(cx, cy, 5.0, col.darkened(0.45))
		p.ring(cx, cy, 5.0, col)
		p.text(kind, cx - 2, cy - 3, 1, WHITE)
	_spr(p, jet, jx, jy, false, WHITE, 0.8 if (got and t < 0.6) else 0.0)
	_flame(p, jx, jy + 4.0, t, 6.0)
	if got:
		var r := (t - 0.45) * 60.0
		if r < 26.0:
			p.ring(jx + 22.0, jy + 4.0, r, col, 0.6)
		_title_right(p, text, 2, t, col)


## A medal: it spins, and its points.
func medal(p, t: float, text: String) -> void:
	var w := absf(cos(t * 13.0))
	var cx := 22.0
	for dy in range(-8, 9):
		var half := sqrt(maxf(0.0, 64.0 - dy * dy)) * w
		p.block(cx - half, 16 + dy, maxf(1.0, half * 2.0), 1, YELLOW if absf(dy) < 6 else ORANGE)
	if w > 0.5:
		p.block(cx - 1, 11, 2, 10, ORANGE)
		p.block(cx - 3, 13, 2, 2, ORANGE)
	for i in 4:   # glints
		if int(t * 14.0 + i) % 4 == 0:
			p.dot(cx - 12 + _rand(i) * 24.0, 5 + _rand(i + 2.0) * 22.0, WHITE)
	var sc := 2 if p.text_width(text, 2) < 84 else 1
	p.text(text, 126 - p.text_width(text, sc), 9 if sc == 2 else 12, sc, WHITE if _blink(t, 0.16) else YELLOW)


## The bomb goes: the jet stands on its tail and climbs, the bomb falls away.
func bomb(p, t: float, title: String) -> void:
	_clouds(p, t, 40.0)
	var k := t / DURATIONS.bomb
	var x := lerpf(24.0, 78.0, k)
	var y := lerpf(22.0, 4.0, 1.0 - pow(1.0 - k, 2.0))
	var ang := -0.75 * minf(k * 3.0, 1.0)
	_rot(p, jet, x, y, ang)
	for i in 12:   # the burner, along its tail
		var d := 16.0 + i
		p.dot(x - cos(ang) * d, y - sin(ang) * d, WHITE if i < 3 else (CYAN if i < 7 else BLUE))
	var bx := 30.0 + k * 34.0
	var by := 20.0 + k * k * 16.0
	_rot(p, "bomb", bx, by, k * 5.0, RED, 0.6)
	_title_right(p, title, 23, t, YELLOW)


## It goes off: the flash, the dome, the ring along the ground, and all that stood there.
func bomb_blast(p, t: float, title: String) -> void:
	var k := t / DURATIONS.bomb_blast
	if t < 0.07:
		p.block(0, 0, 128, 32, WHITE)
		return
	_ground(p, 0.0, 29, DIM, 0.0)
	var things := [["tank", 12.0], ["gun", 96.0], ["tank", 78.0], ["heli", 34.0]]
	for i in things.size():
		var nm: String = things[i][0]
		var tx: float = things[i][1]
		var reach := absf(tx + 9.0 - 64.0) / 70.0   # when the ring gets there
		if k < reach + 0.12:
			_spr(p, nm, tx, 29 - _h(nm) - (9 if nm == "heli" else 0), tx > 64.0)
		_burst(p, tx + 9.0, 25.0 - (9 if nm == "heli" else 0), (k - reach - 0.1) * 3.0, 7.0)
	var r := 18.0 * (1.0 - pow(1.0 - minf(k * 2.2, 1.0), 2.0))
	var fade := k > 0.6
	for dy in range(0, int(r) + 1):   # the dome: a half disc on the ground
		var half := sqrt(maxf(0.0, r * r - dy * dy)) * 1.35
		for dx in range(-int(half), int(half) + 1):
			var d := sqrt(dx * dx / 1.82 + dy * dy) / maxf(r, 1.0)
			if fade and _rand(dx * 3.1 + dy * 7.7 + floorf(t * 16.0)) < (k - 0.6) * 2.6:
				continue
			p.dot(64 + dx, 29 - dy, WHITE if d < 0.45 else (ORANGE if d < 0.8 else RED))   # D-718: the blast is red (D-684)
	var ring := k * 150.0
	for i in 3:
		p.block(64.0 - ring + i * 5, 28 - i, 3, 1, RED)
		p.block(64.0 + ring - i * 5, 28 - i, 3, 1, RED)
	if k > 0.45:
		_title(p, title, 1, t, YELLOW)


## No bombs: an empty rack.
func no_bombs(p, t: float, title: String) -> void:
	for i in 5:
		var x := 24.0 + i * 20.0
		p.ring(x, 10.0, 4.0, DIM)
		p.block(x - 1, 4, 2, 2, DIM)
		if _blink(t, 0.2):
			p.line(x - 5, 5, x + 5, 15, RED)
			p.line(x - 5, 15, x + 5, 5, RED)
	p.text_center(title, 23, 1, RED if _blink(t, 0.2) else DIM)


## A hit the shield took: the jet jolts in a shower of sparks.
func hit(p, t: float) -> void:
	_speed(p, t, 5)
	var jx := 44.0 + roundf(sin(t * 70.0) * 2.0)
	var jy := 12.0 + roundf(cos(t * 55.0))
	_spr(p, jet, jx, jy, false, WHITE, 0.9 if t < 0.12 else 0.0)
	_flame(p, jx, jy + 4.0, t, 6.0)
	for i in 14:
		var a := TAU * _rand(i)
		var d := 4.0 + t * 60.0 * (0.4 + _rand(i + 5.0))
		p.dot(jx + 20.0 + cos(a) * d, jy + 4.0 + sin(a) * d * 0.7, YELLOW if i % 2 else ORANGE)
	p.ring(jx + 15.0, jy + 4.0, 19.0, CYAN if _blink(t, 0.1) else BLUE, 0.45)


## A shield level lost: fire comes in, the shield bursts into pieces.
func shield_lost(p, t: float, title: String) -> void:
	_clouds(p, t, 30.0)
	var jx := 14.0 + (roundf(sin(t * 60.0) * 2.0) if t < 0.6 else 0.0)
	var jy := 10.0
	for i in 4:   # the rounds coming in
		var bx := 128.0 - (t * 260.0 - i * 26.0)
		if bx > jx + 34.0:
			p.block(bx, jy + 2.0 + i * 1.5, 4, 1, RED)
			p.dot(bx, jy + 2.0 + i * 1.5, WHITE)
	var broke := t - 0.3
	if broke < 0.0:
		p.ring(jx + 15.0, jy + 4.0, 19.0, CYAN, 0.45)
	else:   # its pieces fly off
		for i in 22:
			var a := TAU * i / 22.0
			var d := 19.0 + broke * (30.0 + 40.0 * _rand(i))
			var c: Color = CYAN if _rand(i + floorf(t * 12.0)) > 0.3 else WHITE
			p.dot(jx + 15.0 + cos(a) * d, jy + 4.0 + sin(a) * d * 0.45 + broke * broke * 12.0, c)
			p.dot(jx + 16.0 + cos(a) * d, jy + 4.0 + sin(a) * d * 0.45 + broke * broke * 12.0, c.darkened(0.4))
		_burst(p, jx + 30.0, jy + 4.0, broke * 2.2, 8.0)
	_spr(p, jet, jx, jy, false, RED, 0.7 if (broke > 0.0 and broke < 0.5 and _blink(t, 0.1)) else 0.0)
	_flame(p, jx, jy + 4.0, t, 6.0)
	if broke > 0.0:
		for i in int(minf(broke * 30.0, 16.0)):   # it trails smoke now
			p.dot(jx - 2 - i * 2, jy + 2 - int(i * 0.4) + (i % 2), SMOKE)
		_title_right(p, title, 23, t, RED)


## Shot down: hit, it spins down trailing fire and smoke, and goes in.
func dead(p, t: float, title: String, over_sea: bool) -> void:
	if over_sea:
		_sea(p, t, 29)
	else:
		_ground(p, t, 29, DIM, 20.0)
	var fall := clampf((t - 0.25) / 1.25, 0.0, 1.0)
	var x := 30.0 + fall * 52.0
	var y := 7.0 + fall * fall * 18.0
	if t < 1.5:
		for i in 26:   # what it leaves behind, drifting up
			var back := i * 0.045
			var f2 := clampf((t - back - 0.25) / 1.25, 0.0, 1.0)
			if t - back < 0.25:
				break
			var sx := 30.0 + f2 * 52.0
			var sy := 7.0 + f2 * f2 * 18.0 - back * 9.0
			p.dot(sx - 6 + _rand(i) * 3.0, sy + _rand(i + 3.0) * 3.0, ORANGE if i < 4 else (SMOKE if i % 2 else DIM))
			if i < 7:
				p.dot(sx - 4, sy + 1, YELLOW if i < 3 else RED)
		_rot(p, jet, x, y, fall * fall * 7.5 + 0.3 * fall, RED, 0.5 if _blink(t, 0.12) else 0.0)
		_burst(p, 46.0, 9.0, t / 0.45, 8.0)
	else:
		var k := (t - 1.5) / 0.9
		_burst(p, 84.0, 26.0, k, 15.0)
		_burst(p, 76.0, 24.0, k * 1.3 - 0.2, 8.0)
		_burst(p, 93.0, 25.0, k * 1.3 - 0.35, 9.0)
		if t < 1.58:
			p.block(0, 0, 128, 32, WHITE)
		for i in int(minf((t - 1.5) * 20.0, 14.0)):   # a column of smoke
			p.dot(84 + sin(i * 0.9 + t * 3.0) * 3.0, 24 - i * 1.6, SMOKE if i % 2 else DIM)
	if t > 0.5:
		p.text(title, 2, 2, 1, RED if _blink(t, 0.24) else DIM)


## Power down: the gun's streams thin out, a pip goes dark.
func weapon_down(p, t: float, title: String, level: int, top: int) -> void:
	_speed(p, t, 5)
	var jx := 8.0
	var jy := 6.0
	_spr(p, jet, jx, jy)
	_flame(p, jx, jy + 4.0, t, 5.0)
	var streams := 3 if t < 0.45 else 1
	for i in streams:
		var dy := (i - (streams - 1) * 0.5) * 4.0
		for n in 5:
			var bx := jx + 32.0 + fposmod(t * 150.0 + n * 19.0, 88.0)
			p.block(bx, jy + 4.0 + dy * (bx - jx - 30.0) / 60.0, 4, 1, WHITE if n % 2 else RED)
	for i in top:   # the power pips
		var lit := i < level or (i == level and t < 0.45)
		var going := i == level and t >= 0.45 and t < 0.9
		var c := RED if lit else DARK
		if going:
			c = WHITE if _blink(t, 0.1) else DARK
			p.dot(6 + i * 9 + 3 + (t - 0.45) * 30.0 * (_rand(i) - 0.5), 24 + (t - 0.45) * 14.0, ORANGE)
		p.block(6 + i * 9, 23, 7, 5, c)
	if t > 0.45:
		_title_right(p, title, 22, t, ORANGE)
		for i in 3:   # an arrow down
			p.block(118 - i, 12 + i + fmod(t * 8.0, 3.0), 1 + i * 2, 1, ORANGE)


## Shield up: a ring closes round the jet, piece by piece.
func shield_up(p, t: float, title: String) -> void:
	_clouds(p, t, 30.0)
	var jx := 14.0
	var jy := 8.0
	_spr(p, jet, jx, jy, false, GREEN, 0.5 if (t > 0.8 and t < 1.1) else 0.0)
	_flame(p, jx, jy + 4.0, t, 6.0)
	var shut := minf(t / 0.8, 1.0)
	for i in 48:
		var a := TAU * i / 48.0
		if i / 48.0 <= shut:
			p.dot(jx + 15.0 + cos(a) * 20.0, jy + 4.0 + sin(a) * 8.0, GREEN if (i + int(t * 16.0)) % 5 else WHITE)
	if t > 0.8:
		var r := (t - 0.8) * 50.0
		if r < 34.0:
			p.ring(jx + 15.0, jy + 4.0, 20.0 + r, GREEN.darkened(0.4), 0.4)
		for i in 5:   # sparks of charge running up it
			p.dot(jx + 2 + i * 6, jy + 8 - fposmod(t * 30.0 + i * 4.0, 12.0), WHITE)
		_title_right(p, title, 23, t, GREEN)


## A boss: hazard stripes run, its shape comes out of the dark and lights up.
func warning(p, t: float, title: String, boss_name: String, kind: String) -> void:
	var nm: String = BOSS_SPRITE.get(kind, "battleship")
	var w := _w(nm)
	var h := _h(nm)
	var slide := 1.0 - pow(1.0 - minf(t / 1.5, 1.0), 2.0)
	var x := lerpf(130.0, 126.0 - w, slide)
	var y := 28 - h
	if kind == "battleship":
		_sea(p, t, 27)
		y = 29 - h
	elif kind in GROUND_BOSSES:
		_ground(p, t, 27, DIM, 12.0)
	else:
		_clouds(p, t, 26.0, 6, 24)
		y = 4 + roundi(sin(t * 3.0))
	var dark := 1.0 if t < 1.6 else maxf(0.0, 1.0 - (t - 1.6) * 3.0)
	_spr(p, nm, x, y, false, Color(0.45, 0.05, 0.08), dark)
	if t > 1.6 and t < 2.3:   # its lights come on
		for i in 6:
			if _rand(i + floorf(t * 10.0)) > 0.4:
				p.dot(x + 4 + _rand(i) * (w - 8), y + 3 + _rand(i + 4.0) * (h - 6), YELLOW)
	_hazard(p, t, 0, 1.0)
	_hazard(p, t, 29, -1.0)
	p.block(0, 4, 4 + p.text_width(title) + 2, 9, Color(0, 0, 0))
	if _blink(t, 0.3):
		p.text(title, 3, 5, 1, RED)
	if t > 1.6:
		var shown := boss_name.substr(0, int((t - 1.6) * 26.0))
		p.block(0, 15, 4 + p.text_width(shown) + 2, 9, Color(0, 0, 0))
		p.text(shown, 3, 16, 1, WHITE)


## The boss dies: a chain of explosions, then it goes: under, down or apart.
func boss_dead(p, t: float, title: String, kind: String) -> void:
	var nm: String = BOSS_SPRITE.get(kind, "battleship")
	var w := _w(nm)
	var h := _h(nm)
	var x := 64.0 - w * 0.5 + (roundf(sin(t * 50.0) * 1.5) if t < 2.0 else 0.0)
	var going := clampf((t - 1.3) / 1.0, 0.0, 1.0)
	if kind == "battleship":
		var y := 29 - h + going * going * 20.0
		_spr(p, nm, x, y, false, ORANGE, 0.5 if _blink(t, 0.12) else 0.0, int(h - going * going * 20.0) + 1)
		_sea(p, t, 29)
	elif kind in GROUND_BOSSES:
		_ground(p, 0.0, 29, DIM, 0.0)
		var y2 := 29 - h
		var gone := int(going * h * 0.8)   # it falls in from the top
		var s := _sprite(nm)
		var fx: PackedInt32Array = s.x
		var fy: PackedInt32Array = s.y
		var fc: PackedColorArray = s.c
		for i in fx.size():
			if kind == "mecha_tank":   # D-718: it does not go down: it is blown apart (D-706)
				if _rand(i) > going:
					var ox := (fx[i] - w * 0.5) * (1.0 + going * 2.5)
					var oy := (fy[i] - h * 0.5) * (1.0 + going * 2.5) + going * going * 6.0
					p.dot(x + w * 0.5 + ox, minf(28.0, y2 + h * 0.5 + oy), fc[i].lerp(ORANGE, maxf(going, 0.5 if _blink(t, 0.12) else 0.0)))
			elif fy[i] >= gone:
				p.dot(x + fx[i], y2 + fy[i], fc[i].lerp(ORANGE, 0.5 if _blink(t, 0.12) else 0.0))
			elif _rand(i + floorf(t * 8.0)) > 0.86:   # rubble coming down
				p.dot(x + fx[i] + (_rand(i) - 0.5) * 8.0, minf(28.0, y2 + fy[i] + going * 30.0 * _rand(i + 2.0)), DIM)
	else:
		_clouds(p, t, 26.0)
		_rot(p, nm, 64.0 + going * 10.0, 3.0 + h * 0.5 + going * going * 30.0, going * 1.1, ORANGE, 0.5 if _blink(t, 0.12) else 0.0)
		for i in int(going * 20.0):
			p.dot(64.0 + going * 10.0 - i * 1.5 + _rand(i) * 4.0, 3.0 + h * 0.5 + going * going * 30.0 - i * 1.8, SMOKE if i % 2 else ORANGE)
	if t < 2.2:
		for i in 9:   # the chain
			var t0 := i * 0.2
			_burst(p, 64.0 - w * 0.4 + _rand(i + 1.0) * w * 0.8, 29.0 - h * 0.25 - _rand(i + 7.0) * h * 0.6,
				(t - t0) / 0.5, 5.0 + _rand(i + 3.0) * 5.0)
	if t > 1.9 and t < 2.0:
		p.block(0, 0, 128, 32, WHITE)
	_burst(p, 64.0, 20.0, (t - 1.9) / 0.9, 22.0)
	if t > 2.3:
		var jet_x := (t - 2.3) * 150.0 - 34.0   # the jet goes over
		_spr(p, jet, jet_x, 20)
		_flame(p, jet_x, 24.0, t, 9.0)
		_title(p, title, 5, t, GREEN)


## The approach: the deck (or the runway) comes up ahead, the jet comes down to it.
func approach(p, t: float, title: String, carrier: bool, land: String) -> void:
	var k := clampf(t / 2.6, 0.0, 1.0)
	var zx := lerpf(134.0, 58.0, 1.0 - pow(1.0 - k, 2.0))
	var deck := _zone(p, t, zx, carrier, land)
	var jx := 6.0 + k * 10.0
	var jy := lerpf(2.0, deck - 14.0, k)
	for i in 12:   # the glide slope, down to the deck
		var f := i / 12.0
		if (i + int(t * 10.0)) % 3 != 0:
			p.dot(lerpf(jx + 32.0, zx + 6.0, f), lerpf(jy + 6.0, deck - 1.0, f), GREEN)
	_rot(p, jet, jx + 15.0, jy + _jet_mid(), 0.1)
	p.dot(jx + 10, jy + 9, WHITE)   # wheels down
	p.dot(jx + 22, jy + 9, WHITE)
	_flame(p, jx, jy + 3.0, t, 3.0)
	for i in 3:   # the landing lights at the deck's end
		p.dot(zx + 1 + i * 2, deck - 1, YELLOW if (i + int(t * 6.0)) % 3 == 0 else RED)
	p.block(0, 22, p.text_width(title) + 5, 10, Color(0, 0, 0))
	if _blink(t, 0.3):
		p.text(title, 2, 23, 1, CYAN)


## Down: how it went. perfect: it takes the wire and stops on the mark; good:
## it runs long; rough: it bounces and smokes; miss: it goes round again.
func landed(p, t: float, title: String, rating: String, carrier: bool, land: String) -> void:
	var zx := 30.0
	var deck := _zone(p, t, zx, carrier, land)
	var hy := float(deck - _h(jet))
	var k := clampf(t / 1.5, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - k, 3.0)
	var col := GREEN
	match rating:
		"miss":
			col = RED
			var x := -30.0 + t * 85.0
			var y := hy - 4.0 - maxf(0.0, t - 0.7) * 14.0
			_rot(p, jet, x + 15.0, y + _jet_mid(), -0.3 * clampf((t - 0.5) * 3.0, 0.0, 1.0))
			_flame(p, x, y + 5.0, t, 10.0)
			for i in 4:   # the wave-off lights
				p.dot(zx + 3 + i * 3, deck - 1, RED if _blink(t, 0.16) else DARK)
		"rough":
			col = ORANGE
			var x2 := lerpf(-30.0, zx + 22.0, ease)
			var bounce := absf(sin(k * PI * 3.0)) * 6.0 * (1.0 - k)
			_rot(p, jet, x2 + 15.0, hy + _jet_mid() - bounce, 0.12 * sin(k * 20.0) * (1.0 - k))
			for i in int(k * 12.0):   # its tyres smoke
				p.dot(x2 - i * 2.5 + _rand(i) * 2.0, deck - 1 - _rand(i + 3.0) * 3.0 - (t * 4.0 if k >= 1.0 else 0.0), SMOKE)
			if k < 1.0 and bounce < 1.0:
				p.dot(x2 + 10, deck - 1, YELLOW)
				p.dot(x2 + 12, deck - 2, ORANGE)
		_:
			var stop := zx + (8.0 if rating == "perfect" else 20.0)
			var x3 := lerpf(-30.0, stop, ease)
			_spr(p, jet, x3, hy)
			if rating == "perfect":
				p.line(x3 + 2, hy + 7, zx + 6, deck, WHITE)   # the wire
				p.block(zx + 4, deck, 5, 1, YELLOW)
				if k >= 1.0:
					for i in 8:   # it shines
						if int(t * 12.0 + i) % 3 == 0:
							var gx := x3 - 4 + _rand(i) * 40.0
							var gy := hy - 6 + _rand(i + 4.0) * 12.0
							p.dot(gx, gy, WHITE)
							p.dot(gx + 1, gy, YELLOW)
							p.dot(gx, gy + 1, YELLOW)
			elif k < 1.0:
				p.dot(x3 + 8, deck - 1, SMOKE)
	p.block(0, 0, 128, 9, Color(0, 0, 0))
	if t > 0.9 or rating == "miss":
		_title(p, title, 1, t, col)


## Game over: night, the wreck burning on the water, a parachute coming down.
func game_over(p, t: float, title: String, score: String) -> void:
	for i in 14:   # stars
		if _rand(i + floorf(t * 2.0 + i)) > 0.2:
			p.dot(_rand(i) * 128.0, _rand(i + 9.0) * 18.0, DIM)
	p.disc(6, 22, 4, Color(0.9, 0.9, 0.75))   # the moon
	p.disc(4, 21, 3.2, Color(0, 0, 0))
	var bob := roundf(sin(t * 2.2))
	_rot(p, jet, 40.0, 27.0 + bob, 0.5)
	for i in 16:   # it burns
		var sy := 24.0 + bob - i * 1.5
		p.dot(38.0 + sin(i * 0.8 + t * 3.0) * (1.0 + i * 0.25), sy, (YELLOW if i < 2 else ORANGE) if i < 4 else (SMOKE if i % 2 else DIM))
	_sea(p, t * 0.5, 28)
	var cy := minf(-8.0 + t * 9.0, 22.0)   # the parachute
	var cx := 118.0 + sin(t * 1.6) * 3.0
	if cy < 22.0 or t < 3.4:
		for dy in 5:
			var half := sqrt(maxf(0.0, 36.0 - (5 - dy) * (5 - dy) * 1.4))
			p.block(cx - half, cy + dy, half * 2.0, 1, WHITE if (dy + int(cx)) % 2 else RED)
		p.line(cx - 5, cy + 5, cx, cy + 10, DIM)
		p.line(cx + 5, cy + 5, cx, cy + 10, DIM)
		p.block(cx - 1, cy + 10, 2, 3, YELLOW)
	if t > 0.8:
		if t > 1.6 or _blink(t, 0.2):
			p.text_center(title, 1, 2, RED)
	if t > 1.8:
		p.text_center(score, 17, 1, YELLOW)


## A barrel roll: the jet seen from above, turning over, lightning round it.
func roll(p, t: float, title: String) -> void:
	for i in 9:   # the ground rushing under it
		var y := fposmod(t * 120.0 + i * 11.0, 40.0) - 4.0
		p.block(8 + _rand(i) * 46.0, y, 1, 4, DARK)
	var k := t / DURATIONS.roll
	var cx := 30.0 + sin(k * PI) * 10.0
	_spr(p, jet + "_top", cx - 7.0, 7, false, WHITE, 0.0, 999, cos(k * TAU))
	for i in 3:   # red lightning
		var x := cx - 12.0 + i * 12.0 + _rand(i + floorf(t * 20.0)) * 4.0
		var y2 := 4.0
		for n in 6:
			var nx := x + (_rand(i * 9.0 + n + floorf(t * 20.0)) - 0.5) * 7.0
			p.line(x, y2, nx, y2 + 4.0, RED if n % 2 else WHITE)
			x = nx
			y2 += 4.0
	p.dot(cx - 2, 27, YELLOW)
	p.dot(cx + 2, 27, YELLOW)
	_title_right(p, title, 12, t, RED)


## The boss's beam: it gathers its charge, then fires along the screen; the jet rolls clear.
func beam(p, t: float, title: String, kind: String) -> void:
	var nm: String = BOSS_SPRITE.get(kind, "battleship")
	var w := _w(nm)
	var h := _h(nm)
	var x := 128.0 - minf(w * 0.62, 44.0)
	_spr(p, nm, x, 16.0 - h * 0.5)
	var mx := x - 1.0
	var my := 16.0
	var blue := kind == "mecha_tank"   # D-718: the beams are red; the robot's laser is blue (D-704)
	var hot: Color = CYAN if blue else ORANGE
	var deep: Color = BLUE if blue else RED
	if t < 0.85:
		for i in 18:   # the charge, drawn in
			var a := TAU * _rand(i)
			var d := 26.0 * (1.0 - fposmod(t * 2.0 + _rand(i + 3.0), 1.0))
			p.dot(mx + cos(a) * d - d * 0.5, my + sin(a) * d * 0.6, hot if i % 2 else WHITE)
		p.disc(mx, my, 1.0 + t * 4.0, WHITE if _blink(t, 0.08) else hot)
		_spr(p, jet, 6, 12)
		_flame(p, 6, 16.0, t, 5.0)
	else:
		var k := t - 0.85
		var thick := 4.0 * minf(k * 10.0, 1.0) * (1.0 if k < 0.6 else maxf(0.0, 1.0 - (k - 0.6) * 4.0))
		for dy in range(-int(thick), int(thick) + 1):
			var c := WHITE if absf(dy) < thick * 0.4 else (hot if (dy + int(t * 40.0)) % 2 == 0 else deep)
			p.block(0, my + dy, mx, 1, c)
		p.disc(mx, my, thick + 2.0, WHITE)
		var up := minf(k * 5.0, 1.0)   # the jet rolls up out of it
		_rot(p, jet, 21.0, 16.0 - up * 11.0, -k * TAU * 1.5 if k < 0.67 else 0.0)
		_title(p, title, 24, t, hot)


## A wingman goes down.
func wingman_lost(p, t: float, title: String) -> void:
	_clouds(p, t, 30.0)
	var k := t / DURATIONS.wingman_lost
	var x := 30.0 + k * 20.0
	var y := 8.0 + k * k * 22.0
	if k < 0.75:
		_rot(p, "drone_red", x, y, k * 6.0, ORANGE, 0.5 if _blink(t, 0.1) else 0.0)
		for i in int(k * 22.0):
			p.dot(x - i * 1.2 + _rand(i) * 3.0, y - i * 1.4, ORANGE if i < 3 else SMOKE)
	_burst(p, 30.0, 8.0, k * 3.0, 7.0)
	_burst(p, x, y, (k - 0.7) * 3.4, 9.0)
	_title_right(p, title, 3, t, RED)


## A whole flight shot down: they go one after the other, and what they carried falls out.
func flight_down(p, t: float, title: String) -> void:
	_speed(p, t, 6)
	_spr(p, jet, 2, 20)
	_flame(p, 2, 24.0, t, 5.0)
	for i in 4:
		var bx := 46.0 + i * 20.0
		var by := 3.0 + i * 5.0
		var t0 := 0.1 + i * 0.16
		if t < t0 + 0.05:
			_spr(p, "bandit", bx, by, true)
			var sx := 34.0 + fposmod(t * 200.0, bx - 30.0)   # our fire reaching it
			p.block(sx, lerpf(24.0, by + 3.0, (sx - 34.0) / maxf(bx - 34.0, 1.0)), 4, 1, RED)
		_burst(p, bx + 10.0, by + 3.0, (t - t0) / 0.5, 8.0)
	if t > 0.75:   # the capsule, falling
		var cy := 18.0 + (t - 0.75) * 30.0
		p.disc(116, cy, 3.0, RED)
		p.dot(116, cy, WHITE)
	if t > 0.5:
		p.text(title, 36, 24, 1, GREEN if _blink(t, 0.2) else DIM)


## Something big destroyed: it, the explosion, its points.
func kill(p, t: float, kind: String, score: String) -> void:
	var nm: String = KILL_SPRITE.get(kind, "bomber")
	var w := _w(nm)
	var h := _h(nm)
	var x := 30.0 - w * 0.5
	var y := 16.0 - h * 0.5
	if t < 0.2:
		_spr(p, nm, x + roundf(sin(t * 80.0) * 1.5), y, true, WHITE, 0.8 if _blink(t, 0.08) else 0.0)
	else:
		var k := (t - 0.2) / 0.65
		var s := _sprite(nm)
		var kx: PackedInt32Array = s.x
		var ky: PackedInt32Array = s.y
		var kc: PackedColorArray = s.c
		for i in kx.size():   # it comes apart
			if _rand(i) > k:
				var dx := (kx[i] - w * 0.5) * (1.0 + k * 1.5)
				var dy := (ky[i] - h * 0.5) * (1.0 + k * 1.5) + k * k * 8.0
				p.dot(30.0 - dx, 16.0 + dy, kc[i].lerp(ORANGE, k))
	_burst(p, 30.0, 16.0, (t - 0.12) / 0.6, 12.0)
	_burst(p, 22.0, 13.0, (t - 0.25) / 0.5, 6.0)
	_burst(p, 39.0, 19.0, (t - 0.33) / 0.5, 7.0)
	var sc := 2 if p.text_width(score, 2) < 62 else 1
	p.text(score, 126 - p.text_width(score, sc), 9 if sc == 2 else 12, sc, WHITE if _blink(t, 0.14) else YELLOW)
