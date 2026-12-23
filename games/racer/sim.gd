## TURBO RUN simulation (D-089): pure race logic, no nodes (headless-tested).
## The car lives in road coordinates: s = metres along the track, x = metres
## right of the centre line. Curves push the car to their outside (centrifugal);
## steering, drifting and braking fight it.
##
## Controls (D-007, D-089):
##   2+1 buttons: flippers steer; throttle AND braking are automatic (the car
##                lifts/brakes by itself when a corner would throw it off).
##   4+1 buttons (D-189): throttle stays automatic; magna_r = gear shifter
##   (one press flips L <-> H), magna_l = brake (no auto-brake then).
##   Both flippers held 0.5 s = shift gear L <-> H (D-103). L pulls hard but
##   tops out early; H is slow off the line but reaches top speed.
## NITRO: drive through a canister on the road for 5 s of boost (D-103).
## Drifting: steer INTO a corner at speed (or brake + steer in manual mode).
## A drift keeps almost all the speed through the corner and scores points.
## Not drifting at speed in a tight corner = auto-brake.
## Events (cleared each step): [name, args...]
extends RefCounted

const Track = preload("res://games/racer/track.gd")
const Rivals = preload("res://games/racer/rivals.gd")

enum State { COUNTDOWN, RACE, OVER }

const MAX_SPEED := 80.0        # m/s (288 km/h)
const NITRO_SPEED := 100.0     # m/s while nitro burns (normal car; see CARS)
## Selectable cars (D-122): top speed (m/s, H gear; L tops out at 62.5 % of it)
## and grip (x steering authority, and the bend push is divided by it).
## Easy = slower but sticks to the road; hard = fastest but slides wide.
const CARS := [
	# time: the starting clock (s); bonus: added to every checkpoint's time and
	# to its floor (D-183), so the easy car gets more time, the hard car less.
	{"name": "RC_CAR_EASY", "top": 72.0, "grip": 1.25, "time": 55.0, "bonus": 10.0},     # D-432: the saloon
	{"name": "RC_CAR_NORMAL", "top": 80.0, "grip": 1.0, "time": START_TIME, "bonus": 0.0},
	{"name": "RC_CAR_HARD", "top": 88.0, "grip": 0.8, "time": 40.0, "bonus": -4.0},
]
const DEFAULT_CAR := 1
## Shown speeds (D-147): the game's own speeds are arcade-fast; on screen
## they're scaled so the fastest car's flat-out top reads 270 km/h (168 mph),
## and shown in mph to go with the California plates.
const MPH := 2.23694 * (270.0 / 3.6) / 88.0   # game m/s -> displayed mph
const ACCEL := 13.0
const BRAKE := 22.0
const COAST_DRAG := 4.0
const H_SLIDE := 1.3            # D-120: H gear's extra push to the outside of bends
const L_PUSH := 0.85            # L gear's reduced push
const L_GRIP := 1.3             # L gear's extra steering authority
const STEER_FULL_V := 40.0      # m/s for full steering authority (D-119; was 25 with a 0.3 floor)
const LAT_RESPONSE := 30.0      # m/s^2: how fast sideways speed builds (D-124)
const STEER := 12.0            # lateral m/s at full steering authority
const CENTRIFUGAL := 0.21      # lateral push = curvature * v^2 * this
const OFFROAD_SPEED := 36.0
const OFFROAD_DRAG := 26.0
const WALL := Track.ROAD_HALF + 26.0
## Drift
const DRIFT_MIN_SPEED := 42.0
const DRIFT_MIN_CURV := 1.0 / 260.0
const DRIFT_ENTRY_HOLD := 0.12   # s of steering into the corner before it breaks loose
const DRIFT_EXIT_HOLD := 0.25    # s without steering before it grips again (with `drift_hold` off)
const DRIFT_COUNTER_HOLD := 0.125   # D-846: s of steering the other way before it grips again (with `drift_hold` on)
const DRIFT_LOW_ANGLE := 8.0      # D-847: degrees: a drift nothing sustains ends once its angle is under this
const DRIFT_UNWIND := 45.0        # D-847: degrees / s the car comes round to the road at
const DRIFT_COUNTER := 0.3          # how far the other way a stick must be to count
const DRIFT_GRIP := 0.45         # fraction of the centrifugal push felt while drifting
const DRIFT_STEER := 1.25
const DRIFT_DRAG := 2.5
const DRIFT_ANGLE := 32.0        # degrees (visual + score feel)
const DRIFT_RESUME := 1.0        # s a broken drift's points wait for it to start again (D-430)
## Nitro pick-ups on the road (D-103)
const NITRO_TIME := 5.0          # s of boost per canister
const PICKUP_GAP_MIN := 700.0    # m between canisters
const PICKUP_GAP_MAX := 1200.0
const PICKUP_DX := 2.4           # lateral reach to collect (D-416; D-408 had 1.87, was 1.7)
const PICKUP_DS := CAR_LEN * 0.66   # reach along the road (D-408: 10 % more, was 0.6 of a car)
## Gears (D-103): L = strong pull, low top speed; H = weak pull, full speed.
## rpm 0..1 is v / the gear's top speed; the tachometer's red zone is >= REDLINE.
enum Gear { LOW, HIGH }
const GEAR_L_TOP := 50.0         # m/s (180 km/h), the rev limiter in L
const GEAR_L_PULL := 1.25        # x ACCEL off the line in L
const GEAR_H_PULL_MIN := 0.3     # x ACCEL at 0 rpm in H (lugging) ...
const GEAR_H_PULL_MAX := 1.05    # ... rising to this at 60 % rpm
const SHIFT_HOLD := 0.5          # s both flippers held to shift
## D-933: the transmission. AUTO shifts L-H by itself, LH is the two-gear box,
## MANUAL is sequential: each gear's top speed as a share of the car's.
enum Trans { AUTO, LH, MANUAL }
const RATIOS_5 := [0.36, 0.55, 0.72, 0.87, 1.0]
const RATIOS_6 := [0.31, 0.48, 0.63, 0.77, 0.89, 1.0]
const MANUAL_PULL_FIRST := 0.55  # x ACCEL in first ...
const MANUAL_PULL_LAST := 0.38    # ... down to this in top
const MANUAL_CURVE := 6.0        # D-934: the pull holds nearly to the limiter (L and H fade with a 2)
## D-936: L-H and MANUAL have less grip, so bends can't all be taken flat out
## and there is a reason to shift down; AUTOMATIC can't, and keeps its grip.
const SHIFT_GRIP := 0.75
const SHIFT_TIME := [1.04, 1.13, 1.17]   # x each car's clock (the grip's cost in race time)
const SHIFT_TIME_PURSUIT := 1.13
const MANUAL_REV_DROP := 0.6     # D-935: the revs a gear starts at: what the needle and the engine show
const MANUAL_TOP := 1.06         # D-934: top speed over the car's, the reward for its slower start
const MANUAL_BOG := 0.6          # share of the pull left at 0 rpm (not in first)
const MANUAL_OVERREV := 1.12     # a downshift past this share of the gear's top is refused
const MANUAL_DOWN_HOLD := 0.25   # s both flippers held to shift down (2+1 buttons)
const MANUAL_PERFECT := 0.4      # a perfect shift's kick here (there are more of them) ...
const MANUAL_PERFECT_WAIT := 2.0 # ... and at most one in this time
const REDLINE := 0.88
## Perfect shift window on the tachometer (D-116): upshift from L in this rpm
## band, just before the redline, for a small boost.
const PERFECT_FROM := 0.69      # D-117: doubled (was 0.78-0.87)
const PERFECT_TO := 0.87
const PERFECT_KICK := 3.0         # m/s added at once
const PERFECT_TIME := 0.8         # s of extra pull after it
const PERFECT_PULL := 0.6         # x ACCEL extra during that time
const PERFECT_POINTS := 2000.0
## The perfect-start window is wider than the shift one, and the revs move
## slower on the grid, so it can be held (D-128).
const START_FROM := 0.58
const START_TO := 0.93
const LAUNCH_LOCK := 1.0         # s after GO when flippers don't steer (D-137)
const START_KICK := 12.0          # m/s at GO after a perfect rev (D-118)
const START_PULL_TIME := 1.5      # s of perfect-shift pull after it
const REV_UP := 1.5               # rpm/s while revving on the grid (D-112; slower D-128)
const REV_DOWN := 1.0
## After the clock runs out the car coasts (D-103): reaching a checkpoint
## before it stops extends the time and the race goes on.
const COAST_OVER := 14.0         # m/s^2 decel while coasting out (D-231: doubled, half the slide)
## Race clock
const START_TIME := 45.0
const CHECKPOINT_EVERY := 2300.0   # D-101 (was 1800)
## The finish line (D-221): the end of stage FINISH_STAGE. Crossing it ends the
## race: no more time, a finish bonus plus a bonus for every second left, and
## the car coasts to a stop.
const FINISH_STAGE := Track.FINISH_STAGE
## Slow crashes (D-223): below this shown speed a hit only slows the car and
## bounces it off; no spin, no roll-over.
const SOFT_CRASH_MPH := 55.0
const SOFT_CRASH_SLOW := 0.45   # speed kept
## Traffic behind a crash (D-223): same-direction cars this close behind, in
## line with the car, brake and wait STOP_GAP m behind it until it's going again.
const WAIT_BEHIND := 140.0
const WAIT_GAP := 5.0
## Oncoming traffic avoiding a crashed or stopped car (D-271).
const DODGE_AHEAD := 170.0   # m ahead it starts to react
const DODGE_CLEAR := 0.7     # m of clearance it keeps
const DODGE_TURN := 0.32          # D-530: sideways speed over forward speed, at most, while steering round
const DODGE_YAW := 0.3            # rad: how far the nose turns into it
const DODGE_RATE := 4.5      # m/s it moves across
## Traffic following traffic (D-452): a car never drives through another one.
## One that catches up a car in line with it ahead brakes to sit FOLLOW_GAP m
## behind it at its speed (or stops, if that one is stopped or coming at it).
const FOLLOW_LOOK := 90.0    # m ahead it looks
const FOLLOW_GAP := 6.0      # m bumper to bumper it keeps
const FOLLOW_K := 0.7        # m/s of extra speed allowed per m of spare gap
const FOLLOW_BRAKE := 16.0   # m/s^2
const FOLLOW_MIN := 1.0      # m: never closer than this (a hard stop)
const FOLLOW_DX := 0.3       # m of side clearance that still counts as in line
## Traffic passing slower traffic (D-453): held up within PASS_LOOK m by a car
## PASS_SLOWER m/s below its own cruising speed, a car (not a truck) moves to
## the other lane of its direction when that's clear.
const PASS_LOOK := 45.0
const PASS_SLOWER := 3.0
const PASS_CLEAR_AHEAD := 20.0    # m clear ahead in the new lane
const PASS_CLEAR_BEHIND := 15.0   # m clear behind in it...
const PASS_CLOSING_S := 2.5       # ...plus this many s of anything closing on it
const PASS_ONCOMING := 250.0      # m clear of oncoming cars in it
const PASS_RATE := 2.5            # m/s it moves across (a lane in 1.5 s)
const PASS_COOLDOWN := 5.0        # s before it changes lanes again
## Random traffic that can always be dodged (D-483): whatever speed a player
## drives at, the cars they'd reach within any OPEN_GAP_S of driving never
## fill more than OPEN_MAX_LANES of the four lanes, so two lanes are always
## open with time to move across. Checked for player speeds from OPEN_V_MIN
## to OPEN_V_MAX every OPEN_V_STEP m/s, when a car appears and before one
## changes lanes.
const OPEN_GAP_S := 1.5
const OPEN_MAX_LANES := 2
const OPEN_V_MIN := 20.0
const OPEN_V_MAX := 110.0
const OPEN_V_STEP := 5.0
const OPEN_SOON_S := 8.0
const OPEN_CLOSING := 3.0   # m/s: slower than this towards a car, it isn't being caught
const FINISH_DECEL := 30.0   # m/s^2: the drift-brake after the line (D-222; D-231: doubled, half the slide)
const FINISH_BONUS := 100000
const TIME_BONUS_PER_S := 2000
const CHECKPOINT_BONUS := 34.0   # minus BONUS_DECAY s per checkpoint passed, never below BONUS_FLOOR
## D-300: a clean stage takes ~30 s in the normal car; the old 2 s decay to a
## 20 s floor ran a crash-free race out of time by stage 6-7.
const BONUS_DECAY := 1.0
const BONUS_FLOOR := 28.0
## Traffic
const CAR_LEN := 4.4
const CAR_W := 1.95
const SPIN_TIME := 1.3           # spin-out animation
## Every crash ends with the car stopped dead for CRASH_STOP s (D-101).
const CRASH_STOP := 1.5
const CRASH_GRACE := 5.0         # s immune to traffic once moving again (D-125; 5 s D-126)
const RECOVER_X := Track.ROAD_HALF - 1.9   # outer lane: where an off-road crash is put back
## Hitting a big roadside object (D-098) rolls the car over sideways instead.
const FLIP_TIME := 1.33          # roll-over animation (D-105: 1.5x faster than 2.0)
## A big hit at 100 mph or more (shown speed) rolls the car twice (D-206),
## over a longer animation.
const DOUBLE_FLIP_MPH := 100.0
const DOUBLE_FLIP_TIME := 2.1
## A roll-over keeps tumbling down the road (D-105), then lands on its side and
## keeps sliding until friction stops it (D-106), and only then the CRASH_STOP.
const FLIP_SPEED := 30.0
const FLIP_ROLL_DECEL := 6.0     # m/s^2 while rolling
const FLIP_SLIDE_DECEL := 11.0   # m/s^2 sliding on its side after the roll
## Speed traps and police (D-135). Passing a camera faster than 1.5x the
## L-gear limit calls a police car from behind. It chases, pulls alongside and
## swerves into the hero car (a T-bone). Crashing or slowing down while it is
## close means BUSTED: it stops next to you, you're held, and a fine comes off
## the score. Outrun it long enough and it gives up.
const RADAR_RANGE := 450.0      # m at which the detector starts beeping
const TRAP_MPH := 100.0         # shown mph that triggers a chase at a camera (D-156)
const POLICE_BEHIND := 140.0    # m behind the player it appears
const CHASE_CLOSE := 16.0       # m/s faster than the player while closing in (D-137)
const RAM_WINDUP := 1.2         # s alongside before it swerves in
const POLICE_TOP := 0.95        # x the player car's top speed (D-201: was 1.06): flat out you pull away
## Catch-up (D-203): a new chase starts with the police flat out at
## POLICE_CATCH_TOP x the car's top speed and no escape possible, until it
## first gets within CAUGHT_GAP of the player (or CATCH_UP_MAX s pass).
const POLICE_CATCH_TOP := 1.05
const CAUGHT_GAP := 25.0
const CATCH_UP_MAX := 25.0
const POLICE_HITS := 3          # hits to stop the player
const HIT_STREAK := 6.0         # D-198: s between rams before the count starts again
const HIT_RESET_GAP := 40.0     # D-198: m ahead of the police that also clears the count
const RAMMED_SLOW := 0.45       # speed the police keeps when the player runs into it (D-198; D-364: was 0.55)
const BUMP_LAT := 1.0           # D-364: m/s sideways towards a police car that makes the contact the player's bump
const RAMMER_SLOW := 0.92       # D-198: speed the player keeps doing it
const HIT_SLOW := 0.78          # speed kept per hit
const HIT_BOUNCE := 10.8        # m/s sideways shove (D-504: +20 %, was 9.0)
const POLICE_BUMP_SLOW := 0.55  # speed the police keeps after hitting traffic
## D-520: a knocked police car is slow to get going again: for STUN_TIME s
## after the player's bump (STUN_TIME_TRAFFIC after hitting traffic) it only
## gains STUN_ACCEL m/s^2. (It was back at full speed within a second.)
const STUN_TIME := 3.0
const STUN_TIME_TRAFFIC := 1.2
const STUN_TIME_RAM := 1.5      # D-523: after its own ram on the player
const RAM_SELF_SLOW := 0.75     # D-523: speed the police keeps after ramming the player
const STUN_ACCEL := 7.0
## Losing the police (D-200): stay more than ESCAPE_GAP ahead of it for
## ESCAPE_TIME in a row. Getting closer starts the count again, however long
## the chase has gone on. D-443: the count also runs while it is still
## catching up (after ESCAPE_GRACE s, so it doesn't quit where it appears),
## and while it runs the police slows, dropping back before it gives up.
const ESCAPE_GAP := 120.0        # m ahead of it (most of the DMD indicator's 150 m)
const ESCAPE_TIME := 2.5         # s in a row (D-443: was 4)
const ESCAPE_GRACE := 6.0        # s after it appears before it can give up (D-443)
const ESCAPE_SLOW := 0.8         # x its top speed by the end of the count (D-443)
const BUST_SPEED := 22.0        # m/s: slower than this with police close = busted
const BUST_NEAR := 12.0         # m: "close" - right on you (D-157; was 40)
const BUST_TIME := 3.5          # s held at the roadside
const LIGHTS_OFF_WAIT := 1.0    # s it sits with its lights off after the fine, before it leaves (D-230)
const BLOCK_AHEAD := 6.5        # m in front of the player where it stops across the lane (D-161)
const PARK_HOLD := 1.5          # s the police stands parked beside you (D-139)
const FINE := 25000
const ESCAPE_BONUS := 10000.0
const FLIP_KINDS := ["palm", "rock", "lamp", "truck", "portal"]
const SCRAPE_DRAG := 9.0        # m/s^2 lost scraping a tunnel wall (D-127)
const NEAR_MISS_DX := 3.3
const NEAR_MISS_POINTS := 5000.0
## D-919: the chain. Each near miss, drift (of CHAIN_DRIFT points or more) and
## perfect start or shift is a link: the next one pays one time more, up to
## CHAIN_MAX times. CHAIN_TIME s without a link (a drift holds the clock) ends
## it, and so does a crash or a bust.
const CHAIN_MAX := 5
const CHAIN_TIME := 8.0
const CHAIN_DRIFT := 1000.0
## Backup (D-364): speeding past another camera during a chase calls one more
## police car, up to MAX_POLICE in the chase. Only the lead car (`police`)
## swerves in to ram. The second car pulls alongside on the other side, boxing
## the player in; the third tails TAIL_GAP behind. A backup car takes over as
## the lead when it gets LEAD_SWAP ahead of it.
const MAX_POLICE := 3
## D-372: police cars that touch each other collide: both lose speed (the one
## behind more) and are shoved apart.
const CLASH_SLOW_BEHIND := 0.6
const CLASH_SLOW_AHEAD := 0.85
const CLASH_SHOVE := 0.9         # m sideways, each
const TAIL_GAP := 9.0
const LEAD_SWAP := 6.0
## Roadblock (D-521, director): with MAX_POLICE cars after a player, the road
## is closed ROADBLOCK_AHEAD m ahead: a police car across each outer lane,
## lights on, and a wooden barrier across each middle lane, which breaks when
## driven through. Hitting a police car is a crash. One at a time, shared by
## both players; the next comes no sooner than ROADBLOCK_EVERY m further on.
## No traffic appears within ROADBLOCK_CLEAR m of it; traffic that reaches it
## pulls over to the kerb, hazards on, and stops.
const ROADBLOCK_AHEAD := 700.0
const ROADBLOCK_EVERY := 1500.0
const ROADBLOCK_CLEAR := 350.0
const ROADBLOCK_STOP := 170.0     # traffic this close to it (on its way there) pulls over
const ROADBLOCK_STOP_GAP := 35.0  # ... and stops this far short of it
const ROADBLOCK_PAST := 150.0     # it is cleared away once every player is this far past it
const ROADBLOCK_FAR := 1300.0     # ... or this far from it, either way
const BARRIER_W := 3.6            # m across the lane
const BARRIER_SLOW := 0.9         # speed kept driving through one
const BARRIER_SCORE := 3000.0
const ROADBLOCK_COPS := 2         # D-532 (director): police cars and barriers, in lanes drawn at random
const YIELD_AHEAD := 350.0      # m ahead of the police where traffic pulls over (D-163)
const YIELD_SLOW := 0.6         # speed traffic slows to while yielding
const SIDE_SLOW := 0.93         # speed kept on a side-swipe
const SIDE_BOUNCE := 8.4        # m/s sideways shove (D-503: +20 %, was 7.0)
## Side impacts make both cars turn away from each other a little (D-239):
## a yaw kick of SWAY rad that eases back at SWAY_BACK rad/s. `sway` is a turn
## about the vertical (+ = anticlockwise from above; nose to -x when driving on).
const SWAY := 0.3
const SWAY_BACK := 0.8
const TRUCK_LEN := 10.0
const TRUCK_W := 2.66
const TRUCK_SHARE := 0.25       # of spawns (D-099)
const MAX_TRUCKS := 4
const ONCOMING_SHARE := 0.4
const HIGHBEAM_RANGE := 170.0   # m ahead an oncoming driver starts flashing (D-105)
const HIGHBEAM_DX := 2.6        # lateral overlap that counts as "in my lane"
const START_S := 30.0           # leaves road behind the car for the chase camera
const START_LINE := 50.0

