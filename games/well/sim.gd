## NEON MAW rules (D-654): a rider on the rim of a well, things climbing out of it.
##
## The well is a tube of `lanes` lanes; depth `z` runs from 0 (the rim, where
## the rider is) to 1 (the bottom, where things come from). Everything is in a
## lane at a depth. The rider fires down its lane by itself. Its three inputs:
##   left / right   step round the rim (held: it keeps stepping)
##   both together  FLIP: jump to the lane opposite
##   dive           DIVE: ride down the lane and back, smashing what is in it
##                  and taking the cores that dead things leave (they sink).
## Cores raise the multiplier; it runs down again when none are taken.
## Pure rules: no nodes. The view reads the arrays and `events`.
extends RefCounted

const MODES := ["arcade", "rush", "iron"]
const RUSH_SECONDS := 180.0
const RUSH_DEATH_COST := 6.0     # s lost for a death in RUSH (lives are endless there)

const REPEAT_DELAY := 0.17       # s a side is held before the rider keeps stepping
const REPEAT_RATE := 0.07        # s a step, then
const CHORD_UNDO := 0.12         # a step this soon before a FLIP was part of pressing both: undone
const FLIP_COOLDOWN := 0.45
const FIRE_RATE := 0.17          # s between shots
const MAX_SHOTS := 5
const SHOT_SPEED := 2.7          # z a second
const DIVE_TIME := 0.8           # s down and back
const DIVE_RECHARGE := 5.5       # s to a full charge
const DIVE_REACH := 0.09         # how near in z the diving rider smashes and takes
const CORE_CHARGE := 0.1         # dive charge a core gives
const CORE_FALL := 0.15          # z a second a core sinks
const CORE_POINTS := 100
const MULT_MAX := 20
const MULT_HOLD := 7.0           # s without a core before the multiplier drops one
const BURST_REACH := 1           # lanes each side the surfacing rider clears of rim walkers
const SAFE_AFTER_DIVE := 0.45
const SAFE_AFTER_RESPAWN := 2.2
const DEAD_TIME := 1.6
const INTRO_TIME := 1.5
const WARP_TIME := 2.2
const DEEP_Z := 0.7              # a kill by a shot below this is a deep shot: half as much again
const EXTRA_LIFE_AT := [50000, 200000, 500000]
const EXTRA_LIFE_EVERY := 500000   # after those

const WALK_HOP := 0.4            # s between a rim walker's steps
const WALK_LIFE := 6.5           # s on the rim, then it drops back in
const MINE_REACH_Z := 0.22
const BOSS_EVERY := 10   # D-662: was 5

## hp, points, z a second, cores left.
const KINDS := {
	"crawler": {"hp": 1, "score": 100, "speed": 0.16, "cores": 1},
	"weaver": {"hp": 1, "score": 150, "speed": 0.14, "cores": 1},
	"spitter": {"hp": 2, "score": 250, "speed": 0.22, "cores": 2},
	"twin": {"hp": 1, "score": 150, "speed": 0.13, "cores": 0},
	"kid": {"hp": 1, "score": 75, "speed": 0.25, "cores": 1},
	"mine": {"hp": 1, "score": 100, "speed": 0.09, "cores": 0},
	"dart": {"hp": 1, "score": 300, "speed": 0.95, "cores": 1},
	"brute": {"hp": 5, "score": 500, "speed": 0.075, "cores": 3},
}
## The well a kind first climbs out of.
const FIRST_WELL := {"crawler": 1, "weaver": 2, "spitter": 3, "mine": 4, "twin": 6, "dart": 7, "brute": 8}

## The wells, in order (then round again, faster): shape, lanes, closed.
const WELLS := [
	["ring", 12, true], ["square", 12, true], ["vee", 10, false], ["tri", 12, true],
	["hex", 12, true], ["wave", 12, false], ["star", 10, true], ["stairs", 12, false],
	["oval", 16, true], ["clover", 16, true], ["cup", 12, false], ["plus", 12, true],
	["bolt", 10, false], ["eye", 14, true], ["gear", 16, true], ["crown", 12, false],
]   # (every fifth is closed: the boss turns round it)

