## Redline Zero's simulation (D-545): pure rules, no nodes, like Tilt Breaker's
## (D-040). game.gd draws it and turns cabinet actions into its inputs.
##
## Field: 13.5 units wide, 16 tall; x right, y down the screen (the top is -8).
## The screen shows a 9-wide slice of it (`view_x` is its middle), which
## follows the jet when it nears an edge (D-551).
## The player's jet sits on one line near the bottom and only moves sideways
## (D-022). Everything is in "screen" units: ground units scroll down with the
## scenery and the view draws them at ground depth.
##
## One run of step(): move the player, fire, move enemies / bullets / pick-ups,
## resolve hits, advance the stage script. What happened is listed in `events`
## (cleared at the start of each step) for the view and the sounds.
extends RefCounted

enum State { TAKEOFF, PLAY, CLEAR, LANDING, LANDED, OVER }

const VIEW_HALF := 4.5             # the screen shows 9 x 16
const HALF_W := 6.75               # the field: a quarter of the view wider on each side (D-551)
const VIEW_LEAD := 2.0             # the jet may be this far from the view's middle before the view follows
const VIEW_RATE := 7.0             # 1/s: how fast the view catches up
const XS := HALF_W / 4.5           # the wave scripts are written for a 9-wide field
const HALF_H := 8.0
const PLAYER_Y := 4.8              # D-557: 80 % of the way down the screen (5.6 at first, then 4.0 in D-551)
const PLAYER_REACH := 6.25         # how far from the centre the jet flies
const FIRE_LOW := PLAYER_Y - 3.4   # nothing fires from below this line
const PLAYER_MAX_SPEED := 9.5      # u/s: crosses its reach in under a second
const PLAYER_ACCEL := 70.0
const PLAYER_STOP := 90.0
const PLAYER_HIT := Vector2(0.17, 0.22)    # the hit box: far smaller than the jet (half sizes)
const PLAYER_BODY := Vector2(0.3, 0.45)    # against planes, a little bigger
const CATCH := Vector2(0.75, 0.7)          # pick-ups are caught generously (half sizes)

const SCROLL_SPEED := 2.0          # u/s the ground slides down the screen (a stage's "speed" says its own, D-553)
const SPEED_ACCEL := 2.2           # u/s2: how fast the jet changes speed
const TAKEOFF_SPEED := 7.0         # the take-off run's top speed
const BULLET_BOOST := 1.28         # D-590: a bit faster again (was 1.15)
const FIRE_BOOST := 1.4            # D-590: every enemy fires this much more often
const LIVES := 3                   # D-590: jets per game
# (D-554: enemy bullets, all of them: 1.15)         # D-554: enemy bullets, all of them
const MISSILE_INTERVAL := 2.55     # s between pairs of homing missiles (D-554; D-557: a third as often)
const MISSILE_SPEED := 11.0
const MISSILE_TURN := 7.0          # rad/s
const MISSILE_DAMAGE := 4
const MISSILE_LIFE := 2.6
const FIRE_INTERVAL := 0.122   # D-590: 10 % slower than 0.11
const SHOT_SPEED := 24.0
const MAX_WEAPON := 5
const TOP_WEAPON_TIME := 10.0     # D-594: s the top level lasts
const SIDEKICK_X := 0.95
const SIDEKICK_INTERVAL := 0.22

const START_BOMBS := 2
const MAX_BOMBS := 5
const BOMB_HOLD := 1.0             # s both flippers are held to drop one (D-546; D-022 said 3)
const BOMB_DAMAGE := 12
const BOMB_BOSS_DAMAGE := 45
const BOMB_SAFE := 2.2             # s of invulnerability after a bomb

const ROLL_TIME := 0.9             # s a barrel roll lasts: nothing can hurt the jet in it (D-558; D-562: was 0.6)
const ROLL_COOLDOWN := 5.0         # s from the start of one roll to the next
## The jet's shield (D-563), in place of spare jets: 3 levels. A hit takes
## some of it; it then slowly comes back, but only up to the top of the
## levels that still hold something: a level emptied is lost until a pick-up
## gives one back. With nothing left the jet is lost, and that is the game.
const SHIELD_LEVELS := 3
const DMG_BULLET := 0.5            # of a level: a ball
const DMG_SHELL := 0.8             # an artillery or boss shell
const DMG_CRASH := 1.2             # flying into an aircraft
const SHIELD_REGEN := 0.1          # levels a second
const SHIELD_REGEN_DELAY := 2.5    # s after a hit before it starts to come back
const HIT_SAFE := 0.5              # s safe after a hit (it blinks)
const SHIELD_LOW := 0.25 * SHIELD_LEVELS   # under this the jet smokes and burns
const CRASH_TIME := 3.0            # D-599: s a shot-down aircraft takes to reach the ground (the view's fall)
const RESPAWN_DELAY := CRASH_TIME + 0.6   # D-599: the next jet comes when the last has crashed (was 1.3)
const RESPAWN_SAFE := 2.6
const SHIELD_SAFE := 1.0

const TAKEOFF_TIME := 5.6            # D-574: the run, then a loop up to the camera and back down
const TAKEOFF_RUN := 0.32            # the part of it spent on the deck
const CLEAR_TIME := 3.5
const LANDING_TIME := 6.0
const LANDED_TIME := 5.0
const ZONE_AHEAD := 21.0           # how far ahead the landing zone is when the approach starts
const CARRIER_FROM_Y := PLAYER_Y - ZONE_AHEAD   # where on screen its landing spot is then
const LAND_SPEED := 2.0 * ZONE_AHEAD / LANDING_TIME   # the approach starts at this speed and brakes to a stop
const DECK_HALF := 1.5             # the deck's half width: outside it is a wave-off
const LAND_PERFECT := 0.22
const LAND_GOOD := 0.6
const LAND_BONUS := {"perfect": 10000, "good": 5000, "rough": 1000, "miss": 0}
const BOMB_BONUS := 1000

const MEDAL_VALUES := [100, 200, 300, 500, 1000, 2000, 3000, 5000, 10000]
const EXTRA_LIFE_AT := [50000, 150000, 400000]
const DROP_CYCLE := ["P", "P", "S", "P", "H", "K", "B", "P", "S"]

const DIFFICULTIES := {
	"easy": {"damage": 0.7, "bullet": 0.8, "rate": 0.7},
	"normal": {"damage": 1.0, "bullet": 1.0, "rate": 1.0},
	"hard": {"damage": 1.3, "bullet": 1.2, "rate": 1.35},
}
const DIFFICULTY_ORDER := ["easy", "normal", "hard"]

## hp, half size (x, y), score, ground (scrolls with the scenery, can't be
## flown into), medals dropped.
const KINDS := {
	"fighter": {"hp": 1, "half": Vector2(0.36, 0.36), "score": 100, "ground": false, "medals": 0},
	"heli": {"hp": 5, "half": Vector2(0.4, 0.42), "score": 300, "ground": false, "medals": 0},
	"bomber": {"hp": 30, "half": Vector2(1.15, 0.8), "score": 2000, "ground": false, "medals": 0},
	"tank": {"hp": 5, "half": Vector2(0.42, 0.5), "score": 400, "ground": true, "medals": 1},
	"artillery": {"hp": 9, "half": Vector2(0.5, 0.5), "score": 600, "ground": true, "medals": 1},
	"gunboat": {"hp": 18, "half": Vector2(0.42, 1.25), "score": 1500, "ground": true, "medals": 3},
}
## Stage bosses: kind, hp, half size, ground, the y it holds at, how far it
## sways, and its arena (D-552): "sea" bosses are fought over open water,
## "land" and "air" ones over the stage's own scenery.
const BOSSES := [
	{"kind": "battleship", "hp": 450, "half": Vector2(1.1, 3.9), "ground": true, "hold_y": -3.6, "sway": 1.6, "arena": "sea"},
	{"kind": "fortress", "hp": 600, "half": Vector2(1.9, 2.0), "ground": true, "hold_y": -4.6, "sway": 2.0, "arena": "land"},
	{"kind": "flying_wing", "hp": 750, "half": Vector2(3.0, 0.9), "ground": false, "hold_y": -5.2, "sway": 1.2, "arena": "air"},
]
const BOSS_SCORE := 10000

