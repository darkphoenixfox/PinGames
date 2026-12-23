## Turbo Run: the rivals (D-921). Five drivers ahead of the player in a solo
## race, each with a car, a pace and a manner of their own. Pure logic, part of
## the sim (sim.rivals): the player starts sixth and works up the order while
## the clock still runs.
##
## Pace: each rival drives to a plan: `gap` m up the road at the start, across
## the finish line at `ends` x the time the clock gives a race. What the player
## does never makes one faster; it only costs them time (blocked, rammed), and
## they ease off a little while the player is crashed. Held up, they win back a
## little at a time what their car can.
## Far from the player there is no traffic to simulate, so they only keep pace.
extends RefCounted

const Track = preload("res://games/racer/track.gd")

## top, grip: x the race car's top speed and as the cars' grip. bend, line: x
## the pace in bends and on straights. slip: how often a mistake comes (per s,
## on screen). mass: how hard it shoves, and how little it is shoved.
const DRIVERS := [
	{"name": "RC_RIVAL_DOLLY", "gap": 300.0, "ends": 1.4, "bend": 0.9, "line": 1.02, "grip": 1.1, "lat": 3.0, "slip": 0.03, "mass": 0.8,
		"color": Color("ff8f93")},
	{"name": "RC_RIVAL_MOOSE", "gap": 800.0, "ends": 1.28, "bend": 0.96, "line": 1.01, "grip": 1.0, "lat": 4.0, "slip": 0.012, "mass": 1.7, "block": true,
		"color": Color("ff9a2e")},
	{"name": "RC_RIVAL_KIT", "gap": 1400.0, "ends": 1.16, "bend": 1.08, "line": 0.98, "grip": 1.35, "lat": 6.5, "slip": 0.02, "mass": 0.8,
		"color": Color("6fb6ff")},
	{"name": "RC_RIVAL_NINA", "gap": 1700.0, "ends": 1.0, "bend": 1.0, "line": 1.0, "grip": 1.2, "lat": 6.0, "slip": 0.015, "mass": 1.0, "drift": true, "nitro": true,
		"color": Color("4fe9ff")},
	{"name": "RC_RIVAL_DUKE", "gap": 2100.0, "ends": 0.97, "bend": 0.97, "line": 1.03, "grip": 1.15, "lat": 5.5, "slip": 0.004, "mass": 1.1,
		"color": Color("ffcf4a")},
]
const PASS_POINTS := 10000.0            # overtaking one for the first time: a link of the chain
const PLACE_BONUS := [100000, 60000, 40000, 20000, 10000, 0]   # at the finish line, 1st to 6th
const CLEAR := 2.0                      # m past before the place changes hands
const TOP_SHARE := 0.93                 # the clock's pace is never taken as more than this share of the car's top speed
const ACCEL := 14.0
const BRAKE := 24.0
const CATCH_UP := 0.12                  # m/s faster per m behind the plan ...
const CATCH_MAX := 1.12                 # ... up to this x the pace
const LATE_MAX := 150.0                 # m: time lost beyond this is lost for good
const EASE := 0.8                       # x the plan's pace while the player is crashed
const NEAR := 700.0                     # m from the player: drives round traffic
const SIGHT := 260.0                    # m: mistakes happen where they are seen
const BLOCK_FROM := 32.0                # m behind it at which the player is blocked
const NITRO_FROM := 38.0
const NITRO_KICK := 11.0                # m/s
const NITRO_TIME := 2.4
const NITRO_WAIT := 22.0
const SPIN_TIME := 1.7
const HIT_CD := 0.6
const SIDE := 7.0                       # m/s sideways for the player in a side bump (x mass)
const GONE := 500.0                     # m past the finish line it drives out of the race

var _race: WeakRef                      # the race (sim.gd), which holds this one
var sim:
	get:
		return _race.get_ref()
var cars: Array = []                    # one Dictionary each, in DRIVERS' order (see setup)
var place := 0                          # the player's place at the finish line (0: not there)
var place_bonus := 0
var hit := Vector2.ZERO                 # (s, x) of the last one touched (view)
var _rng := RandomNumberGenerator.new()


## Lines them up ahead (call once the player's car is set, before start_at_stage).
func setup(race, seed_in: int) -> void:
	_race = weakref(race)
	_rng.seed = seed_in * 97 + 11
	cars.clear()
	var length: float = sim.FINISH_STAGE * sim.CHECKPOINT_EVERY
	var ref := race_time()
	for i in DRIVERS.size():
		var d: Dictionary = DRIVERS[i]
		var lane := 2 + i % 2
		cars.append({"i": i, "s": sim.START_S + float(d.gap), "x": Track.LANES[lane], "lane": lane, "v": 0.0,
			"plan": sim.START_S + float(d.gap), "pace": (length - float(d.gap)) / (ref * float(d.ends)),
			"ahead": true, "beaten": false, "gone": false, "think": 0.0, "sway": 0.0, "drift": 0.0,
			"spin": 0.0, "nitro": 0.0, "nitro_cd": 0.0, "hit_cd": 0.0, "sp_cd": 0.0})