var track := Track.new()
var state := State.COUNTDOWN
var countdown := 3.0
var events: Array = []
var manual := false            # 4-button layout: shifter + brake (auto-detected or forced, D-189)
var pedal := false             # D-794: a gamepad on one screen: only the accelerator (R2) drives and revs
var shift_request := false     # 4-button shifter pressed: flip the gear on the next race step (MANUAL: up)
var down_request := false      # D-933: MANUAL: shift down on the next race step
var trans: int = Trans.LH      # D-933
var _perfect_wait := 0.0
var touch_shift := false       # D-840: the touch pad's A in the 2-button mode: flip the gear too
var autopilot := false         # attract demo + dev screenshots

var s := START_S
var x := 0.0
var v := 0.0
var lat_v := 0.0               # m/s sideways (+ = right), for the view's nose angle
var steer := 0.0               # -1..1 smoothed steering (for the view)
var throttle := 0.0
## Analog gamepad (D-252): stick steering (0 = use the flippers), and the
## accelerator once R2 has been used (< 0 = automatic throttle as before).
var steer_axis := 0.0
var gas_axis := -1.0
var braking := false
var auto_braking := false
var offroad := false
var drifting := false
var drift_dir := 0.0           # +1 = drifting left (nose left), -1 right
var drift_angle := 0.0         # degrees, signed like drift_dir
var drift_points := 0.0
var chain := 0                   # D-919: links so far
var chain_t := 0.0               # s left to add one
var _drift_entry := 0.0
var _drift_exit := 0.0
## D-846: the operator's AUTOMATIC DRIFTING: on, a drift goes on until the
## player steers the other way or brakes; off, it ends when the steering is let go.
var drift_hold := true
var _drift_sustained := true    # D-847: the bend or the steering is holding the drift's angle
var _drift_brake_ok := false    # D-846: the brake has been let go since the drift began (the press that flicked it in does not end it)
var drift_resume_t := 0.0     # D-430: >0 while a broken drift can still pick up its points
var boost_t := 0.0             # s of nitro boost left
var boosting := false          # boost_t > 0 this step
var pickups: Array = []        # nitro canisters on the road: {id, s, x}
var _next_pickup_s := 300.0      # the first canister sits on the start straight
var _next_id_pickups := 0        # canisters placed so far (the first goes in front, D-197)
var car := DEFAULT_CAR           # index into CARS (D-122)
var gear := Gear.LOW
var _launch_t := 0.0
var _rev_lock_l := false       # flipper held through GO (revving), not steering yet (D-131)
var _rev_lock_r := false
var freeze_time := false       # debug cheat (F in debug builds, D-118)
var perfect_t := 0.0           # s of perfect-shift pull left (D-116)
var rpm := 0.0                 # 0..1 (tachometer)
var shift_hold := 0.0          # s both flippers held (for the shift)
var _shift_lock := false       # shifted: release both before shifting again
var police: Dictionary = {}     # {s, x, v, state: chase|bust|leave, t} or empty (D-135)
var backup: Array = []          # D-364: the other police cars in the chase (each like `police`)
var busted_t := 0.0            # s left held by the police
var radar := 0.0               # 0..1 closeness of the next speed camera (0 = none in range)
var _trap_passed := -1.0       # s of the last camera judged
var in_tunnel := false         # D-127
var _scrape_t := 0.0
var grace_t := 0.0             # s of traffic immunity left after a crash (D-125)
var finished := false          # crossed the finish line (D-221)
var sway := 0.0                # D-239: the player's yaw kick from a side impact
var time_bonus := 0            # points for the seconds left at the finish
var spin_t := 0.0              # crash timer (spin-out or flip)
var flipping := false          # this crash is a roll-over (big obstacle)
var crash_anim := 0.0          # animation length of the current crash (s)
var crash_slide := false       # a rolled car sliding to a stop (D-106)
## D-317: rolling off a truck's back: the x it slides to, beside the truck, and
## which truck (traffic id; -1 = none).
var veer_x := 0.0
var veer_id := -1
const TRUCK_SHOVE := 8.0         # m/s a truck gains when rear-ended
## The car we hit (D-455): it's knocked too. A crash spins it part way round
## and slides it aside; it skids to a stop with its hazards on and stays there
## as a wreck (D-456). A bump just kicks it.
const HIT_DECEL := 28.0          # m/s^2 it skids to a stop at (under 2 s)
const HIT_YAW := 0.9             # rad it's spun round by a crash (more off-centre)
const HIT_SLIDE := 1.8           # m it's shoved aside
const HIT_PUSH := 0.45           # share of our closing speed a rear-ended car gains
const HIT_STRAIGHTEN := 0.6      # rad/s it straightens at as it drives off
const VEER_RATE := 14.0          # m/s the car moves aside while rolling off it
var flip_dir := 1.0            # +1 rolls to the right, -1 to the left
var flip_turns := 1            # full rolls in this roll-over (2 at 100+ mph, D-206)
var time_left := START_TIME
var next_checkpoint := CHECKPOINT_EVERY
var checkpoints := 0
var score := 0
var _score_f := 0.0
var traffic: Array = []        # {id, s, x, v, lane, hue, weave, last_ds, kind, len, w}
var _next_id := 0
var _rng := RandomNumberGenerator.new()
## The traffic's own random stream (D-483): the shared one unless
## randomize_traffic() gave it its own, so each race's traffic differs.
var _trng: RandomNumberGenerator = _rng
var over_t := 0.0
var done := false


## D-288: local 2-player (split screen). Each player's car state lives in
## PLAYER_FIELDS, swapped in by _use(i), so the 1-player code runs unchanged
## for whichever car is live. Shared: the track, traffic and the random stream.
const PLAYER_FIELDS := ["state", "countdown", "manual", "pedal", "shift_request", "down_request", "trans", "_perfect_wait", "touch_shift", "autopilot", "s", "x", "v",
	"lat_v", "steer", "throttle", "steer_axis", "gas_axis", "braking", "auto_braking", "offroad",
	"drifting", "drift_dir", "drift_angle", "drift_points", "chain", "chain_t", "_drift_entry", "_drift_exit", "_drift_brake_ok", "_drift_sustained", "drift_resume_t", "boost_t",
	"boosting", "pickups", "_next_pickup_s", "_next_id_pickups", "car", "gear", "_launch_t",
	"_rev_lock_l", "_rev_lock_r", "freeze_time", "perfect_t", "rpm", "shift_hold", "_shift_lock",
	"police", "backup", "busted_t", "radar", "_trap_passed", "in_tunnel", "_scrape_t", "grace_t", "finished",
	"sway", "time_bonus", "spin_t", "flipping", "crash_anim", "crash_slide", "flip_dir", "flip_turns", "veer_x", "veer_id",
	"time_left", "next_checkpoint", "checkpoints", "score", "_score_f", "over_t", "done"]
const P2_START_X := 1.9          # the two cars start side by side, either side of the line
const RIVAL_SIDE_BOUNCE := 7.2   # (D-503: +20 %, was 6.0) m/s sideways when the two players swipe each other
const WIN_WAIT := 8.0            # s the race goes on after the winner crosses the line
## D-501: 2P catch-up. The car behind gets more top speed and pull, growing
## with the gap from CATCH_FROM to CATCH_FULL metres. The leader is untouched.
const CATCH_FROM := 40.0
const CATCH_FULL := 300.0
const CATCH_TOP := 0.08          # + this share of top speed at the full gap
const CATCH_PULL := 0.25         # + this share of engine pull at the full gap
var two_player := false
var rivals := Rivals.new()       # D-921: solo races only (setup_rivals); none otherwise
var roadblock: Dictionary = {}   # D-521: {id, s, broken: [bool, bool]} or empty; shared by both players
var _roadblock_id := 0
var _roadblock_from := 0.0       # no new one before this distance
var tod_start := 0               # D-517: the stage of the day's cycle the race starts at (the views' skies)
var cur := 0                     # the player whose fields are live
var _pl := [{}, {}]
var event_player: Array = []     # 2P: the player each event of the last step belongs to
var winner := -1                 # 2P: the first player across the finish line
var race_over := false           # 2P: both done, or WIN_WAIT after the winner
var _win_t := 0.0
var _car_i := 0                  # D-364: the police car being updated (0 = the lead)
var _cars: Array = []            # D-364: every police car of the live player, during their update


## Starts a 2-player race: both cars on the grid side by side (cars[i] =
## each player's car), no clock (first to the end of the last stage wins).
func setup_two(seed_in: int, cars: Array) -> void:
	setup(seed_in)
	two_player = true
	for i in 2:
		var d := {}
		for f in PLAYER_FIELDS:
			var val = get(f)
			d[f] = val.duplicate(true) if (val is Array or val is Dictionary) else val
		d.car = int(cars[i])
		d.x = -P2_START_X if i == 0 else P2_START_X
		d.freeze_time = true
		d.time_left = 99.0
		_pl[i] = d
	cur = 0
	for f in PLAYER_FIELDS:
		set(f, _pl[0][f])


## Makes player i's car state the live one (2P).
func _use(i: int) -> void:
	if not two_player or i == cur:
		return
	for f in PLAYER_FIELDS:
		_pl[cur][f] = get(f)
	for f in PLAYER_FIELDS:
		set(f, _pl[i][f])
	cur = i


## A player's value of a car field, whichever is live.
func player_get(i: int, f: String) -> Variant:
	if not two_player or i == cur:
		return get(f)
	return _pl[i][f]


func player_set(i: int, f: String, val: Variant) -> void:
	if not two_player or i == cur:
		set(f, val)
	else:
		_pl[i][f] = val


## D-921: the five drivers ahead. After the player's car is set, before start_at_stage.
func setup_rivals(seed_in: int) -> void:
	rivals.setup(self, seed_in)


## Puts every player at stage n's start (2P: side by side).
func start_at_stage(n: int) -> void:
	for i in (2 if two_player else 1):
		_use(i)
		checkpoints = n - 1
		s = (n - 1) * CHECKPOINT_EVERY + 150.0
		next_checkpoint = n * CHECKPOINT_EVERY
	_use(0)
	if not rivals.cars.is_empty():
		rivals.skip_to(s)
	track.ensure(s + 1500.0)


## 2-player step: inputs[i] = [left, right, brake] for each player.
func step_two(dt: float, inputs: Array) -> void:
	events.clear()
	event_player.clear()
	for i in 2:
		_use(i)
		var c: Array = inputs[i]
		step(dt, c[0], c[1], false, c[2])
		while event_player.size() < events.size():
			event_player.append(i)
	_use(0)
	_rival_contact()
	# The winner (first across the line); the race ends once both are done,
	# or WIN_WAIT after the winner crossed.
	for i in 2:
		if winner < 0 and player_get(i, "finished"):
			winner = i
			events.append(["winner", i])
			event_player.append(-1)
	if winner >= 0 and not race_over:
		_win_t += dt
		if (player_get(0, "done") and player_get(1, "done")) or _win_t >= WIN_WAIT:
			race_over = true


## D-501: how much catch-up the live player gets, 0..1 (2P, the car behind).
func catch_up() -> float:
	if not two_player:
		return 0.0
	var gap := float(player_get(1 - cur, "s")) - s
	return clampf((gap - CATCH_FROM) / (CATCH_FULL - CATCH_FROM), 0.0, 1.0)


## The two players' cars touching (2P): a side-swipe pushes both apart and
## turns them away from each other; running into the other's back slows the
## one behind to the other's speed and nudges the one in front.
func _rival_contact() -> void:
	var s0: float = player_get(0, "s")
	var s1: float = player_get(1, "s")
	var x0: float = player_get(0, "x")
	var x1: float = player_get(1, "x")
	var ds := s1 - s0
	var dx := x1 - x0
	if absf(ds) >= CAR_LEN or absf(dx) >= CAR_W:
		return
	if float(player_get(0, "spin_t")) > 0.0 or float(player_get(1, "spin_t")) > 0.0:
		return
	var away := signf(dx) if absf(dx) > 0.01 else 1.0   # player 1 is pushed this way
	var along := (CAR_LEN - absf(ds)) / CAR_LEN
	var across := (CAR_W - absf(dx)) / CAR_W
	if across < along:
		# Side by side: both bounce apart.
		for i in 2:
			var dir := away if i == 1 else -away
			player_set(i, "lat_v", dir * RIVAL_SIDE_BOUNCE)
			player_set(i, "x", float(player_get(i, "x")) + dir * across * CAR_W * 0.5)
			player_set(i, "sway", -dir * SWAY)
			player_set(i, "v", float(player_get(i, "v")) * SIDE_SLOW)
			events.append(["bump", -2])
			event_player.append(i)
	else:
		# Nose to tail: the one behind slows to the other's speed.
		var back := 0 if ds > 0.0 else 1
		var front := 1 - back
		var vf: float = player_get(front, "v")
		player_set(back, "v", minf(float(player_get(back, "v")), vf * 0.95))
		player_set(front, "v", vf + 1.5)
		player_set(back, "s", float(player_get(front, "s")) - CAR_LEN)
		for i in [back, front]:
			events.append(["bump", -2])
			event_player.append(i)