## Stage scripts: [seconds into the stage, wave, x, options]. Scenery: the
## view's business; the name is a translation-key suffix. A wave with
## "drop" leaves a power-up when its whole group is shot down. "speed": the
## u/s the stage flies at (D-553); a "speed" wave changes it on the way.
const STAGES := [
	{"scenery": "ocean", "speed": 2.0, "waves": [
		[1.5, "v", 0.0, {}], [5.0, "line", -1.0, {}], [8.5, "line", 1.0, {"drop": true}],
		[12.0, "gunboat", -2.0, {}], [14.0, "v", 2.0, {}], [17.5, "helis", 0.0, {}],
		[21.0, "swoop", -1.0, {}], [23.0, "swoop", 1.0, {}], [26.0, "gunboat", 2.2, {}],
		[28.0, "bomber", 0.0, {}], [31.0, "speed", 2.7, {}], [33.0, "line", -1.0, {}], [35.0, "line", 1.0, {}],
		[38.0, "gunboat", -1.0, {}], [39.5, "gunboat", 2.4, {}], [42.0, "v", -2.0, {"drop": true}],
		[45.0, "helis", 1.5, {}], [48.5, "swoop", 1.0, {}], [50.0, "v", 0.0, {}],
		[53.0, "bomber", -1.8, {}], [55.0, "line", 1.0, {}], [58.0, "boss", 0.0, {}]]},
	{"scenery": "desert", "speed": 2.6, "waves": [
		[1.5, "line", -1.0, {}], [4.0, "v", 1.5, {"drop": true}], [9.0, "tanks", -2.0, {}],
		[11.0, "tanks", 2.0, {}], [13.0, "swoop", -1.0, {}], [15.5, "artillery", 0.0, {}],
		[18.0, "helis", -1.0, {}], [21.5, "tanks", 0.0, {}], [23.0, "v", -2.0, {}],
		[26.0, "bomber", 1.5, {}], [28.0, "speed", 3.3, {}], [29.0, "artillery", -2.8, {}], [29.5, "artillery", 2.8, {}],
		[32.5, "line", 1.0, {"drop": true}], [35.0, "tanks", 2.5, {}], [36.5, "tanks", -2.5, {}],
		[39.0, "helis", 0.0, {}], [42.0, "swoop", 1.0, {}], [43.5, "swoop", -1.0, {}],
		[46.0, "artillery", 0.0, {}], [47.5, "tanks", -1.5, {}], [50.0, "bomber", -1.5, {}],
		[53.0, "v", 0.0, {}], [55.0, "line", -1.0, {}], [57.0, "speed", 2.4, {}], [59.0, "boss", 0.0, {}]]},
	{"scenery": "jungle", "speed": 2.2, "waves": [
		[1.5, "swoop", 1.0, {}], [3.0, "swoop", -1.0, {"drop": true}], [8.5, "artillery", -2.5, {}],
		[10.0, "tanks", 1.5, {}], [12.0, "helis", 0.0, {}], [15.0, "v", -1.5, {}], [16.5, "v", 1.5, {}],
		[19.0, "tanks", -2.5, {}], [20.5, "artillery", 2.5, {}], [22.0, "speed", 3.0, {}], [23.0, "bomber", 0.0, {}],
		[26.0, "line", -1.0, {}], [27.5, "line", 1.0, {}], [30.0, "helis", -2.0, {}],
		[31.5, "helis", 2.0, {}], [35.0, "tanks", 0.0, {}], [36.5, "artillery", -1.5, {}],
		[37.0, "artillery", 1.5, {}], [40.0, "swoop", -1.0, {"drop": true}], [42.0, "v", 0.0, {}],
		[44.5, "bomber", 2.0, {}], [46.0, "bomber", -2.0, {}], [48.0, "speed", 2.2, {}], [50.0, "tanks", 2.0, {}],
		[52.0, "line", -1.0, {}], [54.0, "swoop", 1.0, {}], [56.0, "v", 0.0, {}], [60.0, "boss", 0.0, {}]]},
]

var state := State.TAKEOFF
var state_t := 0.0
var events: Array = []
var score := 0
var lives := 1                 # one jet (D-563): its shield is what there is to lose
var lives_total := 1
var stage := 1                 # counts up for ever; the scripts loop
var difficulty := "normal"
var scroll := 0.0              # total distance the ground has slid, in screen units
var speed := 0.0               # u/s it slides at now: the jet's speed over the ground
var view_x := 0.0              # the middle of the slice of the field on screen
var _speed_target := SCROLL_SPEED
var time := 0.0

var player_x := 0.0
var player_vx := 0.0
var axis := 0.0                # analog steer (-1..1), added to the buttons
var alive := true
var respawn_t := 0.0
var safe_t := 0.0              # invulnerable while > 0
var weapon := 1
var weapon_t := 0.0            # D-594: s of the top level left
var shield := float(SHIELD_LEVELS)   # 0..3: what is left, in levels
var shield_cap := SHIELD_LEVELS      # the levels not lost: it recovers up to here
var _regen_wait := 0.0
## The wingmen, left and right (D-573): each can be shot down by itself.
var kicks := [false, false]
var sidekicks: bool:
	get:
		return kicks[0] or kicks[1]
	set(v):
		kicks = [v, v]
const SIDEKICK_Y := 0.45           # behind the jet's line
const SIDEKICK_HIT := 0.24         # half its hit box
var roll_t := 0.0              # a barrel roll is running while > 0
var roll_cd := 0.0             # s until the next roll is ready
var roll_dir := 1.0            # which way it turns: the way the jet was moving
var missiles := false          # the homing-missile power-up (D-554)
var bombs := START_BOMBS
var bomb_hold := 0.0           # how long both flippers have been held
var bomb_t := 0.0              # a bomb's blast is running while > 0
var god := false               # dev: nothing hurts the player
var _bomb_latched := false     # the hold fired once; let go before the next
var _fire_t := 0.0
var _kick_t := 0.0
var _missile_t := 0.0
var _extra_i := 0

var shots: Array = []          # {id, pos, vel, dmg}
var rockets: Array = []        # homing missiles in flight: {id, pos, vel, t, target}
var bullets: Array = []        # {id, pos, vel, r, kind}
var enemies: Array = []        # see _spawn()
var pickups: Array = []        # {id, kind, pos, vel}
var boss: Dictionary = {}      # the boss's entry in `enemies` while it lives
var medal_chain := 0
var stage_kills := 0
var stage_medals := 0