var mode := "arcade"
var lanes := 12
var closed := true
var well := 1
var phase := "intro"           # intro | play | warp | over
var phase_t := 0.0
var time := 0.0
var time_left := 0.0           # RUSH
var score := 0
var lives := 3
var mult := 1
var mult_t := 0.0              # s left before it drops
var best_mult := 1
var flawless := true           # no rider lost in this well

var lane := 0
var alive := true
var dead_t := 0.0
var safe_t := 0.0
var dive := 1.0                # charge, 0..1
var dive_t := -1.0             # >= 0: diving, s into it
var dive_z := 0.0
var god := false               # dev

var shots: Array = []          # {lane, z}
var enemies: Array = []        # {id, kind, lane, z, hp, state, t, ...}
var cores: Array = []          # {id, lane, z}
var bolts: Array = []          # {id, lane, z}
var boss: Dictionary = {}      # {z, hp, max_hp, plates: Array[int], shift, turn_t, dir, spawn_t, n}
var events: Array = []

var _rng := RandomNumberGenerator.new()
var _next_id := 1
var _wave: Array = []          # [time, kind, lane], in order
var _wave_i := 0
var _wave_t := 0.0
var _fire_t := 0.0
var _prev_l := false
var _prev_r := false
var _prev_dive := false
var _hold_t := 0.0
var _rep_t := 0.0
var _flip_t := 0.0
var _last_step_t := -9.0
var _last_step_from := 0
var _extra_i := 0
var _chain := 0                # kills in the blast being worked out


func setup(start_lives: int = 3, game_mode: String = "arcade", first_well: int = 1, rng_seed: int = 20261129) -> void:
	mode = game_mode if MODES.has(game_mode) else "arcade"
	lives = 1 if mode == "iron" else start_lives
	time_left = RUSH_SECONDS
	_rng.seed = rng_seed
	score = 0
	mult = 1
	_extra_i = 0
	well = first_well
	_enter_well()


# --- the wells ----------------------------------------------------------------------
static func well_def(n: int) -> Array:
	var def: Array = WELLS[(n - 1) % WELLS.size()]
	if n % BOSS_EVERY == 0 and not bool(def[2]):   # the boss turns round its well: it must be closed
		return ["ring", 12, true]
	return def


## How much faster everything is in well `n` (1 = the first).
static func pace(n: int) -> float:
	return 1.0 + 0.045 * (n - 1)


func is_boss_well() -> bool:
	return well % BOSS_EVERY == 0