func setup(seed_in: int = 7) -> void:
	_rng.seed = seed_in * 31 + 5
	track.avoid_every = CHECKPOINT_EVERY
	track.setup(seed_in)
	track.ensure(2000.0)


func lane_count() -> int:
	return Track.LANES.size()


func speed_kmh() -> int:
	return int(round(v * 3.6))


func speed_mph() -> int:
	return int(round(v * MPH))


func checkpoint_bonus() -> float:
	var extra := float(CARS[car].bonus)
	return maxf(BONUS_FLOOR + extra, CHECKPOINT_BONUS + extra - BONUS_DECAY * checkpoints) * time_scale()


## The starting clock for the chosen car (D-183).
func start_time() -> float:
	return (PURSUIT_TIME if pursuit else float(CARS[car].time)) * time_scale()


## left/right = flippers, brake = left magna save (4-button mode only). `_gas` is
## unused since D-189 (the throttle is automatic in both layouts).
func step(dt: float, left: bool, right: bool, _gas: bool = false, brake: bool = false) -> void:
	if not two_player:
		events.clear()   # (2P: step_two clears them once for both players)
	if autopilot:
		var ap := _autopilot()
		left = ap < -0.3
		right = ap > 0.3
		_autoshift()
	track.ensure(s + 1500.0)
	match state:
		State.COUNTDOWN:
			shift_request = false   # the shifter does nothing on the grid
			down_request = false
			touch_shift = false
			# Flippers rev the engine on the grid (D-112).
			var rev := (left or right) and not pedal   # D-794: the pedal alone revs
			# D-258: a gamepad's accelerator revs too, in proportion (so the
			# needle can be held in the start window with the trigger).
			var want := 1.0 if rev else maxf(gas_axis, 0.0)
			rpm = move_toward(rpm, want, dt * (REV_UP if want > rpm else REV_DOWN))
			throttle = want
			var before := ceili(countdown)
			countdown -= dt
			if ceili(countdown) < before and countdown > 0.0:
				events.append(["count", ceili(countdown)])
			if countdown <= 0.0:
				state = State.RACE
				events.append(["go"])
				# Flippers held for revving don't steer once the race starts:
				# each one is ignored until it is released (D-131).
				_rev_lock_l = left and not pedal
				_rev_lock_r = right and not pedal
				_launch_t = LAUNCH_LOCK
				# Perfect start (D-118): revs held in the perfect-shift band at GO
				# launch the car with a kick and extra pull.
				if rpm >= START_FROM and rpm < START_TO:
					v = START_KICK
					perfect_t = START_PULL_TIME
					events.append(["perfect_start", _link(PERFECT_POINTS)])
			_update_traffic(dt)
			return
		State.OVER:
			shift_request = false
			over_t += dt
			# Coasting out: a checkpoint reached on momentum puts the time back
			# and the race goes on (D-103). D-299 (director): no steering while
			# it slides to a stop (time up or past the finish), flippers or stick.
			var axis := steer_axis
			steer_axis = 0.0
			_drive(dt, false, false, false, false)
			steer_axis = axis
			_update_traffic(dt)
			rivals.update(dt)
			if pursuit:
				_update_speeder(dt)
			_collide_objects()
			if s >= next_checkpoint and not done and not finished and not pursuit:
				state = State.RACE
				over_t = 0.0
				_pass_checkpoint(true)
				return
			if v < 1.0 and over_t > 1.5:
				done = true
			return
	if not left:
		_rev_lock_l = false
	if not right:
		_rev_lock_r = false
	# Launch (D-137): for the first moment after GO no flipper steers, so
	# re-pressing one while chasing the perfect revs doesn't throw the car.
	if _launch_t > 0.0:
		_launch_t -= dt
		left = false
		right = false
	left = left and not _rev_lock_l
	right = right and not _rev_lock_r
	if not freeze_time and arrest.is_empty():   # (D-466: stopped while arresting)
		time_left -= dt
	if time_left <= 0.0:
		time_left = 0.0
		state = State.OVER
		_end_drift()
		events.append(["time_up"])
		return
	_perfect_wait = maxf(0.0, _perfect_wait - dt)
	if trans == Trans.MANUAL:   # D-933
		_sequential_input(dt, left and right)
	elif trans == Trans.AUTO:
		_autoshift()
	elif manual:
		# 4 buttons (D-189): the shifter button, not both flippers.
		if shift_request:
			shift(Gear.HIGH if gear == Gear.LOW else Gear.LOW)
	else:
		if touch_shift:   # D-840: a stick can't hold both sides
			shift(Gear.HIGH if gear == Gear.LOW else Gear.LOW)
		_shift_input(dt, left and right)
	shift_request = false
	down_request = false
	touch_shift = false
	if left and right:
		left = false
		right = false
	if not arrest.is_empty():
		_update_arrest(dt)   # D-466: the police car drives itself
	else:
		_drive(dt, left, right, true, brake)
	_update_boost(dt)
	_update_grace(dt)
	if chain > 0 and not drifting and drift_resume_t <= 0.0:   # D-919
		chain_t -= dt
		if chain_t <= 0.0:
			chain = 0
			chain_t = 0.0
	if pursuit:
		_update_speeder(dt)   # D-460: no speed cameras or police after us; we're the police
	else:
		_update_traps()
		_update_police(dt)
		_call_roadblock()
	_update_roadblock()
	_update_traffic(dt)
	rivals.update(dt)
	_update_pickups()
	_collide_objects()
	if s >= next_checkpoint:
		if pursuit:
			_pass_stage()
		else:
			_pass_checkpoint(false)
	_add_score(v * dt * 10.0)


## `saved` = reached on momentum after the clock had run out (D-103).
func _pass_checkpoint(saved: bool) -> void:
	checkpoints += 1
	if checkpoints >= FINISH_STAGE:
		_finish()
		return
	var bonus := checkpoint_bonus()
	time_left += bonus
	next_checkpoint += CHECKPOINT_EVERY
	_add_score(20000.0)
	events.append(["checkpoint", checkpoints, bonus, saved])


## A slow knock (D-223): speed lost and a little sideways bounce, no crash.
func _soft_bump(from_x: float) -> void:
	_end_drift()
	v *= SOFT_CRASH_SLOW
	lat_v = signf(x - from_x + 0.001) * 3.0
	events.append(["bump", -1])


## Across the finish line (D-221): the bonuses, then coasting out to a stop.
func _finish() -> void:
	if finished:
		return
	finished = true
	_end_drift()
	time_bonus = int(ceilf(time_left)) * TIME_BONUS_PER_S
	_add_score(FINISH_BONUS + time_bonus + rivals.finish())   # D-921: and the place's bonus
	state = State.OVER
	over_t = 0.0
	if boosting:
		boosting = false
		boost_t = 0.0
		events.append(["nitro_end"])
	events.append(["finish", time_bonus])


## D-919: how many times over the next link pays.
func chain_mult() -> int:
	return mini(1 + chain, CHAIN_MAX)


## A link of the chain worth `p`: pays it times the chain so far. Returns what it paid.
func _link(p: float) -> int:
	var paid := int(p) * chain_mult()
	_add_score(paid)
	chain += 1
	chain_t = CHAIN_TIME
	return paid


func _break_chain() -> void:
	if chain > 0:
		events.append(["chain_lost", chain_mult()])
	chain = 0
	chain_t = 0.0


func _add_score(p: float) -> void:
	_score_f = maxf(0.0, _score_f + p)
	score = int(_score_f)


# --- gears + nitro (D-103) -------------------------------------------------------------
func _shift_input(dt: float, both: bool) -> void:
	if not both:
		shift_hold = 0.0
		_shift_lock = false
		return
	shift_hold += dt
	if shift_hold >= SHIFT_HOLD and not _shift_lock:
		_shift_lock = true
		shift(Gear.HIGH if gear == Gear.LOW else Gear.LOW)


## D-933: MANUAL's two buttons: up and down. With 2+1 buttons LAUNCH is up and
## both flippers held are down.
func _sequential_input(dt: float, both: bool) -> void:
	if shift_request or touch_shift:
		shift(gear + 1)
	if down_request:
		shift(gear - 1)
	if manual or pedal or not both:
		shift_hold = 0.0
		_shift_lock = false
		return
	shift_hold += dt
	if shift_hold >= MANUAL_DOWN_HOLD and not _shift_lock:
		_shift_lock = true
		shift(gear - 1)


func gears() -> int:
	if trans != Trans.MANUAL:
		return 2
	return _ratios().size()


func _ratios() -> Array:
	return RATIOS_5 if not pursuit and car == 0 else RATIOS_6


func top_gear() -> int:
	return gears() - 1


## Is there a gear for the player to shift up to?
func can_upshift() -> bool:
	return trans != Trans.AUTO and gear < top_gear()


## The strong, grippy half of the box (L; MANUAL: the lower gears).
func is_low() -> bool:
	return gear < gears() / 2


## `force`: a crash drops to first whatever the speed.
func shift(g: int, force := false) -> void:
	g = clampi(g, 0, top_gear())
	if g == gear:
		return
	var up := g > gear
	if trans == Trans.MANUAL and not up and not force and v > top_speed() * MANUAL_TOP * float(_ratios()[g]) * MANUAL_OVERREV:
		events.append(["shift_refused"])
		return
	var perfect := up and trans != Trans.AUTO and state == State.RACE and spin_t <= 0.0 		and rpm >= PERFECT_FROM and rpm < PERFECT_TO and (trans != Trans.MANUAL or _perfect_wait <= 0.0)
	gear = g
	events.append(["shift", gear, up])
	if perfect:
		# Perfect shift (D-116): a kick of speed and a moment of extra pull.
		var share := MANUAL_PERFECT if trans == Trans.MANUAL else 1.0
		v += PERFECT_KICK * share
		perfect_t = PERFECT_TIME * share
		_perfect_wait = MANUAL_PERFECT_WAIT
		events.append(["perfect_shift", _link(PERFECT_POINTS * share)])


## Autopilot (attract demo): shift up near the redline, down when slow.
func _autoshift() -> void:
	if state != State.RACE:
		return
	if trans == Trans.MANUAL:
		if gear < top_gear() and rpm >= REDLINE:
			shift(gear + 1)
		elif gear > 0 and v < top_speed() * MANUAL_TOP * float(_ratios()[gear - 1]) * 0.75:
			shift(gear - 1)
		return
	if gear == Gear.LOW and rpm >= REDLINE:
		shift(Gear.HIGH)
	elif gear == Gear.HIGH and v < l_top() * 0.45:
		shift(Gear.LOW)


## The tachometer and the engine's note, 0..1. MANUAL's ratios are close, so
## there each gear runs from MANUAL_REV_DROP at the top of the gear below to 1
## at its own: a big drop at every upshift, with the speed left as it is (D-935).
func revs() -> float:
	var top := gear_top()
	if trans != Trans.MANUAL or gear == 0:
		return clampf(v / top, 0.0, 1.0)
	var from := top_speed() * MANUAL_TOP * float(_ratios()[gear - 1])
	if v < from:
		return clampf(v / from, 0.0, 1.0) * MANUAL_REV_DROP
	return lerpf(MANUAL_REV_DROP, 1.0, clampf((v - from) / (top - from), 0.0, 1.0))


func gear_top() -> float:
	if trans == Trans.MANUAL:
		return top_speed() * MANUAL_TOP * float(_ratios()[clampi(gear, 0, top_gear())])
	return l_top() if gear == Gear.LOW else top_speed()


## This car's top speed in H, in L, and with nitro (D-122).
func top_speed() -> float:
	return float(PURSUIT_CAR.top) if pursuit else float(CARS[car].top)


func l_top() -> float:
	return top_speed() * GEAR_L_TOP / MAX_SPEED


func nitro_speed() -> float:
	return top_speed() + NITRO_SPEED - MAX_SPEED


func grip() -> float:
	var g := float(PURSUIT_CAR.grip) if pursuit else float(CARS[car].grip)
	return g if trans == Trans.AUTO else g * SHIFT_GRIP


## D-936: the player who can shift has longer on the clock, for the slower bends.
func time_scale() -> float:
	if trans == Trans.AUTO:
		return 1.0
	return SHIFT_TIME_PURSUIT if pursuit else float(SHIFT_TIME[car])


## Engine pull at the current speed, as a multiple of ACCEL (before drag).
func gear_pull() -> float:
	if trans == Trans.MANUAL:
		var p := lerpf(MANUAL_PULL_FIRST, MANUAL_PULL_LAST, gear / float(top_gear()))
		return p if gear == 0 else p * lerpf(MANUAL_BOG, 1.0, clampf(v / gear_top() / 0.6, 0.0, 1.0))
	if gear == Gear.LOW:
		return GEAR_L_PULL
	return lerpf(GEAR_H_PULL_MIN, GEAR_H_PULL_MAX, clampf(rpm / 0.6, 0.0, 1.0))


# --- speed traps + police (D-135) -----------------------------------------------------
func _update_traps() -> void:
	var trap := track.next_trap(s - 2.0)
	radar = 0.0
	if trap.is_empty():
		return
	var d: float = trap.s - s
	if d < RADAR_RANGE:
		radar = clampf(1.0 - d / RADAR_RANGE, 0.0, 1.0)
	if d <= 0.0 and trap.s != _trap_passed:
		_trap_passed = trap.s
		var caught := v * MPH > TRAP_MPH   # D-156: over 100 mph on the speedometer
		events.append(["trap", caught])
		if caught and busted_t <= 0.0:
			if police.is_empty():
				call_police()
			elif police.state == "chase" and backup.size() < MAX_POLICE - 1:
				call_backup()   # D-364


## Calls a police car from behind (D-156; public for the --rc-police dev flag).
func call_police() -> void:
	police = {"s": s - POLICE_BEHIND, "x": x, "v": v, "state": "chase", "t": 0.0}
	events.append(["police_spawn"])


## One more police car joins the chase from behind (D-364).
func call_backup() -> void:
	backup.append({"s": s - POLICE_BEHIND, "x": x, "v": v, "state": "chase", "t": 0.0})
	events.append(["police_backup", backup.size() + 1])


# --- roadblock (D-521) ------------------------------------------------------------------
## Closes the road ahead of a player with MAX_POLICE cars in the chase.
func _call_roadblock() -> void:
	if not roadblock.is_empty() or state != State.RACE or police.is_empty() or police.state != "chase" \
			or backup.size() < MAX_POLICE - 1 or s + ROADBLOCK_AHEAD < _roadblock_from:
		return
	var at := s + ROADBLOCK_AHEAD
	var f := track.finish_s()
	for i in 8:
		var gate := roundf(at / CHECKPOINT_EVERY) * CHECKPOINT_EVERY
		if absf(at - gate) > 200.0 and not track.tunnel_between(at - 120.0, at + 120.0) \
				and track.near_overpass(at, 40.0) < 0.0 and absf(track.curvature(at)) < 1.0 / 250.0 \
				and (f <= 0.0 or at < f - Track.TOWN_BEFORE - 200.0):
			place_roadblock(at)
			return
		at += 70.0
	_roadblock_from = s + ROADBLOCK_AHEAD + 300.0   # no room for one here: try again further on


## Closes the road at `at` (public for the --rc-roadblock dev flag).
func place_roadblock(at: float) -> void:
	_roadblock_id += 1
	# D-532 (director): two police cars and two barriers, in random lanes.
	var lanes := []
	for ln in Track.LANES.size():
		lanes.insert(_rng.randi() % (lanes.size() + 1), ln)
	var cops := lanes.slice(0, ROADBLOCK_COPS)
	var barriers := lanes.slice(ROADBLOCK_COPS)
	cops.sort()
	barriers.sort()
	var broken := []
	broken.resize(barriers.size())
	broken.fill(false)
	roadblock = {"id": _roadblock_id, "s": at, "broken": broken, "cops": cops, "barriers": barriers}
	for k in range(traffic.size() - 1, -1, -1):   # nothing standing in it
		if absf(float(traffic[k].s) - at) < 60.0:
			traffic.remove_at(k)
	events.append(["roadblock", at])


## The live player against the roadblock, and its clearing away.
func _update_roadblock() -> void:
	if roadblock.is_empty():
		return
	var rs: float = roadblock.s
	var key := "ahead%d" % cur
	var reach := CAR_LEN * 0.5 + 0.6   # the car's nose at the line
	var was: float = roadblock.get(key, rs - s)
	var ahead := rs - s
	roadblock[key] = ahead
	if state == State.RACE and spin_t <= 0.0 and was > reach and ahead <= reach:
		var hit_cop := false
		for ln in roadblock.cops:
			var cx: float = Track.LANES[ln]
			if absf(x - cx) < (CAR_LEN + CAR_W) * 0.5:   # the police car stands across the lane
				hit_cop = true
				s = rs - reach - 0.4
				roadblock[key] = rs - s
				if v * MPH < SOFT_CRASH_MPH:
					_soft_bump(cx)
				else:
					_crash("car", cx - x)
				events.append(["roadblock_hit", cx])
				break
		if not hit_cop:
			for k in roadblock.barriers.size():
				var bx: float = Track.LANES[roadblock.barriers[k]]
				if not roadblock.broken[k] and absf(x - bx) < (BARRIER_W + CAR_W) * 0.5:
					roadblock.broken[k] = true
					v *= BARRIER_SLOW
					_add_score(BARRIER_SCORE)
					events.append(["barrier", k, bx])
	if two_player and cur == 0:
		return   # cleared on the last player's pass
	var gone := true
	var far := true
	for i in (2 if two_player else 1):
		var ps: float = player_get(i, "s")
		gone = gone and ps > rs + ROADBLOCK_PAST
		far = far and absf(ps - rs) > ROADBLOCK_FAR
	if gone or far:
		_roadblock_from = rs + ROADBLOCK_EVERY
		roadblock = {}