## The landing zone (D-552): a carrier at sea or a landing strip on land. It
## is a place on the ground and never moves: the jet takes off from it,
## and the next one is reached by braking to a stop on it. `zone_s` is the
## `scroll` at which its landing spot is under the jet; carrier_x / carrier_y
## are that spot in screen units.
var zone := "carrier"          # carrier | strip
var zone_s := 0.0
var carrier_x := 0.0
var carrier_y := PLAYER_Y
var _land_from := 0.0
var alt := 0.0                 # the jet's height: 0 on the deck, 1 at cruise
var landing := ""              # the last landing's rating
var tally := {}                # the last stage's bonus lines

var _next_id := 1
var _wave_i := 0
var _line_n := 0
var _stage_t := 0.0
var _drop_i := 0
var _groups := {}              # group id -> {left, escaped, drop}
var _rng := RandomNumberGenerator.new()


func setup(p_lives: int, p_difficulty: String = "normal", p_stage: int = 1) -> void:
	difficulty = p_difficulty if DIFFICULTIES.has(p_difficulty) else "normal"
	lives_total = LIVES   # D-590: three jets; `p_lives` (the operator's balls per game) plays no part
	lives = lives_total
	shield = float(SHIELD_LEVELS)
	shield_cap = SHIELD_LEVELS
	stage = maxi(1, p_stage)
	score = 0
	carrier_x = player_x
	_begin_stage()


func stage_def() -> Dictionary:
	return STAGES[(stage - 1) % STAGES.size()]


## Which time round the stages (0 the first): everything gets tougher.
func loop() -> int:
	return (stage - 1) / STAGES.size()


func boss_def() -> Dictionary:
	return BOSSES[(stage - 1) % BOSSES.size()]


## The scenery stage `n`'s boss is fought over, which loops for as long as
## the fight lasts and holds its landing zone (D-552).
func boss_scenery(n: int = -1) -> String:
	var i := ((stage if n < 0 else n) - 1) % STAGES.size()
	return "ocean" if str(BOSSES[i % BOSSES.size()].arena) == "sea" else str(STAGES[i].scenery)


## The scenery this stage's take-off is in: where the last stage ended (the
## very first take-off is from a carrier at sea).
func start_scenery() -> String:
	return "ocean" if stage <= 1 else boss_scenery(stage - 1)


static func zone_for(scenery: String) -> String:
	return "carrier" if scenery == "ocean" else "strip"


func _begin_stage() -> void:
	_rng.seed = 7919 * stage
	state = State.TAKEOFF
	state_t = 0.0
	_stage_t = 0.0
	_wave_i = 0
	stage_kills = 0
	stage_medals = 0
	# The take-off is from where the jet stands: the zone it last landed on.
	zone = zone_for(start_scenery())
	zone_s = scroll
	carrier_y = PLAYER_Y
	alt = 0.0
	speed = 0.0
	_speed_target = float(stage_def().get("speed", SCROLL_SPEED))
	shots.clear()
	rockets.clear()
	bullets.clear()
	enemies.clear()
	pickups.clear()
	_groups.clear()
	boss = {}
	events.append(["stage_start", stage])


# --- step ---------------------------------------------------------------------------
func step(dt: float, left: bool, right: bool, bomb: bool = false, roll: bool = false) -> void:
	events.clear()
	if state == State.OVER:
		return
	time += dt
	state_t += dt
	if state != State.TAKEOFF and state != State.LANDING and state != State.LANDED:
		speed = move_toward(speed, _speed_target, SPEED_ACCEL * dt)
	scroll += speed * dt
	# D-574: no steering on the zone or through the take-off loop.
	var controls := alive and (state == State.PLAY or state == State.CLEAR or state == State.LANDING)
	if state == State.LANDED:
		player_vx = 0.0   # D-574: it stands where it stopped
	else:
		_move_player(dt, left and controls, right and controls)
	match state:
		State.TAKEOFF:
			var k := clampf(state_t / TAKEOFF_TIME, 0.0, 1.0)
			alt = smoothstep(TAKEOFF_RUN * 0.6, 0.95, k)
			speed = TAKEOFF_SPEED * smoothstep(0.02, 0.85, k)   # the run; the zone falls away behind
			if state_t >= TAKEOFF_TIME:
				_set_state(State.PLAY)
				alt = 1.0
				safe_t = maxf(safe_t, 1.5)
		State.PLAY:
			_stage_t += dt
			_run_waves()
			_bomb_input(dt, left, right, bomb)
			if roll:
				_roll()
			_fire(dt)
		State.CLEAR:
			_fire(dt)
			if state_t >= CLEAR_TIME:
				_set_state(State.LANDING)
				# The boss's scenery stops looping: its landing zone lies ahead.
				zone = zone_for(boss_scenery())
				carrier_x = _rng.randf_range(-3.4, 3.4)
				_land_from = scroll
				zone_s = scroll + ZONE_AHEAD
				events.append(["landing_start", carrier_x, zone])
		State.LANDING:
			# Braking all the way in, to a stop on the zone's landing spot.
			var k := clampf(state_t / LANDING_TIME, 0.0, 1.0)
			scroll = _land_from + ZONE_AHEAD * (1.0 - (1.0 - k) * (1.0 - k))
			speed = LAND_SPEED * (1.0 - k)
			alt = 1.0 - smoothstep(0.35, 1.0, k)
			if state_t >= LANDING_TIME:
				_touch_down()
		State.LANDED:
			player_vx = 0.0
			speed = 0.0
			if state_t >= LANDED_TIME:
				stage += 1
				_begin_stage()
				return
	carrier_y = PLAYER_Y - (zone_s - scroll)
	_move_shots(dt)
	_move_rockets(dt)
	_move_enemies(dt)
	_move_bullets(dt)
	_move_pickups(dt)
	if bomb_t > 0.0:
		bomb_t -= dt
	safe_t = maxf(0.0, safe_t - dt)
	roll_t = maxf(0.0, roll_t - dt)
	if alive and shield < float(shield_cap):
		_regen_wait -= dt
		if _regen_wait <= 0.0:
			shield = minf(float(shield_cap), shield + SHIELD_REGEN * dt)
	if roll_cd > 0.0:
		roll_cd = maxf(0.0, roll_cd - dt)
		if roll_cd == 0.0:
			events.append(["roll_ready"])
	if not alive:
		respawn_t -= dt
		if respawn_t <= 0.0:
			if lives <= 0:
				_set_state(State.OVER)
				events.append(["game_over"])
			else:
				alive = true
				shield = float(SHIELD_LEVELS)   # D-590: the next jet, with a whole shield
				shield_cap = SHIELD_LEVELS
				safe_t = RESPAWN_SAFE
				events.append(["respawn"])


func _set_state(s: State) -> void:
	state = s
	state_t = 0.0


func _move_player(dt: float, left: bool, right: bool) -> void:
	var dir := clampf((1.0 if right else 0.0) - (1.0 if left else 0.0) + axis, -1.0, 1.0)
	if not alive:
		dir = 0.0
	if absf(dir) > 0.01:
		player_vx = move_toward(player_vx, dir * PLAYER_MAX_SPEED, PLAYER_ACCEL * dt)
	else:
		player_vx = move_toward(player_vx, 0.0, PLAYER_STOP * dt)
	player_x += player_vx * dt
	if absf(player_x) > PLAYER_REACH:
		player_x = signf(player_x) * PLAYER_REACH
		player_vx = 0.0
	# The view holds still while the jet is near its middle and follows it
	# towards the field's edges.
	var room := HALF_W - VIEW_HALF
	var want := clampf(clampf(view_x, player_x - VIEW_LEAD, player_x + VIEW_LEAD), -room, room)
	view_x = lerpf(view_x, want, 1.0 - exp(-VIEW_RATE * dt))