## The time the clock gives this car for the whole race (all the checkpoints'
## time and no more), or what the car needs if that is less.
func race_time() -> float:
	var spec: Dictionary = sim.CARS[sim.car]
	var t := float(spec.time)
	for n in range(1, sim.FINISH_STAGE):
		var extra := float(spec.bonus)
		t += maxf(sim.BONUS_FLOOR + extra, sim.CHECKPOINT_BONUS + extra - sim.BONUS_DECAY * n)
	t *= sim.time_scale()   # D-936
	return maxf(t, sim.FINISH_STAGE * sim.CHECKPOINT_EVERY / (float(spec.top) * TOP_SHARE))


## A race begun at a later stage: each is where a good run would find it.
func skip_to(at: float) -> void:
	var good: float = sim.FINISH_STAGE * sim.CHECKPOINT_EVERY / (race_time() * 0.95)
	var t: float = (at - sim.START_S) / good
	for r in cars:
		r.s = float(r.s) + float(r.pace) * t
		if absf(float(r.s) - at) < 30.0:   # not on top of the player
			r.s = at + 60.0
		r.plan = r.s
		r.ahead = float(r.s) > at
		r.beaten = not r.ahead


## The player's place, 1 to 6.
func position() -> int:
	var n := 1
	for r in cars:
		if r.ahead:
			n += 1
	return n


## The next one up the road, or {}.
func next_up() -> Dictionary:
	var best: Dictionary = {}
	for r in cars:
		if r.ahead and not r.gone and float(r.s) > sim.s and (best.is_empty() or float(r.s) < float(best.s)):
			best = r
	return best


## Everybody in order: DRIVERS' indices, -1 for the player.
func order() -> Array:
	var ahead := cars.filter(func(r): return r.ahead)
	var behind := cars.filter(func(r): return not r.ahead)
	var by_s := func(a, b): return float(a.s) > float(b.s)
	ahead.sort_custom(by_s)
	behind.sort_custom(by_s)
	return ahead.map(func(r): return int(r.i)) + [-1] + behind.map(func(r): return int(r.i))


## The player crosses the finish line. Returns the place's bonus.
func finish() -> int:
	if cars.is_empty():
		return 0
	place = position()
	place_bonus = PLACE_BONUS[place - 1]
	return place_bonus


func update(dt: float) -> void:
	if cars.is_empty():
		return
	for r in cars:
		if not r.gone:
			_drive(r, dt)
			_contact(r)
	if sim.state == sim.State.RACE:
		_places()


## Who is in front of whom, with a little room so that it doesn't flicker.
func _places() -> void:
	for r in cars:
		if r.ahead and sim.s > float(r.s) + CLEAR:
			r.ahead = false
			var paid := 0
			if not r.beaten:
				r.beaten = true
				paid = sim._link(PASS_POINTS)
			sim.events.append(["rival_pass", r.i, paid, position()])
		elif not r.ahead and float(r.s) > sim.s + CLEAR:
			r.ahead = true
			sim.events.append(["rival_lost", r.i, position()])


