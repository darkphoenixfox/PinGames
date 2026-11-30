## NEON MAW DMD scenes (D-654): each event as a small scene in 128x32 dots,
## drawn here in lines like the game itself. The game plays them with
## Dmd.play(Callable(anims, name).bindv(args), DURATIONS[name]).
## Pure drawing: texts arrive already translated.
extends RefCounted

const DURATIONS := {"well": 1.8, "warning": 2.8, "kill": 0.8, "chain": 1.3, "mult": 1.2, "dive": 0.9, "dead": 2.0,
	"extra": 1.6, "boss_hit": 1.3, "boss_dead": 3.0, "warp": 2.2, "game_over": 4.5}
## A higher one cuts in on a lower; equal ones too, unless both are 0.
const PRIORITY := {"kill": 0, "dive": 0, "mult": 1, "chain": 1, "extra": 2, "boss_hit": 2, "well": 2, "warp": 3,
	"dead": 3, "warning": 3, "boss_dead": 4, "game_over": 5}

const CYAN := Color(0.25, 0.8, 1.0)
const PINK := Color(1.0, 0.3, 0.85)
const RED := Color(1.0, 0.2, 0.25)
const YELLOW := Color(1.0, 0.85, 0.2)
const ORANGE := Color(1.0, 0.5, 0.1)
const WHITE := Color(1, 1, 1)
const DIM := Color(0.2, 0.3, 0.45)
const KIND_COL := {"brute": Color(0.65, 0.35, 1.0), "spitter": YELLOW, "dart": WHITE}


func _rand(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)


func _blink(t: float, period: float) -> bool:
	return fmod(t, period) < period * 0.62