## A new cruising speed (a "speed" wave, or the run home after the boss).
func _set_speed(v: float) -> void:
	if absf(v - _speed_target) < 0.05:
		return
	events.append(["speed_change", v > _speed_target])
	_speed_target = v


## Both flippers held for BOMB_HOLD drops a bomb; `bomb` (a magna save) drops
## one at once. The jet can't move while both are held: that is the risk.
func _bomb_input(dt: float, left: bool, right: bool, bomb: bool) -> void:
	if not alive:
		bomb_hold = 0.0
		return
	if bomb:
		_drop_bomb()
	if left and right:
		if _bomb_latched:
			return
		if bomb_hold == 0.0:
			if bombs <= 0:
				_bomb_latched = true
				events.append(["no_bombs"])
				return
			events.append(["bomb_charge"])
		bomb_hold += dt
		if bomb_hold >= BOMB_HOLD:
			bomb_hold = 0.0
			_bomb_latched = true
			_drop_bomb()
	else:
		if bomb_hold > 0.0:
			events.append(["bomb_cancel"])
		bomb_hold = 0.0
		_bomb_latched = false


## A barrel roll (D-558): for ROLL_TIME nothing can hurt the jet. It still
## steers and fires. Ready again ROLL_COOLDOWN after it started.
func _roll() -> void:
	if not alive or alt < 0.9:
		return
	if roll_cd > 0.0:
		events.append(["no_roll"])
		return
	roll_t = ROLL_TIME
	roll_cd = ROLL_COOLDOWN
	roll_dir = -1.0 if player_vx < -0.5 else 1.0
	events.append(["roll", roll_dir])


func _drop_bomb() -> void:
	if bomb_t > 0.0:
		return
	if bombs <= 0:
		events.append(["no_bombs"])
		return
	bombs -= 1
	bomb_t = 1.0
	safe_t = maxf(safe_t, BOMB_SAFE)
	events.append(["bomb", Vector2(player_x, PLAYER_Y)])
	score += bullets.size() * 10
	for b in bullets:
		events.append(["bullet_pop", b.pos])
	bullets.clear()
	for e in enemies.duplicate():
		if e.pos.y > -HALF_H - 0.5 and not e.entering:
			_hurt(e, BOMB_BOSS_DAMAGE if e.boss else BOMB_DAMAGE)
	_check_score()


# --- the player's guns -------------------------------------------------------------------
func _fire(dt: float) -> void:
	if not alive:
		return
	# D-594: the top level runs out.
	if weapon >= MAX_WEAPON:
		weapon_t -= dt
		if weapon_t <= 0.0:
			weapon = MAX_WEAPON - 1
			events.append(["weapon_down"])
	_fire_t -= dt
	if _fire_t <= 0.0:
		_fire_t += FIRE_INTERVAL
		var y := PLAYER_Y - 0.55
		match weapon:   # D-594: one line of shots to begin with
			1:
				_shot(0.0, y - 0.1, 0.0, 1)
			2:
				_shot(-0.13, y, 0.0, 1)
				_shot(0.13, y, 0.0, 1)
			3:
				_shot(-0.22, y, 0.0, 1)
				_shot(0.0, y - 0.1, 0.0, 1)
				_shot(0.22, y, 0.0, 1)
			4:
				_shot(-0.22, y, 0.0, 1)
				_shot(0.0, y - 0.1, 0.0, 2)
				_shot(0.22, y, 0.0, 1)
				_shot(-0.36, y + 0.1, -12.0, 1)
				_shot(0.36, y + 0.1, 12.0, 1)
			_:
				_shot(-0.22, y, 0.0, 2)
				_shot(0.0, y - 0.1, 0.0, 2)
				_shot(0.22, y, 0.0, 2)
				_shot(-0.36, y + 0.1, -10.0, 1)
				_shot(0.36, y + 0.1, 10.0, 1)
				_shot(-0.45, y + 0.2, -22.0, 1)
				_shot(0.45, y + 0.2, 22.0, 1)
		events.append(["fire"])
	if sidekicks:
		_kick_t -= dt
		if _kick_t <= 0.0:
			_kick_t += SIDEKICK_INTERVAL
			for i in 2:
				if kicks[i]:
					_shot(SIDEKICK_X * (i * 2 - 1), PLAYER_Y - 0.1, 0.0, 1)
	if missiles:
		_missile_t -= dt
		if _missile_t <= 0.0:
			_missile_t += MISSILE_INTERVAL
			for sx in [-0.42, 0.42]:   # one off each wing, thrown outwards before it turns in
				rockets.append({"id": _id(), "pos": Vector2(player_x + sx, PLAYER_Y + 0.1),
					"vel": Vector2(sx * 9.0, -MISSILE_SPEED * 0.45), "t": 0.0, "target": 0})
			events.append(["missile_fire"])


func _shot(dx: float, y: float, deg: float, dmg: int) -> void:
	var a := deg_to_rad(deg)
	shots.append({"id": _id(), "pos": Vector2(player_x + dx, y),
		"vel": Vector2(sin(a), -cos(a)) * SHOT_SPEED, "dmg": dmg})


func _move_shots(dt: float) -> void:
	var keep: Array = []
	for s in shots:
		var from: Vector2 = s.pos
		s.pos += s.vel * dt
		if s.pos.y < -HALF_H - 0.3 or absf(s.pos.x) > HALF_W + 0.3:
			continue
		var hit := false
		for e in enemies:
			if e.entering and not e.boss:
				continue
			var h: Vector2 = e.half
			# Swept in y: a shot covers 0.4 units a step and must not skip a thin target.
			if absf(s.pos.x - e.pos.x) <= h.x + 0.06 and s.pos.y <= e.pos.y + h.y and from.y >= e.pos.y - h.y:
				if e.pos.y < -HALF_H - h.y * 0.5:
					continue   # not on screen yet
				events.append(["shot_hit", Vector2(s.pos.x, minf(from.y, e.pos.y + h.y)), e.id])
				_hurt(e, int(s.dmg))
				hit = true
				break
		if not hit:
			keep.append(s)
	shots = keep


## Something a homing missile may go for: on screen and open to fire.
func _targetable(e: Dictionary) -> bool:
	if e.entering and not e.boss:
		return false
	var pos: Vector2 = e.pos
	return pos.y > -HALF_H and pos.y < HALF_H and absf(pos.x - view_x) < VIEW_HALF + 1.0