## Every police car around the live player: the lead first, then the backup.
func police_cars() -> Array:
	var out := []
	if not police.is_empty():
		out.append(police)
	out.append_array(backup)
	return out


## Whether a police car's light bar and siren are on (see `police_lights`).
static func car_lights(c: Dictionary) -> bool:
	return not c.is_empty() and (c.state == "chase" or (c.state == "bust" and not c.get("fined", false)))


## Steps every police car (D-364). Each runs the one-car code as `police` in
## turn; afterwards the car that matters most is made the lead.
func _update_police(dt: float) -> void:
	if backup.is_empty():
		_car_i = 0
		_cars = [police]
		_update_car(dt)
		return
	var lead := police
	_cars = [lead] + backup
	for k in _cars.size():
		_car_i = k
		police = _cars[k]
		_update_car(dt)
		_cars[k] = police   # {} once it has gone
	_car_i = 0
	_cars = _cars.filter(func(c: Dictionary) -> bool: return not c.is_empty())
	_police_clashes(dt)   # D-372
	# The lead: the car making the bust, else the chasing car furthest up the
	# road (a tail car must be LEAD_SWAP clear of the lead to take over).
	var best := 0
	for k in range(1, _cars.size()):
		var rk := _car_rank(_cars[k])
		var rb := _car_rank(_cars[best])
		if rk > rb or (rk == 2 and rb == 2 and float(_cars[k].s) > float(_cars[best].s) + LEAD_SWAP):
			best = k
	if best > 0:
		var c: Dictionary = _cars[best]
		_cars.remove_at(best)
		_cars.push_front(c)
		for k in range(1, _cars.size()):
			_cars[k].ram_t = 0.0
	police = _cars[0] if not _cars.is_empty() else {}
	backup = _cars.slice(1)


func _car_rank(c: Dictionary) -> int:
	if c.state == "bust":
		return 1 if c.get("wing", false) else 3
	return 2 if c.state == "chase" else 0


func _others_chasing() -> bool:
	for c in _cars:
		if not is_same(c, police) and not c.is_empty() and c.state == "chase":
			return true
	return false


func _update_car(dt: float) -> void:
	if police.is_empty():
		return
	police.t += dt
	var ds: float = police.s - s            # < 0 behind us
	match police.state:
		"chase":
			# Position-keeping (D-137): it closes in, then sits alongside a
			# little behind, matching the player, and swerves in to slam it.
			var side: float = police.get("side", 1.0 if x < 0.0 else -1.0)
			police.side = side
			police.ram_t = float(police.get("ram_t", 0.0))
			var want_ds := -1.0
			var want_x := x + side * 2.8
			if _car_i == 1:
				# D-364: the second car flanks the player on the side the lead
				# isn't on, and doesn't swerve in. To change sides it drops
				# back and crosses behind the player.
				var lead: Dictionary = _cars[0]
				if lead.get("state", "") == "chase" and lead.has("side"):
					side = -float(lead.side)
				police.side = side
				want_x = x + side * 2.8
				if (float(police.x) - x) * side < CAR_W:
					want_ds = minf(want_ds, -(CAR_LEN + 3.0))
				police.ram_t = 0.0
			elif _car_i > 1:
				# D-364: any further car tails the player, in line behind.
				want_ds = -TAIL_GAP * (_car_i - 1)
				want_x = x
				police.ram_t = 0.0
			elif ds < -12.0:
				want_x = x                       # chase down the player's line
				police.ram_t = 0.0
			else:
				police.ram_t += dt
				if police.ram_t > RAM_WINDUP:
					want_x = x + side * 0.4      # slam
					if police.ram_t > RAM_WINDUP + 0.6:
						police.ram_t = 0.0       # missed: line up again
						police.side = -side if absf(x) > 4.0 and signf(x) == side else side
			if ds > -CAUGHT_GAP or police.t > CATCH_UP_MAX:
				police.caught = true
			var catching := not bool(police.get("caught", false))
			# D-443: dropping back while the escape count runs.
			var tiring := lerpf(1.0, ESCAPE_SLOW, clampf(float(police.get("lose_t", 0.0)) / ESCAPE_TIME, 0.0, 1.0))
			_police_follow(dt, want_ds, CHASE_CLOSE, 40.0, 15.0, (POLICE_CATCH_TOP if catching else POLICE_TOP) * tiring)
			police.x = move_toward(police.x, want_x, (9.0 if police.ram_t > RAM_WINDUP else 5.0) * dt)
			police.hit_cd = maxf(0.0, float(police.get("hit_cd", 0.0)) - dt)
			# The rams only count close together (D-198): a pause, or getting
			# well ahead of it, starts the count again.
			if int(police.get("hits", 0)) > 0 and (police.t - float(police.get("last_hit_t", 0.0)) > HIT_STREAK 					or ds < -HIT_RESET_GAP):
				police.hits = 0
				events.append(["police_hits_reset"])
			if spin_t <= 0.0 and grace_t <= 0.0 and police.hit_cd <= 0.0 and absf(ds) < CAR_LEN * 0.9 					and absf(police.x - x) < CAR_W * 0.95:
				# D-364: it's the player's bump, which slows the police car, when
				# we run into it from behind (D-198), when it's a backup car
				# (they tail, they don't ram), or when we steer into the lead
				# car's side while it isn't swerving in.
				var steered_in: bool = (float(police.x) - x) * lat_v > 0.0 and absf(lat_v) > BUMP_LAT 						and float(police.ram_t) <= RAM_WINDUP
				if ds > CAR_LEN * 0.3 or _car_i > 0 or steered_in:
					_hit_police()
				else:
					# D-523: its ram slows it too; as much as our bump if we steered into it.
					_police_hit((float(police.x) - x) * lat_v > 0.0 and absf(lat_v) > BUMP_LAT)
			var close := ds > -BUST_NEAR
			if close and (spin_t > 0.0 or v < BUST_SPEED):
				_bust()
			else:
				# Losing it (D-200). D-443: also while still catching up (was only
				# once it had caught up, D-203), after ESCAPE_GRACE s.
				police.lose_t = float(police.get("lose_t", 0.0)) + dt if ds < -ESCAPE_GAP and (not catching or police.t >= ESCAPE_GRACE) else 0.0
			if police.state == "chase" and float(police.get("lose_t", 0.0)) >= ESCAPE_TIME:
				police.state = "giveup"   # D-145: falls back, lights off
				if not _others_chasing():   # D-364: escaped once every car is lost
					_add_score(ESCAPE_BONUS)
					events.append(["police_escape"])
		"bust" when police.get("wing", false):
			# D-364: another car is making the bust. This one stops in line
			# behind the player, lights on until the fine, then drives off too.
			_police_follow(dt, -(4.0 + 6.5 * maxi(_car_i, 1)), 30.0, 90.0, 18.0)
			if ds < 0.0 and ds > -(CAR_LEN + 1.5) and absf(float(police.x) - x) < CAR_W:
				police.v = minf(float(police.v), v)   # never through the stopped player
			police.x = move_toward(police.x, x, 7.0 * dt)
			for c in _cars:
				if not c.is_empty() and c.state != "chase" and not c.get("wing", false) and c.get("fined", false):
					police.fined = true
			var buster := false
			for c in _cars:
				if not c.is_empty() and c.state == "bust" and not c.get("wing", false):
					buster = true
			if not buster and busted_t <= 0.0 and spin_t <= 0.0:
				police.fined = true
				police.state = "leave"
		"bust":
			# Hurry up beside the stopped player, swing across and park there
			# (D-139). The player is held until it has stood parked PARK_HOLD s.
			# D-161: drive round the player and stop across the lane in front,
			# blocking the way. It passes alongside, then cuts in ahead.
			_police_follow(dt, BLOCK_AHEAD, 30.0, 90.0, 18.0)
			var round_side := 3.4 if x < 0.0 else -3.4
			var tx := x + round_side if ds < BLOCK_AHEAD - 2.0 else x
			police.x = move_toward(police.x, tx, 7.0 * dt)
			var parked := absf(ds - BLOCK_AHEAD) < 2.0 and absf(police.v) < 2.0
			police.park_t = float(police.get("park_t", 0.0)) + (dt if parked else 0.0)
			if police.park_t < PARK_HOLD:
				busted_t = maxf(busted_t, 0.05)
			elif not police.get("fined", false):
				# D-230: the fine comes once it's parked; then the lights go off,
				# and it sits dark a moment before it drives away.
				_fine()
				busted_t = maxf(busted_t, LIGHTS_OFF_WAIT)
			elif busted_t <= 0.0 and spin_t <= 0.0 and police.park_t >= PARK_HOLD + LIGHTS_OFF_WAIT:
				police.state = "leave"
		"giveup":
			_check_hit_police(ds, dt)
			# Escaped (D-145): it eases off and drops behind, out of the race.
			police.v = move_toward(police.v, v * 0.5, 14.0 * dt)
			if ds < -300.0:
				police = {}
				return
		"leave":
			_check_hit_police(ds, dt)
			# Drive off ahead (D-139): it overtakes and disappears up the road.
			police.v = move_toward(police.v, maxf(v + 25.0, 40.0), 18.0 * dt)
			police.x = move_toward(police.x, 0.0 if absf(x) > 3.0 else (3.7 if x < 0.0 else -3.7), 3.0 * dt)
			if ds > 350.0 or ds < -350.0:
				police = {}
				return
	if police.state != "bust":
		_police_obstacles(dt)
	police.sway = move_toward(float(police.get("sway", 0.0)), 0.0, SWAY_BACK * dt)   # D-239
	police.s += police.v * dt


## Whether its light bar and siren are on (D-145): only while it's chasing you.
func police_lights() -> bool:
	# On while chasing and through the bust, off once you're fined (D-147,
	# D-230), and after it gives up or drives off.
	return car_lights(police)


## Speed control towards a spot `want_ds` metres from the player (negative =
## behind): match the player, plus a correction capped at `close` m/s ahead
## and 15 m/s back. Police can't get stuck far ahead or overshoot.
func _police_follow(dt: float, want_ds: float, close: float, rate: float = 40.0, back: float = 15.0, top_k: float = POLICE_TOP) -> void:
	var ds: float = police.s - s
	var target := v + clampf((want_ds - ds) * 1.6, -back, close)
	# Its top speed (D-142): a bit over the player car's own, below nitro, so
	# a nitro burst gets away.
	target = minf(target, top_speed() * top_k)
	target = maxf(target, -back)
	var stun := float(police.get("stun_t", 0.0))
	if stun > 0.0:   # D-520
		police.stun_t = stun - dt
		if police.state == "chase" and target > float(police.v):
			rate = STUN_ACCEL
	police.v = move_toward(police.v, target, rate * dt)


## D-372: police cars collide with each other (while moving: not during the
## bust's parking). Both slow down, the one behind more, and they are shoved
## apart sideways. (Supersedes D-364's holding back.)
func _police_clashes(dt: float) -> void:
	for c in _cars:
		c.clash_cd = maxf(0.0, float(c.get("clash_cd", 0.0)) - dt)
	for i in _cars.size():
		for j in range(i + 1, _cars.size()):
			var a: Dictionary = _cars[i]
			var b: Dictionary = _cars[j]
			if a.state == "bust" or b.state == "bust" or float(a.clash_cd) > 0.0 or float(b.clash_cd) > 0.0:
				continue
			var ds: float = float(a.s) - float(b.s)
			var dx: float = float(a.x) - float(b.x)
			if absf(ds) >= CAR_LEN * 0.9 or absf(dx) >= CAR_W * 0.95:
				continue
			var front: Dictionary = a if ds >= 0.0 else b
			var back: Dictionary = b if ds >= 0.0 else a
			var slower: float = minf(float(front.v), float(back.v))
			back.v = slower * CLASH_SLOW_BEHIND
			front.v = float(front.v) * CLASH_SLOW_AHEAD
			var away := signf(dx) if absf(dx) > 0.05 else 1.0
			a.x = float(a.x) + away * CLASH_SHOVE
			b.x = float(b.x) - away * CLASH_SHOVE
			a.sway = away * SWAY * 0.7
			b.sway = -away * SWAY * 0.7
			a.clash_cd = 0.8
			b.clash_cd = 0.8
			a.ram_t = 0.0
			b.ram_t = 0.0
			events.append(["police_clash", (float(a.s) + float(b.s)) * 0.5, (float(a.x) + float(b.x)) * 0.5, slower])


## Running into a police car that isn't ramming us (D-198).
func _check_hit_police(ds: float, dt: float) -> void:
	police.hit_cd = maxf(0.0, float(police.get("hit_cd", 0.0)) - dt)
	if police.hit_cd <= 0.0 and spin_t <= 0.0 and absf(ds) < CAR_LEN * 0.9 and absf(float(police.x) - x) < CAR_W * 0.95:
		_hit_police()


## The player runs into the police car (D-198): it loses most of its speed and
## is shoved aside; the player loses a little.
func _hit_police() -> void:
	police.hit_cd = 0.8
	police.v = minf(float(police.v), v) * RAMMED_SLOW
	police.stun_t = STUN_TIME   # D-520
	var away := signf(float(police.x) - x) if absf(float(police.x) - x) > 0.05 else 1.0
	police.x = float(police.x) + away * 1.68   # D-504: +20 % (was 1.4)
	v *= RAMMER_SLOW
	lat_v = -away * HIT_BOUNCE * 0.5
	police.sway = -away * SWAY    # D-239: both turn away
	sway = away * SWAY * 0.7
	_end_drift()
	events.append(["police_bumped"])


## The police car slams into the player (D-142): both bounce apart and the
## player loses speed; the third hit spins the player out (then it's a bust).
func _police_hit(met: bool = false) -> void:
	police.hits = int(police.get("hits", 0)) + 1
	police.last_hit_t = police.t
	police.hit_cd = 0.8
	police.ram_t = 0.0
	var away := signf(x - float(police.x)) if absf(x - float(police.x)) > 0.05 else -float(police.side)
	if police.hits >= POLICE_HITS:
		_crash("car", police.x - x)
	else:
		v *= HIT_SLOW
		lat_v = away * HIT_BOUNCE
		police.x = float(police.x) - away * 1.44   # D-504: +20 % (was 1.2)
		sway = -away * SWAY            # D-239: both turn away
		police.sway = away * SWAY * 0.7
		police.v = minf(float(police.v), v) * (RAMMED_SLOW if met else RAM_SELF_SLOW)   # D-523 (was 4 m/s less than us)
		police.stun_t = STUN_TIME if met else STUN_TIME_RAM
		_end_drift()
	events.append(["police_ram", police.hits])


## Police vs. traffic and tunnel walls (D-142): they slow and shove it too.
func _police_obstacles(dt: float) -> void:
	for t in traffic:
		var tl: float = t.get("len", CAR_LEN)
		var tw: float = t.get("w", CAR_W)
		if absf(float(t.s) - float(police.s)) < (CAR_LEN + tl) * 0.5 				and absf(float(t.x) - float(police.x)) < (CAR_W + tw) * 0.5 				and float(police.get("bump_cd", 0.0)) <= 0.0:
			police.v = float(police.v) * POLICE_BUMP_SLOW
			police.stun_t = maxf(float(police.get("stun_t", 0.0)), STUN_TIME_TRAFFIC)   # D-520
			police.x = float(police.x) + signf(float(police.x) - float(t.x) + 0.01) * 1.5
			police.bump_cd = 0.5
			events.append(["police_bump"])
	police.bump_cd = maxf(0.0, float(police.get("bump_cd", 0.0)) - dt)
	if track.in_tunnel(float(police.s)):
		var lim := Track.TUNNEL_HALF - CAR_W * 0.5
		if absf(float(police.x)) > lim:
			police.x = signf(float(police.x)) * lim
			police.v = maxf(0.0, float(police.v) - SCRAPE_DRAG * 1.5 * dt)


func _bust() -> void:
	police.state = "bust"
	for c in _cars:   # D-364: the other cars stop behind
		if not c.is_empty() and not is_same(c, police) and c.state == "chase":
			c.state = "bust"
			c.wing = true
	police.swing = -1.0 if x < 0.0 else 1.0   # which way it turns across the lane (D-161)
	busted_t = BUST_TIME + maxf(spin_t, 0.0)
	_end_drift()
	_break_chain()
	if boosting:
		boosting = false
		boost_t = 0.0
		events.append(["nitro_end"])
	events.append(["bust_start"])


## The fine (D-230: once the police car has parked, not as the bust starts).
func _fine() -> void:
	police.fined = true
	var fine := mini(FINE, score)
	_score_f -= fine
	score = int(_score_f)
	events.append(["busted", fine])