func _ring_pts(n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		out.append(Vector2(cos(TAU * i / n), sin(TAU * i / n)))
	return out


## A well seen from over its rim: the rim (`pts`, in a unit circle, y up),
## its bottom, the lanes between. `r` is the rim's size in dots, `deep` (0..1)
## how small the bottom is, `turn` turns it.
func _well(p, cx: float, cy: float, r: float, pts: PackedVector2Array, col: Color, deep: float = 0.25, turn: float = 0.0) -> void:
	var prev := Vector2.ZERO
	var prev_in := Vector2.ZERO
	for i in pts.size():
		var q := pts[i].rotated(turn)
		var o := Vector2(cx + q.x * r * 1.5, cy - q.y * r)
		var inner := Vector2(cx + q.x * r * 1.5 * deep, cy - 1.0 - q.y * r * deep)
		p.line(o.x, o.y, inner.x, inner.y, col.darkened(0.55))
		if i > 0:
			p.line(prev.x, prev.y, o.x, o.y, col)
			p.line(prev_in.x, prev_in.y, inner.x, inner.y, col.darkened(0.3))
		prev = o
		prev_in = inner


## The rider: a claw, its points up, at (x, y) (its foot).
func _rider(p, x: float, y: float, col: Color = CYAN) -> void:
	p.line(x - 4, y, x - 3, y - 4, col)
	p.line(x + 4, y, x + 3, y - 4, col)
	p.line(x - 3, y - 4, x - 1, y - 2, col)
	p.line(x + 3, y - 4, x + 1, y - 2, col)
	p.line(x - 4, y, x + 4, y, col)
	p.dot(x, y - 3, WHITE)


## A crawler: a vee on legs.
func _crawler(p, x: float, y: float, col: Color = RED, big: bool = false) -> void:
	var s := 2.0 if big else 1.0
	p.line(x - 3 * s, y, x - 2 * s, y - 3 * s, col)
	p.line(x - 2 * s, y - 3 * s, x, y - s, col)
	p.line(x, y - s, x + 2 * s, y - 3 * s, col)
	p.line(x + 2 * s, y - 3 * s, x + 3 * s, y, col)


func _burst(p, cx: float, cy: float, k: float, r: float, col: Color) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var grow := 1.0 - pow(1.0 - k, 2.0)
	for i in 14:
		var a := TAU * i / 14.0 + _rand(i + cx)
		var d0 := r * grow * 0.55
		var d1 := r * grow
		if _rand(i * 5.0 + floorf(k * 12.0)) > k * 0.8:
			p.line(cx + cos(a) * d0 * 1.4, cy + sin(a) * d0, cx + cos(a) * d1 * 1.4, cy + sin(a) * d1, WHITE if k < 0.3 else col)


func _stars(p, t: float, speed: float = 0.0) -> void:
	for i in 18:
		var a := TAU * _rand(i)
		var d := fposmod(_rand(i + 7.0) * 60.0 + t * speed * (20.0 + 30.0 * _rand(i + 3.0)), 70.0)
		var x := 64.0 + cos(a) * d * 1.6
		var y := 16.0 + sin(a) * d * 0.6
		if x >= 0.0 and x < 128.0 and y >= 0.0 and y < 32.0:
			if speed > 0.0:
				p.line(x, y, x - cos(a) * minf(d * 0.2, 6.0), y - sin(a) * minf(d * 0.08, 2.0), DIM)
			p.dot(x, y, WHITE if _rand(i + 1.0) > 0.6 else DIM)


# --- the scenes -----------------------------------------------------------------------
## A new well: its own shape turns into place, its number beside it.
func well(p, t: float, title: String, pts: PackedVector2Array) -> void:
	var k := 1.0 - pow(1.0 - minf(t / 0.9, 1.0), 3.0)
	_stars(p, t)
	_well(p, 26, 16, 13.0 * k, pts, CYAN, 0.25, (1.0 - k) * 2.5)
	if k >= 1.0 and pts.size() > 1:
		var lane := int(t * 6.0) % (pts.size() - 1)
		var a := pts[lane]
		var b := pts[lane + 1]
		_rider(p, 26 + (a.x + b.x) * 0.5 * 19.5, 16 - (a.y + b.y) * 0.5 * 13.0 + 2, WHITE)
	if t > 0.35 and (t > 0.9 or _blink(t, 0.14)):
		p.text(title, 126 - p.text_width(title, 2), 9, 2, CYAN.lerp(PINK, clampf((t - 0.6) * 1.5, 0.0, 1.0)))


## The boss: its heart beats at the bottom of the well, plates turning round it.
func warning(p, t: float, title: String, boss_name: String) -> void:
	var beat := 1.0 + 0.25 * maxf(0.0, sin(t * 9.0))
	_well(p, 30, 16, 14, _ring_pts(10), RED.darkened(0.3), 0.5, t * 0.6)
	p.disc(30, 15, 3.5 * beat, PINK)
	p.disc(30, 15, 1.6 * beat, WHITE)
	for i in 5:
		var a := TAU * i / 5.0 - t * 1.6
		p.block(30 + cos(a) * 12.0 - 1, 15 + sin(a) * 7.0 - 1, 3, 2, ORANGE)
	if _blink(t, 0.4):
		p.text(title, 126 - p.text_width(title, 2), 2, 2, RED)
	p.text(boss_name, 126 - p.text_width(boss_name, 1), 21, 1, YELLOW)
	var run := fposmod(t * 12.0, 9.0)
	for i in 7:   # hazard stripes
		p.line(58 + i * 9 + run, 30, 61 + i * 9 + run, 30, ORANGE)


func kill(p, t: float, kind: String, score: String) -> void:
	var col: Color = KIND_COL.get(kind, RED)
	if t < 0.12:
		_crawler(p, 22, 22, col, true)
	_burst(p, 22, 16, t / 0.8, 14.0, col)
	p.text(score, 126 - p.text_width(score, 2), 9 - minf(t * 6.0, 3.0), 2, YELLOW if _blink(t, 0.16) else WHITE)


## Mines going off one after another along the rim.
func chain(p, t: float, title: String) -> void:
	p.line(0, 28, 127, 28, CYAN.darkened(0.4))
	for i in 5:
		var x := 14.0 + i * 25.0
		var k := (t - i * 0.13) / 0.6
		if k <= 0.0:
			p.disc(x, 22, 2.5, ORANGE)
			for a in 4:
				p.dot(x + cos(a * PI * 0.5 + t * 4.0) * 4.0, 22 + sin(a * PI * 0.5 + t * 4.0) * 4.0, YELLOW)
		else:
			_burst(p, x, 22, k, 9.0, ORANGE)
	if t > 0.3 and _blink(t, 0.2):
		p.text_center(title, 3, 2, YELLOW)


## The multiplier: cores fly in to the figure.
func mult(p, t: float, n: int) -> void:
	var s := "x%d" % n
	for i in 10:
		var k := fposmod(t * 1.6 + _rand(i), 1.0)
		var a := TAU * _rand(i + 4.0)
		var d := (1.0 - k) * 60.0
		var x := 64.0 + cos(a) * d * 1.3
		var y := 16.0 + sin(a) * d * 0.5
		p.dot(x, y, WHITE)
		p.dot(x + 1, y, CYAN)
		p.dot(x, y + 1, CYAN)
	var sc := 3 if t < 0.25 else 2
	p.text_center(s, 16 - sc * 4, sc, PINK if _blink(t, 0.18) else WHITE)


## The dive: the rider goes down its lane, the lane's rungs rushing past.
func dive(p, t: float, title: String) -> void:
	var k := sin(PI * clampf(t / 0.8, 0.0, 1.0))
	p.line(4, 31, 30, 2, CYAN)
	p.line(60, 31, 34, 2, CYAN)
	for i in 5:
		var r := fposmod(i / 5.0 - t * 2.5, 1.0)
		p.line(lerpf(30.0, 4.0, r), lerpf(2.0, 31.0, r), lerpf(34.0, 60.0, r), lerpf(2.0, 31.0, r), CYAN.darkened(0.6))
	var y := lerpf(30.0, 8.0, k)
	_rider(p, 32, y, WHITE)
	for i in 4:
		p.dot(32 + (_rand(i + floorf(t * 30.0)) - 0.5) * 8.0, y + 2 + i * 2, CYAN)
	if _blink(t, 0.15):
		p.text(title, 126 - p.text_width(title, 2), 9, 2, CYAN)


## The rider lost: a crawler on the rim reaches it, and it bursts.
func dead(p, t: float, title: String) -> void:
	p.line(0, 27, 127, 27, CYAN.darkened(0.3))
	for i in 9:
		p.line(i * 16, 27, i * 16 - 3, 31, CYAN.darkened(0.6))
	if t < 0.5:
		_rider(p, 40, 26, CYAN)
		_crawler(p, lerpf(70.0, 46.0, t / 0.5), 26, RED, true)
	else:
		_burst(p, 40, 20, (t - 0.5) / 1.0, 18.0, CYAN)
		if t < 1.2:
			_crawler(p, 46, 26, RED, true)
	if t > 0.7 and _blink(t, 0.3):
		p.text(title, 126 - p.text_width(title, 1), 6, 1, RED)


func extra(p, t: float, title: String) -> void:
	var y := lerpf(40.0, 26.0, 1.0 - pow(1.0 - minf(t / 0.5, 1.0), 2.0))
	for i in 3:
		_rider(p, 12 + i * 12, y if i == 2 else 26.0, WHITE if (i == 2 and _blink(t, 0.2)) else CYAN)
	p.ring(36, y - 2, fposmod(t * 14.0, 10.0), PINK)
	p.text(title, 126 - p.text_width(title, 1), 12, 1, YELLOW if _blink(t, 0.2) else WHITE)


## The boss wounded: the rider comes through a gap in its plates into the heart.
func boss_hit(p, t: float, title: String, hp_left: int) -> void:
	var shake := (_rand(floorf(t * 30.0)) - 0.5) * 3.0 if t > 0.3 and t < 0.8 else 0.0
	p.disc(30 + shake, 15, 6, PINK if t < 0.3 or _blink(t, 0.1) else WHITE)
	p.disc(30 + shake, 15, 2.5, WHITE)
	for i in range(1, 6):   # (the gap is where 0 would be)
		var a := TAU * i / 6.0 + PI * 0.5
		p.block(30 + cos(a) * 15.0 - 2, 15 + sin(a) * 10.0 - 1, 4, 3, ORANGE)
	if t < 0.3:
		_rider(p, 30, lerpf(31.0, 24.0, t / 0.3), WHITE)
	else:
		_burst(p, 30, 15, (t - 0.3) / 0.8, 16.0, PINK)
	p.text(title, 126 - p.text_width(title, 1), 5, 1, YELLOW if _blink(t, 0.2) else WHITE)
	for i in hp_left:
		p.block(122 - i * 6, 20, 4, 5, PINK)


func boss_dead(p, t: float, title: String) -> void:
	_stars(p, t)
	if t < 1.6:
		for i in 6:
			var k := (t - i * 0.2) / 0.7
			_burst(p, 20 + _rand(i) * 88.0, 6 + _rand(i + 3.0) * 20.0, k, 12.0, PINK if i % 2 == 0 else ORANGE)
		p.disc(64, 16, maxf(0.0, 6.0 - t * 4.0), WHITE)
	else:
		p.ring(64, 16, (t - 1.6) * 60.0, PINK, 0.4)
		p.ring(64, 16, maxf(0.0, t - 1.8) * 60.0, CYAN, 0.4)
	if t > 1.2 and _blink(t, 0.25):
		p.text_center(title, 12, 1, YELLOW)


## The well cleared: down through it and out.
func warp(p, t: float, title: String, bonus: String) -> void:
	_stars(p, t, 1.0 + t * 2.0)
	for i in 4:
		var k := fposmod(t * 1.3 + i / 4.0, 1.0)
		_well(p, 64, 16, 2.0 + k * k * 40.0, _ring_pts(8), CYAN.lerp(PINK, k).darkened(1.0 - k), 0.8, t + i)
	if _blink(t, 0.22):
		p.text_center(title, 4, 2, WHITE)
	p.text_center(bonus, 22, 1, YELLOW)


## The game over: the well goes dark, lane by lane.
func game_over(p, t: float, title: String, score: String) -> void:
	var pts := _ring_pts(12)
	var lit := clampi(12 - int(t * 5.0), 0, 12)
	for i in 12:
		var col := CYAN if i < lit else Color(0.08, 0.1, 0.16)
		var a := pts[i]
		var b := pts[i + 1]
		p.line(24 + a.x * 20.0, 16 - a.y * 13.0, 24 + b.x * 20.0, 16 - b.y * 13.0, col)
		p.line(24 + a.x * 20.0, 16 - a.y * 13.0, 24 + a.x * 5.0, 15 - a.y * 3.0, col.darkened(0.5))
	if t < 2.4:
		for i in 6:
			p.dot(24 + (_rand(i + floorf(t * 8.0)) - 0.5) * 30.0, 16 + (_rand(i + 5.0 + floorf(t * 8.0)) - 0.5) * 18.0, RED)
	if t > 0.6:
		p.text(title, 126 - p.text_width(title, 1), 5, 1, RED)
	if t > 1.4:
		p.text(score, 126 - p.text_width(score, 2), 15, 2, YELLOW if _blink(t, 0.5) else WHITE)