## Homing missiles (D-554): each picks the nearest target, turns towards it
## as it speeds up, and looks for another if that one is gone.
func _move_rockets(dt: float) -> void:
	var keep: Array = []
	for r in rockets:
		r.t += dt
		var pos: Vector2 = r.pos
		var vel: Vector2 = r.vel
		var target: Dictionary = {}
		var best := 1.0e9
		for e in enemies:
			if not _targetable(e):
				continue
			if e.id == r.target:
				target = e
				break
			var d: float = pos.distance_squared_to(e.pos)
			if d < best:
				best = d
				target = e
		var v := minf(vel.length() + 22.0 * dt, MISSILE_SPEED * 1.7)
		var ang := vel.angle()
		if not target.is_empty():
			r.target = target.id
			var to: Vector2 = target.pos - pos
			ang = rotate_toward(ang, to.angle(), MISSILE_TURN * dt)
		elif r.t > 0.15:
			ang = rotate_toward(ang, -PI * 0.5, MISSILE_TURN * dt)   # nothing to chase: straight up the screen
		vel = Vector2.from_angle(ang) * maxf(v, MISSILE_SPEED * 0.5)
		pos += vel * dt
		r.pos = pos
		r.vel = vel
		if r.t > MISSILE_LIFE or absf(pos.y) > HALF_H + 0.6 or absf(pos.x) > HALF_W + 0.6:
			events.append(["missile_gone", pos, false])
			continue
		var hit := false
		for e in enemies:
			if not _targetable(e):
				continue
			var h: Vector2 = e.half
			if absf(pos.x - float(e.pos.x)) <= h.x + 0.14 and absf(pos.y - float(e.pos.y)) <= h.y + 0.14:
				events.append(["shot_hit", pos, e.id])
				events.append(["missile_gone", pos, true])
				_hurt(e, MISSILE_DAMAGE)
				hit = true
				break
		if not hit:
			keep.append(r)
	rockets = keep


func _hurt(e: Dictionary, dmg: int) -> void:
	if e.hp <= 0:
		return
	e.hp -= dmg
	e.flash = 0.08
	if e.hp > 0:
		return
	enemies.erase(e)
	stage_kills += 1
	score += int(e.score) * (1 + loop())
	events.append(["enemy_dead", e.id, e.kind, e.pos, e.ground, e.boss])
	if e.boss:
		score += BOSS_SCORE * stage
		boss = {}
		for b in bullets:
			events.append(["bullet_pop", b.pos])
		bullets.clear()
		for o in enemies.duplicate():
			_hurt(o, 9999)
		events.append(["boss_dead", e.pos])
		_set_state(State.CLEAR)
		_set_speed(LAND_SPEED)   # afterburners: the run to the landing zone
	else:
		for i in int(e.medals):
			_pickup("M", e.pos + Vector2((i - (int(e.medals) - 1) * 0.5) * 0.6, 0.0))
		if e.kind == "bomber":
			_pickup(_next_drop(), e.pos)
		_group_lost(e, true)
	_check_score()


func _group_lost(e: Dictionary, shot_down: bool) -> void:
	if not _groups.has(e.group):
		return
	var g: Dictionary = _groups[e.group]
	g.left -= 1
	if not shot_down:
		g.escaped = true
	if g.left <= 0:
		if g.drop and not g.escaped:
			_pickup(_next_drop(), e.pos)
			events.append(["group_clear", e.pos])
		_groups.erase(e.group)


func _next_drop() -> String:
	var k: String = DROP_CYCLE[_drop_i % DROP_CYCLE.size()]
	_drop_i += 1
	return k


func _check_score() -> void:
	while _extra_i < EXTRA_LIFE_AT.size() and score >= int(EXTRA_LIFE_AT[_extra_i]):
		_extra_i += 1
		_shield_up()   # D-563: a shield level back, where it was an extra jet
		events.append(["extra_life"])


## A lost shield level comes back, full. False when there was none to give.
func _shield_up() -> bool:
	if shield_cap >= SHIELD_LEVELS and shield >= float(SHIELD_LEVELS) - 0.001:
		return false
	shield_cap = mini(SHIELD_LEVELS, shield_cap + 1)
	shield = minf(float(shield_cap), shield + 1.0)
	return true


# --- pick-ups --------------------------------------------------------------------------
func _pickup(kind: String, pos: Vector2) -> void:
	var p := {"id": _id(), "kind": kind, "pos": Vector2(clampf(pos.x, -HALF_W + 0.5, HALF_W - 0.5), pos.y),
		"vel": Vector2(0.0, 3.0)}
	if kind != "M":
		# Power-ups drift from side to side on their way down, so one that
		# appears far away still comes within reach.
		p.vel = Vector2(1.6 if _rng.randf() < 0.5 else -1.6, 2.1)
	pickups.append(p)
	events.append(["pickup_spawn", p.id, kind, p.pos])


## Dev and tests: a pick-up out of nowhere.
func spawn_pickup(kind: String, pos: Vector2) -> void:
	_pickup(kind, pos)


func _move_pickups(dt: float) -> void:
	var keep: Array = []
	for p in pickups:
		p.pos += p.vel * dt
		if absf(p.pos.x) > HALF_W - 0.5:
			p.pos.x = signf(p.pos.x) * (HALF_W - 0.5)
			p.vel.x = -p.vel.x
		if alive and alt > 0.9 and absf(p.pos.x - player_x) <= CATCH.x and absf(p.pos.y - PLAYER_Y) <= CATCH.y:
			_collect(p)
			continue
		if p.pos.y > HALF_H + 0.6:
			if p.kind == "M" and medal_chain > 0:
				medal_chain = 0
				events.append(["medal_lost"])
			events.append(["pickup_gone", p.id])
			continue
		keep.append(p)
	pickups = keep


func _collect(p: Dictionary) -> void:
	var gain := 0
	match p.kind:
		"M":
			gain = int(MEDAL_VALUES[mini(medal_chain, MEDAL_VALUES.size() - 1)])
			medal_chain += 1
			stage_medals += 1
		"P":
			if weapon < MAX_WEAPON:
				weapon += 1
			else:
				gain = 2000
			if weapon >= MAX_WEAPON:
				weapon_t = TOP_WEAPON_TIME   # (another P at the top starts its time again)
		"S":
			if not _shield_up():
				gain = 2000
		"K":
			if kicks[0] and kicks[1]:   # (one alone gets its partner back)
				gain = 2000
			sidekicks = true
		"H":
			if missiles:
				gain = 2000
			missiles = true
		"B":
			if bombs < MAX_BOMBS:
				bombs += 1
			else:
				gain = 2000
	score += gain
	events.append(["pickup", p.id, p.kind, p.pos, gain])
	_check_score()


## Dev and tests: the power-up's effect at once.
func give(kind: String) -> void:
	_collect({"id": 0, "kind": kind, "pos": Vector2(player_x, PLAYER_Y)})


# --- enemies ---------------------------------------------------------------------------
func _spawn(kind: String, pos: Vector2, path: String, opt: Dictionary = {}) -> Dictionary:
	var k: Dictionary = KINDS.get(kind, {})
	var tough := 1.0 + 0.5 * loop()
	var e := {"id": _id(), "kind": kind, "pos": pos, "vel": Vector2.ZERO, "path": path,
		"hp": int(ceil(float(k.get("hp", 1)) * tough)), "half": k.get("half", Vector2(0.4, 0.4)),
		"score": k.get("score", 100), "ground": k.get("ground", false), "medals": k.get("medals", 0),
		"t": 0.0, "fire": _rng.randf_range(0.6, 1.4), "heading": PI * 0.5, "aim": PI * 0.5, "flash": 0.0,
		"boss": false, "entering": false, "group": 0, "side": 1.0, "x0": pos.x, "phase": 0, "burst": 0,
		"turn": 0.0, "c": 0.0, "spin": 0.0, "dive": 0.0}
	e.max_hp = e.hp
	e.merge(opt, true)
	enemies.append(e)
	events.append(["enemy_spawn", e.id, kind])
	return e


func _group(n: int, drop: bool) -> int:
	var gid := _id()
	_groups[gid] = {"left": n, "escaped": false, "drop": drop}
	return gid