func _update_grace(dt: float) -> void:
	grace_t = maxf(0.0, grace_t - dt)


func _update_boost(dt: float) -> void:
	if boost_t <= 0.0:
		return
	boost_t -= dt
	if boost_t <= 0.0:
		boost_t = 0.0
		boosting = false
		events.append(["nitro_end"])


func _update_pickups() -> void:
	while _next_pickup_s < s + 900.0:
		var lane := _rng.randi_range(0, Track.LANES.size() - 1)
		# D-197: the race's first canister sits right in the player's path (the
		# start line's centre), so new players pick it up and find out what it does.
		var px: float = 0.0 if _next_id_pickups == 0 else Track.LANES[lane]
		_next_id_pickups += 1
		pickups.append({"id": _next_id, "s": _next_pickup_s, "x": px})
		_next_id += 1
		_next_pickup_s += _rng.randf_range(PICKUP_GAP_MIN, PICKUP_GAP_MAX)
	for i in range(pickups.size() - 1, -1, -1):
		var p: Dictionary = pickups[i]
		var ds: float = p.s - s
		if ds < -10.0:
			pickups.remove_at(i)
		elif absf(ds) < PICKUP_DS and absf(p.x - x) < PICKUP_DX and spin_t <= 0.0:
			pickups.remove_at(i)
			boost_t = NITRO_TIME
			if not boosting:
				boosting = true
				events.append(["nitro", p.id])
			else:
				events.append(["nitro_refill", p.id])


func _drive(dt: float, left: bool, right: bool, gas: bool, brake: bool) -> void:
	sway = move_toward(sway, 0.0, SWAY_BACK * dt)   # D-239
	var want := (1.0 if right else 0.0) - (1.0 if left else 0.0)
	if steer_axis != 0.0:
		want = clampf(steer_axis, -1.0, 1.0)   # proportional (D-252)
	if busted_t > 0.0:
		busted_t -= dt
		want = 0.0
		v = move_toward(v, 0.0, BRAKE * 1.5 * dt)
	if spin_t > 0.0:
		# After the roll, the car slides on until it stops; the stop timer
		# only runs once it has (D-106).
		crash_slide = flipping and spin_t <= CRASH_STOP and v > 0.5
		if not crash_slide:
			spin_t = maxf(spin_t - dt, 0.0)
			if spin_t <= 0.0:
				grace_t = CRASH_GRACE   # back on the move: traffic can't hit us yet
			crash_slide = flipping and spin_t > 0.0 and spin_t <= CRASH_STOP and v > 0.5
		want = 0.0
		if veer_id >= 0:   # D-317: off the truck's back, beside it
			x = move_toward(x, veer_x, VEER_RATE * dt)
			var tr_t: Dictionary = {}
			for t in traffic:
				if int(t.id) == veer_id:
					tr_t = t
					break
			if tr_t.is_empty() or absf(x - veer_x) < 0.05:
				veer_id = -1
			elif absf(x - float(tr_t.x)) < (float(tr_t.get("w", CAR_W)) + CAR_W) * 0.5:
				# Not clear yet: stay behind its tail.
				var tail: float = float(tr_t.s) - (CAR_LEN + float(tr_t.get("len", CAR_LEN))) * 0.5 - 0.2
				if s > tail:
					s = tail
				v = minf(v, maxf(float(tr_t.v), 0.0))
		if stalled():
			v = 0.0
			# A crash that ends off the road is put back on it (D-114): during the
			# stop the car slides over to the outer lane, arriving as it ends.
			var on_road := clampf(x, -RECOVER_X, RECOVER_X)
			if x != on_road:
				x = move_toward(x, on_road, absf(x - on_road) * dt / maxf(spin_t, dt))
	steer = move_toward(steer, want, dt * 6.0)
	var c := track.curvature(s)
	var push := c * v * v * CENTRIFUGAL           # to the outside: +x on a left curve
	# Gears change the handling (D-120): H slides wide in bends, L grips, so
	# downshifting is how you hold the inside line.
	push *= (L_PUSH if is_low() else H_SLIDE) / grip()
	# Sideways speed grows with forward speed (D-119): slow cars barely move
	# across the road; full authority from STEER_FULL_V.
	var authority := clampf(v / STEER_FULL_V, 0.0, 1.0) * STEER * (L_GRIP if is_low() else 1.0) * grip()
	_update_drift(dt, want, c, brake)
	var band := catch_up()   # D-501
	var vmax := (nitro_speed() if boosting else gear_top()) * (1.0 + CATCH_TOP * band)
	rpm = revs()
	var pull := gear_pull() * (1.0 + CATCH_PULL * band)
	# Throttle and brakes
	var curve := MANUAL_CURVE if trans == Trans.MANUAL else 2.0
	var accel := 0.0
	auto_braking = false
	if state == State.OVER or spin_t > 0.0 or busted_t > 0.0:
		throttle = 0.0
		braking = false
		accel = -((FINISH_DECEL if finished else COAST_OVER) if state == State.OVER else ((FLIP_SLIDE_DECEL if crash_slide else FLIP_ROLL_DECEL) if flipping else COAST_DRAG * 3.0))
	elif manual:
		# 4 buttons (D-189): automatic throttle, the player's own brake (no auto-brake).
		# D-252: a gamepad's R2 is the accelerator (proportional) once used.
		var g := 1.0 if gas_axis < 0.0 else gas_axis
		throttle = 0.0 if brake else g
		braking = brake
		accel = -BRAKE if brake else ACCEL * pull * g * (1.0 - pow(minf(v / vmax, 1.2), curve))
		if not brake and g < 0.05:
			accel = -COAST_DRAG
	else:
		throttle = 1.0
		braking = false
		accel = ACCEL * pull * (1.0 - pow(minf(v / vmax, 1.2), curve))
		# Auto-brake: a corner would throw the car off and it isn't drifting.
		if not drifting and absf(push) > authority * 0.95 and push * x > 0.0 and absf(x) > Track.ROAD_HALF * 0.35:
			auto_braking = true
			braking = true
			throttle = 0.0
			accel = -BRAKE * 0.8
	if perfect_t > 0.0:
		perfect_t = maxf(0.0, perfect_t - dt)
		if spin_t <= 0.0 and state == State.RACE:
			accel += ACCEL * PERFECT_PULL
	if boosting and spin_t <= 0.0:
		accel = maxf(accel, ACCEL * 1.8 * (1.0 - v / nitro_speed()))
	if drifting:
		accel -= DRIFT_DRAG
	if v > vmax and not (state == State.OVER or spin_t > 0.0):
		accel = minf(accel, -6.0)
	offroad = absf(x) > Track.ROAD_HALF + Track.RUMBLE
	if offroad and v > OFFROAD_SPEED:
		accel = minf(accel, -OFFROAD_DRAG)
	# Gravity on hills: a little slower uphill, faster downhill.
	accel -= track.slope(s) * 9.8 * 0.5
	v = maxf(0.0, v + accel * dt)
	if stalled():
		v = 0.0
	# Lateral motion
	var lat := want * authority
	if drifting:
		lat = want * authority * DRIFT_STEER + push * DRIFT_GRIP
	else:
		lat += push
	if spin_t > 0.0:
		lat = push * 0.5
	# Sideways speed eases towards its target instead of jumping (D-124), so
	# the car steers into a lane change rather than skating across.
	lat_v = move_toward(lat_v, lat, dt * (LAT_RESPONSE * (1.6 if drifting else 1.0)))
	if spin_t > 0.0:
		lat_v = lat
	x = clampf(x + lat_v * dt, -WALL, WALL)
	var was_in := track.in_tunnel(s)
	s += v * dt
	_tunnel_walls(dt, was_in)


func _update_drift(dt: float, want: float, c: float, brake: bool) -> void:
	var into := want != 0.0 and want * c < 0.0     # steering towards the inside
	if not drifting:
		# D-430: a drift that broke keeps its points for DRIFT_RESUME s; they're
		# banked once that runs out without a new drift.
		if drift_resume_t > 0.0:
			drift_resume_t -= dt
			if drift_resume_t <= 0.0:
				_end_drift()
		var can := v > DRIFT_MIN_SPEED and spin_t <= 0.0 and state == State.RACE
		if can and into and absf(c) > DRIFT_MIN_CURV:
			_drift_entry += dt
		else:
			_drift_entry = 0.0
		var flick := manual and brake and want != 0.0 and v > DRIFT_MIN_SPEED * 0.85
		if can and (_drift_entry >= DRIFT_ENTRY_HOLD or flick):
			drifting = true
			drift_dir = -want                      # left steer = nose left = +1
			if drift_resume_t <= 0.0:
				drift_points = 0.0                 # a new drift (else the broken one goes on)
			drift_resume_t = 0.0
			_drift_exit = 0.0
			_drift_brake_ok = not brake
			_drift_sustained = true
			events.append(["drift_start", drift_dir])
	else:
		var out := false
		if drift_hold:
			# D-846: a drift goes on by itself, the steering let go or not. It ends
			# when the player steers the other way (for DRIFT_COUNTER_HOLD s) or
			# presses the brake (a new press: not the one that flicked it in).
			if want * drift_dir > DRIFT_COUNTER:
				_drift_exit += dt
			else:
				_drift_exit = 0.0
			if not brake:
				_drift_brake_ok = true
			out = _drift_exit >= DRIFT_COUNTER_HOLD or (brake and _drift_brake_ok)
			# D-847: the bend it is in, or the steering held into it, keeps the
			# car at its angle. Without either (the road has straightened, or
			# bends the other way) the car comes round to the road, and once its
			# angle is low the drift is over.
			_drift_sustained = drift_dir * c > DRIFT_MIN_CURV * 0.5 or want * drift_dir < -DRIFT_COUNTER
			out = out or (not _drift_sustained and absf(drift_angle) <= DRIFT_LOW_ANGLE)
		else:
			# D-430: it lasts while the steering is held into it; let go
			# (DRIFT_EXIT_HOLD s, half that steering the other way), the car straightens.
			if want == -drift_dir:
				_drift_exit = 0.0
			else:
				_drift_exit += dt * (2.0 if want == drift_dir else 1.0)
			out = _drift_exit >= DRIFT_EXIT_HOLD
		if v < DRIFT_MIN_SPEED * 0.6 or spin_t > 0.0 or state != State.RACE:
			_end_drift()
		elif out:
			# Out of it: the car grips again, but the points wait (D-430).
			drifting = false
			drift_resume_t = DRIFT_RESUME
		else:
			drift_points += v * dt * 25.0
	var target := drift_dir * DRIFT_ANGLE if drifting else 0.0
	var turn := 120.0 if drifting else 90.0
	if drifting and drift_hold and not _drift_sustained:   # D-847: coming round to the road
		target = 0.0
		turn = DRIFT_UNWIND
	drift_angle = move_toward(drift_angle, target, dt * turn)


## Tunnel walls stand on the road's edges (D-127). Driving in off the road hits
## the portal; inside, the car is held between the walls and scrapes along them.
func _tunnel_walls(dt: float, was_in: bool) -> void:
	in_tunnel = track.in_tunnel(s)
	var limit := Track.TUNNEL_HALF - CAR_W * 0.5
	if not in_tunnel:
		# Town (D-216): the sidewalk barrier holds the car the same way, but it
		# is always there, so there's no portal to hit.
		var wall := track.side_wall(s)
		if wall <= 0.0:
			return
		limit = wall - CAR_W * 0.5
	elif not was_in and absf(x) > limit + 0.8 and spin_t <= 0.0 and state == State.RACE:
		_crash("portal", -x)   # rolls away from... the wall it hit
	if absf(x) > limit:
		var side := signf(x)
		x = side * limit
		if lat_v * side > 0.0:
			lat_v = -lat_v * 0.3
		if v > 8.0 and spin_t <= 0.0:
			v = maxf(0.0, v - SCRAPE_DRAG * dt)
			_scrape_t -= dt
			if _scrape_t <= 0.0:
				_scrape_t = 0.25
				events.append(["scrape", side])


## Banks the drift's points (also a broken drift still waiting, D-430).
func _end_drift() -> void:
	if not drifting and drift_resume_t <= 0.0 and drift_points <= 0.0:
		return
	drifting = false
	drift_resume_t = 0.0
	var pts := int(drift_points / 10.0) * 10
	if pts >= CHAIN_DRIFT:
		pts = _link(pts)
	else:
		pts *= chain_mult()
		_add_score(pts)
	events.append(["drift_end", pts])
	drift_points = 0.0


## 0..1 through the current crash animation (1 while stopped after it).
func crash_progress() -> float:
	if spin_t <= 0.0 or crash_anim <= 0.0:
		return 1.0
	return clampf(1.0 - (spin_t - CRASH_STOP) / crash_anim, 0.0, 1.0)


## Stopped dead at the end of a crash.
func stalled() -> bool:
	return spin_t > 0.0 and spin_t <= CRASH_STOP and not crash_slide


## `slide` = false for head-on hits: the car stops there instead of tumbling on.
func _crash(kind: String, side: float = 0.0, slide: bool = true) -> void:
	_end_drift()
	_break_chain()
	veer_id = -1   # (set again by a truck rear-end, D-317)
	flipping = kind in FLIP_KINDS
	# Rolls away from the obstacle: one on the right (+side) rolls it left.
	flip_dir = -signf(side) if side != 0.0 else 1.0
	flip_turns = 2 if flipping and v * MPH >= DOUBLE_FLIP_MPH else 1
	crash_anim = (DOUBLE_FLIP_TIME if flip_turns == 2 else FLIP_TIME) if flipping else SPIN_TIME
	spin_t = crash_anim + CRASH_STOP
	v = minf(v, (FLIP_SPEED if slide else 6.0) if flipping else 14.0)
	crash_slide = false
	shift(Gear.LOW, true)   # a crash drops to low (first) gear by itself (D-112)
	if boosting:
		boosting = false
		boost_t = 0.0
		events.append(["nitro_end"])
	if pursuit:   # D-531 (director): the police car pays for its crashes
		_add_score(-CRASH_PENALTY)
	events.append(["crash", kind])


func _collide_objects() -> void:
	if spin_t > 0.0:
		return
	for o in track.objects_between(s - 2.0, s + 2.5):
		if o.r <= 0.0:
			continue
		if absf(x - o.x) < o.r + CAR_W * 0.5:
			if v * MPH < SOFT_CRASH_MPH:
				_soft_bump(o.x)
				x = o.x - signf(o.x - x + 0.001) * (o.r + CAR_W * 0.5 + 0.25)
				return
			_crash(o.kind, o.x - x)
			x = move_toward(x, 0.0, 2.5)  # bounce back towards the road
			return


# --- traffic -------------------------------------------------------------------------
## Right-hand traffic (D-099): the two right lanes (x > 0) drive our way and are
## caught up from behind; the two left lanes are oncoming (dir -1, v < 0).
## Trucks are long and slow and count as a big obstacle (a hit rolls the car).
func traffic_target() -> int:
	return mini(7 + checkpoints, 11)   # D-223: gentler (was min(7 + 2n, 16), D-101)