func _drive(r: Dictionary, dt: float) -> void:
	var d: Dictionary = DRIVERS[r.i]
	var ds: float = float(r.s) - sim.s   # > 0: ahead of the player
	var near := absf(ds) < NEAR
	for k in ["spin", "nitro", "nitro_cd", "hit_cd"]:
		r[k] = maxf(0.0, float(r[k]) - dt)
	r.sway = move_toward(float(r.sway), 0.0, sim.SWAY_BACK * dt)
	# The plan, and how far behind it it may be.
	r.plan = float(r.plan) + float(r.pace) * (EASE if sim.spin_t > 0.0 else 1.0) * dt
	r.plan = clampf(float(r.plan), float(r.s) - LATE_MAX, float(r.s) + LATE_MAX)
	var c: float = sim.track.curvature(float(r.s)) if near else 0.0
	var bend := clampf(absf(c) * 250.0, 0.0, 1.0)
	var want: float = float(r.pace) * (lerpf(float(d.line), float(d.bend), bend) if near else 1.0)
	want = clampf(want + (float(r.plan) - float(r.s)) * CATCH_UP, float(r.pace) * 0.7, float(r.pace) * CATCH_MAX)
	if near and absf(c) > 0.0001:   # what its tyres can take
		var g := float(d.grip)
		want = minf(want, sqrt(0.95 * sim.STEER * g * g / (absf(c) * sim.CENTRIFUGAL * sim.H_SLIDE)))
	var racing: bool = sim.state == sim.State.RACE and sim.spin_t <= 0.0
	if d.get("nitro", false) and racing and float(r.nitro_cd) <= 0.0 and ds > 6.0 and ds < NITRO_FROM and bend < 0.6 and sim.v > float(r.v):
		r.nitro = NITRO_TIME
		r.nitro_cd = NITRO_WAIT
		sim.events.append(["rival_nitro", r.i])
	if float(r.nitro) > 0.0:
		want += NITRO_KICK
	if near:
		r.think = float(r.think) - dt
		if r.think <= 0.0:
			r.think = 0.25
			_choose_lane(r, d, ds, racing)
			if racing and ds > 15.0 and ds < SIGHT and float(r.v) > 35.0 and _rng.randf() < float(d.slip) * 0.25:
				r.spin = SPIN_TIME
				sim.events.append(["rival_spin", r.i])
		var room := _block(r)
		if room < 45.0:
			want = minf(want, maxf(0.0, (room - 4.0) * 1.2))
	if float(r.spin) > 0.0:
		want = float(r.pace) * 0.35
	var end: float = sim.FINISH_STAGE * sim.CHECKPOINT_EVERY
	if float(r.s) > end:   # over the line: rolls on through the town and away
		want = minf(want, 38.0)
		if float(r.s) > end + GONE:
			r.gone = true
	r.v = move_toward(float(r.v), want, (ACCEL if want > float(r.v) else BRAKE) * dt)
	r.s = float(r.s) + float(r.v) * dt
	var slide := 0.0
	if d.get("drift", false) and bend > 0.45 and float(r.v) > 35.0 and float(r.spin) <= 0.0:
		slide = signf(c) * 0.42
	r.drift = move_toward(float(r.drift), slide, 1.4 * dt)
	r.x = move_toward(float(r.x), Track.LANES[int(r.lane)], float(d.lat) * clampf(float(r.v) / 20.0, 0.0, 1.0) * dt)
	if near:
		var wall: float = Track.TUNNEL_HALF if sim.track.in_tunnel(float(r.s)) else sim.track.side_wall(float(r.s))
		var lim: float = (wall if wall > 0.0 else Track.ROAD_HALF + 0.5) - sim.CAR_W * 0.5 - 0.1
		r.x = clampf(float(r.x), -lim, lim)
		_hit_traffic(r, dt)


## The clearest lane next to its own, rather on its own side of the road.
func _choose_lane(r: Dictionary, d: Dictionary, ds: float, racing: bool) -> void:
	var room := []
	for ln in Track.LANES.size():
		room.append(_room(r, ln))
	var own := int(r.lane)
	var best := own
	var best_room: float = float(room[own]) + 25.0
	for ln in [own - 1, own + 1]:
		if ln < 0 or ln >= Track.LANES.size():
			continue
		var k: float = float(room[ln]) + (40.0 if ln >= 2 and own < 2 else (0.0 if ln >= 2 else -40.0))
		if k > best_room:
			best = ln
			best_room = k
	# Moose: into the player's way, on its own side of the road.
	if d.get("block", false) and racing and ds > sim.CAR_LEN + 1.0 and ds < BLOCK_FROM and best == own and own >= 2:
		var other := 5 - own   # lane 2 <-> 3
		if absf(sim.x - Track.LANES[other]) < absf(sim.x - Track.LANES[own]) and float(room[other]) > 60.0 and _rng.randf() < 0.35:
			best = other
	r.lane = best


## Everything on the road it has to mind: [s, x, v, length, width].
func _others(r: Dictionary) -> Array:
	var out := []
	if sim.grace_t <= 0.0 or sim.spin_t > 0.0:
		out.append([sim.s, sim.x, sim.v if sim.spin_t <= 0.0 else 0.0, sim.CAR_LEN, sim.CAR_W])
	for o in cars:
		if o.i != r.i and not o.gone:
			out.append([float(o.s), float(o.x), float(o.v), sim.CAR_LEN, sim.CAR_W])
	for p in sim.police_cars():
		out.append([float(p.s), float(p.x), float(p.v), sim.CAR_LEN, sim.CAR_W])
	if not sim.roadblock.is_empty():   # the police cars across it; it drives through a barrier's lane
		for ln in sim.roadblock.cops:
			out.append([float(sim.roadblock.s), Track.LANES[ln], 0.0, sim.CAR_W, sim.CAR_LEN])
	for t in sim.traffic:
		out.append([float(t.s), float(t.x), float(t.v), float(t.get("len", sim.CAR_LEN)), float(t.get("w", sim.CAR_W))])
	return out