func _run_waves() -> void:
	var waves: Array = stage_def().waves
	while _wave_i < waves.size() and _stage_t >= float(waves[_wave_i][0]):
		var w: Array = waves[_wave_i]
		_wave_i += 1
		_wave(str(w[1]), float(w[2]), w[3])


func _wave(kind: String, x: float, opt: Dictionary) -> void:
	if kind == "speed":
		_set_speed(x)
		return
	x *= XS
	var drop: bool = opt.get("drop", false)
	var top := -HALF_H - 0.8
	match kind:
		"v":   # five fighters in a V, straight down
			var g := _group(5, drop)
			for i in 5:
				var o := i - 2
				_spawn("fighter", Vector2(clampf(x + o * 0.85, -HALF_W + 0.7, HALF_W - 0.7), top - absf(o) * 0.7), "down",
					{"group": g, "speed": 4.6, "red": drop})
		"line":   # five in trail from one side (x). D-580: in turn, hunters and corkscrews
			var g := _group(5, drop)
			_line_n += 1
			for i in 5:
				if _line_n % 2 == 1:
					# D-583: the hunters dive in from high above, over the top of
					# the screen, one after the other.
					var sd := 1.0 if i % 2 == 0 else -1.0
					# (it starts at the oval's side, so the oval lies about cx)
					var cx := clampf(x * 0.8 + (i - 2) * 0.7, -HALF_W + DIVE_OVAL.x + 0.3, HALF_W - DIVE_OVAL.x - 0.3)
					var at := Vector2(cx + sd * DIVE_OVAL.x, -5.9 + absf(i - 2) * 0.3)
					_spawn("fighter", at, "hunt", {"group": g, "speed": 4.6, "side": sd, "red": drop,
						"phase": 1, "entering": true, "dive": DIVE_TIME + i * 0.35})
				else:
					_spawn("fighter", Vector2(x * 1.7, top - i * 1.5), "cork",
						{"group": g, "speed": 5.2, "side": -signf(x), "red": drop})
		"swoop":   # four that dive, then peel away to the side
			var g := _group(4, drop)
			for i in 4:
				_spawn("fighter", Vector2(x * 2.8, top - i * 1.2), "swoop",
					{"group": g, "speed": 5.4, "side": -signf(x), "red": drop})
		"helis":
			for sx in [-1.6, 1.6]:
				_spawn("heli", Vector2(clampf(x + sx, -HALF_W + 1.2, HALF_W - 1.2), top), "hover",
					{"hold_y": _rng.randf_range(-5.0, -3.2), "side": signf(sx)})
		"bomber":
			_spawn("bomber", Vector2(x, top - 0.6), "bomber", {})
		"tanks":
			for i in 3:
				_spawn("tank", Vector2(clampf(x + (i - 1) * 1.1, -HALF_W + 0.8, HALF_W - 0.8), top - absf(i - 1) * 0.9), "ground", {})
		"artillery":
			_spawn("artillery", Vector2(x, top), "ground", {})
		"gunboat":
			_spawn("gunboat", Vector2(x, top - 1.0), "ground", {})
		"boss":
			var b: Dictionary = boss_def()
			var hp := int(float(b.hp) * (1.0 + 0.5 * loop()))
			boss = _spawn(str(b.kind), Vector2(0.0, -HALF_H - float(b.half.y) - 0.5), "boss",
				{"hp": hp, "max_hp": hp, "half": b.half, "ground": b.ground, "score": 0, "boss": true,
				"entering": true, "hold_y": b.hold_y, "sway": b.sway, "fire": 1.5})
			events.append(["boss_warning", str(b.kind)])


func _rate() -> float:
	return float(DIFFICULTIES[difficulty].rate) * (1.0 + 0.25 * loop()) * FIRE_BOOST


func _bullet_speed() -> float:
	return float(DIFFICULTIES[difficulty].bullet) * (1.0 + 0.1 * loop()) * BULLET_BOOST


## D-580: an aircraft goes where its nose points. It turns towards `want`
## (rad) no faster than `rate` (rad/s) and flies on; `e.turn` is how hard it
## is turning, for the view to bank it by.
const DIVE_OVAL := Vector2(3.3, 1.5)   # D-587: the oval's half width and half height (field units)
const DIVE_TIME := 2.6               # D-583: s a fighter takes to corkscrew down into the fight (one full circle)
const HUNT_TURN := 1.9
const BREAK_TURN := 3.6
const CORK_TURN := 4.4
const CORK_STRAIGHT := 1.0
const GUN_CONE := 0.3              # rad: a hunter fires when its nose is this near the jet


func _fly(e: Dictionary, pos: Vector2, want: float, rate: float, dt: float) -> Vector2:
	var step := clampf(wrapf(want - float(e.heading), -PI, PI), -rate * dt, rate * dt)
	e.heading = float(e.heading) + step
	e.turn = step / maxf(dt, 0.0001)
	return pos + Vector2(cos(e.heading), sin(e.heading)) * float(e.speed) * dt