func _update_traffic(dt: float) -> void:
	# D-288: in 2P the traffic moves once (on player 1's pass), reacting to
	# both players; each player's pass handles that player's contacts.
	var move := not two_player or cur == 0
	var pv := _players_view()
	var lk := "last_ds" if cur == 0 else "last_ds1"
	for i in range(traffic.size() - 1, -1, -1):
		var t: Dictionary = traffic[i]
		var prev_ds: float = t.get(lk, t.s - s)
		var tlen: float = t.get("len", CAR_LEN)
		var tw: float = t.get("w", CAR_W)
		if move:
			_move_traffic(t, dt, pv)
		var ds: float = t.s - s
		t[lk] = ds
		# Oncoming drivers flash their high beams (and honk once) at a car
		# coming at them in their lane (D-105).
		var fl: bool = state == State.RACE and t.v < 0.0 and ds > 8.0 and ds < HIGHBEAM_RANGE 			and absf(t.x - x) < HIGHBEAM_DX
		t.flash = fl or (cur == 1 and bool(t.get("flash", false)))
		var fk := "flashed" if cur == 0 else "flashed1"
		if fl and not t.get(fk, false):
			t[fk] = true
			events.append(["high_beams", t.id])
		if state == State.RACE and prev_ds > 0.0 and ds <= 0.0:
			if absf(t.x - x) < NEAR_MISS_DX + (tw - CAR_W) * 0.5 and spin_t <= 0.0:
				events.append(["near_miss", t.id, _link(NEAR_MISS_POINTS)])
			else:
				_add_score(500.0)
				events.append(["pass", t.id])
		if state == State.RACE and spin_t <= 0.0 and grace_t <= 0.0 and absf(ds) < (CAR_LEN + tlen) * 0.5 				and absf(t.x - x) < (CAR_W + tw) * 0.5:
			var rel: float = v - t.v
			var big: bool = t.get("kind", "car") == "truck"
			# Side contact (D-152): they already overlapped along the road on the
			# previous frame, so the contact came from moving sideways: a
			# side-swipe, not a crash. Both bounce apart and we lose a little.
			var side_hit := absf(prev_ds) < (CAR_LEN + tlen) * 0.5 - 0.05
			if side_hit and float(t.get("swipe_cd", 0.0)) <= 0.0:
				var away := signf(x - t.x + 0.001)
				v *= SIDE_SLOW
				lat_v = away * SIDE_BOUNCE
				# Both turn away from each other (D-239): our nose to our side,
				# theirs to theirs (an oncoming car faces the other way).
				sway = -away * SWAY
				t.sway = (away if t.v >= 0.0 else -away) * SWAY
				x += away * 0.3
				t.shove = float(t.get("shove", 0.0)) - away * (0.96 if big else 1.92)   # D-503: +20 % (was 0.8 / 1.6)
				t.swipe_cd = 0.4
				_end_drift()
				events.append(["bump", t.id])
			elif side_hit:
				pass
			elif (t.v < 0.0 or (ds > 0.0 and rel > 22.0)) and v * MPH < SOFT_CRASH_MPH:
				# Slow (D-223): just a knock; stop short of it and bounce aside.
				_soft_bump(t.x)
				_knock_traffic(t, 0.4, rel, big)
				if ds > 0.0:
					s = t.s - (CAR_LEN + tlen) * 0.5 - 0.3
				x += signf(x - t.x + 0.01) * 1.2
			elif t.v < 0.0 or (ds > 0.0 and rel > 22.0):
				# Head-on, or rear-ending at speed: a truck rolls the car over.
				_crash("truck" if big else "car", t.x - x, t.v >= 0.0)
				s = t.s - (CAR_LEN + tlen) * 0.5 - 0.3
				_knock_traffic(t, 1.0, rel, big)
				if big and t.v >= 0.0 and ds > 0.0:
					# D-317: into a truck's back: the truck is shoved on, and the
					# car rolls off to the truck's nearer side (towards the road
					# if it's square behind), held behind its tail until clear.
					t.v = minf(float(t.v) + TRUCK_SHOVE, float(t.v0) + TRUCK_SHOVE)
					var side := signf(x - t.x) if absf(x - t.x) > 0.2 else (-signf(t.x) if absf(t.x) > 0.1 else 1.0)
					veer_x = float(t.x) + side * ((tw + CAR_W) * 0.5 + 0.5)
					veer_id = int(t.id)
					flip_dir = -side   # rolls away from the truck
			else:
				# Bump: lose speed, get shoved sideways.
				v = minf(v, t.v * 0.85) if ds > 0.0 else v
				x += signf(x - t.x + 0.01) * 1.2
				if not big:
					t.v = minf(t.v + 4.0, 52.0)
					t.sway = signf(t.x - x + 0.01) * -SWAY   # D-455: its tail kicked aside
				if pursuit:   # D-531
					_add_score(-BUMP_PENALTY)
				events.append(["bump", t.id])
		t.swipe_cd = maxf(0.0, float(t.get("swipe_cd", 0.0)) - dt)
		t.sway = move_toward(float(t.get("sway", 0.0)), 0.0, SWAY_BACK * dt)
		if (not two_player or cur == 1) and _far_from_all(t.s, pv):
			traffic.remove_at(i)
	if move:
		_separate_traffic()
	if state == State.OVER:
		return
	var near := 0
	for t in traffic:
		if t.s - s >= -60.0 and t.s - s <= 900.0:
			near += 1
	if near < traffic_target():
		_spawn_traffic()


## D-521: traffic cars never overlap each other. A pair that does (a car
## shoved or pulled aside into another, a lane change gone wrong, one stopped
## in the way) is pushed apart: sideways when they only just touch that way,
## otherwise along the road, the one behind held at the other's bumper at no
## more than its speed (two facing each other both stop).
func _separate_traffic() -> void:
	for i in traffic.size():
		var a: Dictionary = traffic[i]
		for j in range(i + 1, traffic.size()):
			var b: Dictionary = traffic[j]
			var half_s: float = (float(a.get("len", CAR_LEN)) + float(b.get("len", CAR_LEN))) * 0.5
			var half_x: float = (float(a.get("w", CAR_W)) + float(b.get("w", CAR_W))) * 0.5
			var ds: float = float(b.s) - float(a.s)
			var dx: float = float(b.x) - float(a.x)
			var in_s := half_s - absf(ds)
			var in_x := half_x - absf(dx)
			if in_s <= 0.0 or in_x <= 0.0:
				continue
			if in_x < in_s and in_x < half_x * 0.5:
				var side := signf(dx) if absf(dx) > 0.001 else 1.0
				for pair in [[a, -side], [b, side]]:
					var c: Dictionary = pair[0]
					var push: float = float(pair[1]) * in_x * 0.5
					c.x = float(c.x) + push
					c.shove = float(c.get("shove", 0.0)) + push
				continue
			var da := signf(float(a.get("v0", a.v)))
			var db := signf(float(b.get("v0", b.v)))
			if da == db and da != 0.0:
				var a_behind := ds * da > 0.0
				var rear: Dictionary = a if a_behind else b
				var front: Dictionary = b if a_behind else a
				rear.s = float(front.s) - da * half_s
				rear.v = minf(float(rear.v) * da, maxf(float(front.v) * da, 0.0)) * da
			else:
				var along := signf(ds) if absf(ds) > 0.001 else 1.0
				a.s = float(a.s) - along * in_s * 0.5
				b.s = float(b.s) + along * in_s * 0.5
				if float(a.v) * along > 0.0:
					a.v = 0.0
				if float(b.v) * along < 0.0:
					b.v = 0.0


## D-455: the traffic car we crashed into (strength 1) or knocked at low
## speed (0.4) reacts too. A rear-ended car is shoved on by part of our closing
## speed, an oncoming one is stopped dead and knocked back a little; either way
## a car spins part way round (more the further off-centre we hit), slides
## away from us and skids to a stop with its hazards on, for good (D-456).
## A truck is too heavy to spin: hit head-on, it just stops and flashes.
func _knock_traffic(t: Dictionary, strength: float, rel: float, big: bool, from_x: float = NAN) -> void:
	if is_nan(from_x):
		from_x = x   # (D-460: the speeder knocks traffic from its own x)
	var dir := signf(float(t.get("v0", t.v)))
	# D-470: it slides out towards the edge of its own side of the road (the
	# walls hold it, D-457), never into the middle.
	var away := signf(float(t.x)) if absf(float(t.x)) > 0.1 else (signf(float(t.x) - from_x) if absf(float(t.x) - from_x) > 0.15 else 1.0)
	if dir < 0.0:
		t.v = minf(2.0, rel * 0.05) * strength   # head-on: stopped, knocked back
	elif not big:
		t.v = float(t.v) + maxf(0.0, rel) * HIT_PUSH * strength
	if big:
		if dir < 0.0:
			t.hit_t = INF   # D-456: stays where it stopped (rear-ended, it's shoved on instead, D-317)
		return
	t.hit_t = INF   # D-456: a wreck: it never drives on
	var off := clampf(absf(float(t.x) - from_x) / CAR_W, 0.0, 1.0)
	t.hit_yaw_to = -away * dir * HIT_YAW * strength * (0.6 + 0.8 * off) * _rng.randf_range(0.8, 1.2)
	t.shove = float(t.get("shove", 0.0)) + away * HIT_SLIDE * strength


## Moves one traffic car (its speed, lane, yielding, waiting and dodging),
## reacting to every player (D-288; one player outside 2P).
func _move_traffic(t: Dictionary, dt: float, pv: Array) -> void:
	var tlen: float = t.get("len", CAR_LEN)
	var tw: float = t.get("w", CAR_W)
	t.s += t.v * dt
	t.weave += dt
	# Shoved aside by a side bump (D-152): an offset that eases back to the lane.
	# (D-455: a knocked car stays where it slid to until it drives on.)
	if float(t.get("hit_t", 0.0)) <= 0.0:
		t.shove = move_toward(float(t.get("shove", 0.0)), 0.0, 2.0 * dt)
	# Yielding to the police (D-163): near its lights, traffic pulls over
	# to its own right-hand edge, slows and indicates; then rejoins.
	var lane_x: float = Track.LANES[t.lane]
	var yielding := false
	for p in pv:
		if p.lights and t.s > float(p.ps) - 40.0 and t.s < float(p.ps) + YIELD_AHEAD:
			yielding = true
	# D-455: knocked by a player: it skids to a stop, spun part way round,
	# hazards on; then it straightens up as it drives off.
	var hit: float = t.get("hit_t", 0.0)
	if hit > 0.0:
		t.hit_t = hit - dt
	if not t.has("v0"):
		t.v0 = t.v
	# D-521: a roadblock on its way: over to the kerb, hazards on, and stop.
	var to_block := INF
	if not roadblock.is_empty() and hit <= 0.0:
		var d: float = (float(roadblock.s) - float(t.s)) * signf(float(t.v0))
		if d > 0.0 and d < ROADBLOCK_STOP:
			to_block = d
			yielding = true
	t.blink = yielding or hit > 0.0
	var yaw: float = t.get("hit_yaw", 0.0)
	if hit > 0.0:
		yaw = move_toward(yaw, float(t.get("hit_yaw_to", 0.0)), 4.0 * dt)
	else:
		t.hit_yaw_to = 0.0
		yaw = move_toward(yaw, 0.0, HIT_STRAIGHTEN * dt)
	t.hit_yaw = yaw
	var tw2: float = t.get("w", CAR_W)
	var edge := signf(lane_x) * (Track.ROAD_HALF - tw2 * 0.5 - 0.2)
	t.pull = move_toward(float(t.get("pull", 0.0)), (edge - lane_x) if yielding else 0.0, 2.2 * dt)
	var waited := false
	for p in pv:
		var behind: float = p.s - t.s
		if hit <= 0.0 and p.spin > 0.0 and t.v0 > 0.0 and behind > 0.0 and behind < WAIT_BEHIND \
				and absf(float(t.get("x", lane_x)) - p.x) < (CAR_W + tw) * 0.5 + 0.8:
			# A player crashed in its way (D-223): it brakes and waits behind.
			var room: float = behind - (CAR_LEN + tlen) * 0.5 - WAIT_GAP
			t.v = move_toward(t.v, clampf(room * 0.9, 0.0, float(t.v0)), 16.0 * dt)
			waited = true
			break
	t.waiting = waited or hit > 0.0 or to_block < INF
	if hit > 0.0:
		t.v = move_toward(t.v, 0.0, HIT_DECEL * dt)
	elif to_block < INF:
		var room := to_block - ROADBLOCK_STOP_GAP - tlen * 0.5
		var cap := clampf(room * 0.5, 0.0, absf(float(t.v0)) * YIELD_SLOW)
		if absf(float(t.v)) > cap or not waited:
			t.v = move_toward(t.v, cap * signf(float(t.v0)), 16.0 * dt)
	elif not waited:
		t.v = move_toward(t.v, float(t.v0) * (YIELD_SLOW if yielding else 1.0), 6.0 * dt)
	# D-271: oncoming traffic heading at us while we're crashed or stopped
	# swerves round us (keeping clear by a margin), slowing as it passes;
	# if there's no room either side, it stops short of us.
	var dodge_to := 0.0
	var way := signf(float(t.v0))
	for p in pv:
		# D-525: a block in the road (see _players_view) is driven round by
		# traffic both ways; a crashed or stopped player by the oncoming only.
		var blocks: bool = p.get("block", false)
		var ahead: float = (float(p.s) - float(t.s)) * way if blocks else t.s - p.s
		var plen: float = p.get("len", CAR_LEN)
		var past := -2.0 - ((plen + tlen) * 0.5 if blocks else 0.0)   # a block: until it is clear of its far end
		if hit > 0.0 or not ((blocks or ((p.spin > 0.0 or p.v < 4.0) and float(t.v0) < 0.0)) and ahead > past and ahead < DODGE_AHEAD):
			continue
		var px: float = p.x
		var need := (float(p.get("w", CAR_W)) + tw) * 0.5 + DODGE_CLEAR
		var dx := lane_x - px
		if absf(dx) < need:
			var lim := Track.ROAD_HALF + Track.RUMBLE - tw * 0.5
			var dir := signf(dx) if absf(dx) > 0.01 else -1.0
			var want_x := px + dir * need
			if absf(want_x) > lim:
				want_x = px - dir * need
			if absf(want_x) <= lim:
				dodge_to = want_x - lane_x
				t.v = move_toward(t.v, float(t.v0) * 0.6, 10.0 * dt)
			else:
				var room := ahead - (plen + tlen) * 0.5 - WAIT_GAP
				t.v = move_toward(t.v, (way if blocks else -1.0) * clampf(room * 0.9, 0.0, absf(float(t.v0))), 18.0 * dt)
				t.waiting = true
		break
	# D-530 (director): it steers round, it doesn't slide: no faster sideways
	# than its own speed allows (DODGE_TURN), and its nose turns into the move.
	var dodge_was: float = t.get("dodge", 0.0)
	t.dodge = move_toward(dodge_was, dodge_to, minf(DODGE_RATE, maxf(absf(float(t.v)), 1.5) * DODGE_TURN) * dt)
	if float(t.dodge) != dodge_was and hit <= 0.0:
		var dodge_lat := (float(t.dodge) - dodge_was) / maxf(dt, 0.0001)
		t.sway = clampf(-dodge_lat * way / maxf(absf(float(t.v)), 4.0), -DODGE_YAW, DODGE_YAW)
	t.x = lane_x + sin(t.weave * 0.4) * (0.25 if t.get("kind", "car") == "truck" else 0.6) * (0.0 if yielding else 1.0) 			+ t.shove + t.pull + float(t.dodge) + _lane_change_offset(t, dt)
	# D-525: nothing drives through a block: a car still in line with it is held at its edge.
	for p in pv:
		if not p.get("block", false) or hit > 0.0:
			continue
		var half_s: float = (float(p.len) + tlen) * 0.5
		if absf(float(t.x) - float(p.x)) < (float(p.w) + tw) * 0.5 and absf(float(t.s) - float(p.s)) < half_s:
			t.s = float(p.s) - way * half_s
			t.v = 0.0
			t.waiting = true
	# D-457: tunnel walls and the town's sidewalk barrier hold traffic too (a
	# car knocked or shoved aside stops against them, it doesn't go through).
	var wall := Track.TUNNEL_HALF if track.in_tunnel(float(t.s)) else track.side_wall(float(t.s))
	if wall > 0.0:
		# D-458: a car turned (spun by a crash, swaying) reaches further
		# sideways: its corners, half its width and length turned by the yaw.
		var turned := absf(float(t.get("hit_yaw", 0.0)) + float(t.get("sway", 0.0)))
		var reach := tw * 0.5 * cos(minf(turned, PI * 0.5)) + tlen * 0.5 * sin(minf(turned, PI * 0.5))
		var lim: float = wall - reach - 0.15
		if absf(float(t.x)) > lim:
			var over: float = absf(float(t.x)) - lim
			t.x = signf(float(t.x)) * lim
			t.shove = float(t.shove) - signf(float(t.x)) * over   # so it stays put there
	_follow_traffic(t, dt, pv)


## D-453: a lane change is a jump of `lane`, with an offset back to the old
## lane's x that eases out over the change; the car's nose turns into it.
func _lane_change_offset(t: Dictionary, dt: float) -> float:
	t.lc_cd = maxf(0.0, float(t.get("lc_cd", 0.0)) - dt)
	var before: float = t.get("lc", 0.0)
	if before == 0.0:
		return 0.0
	var now := move_toward(before, 0.0, PASS_RATE * dt)
	t.lc = now
	# Lateral speed over forward speed is the heading change; sway's sign
	# follows the car's facing (D-239).
	var lat := (now - before) / maxf(dt, 0.0001)
	var dir := signf(float(t.get("v0", t.v)))
	t.sway = clampf(-lat * dir / maxf(absf(float(t.v)), 8.0), -0.15, 0.15)
	return now


## D-452: holds a traffic car behind the nearest car in line with it ahead (in
## its own direction of travel): it slows to that car's speed FOLLOW_GAP m
## behind, stops for one that's stopped or coming at it, and is never let
## closer than FOLLOW_MIN.
func _follow_traffic(t: Dictionary, dt: float, pv: Array = []) -> void:
	var dir := signf(float(t.get("v0", t.v)))
	if dir == 0.0:
		return
	var tlen: float = t.get("len", CAR_LEN)
	var tw: float = t.get("w", CAR_W)
	var lead: Dictionary = {}
	var lead_gap := INF
	for o in traffic:
		if is_same(o, t):
			continue
		var olen: float = o.get("len", CAR_LEN)
		var ow: float = o.get("w", CAR_W)
		if absf(float(o.x) - float(t.x)) >= (tw + ow) * 0.5 + FOLLOW_DX:
			continue
		var ahead: float = (float(o.s) - float(t.s)) * dir
		var gap: float = ahead - (tlen + olen) * 0.5
		if ahead > 0.0 and gap < FOLLOW_LOOK and gap < lead_gap:
			lead = o
			lead_gap = gap
	if lead.is_empty():
		return
	var lead_v := maxf(0.0, float(lead.v) * dir)   # its speed our way; 0 if coming at us
	if lead_gap < PASS_LOOK and lead_v < float(t.v0) * dir - PASS_SLOWER:
		_try_pass(t, pv)
	var cap :=maxf(0.0, lead_v + (lead_gap - FOLLOW_GAP) * FOLLOW_K)
	var speed: float = float(t.v) * dir
	if speed > cap:
		t.v = move_toward(speed, cap, FOLLOW_BRAKE * dt) * dir
	if lead_gap < FOLLOW_MIN:
		# Too close (a spawn, a shove or a hard catch-up): hold it right there.
		var olen2: float = lead.get("len", CAR_LEN)
		t.s = float(lead.s) - dir * ((tlen + olen2) * 0.5 + FOLLOW_MIN)
		t.v = minf(float(t.v) * dir, lead_v) * dir