## Metres free ahead in a lane; one coming at it counts for how soon they meet.
func _room(r: Dictionary, ln: int) -> float:
	var lx: float = Track.LANES[ln]
	var v := maxf(float(r.v), 5.0)
	var room := 200.0
	for o in _others(r):
		if absf(float(o[1]) - lx) > (sim.CAR_W + float(o[4])) * 0.5 + 0.3:
			continue
		var d: float = float(o[0]) - float(r.s)
		if d < -(sim.CAR_LEN + float(o[3])) * 0.5 - 1.0 or d > 220.0:
			continue
		var ov: float = o[2]
		if ov >= v and d > 8.0:
			continue
		room = minf(room, maxf(0.0, d if ov >= 0.0 else d * v / (v - ov)))
	return room


## Metres to the nearest slower car in its path.
func _block(r: Dictionary) -> float:
	var near := INF
	for o in _others(r):
		if absf(float(o[1]) - float(r.x)) > (sim.CAR_W + float(o[4])) * 0.5 + 0.2:
			continue
		var d: float = float(o[0]) - float(r.s) - (sim.CAR_LEN + float(o[3])) * 0.5
		if d > -1.0 and float(o[2]) < float(r.v):
			near = minf(near, d)
	return near


## Into a traffic car: it is knocked aside (D-455), the rival loses speed.
func _hit_traffic(r: Dictionary, dt: float) -> void:
	r.sp_cd = maxf(0.0, float(r.sp_cd) - dt)
	if float(r.sp_cd) > 0.0:
		return
	for t in sim.traffic:
		var dx: float = float(r.x) - float(t.x)
		if absf(float(t.s) - float(r.s)) < (sim.CAR_LEN + float(t.get("len", sim.CAR_LEN))) * 0.5 \
				and absf(dx) < (sim.CAR_W + float(t.get("w", sim.CAR_W))) * 0.5:
			var away := signf(dx + 0.01)
			sim._knock_traffic(t, 0.6, float(r.v) - float(t.v), t.get("kind", "car") == "truck", float(r.x))
			r.sp_cd = 1.0
			r.v = float(r.v) * 0.65
			r.sway = away * sim.SWAY
			r.x = float(r.x) + away * 0.8
			if absf(float(r.s) - sim.s) < 120.0:
				sim.events.append(["speeder_bump", t.id])
			return


## Against the player: never through each other. Side by side both bounce apart,
## by weight; into the back of one, the car behind drops to the other's speed.
func _contact(r: Dictionary) -> void:
	var ds: float = float(r.s) - sim.s
	var dx: float = float(r.x) - sim.x
	if absf(ds) >= sim.CAR_LEN * 0.95 or absf(dx) >= sim.CAR_W * 0.95 or sim.spin_t > 0.0 or sim.grace_t > 0.0 or sim.busted_t > 0.0:
		return
	var mass := float(DRIVERS[r.i].mass)
	var along: float = (sim.CAR_LEN - absf(ds)) / sim.CAR_LEN
	var across: float = (sim.CAR_W - absf(dx)) / sim.CAR_W
	var away := signf(dx) if absf(dx) > 0.05 else 1.0   # the rival is shoved this way
	if across < along:
		r.x = float(r.x) + away * across * sim.CAR_W * 0.7 / mass
		sim.x -= away * across * sim.CAR_W * 0.3 * mass
		sim.lat_v = -away * SIDE * mass
		r.sway = -away * sim.SWAY / mass
		sim.sway = away * sim.SWAY * minf(0.7 * mass, 1.0)
		sim.v *= sim.SIDE_SLOW
		r.v = float(r.v) * (1.0 - 0.07 / mass)
	elif ds > 0.0:
		sim.s = float(r.s) - sim.CAR_LEN * 0.95
		r.v = maxf(float(r.v), sim.v) + 1.5
		sim.v = float(r.v) * 0.92
		r.sway = (1.0 if _rng.randf() < 0.5 else -1.0) * sim.SWAY * 0.5
	else:
		r.s = sim.s - sim.CAR_LEN * 0.95
		r.v = minf(float(r.v), sim.v * 0.95)
	sim._end_drift()
	hit = Vector2(float(r.s), float(r.x))
	if float(r.hit_cd) <= 0.0:
		r.hit_cd = HIT_CD
		sim.events.append(["rival_bump", r.i])