func _move_enemies(dt: float) -> void:
	var player := Vector2(player_x, PLAYER_Y)
	for e in enemies.duplicate():
		e.t += dt
		e.flash = maxf(0.0, e.flash - dt)
		var pos: Vector2 = e.pos
		var away: bool = e.entering and not e.boss   # still up in its dive: out of the fight
		if away:
			# D-583: it comes down from high above in a corkscrew: round in a
			# circle as it drops (the view has its height), to where its attack starts.
			# D-587: the circle is a wide oval across the top of the screen.
			e.dive = float(e.dive) - dt
			if float(e.spin) <= 0.0:   # D-588: one full turn, however long its dive is
				e.spin = maxf(float(e.dive) + dt, 0.1)
			var rate := TAU / float(e.spin)
			e.c = float(e.c) + rate * dt
			var oa := PI * 0.5 + float(e.side) * float(e.c)
			var ov := Vector2(cos(oa) * DIVE_OVAL.x, sin(oa) * DIVE_OVAL.y) * rate
			var was := float(e.heading)
			e.heading = ov.angle()
			e.turn = wrapf(float(e.heading) - was, -PI, PI) / maxf(dt, 0.0001)
			pos += ov * dt
			if float(e.dive) <= 0.0:
				e.entering = false
				e.t = 0.0
				e.c = 0.0
				e.spin = 0.0
		else:
			match e.path:
				"down":
					pos.y += float(e.speed) * dt
					e.heading = PI * 0.5
				"hunt":
					# D-580: comes in, turns onto the jet as a fighter would (it can
					# only turn so fast, so it flies a pursuit curve), and when it is
					# close it breaks hard away to its side and leaves.
					if e.phase == 0:
						pos = _fly(e, pos, PI * 0.5, 2.0, dt)
						if pos.y > -HALF_H + 1.0:
							e.phase = 1
					elif e.phase == 1:
						var lead := player + Vector2(player_vx * 0.4, 0.0)
						pos = _fly(e, pos, (lead - pos).angle(), HUNT_TURN, dt)
						if pos.distance_to(player) < 3.6 or pos.y > PLAYER_Y - 2.8 or e.t > 6.0:
							e.phase = 2
							e.side = 1.0 if pos.x >= player_x else -1.0
					else:
						pos = _fly(e, pos, (-0.4 if float(e.side) > 0.0 else PI + 0.4), BREAK_TURN, dt)
				"cork":
					# D-580: a corkscrew: straight in, a hard full turn, on again, a
					# full turn the other way.
					if float(e.spin) > 0.0:
						var step := minf(CORK_TURN * dt, float(e.spin))
						e.spin = float(e.spin) - step
						e.heading = float(e.heading) + float(e.side) * step
						e.turn = float(e.side) * CORK_TURN
						pos += Vector2(cos(e.heading), sin(e.heading)) * float(e.speed) * dt
					else:
						pos = _fly(e, pos, PI * 0.5, 3.0, dt)
						if pos.y > -HALF_H + 0.5:
							e.c = float(e.c) + dt
						if float(e.c) >= CORK_STRAIGHT:
							e.c = 0.0
							e.spin = TAU
							e.side = -float(e.side)
				"swoop":
					# Dives at the jet's side of the field, then turns away and climbs out.
					if e.phase == 0:
						pos = _fly(e, pos, PI * 0.5 - float(e.side) * 0.35, 2.0, dt)
						if pos.y > PLAYER_Y - 5.1:
							e.phase = 1
					else:
						e.heading -= float(e.side) * 2.4 * dt
						e.turn = -float(e.side) * 2.4
						pos += Vector2(cos(e.heading), sin(e.heading)) * float(e.speed) * dt
				"hover":
					if e.phase == 0:
						pos.y += 3.2 * dt
						if pos.y >= float(e.hold_y):
							e.phase = 1
					elif e.phase == 1:
						pos.x += float(e.side) * 1.5 * dt
						if absf(pos.x) > HALF_W - 0.8:
							pos.x = signf(pos.x) * (HALF_W - 0.8)
							e.side = -float(e.side)
						if e.t > 9.0:
							e.phase = 2
					else:
						pos.y += 4.5 * dt
					e.heading = (player - pos).angle()
				"bomber":
					pos.y += (2.4 if pos.y < -5.0 else 0.75) * dt
					e.heading = PI * 0.5
				"ground":
					pos.y += speed * dt
					if e.kind == "gunboat":
						pos.y -= 0.5 * dt   # under way, so it stays in the fight a little longer
				"boss":
					_move_boss(e, dt)
					pos = e.pos
		e.pos = pos
		if e.path != "boss" and not away:
			e.aim = (player - pos).angle()
			_enemy_fire(e, dt, player)
		if not e.ground and not away and _kick_hit(pos, e.half) and not e.boss:   # or into a wingman
			_hurt(e, 3)
		# Flying into the jet.
		if not e.ground and not away and alive and alt > 0.9 and safe_t <= 0.0 and roll_t <= 0.0 \
				and absf(pos.x - player_x) < float(e.half.x) + PLAYER_BODY.x \
				and absf(pos.y - PLAYER_Y) < float(e.half.y) + PLAYER_BODY.y:
			if not e.boss:
				_hurt(e, 3)
			_player_hit(DMG_CRASH)
		var gone: bool = pos.y > HALF_H + float(e.half.y) + 0.6 or absf(pos.x) > HALF_W + 3.0 \
			or (pos.y < -HALF_H - 4.0 and e.t > 3.0)
		if gone and not e.boss and enemies.has(e):
			enemies.erase(e)
			events.append(["enemy_gone", e.id])
			_group_lost(e, false)


func _enemy_fire(e: Dictionary, dt: float, player: Vector2) -> void:
	if state != State.PLAY or not alive:
		return
	var pos: Vector2 = e.pos
	# Nothing fires from off screen (above it, or to the side of the slice
	# the player sees), or from so low that it can't be dodged.
	if pos.y < -HALF_H + 0.3 or pos.y > FIRE_LOW or absf(pos.x - view_x) > VIEW_HALF + 0.2:
		return
	e.fire -= dt * _rate()
	if e.fire > 0.0:
		return
	match e.kind:
		"fighter":
			if e.path == "hunt":
				# D-580: its guns fire along its nose, when the nose is on the jet.
				var nose := Vector2(cos(e.heading), sin(e.heading))
				if int(e.phase) == 1 and absf(wrapf((player - pos).angle() - float(e.heading), -PI, PI)) < GUN_CONE:
					e.fire = 1.2
					_aimed(pos + nose * 0.55, pos + nose * 6.0, 5.6)
				else:
					e.fire = 0.12
			else:
				e.fire = 3.2 if e.path != "cork" else 2.6   # D-590: they all keep at it (the V flights and swoops fired once)
				if _rng.randf() < 0.7 + 0.15 * loop():
					_aimed(pos + Vector2.from_angle(float(e.heading)) * 0.55, player, 5.2)   # from its nose (D-598)
		"heli":
			e.burst = (int(e.burst) + 1) % 3
			e.fire = 1.7 if e.burst == 0 else 0.22
			_aimed(_gun(pos, player, 0.8), player, 5.0)   # its chin gun
		"bomber":
			e.fire = 1.6
			# a gun in each wing and one in the nose
			for g in [[-0.3, Vector2(-0.62, 0.25)], [0.0, Vector2(0.0, 0.8)], [0.3, Vector2(0.62, 0.25)]]:
				_bullet(pos + (g[1] as Vector2), Vector2.from_angle((player - pos).angle() + float(g[0])) * 4.2, "ball")
		"tank":
			e.fire = 2.4
			_aimed(_gun(pos, player, 0.6), player, 4.6)   # the end of its barrel
		"artillery":
			e.fire = 2.8
			_aimed(_gun(pos, player, 0.65), player, 3.4, "shell")
		"gunboat":
			e.fire = 1.5
			# its two turrets (where the view mounts them: TURRETS)
			_aimed(_gun(pos + Vector2(0, -0.72), player, 0.42), player, 4.8)
			if int(e.burst) % 2 == 0:
				_aimed(_gun(pos + Vector2(0, 1.02), player, 0.34), player, 4.0)
			e.burst = int(e.burst) + 1


## D-598: the tip of a gun at `base` that points at the jet, `reach` long.
func _gun(base: Vector2, player: Vector2, reach: float) -> Vector2:
	return base + (player - base).normalized() * reach


func _aimed(from: Vector2, player: Vector2, speed: float, kind: String = "ball") -> void:
	var d := player - from
	if d.y < 1.0:
		return
	_bullet(from, d.normalized() * speed, kind)


func _bullet(pos: Vector2, vel: Vector2, kind: String = "ball") -> void:
	bullets.append({"id": _id(), "pos": pos, "vel": vel * _bullet_speed(), "kind": kind,
		"r": 0.2 if kind == "shell" else 0.12})
	events.append(["enemy_fire", pos, kind])