## D-453: a car held up by a slower one moves to the other lane of its own
## direction when that's clear: no traffic there from PASS_CLEAR_BEHIND m behind
## (more if it's closing fast) to PASS_CLEAR_AHEAD m ahead, nothing coming the
## other way in it, and no player there or about to arrive. Trucks don't pass.
func _try_pass(t: Dictionary, pv: Array) -> void:
	if t.get("kind", "car") == "truck" or float(t.get("lc_cd", 0.0)) > 0.0 \
			or float(t.get("lc", 0.0)) != 0.0 or bool(t.get("waiting", false)) \
			or absf(float(t.get("pull", 0.0))) > 0.05 or absf(float(t.get("dodge", 0.0))) > 0.05:
		return
	var dir := signf(float(t.v0))
	var to_lane: int = int(t.lane) ^ 1   # 0 <-> 1 (oncoming), 2 <-> 3 (our way)
	var to_x: float = Track.LANES[to_lane]
	var tlen: float = t.get("len", CAR_LEN)
	var tw: float = t.get("w", CAR_W)
	var speed: float = float(t.v) * dir
	for o in traffic:
		if is_same(o, t):
			continue
		var olen: float = o.get("len", CAR_LEN)
		var ow: float = o.get("w", CAR_W)
		if absf(float(o.x) - to_x) >= (tw + ow) * 0.5 + 0.5:
			continue
		var rel: float = (float(o.s) - float(t.s)) * dir
		var half: float = (tlen + olen) * 0.5
		var o_speed: float = float(o.v) * dir
		if o_speed < 0.0:
			if rel > -half and rel < PASS_ONCOMING:
				return   # something coming the other way in it
		elif rel > -(half + PASS_CLEAR_BEHIND + maxf(0.0, o_speed - speed) * PASS_CLOSING_S) \
				and rel < half + PASS_CLEAR_AHEAD:
			return
	for p in pv:
		if absf(float(p.x) - to_x) >= (tw + CAR_W) * 0.5 + 0.5:
			continue
		var prel: float = (float(p.s) - float(t.s)) * dir
		var half_p := (tlen + CAR_LEN) * 0.5
		if prel > -(half_p + PASS_CLEAR_BEHIND + maxf(0.0, float(p.v) * dir - speed) * PASS_CLOSING_S) \
				and prel < half_p + PASS_CLEAR_AHEAD:
			return
	if not lanes_stay_open(to_lane, float(t.s), float(t.v0), t, true):
		return   # D-483: the pass would close the road to a player
	t.lc = float(Track.LANES[t.lane]) - to_x   # eases out: no jump in x
	t.lane = to_lane
	t.lc_cd = PASS_COOLDOWN


## Each player's position and state as the traffic sees them.
func _players_view() -> Array:
	var out := []
	for i in (2 if two_player else 1):
		var pol: Dictionary = player_get(i, "police")
		var lights: bool = not pol.is_empty() and (pol.state == "chase" or (pol.state == "bust" and not pol.get("fined", false)))
		var ps: float = pol.get("s", 0.0)
		if pursuit and engaged:   # D-460: traffic pulls over for the player's own lights
			lights = true
			ps = s
		out.append({"s": float(player_get(i, "s")), "x": float(player_get(i, "x")), "v": float(player_get(i, "v")),
			"spin": float(player_get(i, "spin_t")), "lights": lights, "ps": ps})
	# D-525: a wrecked speeder, and the police car parking in front of it, stand
	# in the road: one block that traffic drives round (or stops short of).
	if not wreck.is_empty() and float(wreck.get("v", 0.0)) < 4.0:
		var lo: float = float(wreck.s) - CAR_LEN * 0.5
		var hi: float = float(wreck.s) + CAR_LEN * 0.5
		var x0: float = float(wreck.x) - CAR_W * 0.5
		var x1: float = float(wreck.x) + CAR_W * 0.5
		if not arrest.is_empty() and absf(s - float(wreck.s)) < 20.0:
			lo = minf(lo, s - CAR_LEN * 0.5)
			hi = maxf(hi, s + CAR_LEN * 0.5)
			x0 = minf(x0, x - CAR_LEN * 0.5)   # it stands turned across the lane
			x1 = maxf(x1, x + CAR_LEN * 0.5)
		out.append({"s": (lo + hi) * 0.5, "x": (x0 + x1) * 0.5, "v": 0.0, "spin": 0.0, "lights": false, "ps": 0.0,
			"block": true, "w": x1 - x0, "len": hi - lo})
	return out


func _far_from_all(ts: float, pv: Array) -> bool:
	for p in pv:
		var d: float = ts - float(p.s)
		if d >= -60.0 and d <= 900.0:
			return false
	return true


## D-483: a different traffic each race (seed_in >= 0 repeats one). The track
## and everything else keep the race's seed.
func randomize_traffic(seed_in: int = -1) -> void:
	_trng = RandomNumberGenerator.new()
	if seed_in >= 0:
		_trng.seed = seed_in
	else:
		_trng.randomize()


## D-483: would a car in `lane` at `ts` driving at `tv` still leave every
## player lanes to get by? For each player and each speed they might drive
## at, no OPEN_GAP_S of driving that reaches this car may reach cars in more
## than OPEN_MAX_LANES lanes, its own included. `skip` is left out (the car
## itself, when it's already on the road). `soon`: a car already on the road
## changing lanes: only the speeds around the player's own count, and only
## if they'd reach it within OPEN_SOON_S (it won't be passing for long).
func lanes_stay_open(lane: int, ts: float, tv: float, skip = null, soon := false) -> bool:
	for i in (2 if two_player else 1):
		var ps: float = player_get(i, "s")
		var d := ts - ps
		if d <= 0.0:
			continue
		var speeds: Array[float] = []
		if soon:
			var pv: float = player_get(i, "v")
			speeds = [pv - 10.0, pv, pv + 10.0]
		else:
			var vs := OPEN_V_MIN
			while vs <= OPEN_V_MAX:
				speeds.append(vs)
				vs += OPEN_V_STEP
		for vp in speeds:
			var closing := vp - tv
			if closing <= OPEN_CLOSING:
				continue
			var at := d / closing
			if soon and at > OPEN_SOON_S:
				continue
			# The cars reached near it: when, and in which lane.
			var near_t: Array[float] = [at]
			var near_lane: Array[int] = [lane]
			for o in traffic:
				if skip != null and is_same(o, skip):
					continue
				var od: float = float(o.s) - ps
				var oc: float = closing + tv - float(o.v)
				if od <= 0.0 or oc <= OPEN_CLOSING or absf(od / oc - at) >= OPEN_GAP_S:
					continue
				near_t.append(od / oc)
				near_lane.append(int(o.lane))
			if near_t.size() <= OPEN_MAX_LANES:
				continue
			# Every stretch of OPEN_GAP_S that starts at one of them and holds this car.
			for a in near_t.size():
				if near_t[a] > at:
					continue
				var lanes := 0
				var n := 0
				for b in near_t.size():
					var bit := 1 << near_lane[b]
					if near_t[b] >= near_t[a] and near_t[b] < near_t[a] + OPEN_GAP_S and lanes & bit == 0:
						lanes |= bit
						n += 1
				if n > OPEN_MAX_LANES:
					return false
	return true


func _spawn_traffic() -> void:
	var oncoming := _trng.randf() < ONCOMING_SHARE
	var trucks := 0
	for t in traffic:
		if t.get("kind", "car") == "truck":
			trucks += 1
	var truck := trucks < MAX_TRUCKS and _trng.randf() < TRUCK_SHARE
	var lane: int
	var v_t: float
	if oncoming:
		# Oncoming drivers keep to their right: the far-left lane for trucks.
		lane = 0 if truck or _trng.randf() < 0.4 else 1
		v_t = -(_trng.randf_range(18.0, 24.0) if truck else _trng.randf_range(22.0, 36.0))
	else:
		lane = 3 if truck or _trng.randf() < 0.4 else 2
		v_t = _trng.randf_range(20.0, 26.0) if truck else _trng.randf_range(28.0, 46.0)
	# Oncoming traffic closes fast, so it appears further out.
	var ahead := (560.0 if oncoming else 380.0) + _trng.randf() * 250.0
	for t in traffic:  # keep spawns apart
		if absf(t.s - (s + ahead)) < 40.0 and t.lane == lane:
			return
	if two_player:   # D-288: never pop up in sight of the other player
		var other_s: float = player_get(1 - cur, "s")
		var rel := s + ahead - other_s
		if rel > -80.0 and rel < 400.0:
			return
	if s + ahead > FINISH_STAGE * CHECKPOINT_EVERY - 20.0:
		return   # nothing appears past the finish line (D-223)
	if not roadblock.is_empty() and absf(s + ahead - float(roadblock.s)) < ROADBLOCK_CLEAR:
		return   # D-521: nothing appears near a roadblock, before or after it
	if not lanes_stay_open(lane, s + ahead, v_t):
		return   # D-483: it would leave no way past; another try next step
	var kind := "truck" if truck else "car"
	traffic.append({"id": _next_id, "s": s + ahead, "x": Track.LANES[lane], "lane": lane,
		"v": v_t, "hue": _trng.randf(), "weave": _trng.randf() * 10.0, "last_ds": ahead,
		"kind": kind, "len": TRUCK_LEN if truck else CAR_LEN, "w": TRUCK_W if truck else CAR_W})
	_next_id += 1


## Attract/dev autopilot: aim for a lane that's free ahead and steer to it.
func _autopilot() -> float:
	var look := s + 25.0
	var c := track.curvature(look)
	var target := -c * 900.0                     # hug the inside a little
	for t in traffic:
		var ds: float = t.s - s
		var window := 60.0 + (maxf(0.0, -t.v) * 2.0)   # oncoming closes fast
		if ds > 0.0 and ds < window and absf(t.x - target) < 3.0:
			target = t.x + (4.5 if t.x < 0.0 else -4.5)
	target = clampf(target, -Track.ROAD_HALF + 1.5, Track.ROAD_HALF - 1.5)
	var predicted := x + c * v * v * CENTRIFUGAL * 0.35
	return clampf((target - predicted) * 0.6, -1.0, 1.0)


# --- pursuit (D-460) ----------------------------------------------------------------------
## PURSUIT (director): the player drives the police car after a speeding car,
## the target (one of the three race cars: the difficulty). No checkpoints:
## the road runs on through the stages, looping (Track.loop), and the clock
## only runs down. Far off, the speeder cruises and the player closes in with
## speed and nitro; within ENGAGE_RANGE the chase is on (lights, siren, the
## chase theme) and the speeder is rubber-banded: it stays close ahead, on
## screen, unless the player crashes. Ramming it builds its damage; at 100 %
## it's wrecked: BUSTED, extra time, and the next speeder is up the road.
const PURSUIT_CAR := {"top": 88.0, "grip": 1.1}   # the police car: the HARD car's top speed (D-468), sure-footed
const PURSUIT_TIME := 90.0
## D-531 (director): points the police car loses for a crash (traffic or
## scenery) and for knocking a traffic car. The score never goes below 0.
const CRASH_PENALTY := 5000.0
const BUMP_PENALTY := 1000.0
## D-530 (director): with the police car in front of it and in its way, the
## speeder swerves round it. BLOCKED_AHEAD m is how far ahead counts.
const BLOCKED_AHEAD := 16.0
const BLOCKED_LAT := 1.6          # x its sideways speed while swerving round
const PURSUIT_BONUS_TIME := 60.0
const SPEEDER_FIRST := 800.0      # m ahead at the start (D-465; D-464 had 1,000, D-460 600)
const SPEEDER_NEXT := 650.0       # m ahead of the player for each next one (D-473: we start from a stop after the arrest; D-465 had 1,000)
const ENGAGE_RANGE := 160.0       # m: the chase is on
const LOSE_RANGE := 450.0         # m: it got away (lights off) until caught up again
const SPEEDER_CRUISE := 0.78      # x its car's top speed while not engaged (D-465; D-464 had 0.85)
const REACH_TIME := 30.0          # D-465: s added the first time the chase comes on for each speeder
const SPEEDER_FLEE := 1.08        # x top while the player is crashed (and FLEE_TIME after)
const FLEE_TIME := 4.0
const SPEEDER_ACCEL := 14.0       # m/s^2
const SPEEDER_BRAKE := 22.0
## D-463: in the chase it drives at a set speed a little under the police
## car's top (TARGETS.gain), so flat out the player gains slowly and with
## nitro fast. It only waits for the player: past STAY_GAP ahead it slows
## below the player's speed, so it stays on screen. Bends slow it like the
## player (the speed the player's car would auto-brake at, with its grip).
const STAY_GAP := 90.0            # m ahead it lets the gap grow to (still in sight)
const STAY_K := 0.4               # m/s slower per m past it
const PASS_LIMIT := 10.0          # m the player can get past it before being held to its speed
const RAM_CD := 0.6
## D-496: left alone, the speeder's damage slowly goes down: HEAL_WAIT s after
## the last hit, HEAL_RATE of the bar a second (a full bar in 50 s).
const HEAL_WAIT := 3.0
const DMG_STEP := 0.25            # D-534: the damage thresholds (25, 50, 75, 100 %)
const HEAL_RATE := 0.02
const RAM_SPEED_DMG := 0.002      # extra damage per m/s of closing speed (D-464: a third)
const WRECK_DECEL := 18.0
const BUST_POINTS := 50000.0
## D-466: the arrest. Once wrecked, the speeder stops in its lane; the police
## car drives round it and parks across the lane in front (like the police in
## a race, D-161), stands there, issues the fine (the bust's points), then
## turns back into the road and the player drives on. The clock stops
## meanwhile.
const ARREST_AHEAD := 7.0         # m in front of it where we park
const ARREST_HOLD := 1.5          # s parked before the fine
const ARREST_FINE_HOLD := 1.2     # s after the fine before we pull away
const ARREST_LEAVE := 1.0         # s turning back into the road
var arrest: Dictionary = {}       # {phase: catch|park|fined|leave, t, side} while arresting
var arrest_swing := 0.0           # 0..1: how far the police car has turned across (view)
var arrest_side := 1.0
const NEXT_WAIT := 2.5            # s after a bust before the next speeder is called in
## Per target (easy, normal, hard): how much slower than the police car's top
## it drives in the chase (m/s; D-463), damage per ram, how often it swerves
## away from a police car behind it (per s), and its sideways speed.
const TARGETS := [
	# D-464: three times the rams (damage a third of D-460's).
	{"gain": 10.0, "dmg": 0.113, "evade": 0.25, "lat": 5.0},
	{"gain": 7.0, "dmg": 0.083, "evade": 0.5, "lat": 6.0},
	{"gain": 5.0, "dmg": 0.057, "evade": 0.9, "lat": 7.5},
]
var pursuit := false
var target_car := DEFAULT_CAR     # index into CARS: the speeder's car
var speeder: Dictionary = {}      # {id, s, x, v, lane, dmg, state: run|wrecked, ...}
var wreck: Dictionary = {}        # the last one busted, until it's left behind
var engaged := false
var busts := 0
var _flee_t := 0.0
var _next_speeder_t := -1.0


## Starts a pursuit (call after setup): the police car, the clock, the
## endless looping road, the first speeder up ahead.
func setup_pursuit(target: int) -> void:
	pursuit = true
	target_car = clampi(target, 0, CARS.size() - 1)
	track.loop = true
	time_left = PURSUIT_TIME
	_spawn_speeder(s + SPEEDER_FIRST)


func _spawn_speeder(at: float) -> void:
	track.ensure(at + 400.0)
	# D-468: the first is the chosen target; each next one is a random model in
	# a random paint (`paint` -1 = the one chosen on the target select), and a
	# little tougher every time (`level` = speeders already busted): faster,
	# harder to wear down, quicker to swerve.
	var lv := busts
	var tg: Dictionary = TARGETS[target_car]
	speeder = {"id": _next_id, "s": at, "x": Track.LANES[2], "lane": 2, "v": 0.0,
		"dmg": 0.0, "state": "run", "hit_cd": 0.0, "sway": 0.0, "t": 0.0, "think": 0.0,
		"car": target_car if lv == 0 else _rng.randi() % CARS.size(),
		"paint": -1 if lv == 0 else _rng.randi() % 4,   # (looks.gd)
		# D-473: gentler steps (D-468's were a big jump from the first to the second).
		"top": float(CARS[target_car].top) + minf(1.0 * lv, 8.0),
		"grip": float(CARS[target_car].grip) * (1.0 + minf(0.02 * lv, 0.15)),
		"gain": maxf(float(tg.gain) - 0.35 * lv, 2.5),
		"per_ram": float(tg.dmg) * pow(0.96, lv),
		"evade": minf(float(tg.evade) + 0.07 * lv, 1.3),
		"lat": minf(float(tg.lat) + 0.15 * lv, 9.0)}
	speeder.v = _cruise_speed()
	_next_id += 1
	events.append(["speeder_spawn"])