## The rim of a shape: `lanes` points if closed, `lanes` + 1 if open, about
## the origin, within a unit circle (y up). Lane i lies between point i and
## i + 1.
static func web_points(shape: String, n: int, is_closed: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count := n if is_closed else n + 1
	for i in count:
		var t := float(i) / float(n)
		var a := TAU * t - PI * 0.5   # closed shapes start at the bottom, going round
		var p := Vector2(cos(a), sin(a))
		match shape:
			"ring":
				pass
			"oval":
				p = Vector2(cos(a), sin(a) * 0.68)
			"square":
				p = _poly(t, 4, PI * 0.25) * 1.15
			"tri":
				p = _poly(t, 3, PI * 0.5) * 1.25 + Vector2(0, -0.12)
			"hex":
				p = _poly(t, 6, 0.0)
			"plus":
				p = _poly(t, 4, PI * 0.25) * (1.2 if i % 3 != 0 else 0.62)
			"star":
				p *= 1.0 if i % 2 == 0 else 0.5
			"gear":
				p *= 1.0 if (i / 2) % 2 == 0 else 0.74
			"clover":
				p *= 0.72 + 0.28 * cos(4.0 * a)
			"eye":
				p = Vector2(cos(a), sin(a) * (0.35 + 0.3 * absf(sin(a))))
			"vee":
				p = Vector2(lerpf(-1.0, 1.0, t), absf(t - 0.5) * 2.0 * 1.3 - 0.75)
			"wave":
				p = Vector2(lerpf(-1.0, 1.0, t), sin(t * TAU * 1.5) * 0.4)
			"stairs":
				p = Vector2(lerpf(-1.0, 1.0, float((i + 1) / 2) / float((n + 1) / 2)), lerpf(0.7, -0.7, float(i / 2) / float(n / 2)))
			"cup":
				var ca := lerpf(PI * 1.12, PI * 1.88, t)
				p = Vector2(cos(ca), sin(ca) * 1.25 + 0.75)
			"bolt":
				p = Vector2(lerpf(-1.0, 1.0, t), (0.45 if i % 2 == 0 else -0.45) * (1.0 - 0.3 * absf(t - 0.5)))
			"crown":
				p = Vector2(lerpf(-1.0, 1.0, t), (0.55 if i % 3 == 0 else -0.3) - 0.1)
		out.append(p)
	return out


## A point `t` (0..1) round a regular polygon of `sides`, its first corner at `turn`.
static func _poly(t: float, sides: int, turn: float) -> Vector2:
	var f := fposmod(t, 1.0) * sides
	var k := int(floorf(f))
	var a0 := TAU * k / sides + turn - PI * 0.5
	var a1 := TAU * (k + 1) / sides + turn - PI * 0.5
	return Vector2(cos(a0), sin(a0)).lerp(Vector2(cos(a1), sin(a1)), f - k)


func _enter_well() -> void:
	var def := well_def(well)
	lanes = int(def[1])
	closed = bool(def[2])
	shots.clear()
	enemies.clear()
	cores.clear()
	bolts.clear()
	boss = {}
	lane = 0 if closed else lanes / 2
	phase = "intro"
	phase_t = INTRO_TIME
	flawless = true
	dive_t = -1.0
	_wave_i = 0
	_wave_t = 0.0
	_wave = _make_wave()
	if is_boss_well():
		var n := well / BOSS_EVERY
		var plates: Array = []
		for i in lanes:
			plates.append(3)
		boss = {"z": 0.92, "hp": mini(3 + n, 7), "max_hp": mini(3 + n, 7), "plates": plates, "shift": 0.0,
			"dir": 1 if n % 2 == 1 else -1, "turn": 1.5, "spawn_t": 3.0, "n": n, "hurt_t": 0.0}
	events.append(["well_start", well, str(def[0])])


## The well's wave: what comes up, where and when.
func _make_wave() -> Array:
	var out: Array = []
	if is_boss_well():
		return out   # the boss sends its own
	var kinds: Array = []
	for k in FIRST_WELL:
		if well >= int(FIRST_WELL[k]):
			kinds.append(k)
			if k == "crawler" or int(FIRST_WELL[k]) == well:   # crawlers always, and the newcomer, twice as often
				kinds.append(k)
	var count := mini(8 + well * 2, 44)
	if mode == "rush":
		count = mini(10 + well, 30)
	var gap := maxf(0.42, 1.25 - 0.045 * well)
	var t := 0.6
	for i in count:
		var kind: String = kinds[_rng.randi() % kinds.size()]
		out.append([t, kind, _rng.randi() % lanes])
		# Now and then two or three come close together.
		t += gap * (0.3 if _rng.randf() < 0.25 else _rng.randf_range(0.8, 1.3))
	return out


# --- a step -------------------------------------------------------------------------
func step(dt: float, left: bool, right: bool, dive_btn: bool) -> void:
	events.clear()
	if phase == "over":
		return
	time += dt
	if phase == "intro" or phase == "warp":
		phase_t -= dt
		if phase_t <= 0.0:
			if phase == "warp":
				well += 1
				_enter_well()
			else:
				phase = "play"
	if mode == "rush" and phase == "play":
		time_left -= dt
		if time_left <= 0.0:
			time_left = 0.0
			events.append(["time_up"])
			_game_over()
			return
	safe_t = maxf(0.0, safe_t - dt)
	_flip_t = maxf(0.0, _flip_t - dt)
	if not alive:
		dead_t -= dt
		if dead_t <= 0.0:
			alive = true
			safe_t = SAFE_AFTER_RESPAWN
			dive = 1.0
			events.append(["respawn", lane])
	else:
		_input(dt, left, right, dive_btn)
	_prev_l = left
	_prev_r = right
	_prev_dive = dive_btn
	if phase == "warp":
		return
	_move_shots(dt)
	if phase == "play":
		_spawn(dt)
		_move_boss(dt)
	_move_enemies(dt)
	_move_bolts(dt)
	_move_cores(dt)
	_dive(dt)
	if mult > 1:
		mult_t -= dt
		if mult_t <= 0.0:
			mult -= 1
			mult_t = MULT_HOLD
			events.append(["mult", mult, false])
	_touch()
	if phase == "play" and alive and _wave_i >= _wave.size() and enemies.is_empty() and boss.is_empty():
		_clear_well()


func _input(dt: float, left: bool, right: bool, dive_btn: bool) -> void:
	if dive_t >= 0.0:
		return   # it is in the well: no steering, no firing
	var both := left and right
	if both and not (_prev_l and _prev_r):
		if _flip_t <= 0.0:
			if time - _last_step_t < CHORD_UNDO:   # the first of the two buttons stepped: back
				lane = _last_step_from
			var to := (lane + lanes / 2) % lanes if closed else lanes - 1 - lane
			events.append(["flip", lane, to])
			lane = to
			_flip_t = FLIP_COOLDOWN
	elif not both and (left or right):
		var dir := -1 if left else 1
		var pressed := (left and not _prev_l) or (right and not _prev_r)
		if pressed:
			_hold_t = 0.0
			_rep_t = REPEAT_DELAY
			_step_lane(dir)
		else:
			_hold_t += dt
			_rep_t -= dt
			if _rep_t <= 0.0:
				_rep_t += REPEAT_RATE
				_step_lane(dir)
	if dive_btn and not _prev_dive:
		if dive >= 1.0 and phase != "warp":
			dive = 0.0
			dive_t = 0.0
			dive_z = 0.0
			events.append(["dive", lane])
		else:
			events.append(["no_dive"])
	# The gun.
	_fire_t -= dt
	if _fire_t <= 0.0 and dive_t < 0.0 and shots.size() < MAX_SHOTS and phase != "warp":
		_fire_t = FIRE_RATE
		shots.append({"lane": lane, "z": 0.02})
		events.append(["shot", lane])


func _step_lane(dir: int) -> void:
	var to := lane + dir
	if closed:
		to = posmod(to, lanes)
	elif to < 0 or to >= lanes:
		return
	_last_step_t = time
	_last_step_from = lane
	lane = to
	events.append(["move", lane, dir])


## Lanes from `a` to `b` the short way round (signed).
func lane_delta(a: int, b: int) -> int:
	var d := b - a
	if closed:
		d = posmod(d + lanes / 2, lanes) - lanes / 2
	return d


func _move_shots(dt: float) -> void:
	var floor_z := float(boss.z) if not boss.is_empty() else 1.0
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		var z0: float = s.z
		s.z = z0 + SHOT_SPEED * dt
		var hit: Dictionary = {}
		for e in enemies:
			if int(e.lane) == int(s.lane) and str(e.state) != "tele" and str(e.state) != "rim" \
					and float(e.z) >= z0 - 0.03 and float(e.z) <= float(s.z) + 0.02:
				if hit.is_empty() or float(e.z) < float(hit.z):
					hit = e
		if not hit.is_empty():
			shots.remove_at(i)
			events.append(["shot_hit", int(s.lane), float(hit.z)])
			hit.hp = int(hit.hp) - 1
			if int(hit.hp) <= 0:
				_kill(hit, "shot")
			else:
				events.append(["enemy_hurt", int(hit.id)])
			continue
		if float(s.z) >= floor_z:
			shots.remove_at(i)
			if not boss.is_empty():
				var pi := _plate_at(int(s.lane))
				if int(boss.plates[pi]) > 0:
					boss.plates[pi] = int(boss.plates[pi]) - 1
					events.append(["boss_plate", int(s.lane), int(boss.plates[pi])])
					if int(boss.plates[pi]) == 0:
						_add_score(250)
						_drop_core(int(s.lane), float(boss.z) - 0.1)


func _spawn(dt: float) -> void:
	_wave_t += dt
	while _wave_i < _wave.size() and float(_wave[_wave_i][0]) <= _wave_t:
		var w: Array = _wave[_wave_i]
		_wave_i += 1
		_add_enemy(str(w[1]), int(w[2]), 1.0)


func _add_enemy(kind: String, at_lane: int, at_z: float) -> Dictionary:
	var k: Dictionary = KINDS[kind]
	var e := {"id": _next_id, "kind": kind, "lane": clampi(at_lane, 0, lanes - 1), "z": at_z, "hp": int(k.hp),
		"state": "climb", "t": 0.0, "speed": float(k.speed) * pace(well), "n": 0}
	_next_id += 1
	match kind:
		"dart":
			e.state = "tele"
			e.t = 0.85
			events.append(["telegraph", int(e.lane), 0.85])
		"weaver":
			e.t = _rng.randf_range(0.5, 1.0)
		"spitter":
			e["hold_z"] = _rng.randf_range(0.42, 0.62)
	enemies.append(e)
	events.append(["enemy_spawn", int(e.id), kind, int(e.lane)])
	return e


func _move_enemies(dt: float) -> void:
	for e in enemies.duplicate():
		if not enemies.has(e):
			continue   # something that died in this pass (a blast)
		match str(e.state):
			"tele":
				e.t = float(e.t) - dt
				if float(e.t) <= 0.0:
					e.state = "climb"
			"climb":
				e.z = float(e.z) - float(e.speed) * dt
				if str(e.kind) == "weaver":
					e.t = float(e.t) - dt
					if float(e.t) <= 0.0:
						e.t = _rng.randf_range(0.6, 1.1) / pace(well)
						var d := lane_delta(int(e.lane), lane)
						var side := (signi(d) if d != 0 and _rng.randf() < 0.7 else (1 if _rng.randf() < 0.5 else -1))
						_shift(e, side)
				elif str(e.kind) == "spitter" and float(e.z) <= float(e.hold_z) and int(e.n) < 4:
					e.state = "hold"
					e.t = 0.8
				if float(e.z) <= 0.0:
					e.z = 0.0
					if str(e.kind) == "mine":
						_mine_at_rim(e)
					else:
						e.state = "rim"
						e.t = WALK_HOP
						e["life"] = WALK_LIFE
						events.append(["enemy_rim", int(e.id), int(e.lane)])
			"hold":   # a spitter: it lines up on the rider, charges, spits
				e.t = float(e.t) - dt
				if float(e.t) <= 0.0:
					if e.get("charging", false):
						e["charging"] = false
						e.n = int(e.n) + 1
						e.t = 1.1 / pace(well)
						bolts.append({"id": _next_id, "lane": int(e.lane), "z": float(e.z)})
						events.append(["bolt", _next_id, int(e.lane), float(e.z)])
						_next_id += 1
						if int(e.n) >= 4:
							e.state = "climb"
					else:
						var d2 := lane_delta(int(e.lane), lane)
						if d2 != 0 and _rng.randf() < 0.75:
							_shift(e, signi(d2))
						e["charging"] = true
						e.t = 0.5
						events.append(["spit_charge", int(e.id), int(e.lane), 0.5])
			"rim":
				e.t = float(e.t) - dt
				e.life = float(e.life) - dt
				if float(e.life) <= 0.0:   # back in, to climb again
					e.state = "climb"
					e.z = 0.5
					e.speed = float(e.speed) * 1.15
					events.append(["enemy_drop", int(e.id), int(e.lane)])
				elif float(e.t) <= 0.0:
					e.t = WALK_HOP / minf(pace(well), 1.6)
					var d3 := lane_delta(int(e.lane), lane)
					if d3 != 0:
						_shift(e, signi(d3))
						events.append(["walker_move", int(e.id), int(e.lane)])


## Moves an enemy a lane to `side`, if there is one.
func _shift(e: Dictionary, side: int) -> void:
	var to := int(e.lane) + side
	if closed:
		to = posmod(to, lanes)
	elif to < 0 or to >= lanes:
		return
	e.lane = to


func _mine_at_rim(e: Dictionary) -> void:
	enemies.erase(e)
	events.append(["mine_blast", int(e.lane), 0.0, int(e.id)])
	if alive and absi(lane_delta(int(e.lane), lane)) <= 1:
		_die("mine")


func _move_bolts(dt: float) -> void:
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		b.z = float(b.z) - 1.15 * pace(well) * dt
		if float(b.z) <= 0.0:
			bolts.remove_at(i)
			events.append(["bolt_gone", int(b.id), int(b.lane)])
			if alive and int(b.lane) == lane and dive_t < 0.0:
				_die("bolt")


func _move_cores(dt: float) -> void:
	var floor_z := float(boss.z) if not boss.is_empty() else 1.0
	for i in range(cores.size() - 1, -1, -1):
		var c: Dictionary = cores[i]
		c.z = float(c.z) + CORE_FALL * dt
		if float(c.z) >= floor_z:
			cores.remove_at(i)
			events.append(["core_gone", int(c.id)])


func _dive(dt: float) -> void:
	if dive_t < 0.0:
		dive = minf(1.0, dive + dt / DIVE_RECHARGE)
		return
	dive_t += dt
	var floor_z := float(boss.z) - 0.04 if not boss.is_empty() else 1.0
	var z0 := dive_z
	dive_z = minf(sin(PI * clampf(dive_t / DIVE_TIME, 0.0, 1.0)), floor_z)
	var lo := minf(z0, dive_z) - DIVE_REACH
	var hi := maxf(z0, dive_z) + DIVE_REACH
	for e in enemies.duplicate():
		if int(e.lane) == lane and str(e.state) != "tele" and float(e.z) >= lo and float(e.z) <= hi and enemies.has(e):
			_kill(e, "dive")
	for i in range(cores.size() - 1, -1, -1):
		var c: Dictionary = cores[i]
		if int(c.lane) == lane and float(c.z) >= lo and float(c.z) <= hi:
			cores.remove_at(i)
			_take_core(c)
	for i in range(bolts.size() - 1, -1, -1):
		if int(bolts[i].lane) == lane and float(bolts[i].z) >= lo and float(bolts[i].z) <= hi:
			events.append(["bolt_gone", int(bolts[i].id), lane])
			bolts.remove_at(i)
	# The boss: at the turn of the dive, its plate or its heart.
	if not boss.is_empty() and not boss.get("struck", false) and dive_t >= DIVE_TIME * 0.5:
		boss["struck"] = true
		var pi := _plate_at(lane)
		if int(boss.plates[pi]) > 0:
			boss.plates[pi] = maxi(0, int(boss.plates[pi]) - 2)
			events.append(["boss_plate", lane, int(boss.plates[pi])])
			events.append(["dive_bounce", lane])
		else:
			boss.hp = int(boss.hp) - 1
			boss.hurt_t = 0.6
			_add_score(2000)
			events.append(["boss_hit", int(boss.hp), lane])
			if int(boss.hp) <= 0:
				_boss_dead()
			else:   # it shuts that gap half way, turns the other way, faster
				boss.plates[pi] = 2
				boss.dir = -int(boss.dir)
				boss.turn = maxf(0.55, float(boss.turn) * 0.82)
	if dive_t >= DIVE_TIME:
		dive_t = -1.0
		dive_z = 0.0
		if not boss.is_empty():
			boss["struck"] = false
		safe_t = maxf(safe_t, SAFE_AFTER_DIVE)
		events.append(["dive_end", lane])
		for e in enemies.duplicate():   # it comes up through the rim walkers beside it
			if str(e.state) == "rim" and absi(lane_delta(int(e.lane), lane)) <= BURST_REACH:
				_kill(e, "burst")


func _touch() -> void:
	if not alive or dive_t >= 0.0:
		return
	for e in enemies:
		if str(e.state) == "rim" and int(e.lane) == lane:
			_die("walker")
			return


# --- the boss -----------------------------------------------------------------------
## The plate (index) that is over `at_lane` now.
func _plate_at(at_lane: int) -> int:
	return posmod(at_lane - int(roundf(float(boss.shift))), lanes)


func _move_boss(dt: float) -> void:
	if boss.is_empty():
		return
	boss.hurt_t = maxf(0.0, float(boss.hurt_t) - dt)
	# It turns, a lane at a time (`shift` runs on smoothly for the view).
	boss.shift = float(boss.shift) + float(boss.dir) * dt / float(boss.turn)
	# It comes up, slowly; at the top it strikes, and falls back.
	boss.z = float(boss.z) - 0.0085 * dt * (1.0 + 0.1 * int(boss.n))
	if float(boss.z) <= 0.45:
		boss.z = 0.92
		events.append(["boss_pulse"])
		if alive and dive_t < 0.0:
			_die("pulse")
	boss.spawn_t = float(boss.spawn_t) - dt
	if float(boss.spawn_t) <= 0.0 and enemies.size() < 7:
		boss.spawn_t = maxf(1.1, 2.4 - 0.2 * int(boss.n))
		var pool := ["crawler", "crawler", "weaver"]
		if int(boss.n) >= 2:
			pool.append("dart")
		if int(boss.n) >= 3:
			pool.append("kid")
		_add_enemy(pool[_rng.randi() % pool.size()], _rng.randi() % lanes, float(boss.z) - 0.03)


func _boss_dead() -> void:
	var n := int(boss.n)
	events.append(["boss_dead", n])
	boss = {}
	_add_score(10000 * n)
	_chain = 0
	for e in enemies.duplicate():
		_kill(e, "blast")
	bolts.clear()
	events.append(["bolts_clear"])


# --- kills, cores, score ------------------------------------------------------------
func _kill(e: Dictionary, how: String) -> void:
	if not enemies.has(e):
		return
	enemies.erase(e)
	var kind := str(e.kind)
	var k: Dictionary = KINDS[kind]
	var pts := float(k.score)
	if how == "shot" and float(e.z) >= DEEP_Z:
		pts *= 1.5
	elif how == "dive":
		pts *= 2.0
	elif how == "burst":
		pts = 300.0
	elif how == "blast":
		_chain += 1
		pts *= float(mini(_chain + 1, 8))
	var gain := _add_score(int(pts))
	events.append(["enemy_dead", int(e.id), kind, int(e.lane), float(e.z), how, gain])
	if how == "dive":   # what it carried is taken on the way
		for i in int(k.cores):
			_take_core({"id": 0, "lane": int(e.lane), "z": float(e.z)})
	elif how != "burst":
		for i in int(k.cores):
			_drop_core(int(e.lane), clampf(float(e.z) + i * 0.035, 0.0, 0.98))
	match kind:
		"twin":
			for side in [-1, 1]:
				var kid := _add_enemy("kid", int(e.lane), float(e.z))
				_shift(kid, side)
		"mine":
			var first := how != "blast"   # the mine that starts a chain (the others are set off by it)
			if first:
				_chain = 0
			events.append(["mine_blast", int(e.lane), float(e.z), int(e.id)])
			for o in enemies.duplicate():
				if absi(lane_delta(int(o.lane), int(e.lane))) <= 1 and absf(float(o.z) - float(e.z)) <= MINE_REACH_Z \
						and str(o.state) != "tele":
					_kill(o, "blast")
			if first:
				if _chain >= 2:
					events.append(["chain", _chain])
				_chain = 0


func _drop_core(at_lane: int, at_z: float) -> void:
	cores.append({"id": _next_id, "lane": at_lane, "z": at_z})
	events.append(["core_spawn", _next_id, at_lane, at_z])
	_next_id += 1


func _take_core(c: Dictionary) -> void:
	var up := mult < MULT_MAX
	if up:
		mult += 1
		best_mult = maxi(best_mult, mult)
	mult_t = MULT_HOLD
	dive = minf(1.0, dive + CORE_CHARGE)
	var gain := _add_score(CORE_POINTS)
	events.append(["core_get", int(c.id), int(c.lane), float(c.z), gain])
	if up:
		events.append(["mult", mult, true])


## Adds `pts` times the multiplier; returns what was added.
func _add_score(pts: int) -> int:
	var gain := pts * mult
	score += gain
	if mode == "arcade":
		var at := int(EXTRA_LIFE_AT[_extra_i]) if _extra_i < EXTRA_LIFE_AT.size() \
			else int(EXTRA_LIFE_AT[-1]) + EXTRA_LIFE_EVERY * (_extra_i - EXTRA_LIFE_AT.size() + 1)
		if score >= at:
			_extra_i += 1
			lives += 1
			events.append(["extra_life", lives])
	return gain


func _die(cause: String) -> void:
	if god or safe_t > 0.0 or not alive:
		return
	alive = false
	dead_t = DEAD_TIME
	flawless = false
	dive_t = -1.0
	dive_z = 0.0
	shots.clear()
	events.append(["player_dead", lane, cause])
	if mult > 1:
		mult = 1
		events.append(["mult", 1, false])
	for i in range(bolts.size() - 1, -1, -1):
		events.append(["bolt_gone", int(bolts[i].id), int(bolts[i].lane)])
	bolts.clear()
	for e in enemies:   # the rim is cleared: they fall back in
		if str(e.state) == "rim":
			e.state = "climb"
			e.z = 0.45
			events.append(["enemy_drop", int(e.id), int(e.lane)])
		elif float(e.z) < 0.3:
			e.z = 0.3
	if mode == "rush":
		time_left = maxf(0.0, time_left - RUSH_DEATH_COST)
	else:
		lives -= 1
		if lives <= 0:
			_game_over()


func _game_over() -> void:
	phase = "over"
	alive = false
	events.append(["game_over", score])


func _clear_well() -> void:
	var bonus := 1000 * well * (2 if flawless else 1)
	score += bonus
	events.append(["well_clear", well, bonus, flawless])
	phase = "warp"
	phase_t = WARP_TIME
	shots.clear()
	cores.clear()


# --- the autopilot (the attract demo, tests) ------------------------------------------
## What a fair player would press now: {left, right, dive}.
func auto_input() -> Dictionary:
	var out := {"left": false, "right": false, "dive": false}
	if not alive or dive_t >= 0.0:
		return out
	# A rim walker next door, or a bolt coming up this lane: dive if it can, else get away.
	var threat := 0
	for e in enemies:
		if str(e.state) == "rim":
			var d := lane_delta(lane, int(e.lane))
			if absi(d) <= 1:
				if dive >= 1.0:
					out.dive = true
					return out
				threat = -signi(d) if d != 0 else 1
	for b in bolts:
		if int(b.lane) == lane and float(b.z) < 0.4:
			threat = 1 if threat == 0 else threat
	if threat != 0:
		out.left = threat < 0
		out.right = threat > 0
		return out
	# Cores here and a full charge: take them.
	var here := 0
	for c in cores:
		if int(c.lane) == lane:
			here += 1
	if dive >= 1.0 and here >= 1:
		out.dive = true
		return out
	# The boss: a gap overhead and a charge: in.
	if not boss.is_empty() and dive >= 1.0 and int(boss.plates[_plate_at(lane)]) == 0:
		out.dive = true
		return out
	# Otherwise: to the lane of whatever is nearest the rim.
	var best: Dictionary = {}
	for e in enemies:
		if str(e.state) == "rim" or str(e.state) == "tele":
			continue
		if best.is_empty() or float(e.z) < float(best.z):
			best = e
	var want := lane
	if not best.is_empty():
		want = int(best.lane)
	elif not cores.is_empty() and dive >= 0.7:
		want = int(cores[0].lane)
	var d2 := lane_delta(lane, want)
	# Tapped, not held: one step every other call keeps it from overshooting.
	if d2 != 0 and not (_prev_l or _prev_r):
		out.left = d2 < 0
		out.right = d2 > 0
	return out