## The boss comes down to its line, then sways across it and works through
## its attacks: aimed fans, a wide fan of slow balls, and straight streams
## with gaps to sit in. Below half health everything comes faster.
func _move_boss(e: Dictionary, dt: float) -> void:
	var pos: Vector2 = e.pos
	if e.entering:
		pos.y += 2.2 * dt
		if pos.y >= float(e.hold_y):
			pos.y = float(e.hold_y)
			e.entering = false
			e.t = 0.0
			events.append(["boss_ready"])
		e.pos = pos
		return
	pos.x = sin(e.t * 0.55) * float(e.sway) * XS
	if not e.ground:
		pos.y = float(e.hold_y) + sin(e.t * 0.9) * 0.6
	e.pos = pos
	var player := Vector2(player_x, PLAYER_Y)
	e.aim = (player - pos).angle()
	if state != State.PLAY or not alive:
		return
	var rage := 1.0 if e.hp > int(e.max_hp) / 2 else 1.45
	e.fire -= dt * _rate() * rage
	if e.fire > 0.0:
		return
	var mouth: Vector2 = pos + Vector2(0.0, float(e.half.y) * 0.55)
	var hx: float = float(e.half.x)
	match int(e.phase) % 3:
		0:   # aimed fans
			for a in [-0.22, 0.0, 0.22]:
				_bullet(mouth, Vector2.from_angle((player - mouth).angle() + a) * 5.0, "ball")
			e.fire = 0.75
		1:   # a wide, slow fan
			for i in 9:
				_bullet(mouth, Vector2.from_angle(PI * 0.5 + (i - 4) * 0.2 + sin(e.t) * 0.08) * 3.3, "shell")
			e.fire = 1.5
		2:   # streams straight down from the side guns
			for sx in [-hx * 0.8, hx * 0.8]:
				_bullet(pos + Vector2(sx, float(e.half.y) * 0.3), Vector2(0.0, 5.6), "ball")
			e.fire = 0.3
	e.burst = int(e.burst) + 1
	if int(e.burst) >= [5, 3, 12][int(e.phase) % 3]:
		e.burst = 0
		e.phase = int(e.phase) + 1
		e.fire += 0.9


## A wingman in the way of something at `p` (half size `half`) is shot down (D-573).
func _kick_hit(p: Vector2, half: Vector2) -> bool:
	if god or not alive or alt < 0.9 or roll_t > 0.0 or state != State.PLAY:
		return false
	for i in 2:
		var at := Vector2(player_x + SIDEKICK_X * (i * 2 - 1), PLAYER_Y + SIDEKICK_Y)
		if kicks[i] and absf(p.x - at.x) < SIDEKICK_HIT + half.x and absf(p.y - at.y) < SIDEKICK_HIT + half.y:
			kicks[i] = false
			events.append(["kick_dead", at, i])
			return true
	return false


func _move_bullets(dt: float) -> void:
	var keep: Array = []
	var can_hit := alive and alt > 0.9 and safe_t <= 0.0 and roll_t <= 0.0
	for b in bullets:
		b.pos += b.vel * dt
		var p: Vector2 = b.pos
		if p.y > HALF_H + 0.5 or p.y < -HALF_H - 1.0 or absf(p.x) > HALF_W + 0.6:
			continue
		if _kick_hit(p, Vector2(float(b.r), float(b.r))):
			continue
		if can_hit and absf(p.x - player_x) < PLAYER_HIT.x + float(b.r) and absf(p.y - PLAYER_Y) < PLAYER_HIT.y + float(b.r):
			_player_hit(DMG_SHELL if b.kind == "shell" else DMG_BULLET)
			can_hit = false
			continue
		keep.append(b)
	if alive or state == State.OVER:
		bullets = keep
	else:
		bullets.clear()   # a lost jet takes the bullets on screen with it


## The jet is hit: `amount` of a shield level goes (more or less by the
## difficulty). A level emptied is lost; with none left, so is the jet.
func _player_hit(amount: float = DMG_BULLET) -> void:
	if god or not alive or safe_t > 0.0 or roll_t > 0.0:
		return
	shield -= amount * float(DIFFICULTIES[difficulty].damage)
	_regen_wait = SHIELD_REGEN_DELAY
	if shield > 0.001:
		var lost := shield_cap
		shield_cap = mini(shield_cap, int(ceil(shield - 0.0001)))
		safe_t = HIT_SAFE
		events.append(["player_hit", Vector2(player_x, PLAYER_Y), amount, lost - shield_cap])
		return
	shield = 0.0
	shield_cap = 0
	alive = false
	lives -= 1
	respawn_t = RESPAWN_DELAY
	player_vx = 0.0
	bomb_hold = 0.0
	weapon = maxi(1, weapon - 1)
	sidekicks = false
	missiles = false
	roll_t = 0.0
	bombs = maxi(bombs, START_BOMBS)
	medal_chain = 0
	events.append(["player_dead", Vector2(player_x, PLAYER_Y)])
	for b in bullets:
		events.append(["bullet_pop", b.pos])
	bullets.clear()


# --- landing -----------------------------------------------------------------------------
func _touch_down() -> void:
	var off := absf(player_x - carrier_x)
	landing = "perfect" if off <= LAND_PERFECT else ("good" if off <= LAND_GOOD else ("rough" if off <= DECK_HALF else "miss"))
	if landing == "miss":
		player_x = carrier_x + signf(player_x - carrier_x) * DECK_HALF * 0.6   # waved round onto the deck
	tally = {"landing": landing, "landing_bonus": int(LAND_BONUS[landing]), "bombs": bombs,
		"bomb_bonus": bombs * BOMB_BONUS, "kills": stage_kills, "medals": stage_medals}
	score += int(tally.landing_bonus) + int(tally.bomb_bonus)
	alt = 0.0
	speed = 0.0
	scroll = zone_s
	carrier_y = PLAYER_Y
	_shield_up()   # D-592: a shield level back for coming home
	_set_state(State.LANDED)
	events.append(["landed", landing, tally])
	_check_score()


## Dev and tests: the stage's boss now.
func debug_boss() -> void:
	if state != State.PLAY or not boss.is_empty():
		return
	for e in enemies.duplicate():
		if not e.boss:
			enemies.erase(e)
			events.append(["enemy_gone", e.id])
	_groups.clear()
	var waves: Array = stage_def().waves
	_wave_i = waves.size() - 1
	_stage_t = float(waves[_wave_i][0])


## Dev and tests: the stage is won (its boss shot down).
func debug_clear() -> void:
	if state != State.PLAY:
		return
	debug_boss()
	_run_waves()
	if not boss.is_empty():
		boss.entering = false
		_hurt(boss, 99999)


func _id() -> int:
	_next_id += 1
	return _next_id


## An autopilot for tests, dev runs and (later) the attract demo: -1 left,
## 1 right, 0 hold. It looks for the safest spot near what it wants (a
## pick-up, else the nearest target, else the deck when landing).
func auto_dir() -> int:
	var want := 0.0
	if state == State.LANDING:
		want = carrier_x
	elif not pickups.is_empty():
		want = float(pickups[0].pos.x)
	else:
		var low := -99.0
		for e in enemies:
			if float(e.pos.y) > low and float(e.pos.y) < PLAYER_Y - 2.6 and float(e.pos.y) > -HALF_H:
				low = float(e.pos.y)
				want = float(e.pos.x)
	var best_x := player_x
	var best := 1.0e9
	for i in int(PLAYER_REACH * 4.0) + 1:
		var cx := -PLAYER_REACH + i * 0.5
		var cost := absf(cx - want) * 0.3 + absf(cx - player_x) * 0.1
		for b in bullets:
			var v: Vector2 = b.vel
			if v.y < 0.5:
				continue
			var t: float = (PLAYER_Y - float(b.pos.y)) / v.y
			if t >= 0.0 and t < 1.3 and absf(float(b.pos.x) + v.x * t - cx) < 0.65:
				cost += 10.0 * (1.5 - t)
		for e in enemies:
			if not e.ground and absf(float(e.pos.y) - PLAYER_Y) < 3.0 and absf(float(e.pos.x) - cx) < 1.1:
				cost += 8.0
		if cost < best:
			best = cost
			best_x = cx
	if absf(best_x - player_x) < 0.15:
		return 0
	return 1 if best_x > player_x else -1