func _cruise_speed() -> float:
	return float(speeder.get("top", CARS[target_car].top)) * SPEEDER_CRUISE


## The bumper-to-bumper gap from the police car to the speeder (< 0: past it).
func speeder_gap() -> float:
	if speeder.is_empty():
		return INF
	return float(speeder.s) - s - CAR_LEN


func _update_speeder(dt: float) -> void:
	if not wreck.is_empty():
		_move_wreck(dt)
	if speeder.is_empty():
		if _next_speeder_t >= 0.0:
			_next_speeder_t -= dt
			if _next_speeder_t < 0.0:
				_spawn_speeder(s + SPEEDER_NEXT)
		return
	var sp := speeder
	var tg: Dictionary = {"gain": sp.gain, "dmg": sp.per_ram, "evade": sp.evade, "lat": sp.lat}   # (D-468: per speeder)
	var top := float(sp.top)
	sp.t = float(sp.t) + dt
	sp.hit_cd = maxf(0.0, float(sp.hit_cd) - dt)
	sp.calm = float(sp.get("calm", 0.0)) + dt   # D-496: s since the last hit
	if float(sp.calm) > HEAL_WAIT and state == State.RACE:
		# D-534 (director): never back across a damage threshold (25, 50, 75 %):
		# from 55 % it mends to 50 % and no further.
		var held := floorf(float(sp.dmg) / DMG_STEP + 0.0001) * DMG_STEP
		sp.dmg = maxf(held, float(sp.dmg) - HEAL_RATE * dt)
	sp.sway = move_toward(float(sp.sway), 0.0, SWAY_BACK * dt)
	var gap := speeder_gap()
	# The chase: on within ENGAGE_RANGE, off again once it's LOSE_RANGE away.
	if not engaged and gap < ENGAGE_RANGE and state == State.RACE:
		engaged = true
		# D-465: reaching it is a checkpoint: extra time, once per speeder.
		var bonus := 0.0
		if not sp.get("reached", false):
			sp.reached = true
			bonus = REACH_TIME
			time_left += bonus
		events.append(["pursuit_on", bonus])
	elif engaged and gap > LOSE_RANGE:
		engaged = false
		events.append(["pursuit_off"])
	if spin_t > 0.0:
		_flee_t = FLEE_TIME   # we crashed: it gets away (director)
	else:
		_flee_t = maxf(0.0, _flee_t - dt)
	# Speed: cruising, fleeing, or held close ahead of us (the rubber band).
	var want_v := _cruise_speed()
	if _flee_t > 0.0 or state != State.RACE:
		want_v = top * SPEEDER_FLEE
	elif engaged:
		var chase := float(PURSUIT_CAR.top) - float(tg.gain)
		want_v = chase
		if gap > STAY_GAP:   # waits, never so slow it crawls
			want_v = clampf(v - (gap - STAY_GAP) * STAY_K, chase * 0.5, chase)
	# Bends: no faster than a car with its grip can take them (D-463).
	var g := float(sp.grip)
	var c := absf(track.curvature(float(sp.s)))
	if c > 0.0001:
		want_v = minf(want_v, sqrt(0.95 * STEER * g * g / (c * CENTRIFUGAL * H_SLIDE)))
	# Traffic: pick the clearest lane ahead; brake for what's in the way.
	# D-530: the police car in front of it, in its way: round it, now.
	var boxed := _speeder_boxed(sp)
	if boxed and not sp.get("boxed", false):
		sp.think = 0.0
	sp.boxed = boxed
	sp.think = float(sp.think) - dt
	if sp.think <= 0.0:
		sp.think = 0.25
		_speeder_lane(sp, tg)
	var block := _speeder_block(sp)
	if block < 40.0:
		want_v = minf(want_v, maxf(0.0, (block - 4.0) * 1.2))
	var rate := SPEEDER_ACCEL if want_v > float(sp.v) else SPEEDER_BRAKE
	sp.v = move_toward(float(sp.v), want_v, rate * dt)
	sp.x = move_toward(float(sp.x), Track.LANES[int(sp.lane)], float(tg.lat) * (BLOCKED_LAT if boxed else 1.0) * dt)
	var wall := Track.TUNNEL_HALF if track.in_tunnel(float(sp.s)) else track.side_wall(float(sp.s))
	var lim: float = (wall if wall > 0.0 else Track.ROAD_HALF + 0.5) - CAR_W * 0.5 - 0.1
	sp.x = clampf(float(sp.x), -lim, lim)
	sp.s = float(sp.s) + float(sp.v) * dt
	_speeder_traffic(sp, dt)
	_speeder_contact(sp, tg)
	# Never far past it: nitro or not, the police car is held to its speed (director).
	if engaged and not speeder.is_empty() and s > float(sp.s) + PASS_LIMIT and spin_t <= 0.0:
		v = move_toward(v, minf(v, float(sp.v)), 30.0 * dt)


## Lane choice: the lane with the most room ahead (oncoming cars count by how
## soon they'd meet it), keeping its own unless another is clearly better;
## now and then a swerve away from a police car right behind it.
func _speeder_lane(sp: Dictionary, tg: Dictionary) -> void:
	var best := int(sp.lane)
	var room := []
	for ln in Track.LANES.size():
		room.append(_lane_room(sp, ln))
	var best_room: float = float(room[best]) + 25.0   # stick to its lane
	for ln in Track.LANES.size():
		if absi(ln - int(sp.lane)) > 1:
			continue   # one lane at a time
		var r: float = float(room[ln]) + (5.0 if ln >= 2 else 0.0)   # rather its own side
		if r > best_room:
			best = ln
			best_room = r
	var behind := float(sp.s) - s
	if engaged and behind > 0.0 and behind < 18.0 and absf(x - float(sp.x)) < CAR_W \
			and _rng.randf() < float(tg.evade) * 0.25:
		# Swerve: to a neighbouring lane with some room.
		var opts := []
		for ln in [int(sp.lane) - 1, int(sp.lane) + 1]:
			if ln >= 0 and ln < Track.LANES.size() and float(room[ln]) > 30.0:
				opts.append(ln)
		if not opts.is_empty():
			best = opts[_rng.randi() % opts.size()]
	sp.lane = best


## D-530: is the police car just ahead of it and in its way?
func _speeder_boxed(sp: Dictionary) -> bool:
	var d: float = s - float(sp.s)
	return engaged and spin_t <= 0.0 and d > 0.0 and d < BLOCKED_AHEAD and absf(x - float(sp.x)) < CAR_W * 1.05


func _lane_room(sp: Dictionary, ln: int) -> float:
	var lx: float = Track.LANES[ln]
	var vv := maxf(float(sp.v), 5.0)
	var room := 200.0
	# D-530: the police car ahead closes a lane like any car in the way.
	var pd: float = s - float(sp.s)
	if engaged and pd > -2.0 and pd < BLOCKED_AHEAD * 2.0 and absf(x - lx) < CAR_W + 0.3:
		room = minf(room, maxf(pd, 0.0))
	for t in traffic:
		if absf(float(t.x) - lx) > (CAR_W + float(t.get("w", CAR_W))) * 0.5 + 0.3:
			continue
		var d: float = float(t.s) - float(sp.s)
		if d < -6.0 or d > 200.0:
			continue
		var tv: float = t.v
		var eff := d if tv >= 0.0 else d * vv / (vv - tv)   # oncoming: meets it sooner
		if tv >= 0.0 and tv >= vv:
			eff = 200.0   # pulling away from it
		room = minf(room, eff)
	return room


## Metres to the nearest car in its path (sideways overlap), slower than it.
func _speeder_block(sp: Dictionary) -> float:
	var near := INF
	for t in traffic:
		if absf(float(t.x) - float(sp.x)) > (CAR_W + float(t.get("w", CAR_W))) * 0.5 + 0.2:
			continue
		var d: float = float(t.s) - float(sp.s) - (CAR_LEN + float(t.get("len", CAR_LEN))) * 0.5
		if d > -1.0 and float(t.v) < float(sp.v):
			near = minf(near, d)
	return near


## It hits traffic: the car is knocked (D-455) and it loses speed.
func _speeder_traffic(sp: Dictionary, dt: float) -> void:
	for t in traffic:
		t.sp_cd = maxf(0.0, float(t.get("sp_cd", 0.0)) - dt)
		if float(t.sp_cd) > 0.0:
			continue
		var tl: float = t.get("len", CAR_LEN)
		var tw: float = t.get("w", CAR_W)
		if absf(float(t.s) - float(sp.s)) < (CAR_LEN + tl) * 0.5 and absf(float(t.x) - float(sp.x)) < (CAR_W + tw) * 0.5:
			var rel: float = float(sp.v) - float(t.v)
			_knock_traffic(t, 0.6, rel, t.get("kind", "car") == "truck", float(sp.x))
			t.sp_cd = 1.0
			sp.v = float(sp.v) * 0.7
			sp.sway = signf(float(sp.x) - float(t.x) + 0.01) * SWAY
			sp.x = float(sp.x) + signf(float(sp.x) - float(t.x) + 0.01) * 0.8
			events.append(["speeder_bump", t.id])


## Ramming it: damage by the hit, a shove, both cars bounce. Never through it.
func _speeder_contact(sp: Dictionary, tg: Dictionary) -> void:
	var ds: float = float(sp.s) - s
	var dx: float = float(sp.x) - x
	if absf(ds) >= CAR_LEN * 0.95 or absf(dx) >= CAR_W * 0.95 or spin_t > 0.0:
		return
	var along := (CAR_LEN - absf(ds)) / CAR_LEN
	var across := (CAR_W - absf(dx)) / CAR_W
	var away := signf(dx) if absf(dx) > 0.05 else 1.0   # the speeder is shoved this way
	var closing := 0.0
	if across < along:
		# Side by side: both bounce apart.
		closing = absf(lat_v) + 4.0
		sp.x = float(sp.x) + away * across * CAR_W * 0.72   # D-503: +20 % (was 0.6)
		lat_v = -away * SIDE_BOUNCE
		sp.sway = -away * SWAY
		sway = away * SWAY * 0.7
		v *= SIDE_SLOW
	elif ds > 0.0:
		# Into its back: it's shoved on, we drop to its speed behind it.
		closing = maxf(0.0, v - float(sp.v))
		s = float(sp.s) - CAR_LEN * 0.95
		sp.v = maxf(float(sp.v), v) + 2.0
		v = float(sp.v) * 0.95   # D-463: a ram costs a little speed, not the chase
		sp.sway = (1.0 if _rng.randf() < 0.5 else -1.0) * SWAY * 0.6
	else:
		# It backed into us (we're ahead): just keep it behind.
		sp.s = s - CAR_LEN * 0.95
		sp.v = minf(float(sp.v), v)
	_end_drift()
	if float(sp.hit_cd) > 0.0:
		return
	sp.hit_cd = RAM_CD
	sp.calm = 0.0
	sp.dmg = minf(1.0, float(sp.dmg) + float(tg.dmg) + closing * RAM_SPEED_DMG)
	events.append(["speeder_hit", float(sp.dmg)])
	if float(sp.dmg) >= 1.0:
		_bust_speeder()


func _bust_speeder() -> void:
	speeder.state = "wrecked"
	speeder.side = 1.0 if float(speeder.x) >= 0.0 else -1.0
	wreck = speeder
	speeder = {}
	engaged = false
	busts += 1
	time_left += PURSUIT_BONUS_TIME * time_scale()
	_next_speeder_t = -1.0   # (after the arrest, D-466)
	# We go round on the side with more road (`pass`; arrest_side is the heading's).
	arrest = {"phase": "catch", "t": 0.0, "pass": -1.0 if float(wreck.x) > 0.0 else 1.0}
	arrest_side = 1.0
	if boosting:
		boosting = false
		boost_t = 0.0
		events.append(["nitro_end"])
	_end_drift()
	events.append(["speeder_busted", busts, roundf(PURSUIT_BONUS_TIME * time_scale()), 0])


## The busted car skids to a stop at the roadside, smoking; gone once far behind.
func _move_wreck(dt: float) -> void:
	wreck.v = move_toward(float(wreck.v), 0.0, WRECK_DECEL * dt)
	wreck.s = float(wreck.s) + float(wreck.v) * dt
	wreck.sway = move_toward(float(wreck.sway), float(wreck.side) * 0.25, 0.6 * dt)
	# We can still run into it: a knock, no more. (Not while arresting.)
	var ds: float = float(wreck.s) - s
	if arrest.is_empty() and absf(ds) < CAR_LEN * 0.95 and absf(float(wreck.x) - x) < CAR_W * 0.95 and spin_t <= 0.0:
		if ds > 0.0:
			s = float(wreck.s) - CAR_LEN * 0.95
			v = minf(v, float(wreck.v))
		x += signf(x - float(wreck.x) + 0.01) * 0.6
	if float(wreck.s) < s - 120.0 and arrest.is_empty():
		wreck = {}


## D-466: the police car parks across the lane in front of the stopped
## speeder, the fine, then it turns back into the road and it's ours again.
func _update_arrest(dt: float) -> void:
	arrest.t = float(arrest.t) + dt
	grace_t = maxf(grace_t, 1.0)   # traffic can't spoil it
	steer = move_toward(steer, 0.0, dt * 6.0)
	lat_v = 0.0
	var ws: float = wreck.get("s", s)
	var wx: float = wreck.get("x", x)
	var target := ws + ARREST_AHEAD
	var x0 := x
	match str(arrest.phase):
		"catch", "park":
			# Pass it on the open side, then cut across in front and stop.
			var want_v := maxf(float(wreck.get("v", 0.0)) + clampf((target - s) * 1.4, -20.0, 25.0), 0.0)
			v = move_toward(v, want_v, 30.0 * dt)
			# D-473: the cut across comes in the last few metres, as it slows,
			# so it ends turned across the lane.
			var tx := wx + float(arrest.get("pass", 1.0)) * 3.4 if s < target - 4.0 else wx
			# D-473: it only moves across while it's still rolling (a car
			# can't slide sideways on the spot).
			x = move_toward(x, tx, minf(7.0, 1.0 + v * 0.8) * dt)
			# As it comes to a stop in front of it (the last 10 m/s), it steers
			# across its lane, so it stops angled across it.
			var into := clampf(1.0 - v / 10.0, 0.0, 1.0) if s > ws + CAR_LEN else 0.0
			arrest.into = maxf(float(arrest.get("into", 0.0)), into)   # (never back)
			into = float(arrest.into)
			if into > 0.0:
				x = wx + float(arrest.get("pass", 1.0)) * 2.4 * into
			if absf(s - target) < 2.0 and v < 2.0:
				arrest.phase = "park"
				arrest.hold = float(arrest.get("hold", 0.0)) + dt
				if arrest.hold >= ARREST_HOLD:
					arrest.phase = "fined"
					arrest.t = 0.0
					var pts := BUST_POINTS + 10000.0 * (busts - 1)
					_add_score(pts)
					events.append(["speeder_fined", int(pts)])
		"fined":
			v = move_toward(v, 0.0, 20.0 * dt)
			if float(arrest.t) >= ARREST_FINE_HOLD:
				arrest.phase = "leave"
				arrest.t = 0.0
				# Off the way it's facing: into the next lane that way.
				var dir := -arrest_side
				var to := wx + dir * 3.75
				if absf(to) > Track.LANES[3] + 0.1:
					to = wx - dir * 3.75
				arrest.leave_x = to
		"leave":
			# D-473: pulls away along its nose: forward and across at once,
			# straightening as it picks up speed and reaches the lane.
			v = move_toward(v, 14.0, 9.0 * dt)
			x = move_toward(x, float(arrest.leave_x), minf(5.0, 0.5 + v * 0.6) * dt)
			if absf(x - float(arrest.leave_x)) < 0.05 and v > 8.0:
				arrest = {}
				arrest_swing = 0.0
				gear = Gear.LOW
				_next_speeder_t = NEXT_WAIT
				events.append(["arrest_done"])
	# D-473: the heading follows the motion: turned by how fast it moves
	# across against how fast it rolls forward (held while it stands still).
	var lat := (x - x0) / maxf(dt, 0.0001)
	if absf(lat) > 0.15 or v > 0.5:
		var ang := atan2(absf(lat), maxf(v, 0.5)) / (PI * 0.5)
		if absf(lat) > 0.15:
			arrest_side = -signf(lat)
		arrest_swing = move_toward(arrest_swing, clampf(ang, 0.0, 0.8), 2.0 * dt)
	rpm = revs()
	throttle = 0.0
	braking = v > 2.0 and str(arrest.get("phase", "")) != "leave"
	s += v * dt


## A new stage in a pursuit: no time, no gate; the stage count goes on.
func _pass_stage() -> void:
	checkpoints += 1
	next_checkpoint += CHECKPOINT_EVERY
	events.append(["stage", checkpoints + 1])
