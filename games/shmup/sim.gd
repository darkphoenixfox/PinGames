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
const PLAYER_MAX_SPEED := 8.075    # u/s: D-882 15 % slower than 9.5
const PLAYER_ACCEL := 70.0
const PLAYER_STOP := 90.0
const PLAYER_HIT := Vector2(0.17, 0.22)    # the hit box: far smaller than the jet (half sizes)
const PLAYER_BODY := Vector2(0.3, 0.45)    # against planes, a little bigger
const CATCH := Vector2(0.75, 0.7)          # pick-ups are caught generously (half sizes)

const SCROLL_SPEED := 2.0          # u/s the ground slides down the screen (a stage's "speed" says its own, D-553)
const SPEED_ACCEL := 2.2           # u/s2: how fast the jet changes speed
const TAKEOFF_SPEED := 7.0         # the take-off run's top speed
const BULLET_BOOST := 1.28         # D-590: a bit faster again (was 1.15)
const BULLET_FASTER := 1.05        # D-721
const BULLET_PER_STAGE := 0.02     # D-721: more, for each stage before this one
## D-868: past stage 7 bullets speed up half as much a stage as before it (1 %,
## not D-721's 2 %; D-866 had it 5 %): speed is what a person cannot keep up with.
const BULLET_PAST_7 := -0.01
const FIRE_BOOST := 1.75           # D-609: every enemy fires this much more often (D-590: 1.4)
const LIVES := 3                   # D-590: jets per game
const LIVES_MAX := 5               # D-674: 1UPs can take it past that, to this many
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
## D-864: a bomb takes a share of what an enemy has at full strength (its own
## hit points: stage, round and difficulty all in), never a fixed amount: all
## of a small one, BOMB_BIG of a big one (BOMB_SURVIVORS), BOMB_BOSS of a boss.
## (D-609 was 16 for the big ones and 45 for a boss, whatever their armour.)
const BOMB_BIG := 0.8
const BOMB_BOSS := 0.1
const BOMB_SURVIVORS := ["bomber", "raider", "gunboat"]   # D-657
const BOMB_SAFE := 2.2             # s of invulnerability after a bomb
const BOMB_CLIMB := 0.6            # D-604: s the jet takes to climb high with it (D-609: it loops on the way, was 0.45)
const BOMB_FALL := 0.6             # D-604: s the bomb then falls to the middle of the field
const BOMB_BLAST := 1.0            # s its blast takes to sweep the screen
const BOMB_DESCEND := 0.6          # D-605: s the jet then takes to come back down
const BOMB_EARLY := BOMB_BLAST     # D-854, D-855: the jet starts down as the bomb goes off (it stayed up to the blast's end)
const BOMB_TOTAL := BOMB_CLIMB + BOMB_FALL + BOMB_BLAST - BOMB_EARLY + BOMB_DESCEND
## D-908: the lance's bomb is a beam from its nose. Every bullet goes as it
## starts; then it burns what is ahead of the jet, which still steers, slowly:
## a small enemy at once, a big one LANCE_BIG of its full strength and a boss
## LANCE_BOSS of it if held on it all along. What is off to the side is left.
const LANCE_TIME := 2.4            # s it burns
const LANCE_HALF := 1.5            # its half width (D-910: 0.8 at first)
const LANCE_BIG := 1.0
const LANCE_BOSS := 0.2
const LANCE_STEER := 0.55          # of the jet's speed across, while it burns
const LANCE_SAFE := 1.2            # s of invulnerability after it
const BOMB_AT_Y := -1.0            # D-604: where it lands: the middle of what the screen shows

const ROLL_TIME := 1.8             # s a barrel roll lasts: nothing can hurt the jet in it (D-558; D-562: was 0.6)
const ROLL_REFLECT := 0.75         # D-659: how near the rolling jet a bullet is thrown back
const REFLECT_DMG := 3
const REFLECT_SPEED := 3.0         # D-680: times the bullet's own speed (D-695: 4, was 2; D-700: a quarter off)
const REFLECT_START := 0.05        # D-700: of that speed, as it is thrown back
const REFLECT_RAMP := 0.45         # ... and s to reach all of it
const ROLL_COOLDOWN := 5.0         # s from the start of one roll to the next
## The jet's shield (D-563), in place of spare jets: 3 levels. A hit takes
## some of it; it then slowly comes back, but only up to the top of the
## levels that still hold something: a level emptied is lost until a pick-up
## gives one back. With nothing left the jet is lost, and that is the game.
const SHIELD_LEVELS := 3
const DMG_BULLET := 0.5            # of a level: a ball
const DMG_SHELL := 0.8             # an artillery or boss shell
const DMG_BEAM := DMG_BULLET * 3.0 # D-743: a boss's beam, each time it catches the jet
const DMG_CRASH := 1.2             # flying into an aircraft
const SHIELD_REGEN := 0.1          # levels a second
const SHIELD_REGEN_DELAY := 2.5    # s after a hit before it starts to come back
const HIT_SAFE := 1.5              # s safe after a hit (it blinks) (D-717: a quarter less; was 2)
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
const LAND_LOCK := 0.66            # D-609: of the approach; from there the jet is committed, no more steering (D-906: was 0.8)
## D-906: a jet never flies through what stands about the landing zone. Off
## the line it stays at LAND_CLEAR (of the full height), over everything, and
## only comes down over the deck. One too far out to reach the strip by
## LAND_LOCK at LAND_REACH u/s is waved off there and then: it is flown across,
## high, and down. Committed, every jet is brought into the zone's LAND_LANE
## (how far off the line, left and right, nothing is in its way) before it
## reaches the carrier's tower: by LAND_IN of the approach, LAND_IN_FAR from far off.
const LAND_CLEAR := 0.95
const LAND_REACH := 6.0
const LAND_IN := 0.8
const LAND_IN_FAR := 0.86
const LAND_LANE := {"carrier": Vector2(-0.1, 0.0), "strip": Vector2(-0.9, 0.9)}
const LAND_CLIMB := 2.0            # 1/s: the quickest its height changes
const FLANK_TO_Y := -1.5           # D-612: the flights from the sides fly to the field's middle, here, first
const FLANK_FLOOR_STEP := 0.0625   # D-868: 3.5 s to 3.0 by stage 15 (D-857: to 2.5)
const FLANK_EVERY := 6.5           # D-609: s between flights that come in from the sides (less each stage)
const BEAM_CHARGE := 1.5           # D-609: s a boss's beam charges (seen coming)
const BEAM_TIME := 1.3             # s it then burns
const BEAM_HALF := 0.5             # its half width
const BEAM_LOCK := 0.35            # D-751: s before it fires that a tracking beam stops following the jet
const ORBIT_Y := PLAYER_Y - 0.9     # D-615: the middle of the circles power-ups make at the bottom
const ORBIT_R := Vector2(1.7, 1.1)  # their half width and half height
const ORBIT_LAP := 3.2              # s a lap
const ORBIT_STAY := 12.0            # s one stays before it falls away
## D-763 (director's sketch): it shows up high in the top of the view (the
## view draws it twice its size), comes down quickly to its place, then turns
## inwards, towards the middle, and flies on up and off the top.
const BOMBER_HOLD_Y := -2.9        # where its dive ends and its U-turn starts (D-736: -1.0)
const BOMBER_MID_X := 1.9          # ... no further than this from the middle of the view (D-736: 1.2)
const BOMBER_FROM_Y := -9.4        # D-767: where it shows up: high, only its nose in from the top edge (drawn twice its size, it is 4 long; D-763: -6.0)
const BOMBER_DIVE := 1.2           # s its dive takes (slowing to BOMBER_SPEED; was 2.0)
## D-763: a pair comes down at once, side by side across the middle, and both
## turn the same way, one U-turn inside the other: the outer one stops higher
## and turns wider and deeper, so their paths never cross; the inner one is
## round its turn and gone up before the outer one passes under where it was.
## D-767: both show up at once, noses in from the top edge, as far apart as their turns allow.
## [x out from the middle on the side they turn from, where it stops, its turn's half width and depth]
const BOMBER_PAIR := [[2.6, -3.6, Vector2(2.6, 4.6)], [-0.2, -1.6, Vector2(1.0, 1.4)]]
const BOMBER_SPEED := 2.2          # D-736: u/s on the screen through its U-turn, always nose first
const BOMBER_TURN_R := Vector2(1.65, 2.4)  # D-736: the U-turn's half width and depth (down the screen) (D-763: was 1.4, 2.6)
const BOMBER_AWAY := 1.3           # u/s it slows to as it flies on up and off the top
const ONEUP_CHANCE := [0.0, 0.1, 0.3]   # D-631: by jets lost
const STRIP_VIEW := 1.0            # D-629: on the airfield the jet stands this far right of the screen's middle
const SHELL_SPEED := 4.7           # D-614: the big bullets (were 3.3 to 3.4)
const SPIRAL_SPIN := 5.0           # D-613: rad/s a boss's turret spins for its spiral
const SPIRAL_TURNS := 3.0          # D-752: the hovercraft's spinning spiral: whole turns (D-754: 3, was 2)
const SPIRAL_MAIN_DENSE := 2.0     # D-756: ... and fires this many times as often again
const SPIRAL_MAIN_PACE := 1.5      # D-754: ... and it spins (and fires) this much faster than SPIRAL_SPIN
const SPIRAL_STEP := 0.37          # rad a boss's spiral turns between shots
const ZONE_AHEAD := 21.0           # how far ahead the landing zone is when the approach starts
const CARRIER_FROM_Y := PLAYER_Y - ZONE_AHEAD   # where on screen its landing spot is then
const LAND_SPEED := 2.0 * ZONE_AHEAD / LANDING_TIME   # the approach starts at this speed and brakes to a stop
const DECK_HALF := 1.5             # the deck's half width: outside it is a wave-off
## D-610: a zone's landing spot, from its take-off spot (x to the right, y
## astern), and the way its landing strip points (rad, to the right of
## straight ahead). The carrier's two are apart: the jet lands on the angled
## strip aft and taxis forward to the catapult. `carrier_x` / `carrier_y`
## are the take-off spot.
const ZONE_LAND := {"carrier": Vector2(-0.12, 5.45), "strip": Vector2.ZERO}   # D-612: the straight strip, astern of the catapult
const STRIP_YAW := {"carrier": 0.0, "strip": 0.0}
const TAXI_FROM := 1.2             # s after touch-down the taxi starts
const TAXI_TO := 4.4               # and ends, on the take-off spot
const LAND_PERFECT := 0.22
const LAND_GOOD := 0.6
const LAND_BONUS := {"perfect": 10000, "good": 5000, "rough": 1000, "miss": 0}
const BOMB_BONUS := 1000

const MEDAL_VALUES := [100, 200, 300, 500, 1000, 2000, 3000, 5000, 10000]
const EXTRA_LIFE_AT := [50000, 150000, 400000]
## D-900: points for flying well. A flight shot down whole pays FLIGHT_BONUS
## times the chain (whole flights in a row, FLIGHT_CHAIN_MAX at most); one
## plane getting away ends the chain. A bullet thrown back by a roll pays, a
## shell twice. A stage flown without a hit pays at the landing.
const FLIGHT_BONUS := 500
const FLIGHT_CHAIN_MAX := 10
const THROWN_BONUS := 100
const THROWN_STAGE_MAX := 10000   # ... at most this much a stage: a boss left alive is not to be farmed
const NO_DAMAGE_BONUS := 20000
## D-884: the main guns are pick-ups: P red (the spread: wider with each level),
## D blue (the lance's: one harder line), G green (shots that chase the enemies,
## each one weak). S is the shield, in its own capsule.
const GUNS := ["P", "D", "G"]
const DROP_CYCLE := ["P", "S", "D", "H", "K", "G", "B", "P", "S"]
## D-885: a gun capsule turns Vulkan, Laser, Smart in turn while it is out: s each one shows.
const GUN_CYCLE := 4.0

## D-611: hard is what normal was in D-609. "hp": the enemies' hit points
## (not the bosses'); "flank": how much longer between the flights from the sides.
const DIFFICULTIES := {
	# D-772: harder all round (the director): was hp 0.4 / 0.7 / 1.0, rate 0.5 / 0.8 / 1.0,
	# bullet 0.75 / 0.9 / 1.0, flank 2.0 / 1.4 / 1.0.
	"easy": {"damage": 0.7, "bullet": 0.8, "rate": 0.6, "hp": 0.5, "flank": 1.8, "rolls": 1, "roll_cd": 5.0},
	# D-800: normal halfway between easy and D-772's normal (damage 1.0, bullet 0.95,
	# rate 0.95, hp 0.85, flank 1.2, roll_cd 8.0), which the director found nearer hard.
	"normal": {"damage": 0.85, "bullet": 0.88, "rate": 0.78, "hp": 0.68, "flank": 1.5, "rolls": 2, "roll_cd": 6.5},
	# D-848: hard's enemies are armoured as normal's (hp was 1.15); they fire more often
	# (rate was 1.15) and the side flights come sooner (flank was 0.85) to make up for it.
	"hard": {"damage": 1.0, "bullet": 1.05, "rate": 1.3, "hp": 0.68, "flank": 0.7, "rolls": 3, "roll_cd": 10.0},   # D-661: rolls held
}
const DIFFICULTY_ORDER := ["easy", "normal", "hard"]
## D-769: the jets to choose from. "speed": how fast it moves across and up
## the screen; "hurt": how much of each hit it takes; "gap": s between its
## shots, times FIRE_INTERVAL; "focus": its gun is one narrow line that hits
## harder with each level, not wider (LANCE_DMG, per shot).
## D-884: "gun": what it starts with (a pick-up changes it).
const JETS := {
	"eagle": {"speed": 1.0, "hurt": 1.0, "gap": 1.0, "focus": false, "gun": "P", "bomb": "blast"},
	"lance": {"speed": 1.25, "hurt": 1.4, "gap": 1.0, "focus": true, "gun": "D", "bomb": "beam"},
}
const BLUE_GAP := 1.5          # D-884: the blue gun's shots come this much slower (was the lance's "gap")
const GREEN_GAP := 1.5         # D-904: Smart fires as often as the Laser (D-886: 2.0)
## D-905: what one Smart shot does at each level: a level adds shots, each one weaker (D-904: 1.5 to 2.0; D-886: 0.5). Parts of a point add up on an enemy.
const GREEN_DMG := [2.0, 1.0, 0.75, 0.75, 1.0]
const HOME_RADIUS := 0.23      # D-886: a Smart shot only turns towards an enemy this near: this share of the play area's width
const HOME_TURN := 4.0         # D-884: rad/s a green shot can turn, plus HOME_TURN_LEVEL for each level
const HOME_TURN_LEVEL := 0.9
## The green gun at each weapon level: [across from its nose, degrees off straight].
const GREEN_SHOTS := [
	[[0.0, 0.0]],
	[[-0.14, -6.0], [0.14, 6.0]],
	[[-0.2, -10.0], [0.0, 0.0], [0.2, 10.0]],
	[[-0.3, -16.0], [-0.1, -5.0], [0.1, 5.0], [0.3, 16.0]],
	[[-0.36, -22.0], [-0.18, -10.0], [0.0, 0.0], [0.18, 10.0], [0.36, 22.0]],
]
const JET_ORDER := ["eagle", "lance"]
## The lance's shots at each weapon level: [across from its nose, damage]. A
## shot every 0.183 s: 11, 16, 27, 44 and 66 a second (the eagle's 8, 16, 25,
## 49 and 82, most of the last two off to the sides).
const LANCE_SHOTS := [
	[[0.0, 2]],
	[[0.0, 3]],
	[[-0.09, 2], [0.09, 3]],
	[[-0.1, 4], [0.1, 4]],
	[[-0.14, 4], [0.0, 4], [0.14, 4]],
]

## hp, half size (x, y), score, ground (scrolls with the scenery, can't be
## flown into), medals dropped.
const KINDS := {
	"fighter": {"hp": 3, "half": Vector2(0.36, 0.36), "score": 100, "ground": false, "medals": 0},
	"heli": {"hp": 9, "half": Vector2(0.4, 0.42), "score": 300, "ground": false, "medals": 0},
	"bomber": {"hp": 45, "half": Vector2(1.15, 0.8), "score": 2000, "ground": false, "medals": 0},
	"tank": {"hp": 8, "half": Vector2(0.42, 0.5), "score": 400, "ground": true, "medals": 1},
	"artillery": {"hp": 14, "half": Vector2(0.5, 0.5), "score": 600, "ground": true, "medals": 1},
	"gunboat": {"hp": 26, "half": Vector2(0.42, 1.25), "score": 1500, "ground": true, "medals": 3},
	# D-650: a small kamikaze quadcopter: it does not shoot, it flies into the jet.
	"drone": {"hp": 1, "half": Vector2(0.135, 0.135), "score": 150, "ground": false, "medals": 0},
	# D-650: a mid-level enemy: it comes up from behind us, nose north, and its two body turrets fire back.
	# D-698: the desert tank's rocket: fired and forgotten, it flies straight; it can be shot down.
	"rocket": {"hp": 2, "half": Vector2(0.14, 0.3), "score": 100, "ground": false, "medals": 0},
	# D-775: a fast patrol boat (it runs with us, weaving, and fires fans of three) and a missile
	# truck (it stands, and fires rockets at the jet, which can be shot down).
	"patrol": {"hp": 12, "half": Vector2(0.36, 1.0), "score": 800, "ground": true, "medals": 1},
	"sam": {"hp": 10, "half": Vector2(0.34, 0.62), "score": 700, "ground": true, "medals": 1},
	"raider": {"hp": 34, "half": Vector2(0.62, 1.3), "score": 1500, "ground": false, "medals": 2},
	"roof": {"hp": 10, "half": Vector2(0.4, 0.4), "score": 600, "ground": true, "medals": 1},   # D-789: a gun on a roof
}
## D-772: other kinds of the ordinary enemies, in their own colours (the
## view's): "hp" and "score" times the plain one's. An ace fighter fires three
## at a time; a heavy gunship a fan of five; a heavy tank two shells; a
## stinger drone does not ram: it hovers and shoots.
const SKINS := {
	"ace": {"hp": 2.0, "score": 3},
	"heavy": {"hp": 2.5, "score": 3},
	"sting": {"hp": 3.0, "score": 2},
}
## D-772: more waves for each stage, on top of its script (merged by time):
## "aces" three ace fighters that swoop, "gunships" a heavy helicopter,
## "heavies" two heavy tanks, "stingers" five drones that hover and shoot,
## "cross" two corkscrew lines at once, one from each side, "wall" a row of
## drones straight down the screen with a gap to fly through.
const EXTRA_WAVES := [
	[[16.0, "patrol", 1.5, {}], [20.3, "wall", 0.0, {}], [30.5, "patrol", -1.5, {}], [46.5, "cross", 1.0, {}], [51.5, "patrol", 0.0, {}]],
	[[19.8, "aces", 1.0, {}], [31.0, "wall", 0.0, {}], [40.5, "heavies", -1.5, {}], [51.5, "stingers", 0.0, {}],
		[17.0, "sams", 2.6, {}], [37.5, "sams", -2.6, {}]],
	[[16.5, "stingers", 1.0, {}], [30.0, "aces", -1.0, {}], [36.5, "heavies", 1.5, {}], [49.5, "cross", 1.0, {}], [54.0, "gunships", 0.0, {}],
		[13.5, "sams", 2.4, {}], [46.5, "sams", -2.4, {}]],
	[[8.0, "aces", -1.0, {}], [19.5, "wall", 0.0, {}], [33.0, "gunships", 1.0, {}], [41.5, "stingers", -1.0, {}], [48.0, "heavies", 0.0, {}], [63.0, "cross", 1.0, {}],
		[15.0, "sams", 2.2, {}], [38.5, "sams", -2.2, {}], [58.5, "sams", 2.2, {}]],
	[[8.0, "stingers", 0.0, {}], [17.5, "heavies", 1.5, {}], [28.5, "aces", 1.0, {}], [33.0, "gunships", -1.0, {}], [47.5, "wall", 0.0, {}],
		[56.5, "cross", 1.0, {}], [65.5, "aces", -1.0, {}], [12.5, "sams", 0.0, {}], [38.0, "sams", -2.5, {}], [50.5, "sams", -1.0, {}]],
	[[5.0, "aces", 1.0, {}], [15.0, "wall", 0.0, {}], [24.5, "gunships", 0.0, {}], [30.5, "heavies", -1.5, {}], [41.5, "stingers", 1.0, {}],
		[49.0, "cross", 1.0, {}], [56.5, "aces", -1.0, {}], [61.0, "heavies", 1.5, {}],
		[11.5, "sams", 0.0, {}], [34.0, "sams", 2.5, {}], [53.0, "sams", -2.5, {}]],
	[[8.5, "aces", 1.0, {}], [11.0, "stingers", 0.0, {}], [19.5, "gunships", 0.0, {}], [24.0, "heavies", 0.0, {}], [28.5, "wall", 0.0, {}],
		[35.0, "cross", 1.0, {}], [41.5, "aces", -1.0, {}], [46.0, "gunships", 1.5, {}], [52.5, "stingers", -1.0, {}], [57.0, "heavies", -1.0, {}],
		[66.5, "wall", 0.0, {}], [70.0, "aces", 1.0, {}],
		[6.0, "sams", -1.2, {}], [16.5, "sams", 1.2, {}], [31.5, "sams", -1.2, {}], [44.0, "sams", 1.2, {}], [61.0, "sams", 0.0, {}],
		[10.5, "roofs", -1.0, {}], [26.0, "roofs", 1.0, {}], [42.5, "roofs", -1.0, {}], [57.5, "roofs", 1.0, {}], [67.0, "roofs", -1.0, {}]],   # D-789
]
const PATROL_SPEED := 1.0          # D-775: u/s a patrol boat makes up the screen against the scroll
const TANK_SPEED := 0.7            # D-671: u/s a tank drives over the ground, the way it points
const TANK_SWING := 0.75           # rad it steers either side of straight down the screen
const TANK_WEAVE := 0.8            # how fast it goes from one side to the other
const TANK_TURN := 1.1             # rad/s its hull can turn
const DRONE_SPEED := 4.44          # u/s; DRONE_TURN rad/s it can turn onto the jet
const DRONE_TURN := 1.9
const RAIDER_HOLD_Y := -2.6        # where a raider stays, firing back
const RAIDER_STAY := 9.0           # s there, then it flies on
const RAIDER_FROM_Y := HALF_H + 3.0   # D-736: it comes in high, nose up, just under the bottom edge...
const RAIDER_START_Y := 4.0        # ... and comes down to its height by here (three quarters down the screen)
## D-789: it rushes in (17 u/s, five times the old 3.4) and slows all the way
## to a stop at RAIDER_HOLD_Y: RAIDER_IN s from under the bottom edge (was about 4).
const RAIDER_IN := 1.6
## s of that it is high, out of the fight: until the curve passes RAIDER_START_Y
## (RAIDER_IN * (1 - sqrt((START - HOLD) / (FROM - HOLD)))).
const RAIDER_DIVE := 0.485
const RAIDER_GUNS := [Vector2(-0.2, 0.35), Vector2(0.2, 0.35)]   # its turrets, from its middle
## D-789: AA guns on the roofs of the metropolis. Where on the ground the
## building stands (`g`), how high its roof is (`roof_h`, the view's units
## above the ground; the view sets both to a real building's when it is
## seen), and so where the gun is seen: a roof is nearer the camera than the
## street, so it is further out from the middle and slides by faster.
const ROOF_X := 3.8                # across, on the ground: the boulevard side of the first row of buildings
const ROOF_H := 2.0                # a roof's height until the view says
const ROOF_STAGGER := 3.0          # the second gun of a wave, this much further up the route
const GROUND_EYE := 39.0           # the camera's height above the ground (game.gd: CAM_HEIGHT - GROUND_Y)
## Stage bosses: kind, hp, half size, ground, the y it holds at, how far it
## sways, and its arena (D-552): "sea" bosses are fought over open water,
## "land" and "air" ones over the stage's own scenery.
const BOSSES := [
	{"kind": "battleship", "hp": 450, "half": Vector2(1.1, 3.9), "ground": true, "hold_y": -3.6, "sway": 1.6, "arena": "sea",
		"gun": Vector2(0.0, 2.84), "reach": 1.04, "side": Vector2(0.76, 0.45), "side_reach": 0.42, "attacks": [5, 6, 7, 3, 13],   # D-771: and a ring
		# D-613: the director's model: its turrets, each aimed on its own: where
		# (from the middle), how long its barrels are, how far apart (0: one line of fire).
		# 0, 1: the two triple turrets at the bow; 2: the triple turret aft; 3, 4: the small ones.
		# D-761: and how high its muzzles stand (the turret's place, plus its barrels' height at its size).
		"mounts": [[Vector2(0.0, -2.49), 1.04, 0.18, 2.62], [Vector2(0.0, -1.47), 1.04, 0.18, 2.07], [Vector2(0.0, 2.84), 1.04, 0.18, 1.05],
			[Vector2(0.76, 0.45), 0.6, 0.0, 1.8], [Vector2(-0.76, 0.45), 0.6, 0.0, 1.8]], "main": 2},
	# D-697: the director's desert tank: its main turret amidships, a small one in each corner ring.
	{"kind": "desert_tank", "hp": 600, "half": Vector2(1.77, 2.04), "ground": true, "hold_y": -4.6, "sway": 2.0, "arena": "land",
		"gun": Vector2(0.0, 0.0), "reach": 0.9, "side": Vector2(1.2, 1.23), "side_reach": 0.7, "attacks": [8, 2, 9, 15, 16],   # D-771: a pincer and a curtain (was a second run of streams)
		"gun_h": 1.82, "side_h": 1.14},   # D-698: rockets from its main turret, no beam
	{"kind": "flying_wing", "hp": 750, "half": Vector2(3.0, 0.9), "ground": false, "hold_y": -5.2, "sway": 1.2, "arena": "air",
		"gun": Vector2(0.0, -0.1), "reach": 0.88, "side": Vector2(1.9, 0.35), "side_reach": 0.6, "attacks": [0, 1, 17, 3, 4, 14],   # D-761: the turrets' barrels; D-771: a helix (was streams), sniper volleys
		"spiral_side": true, "beam_long": 2.0},   # D-740: its spiral comes from one wing turret, spinning, the other side each time
	# D-652: stages 4 to 6 (forest, ruined city, snowy mountains): the fortress and the wing again, stronger and
	# with their attacks in another order, then a last fortress with every attack.
	# D-731: the forest's: the director's gunship (a helicopter), nose towards us: the gun in its nose
	# ("gun"), a small turret in the ring at each wing tip ("side"). It took the second fortress's place
	# (D-721: 1000 hit points, the spiral twice a round).
	{"kind": "heli_boss", "hp": 1000, "half": Vector2(1.5, 2.2), "ground": false, "hold_y": -4.8, "sway": 2.4, "arena": "air",
		"gun": Vector2(0.0, 1.9), "reach": 0.6, "side": Vector2(1.59, 0.17), "side_reach": 0.43, "attacks": [2, 0, 3, 12, 16, 14, 3], "dodge": true, "spiral_side": true},   # D-771: a curtain (was the wide fan), sniper volleys;   # D-748: a stream of bullets (12), not the beam
	# D-704: the city's: the director's tracked base with a robot standing in its ring. The robot turns
	# (`aim_rate`, rad/s); "side": its two vulcan cannons, out from its middle, and how far ahead their
	# muzzles are; "gun": its shoulder laser (`gun_side`: out from its middle), for the beam.
	{"kind": "mecha_tank", "hp": 950, "half": Vector2(1.5, 1.9), "ground": true, "hold_y": -4.6, "sway": 2.4, "arena": "land",
		"gun": Vector2(0.0, 0.0), "reach": 1.05, "gun_side": 0.59, "gun_h": 2.7,
		"side": Vector2(0.94, 0.0), "side_reach": 1.0, "side_h": 1.7, "aim_rate": 5.0, "attacks": [10, 11, 4, 13, 11],   # D-771: a ring from its laser, and a second burst
		"beam_track": true},   # D-751: its laser follows the jet while it charges
	# D-672: the last one is the director's hovercraft: a triple turret amidships, a gun at each corner.
	{"kind": "hovertank", "hp": 1100, "half": Vector2(1.62, 2.69), "ground": true, "hold_y": -4.6, "sway": 2.6, "arena": "land",
		"gun": Vector2(0.0, 0.0), "reach": 0.92, "side": Vector2(0.975, 1.84), "side_reach": 0.7, "attacks": [0, 3, 17, 4, 1, 15, 13],   # D-771: a helix (was streams), a pincer, a ring
		"gun_h": 1.29, "side_h": 0.99, "barrels": 0.156,   # D-762: its triple turret's barrels, apart   # D-761: measured on the turrets, at their places and sizes (it fired from 1.3 out, on the ground)
		"beam_track": true, "spiral_main": true,
		"rear": Vector2(0.975, -1.84)},
	# D-770: the metropolis's, and the last of all: a flying fortress. A triple turret amidships ("gun"),
	# a gun at each corner ("side": the front two; "rear"). Rings of fire with a gap (13), a curtain of
	# shells with a gap that walks (16), a double helix from its front guns (17), and the old ones.
	# D-775: its own model: a long hull with four engine pods; its guns are where the view mounts them.
	# D-789: 2100 hit points (was 1400).
	{"kind": "citadel", "hp": 2100,"half": Vector2(2.6, 3.1), "ground": false, "hold_y": -4.3, "sway": 1.4, "arena": "air",
		"gun": Vector2(0.0, 1.0), "reach": 0.92, "barrels": 0.156, "side": Vector2(2.0, 2.0), "side_reach": 0.7,
		"gun_h": 1.25, "side_h": 1.145,
		"attacks": [0, 17, 13, 14, 16, 4, 3, 15, 13], "beam_track": true, "spiral_main": true, "rear": Vector2(2.3, -0.3)},   # D-764: its two rear corner guns fire too   # D-751: its laser follows the jet; D-752: its spiral, one stream from the turret as it spins
]
## D-611: "gun": the boss's main turret, from its middle, and "reach" how
## long its barrels are: it fires from their tips, wherever they point.
## "side" / "side_reach": the same for its two side turrets (the streams).
## "attacks": what it does, in turn: 0 aimed fans, 1 a wide slow fan,
## 2 streams from the side turrets, 3 a spiral, 4 the beam. D-613, for a
## boss with "mounts": 5 a salvo of three shells from each bow turret, 6 fast
## small fire from the small turrets, 7 long bursts of three from the aft
## turret; its spiral (3) is the aft turret spinning as it fires.
const BOSS_SCORE := 10000

## Stage scripts: [seconds into the stage, wave, x, options]. Scenery: the
## view's business; the name is a translation-key suffix. A wave with
## "drop" leaves a power-up when its whole group is shot down. "speed": the
## u/s the stage flies at (D-553); a "speed" wave changes it on the way.
## D-614: "tough" multiplies its enemies' hit points (not its boss's) and
## "rate" how often everything in it fires: the later stages are harder.
## D-899: "boss_rate" multiplies its boss's fire on top of that (1 if not given),
## so that the boss fights get harder evenly from stage to stage; "wave_rate"
## the same for the enemies before it.
const STAGES := [
	{"scenery": "ocean", "speed": 2.0, "waves": [
		[1.5, "v", 0.0, {}], [5.0, "line", -1.0, {}], [8.5, "line", 1.0, {"drop": true}],
		[12.0, "gunboat", -2.0, {}], [14.0, "v", 2.0, {}], [17.5, "helis", 0.0, {}], [19.5, "drones", 2.0, {}],
		[21.0, "swoop", -1.0, {}], [23.0, "swoop", 1.0, {}], [26.0, "gunboat", 2.2, {}],
		[28.0, "bomber", 0.0, {}], [31.0, "speed", 2.7, {}], [33.0, "line", -1.0, {}], [35.0, "line", 1.0, {}], [36.5, "drones", -2.0, {}],
		[38.0, "gunboat", -1.0, {}], [39.5, "gunboat", 2.4, {}], [42.0, "v", -2.0, {"drop": true}],
		[45.0, "helis", 1.5, {}], [48.5, "swoop", 1.0, {}], [50.0, "v", 0.0, {}],
		[53.0, "bomber", -1.8, {}], [55.0, "line", 1.0, {}], [58.0, "boss", 0.0, {}]]},
	{"scenery": "desert", "speed": 2.6, "tough": 1.5, "rate": 1.25, "waves": [
		[1.5, "line", -1.0, {}], [4.0, "v", 1.5, {"drop": true}], [7.0, "drones", 0.0, {}], [9.0, "tanks", -2.0, {}],
		[11.0, "tanks", 2.0, {}], [13.0, "swoop", -1.0, {}], [15.5, "artillery", 0.0, {}],
		[18.0, "helis", -1.0, {}], [21.5, "tanks", 0.0, {}], [23.0, "v", -2.0, {}], [24.5, "raider", 2.5, {}],
		[26.0, "bomber", 1.5, {}], [28.0, "speed", 3.3, {}], [29.0, "artillery", -2.8, {}], [29.5, "artillery", 2.8, {}],
		[32.5, "line", 1.0, {"drop": true}], [35.0, "tanks", 2.5, {}], [36.5, "tanks", -2.5, {}],
		[39.0, "helis", 0.0, {}], [42.0, "swoop", 1.0, {}], [43.5, "swoop", -1.0, {}], [44.5, "drones", -2.0, {}],
		[46.0, "artillery", 0.0, {}], [47.5, "tanks", -1.5, {}], [50.0, "bomber", -1.5, {}],
		[53.0, "v", 0.0, {}], [55.0, "line", -1.0, {}], [57.0, "speed", 2.4, {}], [59.0, "boss", 0.0, {}]]},
	# D-656: thinned. One air group at a time, never two big planes together,
	# and a breath before and after each bomber or raider.
	{"scenery": "jungle", "speed": 2.2, "tough": 1.6, "rate": 1.15, "waves": [
		[1.5, "swoop", 1.0, {}], [4.0, "swoop", -1.0, {"drop": true}], [7.5, "raider", -2.5, {}], [10.5, "artillery", -2.5, {}],
		[12.0, "tanks", 1.5, {}], [14.5, "helis", 0.0, {}], [18.0, "v", -1.5, {}], [21.0, "drones", 0.0, {}],
		[23.0, "tanks", -2.5, {}], [24.5, "artillery", 2.5, {}], [27.0, "bomber", 0.0, {}],
		[32.0, "line", -1.0, {}], [35.0, "helis", 2.0, {}],
		[38.5, "raider", 2.5, {}], [41.5, "tanks", 0.0, {}], [43.0, "artillery", -1.5, {}],
		[45.0, "swoop", -1.0, {"drop": true}], [48.0, "v", 0.0, {}],
		[51.5, "bomber", 2.0, {}], [56.0, "drones", 2.0, {}], [58.0, "tanks", 2.0, {}],
		[60.0, "line", -1.0, {}], [63.0, "swoop", 1.0, {}], [68.0, "boss", 0.0, {}]]},
	# D-652: three more stages.
	# D-658: stages 4 to 6 thinned like stage 3 (D-656). A big plane (bomber,
	# raider) comes alone or as a pair of the same kind together, and 9 s or
	# more pass before the next; other groups keep 2 s apart.
	{"scenery": "forest", "speed": 2.4, "tough": 1.7, "rate": 1.25, "waves": [
		[1.5, "v", 0.0, {}], [4.0, "drones", -2.0, {}], [6.5, "tanks", 2.0, {}], [9.0, "line", 1.0, {"drop": true}],
		[11.5, "artillery", -2.0, {}], [13.5, "helis", 1.0, {}], [17.0, "raider", 2.5, {}], [21.5, "swoop", -1.0, {}],
		[24.0, "tanks", -2.5, {}], [26.0, "drones", 1.5, {}], [29.5, "bomber", -2.0, {"pair": true}], [29.5, "bomber", 2.0, {"pair": true}],
		[35.0, "artillery", 2.6, {}], [37.0, "v", -2.0, {"drop": true}], [40.0, "helis", -1.5, {}],
		[43.0, "tanks", 0.0, {}], [45.5, "raider", -2.5, {}], [50.0, "line", -1.0, {}], [52.5, "drones", 0.0, {}],
		[55.0, "artillery", -1.5, {}], [57.0, "swoop", 1.0, {}], [60.5, "bomber", 1.8, {}],
		[65.0, "v", 0.0, {}], [67.5, "line", 1.0, {}], [72.0, "boss", 0.0, {}]]},
	{"scenery": "city", "speed": 2.5, "tough": 1.8, "rate": 1.3, "waves": [
		[1.5, "drones", 0.0, {}], [4.0, "swoop", 1.0, {}], [6.5, "swoop", -1.0, {"drop": true}], [9.5, "tanks", -2.0, {}],
		[11.5, "tanks", 2.0, {}], [14.0, "raider", -2.5, {}], [14.0, "raider", 2.5, {}], [19.5, "helis", -1.5, {}],
		[22.0, "artillery", 2.5, {}], [24.0, "drones", 2.0, {}], [26.5, "v", -1.5, {}], [30.0, "bomber", 1.5, {}],
		[34.5, "tanks", 0.0, {}], [36.5, "line", 1.0, {"drop": true}], [39.5, "helis", 2.0, {}],
		[42.0, "drones", -1.5, {}], [44.0, "artillery", 0.0, {}], [46.5, "swoop", 1.0, {}],
		[49.0, "tanks", 2.5, {}], [52.0, "bomber", -2.0, {"pair": true}], [52.0, "bomber", 2.0, {"pair": true}], [58.0, "v", 0.0, {}],
		[60.5, "drones", 0.0, {}], [63.0, "raider", 2.5, {}], [67.5, "line", -1.0, {}], [72.0, "boss", 0.0, {}]]},
	{"scenery": "snow", "speed": 2.6, "tough": 1.9, "rate": 1.35, "boss_rate": 0.76, "waves": [
		[1.5, "swoop", -1.0, {}], [3.5, "swoop", 1.0, {"drop": true}], [6.0, "drones", 1.5, {}], [8.0, "artillery", -2.5, {}],
		[10.0, "artillery", 2.5, {}], [12.5, "raider", 2.5, {}], [17.0, "helis", 0.0, {}], [19.5, "tanks", -1.5, {}],
		[21.5, "v", 0.0, {}], [23.5, "drones", -2.0, {}], [26.5, "bomber", -2.0, {"pair": true}], [26.5, "bomber", 2.0, {"pair": true}],
		[32.5, "line", 1.0, {"drop": true}], [35.0, "tanks", 1.5, {}], [37.5, "raider", -2.5, {}], [37.5, "raider", 2.5, {}],
		[43.5, "helis", -2.0, {}], [45.5, "artillery", 0.0, {}], [47.5, "drones", 0.0, {}], [50.0, "tanks", 2.5, {}],
		[52.0, "swoop", -1.0, {}], [54.5, "v", 1.5, {}], [58.0, "bomber", 0.0, {}], [62.5, "drones", 2.0, {}],
		[64.5, "drones", -2.0, {}], [67.0, "line", -1.0, {}], [69.5, "swoop", 1.0, {}], [74.0, "boss", 0.0, {}]]},
	# D-770: the metropolis: the last stage. Its ground units keep to the boulevard (within 2.2 of the middle).
	{"scenery": "metro", "speed": 2.7, "tough": 2.1, "rate": 1.45, "boss_rate": 0.83, "waves": [
		[1.5, "v", 0.0, {}], [3.5, "swoop", -1.0, {"drop": true}], [5.5, "tanks", 1.2, {}], [7.5, "drones", -2.0, {}],
		[9.5, "helis", 0.0, {}], [12.0, "artillery", -1.8, {}], [13.0, "artillery", 1.8, {}], [15.5, "raider", -2.5, {}],
		[15.5, "raider", 2.5, {}], [21.0, "line", 1.0, {"drop": true}], [23.0, "tanks", -1.2, {}], [25.0, "drones", 2.0, {}],
		[27.0, "swoop", 1.0, {}], [30.0, "bomber", -2.0, {"pair": true}], [30.0, "bomber", 2.0, {"pair": true}],
		[36.5, "helis", 1.5, {}], [38.5, "tanks", 0.0, {}], [40.5, "v", -1.5, {"drop": true}], [43.0, "drones", 0.0, {}],
		[45.0, "artillery", 0.0, {}], [47.0, "swoop", -1.0, {}], [49.5, "raider", 2.5, {}], [54.0, "line", -1.0, {}],
		[56.0, "tanks", 1.5, {}], [58.0, "helis", -1.5, {}], [60.5, "drones", 2.0, {}], [62.0, "drones", -2.0, {}],
		[64.5, "bomber", 0.0, {}], [69.0, "v", 1.0, {}], [71.0, "swoop", 1.0, {}], [76.0, "boss", 0.0, {}]]},
]

## D-857: stages 8 to 16. Each flies over two of the first seven lands
## ("lands": indices into STAGES): the first half of the first one's script as
## it is played, then the second half of the other's, its land coming in
## between (a "terrain" wave). It ends with two bosses at once ("bosses":
## indices into BOSSES; the first on the left), each with its own life bar,
## fought over the second land (open sea if one of them is the battleship).
## D-860: always one in the air and one on the ground or the sea, so the one
## flying passes over the other, never into it.
## "speed" and "rate" carry on rising from stage 7's ("rate" by 0.02 a stage, D-868;
## D-857 had 0.04); "tough" stays at stage 7's
## (D-866: TOUGH_MAX; D-864 had it 2.15 to 2.5, D-857 2.2 to 2.9); "boss_hp"
## multiplies DUO_HP's hit points.
const MIXES := [
	{"lands": [0, 1], "bosses": [1, 3], "speed": 2.75, "tough": 2.1, "rate": 1.47, "wave_rate": 1.3, "boss_rate": 1.1, "boss_hp": 1.0},    # 8: sea, desert: crawler, gunship
	{"lands": [2, 0], "bosses": [0, 2], "speed": 2.8, "tough": 2.1, "rate": 1.49, "wave_rate": 1.2, "boss_rate": 0.85, "boss_hp": 1.1},    # 9: jungle, sea: battleship, wing
	{"lands": [3, 4], "bosses": [4, 3], "speed": 2.85, "tough": 2.1, "rate": 1.51, "boss_rate": 0.95, "boss_hp": 1.2},   # 10: forest, city: sentinel, gunship
	{"lands": [5, 6], "bosses": [6, 4], "speed": 2.9, "tough": 2.1, "rate": 1.53, "boss_rate": 0.76, "boss_hp": 1.3},    # 11: snow, metro: citadel, sentinel
	{"lands": [1, 2], "bosses": [5, 2], "speed": 2.95, "tough": 2.1, "rate": 1.55, "boss_rate": 0.9, "boss_hp": 1.4},   # 12: desert, jungle: hovercraft, wing
	{"lands": [4, 0], "bosses": [0, 6], "speed": 3.0, "tough": 2.1, "rate": 1.57, "boss_rate": 0.73, "boss_hp": 1.5},     # 13: city, sea: battleship, citadel
	{"lands": [6, 5], "bosses": [1, 2], "speed": 3.05, "tough": 2.1, "rate": 1.59, "boss_rate": 1.2, "boss_hp": 1.6},   # 14: metro, snow: crawler, wing (D-860)
	{"lands": [5, 3], "bosses": [3, 5], "speed": 3.1, "tough": 2.1, "rate": 1.61, "boss_rate": 0.9, "boss_hp": 1.7},    # 15: snow, forest: gunship, hovercraft
	# D-861: the last stage is a boss rush (it was D-860's desert, metro: citadel, hovercraft).
	{"rush": true, "speed": 3.15, "tough": 2.1, "rate": 1.82, "boss_hp": 1.0},   # 16: every boss of stages 1 to 7, in their order
]
## D-861: the boss rush: s into the stage that the first boss (the ship, at
## sea) is called, and s from one boss going down to the next one's WARNING;
## the next one's land rolls in through that wait.
const RUSH_FIRST := 3.0
const RUSH_GAP := 4.5
## D-857: a boss of a pair has DUO_HP_BASE plus half its own hit points
## (times the stage's "boss_hp"), and fires DUO_RATE as often while its
## partner lives. The two hold DUO_GAP apart (edge to edge) and sway
## together, so they never meet; one beam at a time.
const DUO_HP_BASE := 700
const DUO_RATE := 0.75
const DUO_GAP := 1.2
const DUO_MIN_GAP := 0.6          # however they move (the gunship side-slips): never closer than this
## D-869: the two of a pair are this size (their models, hulls and guns), and
## the one flying is free to cross over the one below. D-872: every boss, alone too.
const BOSS_SIZE := 0.8
const DUO_EDGE := 0.4             # ... the whole field, side to side, this far in from its edges
## D-857: in a mixed stage the second land's ground units wait until its
## ground has come into view (the view puts its edge 20 world units ahead).
const MIX_GROUND_WAIT := 4.5
const MIX_AIR_WAIT := 1.5         # ... and its air waves start this long after the change
const GROUND_WAVES := ["tanks", "heavies", "artillery", "gunboat", "patrol", "sams", "roofs"]

## D-777: all that belongs to one jet and the one who flies it. The names
## below it (`player_x`, `shield`...) are those of `cur`: the pilot being
## worked on, and between steps the first one still in the game.
class Pilot:
	var index := 0
	var out := false             # no jets left: out of the game
	var home_y := PLAYER_Y       # its line: the second stands and lands astern of the first
	var in_left := false         # what its player holds (see `step` and `set_input`)
	var in_right := false
	var steer := 0.0             # D-819: which way its player steers (-1..1), even when held at an edge
	var in_bomb := false
	var in_roll := false
	var in_fire := false         # D-844: the fire button, pressed (it counts with `auto_fire` off)
	var burst: int = 0           # D-844: shots still to come from the last press
	var stage_hits: int = 0            # D-900: hits taken this stage
	var thrown: int = 0                # D-900: points for the bullets this roll has thrown back
	var score: int = 0                 # D-785: its own (the sim's `score` is everyone's together)
	var lives: int = 1                 # one jet (D-563): its shield is what there is to lose
	var jet: String = "eagle":            # D-769: which of JETS is flown (set before `setup`)
		set(v):
			jet = v
			levels = {"P": 0, "D": 0, "G": 0}   # D-884: and the gun it starts with, at level 1
			gun = str(JETS[v].gun) if JETS.has(v) else "P"
	var player_x: float = 0.0
	var player_vx: float = 0.0
	var lift: float = 0.0                # the pad's up and down (-1..1; -1 is up the screen)
	var player_y: float = PLAYER_Y
	var player_vy: float = 0.0
	var axis: float = 0.0                # analog steer (-1..1), added to the buttons
	var axis_digital := false            # D-883: the axis comes from the touch pad's digital stick
	var lift_digital := false            # D-883: up and down come from a D-pad or the touch stick
	var alive: bool = true
	var respawn_t: float = 0.0
	var safe_t: float = 0.0              # invulnerable while > 0
	# D-884, D-886: the main gun in hand (P Vulkan, D Laser, G Smart) and the level
	# of each: 0 is one never taken. `weapon` is the level of the one in hand.
	var levels := {"P": 1, "D": 0, "G": 0}
	var gun: String = "P":
		set(v):
			gun = v
			if int(levels[v]) < 1:
				levels[v] = 1
	var weapon: int:
		get: return int(levels[gun])
		set(v): levels[gun] = v
	var weapon_t: float = 0.0            # D-594: s of the top level left
	var shield: float = float(SHIELD_LEVELS)   # 0..3: what is left, in levels
	var shield_cap: int = SHIELD_LEVELS      # the levels not lost: it recovers up to here
	var _regen_wait: float = 0.0
	var kicks: Array = [false, false]
	var kick_hp: Array = [0, 0]          # D-658: hits each has left (KICK_HP when new)
	var _kick_safe: Array = [0.0, 0.0]   # s before the same one can be hit again
	var roll_t: float = 0.0              # a barrel roll is running while > 0
	var roll_cd: float = 0.0             # s until the next roll is ready (D-661: until one more is)
	var rolls: int = 1                 # D-661: rolls in hand, up to roll_max()
	var roll_dir: float = 1.0            # which way it turns: the way the jet was moving
	var missiles: bool = false          # the homing-missile power-up (D-554)
	var bombs: int = START_BOMBS
	var bomb_hold: float = 0.0           # how long both flippers have been held
	var lance_t: float = 0.0             # D-908: its beam burns while > 0
	var bomb_t: float = 0.0              # a bomb is on its way, or its blast is running, while > 0
	var bomb_at: Vector2 = Vector2.ZERO    # D-604: where it lands
	var bomb_up: float = 0.0             # D-604: 0..1, how high the jet has climbed to drop it (the view's)
	var _bomb_armed: bool = false       # it has not gone off yet
	var _bomb_latched: bool = false     # the hold fired once; let go before the next
	var _fire_t: float = 0.0
	var _kick_t: float = 0.0
	var _missile_t: float = 0.0
	var deck_yaw: float = 0.0            # D-610: the way the jet points on a deck (rad to the right), for the view
	var _taxi_x0: float = 0.0            # where it touched down
	var _locked: bool = false           # D-678: committed to the landing
	var _waved: bool = false            # ... and off the strip then
	var _lock_x: float = 0.0
	var _lock_vx: float = 0.0           # D-906: its speed across, how far off the line and how far into the approach it was then
	var _lock_off: float = 0.0
	var _lock_k: float = 0.0
	var air: float = 0.0                 # D-906: its own height, 0 on the deck to 1 (`alt` is the approach's)


var pilots: Array = [Pilot.new()]
var cur: Pilot = pilots[0]

var state := State.TAKEOFF
var state_t := 0.0
var events: Array = []
var score := 0
var _credit := 0               # D-785: the pilot whose points the next kill is
var _state_before_over: State = State.PLAY


## D-785: points for a pilot (the one in `_credit` if none is named), and on the game's total.
func _score(n: int, who: int = -1) -> void:
	score += n
	pilots[clampi(_credit if who < 0 else who, 0, pilots.size() - 1)].score += n


## D-785: after GAME OVER, on with the game where it stopped: every pilot back
## with a full set of jets, and the points start again from nothing.
func continue_game() -> void:
	if state != State.OVER:
		return
	score = 0
	events.clear()
	for pl in pilots:
		cur = pl
		pl.score = 0
		pl.out = false
		lives = lives_total
		alive = true
		respawn_t = 0.0
		shield = float(SHIELD_LEVELS)
		shield_cap = SHIELD_LEVELS
		safe_t = RESPAWN_SAFE
		bombs = maxi(bombs, START_BOMBS)
		events.append(["respawn", pl.index])
	cur = _lead()
	bullets.clear()
	state = _state_before_over
var lives: int:
	get: return cur.lives
	set(v): cur.lives = v
var lives_total := 1
var stage := 1                 # counts up for ever; the scripts loop
var difficulty := "normal"
var scroll := 0.0              # total distance the ground has slid, in screen units
var speed := 0.0               # u/s it slides at now: the jet's speed over the ground
var view_x := 0.0              # the middle of the slice of the field on screen
var _pair_side := 1.0        # D-763: the way a pair of bombers turns
var _pair_first := true      # D-789: the next bomber of a pair is the first of the two
var view_half := VIEW_HALF     # D-729: half the slice's width (the view sets the whole field on a wide screen)
var _speed_target := SCROLL_SPEED
var time := 0.0

var jet: String:
	get: return cur.jet
	set(v): cur.jet = v
var gun: String:
	get: return cur.gun
	set(v): cur.gun = v
var levels: Dictionary:
	get: return cur.levels
	set(v): cur.levels = v
var player_x: float:
	get: return cur.player_x
	set(v): cur.player_x = v
var player_vx: float:
	get: return cur.player_vx
	set(v): cur.player_vx = v
## D-701: up and down too, when the game was started with UP held on the pad.
const LIFT_TOP := -HALF_H + 1.0      # D-768: as far up the screen as the jet goes: the top edge (D-701: about its middle, PLAYER_Y - 4.5)
const LIFT_LOW := PLAYER_Y + 1.3   # ... and down: clear of the HUD
const LIFT_SPEED := 6.375   # D-882: 15 % slower than 7.5
const DIGITAL_SPEED := 0.9   # D-883: the jet's speed from buttons, a D-pad or the touch stick (an analog stick keeps all of it)
const TAKEOFF_PART := 3.0            # D-790 (D-788: 1.4): how far each of two jets moves aside through the take-off loop
const TANDEM := 1.3                # D-777: how far astern of the first jet the second stands, takes off and lands
const LIFT_HOME := 5.0             # u/s back to its line, when it is not the player's to fly
const FIRE_BEHIND := 2.2           # nothing fires from closer below the jet's nose than this
var vertical := false
var lift: float:
	get: return cur.lift
	set(v): cur.lift = v
var player_y: float:
	get: return cur.player_y
	set(v): cur.player_y = v
var player_vy: float:
	get: return cur.player_vy
	set(v): cur.player_vy = v
var axis: float:
	get: return cur.axis
	set(v): cur.axis = v
var axis_digital: bool:
	get: return cur.axis_digital
	set(v): cur.axis_digital = v
var lift_digital: bool:
	get: return cur.lift_digital
	set(v): cur.lift_digital = v
var alive: bool:
	get: return cur.alive
	set(v): cur.alive = v
var respawn_t: float:
	get: return cur.respawn_t
	set(v): cur.respawn_t = v
var safe_t: float:
	get: return cur.safe_t
	set(v): cur.safe_t = v
var weapon: int:
	get: return cur.weapon
	set(v): cur.weapon = v
var weapon_t: float:
	get: return cur.weapon_t
	set(v): cur.weapon_t = v
var shield: float:
	get: return cur.shield
	set(v): cur.shield = v
var shield_cap: int:
	get: return cur.shield_cap
	set(v): cur.shield_cap = v
var _regen_wait: float:
	get: return cur._regen_wait
	set(v): cur._regen_wait = v
## The wingmen, left and right (D-573): each can be shot down by itself.
var kicks: Array:
	get: return cur.kicks
	set(v): cur.kicks = v
var kick_hp: Array:
	get: return cur.kick_hp
	set(v): cur.kick_hp = v
var _kick_safe: Array:
	get: return cur._kick_safe
	set(v): cur._kick_safe = v
var sidekicks: bool:
	get:
		return kicks[0] or kicks[1]
	set(v):
		kicks = [v, v]
		kick_hp = [KICK_HP if v else 0, KICK_HP if v else 0]
const KICK_HP := 3                 # D-658: a wingman takes three hits (was one)
const KICK_SAFE := 0.35            # s between two hits on the same one
const SIDEKICK_Y := 0.45           # behind the jet's line
const SIDEKICK_HIT := 0.16         # half its hit box
var roll_t: float:
	get: return cur.roll_t
	set(v): cur.roll_t = v
var roll_cd: float:
	get: return cur.roll_cd
	set(v): cur.roll_cd = v
var rolls: int:
	get: return cur.rolls
	set(v): cur.rolls = v
var roll_dir: float:
	get: return cur.roll_dir
	set(v): cur.roll_dir = v
var missiles: bool:
	get: return cur.missiles
	set(v): cur.missiles = v
var bombs: int:
	get: return cur.bombs
	set(v): cur.bombs = v
var bomb_hold: float:
	get: return cur.bomb_hold
	set(v): cur.bomb_hold = v
var bomb_t: float:
	get: return cur.bomb_t
	set(v): cur.bomb_t = v
var bomb_at: Vector2:
	get: return cur.bomb_at
	set(v): cur.bomb_at = v
var bomb_up: float:
	get: return cur.bomb_up
	set(v): cur.bomb_up = v
var _bomb_armed: bool:
	get: return cur._bomb_armed
	set(v): cur._bomb_armed = v
var god := false               # dev: nothing hurts the player
## D-844: the guns fire by themselves. Off (the operator's AUTO FIRE, on one
## screen): each press of the fire button is a burst of BURST_SHOTS shots, at
## the gun's own pace; the wingmen and the missiles fire with it.
var auto_fire := true
const BURST_SHOTS := 8   # D-850 (D-844: 4)
var _bomb_latched: bool:
	get: return cur._bomb_latched
	set(v): cur._bomb_latched = v
var _fire_t: float:
	get: return cur._fire_t
	set(v): cur._fire_t = v
var _kick_t: float:
	get: return cur._kick_t
	set(v): cur._kick_t = v
var _missile_t: float:
	get: return cur._missile_t
	set(v): cur._missile_t = v
var _extra_i := 0

var shots: Array = []          # {id, pos, vel, dmg}
var rockets: Array = []        # homing missiles in flight: {id, pos, vel, t, target}
var bullets: Array = []        # {id, pos, vel, r, kind}
var enemies: Array = []        # see _spawn()
var pickups: Array = []        # {id, kind, pos, vel}
var boss: Dictionary = {}      # the boss's entry in `enemies` while it lives (D-857: the first of two still alive)
var bosses: Array = []         # D-857: every boss still alive (two at the end of a mixed stage), left first
var duo: Array = []            # D-857: every boss of this fight, alive or not, left first (their life bars)
var rush_i := 0               # D-861: the boss rush's boss now (an index into BOSSES)
var _rush_t := 0.0             # D-861: s to the next boss of the rush
var land := "ocean"            # D-857: the land flown over now (a mixed stage's second, from its "terrain" wave)
var medal_chain := 0
var stage_kills := 0
var stage_medals := 0
var stage_enemies := 0         # D-901: enemies sent in this stage (bosses and rockets not counted, as in stage_kills)
var stage_flights := 0         # ... flights shot down whole, and what they and the thrown-back bullets paid
var stage_flight_points := 0
var stage_thrown_points := 0
var flight_chain := 0          # D-900: whole flights in a row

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
var deck_yaw: float:
	get: return cur.deck_yaw
	set(v): cur.deck_yaw = v
var _taxi_x0: float:
	get: return cur._taxi_x0
	set(v): cur._taxi_x0 = v
var air: float:
	get: return cur.air
	set(v): cur.air = v
const WAVE_YAW := 0.7          # D-678: rad, the most it slants in when waved round
var _locked: bool:
	get: return cur._locked
	set(v): cur._locked = v
var _waved: bool:
	get: return cur._waved
	set(v): cur._waved = v
var _lock_x: float:
	get: return cur._lock_x
	set(v): cur._lock_x = v
var alt := 0.0                 # the jet's height: 0 on the deck, 1 at cruise
var landing := ""              # the last landing's rating
var tally := {}                # the last stage's bonus lines

var _next_id := 1
var _wave_i := 0
var _line_n := 0
var _flank_t := FLANK_EVERY    # D-609: s to the next flight from the side
var _flank_n := 0
var _stage_t := 0.0
var _drop_i := 0
var _groups := {}              # group id -> {left, escaped, drop}
var _rng := RandomNumberGenerator.new()


## D-777: how many fly (1 or 2), before `setup`. The second jet stands, takes
## off and lands astern of the first.
func set_players(n: int) -> void:
	while pilots.size() > maxi(1, n):
		pilots.pop_back()
	while pilots.size() < n:
		var pl := Pilot.new()
		pl.index = pilots.size()
		pl.home_y = PLAYER_Y + TANDEM * pl.index
		pl.player_y = pl.home_y
		pilots.append(pl)
	cur = pilots[0]


## D-799: a continue for one player: a pilot out of jets comes back, with a
## full set of jets and a whole shield, safe for a moment; its points start
## again from nothing (the view keeps its best). After GAME OVER the game goes
## on where it stopped; the other pilot, if out, stays out until they continue.
func revive(i: int) -> bool:
	if i >= pilots.size() or not pilots[i].out:
		return false
	var pl: Pilot = pilots[i]
	if state == State.OVER:
		state = _state_before_over
		bullets.clear()
	score = maxi(0, score - pl.score)
	cur = pl
	pl.score = 0
	pl.out = false
	lives = lives_total
	alive = true
	respawn_t = 0.0
	shield = float(SHIELD_LEVELS)
	shield_cap = SHIELD_LEVELS
	safe_t = RESPAWN_SAFE
	bombs = maxi(bombs, START_BOMBS)
	rolls = roll_max()   # D-862: (a continue: every barrel roll, as after any jet lost)
	events.append(["respawn", pl.index])
	cur = _lead()
	return true


## D-796: a second player joins a game in play: a jet of their own beside
## the first, with three jets, a whole shield and the starting bombs, safe
## for a moment. Only in play (not on a deck, a take-off or a landing).
func can_join() -> bool:
	return pilots.size() == 1 and state == State.PLAY


func join(p_jet: String = "eagle") -> bool:
	if not can_join():
		return false
	var lead: Pilot = pilots[0]
	set_players(2)
	var pl: Pilot = pilots[1]
	cur = pl
	jet = p_jet if JETS.has(p_jet) else "eagle"
	lives = lives_total
	rolls = roll_max()
	pl.stage_hits = 1   # D-900: no bonus for a stage joined half way
	shield = float(SHIELD_LEVELS)
	shield_cap = SHIELD_LEVELS
	player_x = clampf(lead.player_x + (-TAKEOFF_PART if lead.player_x > 0.0 else TAKEOFF_PART), -HALF_W + 1.0, HALF_W - 1.0)
	player_y = PLAYER_Y
	safe_t = RESPAWN_SAFE
	vertical = true   # D-777: two always fly up and down
	events.append(["joined", 1])
	cur = lead
	return true


## What the second player holds, before each `step` (the first's are its arguments).
func set_input(i: int, left: bool, right: bool, bomb: bool = false, roll: bool = false, fire: bool = false) -> void:
	var pl: Pilot = pilots[i]
	pl.in_left = left
	pl.in_right = right
	pl.in_bomb = bomb
	pl.in_roll = roll
	pl.in_fire = fire


## The first pilot still in the game.
func _lead() -> Pilot:
	for pl in pilots:
		if not pl.out:
			return pl
	return pilots[0]


## The pilot something at `pos` goes for: the nearest one flying.
func _nearest(pos: Vector2) -> Pilot:
	if pilots.size() == 1:
		return pilots[0]
	var best: Pilot = null
	var d := 1.0e9
	for pl in pilots:
		var dd := pos.distance_squared_to(Vector2(pl.player_x, pl.player_y))
		if pl.alive and dd < d:
			d = dd
			best = pl
	return best if best != null else _lead()


## Jets left, all told (the spare ones the view parks).
func lives_all() -> int:
	var n := 0
	for pl in pilots:
		n += pl.lives
	return n


func setup(p_lives: int, p_difficulty: String = "normal", p_stage: int = 1) -> void:
	difficulty = p_difficulty if DIFFICULTIES.has(p_difficulty) else "normal"
	lives_total = LIVES   # D-590: three jets; `p_lives` (the operator's balls per game) plays no part
	for pl in pilots:
		cur = pl
		rolls = roll_max()
		lives = lives_total
		shield = float(SHIELD_LEVELS)
		shield_cap = SHIELD_LEVELS
		player_x = pilots[0].player_x
		player_y = pl.home_y
	cur = pilots[0]
	if pilots.size() > 1:
		vertical = true   # D-777: two fly up and down as well, always
	stage = maxi(1, p_stage)
	score = 0
	for q in pilots:
		q.score = 0
	carrier_x = player_x
	_begin_stage()


func stage_def() -> Dictionary:
	return def_of(stage_index())


## D-857: how many stages make one time round: the first seven and the mixed ones.
static func stage_count() -> int:
	return STAGES.size() + MIXES.size()


static var _mix_defs := {}


## Stage `i`'s settings (0 the first): one of STAGES, or (D-857) a mixed
## one: "scenery" its first land, "scenery2" its second, "bosses" its two.
static func def_of(i: int) -> Dictionary:
	i = posmod(i, stage_count())
	if i < STAGES.size():
		return STAGES[i]
	if not _mix_defs.has(i):
		var m: Dictionary = MIXES[i - STAGES.size()]
		if m.get("rush", false):   # D-861: it starts at sea, the first boss's land
			_mix_defs[i] = {"scenery": str(STAGES[0].scenery), "speed": m.speed, "tough": m.tough, "rate": m.rate,
				"boss_hp": m.boss_hp, "rush": true}
			return _mix_defs[i]
		_mix_defs[i] = {"scenery": str(STAGES[int(m.lands[0])].scenery), "scenery2": str(STAGES[int(m.lands[1])].scenery),
			"speed": m.speed, "tough": m.tough, "rate": m.rate, "wave_rate": m.get("wave_rate", 1.0), "boss_rate": m.boss_rate, "boss_hp": m.boss_hp, "lands": m.lands, "bosses": m.bosses, "mix": true}
	return _mix_defs[i]


## The bosses stage `i` ends with (0 the first): one, or (D-857) two, left first.
static func boss_defs_of(i: int) -> Array:
	var d := def_of(i)
	if d.get("rush", false):
		return [BOSSES[-1]]   # D-861: (the boss rush ends with the last one)
	if d.has("bosses"):
		return [BOSSES[int(d.bosses[0])], BOSSES[int(d.bosses[1])]]
	return [BOSSES[posmod(i, stage_count()) % BOSSES.size()]]


## Which time round the stages (0 the first): everything gets tougher.
func loop() -> int:
	return (stage - 1) / stage_count()


## 0 for the first stage of a loop, 1 for the second...
## D-675: the stages are half as long again: a stretch from the middle of
## each script comes round a second time, mirrored left to right, and what
## follows it moves back. Then a quiet stretch before the boss: nothing is
## sent in for the last BOSS_QUIET s (the flights from the sides stop too).
const STAGE_STRETCH := 1.5
const STRETCH_FROM := 0.3      # of the script's length: where the replayed stretch begins
const BOSS_QUIET := 10.0


static func stretched(waves: Array) -> Array:
	var boss_t := float(waves[-1][0])
	var add := boss_t * (STAGE_STRETCH - 1.0)
	var from := boss_t * STRETCH_FROM
	var out: Array = []
	var again: Array = []
	var after: Array = []
	for i in waves.size() - 1:
		var w: Array = waves[i]
		var t := float(w[0])
		if t < from + add:
			out.append(w)
			if t >= from:
				again.append([t + add, w[1], float(w[2]) if str(w[1]) == "speed" else -float(w[2]), w[3]])
		else:
			after.append([t + add, w[1], w[2], w[3]])
	out.append_array(again)
	out.append_array(after)
	var boss: Array = waves[-1]
	out.append([maxf(boss_t + add, float(out[-1][0]) + BOSS_QUIET), boss[1], boss[2], boss[3]])
	return out


## This stage's script, as it is played.
func stage_waves() -> Array:
	return played_waves(stage_index())


static var _played := {}


## Stage `i`'s script as it is played (0 the first).
static func played_waves(i: int) -> Array:
	i = posmod(i, stage_count())
	if not _played.has(i):
		if def_of(i).get("rush", false):
			_played[i] = [[RUSH_FIRST, "boss", 0.0, {}]]   # D-861: only bosses (the rest come one by one)
		else:
			_played[i] = _own_waves(i) if i < STAGES.size() else _mixed_waves(i)
	return _played[i]


static func _own_waves(i: int) -> Array:
	# D-772: the stage's script and its extra waves, in order of time (those of one moment as written).
	var all: Array = []
	for w in STAGES[i].waves:
		all.append([float(w[0]), all.size(), w])
	var boss_wave: Array = all.pop_back()
	for w in (EXTRA_WAVES[i] if i < EXTRA_WAVES.size() else []):
		all.append([float(w[0]), all.size(), w])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var merged: Array = []
	for w in all:
		merged.append(w[2])
	merged.append(boss_wave[2])
	return stretched(merged)


## D-857: a mixed stage's script: the first half of its first land's (as
## played), a "terrain" wave that brings in the second land, then the second
## half of that land's, moved up to follow on. The second land's ground units
## wait until its ground is in view; a big plane too close to the last one is
## left out (D-658), and its "speed" waves are scaled to the stage's speed.
static func _mixed_waves(i: int) -> Array:
	var d := def_of(i)
	var la := int(d.lands[0])
	var lb := int(d.lands[1])
	var a := played_waves(la)
	var b := played_waves(lb)
	var cut_a := float(a[-1][0]) * 0.5
	var cut_b := float(b[-1][0]) * 0.5
	var out: Array = []
	var big_t := -99.0
	var big_kind := ""
	for w in a.slice(0, a.size() - 1):
		if float(w[0]) >= cut_a:
			break
		out.append(_mix_wave(w, float(w[0]), float(d.speed) / float(STAGES[la].speed)))
		if str(w[1]) in BIG_KINDS:
			big_t = float(w[0])
			big_kind = str(w[1])
	out.append([cut_a, "terrain", 0.0, {"land": str(d.scenery2)}])
	var shift := cut_a + MIX_AIR_WAIT - cut_b
	for w in b.slice(0, b.size() - 1):
		var t := float(w[0]) + shift
		if float(w[0]) < cut_b or (str(w[1]) in GROUND_WAVES and t < cut_a + MIX_GROUND_WAIT):
			continue
		if str(w[1]) in BIG_KINDS:
			var pair: bool = is_equal_approx(t, big_t) and str(w[1]) == big_kind
			if not pair and t - big_t < 9.0:
				continue
			big_t = t
			big_kind = str(w[1])
		out.append(_mix_wave(w, t, float(d.speed) / float(STAGES[lb].speed)))
	out.append([maxf(float(b[-1][0]) + shift, float(out[-1][0]) + BOSS_QUIET), "boss", 0.0, {}])
	return out


static func _mix_wave(w: Array, t: float, speed_k: float) -> Array:
	if str(w[1]) == "speed":
		return [t, "speed", float(w[2]) * speed_k, w[3]]
	return [t, w[1], w[2], w[3]]


func stage_index() -> int:
	return (stage - 1) % stage_count()


## The stage's (first) boss.
func boss_def() -> Dictionary:
	return boss_defs_of(stage_index())[0]


func boss_defs() -> Array:
	if stage_def().get("rush", false):
		return [BOSSES[rush_i]]   # D-861: the one the rush has reached
	return boss_defs_of(stage_index())


## The scenery stage `n`'s boss is fought over, which loops for as long as
## the fight lasts and holds its landing zone (D-552). D-857: a mixed stage's
## second land, or the open sea if one of its two is a ship.
func boss_scenery(n: int = -1) -> String:
	var i := (stage if n < 0 else n) - 1
	if def_of(i).get("rush", false):   # D-861: the land of the boss the rush is on (after it: the last's)
		var k: int = rush_i if (n < 0 or n == stage) else BOSSES.size() - 1
		return "ocean" if str(BOSSES[k].arena) == "sea" else str(STAGES[k].scenery)
	for b in boss_defs_of(i):
		if str(b.arena) == "sea":
			return "ocean"
	var d := def_of(i)
	return str(d.get("scenery2", d.scenery))


## The scenery this stage's take-off is in: where the last stage ended (the
## very first take-off is from a carrier at sea).
func start_scenery() -> String:
	return "ocean" if stage <= 1 else boss_scenery(stage - 1)


static func zone_for(scenery: String) -> String:
	return "carrier" if scenery == "ocean" else "strip"


func _begin_stage() -> void:
	_rng.seed = 7919 * stage
	_elite_rng.seed = 104729 * stage
	state = State.TAKEOFF
	state_t = 0.0
	_stage_t = 0.0
	_wave_i = 0
	_pair_first = true
	_flank_t = FLANK_EVERY
	stage_kills = 0
	stage_medals = 0
	stage_enemies = 0
	stage_flights = 0
	stage_flight_points = 0
	stage_thrown_points = 0
	for pl in pilots:
		pl.stage_hits = 0
	# The take-off is from where the jet stands: the zone it last landed on.
	zone = zone_for(start_scenery())
	zone_s = scroll
	carrier_y = PLAYER_Y
	for pl in pilots:
		pl.deck_yaw = 0.0
		pl.lance_t = 0.0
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
	bosses.clear()
	duo.clear()
	rush_i = 0
	_rush_t = 0.0
	land = str(stage_def().scenery)
	events.append(["stage_start", stage])


# --- step ---------------------------------------------------------------------------
func step(dt: float, left: bool, right: bool, bomb: bool = false, roll: bool = false, fire: bool = false) -> void:
	events.clear()
	if state == State.OVER:
		return
	set_input(0, left, right, bomb, roll, fire)
	_step(dt)
	for pl in pilots:   # (pressed, not held)
		pl.in_bomb = false
		pl.in_roll = false
		pl.in_fire = false
	cur = _lead()


func _step(dt: float) -> void:
	time += dt
	state_t += dt
	for pl in pilots:
		cur = pl
		_move_lift(dt)
	if state != State.TAKEOFF and state != State.LANDING and state != State.LANDED:
		speed = move_toward(speed, _speed_target, SPEED_ACCEL * dt)
	scroll += speed * dt
	for pl in pilots:
		cur = pl
		if pl.out:
			continue
		# D-574: no steering on the zone or through the take-off loop.
		# D-609: nor over the last of the approach: the jet is committed before it is down.
		var controls := alive and (state == State.PLAY or state == State.CLEAR
			or (state == State.LANDING and not _locked))
		if bomb_t > 0.0:   # D-624: nor while it is up dropping a bomb, until it is back down
			controls = false
		if state == State.LANDED:
			player_vx = 0.0   # D-574: it stands where it stopped
		else:
			_move_player(dt, pl.in_left and controls, pl.in_right and controls, controls)
	cur = _lead()
	_move_view(dt)
	match state:
		State.TAKEOFF:
			var k := clampf(state_t / TAKEOFF_TIME, 0.0, 1.0)
			alt = smoothstep(TAKEOFF_RUN * 0.6, 0.95, k)
			if pilots.size() > 1:
				# D-788: two jets part as they loop, the first to the left and the
				# second to the right, so that their loops do not cross.
				var was := smoothstep(TAKEOFF_RUN, 0.62, clampf((state_t - dt) / TAKEOFF_TIME, 0.0, 1.0))
				var part := (smoothstep(TAKEOFF_RUN, 0.62, k) - was) * TAKEOFF_PART
				for pl in pilots:
					pl.player_x += part * (-1.0 if pl.index == 0 else 1.0)
			speed = TAKEOFF_SPEED * smoothstep(0.02, 0.85, k)   # the run; the zone falls away behind
			if state_t >= TAKEOFF_TIME:
				_set_state(State.PLAY)
				alt = 1.0
				for pl in pilots:
					pl.safe_t = maxf(pl.safe_t, 1.5)
				if stage_def().get("rush", false):
					_rush_packs()
		State.PLAY:
			_stage_t += dt
			_run_waves()
			_reinforce(dt)
			if _rush_t > 0.0:   # D-861: the boss rush's next boss
				_rush_t -= dt
				if _rush_t <= 0.0:
					_wave("boss", 0.0, {})
			for pl in pilots:
				cur = pl
				if pl.out:
					continue
				_bomb_input(dt, pl.in_left, pl.in_right, pl.in_bomb)
				if pl.in_roll:
					_roll()
				_fire(dt)
				_lance_beam(dt)
			cur = _lead()
		State.CLEAR:
			for pl in pilots:
				cur = pl
				_fire(dt)
			cur = _lead()
			if state_t >= CLEAR_TIME:
				_set_state(State.LANDING)
				# The boss's scenery stops looping: its landing zone lies ahead.
				zone = zone_for(boss_scenery())
				# (D-610: its landing spot is what comes under the jet; the take-off
				# spot, which the zone is placed by, may lie ahead of it.)
				var land: Vector2 = ZONE_LAND[zone]
				carrier_x = _rng.randf_range(-3.4, 3.4) - land.x
				if zone == "strip":   # D-629: where the view can show both its sides
					carrier_x = _rng.randf_range(STRIP_VIEW - 2.2, STRIP_VIEW + 2.2)
				_land_from = scroll
				for pl in pilots:
					pl._waved = false
					pl._locked = false
				zone_s = scroll + ZONE_AHEAD + land.y
				events.append(["landing_start", carrier_x, zone])
		State.LANDING:
			# Braking all the way in, to a stop on the zone's landing spot.
			var k := clampf(state_t / LANDING_TIME, 0.0, 1.0)
			scroll = _land_from + ZONE_AHEAD * (1.0 - (1.0 - k) * (1.0 - k))
			speed = LAND_SPEED * (1.0 - k)
			alt = 1.0 - smoothstep(0.35, 1.0, k)
			for pl in pilots:
				cur = pl
				deck_yaw = float(STRIP_YAW[zone]) * (1.0 - alt)   # D-610: it lines up with the strip as it comes down
				_fly_in(k, dt)
			cur = _lead()
			if state_t >= LANDING_TIME:
				_touch_down()
		State.LANDED:
			speed = 0.0
			# D-610: it taxis from where it landed to the take-off spot (the
			# deck slides back under it), turning onto its way and then ahead.
			var land: Vector2 = ZONE_LAND[zone]
			for pl in pilots:
				cur = pl
				player_vx = 0.0
				if land != Vector2.ZERO:
					var k := smoothstep(TAXI_FROM, TAXI_TO, state_t)
					scroll = zone_s - land.y * (1.0 - k)
					player_x = lerpf(_taxi_x0, carrier_x, k)
					var way := atan2(carrier_x - _taxi_x0, land.y)
					deck_yaw = lerpf(float(STRIP_YAW[zone]), way, smoothstep(0.0, 0.2, k)) * (1.0 - smoothstep(0.8, 1.0, k))
			cur = _lead()
			if state_t >= LANDED_TIME:
				stage += 1
				_begin_stage()
				return
	if state != State.LANDING:
		for pl in pilots:
			pl.air = alt
	carrier_y = PLAYER_Y - (zone_s - scroll)
	_move_shots(dt)
	_move_rockets(dt)
	_move_enemies(dt)
	_move_bullets(dt)
	_move_pickups(dt)
	for pl in pilots:
		cur = pl
		if bomb_t > 0.0:
			bomb_t -= dt
			var el := bomb_elapsed()
			if _bomb_armed and el >= BOMB_CLIMB + BOMB_FALL:
				_bomb_blast()
			# Up fast; it stays up there, over the blast, until that has swept the
			# screen (D-605), and only then comes down.
			bomb_up = smoothstep(0.0, BOMB_CLIMB, el) * (1.0 - smoothstep(BOMB_TOTAL - BOMB_DESCEND, BOMB_TOTAL, el))
		else:
			bomb_up = 0.0
		if pl.lance_t > 0.0:   # D-908 (the boss down, it dies away)
			pl.lance_t = maxf(0.0, (pl.lance_t if state == State.PLAY and alive else minf(pl.lance_t, 0.2)) - dt)
			if pl.lance_t == 0.0:
				events.append(["lance_end", pl.index])
		safe_t = maxf(0.0, safe_t - dt)
		roll_t = maxf(0.0, roll_t - dt)
		if roll_t == 0.0 and pl.thrown > 0:   # D-900: the roll is over: what it threw back
			events.append(["thrown_bonus", Vector2(player_x, player_y), pl.thrown, pl.index])
			pl.thrown = 0
			_check_score()
		for i in 2:
			_kick_safe[i] = maxf(0.0, float(_kick_safe[i]) - dt)
		if alive and shield < float(shield_cap):
			_regen_wait -= dt
			if _regen_wait <= 0.0:
				shield = minf(float(shield_cap), shield + SHIELD_REGEN * dt)
		if roll_cd > 0.0:
			roll_cd = maxf(0.0, roll_cd - dt)
			if roll_cd == 0.0:
				rolls = mini(rolls + 1, roll_max())
				if rolls < roll_max():
					roll_cd = roll_cooldown()
				events.append(["roll_ready", pl.index])
		if not alive and not pl.out:
			respawn_t -= dt
			if respawn_t <= 0.0:
				if lives <= 0:
					# D-777: out of jets, it is out; the game is over when all are.
					pl.out = true
					if pilots.all(func(q): return q.out):
						_state_before_over = state
						_set_state(State.OVER)
						events.append(["game_over"])
					else:
						events.append(["pilot_out", pl.index])
				else:
					alive = true
					shield = float(SHIELD_LEVELS)   # D-590: the next jet, with a whole shield
					shield_cap = SHIELD_LEVELS
					safe_t = RESPAWN_SAFE
					events.append(["respawn", pl.index])


func _set_state(s: State) -> void:
	state = s
	state_t = 0.0


## D-701: the jet up and down the screen. Only in play, and only if it was
## turned on; at any other time (the approach, the deck, a new jet) it goes
## back to its line.
func _move_lift(dt: float) -> void:
	if vertical and alive and state == State.PLAY and bomb_t <= 0.0:
		var want := clampf(lift, -1.0, 1.0) * LIFT_SPEED * float(JETS[jet].speed) * (DIGITAL_SPEED if lift_digital else 1.0)
		player_vy = move_toward(player_vy, want, (PLAYER_ACCEL if absf(want) > 0.01 else PLAYER_STOP) * dt)
		player_y = clampf(player_y + player_vy * dt, LIFT_TOP, LIFT_LOW)
		if player_y == LIFT_TOP or player_y == LIFT_LOW:
			player_vy = 0.0
	elif not vertical or state != State.PLAY or not alive:
		player_vy = 0.0
		player_y = move_toward(player_y, _line_y(cur), LIFT_HOME * dt)


## D-792: the line a jet goes back to when it is not flown up or down. On a
## deck the second stands astern of the first (`home_y`); through the take-off
## loop it comes up level with the first, and in play both keep that line
## (it was under the HUD there).
func _line_y(pl: Pilot) -> float:
	match state:
		State.TAKEOFF:
			return lerpf(pl.home_y, PLAYER_Y, smoothstep(TAKEOFF_RUN, 0.62, clampf(state_t / TAKEOFF_TIME, 0.0, 1.0)))
		State.PLAY:
			return PLAYER_Y
	return pl.home_y


func _move_player(dt: float, left: bool, right: bool, steer: bool = true) -> void:
	# D-607: the stick is held off with the buttons (the take-off loop, the deck).
	var dir := clampf((1.0 if right else 0.0) - (1.0 if left else 0.0) + (axis if steer else 0.0), -1.0, 1.0)
	if not alive:
		dir = 0.0
	cur.steer = dir
	var k := DIGITAL_SPEED if (axis_digital or ((left or right) and absf(axis) < 0.01)) else 1.0   # D-883
	if cur.lance_t > 0.0:
		k *= LANCE_STEER   # D-908
	if absf(dir) > 0.01:
		player_vx = move_toward(player_vx, dir * PLAYER_MAX_SPEED * k * float(JETS[jet].speed), PLAYER_ACCEL * float(JETS[jet].speed) * dt)
	else:
		player_vx = move_toward(player_vx, 0.0, PLAYER_STOP * dt)
	player_x += player_vx * dt
	if absf(player_x) > PLAYER_REACH:
		player_x = signf(player_x) * PLAYER_REACH
		player_vx = 0.0
	# D-809: two in play on a narrow screen share its slice of the field: neither
	# jet may fly out of it (the view follows the middle between them).
	if _shared_view():
		var lim := view_half - VIEW_EDGE
		var x := clampf(player_x, view_x - lim, view_x + lim)
		if x != player_x:
			player_x = x
			player_vx = 0.0


const VIEW_EDGE := 0.7   # D-809: how near the slice's edge a jet may come (its half width and a little)
const VIEW_SOFT := 1.5   # D-817: the band inside that where a jet carries the view along
const VIEW_FOLLOW := 14.0   # D-819: u/s: the most the view moves when a jet carries it (the fastest jet: 11.9)


func _shared_view() -> bool:
	if view_half >= HALF_W - 0.01 or not alive:
		return false
	var n := 0
	for pl in pilots:
		if not pl.out:
			n += 1
	return n >= 2


func _move_view(dt: float) -> void:
	# The view holds still while the jet is near its middle and follows it
	# towards the field's edges. (D-777: two jets: the middle between them.)
	var px := 0.0
	var n := 0
	for pl in pilots:
		if not pl.out:
			px += pl.player_x
			n += 1
	px = px / n if n > 0 else player_x
	var room := maxf(0.0, HALF_W - view_half)
	var want := clampf(view_x, px - VIEW_LEAD, px + VIEW_LEAD)
	# D-815, D-817: two sharing a narrow screen: a jet in the band along an edge
	# (VIEW_SOFT wide) carries the view with it, at its own pace (no catching
	# up, so no stutter), as far as the other jet lets it (inside the far edge).
	if n >= 2 and view_half < HALF_W - 0.01 and state == State.PLAY:
		var lim := view_half - VIEW_EDGE
		var soft := lim - VIEW_SOFT
		var lo := -INF
		var hi := INF
		var pull_l := INF    # the view no further right than this (a jet in the left band)
		var pull_r := -INF   # no further left than this (a jet in the right band)
		for pl in pilots:
			if not pl.out:
				lo = maxf(lo, pl.player_x - lim)
				hi = minf(hi, pl.player_x + lim)
				# (only a jet flying towards its edge: one standing in a band doesn't pull)
				if pl.player_x - view_x < -soft and pl.steer < -0.01:
					pull_l = minf(pull_l, pl.player_x + soft)
				elif pl.player_x - view_x > soft and pl.steer > 0.01:
					pull_r = maxf(pull_r, pl.player_x - soft)
		if lo <= hi and (pull_l < INF) != (pull_r > -INF):
			# D-819: at most a little faster than the fastest jet, so it never jumps
			# (a jet held at the edge, let go when the other one moves, pulled it 1.5 at once).
			var to := clampf(clampf(pull_l if pull_l < INF else pull_r, lo, hi), -room, room)
			view_x = move_toward(view_x, to, VIEW_FOLLOW * dt)
			return
		if lo <= hi:
			want = clampf(want, lo, hi)
	want = clampf(want, -room, room)
	# D-629: on the airfield the view sits a little left of the runway, so the
	# hangars on its left and the apron on its right are both on screen.
	if zone == "strip" and (state == State.LANDED or state == State.TAKEOFF
			or (state == State.LANDING and state_t > LANDING_TIME * 0.4)):
		want = clampf(land_x() - STRIP_VIEW, -room, room)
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


## D-664: s for a used roll to come back: longer where more are held.
func roll_cooldown() -> float:
	return float(DIFFICULTIES[difficulty].get("roll_cd", ROLL_COOLDOWN))


## D-661: how many rolls can be held: by the difficulty.
func roll_max() -> int:
	return int(DIFFICULTIES[difficulty].get("rolls", 1))


## A barrel roll (D-558): for ROLL_TIME nothing can hurt the jet. It still
## steers and fires. Ready again ROLL_COOLDOWN after it started.
func _roll() -> void:
	if not alive or alt < 0.9 or cur.lance_t > 0.0:
		return
	if rolls <= 0 or roll_t > 0.0:
		events.append(["no_roll", cur.index])
		return
	rolls -= 1
	roll_t = ROLL_TIME
	if roll_cd <= 0.0:
		roll_cd = roll_cooldown()
	roll_dir = -1.0 if player_vx < -0.5 else 1.0
	events.append(["roll", roll_dir, cur.index])


## D-604: the jet climbs high, quickly, and lets the bomb go; it falls to the
## middle of the field and goes off there. Nothing can touch the jet meanwhile.
func _drop_bomb() -> void:
	for pl in pilots:   # D-777: one bomb at a time, whoever's
		if pl.bomb_t > 0.0 or pl.lance_t > 0.0:
			return
	if bombs <= 0:
		events.append(["no_bombs"])
		return
	bombs -= 1
	if str(JETS[jet].bomb) == "beam":   # D-908
		cur.lance_t = LANCE_TIME
		safe_t = maxf(safe_t, LANCE_TIME + LANCE_SAFE)
		events.append(["lance", Vector2(player_x, player_y), cur.index])
		_credit = cur.index
		_wipe_bullets()
		_check_score()
		return
	bomb_t = BOMB_TOTAL
	bomb_at = Vector2(view_x, BOMB_AT_Y)
	_bomb_armed = true
	safe_t = maxf(safe_t, BOMB_TOTAL + BOMB_SAFE - BOMB_BLAST)
	events.append(["bomb", Vector2(player_x, player_y), bomb_at, cur.index])


func bomb_elapsed() -> float:
	return BOMB_TOTAL - bomb_t


func _bomb_blast() -> void:
	_bomb_armed = false
	events.append(["bomb_blast", bomb_at])
	_credit = cur.index
	_wipe_bullets()
	for e in enemies.duplicate():
		if e.pos.y > -HALF_H - 0.5 and not e.entering:
			# D-657: it wipes the screen. Only bosses and the big ones
			# (BOMB_SURVIVORS) are just damaged; a stage's toughness saves nothing else.
			if e.boss:
				_hurt(e, maxi(1, ceili(float(e.max_hp) * BOMB_BOSS)))   # D-864
			elif BOMB_SURVIVORS.has(str(e.kind)):
				_hurt(e, maxi(1, ceili(float(e.max_hp) * BOMB_BIG)))
			else:
				_hurt(e, int(e.hp))
	_check_score()


func _wipe_bullets() -> void:
	_score(bullets.size() * 10)
	for b in bullets:
		events.append(["bullet_pop", b.pos])
	bullets.clear()


## D-908: the lance's beam burns for `dt`: what is ahead of the jet (`cur`).
func _lance_beam(dt: float) -> void:
	if cur.lance_t <= 0.0 or not alive:
		return
	_credit = cur.index
	for i in range(bullets.size() - 1, -1, -1):
		var at: Vector2 = bullets[i].pos
		if at.y < player_y and absf(at.x - player_x) < LANCE_HALF:
			_score(10)
			events.append(["bullet_pop", at])
			bullets.remove_at(i)
	for e in enemies.duplicate():
		if e.entering or e.pos.y < -HALF_H - 0.5 or e.pos.y > player_y \
				or absf(float(e.pos.x) - player_x) > LANCE_HALF + float(e.half.x):
			continue
		if not e.boss and not BOMB_SURVIVORS.has(str(e.kind)):
			_hurt(e, int(e.hp))
			continue
		# (Whole points of damage: the parts add up.)
		var burnt := float(e.get("burnt", 0.0)) + float(e.max_hp) * (LANCE_BOSS if e.boss else LANCE_BIG) * dt / LANCE_TIME
		e["burnt"] = burnt - floorf(burnt)
		if burnt >= 1.0:
			_hurt(e, int(burnt))
		if state != State.PLAY:
			break
	_check_score()


# --- the player's guns -------------------------------------------------------------------
func _fire(dt: float) -> void:
	if not alive or cur.lance_t > 0.0:   # (D-908: its beam is all it fires)
		return
	# D-797: no shots (nor wingmen's, nor missiles) from the boss's WARNING
	# until it is in place; the top gun level's time waits too.
	for b in bosses:
		if b.entering:
			return
	# D-594: the top level runs out.
	if weapon >= MAX_WEAPON:
		weapon_t -= dt
		if weapon_t <= 0.0:
			weapon = MAX_WEAPON - 1
			events.append(["weapon_down", cur.index])
	if cur.in_fire:
		cur.burst = BURST_SHOTS
	if not (auto_fire or cur.burst > 0):
		# D-844: holding fire: every gun is ready for the next press, none ahead of it.
		_fire_t = maxf(_fire_t - dt, 0.0)
		_kick_t = maxf(_kick_t - dt, 0.0)
		_missile_t = maxf(_missile_t - dt, 0.0)
		return
	_fire_t -= dt
	if _fire_t <= 0.0:
		_fire_t += FIRE_INTERVAL * float(JETS[jet].gap) * (BLUE_GAP if gun == "D" else (GREEN_GAP if gun == "G" else 1.0))
		cur.burst = maxi(cur.burst - 1, 0)
		var y := player_y - 0.55
		match (-1 if gun == "G" else (0 if gun == "D" else weapon)):   # D-594: one line of shots to begin with
			-1:   # D-884: the green gun: weak shots that turn towards the enemies
				for gs in GREEN_SHOTS[clampi(weapon, 1, MAX_WEAPON) - 1]:
					_shot(float(gs[0]), y - 0.1, float(gs[1]), float(GREEN_DMG[clampi(weapon, 1, MAX_WEAPON) - 1]))
					shots[-1]["home"] = true
					shots[-1]["level"] = weapon   # D-897: it turns at its own pilot's level
			0:   # D-769: the lance: straight ahead, harder with each level
				for ls in LANCE_SHOTS[clampi(weapon, 1, MAX_WEAPON) - 1]:
					_shot(float(ls[0]), y - 0.1, 0.0, int(ls[1]))
					shots[-1]["lance"] = true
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
				_shot(-0.36, y + 0.1, -10.8, 1)
				_shot(0.36, y + 0.1, 10.8, 1)
			_:
				_shot(-0.22, y, 0.0, 2)
				_shot(0.0, y - 0.1, 0.0, 2)
				_shot(0.22, y, 0.0, 2)
				_shot(-0.36, y + 0.1, -9.0, 1)
				_shot(0.36, y + 0.1, 9.0, 1)
				_shot(-0.45, y + 0.2, -19.8, 1)
				_shot(0.45, y + 0.2, 19.8, 1)
		events.append(["fire"])
	if sidekicks:
		_kick_t -= dt
		if _kick_t <= 0.0:
			_kick_t += SIDEKICK_INTERVAL
			for i in 2:
				if kicks[i]:
					_shot(SIDEKICK_X * (i * 2 - 1), player_y - 0.1, 0.0, 1)
	if missiles:
		_missile_t -= dt
		if _missile_t <= 0.0:
			_missile_t += MISSILE_INTERVAL
			for sx in [-0.42, 0.42]:   # one off each wing, thrown outwards before it turns in
				rockets.append({"id": _id(), "pos": Vector2(player_x + sx, player_y + 0.1),
					"vel": Vector2(sx * 9.0, -MISSILE_SPEED * 0.45), "t": 0.0, "target": 0, "by": cur.index})
			events.append(["missile_fire"])


func _shot(dx: float, y: float, deg: float, dmg: float) -> void:
	var a := deg_to_rad(deg)
	shots.append({"id": _id(), "pos": Vector2(player_x + dx, y),
		"vel": Vector2(sin(a), -cos(a)) * SHOT_SPEED, "dmg": dmg, "by": cur.index})


var chased := {}   # D-887: ids of the enemies a Smart shot is turning towards this step


func _move_shots(dt: float) -> void:
	chased.clear()
	var keep: Array = []
	for s in shots:
		var from: Vector2 = s.pos
		if s.has("home"):
			_steer_shot(s, dt)
		if s.has("back"):
			# D-700: thrown back, it hangs by the jet for a moment, then is gone:
			# very slow at first, then quickly up to its speed.
			s["age"] = float(s.get("age", 0.0)) + dt
			var up := clampf(float(s.age) / REFLECT_RAMP, 0.0, 1.0)
			s.pos += (s.vel as Vector2) * (REFLECT_START + (1.0 - REFLECT_START) * up * up * up) * dt
		else:
			s.pos += s.vel * dt
		if s.pos.y < -HALF_H - 0.3 or absf(s.pos.x) > HALF_W + 0.3 or s.pos.y > HALF_H + 0.3:
			continue
		var hit := false
		for e in enemies:
			if e.entering and not e.boss:
				continue
			var h: Vector2 = e.half
			# Swept in y: a shot covers 0.4 units a step and must not skip a thin target.
			if absf(s.pos.x - e.pos.x) <= h.x + 0.06 and minf(s.pos.y, from.y) <= e.pos.y + h.y and maxf(s.pos.y, from.y) >= e.pos.y - h.y:
				if e.pos.y < -HALF_H - h.y * 0.5:
					continue   # not on screen yet
				events.append(["shot_hit", Vector2(s.pos.x, minf(from.y, e.pos.y + h.y)), e.id])
				_credit = int(s.get("by", 0))
				# D-886: parts of a point do nothing alone: they add up on the enemy.
				var acc := float(e.get("frac", 0.0)) + float(s.dmg)
				var whole := int(acc)
				e["frac"] = acc - float(whole)
				if whole > 0:
					_hurt(e, whole)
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
	return pos.y > -HALF_H and pos.y < HALF_H and absf(pos.x - view_x) < view_half + 1.0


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
				_credit = int(r.get("by", 0))
				_hurt(e, MISSILE_DAMAGE)
				hit = true
				break
		if not hit:
			keep.append(r)
	rockets = keep


func _hurt(e: Dictionary, dmg: int) -> void:
	if e.hp <= 0:
		return
	# D-616: a boss can't be hurt while it is still coming in (shots, missiles
	# and bombs are stopped by it all the same); only once it is in place.
	if e.boss and e.entering:
		return
	e.hp -= dmg
	e.flash = 0.08
	# D-665: a boss lets go a P for each third of its life lost (two: the last third is its end).
	if e.boss and e.hp > 0:
		var thirds := mini(2, int(floor(float(int(e.max_hp) - int(e.hp)) * 3.0 / float(e.max_hp))))
		while int(e.get("p_drops", 0)) < thirds:
			e["p_drops"] = int(e.get("p_drops", 0)) + 1
			_pickup(_random_gun(), Vector2(clampf(float(e.pos.x), -HALF_W + 0.8, HALF_W - 0.8), maxf(float(e.pos.y), -HALF_H + 1.5)))
	if e.hp > 0:
		return
	enemies.erase(e)
	if not e.boss and e.kind != "rocket":
		stage_kills += 1
	_score(int(e.score) * (1 + loop()))
	events.append(["enemy_dead", e.id, e.kind, e.pos, e.ground, e.boss])
	if e.boss:
		_score(BOSS_SCORE * stage)
		bosses.erase(e)
		if not bosses.is_empty():   # D-857: the first of a pair: the other fights on, alone
			boss = bosses[0]
			events.append(["boss_down", e.pos, e.kind])
			_check_score()
			return
		boss = {}
		if stage_def().get("rush", false) and rush_i < BOSSES.size() - 1:
			# D-861: the rush goes on: the bullets go, the next boss's land rolls in, then it comes.
			rush_i += 1
			for b in bullets:
				events.append(["bullet_pop", b.pos])
			bullets.clear()
			events.append(["boss_down", e.pos, e.kind])
			var next := boss_scenery()
			if next != land:
				land = next
				events.append(["terrain", land])
			_rush_t = RUSH_GAP
			_check_score()
			return
		for b in bullets:
			events.append(["bullet_pop", b.pos])
		bullets.clear()
		for o in enemies.duplicate():
			_hurt(o, 9999)
		events.append(["boss_dead", e.pos])
		_set_state(State.CLEAR)
		_set_speed(LAND_SPEED)   # afterburners: the run to the landing zone
	else:
		# D-680: no medals are dropped any more (the director took the point pick-ups out).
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
		flight_chain = 0
	if g.left <= 0:
		if g.drop and not g.escaped:
			_pickup(_next_drop(), e.pos)
			events.append(["group_clear", e.pos])
		if not g.escaped:   # D-900
			flight_chain += 1
			var pts := FLIGHT_BONUS * mini(flight_chain, FLIGHT_CHAIN_MAX)
			stage_flights += 1
			stage_flight_points += pts
			_score(pts)
			events.append(["flight_bonus", e.pos, flight_chain, pts])
		_groups.erase(e.group)


## D-884: a green shot turns towards the nearest enemy on the screen ahead of it.
func _steer_shot(s: Dictionary, dt: float) -> void:
	var target: Dictionary = {}
	var best := view_half * 2.0 * HOME_RADIUS   # D-886: only an enemy this near
	for e in enemies:
		if e.entering and not e.boss:
			continue
		var d: Vector2 = (e.pos as Vector2) - (s.pos as Vector2)
		if e.pos.y < -HALF_H or d.y > 0.5:
			continue   # (not on the screen yet, or behind it)
		var dist := d.length()
		if dist < best:
			best = dist
			target = e
	if target.is_empty():
		return
	chased[target.id] = true
	var v: Vector2 = s.vel
	var want := ((target.pos as Vector2) - (s.pos as Vector2)).angle()
	var turn := (HOME_TURN + HOME_TURN_LEVEL * float(s.level)) * dt
	var diff := wrapf(want - v.angle(), -PI, PI)
	s.vel = v.rotated(clampf(diff, -turn, turn))


func _next_drop() -> String:
	# D-631: a capsule may be a 1UP instead: never with every jet left, 1 in
	# 10 with one lost, 3 in 10 with two lost.
	var lost := 0
	var full := true
	for pl in pilots:
		lost = maxi(lost, clampi(lives_total - pl.lives, 0, ONEUP_CHANCE.size() - 1))
		if not (pl.shield_cap >= SHIELD_LEVELS and pl.shield >= float(SHIELD_LEVELS) - 0.001):
			full = false
	if lost > 0 and _rng.randf() < float(ONEUP_CHANCE[lost]):
		return "L"
	var k: String = DROP_CYCLE[_drop_i % DROP_CYCLE.size()]
	_drop_i += 1
	# D-609: no shield capsule for a full shield: firepower in its place.
	if GUNS.has(k) or (k == "S" and full):
		k = _random_gun()
	return k


## D-887: a dropped gun capsule starts as any of the three (D-897: a boss's, and the one in a shield's place, too).
func _random_gun() -> String:
	return GUNS[_rng.randi() % GUNS.size()]


func _check_score() -> void:
	while _extra_i < EXTRA_LIFE_AT.size() and score >= int(EXTRA_LIFE_AT[_extra_i]):
		_extra_i += 1
		var was := cur
		for pl in pilots:   # D-563: a shield level back, where it was an extra jet
			cur = pl
			_shield_up()
		cur = was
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


## D-863: the boss rush starts with a pack of power-ups for each jet in the
## game: two P, an H and a K. One pack comes down the middle of the view; two
## (two players) one down each half, falling straight and circling on their
## own side, so each player has one to take.
const RUSH_PACK := ["P", "H", "P", "K"]
const RUSH_PACK_SIDE := 0.55       # of the view's half width: where each of two packs comes down


func _rush_packs() -> void:
	var n := 0
	for pl in pilots:
		n += 0 if pl.out else 1
	for k in n:
		var cx := view_x
		if n > 1:
			cx += (-1.0 if k == 0 else 1.0) * view_half * RUSH_PACK_SIDE
		for i in RUSH_PACK.size():
			var at := Vector2(cx + (-0.6 if i % 2 == 0 else 0.6), -HALF_H + 0.6 - i * 1.1)
			_pickup(str(RUSH_PACK[i]), at)
			var p: Dictionary = pickups[-1]
			p.vel = Vector2(0.0, 2.1)   # (straight down: it stays on its side)
			p["pack"] = k


## Dev and tests: a pick-up out of nowhere.
func spawn_pickup(kind: String, pos: Vector2) -> void:
	_pickup(kind, pos)


func _move_pickups(dt: float) -> void:
	var keep: Array = []
	for p in pickups:
		if GUNS.has(p.kind):   # D-885
			p["cyc"] = float(p.get("cyc", 0.0)) + dt
			if float(p.cyc) >= GUN_CYCLE:
				p.cyc = 0.0
				p.kind = GUNS[(GUNS.find(p.kind) + 1) % GUNS.size()]
				events.append(["pickup_kind", p.id, p.kind])
		# D-615: a power-up (not a medal) that has come down to the bottom of
		# the screen stays there, going round in circles, for ORBIT_STAY s;
		# then it falls away.
		if p.kind != "M" and not p.has("left"):
			if not p.has("orbit") and p.pos.y >= ORBIT_Y - ORBIT_R.y:
				p.orbit = Vector2(clampf(p.pos.x, -HALF_W + ORBIT_R.x + 0.5, HALF_W - ORBIT_R.x - 0.5), ORBIT_Y)
				p.a = -PI * 0.5
				p.turn = 1.0 if p.vel.x >= 0.0 else -1.0
				p.stay = ORBIT_STAY
			if p.has("orbit"):
				p.a = float(p.a) + float(p.turn) * TAU / ORBIT_LAP * dt
				p.stay = float(p.stay) - dt
				var to: Vector2 = (p.orbit as Vector2) + Vector2(cos(p.a) * ORBIT_R.x, sin(p.a) * ORBIT_R.y)
				p.pos = (p.pos as Vector2).move_toward(to, 6.0 * dt)   # (it eases onto the circle)
				if float(p.stay) <= 0.0:
					p.left = true
					p.vel = Vector2(0.0, 3.0)
		if not p.has("orbit") or p.has("left"):
			p.pos += p.vel * dt
		if absf(p.pos.x) > HALF_W - 0.5:
			p.pos.x = signf(p.pos.x) * (HALF_W - 0.5)
			p.vel.x = -p.vel.x
		var caught := false
		for pl in pilots:
			if pl.alive and alt > 0.9 and absf(p.pos.x - pl.player_x) <= CATCH.x and absf(p.pos.y - pl.player_y) <= CATCH.y:
				cur = pl
				_collect(p)
				cur = _lead()
				caught = true
				break
		if caught:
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
		"P", "D", "G":
			# D-886: each gun has its own level; a capsule takes that gun in hand and raises it.
			var had := int(cur.levels[str(p.kind)])
			gun = str(p.kind)
			if had < MAX_WEAPON:
				weapon = had + 1
			else:
				gain = 2000
			if weapon >= MAX_WEAPON:
				weapon_t = TOP_WEAPON_TIME   # (another one at the top starts its time again)
		"S":
			if not _shield_up():
				gain = 2000
		"K":
			if kicks[0] and kicks[1] and kick_hp[0] >= KICK_HP and kick_hp[1] >= KICK_HP:   # (one lost or hurt is made good)
				gain = 2000
			sidekicks = true
		"L":   # D-629: a jet back
			# D-777: with the other one out of the game, it is theirs: they are back.
			var back: Pilot = null
			for pl in pilots:
				if pl.out:
					back = pl
			if back != null:
				back.out = false
				back.lives = 1
				back.respawn_t = 0.0
			else:
				lives = mini(lives + 1, LIVES_MAX)   # D-674 (was: never more than the game started with)
		"H":
			if missiles:
				gain = 2000
			missiles = true
		"B":
			if bombs < MAX_BOMBS:
				bombs += 1
			else:
				gain = 2000
	_score(gain, cur.index)
	events.append(["pickup", p.id, p.kind, p.pos, gain, cur.index])
	_check_score()


## Dev and tests: the power-up's effect at once.
func give(kind: String) -> void:
	_collect({"id": 0, "kind": kind, "pos": Vector2(player_x, player_y)})


# --- enemies ---------------------------------------------------------------------------
func _spawn(kind: String, pos: Vector2, path: String, opt: Dictionary = {}) -> Dictionary:
	var k: Dictionary = KINDS.get(kind, {})
	var tough := minf(TOUGH_MAX, (1.0 + LOOP_TOUGH * loop()) * float(stage_def().get("tough", 1.0)))   # D-866: never past TOUGH_MAX
	var e := {"id": _id(), "kind": kind, "pos": pos, "vel": Vector2.ZERO, "path": path,
		"hp": maxi(1, roundi(float(k.get("hp", 1)) * tough * float(DIFFICULTIES[difficulty].hp))), "half": k.get("half", Vector2(0.4, 0.4)),
		"score": k.get("score", 100), "ground": k.get("ground", false), "medals": k.get("medals", 0),
		"t": 0.0, "fire": _rng.randf_range(0.6, 1.4), "heading": PI * 0.5, "aim": PI * 0.5, "flash": 0.0,
		"boss": false, "entering": false, "group": 0, "side": 1.0, "x0": pos.x, "phase": 0, "burst": 0,
		"turn": 0.0, "c": 0.0, "spin": 0.0, "dive": 0.0, "beam": 0, "beam_t": 0.0, "spiral": 0.0}
	e.merge(opt, true)
	# D-681: some of the ordinary enemies are the harder kind, in other colours
	# (the view's): tougher, quicker on the trigger, worth more. None in the
	# first stage; more of them each stage and each time round. Never the
	# red power-up flights.
	var skin := str(e.get("skin", ""))
	if SKINS.has(skin):   # D-772
		e.hp = maxi(1, roundi(float(e.hp) * float(SKINS[skin].hp)))
		e.score = int(e.score) * int(SKINS[skin].score)
	elif ELITE_KINDS.has(kind) and not e.get("red", false):
		var odds := minf(ELITE_MAX, ELITE_STEP * stage_index() + ELITE_LOOP * loop())
		if stage_def().get("mix", false):   # D-864: the mixed stages: fewer (it was ELITE_MAX, 0.6)
			odds = minf(ELITE_MAX, ELITE_MIX + ELITE_LOOP * loop())
		if odds > 0.0 and _elite_rng.randf() < odds:
			e["elite"] = true
			e.hp = int(e.hp) * ELITE_HP
			e.score = int(e.score) * ELITE_SCORE
	e.max_hp = e.hp
	enemies.append(e)
	if not e.boss and kind != "rocket":
		stage_enemies += 1
	events.append(["enemy_spawn", e.id, kind])
	return e


## D-866: how many more fighters a side flight has, and drones a swarm: one
## more for each three stages past stage 7 and for each time round, two at most.
const MORE_MAX := 1   # D-868: (D-866: 2)


func _more() -> int:
	return mini(MORE_MAX, maxi(0, stage_index() - (STAGES.size() - 1) + 2) / 3 + loop())


func _group(n: int, drop: bool) -> int:
	var gid := _id()
	_groups[gid] = {"left": n, "escaped": false, "drop": drop}
	return gid


const ELITE_KINDS := ["fighter", "heli", "tank", "artillery", "drone", "gunboat", "patrol", "sam"]   # D-681
const ELITE_STEP := 0.1        # the odds, for each stage after the first
const ELITE_LOOP := 0.1        # ... and for each time round (D-865: was 0.25)
## D-865: enemies' hit points, each time round (D-789's 0.5 was for coming
## round after stage 7; after 16 stages it put stage 18 above stage 9).
const LOOP_TOUGH := 0.15
## D-866: the director: more armour is a poor way to make it harder; it is
## held to a hard ceiling, stage 7's, on every stage and every round. Past
## it, it is the bullets and the numbers that grow (FLANK_MORE, DRONES_MORE).
const TOUGH_MAX := 2.1
const BOSS_LOOP_MAX := 2.0      # D-866: bosses' hit points, times this at the most, however many times round
const ELITE_MAX := 0.6
const ELITE_MIX := 0.3         # D-864: the odds in stages 8 to 15
const ELITE_HP := 2
const ELITE_SCORE := 2
const ELITE_RATE := 1.5        # times as often as the ordinary kind fires
var _elite_rng := RandomNumberGenerator.new()


const BIG_KINDS := ["bomber", "raider"]
const BIG_HOLD_MAX := 20.0
var _big_hold := 0.0


func _big_alive() -> bool:
	for e in enemies:
		if BIG_KINDS.has(str(e.kind)):
			return true
	return false


func _run_waves() -> void:
	var waves: Array = stage_waves()
	var pair_t := -1.0   # a big plane sent in this call: its partner (same moment) may follow
	while _wave_i < waves.size() and _stage_t >= float(waves[_wave_i][0]):
		var w: Array = waves[_wave_i]
		# D-663: a big plane waits until the last ones are gone: the script's
		# clock stops for it (BIG_HOLD_MAX s at most). So there are never more
		# than the two of a pair on screen.
		if BIG_KINDS.has(str(w[1])) and not is_equal_approx(float(w[0]), pair_t) and _big_hold < BIG_HOLD_MAX and _big_alive():
			_big_hold += _stage_t - float(w[0])
			_stage_t = float(w[0])
			break
		if BIG_KINDS.has(str(w[1])):
			pair_t = float(w[0])
			_big_hold = 0.0
		_wave_i += 1
		_wave(str(w[1]), float(w[2]), w[3])


## D-609: between the scripted waves, flights keep coming in from the sides
## (left and right in turn) until the boss arrives; sooner each stage.
func _reinforce(dt: float) -> void:
	var script := stage_waves()
	if not boss.is_empty() or _wave_i >= script.size():
		return
	if _stage_t > float(script[-1][0]) - BOSS_QUIET:   # D-675: quiet before the boss
		return
	_flank_t -= dt
	if _flank_t > 0.0:
		return
	# D-857: past stage 7 the gap's floor comes down too (3.5 s to 2.5 by stage 15).
	var floor_t := maxf(2.5, 3.5 - FLANK_FLOOR_STEP * maxi(0, stage_index() - (STAGES.size() - 1)))
	_flank_t = maxf(floor_t, FLANK_EVERY - 0.8 * (stage_index() + 3 * loop())) * float(DIFFICULTIES[difficulty].flank)   # (D-866: a round counts as three stages again, D-865 undone)
	_flank_n += 1
	_wave("flank", 1.0 if _flank_n % 2 == 0 else -1.0, {})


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
					# D-602: each flies up the screen high overhead, then a
					# descending half turn brings it down onto the jet, nose first.
					var sd := 1.0 if i % 2 == 0 else -1.0
					var v := 4.6
					var wide := 2.0 * v * DIVE_TURN_TIME / PI   # the half turn's width
					var dive := DIVE_TIME + i * 0.35
					# (the turn ends at cx; it starts `wide` to the fighter's side)
					var cx := clampf(x * 0.8 + (i - 2) * 0.7, -(HALF_W + 2.5 - wide), HALF_W + 2.5 - wide)
					var at := Vector2(cx + sd * wide, -5.0 + absf(i - 2) * 0.3 + v * (dive - DIVE_TURN_TIME))
					_spawn("fighter", at, "hunt", {"group": g, "speed": v, "side": sd, "red": drop,
						"phase": 1, "entering": true, "dive": dive, "heading": -PI * 0.5})
				else:
					_spawn("fighter", Vector2(x * 1.7, top - i * 1.5), "cork",
						{"group": g, "speed": 5.2, "side": -signf(x), "red": drop})
		"flank":   # D-609: in from the side (x: which), in trail, turning onto the jet
			var sd := -1.0 if x < 0.0 else 1.0
			# D-612: well apart, and first to the middle of the field; from there they hunt.
			for i in 3 + mini(stage_index() + loop(), 2) + _more():   # D-866: more past stage 7 and each round
				_spawn("fighter", Vector2(sd * (HALF_W + 1.2 + i * 2.2), -5.2 + i * 0.4), "flank",
					{"speed": 4.4, "side": sd, "heading": PI if sd > 0.0 else 0.0})
		"swoop":   # four that dive, then peel away to the side
			var g := _group(4, drop)
			for i in 4:
				_spawn("fighter", Vector2(x * 2.8, top - i * 1.2), "swoop",
					{"group": g, "speed": 5.4, "side": -signf(x), "red": drop})
		"aces":   # D-772: three ace fighters, swooping
			var g := _group(3, drop)
			for i in 3:
				_spawn("fighter", Vector2(x * 2.8, top - i * 1.4), "swoop",
					{"group": g, "speed": 6.2, "side": -signf(x), "skin": "ace"})
		"cross":   # D-772: two corkscrew lines at once, one from each side
			var g := _group(8, drop)
			for sd in [-1.0, 1.0]:
				for i in 4:
					_spawn("fighter", Vector2(sd * XS * 1.7, top - i * 1.5 - (0.75 if sd > 0.0 else 0.0)), "cork",
						{"group": g, "speed": 5.2, "side": -sd})
		"gunships":   # D-772: a heavy helicopter
			_spawn("heli", Vector2(clampf(x, -HALF_W + 1.2, HALF_W - 1.2), top), "hover",
				{"hold_y": -4.4, "side": 1.0 if x <= 0.0 else -1.0, "skin": "heavy"})
		"heavies":   # D-772: two heavy tanks
			for i in 2:
				_spawn("tank", Vector2(clampf(x + (i * 2 - 1) * 0.75, -HALF_W + 0.8, HALF_W - 0.8), top - i * 0.5), "ground", {"x0": x, "skin": "heavy"})
		"stingers":   # D-772: five drones that hover in a shallow V and shoot
			for i in 5:
				_spawn("drone", Vector2(clampf(x + (i - 2) * 1.25, -HALF_W + 0.6, HALF_W - 0.6), top - absf(i - 2) * 0.5), "hover",
					{"hold_y": -5.2 + absf(i - 2) * 0.55, "side": 1.0 if x <= 0.0 else -1.0, "skin": "sting", "fire": 1.2 + i * 0.25})
		"wall":   # D-772: a row of drones straight down the screen, with a gap
			var gap := _rng.randi_range(1, 6)
			for i in 9:
				if i == gap or i == gap + 1:
					continue
				_spawn("drone", Vector2(view_x + (i - 4) * 1.0, top - (0.35 if i % 2 == 0 else 0.0)), "down", {"speed": 3.3})
		"helis":
			for sx in [-1.6, 1.6]:
				_spawn("heli", Vector2(clampf(x + sx, -HALF_W + 1.2, HALF_W - 1.2), top), "hover",
					{"hold_y": _rng.randf_range(-5.0, -3.2), "side": signf(sx)})
		"bomber":
			# D-728: it comes in high up and dives quickly to its place. D-734:
			# from the top edge, down the screen, nose first.
			# D-736: and close to the middle, so it has room to turn outwards.
			# D-746: a pair ({"pair": true}) comes in further apart, clear of each other.
			# D-763: one alone turns towards the middle; a pair: one U-turn inside the other.
			var bx := view_x + clampf(x - view_x, -BOMBER_MID_X, BOMBER_MID_X)
			var o := {"entering": true, "dive": BOMBER_DIVE, "heading": PI * 0.5, "hold_y": BOMBER_HOLD_Y, "r": BOMBER_TURN_R}
			if opt.get("pair", false):
				# (The first of the two to come picks the way they both turn. D-789: by
				# order, not by side: a stage's replayed stretch is mirrored, so there the
				# right-hand one comes first, and it turned the old way while its partner
				# picked anew: half the time the two turned into each other.)
				if _pair_first:
					_pair_side = 1.0 if _rng.randf() < 0.5 else -1.0
				_pair_first = not _pair_first
				var pp: Array = BOMBER_PAIR[0 if x < 0.0 else 1]
				bx = view_x - _pair_side * float(pp[0])
				o.hold_y = float(pp[1])
				o.r = pp[2]
				o.pair_side = _pair_side
			_spawn("bomber", Vector2(bx, float(o.get("from_y", BOMBER_FROM_Y))), "bomber", o)
		"drones":   # D-650: a loose swarm of six, from the top
			for i in 6 + mini(loop(), 2) + _more():   # D-866
				_spawn("drone", Vector2(clampf(x + (i % 3 - 1) * 1.3 + _rng.randf_range(-0.3, 0.3), -HALF_W + 0.6, HALF_W - 0.6),
					top - (i / 3) * 1.4 - (i % 3) * 0.5), "ram", {"speed": DRONE_SPEED, "heading": PI * 0.5})
		"raider":   # D-650: from behind us, clear of the jet
			var rx := x
			if absf(rx - player_x) < 2.0:
				rx = player_x + (2.2 if player_x < 0.0 else -2.2)
			rx = clampf(rx, -HALF_W + 1.0, HALF_W - 1.0)
			# D-736: high up, nose up, just under the bottom edge; it comes down
			# to its height as it flies on up the screen.
			_spawn("raider", Vector2(rx, RAIDER_FROM_Y), "raider", {"heading": -PI * 0.5, "fire": 1.0,
				"entering": true, "dive": RAIDER_DIVE})
		"roofs":   # D-789: an AA gun on a roof each side of the boulevard, this side's first
			var sd := -1.0 if x < 0.0 else 1.0
			for i in 2:
				var g := Vector2(sd * (1.0 if i == 0 else -1.0) * ROOF_X, top - 1.0 - i * ROOF_STAGGER)
				_spawn("roof", roof_at(g, ROOF_H), "roof", {"g": g, "roof_h": ROOF_H})
		"tanks":
			for i in 3:
				_spawn("tank", Vector2(clampf(x + (i - 1) * 1.1, -HALF_W + 0.8, HALF_W - 0.8), top - absf(i - 1) * 0.9), "ground", {"x0": x})   # D-671: one x0, so the three steer together
		"artillery":
			_spawn("artillery", Vector2(x, top), "ground", {})
		"gunboat":
			_spawn("gunboat", Vector2(x, top - 1.0), "ground", {})
		"patrol":   # D-775: two patrol boats abreast
			for sx in [-1.0, 1.0]:
				_spawn("patrol", Vector2(clampf(x + sx * 1.1, -HALF_W + 0.9, HALF_W - 0.9), top - 0.8 - (0.6 if sx > 0.0 else 0.0)), "ground",
					{"x0": clampf(x + sx * 1.1, -HALF_W + 1.5, HALF_W - 1.5), "side": sx})
		"sams":   # D-775: a missile truck
			_spawn("sam", Vector2(x, top), "ground", {"fire": 1.6})
		"terrain":   # D-857: a mixed stage's second land comes in
			land = str(opt.get("land", land))
			events.append(["terrain", land])
		"boss":
			var defs := boss_defs()
			if defs.size() == 1:
				duo.clear()   # (D-861: the rush's last one's bar goes)
				_spawn_boss(defs[0], 0.0, 0.0, 0.0, float(stage_def().get("boss_hp", 1.0)) if stage_def().get("rush", false) else 1.0)
			else:
				# D-857: two, side by side, DUO_GAP apart, the pair in the middle of the field.
				var hl := float(defs[0].half.x) * BOSS_SIZE
				var hr := float(defs[1].half.x) * BOSS_SIZE
				var c := (hl - hr) * 0.5
				var d := (hl + hr + DUO_GAP) * 0.5
				var sway := clampf(HALF_W - 0.1 - d - (hl + hr) * 0.5, 0.4, 2.0)   # (both kept inside the field)
				for k in 2:
					var b: Dictionary = defs[k]
					var hp := (DUO_HP_BASE + float(b.hp) * 0.5) * float(stage_def().get("boss_hp", 1.0))
					_spawn_boss(b, c + (d if k == 1 else -d), -1.0 if k == 0 else 1.0, sway, hp / float(b.hp))
			boss = bosses[0]
			var names: Array = []
			for b in defs:
				names.append(str(b.kind))
			events.append(["boss_warning", names[0], names[1] if names.size() > 1 else ""])


## A boss comes in from above the top edge at `x`. D-857: `side` -1 / 1 for
## the left / right one of a pair (0: alone), which sways `sway` either side
## of its place; `hp_k` times its own hit points. D-869: `k` its size (its
## hull, guns and their heights; the view scales its model by it).
func _spawn_boss(b: Dictionary, x: float, side: float, sway: float, hp_k: float, k := BOSS_SIZE) -> void:
	var hp := int(float(b.hp) * hp_k * minf(BOSS_LOOP_MAX, 1.0 + 0.5 * loop()))   # D-866: with a ceiling
	var nb := _spawn(str(b.kind), Vector2(x, -HALF_H - float(b.half.y) * k - 0.5), "boss",
		{"hp": hp, "max_hp": hp, "half": (b.half as Vector2) * k, "ground": b.ground, "score": 0, "boss": true,
		"lane": x, "duo": side, "duo_sway": sway, "size": k,
		"entering": true, "hold_y": b.hold_y, "sway": b.sway, "fire": 1.5,
		"gun": (b.gun as Vector2) * k, "reach": float(b.reach) * k, "barrels": float(b.get("barrels", 0.0)) * k, "gside": (b.side as Vector2) * k,
		"side_reach": float(b.side_reach) * k, "attacks": b.attacks,
		"gun_h": float(b.get("gun_h", 0.0)) * k, "side_h": float(b.get("side_h", 0.0)) * k,
		"gun_side": float(b.get("gun_side", 0.0)) * k, "aim_rate": b.get("aim_rate", BOSS_TURRET_TURN), "dodge": b.get("dodge", false),
		"side_aims": [PI * 0.5, PI * 0.5],
		"spiral_side": b.get("spiral_side", false), "spin_side": 1.0, "spinning": false,
		"beam_long": b.get("beam_long", 1.0), "beam_track": b.get("beam_track", false),
		"spiral_main": b.get("spiral_main", false), "spun": 0.0,
		"rear": (b.get("rear", Vector2.ZERO) as Vector2) * k, "rear_aims": [PI * 0.5, PI * 0.5], "rear_fire": REAR_GAP, "rear_k": 0})
	if b.has("mounts"):
		nb.mounts = []
		for m in b.mounts:   # [place, reach, spread, height]
			(nb.mounts as Array).append([(m[0] as Vector2) * k, float(m[1]) * k, float(m[2]) * k, float(m[3]) * k])
		nb.main = b.main
		nb.aims = []
		for i in (b.mounts as Array).size():
			(nb.aims as Array).append(PI * 0.5)
	bosses.append(nb)
	duo.append(nb)


## D-789: how far up the screen a raider is `t` s after it shows up: fast at
## first, slowing evenly to a stop at RAIDER_HOLD_Y.
static func raider_y(t: float) -> float:
	var u := clampf(t / RAIDER_IN, 0.0, 1.0)
	return RAIDER_HOLD_Y + (RAIDER_FROM_Y - RAIDER_HOLD_Y) * (1.0 - u) * (1.0 - u)


## D-789: where a gun on a roof `h` high over the ground point `g` is seen.
static func roof_at(g: Vector2, h: float) -> Vector2:
	return EYE + (g - EYE) / (1.0 - h / GROUND_EYE)


## D-789: the view stands a roof gun on a real building: where it stands on
## the ground and how high its roof is (before it comes on screen).
func place_roof(id: int, g: Vector2, h: float) -> void:
	for e in enemies:
		if int(e.id) == id and e.path == "roof":
			e.g = g
			e.roof_h = h
			e.pos = roof_at(g, h)


func _rate() -> float:
	return float(DIFFICULTIES[difficulty].rate) * (1.0 + 0.25 * loop()) * FIRE_BOOST * float(stage_def().get("rate", 1.0))


func _bullet_speed() -> float:
	# D-721: 5 % faster, and 2 % more for every stage behind the jet.
	# D-789: from the second time round, half as fast again (was 10 % each time round), then 10 % more each time.
	var round_k := 1.0 if loop() == 0 else 1.5 + 0.1 * (loop() - 1)
	# D-865: the 2 % a stage counts from the round's first (it ran on over every round before).
	return float(DIFFICULTIES[difficulty].bullet) * round_k * BULLET_BOOST * BULLET_FASTER * (1.0 + BULLET_PER_STAGE * stage_index()
		+ BULLET_PAST_7 * maxi(0, stage_index() - (STAGES.size() - 1)))


## D-580: an aircraft goes where its nose points. It turns towards `want`
## (rad) no faster than `rate` (rad/s) and flies on; `e.turn` is how hard it
## is turning, for the view to bank it by.
const DIVE_TIME := 2.6               # D-583: s a fighter takes to come down into the fight
const DIVE_TURN_TIME := 2.0          # D-602: the last of them are its half turn; before that it flies straight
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
	var player := Vector2(player_x, player_y)
	_move_enemies_to(dt, player)
	cur = _lead()


func _move_enemies_to(dt: float, player: Vector2) -> void:
	for e in enemies.duplicate():
		cur = _nearest(e.pos)   # D-777: each goes for the nearest jet
		if e.boss and int(e.beam) > 0 and pilots.size() > 1:   # D-791: a beam goes for the jet picked for it
			var bp: Pilot = pilots[int(e.get("beam_pilot", 0)) % pilots.size()]
			if bp.alive and not bp.out:
				cur = bp
		player = Vector2(player_x, player_y)
		e.t += dt
		e.flash = maxf(0.0, e.flash - dt)
		var pos: Vector2 = e.pos
		var away: bool = e.entering and not e.boss   # still up in its dive: out of the fight
		if away and e.path == "bomber":   # D-728, D-735
			# Down the screen, nose first, slowing evenly to BOMBER_SPEED.
			e.dive = float(e.dive) - dt
			var bt := clampf(BOMBER_DIVE - float(e.dive), 0.0, BOMBER_DIVE)
			var hy := float(e.get("hold_y", BOMBER_HOLD_Y))
			var fy := float(e.get("from_y", BOMBER_FROM_Y))
			var v0 := 2.0 * (hy - fy) / BOMBER_DIVE - BOMBER_SPEED
			pos.y = fy + v0 * bt + 0.5 * (BOMBER_SPEED - v0) / BOMBER_DIVE * bt * bt
			e.heading = PI * 0.5
			if float(e.dive) <= 0.0:
				pos.y = hy
				e.entering = false
				e.dive = 0.0
				e.t = 0.0
				_bomber_turn(e, pos)
		elif away and e.path == "raider":   # D-736: straight up the screen, coming down as it goes
			e.dive = float(e.dive) - dt
			pos.y = raider_y(RAIDER_DIVE - float(e.dive))   # D-789: fast, slowing
			e.heading = -PI * 0.5
			if float(e.dive) <= 0.0:
				e.entering = false
				e.dive = 0.0
				e.t = 0.0
		elif away:
			# D-583: it comes down from high above (the view has its height) to
			# where its attack starts.
			# D-602: no circling: like any aircraft it goes where its nose
			# points, at its own speed. Straight on overhead, then one steady
			# half turn to its side that ends as it levels out.
			e.dive = float(e.dive) - dt
			e.turn = 0.0
			if float(e.dive) < DIVE_TURN_TIME:
				e.turn = -float(e.side) * PI / DIVE_TURN_TIME
				e.heading = float(e.heading) + float(e.turn) * dt
			pos += Vector2(cos(e.heading), sin(e.heading)) * float(e.speed) * dt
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
						if pos.distance_to(player) < 3.6 or pos.y > player_y - 2.8 or e.t > 6.0:
							e.phase = 2
							e.side = 1.0 if pos.x >= player_x else -1.0
					else:
						pos = _fly(e, pos, (-0.4 if float(e.side) > 0.0 else PI + 0.4), BREAK_TURN, dt)
				"flank":
					# D-612: in from the side to the middle of the field, then it hunts.
					var mid := Vector2(0.0, FLANK_TO_Y)
					pos = _fly(e, pos, (mid - pos).angle(), HUNT_TURN, dt)
					if pos.distance_to(mid) < 1.2 or e.t > 6.0:
						e.path = "hunt"
						e.phase = 1
						e.t = 0.0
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
						if pos.y > player_y - 5.1:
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
					# D-736: it always flies nose first: down the screen to
					# BOMBER_HOLD_Y, a U-turn outwards (half an ellipse, at
					# BOMBER_SPEED all the way round, so it keeps moving the way
					# its nose points), then on up and off the top, slowing.
					e.turn = 0.0
					if int(e.phase) == 0:
						e.heading = PI * 0.5
						pos.y += BOMBER_SPEED * dt
						if pos.y >= float(e.get("hold_y", BOMBER_HOLD_Y)):
							_bomber_turn(e, pos)
					elif int(e.phase) == 1:
						var sd := float(e.side)
						var r: Vector2 = e.get("r", BOMBER_TURN_R)
						var th := float(e.c)
						var tan := Vector2(sd * r.x * sin(th), r.y * cos(th))
						th = minf(PI, th + BOMBER_SPEED * dt / maxf(tan.length(), 0.01))
						e.c = th
						var o: Vector2 = e.from
						pos = o + Vector2(sd * r.x * (1.0 - cos(th)), r.y * sin(th))
						var h := Vector2(sd * r.x * sin(th), r.y * cos(th)).angle()
						e.turn = wrapf(h - float(e.heading), -PI, PI) / maxf(dt, 0.0001)
						e.heading = h
						if th >= PI:
							e.phase = 2
							e.heading = -PI * 0.5
							e.speed = BOMBER_SPEED
					else:
						e.speed = move_toward(float(e.speed), BOMBER_AWAY, 0.6 * dt)
						e.heading = -PI * 0.5
						pos.y -= float(e.speed) * dt
				"ram":
					# D-650: it turns onto the jet as fast as it can and flies into it;
					# past the jet it can not come round, and goes off the bottom.
					var want: float = (player - pos).angle() if (alive and pos.y < player_y - 0.4) else float(e.heading)
					pos = _fly(e, pos, want, DRONE_TURN, dt)
				"rocket":   # D-698: straight on, the way it was fired
					pos = _fly(e, pos, float(e.heading), 0.0, dt)
				"raider":
					# D-650: up from behind, past us, to RAIDER_HOLD_Y; there it sways
					# and fires back for RAIDER_STAY, then flies on off the top.
					if int(e.phase) == 0:   # D-789: on along its curve, slowing to a stop at its place
						pos.y = raider_y(RAIDER_DIVE + float(e.t))
						if float(e.t) >= RAIDER_IN - RAIDER_DIVE:
							pos.y = RAIDER_HOLD_Y
							e.phase = 1
							e.t = 0.0
					elif int(e.phase) == 1:
						pos.x = clampf(pos.x + sin(float(e.t) * 0.9) * 0.9 * dt, -HALF_W + 1.0, HALF_W - 1.0)
						if float(e.t) > RAIDER_STAY:
							e.phase = 2
					else:
						pos.y -= 4.5 * dt
					e.heading = -PI * 0.5
				"roof":   # D-789: the building slides by with the ground; the gun on it is seen higher
					e.g = (e.g as Vector2) + Vector2(0.0, speed * dt)
					pos = roof_at(e.g, float(e.roof_h))
				"ground":
					pos.y += speed * dt
					if e.kind == "tank":
						# D-671: it drives: forward the way its hull points, swinging
						# from side to side of straight down the screen (each tank
						# in its own time), and away from the field's edge.
						var want := PI * 0.5 + sin(float(e.t) * TANK_WEAVE + float(e.x0) * 2.3) * TANK_SWING
						if absf(pos.x) > HALF_W - 1.4:
							want = PI * 0.5 + signf(pos.x) * TANK_SWING
						var turn := clampf(wrapf(want - float(e.heading), -PI, PI), -TANK_TURN * dt, TANK_TURN * dt)
						e.heading = float(e.heading) + turn
						pos += Vector2(cos(e.heading), sin(e.heading)) * TANK_SPEED * dt
					if e.kind == "gunboat":
						pos.y -= 0.5 * dt   # under way, so it stays in the fight a little longer
					if e.kind == "patrol":   # D-775: faster under way, and weaving
						pos.y -= PATROL_SPEED * dt
						pos.x = float(e.x0) + sin(float(e.t) * 1.3) * 0.6 * float(e.side)
				"boss":
					_move_boss(e, dt)
					pos = e.pos
		e.pos = pos
		if e.path != "boss" and not away:
			var bearing := (player - pos).angle()
			if e.kind == "artillery" or e.kind == "roof":   # D-702: its guns take time to come round
				bearing = float(e.aim) + clampf(wrapf(bearing - float(e.aim), -PI, PI), -GUN_TURN * dt, GUN_TURN * dt)
			e.aim = bearing
			_enemy_fire(e, dt, player)
		if not e.ground and not away and _kick_hit_any(pos, e.half) and not e.boss:   # or into a wingman
			_credit = cur.index
			_hurt(e, 3)
		# Flying into the jet.
		var passing: bool = e.path == "raider" and int(e.phase) == 0   # D-650: coming up past us: it is not flown into
		for pl in pilots:
			cur = pl
			if not e.ground and not away and not passing and alive and alt > 0.9 and safe_t <= 0.0 and roll_t <= 0.0 \
					and absf(pos.x - player_x) < float(e.half.x) + PLAYER_BODY.x \
					and absf(pos.y - player_y) < float(e.half.y) + PLAYER_BODY.y:
				if not e.boss:
					_credit = cur.index
					_hurt(e, 3)
				_player_hit(DMG_CRASH)
		# (D-609: a flight from the side starts further out than that.)
		var gone: bool = (pos.y > HALF_H + float(e.half.y) + 0.6 and e.path != "raider") or (absf(pos.x) > HALF_W + 3.0 and e.t > 3.0) \
			or (pos.y < -HALF_H - 4.0 and e.t > 3.0 and e.path != "roof") \
			or (e.path == "bomber" and int(e.phase) == 2 and pos.y < -HALF_H - float(e.half.y) - 0.6) \
			or (e.path == "raider" and int(e.phase) == 2 and pos.y < -HALF_H - float(e.half.y) - 0.6)
		if gone and not e.boss and enemies.has(e):
			enemies.erase(e)
			events.append(["enemy_gone", e.id])
			_group_lost(e, false)


## D-736: a bomber at its place starts its U-turn. D-763: inwards, towards
## the middle of the view (one in the middle picks a side; one of a pair has its side).
func _bomber_turn(e: Dictionary, pos: Vector2) -> void:
	e.phase = 1
	e.c = 0.0   # how far round its half ellipse it is (0 to PI)
	e.from = pos
	if e.has("pair_side"):
		e.side = float(e.pair_side)
		return
	var off := pos.x - view_x
	e.side = (-1.0 if off > 0.0 else 1.0) if absf(off) > 0.3 else (1.0 if int(e.id) % 2 == 0 else -1.0)


func _enemy_fire(e: Dictionary, dt: float, player: Vector2) -> void:
	if state != State.PLAY or not alive:
		return
	var pos: Vector2 = e.pos
	# Nothing fires from off screen (above it, or to the side of the slice
	# the player sees), or from so low that it can't be dodged.
	if pos.y < -HALF_H + 0.3 or pos.y > minf(FIRE_LOW, player_y - FIRE_BEHIND) or absf(pos.x - view_x) > view_half + 0.2:
		return
	e.fire -= dt * _rate() * float(stage_def().get("wave_rate", 1.0)) * (ELITE_RATE if e.get("elite", false) else 1.0)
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
				e.fire = 2.4 if e.path != "cork" else 2.0   # D-590: they all keep at it; D-609: more often (3.2, 2.6)
				if _rng.randf() < 0.85 + 0.15 * loop():
					var nose_at := pos + Vector2.from_angle(float(e.heading)) * 0.55   # from its nose (D-598)
					if e.get("skin", "") == "ace" and (player - nose_at).y >= 1.0:   # D-772: three at a time
						for a in [-0.2, 0.0, 0.2]:
							_bullet(nose_at, Vector2.from_angle((player - nose_at).angle() + a) * 5.4, "ball")
					else:
						_aimed(nose_at, player, 5.2)
		"heli":
			e.burst = (int(e.burst) + 1) % 3
			e.fire = 1.7 if e.burst == 0 else 0.22
			var chin := _gun(pos, player, 0.8)   # its chin gun
			if e.get("skin", "") == "heavy" and int(e.burst) == 0 and (player - chin).y >= 1.0:   # D-772: a fan of five to end each burst
				for a in [-0.44, -0.22, 0.0, 0.22, 0.44]:
					_bullet(chin, Vector2.from_angle((player - chin).angle() + a) * 4.6, "ball")
			else:
				_aimed(chin, player, 5.0)
		"bomber":
			e.fire = 1.4
			# a gun in each wing and one in the tail (D-609: and two more in the wings; D-627: it flies away from us)
			for g in [[-0.55, Vector2(-0.95, 0.15)], [-0.28, Vector2(-0.62, 0.25)], [0.0, Vector2(0.0, 0.8)],
					[0.28, Vector2(0.62, 0.25)], [0.55, Vector2(0.95, 0.15)]]:
				_bullet(pos + (g[1] as Vector2), Vector2.from_angle((player - pos).angle() + float(g[0])) * 4.2, "ball")
		"drone":
			e.fire = 10.0   # it has no gun
			if e.get("skin", "") == "sting":   # D-772: this kind has
				e.fire = 1.25
				if int(e.phase) == 1:
					_aimed(pos, player, 5.0)
		"raider":
			# D-650: its two turrets fire back at the jet: bursts of four from each.
			if int(e.phase) != 1:
				e.fire = 0.3
			else:
				e.burst = (int(e.burst) + 1) % 4
				e.fire = 1.5 if int(e.burst) == 0 else 0.16
				for g in RAIDER_GUNS:
					_aimed(_gun(pos + (g as Vector2), player, 0.3), player, 5.4)
		"tank":
			e.fire = 2.2
			var barrel := _gun(pos, player, 0.6)   # the end of its barrel (D-614: a shell)
			if e.get("skin", "") == "heavy" and (player - barrel).y >= 1.0:   # D-772: two shells
				e.fire = 1.9
				for a in [-0.1, 0.1]:
					_bullet(barrel, Vector2.from_angle((player - barrel).angle() + a) * SHELL_SPEED, "shell")
			else:
				_aimed(barrel, player, SHELL_SPEED, "shell")
		"artillery":
			e.fire = 1.9   # D-614: more often (2.8), two at a time, faster (3.4)
			# D-702: it fires where its guns point, which may not be at the jet yet.
			var bore := Vector2.from_angle(float(e.aim))
			var muzzle := pos + bore * 0.9   # D-651: the new gun's barrels are longer
			if (player - muzzle).y >= 1.0 and bore.y > 0.2:
				for a in [-0.11, 0.11]:
					_bullet(muzzle, Vector2.from_angle(float(e.aim) + a) * SHELL_SPEED, "shell")
		"roof":   # D-789: its twin barrels, two at a time where they point
			e.fire = 2.1
			var bore := Vector2.from_angle(float(e.aim))
			var muzzle := pos + bore * 0.45
			if (player - muzzle).y >= 1.0 and bore.y > 0.2:
				for a in [-0.07, 0.07]:
					_bullet(muzzle, Vector2.from_angle(float(e.aim) + a) * 4.6, "ball")
		"patrol":   # D-775: a fan of three from its bow gun
			e.fire = 1.7
			var bow := _gun(pos + Vector2(0.0, -0.55), player, 0.3)
			if (player - bow).y >= 1.0:
				for a in [-0.2, 0.0, 0.2]:
					_bullet(bow, Vector2.from_angle((player - bow).angle() + a) * 4.6, "ball")
		"sam":   # D-775: a rocket at the jet
			e.fire = 3.4
			if (player - pos).y >= 2.0:
				_launch_rocket(pos + Vector2(0.0, 0.3), (player - pos).angle())
		"gunboat":
			e.fire = 1.5
			# its two turrets (where the view mounts them: TURRETS)
			_aimed(_gun(pos + Vector2(0, -0.72), player, 0.42), player, SHELL_SPEED, "shell")   # D-614: its main gun fires shells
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
	events.append(["enemy_fire", pos, kind, vel])   # (D-758: its way, for the muzzle flash)


## D-857: the boss whose beam is charging or burning (one at a time), if any.
func beam_boss() -> Dictionary:
	for b in bosses:
		if int(b.beam) > 0:
			return b
	return {}


## D-857: the other boss of a pair, while it lives.
func _mate(e: Dictionary) -> Dictionary:
	if float(e.get("duo", 0.0)) == 0.0:
		return {}
	for b in bosses:
		if b != e:
			return b
	return {}


## Where a boss's fire comes from: the tips of its main turret's barrels (D-611).
## D-857: the one whose beam is on, else the first.
func boss_mouth() -> Vector2:
	var b := beam_boss()
	if b.is_empty():
		b = boss
	if b.is_empty():
		return Vector2.ZERO
	return _mouth_of(b)


## D-751: which way a boss's beam points: down the screen, or (`beam_track`) along its gun.
func beam_dir() -> Vector2:
	var b := beam_boss()
	if b.is_empty():
		b = boss
	if b.is_empty() or not b.get("beam_track", false):
		return Vector2(0.0, 1.0)
	return Vector2.from_angle(float(b.aim))


## D-753: the angle that puts the line out of a boss's muzzle through `target`.
## The muzzle moves as the gun turns (it is ahead of the turret, and maybe to
## one side), so this settles on it in a few steps.
func _aim_through(e: Dictionary, target: Vector2) -> float:
	var was := float(e.aim)
	var a := (target - _mount(e, e.get("gun", Vector2.ZERO), Vector2.ZERO, float(e.get("gun_h", 0.0)))).angle()
	for i in 4:
		e.aim = a
		a = (target - _mouth_of(e)).angle()
	e.aim = was
	return a


func _in_beam(e: Dictionary, mouth: Vector2, p: Vector2) -> bool:
	if not e.get("beam_track", false):
		return absf(p.x - mouth.x) < BEAM_HALF + PLAYER_HIT.x
	var dir := Vector2.from_angle(float(e.aim))
	var rel := p - mouth
	return rel.dot(dir) > -PLAYER_HIT.y and absf(rel.cross(dir)) < BEAM_HALF + PLAYER_HIT.x


## D-613: the end of barrel `lat` (-1, 0, 1) of a boss's turret `i`, as it points.
func _tip(e: Dictionary, i: int, lat: float = 0.0) -> Vector2:
	var m: Array = e.mounts[i]
	var dir := Vector2.from_angle(float(e.aims[i]))
	# D-761: as the view sees it: turned with the hull as it steers, and its height (m[3]) seen up the slope.
	return _mount(e, m[0], dir * float(m[1]) + dir.orthogonal() * float(m[2]) * lat, float(m[3]) if m.size() > 3 else 0.0)


func _mouth_of(e: Dictionary) -> Vector2:
	if e.has("mounts"):
		return _tip(e, int(e.main))
	var dir := Vector2.from_angle(float(e.aim))
	return _mount(e, e.get("gun", Vector2.ZERO), dir * float(e.get("reach", 0.0)) + Vector2(-dir.y, dir.x) * float(e.get("gun_side", 0.0)),
		float(e.get("gun_h", 0.0)))


## D-762: the muzzle of one barrel of a triple main gun (`lat` -1, 0, 1:
## across it; +1 on the side a shot turned by + goes), or the mouth if it has one barrel.
func _barrel_of(e: Dictionary, lat: float) -> Vector2:
	if float(e.get("barrels", 0.0)) <= 0.0 or lat == 0.0:
		return _mouth_of(e)
	var dir := Vector2.from_angle(float(e.aim))
	return _mount(e, e.get("gun", Vector2.ZERO), dir * float(e.get("reach", 0.0)) + Vector2(-dir.y, dir.x) * float(e.barrels) * lat,
		float(e.get("gun_h", 0.0)))


## D-764: a boss's rear corner guns ("rear": the +x one's place; the view's
## turrets 3 and 4): they follow the jet and, through every attack but the
## beam, take turns at an aimed shot every REAR_GAP s.
const REAR_GAP := 0.9
const REAR_SPEED := 5.0


func _rear_guns(e: Dictionary, dt: float, player: Vector2, attack: int) -> void:
	var rg: Vector2 = e.get("rear", Vector2.ZERO)
	if rg == Vector2.ZERO:
		return
	var tips: Array = []
	for k in 2:
		var sx := 1.0 if k == 0 else -1.0
		var at := _mount(e, Vector2(rg.x * sx, rg.y), Vector2.ZERO, float(e.get("side_h", 0.0)))
		var most := BOSS_TURRET_TURN * dt
		e.rear_aims[k] = float(e.rear_aims[k]) + clampf(wrapf((player - at).angle() - float(e.rear_aims[k]), -PI, PI), -most, most)
		var dir := Vector2.from_angle(float(e.rear_aims[k]))
		tips.append(_mount(e, Vector2(rg.x * sx, rg.y), dir * float(e.side_reach), float(e.get("side_h", 0.0))))
	if e.entering or int(e.beam) != 0 or attack == 4 or state != State.PLAY or not alive:
		return
	e.rear_fire = float(e.rear_fire) - dt * _rate() * float(stage_def().get("boss_rate", 1.0))
	if float(e.rear_fire) > 0.0:
		return
	e.rear_fire = REAR_GAP
	var k := int(e.rear_k) % 2
	e.rear_k = int(e.rear_k) + 1
	var from: Vector2 = tips[k]
	if (player - from).y >= 1.0:   # (never back up the screen)
		_bullet(from, Vector2.from_angle(float(e.rear_aims[k])) * REAR_SPEED, "ball")


## D-704: the muzzle of one of the robot's vulcan cannons (`s`: -1 or 1), when it points along `a`.
func _vulcan(e: Dictionary, s: float, a: float) -> Vector2:
	var dir := Vector2.from_angle(a)
	var sg: Vector2 = e.gside
	return _mount(e, e.get("gun", Vector2.ZERO), dir * float(e.side_reach) + Vector2(-dir.y, dir.x) * sg.x * s, float(e.get("side_h", 0.0)))


## The boss comes down to its line, then sways across it and works through
## its attacks: aimed fans, a wide fan of slow balls, straight streams with
## gaps to sit in, and (D-609) a spiral of balls and a beam straight down
## the screen, which charges first. Below half health everything comes faster.
func _move_boss(e: Dictionary, dt: float) -> void:
	var pos: Vector2 = e.pos
	if e.entering:
		pos.y += 2.2 * dt
		if pos.y >= float(e.hold_y):
			pos.y = float(e.hold_y)
			e.entering = false
			e.t = 0.0
			var mate := _mate(e)
			if not mate.is_empty() and not mate.entering:
				mate.t = 0.0   # D-857: a pair starts its fight together, so they sway as one
			events.append(["boss_ready"])
		e.pos = pos
		return
	var was := pos.x
	# D-710: it holds its course for the first BOSS_STRAIGHT s of the fight, then eases into its swaying.
	var st := maxf(0.0, float(e.t) - BOSS_STRAIGHT)
	if float(e.duo) != 0.0 and not e.ground:   # D-869: the one flying of a pair: across the whole field, over the other,
		# against its sway, so they cross
		var s := smoothstep(0.0, 2.5, st)
		pos.x = lerpf(float(e.lane), 0.0, s) - sin(st * 0.55) * (HALF_W - DUO_EDGE - float(e.half.x)) * s
	elif float(e.duo) != 0.0:   # D-857: one of a pair: about its own place, the two in step
		pos.x = float(e.lane) + sin(st * 0.55) * float(e.duo_sway) * smoothstep(0.0, 2.5, st)
	else:
		pos.x = sin(st * 0.55) * float(e.sway) * XS * smoothstep(0.0, 2.5, st)
	if e.ground:   # D-678, D-703: it steers the way it goes over the ground (it was the view's)
		var want := clampf(atan2((pos.x - was) / maxf(dt, 0.0001), maxf(speed, 1.2)), -BOSS_STEER, BOSS_STEER)
		e["steer"] = lerpf(float(e.get("steer", 0.0)), want, minf(1.0, dt * 3.0))
	if not e.ground:
		pos.y = float(e.hold_y) + sin(e.t * 0.9) * 0.6
	var player := Vector2(player_x, player_y)
	if e.get("dodge", false):
		# D-733: the gunship does not sway: it side-slips, quickly, out of the
		# jet's line of fire, to one side and the other, its nose on the jet all
		# the time. Still while its beam is on.
		pos.x = was
		e["dodge_t"] = float(e.get("dodge_t", 0.0)) - dt
		if st > 0.0 and int(e.beam) == 0 and float(e.dodge_t) <= 0.0:
			var side := (1.0 if pos.x >= player_x else -1.0) if absf(pos.x - player_x) < DODGE_NEAR else (1.0 if _rng.randf() < 0.5 else -1.0)
			var to := player_x + side * _rng.randf_range(DODGE_MIN, DODGE_MAX)
			if absf(to) > HALF_W - DODGE_EDGE:   # no room that side: the other
				to = player_x - side * _rng.randf_range(DODGE_MIN, DODGE_MAX)
			e["dodge_x"] = clampf(to, -HALF_W + DODGE_EDGE, HALF_W - DODGE_EDGE)
			e["dodge_t"] = _rng.randf_range(DODGE_EVERY.x, DODGE_EVERY.y) * (1.0 if e.hp > int(e.max_hp) / 2 else 0.7)
		if int(e.beam) == 0:
			pos.x = lerpf(was, float(e.get("dodge_x", was)), 1.0 - exp(-DODGE_RATE * dt))
		e["bank"] = lerpf(float(e.get("bank", 0.0)), clampf((pos.x - was) / maxf(dt, 0.0001) / 9.0, -1.0, 1.0), minf(1.0, dt * 8.0))
		var nose: float = PI * 0.5 if int(e.beam) > 0 else (player - pos).angle()
		e.heading = float(e.heading) + clampf(wrapf(nose - float(e.heading), -PI, PI), -DODGE_TURN * dt, DODGE_TURN * dt)
	var mate := _mate(e)
	if not mate.is_empty() and e.ground and mate.ground:   # D-857: never into its partner, nor past it (D-869: unless one flies over)
		var need := float(e.half.x) + float(mate.half.x) + DUO_MIN_GAP
		if float(e.duo) < 0.0:
			pos.x = minf(pos.x, float(mate.pos.x) - need)
		else:
			pos.x = maxf(pos.x, float(mate.pos.x) + need)
		if e.has("dodge_x"):   # (the gunship's next side-slip stays its side too)
			if float(e.duo) < 0.0:
				e.dodge_x = minf(float(e.dodge_x), float(mate.pos.x) - need)
			else:
				e.dodge_x = maxf(float(e.dodge_x), float(mate.pos.x) + need)
	e.pos = pos
	var rage := 1.0 if e.hp > int(e.max_hp) / 2 else 1.45
	var attacks: Array = e.get("attacks", [0, 1, 2, 3, 4])
	var attack: int = attacks[int(e.phase) % attacks.size()]
	# Its turrets follow the jet (D-611: the main one from where it stands);
	# for the beam they point straight down the screen.
	# D-745: every turret points where it fires: the main one down the screen
	# for the wide fan, along the spiral as it lays it; they come round at
	# BOSS_TURRET_TURN (the shots leave along the barrels).
	var at_jet: float = (player - _mount(e, e.get("gun", Vector2.ZERO), Vector2.ZERO, float(e.get("gun_h", 0.0)))).angle()
	var bearing: float = PI * 0.5 if int(e.beam) > 0 else at_jet
	if int(e.beam) > 0 and e.get("beam_track", false):
		# D-751: it follows the jet while it charges, and holds still from
		# BEAM_LOCK before it fires until the beam is out.
		# D-753: aimed so the line from its muzzle (off to the side, for the robot) runs through the
		# jet's middle; from the lock, through where the jet was then (it keeps swaying: the beam pivots).
		if int(e.beam) == 1 and float(e.beam_t) > BEAM_LOCK:
			e["beam_at"] = player
		bearing = _aim_through(e, e.get("beam_at", player))
	var own_spiral: bool = not e.has("mounts") and not e.get("spiral_side", false)
	if int(e.beam) == 0 and not e.has("mounts"):
		if attack == 1:
			bearing = PI * 0.5
		elif attack == 3 and own_spiral:
			bearing = float(e.spiral)
	if own_spiral and attack != 3:
		e.spiral = float(e.aim)   # its spiral starts from where it points
	if float(e.get("aim_t", 0.0)) > 0.0 and int(e.beam) == 0:   # D-704: held on what an attack points it at
		e["aim_t"] = float(e.aim_t) - dt
		bearing = float(e.aim_to)
	if float(e.get("aim_rate", 0.0)) > 0.0:   # ... and it takes time to come round
		var most := float(e.aim_rate) * dt
		bearing = float(e.aim) + clampf(wrapf(bearing - float(e.aim), -PI, PI), -most, most)
	if e.get("dodge", false):   # D-733: its guns are fixed: they point where its nose does
		bearing = float(e.heading)
	if e.get("spiral_main", false) and attack == 3 and int(e.beam) == 0 and state == State.PLAY and alive and int(e.burst) > 0:
		# D-752: from its first shot its turret spins (faster than it otherwise turns), two whole turns.
		var step := SPIRAL_SPIN * SPIRAL_MAIN_PACE * rage * dt
		e.spiral = float(e.spiral) + step
		e.spun = float(e.spun) + step
		bearing = float(e.spiral)
	e.aim = bearing
	if state != State.PLAY or not alive:
		return
	if e.has("mounts"):
		# D-613: each turret follows the jet from where it stands; for the
		# spiral the main one spins instead, quickly.
		for i in (e.mounts as Array).size():
			var mi: Array = e.mounts[i]   # (D-761: from where it is seen)
			e.aims[i] = (player - _mount(e, mi[0], Vector2.ZERO, float(mi[3]) if mi.size() > 3 else 0.0)).angle()
		if attack == 3:
			e.spiral = wrapf(float(e.spiral) + SPIRAL_SPIN * rage * dt, 0.0, TAU)
			e.aims[int(e.main)] = float(e.spiral)
		else:
			e.spiral = float(e.aims[int(e.main)])   # it starts its spin from where it points
	# D-740: a wing turret's spiral: that turret spins as it fires (`spinning`, for the view).
	e.spinning = bool(e.get("spiral_side", false)) and attack == 3 and int(e.beam) == 0
	if e.spinning:
		e.spiral = wrapf(float(e.spiral) + SPIRAL_SPIN * rage * dt * float(e.spin_side), 0.0, TAU)
	elif e.get("spiral_side", false):   # it starts its spin from where that turret points
		e.spiral = float(e.side_aims[0 if float(e.spin_side) > 0.0 else 1])
	# D-745: the side turrets ([+x, -x]): at the jet from where each stands,
	# straight down the screen for their streams, spinning for the wing's spiral.
	var sg_all: Vector2 = e.get("gside", Vector2.ZERO)
	for k in 2:
		var sx := 1.0 if k == 0 else -1.0
		var want := (player - _mount(e, Vector2(sg_all.x * sx, sg_all.y), Vector2.ZERO, float(e.get("side_h", 0.0)))).angle()
		if e.spinning and sx == float(e.spin_side):
			e.side_aims[k] = float(e.spiral)
			continue
		if attack == 2 and int(e.beam) == 0:
			want = PI * 0.5
		elif attack == 17 and int(e.beam) == 0:   # D-770: the helix: they swing in and out together, mirrored
			want = PI * 0.5 - sx * HELIX_SWING * sin(float(e.t) * HELIX_RATE)
		var most := BOSS_TURRET_TURN * dt
		e.side_aims[k] = float(e.side_aims[k]) + clampf(wrapf(want - float(e.side_aims[k]), -PI, PI), -most, most)
	_rear_guns(e, dt, player, attack)
	var mouth: Vector2 = _mouth_of(e)
	# D-609: the beam: `beam` 1 while it charges (it shows where it will be),
	# 2 while it burns, straight down from the boss, which keeps swaying.
	if int(e.beam) > 0:
		e.beam_t = float(e.beam_t) - dt
		if int(e.beam) == 2 and alt > 0.9:
			var aimed_at := cur
			for pl in pilots:
				cur = pl
				if _in_beam(e, mouth, Vector2(player_x, player_y)):
					_player_hit(DMG_BEAM)
			cur = aimed_at
		if float(e.beam_t) <= 0.0:
			if int(e.beam) == 1:
				e.beam = 2
				e.beam_t = BEAM_TIME * float(e.get("beam_long", 1.0))   # D-744: the wing's burns twice as long
				events.append(["boss_beam", mouth])
			else:
				e.beam = 0
				e.phase = int(e.phase) + 1
				e.fire = 0.9
				events.append(["boss_beam_end"])
		return
	e.fire -= dt * _rate() * float(stage_def().get("boss_rate", 1.0)) * rage * (DUO_RATE if not _mate(e).is_empty() else 1.0)   # D-857: a pair each fire less
	if e.fire > 0.0:
		return
	match attack:
		5:   # D-613: a salvo: three shells from each bow turret, one from each barrel
			for i in [0, 1]:
				for lat in [-1.0, 0.0, 1.0]:
					_bullet(_tip(e, i, lat), Vector2.from_angle(float(e.aims[i]) - lat * 0.1) * SHELL_SPEED, "shell")   # (D-762: out the way its barrel stands)
			e.fire = 1.3
		6:   # D-613: the small turrets: fast, small, aimed
			for i in [3, 4]:
				_bullet(_tip(e, i), Vector2.from_angle(float(e.aims[i])) * 5.8, "ball")
			e.fire = 0.16
		7:   # D-613: the aft turret: long bursts, three abreast
			for lat in [-1.0, 0.0, 1.0]:
				_bullet(_tip(e, int(e.main), lat), Vector2.from_angle(float(e.aims[int(e.main)])) * 5.0, "ball")
			e.fire = 0.75 if (int(e.burst) + 1) % 6 == 0 else 0.11
		3 when e.has("mounts"):   # D-613: the spiral is the aft turret spinning as it fires (one barrel)
			_bullet(mouth, Vector2.from_angle(float(e.spiral)) * 3.6, "ball")
			if difficulty == "hard":   # D-659: a second arm, opposite
				_bullet(mouth, Vector2.from_angle(float(e.spiral) + PI) * 3.6, "ball")
			e.fire = 0.085
		3 when e.get("spiral_main", false):   # D-752: one stream, along where the turret points, for two turns
			_bullet(_barrel_of(e, float(int(e.get("spun_shot", 0)) % 3 - 1)), Vector2.from_angle(float(e.aim)) * 3.6, "ball")   # D-762: each barrel in turn
			e.spun_shot = int(e.get("spun_shot", 0)) + 1
			e.fire = (0.06 if difficulty == "hard" else 0.08) / SPIRAL_MAIN_PACE / SPIRAL_MAIN_DENSE   # (D-756: twice as dense)
			e.burst = 1   # (it has started: the turret spins)
			if float(e.spun) >= TAU * SPIRAL_TURNS:
				e.spun = 0.0
				e.burst = 0
				e.phase = int(e.phase) + 1
				e.fire += 0.9
			return
		3 when e.get("spiral_side", false):   # D-740: from the barrel of one wing turret, spinning
			var sg: Vector2 = e.gside
			var dir := Vector2.from_angle(float(e.spiral))
			var tip := _mount(e, Vector2(sg.x * float(e.spin_side), sg.y), dir * float(e.get("side_reach", 0.0)), float(e.get("side_h", 0.0)))
			_bullet(tip, dir * 3.6, "ball")
			e.fire = 0.06 if difficulty == "hard" else 0.085   # (D-659: hard, faster)
		3:   # D-609: a spiral: arms of balls that turn as they are laid
			var arms := 2 if rage <= 1.0 else 3
			if difficulty == "hard":   # D-659
				arms *= 2
			e.spiral = float(e.spiral) + SPIRAL_STEP
			for i in arms:
				_bullet(mouth, Vector2.from_angle(float(e.spiral) + TAU * i / arms) * 3.6, "ball")
			e.fire = 0.17   # D-612: half as many (was 0.085, 44 shots)
		10:   # D-704: the vulcans: a quick sweep from left to right, a short pause, and back
			var i := int(e.burst)
			var back := i >= SWEEP_SHOTS
			var k := float(i % SWEEP_SHOTS) / float(SWEEP_SHOTS - 1)
			var a := PI * 0.5 + lerpf(SWEEP_ARC, -SWEEP_ARC, 1.0 - k if back else k)
			e["aim_to"] = a
			e["aim_t"] = 0.5
			if i == 0 and absf(wrapf(a - float(e.aim), -PI, PI)) > 0.15:
				e.fire = 0.05   # it comes round to where the sweep starts first
				return
			_bullet(_vulcan(e, 1.0 if i % 2 == 0 else -1.0, a), Vector2.from_angle(a) * 5.4, "ball")
			e.fire = SWEEP_PAUSE if i == SWEEP_SHOTS - 1 else 0.075
		11:   # D-704: both vulcans at the jet, in a long burst
			for s in [-1.0, 1.0]:
				var from := _vulcan(e, s, float(e.aim))
				if (player - from).y >= 1.0:
					_bullet(from, Vector2.from_angle((player - from).angle() + _rng.randf_range(-0.05, 0.05)) * 5.8, "ball")
			e.fire = 0.13
		8:   # D-698: rockets, one at a time from each pod in turn, at where the jet is
			var pod := 1.0 if int(e.burst) % 2 == 0 else -1.0
			var from := _pod_of(e, pod)
			_launch_rocket(from, (player - from).angle())
			e.fire = 0.5
		9:   # D-698: a salvo: three from each pod, fanned out
			for pod in [-1.0, 1.0]:
				for a in [-0.3, 0.0, 0.3]:
					_launch_rocket(_pod_of(e, pod), float(e.aim) + a + pod * 0.12)
			e.fire = 1.7
		14:   # D-771: sniper volleys: three quick, fast shots at the jet from one side gun, then the other
			var vg: Vector2 = e.gside
			var vk := (int(e.burst) / 3) % 2
			var vsx := 1.0 if vk == 0 else -1.0
			var vdir := Vector2.from_angle(float(e.side_aims[vk]))
			var vfrom := _mount(e, Vector2(vg.x * vsx, vg.y), vdir * float(e.get("side_reach", 0.0)), float(e.get("side_h", 0.0)))
			if (player - vfrom).y >= 1.0:
				_bullet(vfrom, vdir * 7.4, "ball")
			e.fire = 0.62 if int(e.burst) % 3 == 2 else 0.11
		15:   # D-771: a pincer: a fan of five from each side gun in turn, crossing below
			var pg: Vector2 = e.gside
			var pk := int(e.burst) % 2
			var psx := 1.0 if pk == 0 else -1.0
			var pfrom := _mount(e, Vector2(pg.x * psx, pg.y), Vector2.from_angle(float(e.side_aims[pk])) * float(e.get("side_reach", 0.0)), float(e.get("side_h", 0.0)))
			for a in [-0.36, -0.18, 0.0, 0.18, 0.36]:
				_bullet(pfrom, Vector2.from_angle(float(e.side_aims[pk]) + a) * 4.4, "ball")
			e.fire = 0.5
		13:   # D-770: a ring of balls all round, but for a gap: fly through it
			var n := RING_SHOTS + (6 if difficulty == "hard" else 0)
			var gap_at := PI * 0.5 + _rng.randf_range(-0.9, 0.9)   # the gap: somewhere below
			var turn := _rng.randf() * TAU / n
			for i in n:
				var a := turn + TAU * i / n
				if absf(wrapf(a - gap_at, -PI, PI)) > RING_GAP:
					_bullet(mouth, Vector2.from_angle(a) * 3.4, "ball")
			e.fire = 0.95
		16:   # D-770: a curtain of shells with a gap in it, which walks across from one to the next
			var slot := int(e.get("gap_slot", 4)) + (1 if _rng.randf() < 0.5 else -1) * 2
			slot = clampi(slot, 1, CURTAIN_SHOTS - 3)
			e.gap_slot = slot
			for i in CURTAIN_SHOTS:
				if i == slot or i == slot + 1:
					continue
				var a := PI * 0.5 + (i - (CURTAIN_SHOTS - 1) * 0.5) * CURTAIN_STEP
				_bullet(_barrel_of(e, clampf(roundf((i - (CURTAIN_SHOTS - 1) * 0.5) / 4.0), -1.0, 1.0)), Vector2.from_angle(a) * (SHELL_SPEED - 0.6), "shell")
			e.fire = 0.85
		17:   # D-770: a double helix: both front guns, swinging in and out, mirrored
			var hg: Vector2 = e.gside
			for k in 2:
				var sx := 1.0 if k == 0 else -1.0
				var dir := Vector2.from_angle(float(e.side_aims[k]))
				_bullet(_mount(e, Vector2(hg.x * sx, hg.y), dir * float(e.get("side_reach", 0.0)), float(e.get("side_h", 0.0))), dir * 4.6, "ball")
			e.fire = 0.085
		12:   # D-748: a dense stream from the nose gun, along where the nose points (it follows the jet)
			_bullet(mouth, Vector2.from_angle(float(e.aim) + _rng.randf_range(-STREAM_SPREAD, STREAM_SPREAD)) * STREAM_SPEED, "ball")
			e.fire = STREAM_GAP
		4:   # D-609: the beam (D-745: its gun comes round to point down the screen as it charges)
			if not beam_boss().is_empty():   # D-857: one beam at a time: with its partner's on, the next attack
				e.phase = int(e.phase) + 1
				e.fire = 0.4
				return
			e.beam = 1
			# D-791: with two, the beams take turns: each goes for the jet the last one did not
			# (the first for either); one flying alone gets them all.
			if pilots.size() > 1:
				var pick := (int(e.beam_pilot) + 1) if e.has("beam_pilot") else _rng.randi_range(0, pilots.size() - 1)
				for i in pilots.size():
					var pl: Pilot = pilots[(pick + i) % pilots.size()]
					if pl.alive and not pl.out:
						pick = pl.index
						break
				e["beam_pilot"] = pick % pilots.size()
			e.beam_t = BEAM_CHARGE / rage
			events.append(["boss_charge", mouth])
			return
		0:   # aimed fans
			for a in [-0.22, 0.0, 0.22]:   # D-762: a triple gun: one from each barrel
				var from := _barrel_of(e, signf(a))
				_bullet(from, Vector2.from_angle((player - mouth).angle() + a) * 5.0, "ball")
			e.fire = 0.75
		1:   # a wide, slow fan
			for i in 9:   # (D-762: three from each barrel of a triple gun)
				_bullet(_barrel_of(e, clampf(roundf((i - 4) / 3.0), -1.0, 1.0)), Vector2.from_angle(PI * 0.5 + (i - 4) * 0.2 + sin(e.t) * 0.08) * (SHELL_SPEED - 0.4), "shell")
			e.fire = 1.5
		2:   # streams straight down from the side guns
			var sg: Vector2 = e.get("gside", Vector2(float(e.half.x) * 0.8, float(e.half.y) * 0.3))
			for k in 2:   # D-611: from the side turrets' tips; D-745: along their barrels (down the screen)
				var sx := 1.0 if k == 0 else -1.0
				var dir := Vector2.from_angle(float(e.side_aims[k]))
				_bullet(_mount(e, Vector2(sg.x * sx, sg.y), dir * float(e.get("side_reach", 0.0)), float(e.get("side_h", 0.0))), dir * 5.6, "ball")
			e.fire = 0.3
	e.burst = int(e.burst) + 1
	if int(e.burst) >= [5, 3, 12, 44 if e.has("mounts") or e.get("spiral_side", false) else 22, 1, 3, 16, 18, 8, 3, SWEEP_SHOTS * 2, 12, STREAM_SHOTS,
			4, 9, 6, 5, HELIX_SHOTS][attack]:
		e.burst = 0
		if attack == 3 and e.get("spiral_side", false):   # D-740: next time, the other wing's turret
			e.spin_side = -float(e.spin_side)
		e.phase = int(e.phase) + 1
		e.fire += 0.9


## D-698: the mouth of one of the desert turret's two launcher pods (`pod`:
## -1 or 1), as the turret points.
const POD_OUT := 0.94          # each pod, from the turret's middle
const POD_REACH := 0.7         # ... and its tubes' mouths, ahead of it
const ROCKET_SPEED := 5.2
const SWEEP_SHOTS := 13        # D-704: in each sweep of the vulcans
const SWEEP_ARC := 0.85        # rad, each side of straight down
const SWEEP_PAUSE := 0.55      # s between the sweep and the one back
const GUN_TURN := 1.1          # D-702: rad/s: how fast an artillery turret turns


func _pod_of(e: Dictionary, pod: float) -> Vector2:
	var dir := Vector2.from_angle(float(e.aim))
	return _mount(e, e.get("gun", Vector2.ZERO), dir * POD_REACH + Vector2(-dir.y, dir.x) * POD_OUT * pod, float(e.get("gun_h", 0.0)))


## D-703: where on the field a point of a ground boss is seen. `local`: on
## its hull (it turns with the hull as the boss steers); `out`: from there,
## as a turret points; `h`: how high above the ground. The view looks down a
## slope from below the field, so what stands high on a hull is seen further
## up the screen than the ground under it: shots left from under the muzzles.
const EYE := Vector2(0.0, 12.0)    # the view's camera, over the field (game.gd: CAM_Z)
const EYE_HEIGHT := 34.0           # ... and above it (CAM_HEIGHT)
const DODGE_NEAR := 1.8            # D-733: the jet is in line with it within this: it slips away from it
const DODGE_MIN := 2.2             # how far to the side of the jet it goes...
const DODGE_MAX := 4.0
const DODGE_EDGE := 2.0            # ... but no nearer the field's edge than this
const DODGE_EVERY := Vector2(1.0, 2.0)   # s between two side-slips (less when it is half shot)
const DODGE_RATE := 3.2            # how quickly it gets there
const DODGE_TURN := 2.2            # rad/s its nose comes round
const BOSS_STRAIGHT := 5.0         # D-710
const RING_SHOTS := 22             # D-770: in a ring (hard: 6 more)
const RING_GAP := 0.38             # rad each side of the gap's middle left open
const CURTAIN_SHOTS := 11          # D-770: in a curtain,
const CURTAIN_STEP := 0.17         # ... rad from one to the next
const HELIX_SHOTS := 44            # D-770: from each gun
const HELIX_SWING := 0.5           # rad each way
const HELIX_RATE := 3.4            # rad/s of its swing
const STREAM_SHOTS := 28           # D-748: the gunship's stream: how many,
const STREAM_GAP := 0.06           # ... how close together (s),
const STREAM_SPEED := 6.0          # ... how fast,
const STREAM_SPREAD := 0.03        # ... and how loose (rad either way)
const BOSS_TURRET_TURN := 5.0      # D-745: rad/s a boss's turrets come round (the robot's own: aim_rate)
const BOSS_STEER := 0.45           # D-678: rad, the most a ground boss turns off straight ahead


func _mount(e: Dictionary, local: Vector2, out: Vector2, h: float) -> Vector2:
	if e.get("dodge", false):   # D-733: it turns: so does everything on it
		local = local.rotated(float(e.heading) - PI * 0.5)
	if h <= 0.0:
		return (e.pos as Vector2) + local + out
	return EYE + ((e.pos as Vector2) - EYE + local.rotated(float(e.get("steer", 0.0))) + out) / (1.0 - h / EYE_HEIGHT)


func _launch_rocket(from: Vector2, heading: float) -> void:
	_spawn("rocket", from, "rocket", {"heading": heading, "speed": ROCKET_SPEED * _bullet_speed()})
	events.append(["enemy_fire", from, "rocket"])


func _kick_hit_any(p: Vector2, half: Vector2) -> bool:
	var was := cur
	var hit := false
	for pl in pilots:
		cur = pl
		if _kick_hit(p, half):
			hit = true
			break
	cur = was
	return hit


## A wingman in the way of something at `p` (half size `half`) is shot down (D-573).
func _kick_hit(p: Vector2, half: Vector2) -> bool:
	if god or not alive or alt < 0.9 or roll_t > 0.0 or state != State.PLAY:
		return false
	for i in 2:
		var at := Vector2(player_x + SIDEKICK_X * (i * 2 - 1), player_y + SIDEKICK_Y)
		if kicks[i] and absf(p.x - at.x) < SIDEKICK_HIT + half.x and absf(p.y - at.y) < SIDEKICK_HIT + half.y:
			if _kick_safe[i] > 0.0:
				return true   # (it stops the thing all the same)
			kick_hp[i] = int(kick_hp[i]) - 1
			_kick_safe[i] = KICK_SAFE
			if int(kick_hp[i]) > 0:   # D-658
				events.append(["kick_hit", at, i, int(kick_hp[i])])
				return true
			kicks[i] = false
			events.append(["kick_dead", at, i])
			return true
	return false


func _move_bullets(dt: float) -> void:
	var keep: Array = []
	var was_alive: Array = pilots.map(func(q): return q.alive)
	for b in bullets:
		b.pos += b.vel * dt
		var p: Vector2 = b.pos
		if p.y > HALF_H + 0.5 or p.y < -HALF_H - 1.0 or absf(p.x) > HALF_W + 0.6:
			continue
		var gone := false
		for pl in pilots:
			cur = pl
			if _kick_hit(p, Vector2(float(b.r), float(b.r))):
				gone = true
				break
			# D-659: a rolling jet throws back what reaches it.
			# D-680: straight back the way it came, twice as fast (it was aimed at
			# the nearest enemy, at a shot's speed).
			if alive and roll_t > 0.0 and alt > 0.9 and p.distance_to(Vector2(player_x, player_y)) < ROLL_REFLECT + float(b.r):   # D-691: a big one is caught by its edge
				shots.append({"id": _id(), "pos": p, "vel": -(b.vel as Vector2) * REFLECT_SPEED, "dmg": REFLECT_DMG * (2 if b.kind == "shell" else 1), "back": true, "of": b.kind, "by": pl.index})   # D-691: it is still what it was
				var back_pts := mini(THROWN_BONUS * (2 if b.kind == "shell" else 1), THROWN_STAGE_MAX - stage_thrown_points)
				pl.thrown += back_pts
				stage_thrown_points += back_pts
				_score(back_pts, pl.index)
				events.append(["reflect", p, pl.index, Vector2(player_x, player_y)])
				gone = true
				break
			if alive and alt > 0.9 and safe_t <= 0.0 and roll_t <= 0.0 \
					and absf(p.x - player_x) < PLAYER_HIT.x + float(b.r) and absf(p.y - player_y) < PLAYER_HIT.y + float(b.r):
				_player_hit(DMG_SHELL if b.kind == "shell" else DMG_BULLET)
				gone = true
				break
		if not gone:
			keep.append(b)
	cur = _lead()
	var lost := false
	for i in pilots.size():
		if was_alive[i] and not pilots[i].alive:
			lost = true
	if lost and state != State.OVER:
		bullets.clear()   # a lost jet takes the bullets on screen with it
	else:
		bullets = keep


## The jet is hit: `amount` of a shield level goes (more or less by the
## difficulty). A level emptied is lost; with none left, so is the jet.
func _player_hit(amount: float = DMG_BULLET) -> void:
	if god or not alive or safe_t > 0.0 or roll_t > 0.0:
		return
	cur.stage_hits += 1
	shield -= amount * float(DIFFICULTIES[difficulty].damage) * float(JETS[jet].hurt)
	_regen_wait = SHIELD_REGEN_DELAY
	if shield > 0.001:
		var lost := shield_cap
		shield_cap = mini(shield_cap, int(ceil(shield - 0.0001)))
		safe_t = HIT_SAFE
		events.append(["player_hit", Vector2(player_x, player_y), amount, lost - shield_cap, cur.index])
		return
	shield = 0.0
	shield_cap = 0
	alive = false
	lives -= 1
	respawn_t = RESPAWN_DELAY
	player_vx = 0.0
	bomb_hold = 0.0
	for k in GUNS:   # D-886: a lost jet takes a level off every gun it has
		if int(cur.levels[k]) > 0:
			cur.levels[k] = maxi(1, int(cur.levels[k]) - 1)
	sidekicks = false
	missiles = false
	roll_t = 0.0
	rolls = roll_max()   # D-862: a jet lost gives back every barrel roll
	bombs = maxi(bombs, START_BOMBS)
	medal_chain = 0
	events.append(["player_dead", Vector2(player_x, player_y), cur.index])
	for b in bullets:
		events.append(["bullet_pop", b.pos])
	bullets.clear()


# --- landing -----------------------------------------------------------------------------
## Where across the field the zone's landing spot is.
func land_x() -> float:
	return carrier_x + float(ZONE_LAND[zone].x)


## D-678, D-906: the jet (`cur`) over the approach, `k` of the way through it:
## its height, and once it is committed its way across to the strip.
func _fly_in(k: float, dt: float) -> void:
	var off := player_x - land_x()
	if not _locked:
		var left := maxf(0.0, LAND_LOCK - k) * LANDING_TIME
		if k >= LAND_LOCK or absf(off) > DECK_HALF + LAND_REACH * left:
			_locked = true
			_waved = absf(off) > DECK_HALF
			_lock_x = player_x
			cur._lock_vx = player_vx
			cur._lock_off = off
			cur._lock_k = k
	var want := alt
	if _locked:
		# A smooth curve from where it was, at the speed it had, onto its place in the lane.
		var lane: Vector2 = LAND_LANE[zone]
		var to := land_x() + clampf(cur._lock_off, lane.x, lane.y)
		var k_in := lerpf(LAND_IN, LAND_IN_FAR, clampf((absf(cur._lock_off) - DECK_HALF) / 3.0, 0.0, 1.0))
		var span := maxf(0.001, k_in - cur._lock_k)
		var u := clampf((k - cur._lock_k) / span, 0.0, 1.0)
		var was := player_x
		var ease_in := u * u * (3.0 - 2.0 * u)
		player_x = lerpf(_lock_x, to, ease_in) + cur._lock_vx * span * LANDING_TIME * u * (1.0 - u) * (1.0 - u)
		player_x = clampf(player_x, -PLAYER_REACH, PLAYER_REACH)
		player_vx = (player_x - was) / maxf(dt, 0.0001) if u < 1.0 else 0.0   # (the view banks it by this)
		deck_yaw += clampf(player_vx * 0.12, -WAVE_YAW, WAVE_YAW)
		if _waved:
			want = maxf(alt, LAND_CLEAR * (1.0 - smoothstep(k_in - 0.02, 1.0, k)))
	else:
		want = maxf(alt, LAND_CLEAR * smoothstep(DECK_HALF * 0.6, DECK_HALF, absf(off)))
	air = move_toward(air, want, LAND_CLIMB * dt)


func _touch_down() -> void:
	# D-777: two jets: each lands by itself; the better of the two is what counts.
	var order := ["miss", "rough", "good", "perfect"]
	var best := -1
	var bombs_left := 0
	for pl in pilots:
		cur = pl
		if pl.out:
			continue
		var off := absf(pl._lock_off)   # D-906: as it was when it was committed
		var how := "perfect" if off <= LAND_PERFECT else ("good" if off <= LAND_GOOD else ("rough" if off <= DECK_HALF else "miss"))
		if _waved:
			how = "miss"
		best = maxi(best, order.find(how))
		bombs_left += bombs
		_taxi_x0 = player_x
		_shield_up()   # D-592: a shield level back for coming home
	cur = _lead()
	landing = order[maxi(best, 0)]
	var clean: Array = []   # D-900: the pilots who took no hit
	for pl in pilots:
		if not pl.out and pl.stage_hits == 0:
			clean.append(pl.index)
			_score(NO_DAMAGE_BONUS, pl.index)
	tally = {"clean": clean, "enemies": stage_enemies, "flights": stage_flights, "flight_points": stage_flight_points,
		"thrown_points": stage_thrown_points, "landing": landing, "landing_bonus": int(LAND_BONUS[landing]), "bombs": bombs_left,
		"bomb_bonus": bombs_left * BOMB_BONUS, "kills": stage_kills, "medals": stage_medals}
	for pl in pilots:   # D-785: the landing's bonus to each who landed (one player: as before), and each one's own bombs
		if not pl.out:
			_score(int(tally.landing_bonus) + pl.bombs * BOMB_BONUS, pl.index)
	alt = 0.0
	speed = 0.0
	scroll = zone_s - float(ZONE_LAND[zone].y)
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
	var waves: Array = stage_waves()
	for i in range(_wave_i, waves.size() - 1):   # D-857: a mixed stage's second land still comes in
		if str(waves[i][1]) == "terrain":
			_wave("terrain", 0.0, waves[i][3])
	_wave_i = waves.size() - 1
	_stage_t = float(waves[_wave_i][0])


## Dev and tests: the stage is won (its boss shot down).
func debug_clear() -> void:
	if state != State.PLAY:
		return
	if stage_def().get("rush", false):
		rush_i = BOSSES.size() - 1   # D-861: straight to the rush's last boss
		_rush_t = 0.0
		for b in bosses:
			enemies.erase(b)
			events.append(["enemy_gone", b.id])
		bosses.clear()
		boss = {}
		_wave_i = stage_waves().size()
		_wave("boss", 0.0, {})
	debug_boss()
	_run_waves()
	while not boss.is_empty():   # (D-857: both of a pair)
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
		want = land_x()
	elif not pickups.is_empty():
		want = float(pickups[0].pos.x)
	else:
		var low := -99.0
		for e in enemies:
			if float(e.pos.y) > low and float(e.pos.y) < player_y - 2.6 and float(e.pos.y) > -HALF_H:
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
			var t: float = (player_y - float(b.pos.y)) / v.y
			if t >= 0.0 and t < 1.3 and absf(float(b.pos.x) + v.x * t - cx) < 0.65:
				cost += 10.0 * (1.5 - t)
		for e in enemies:
			if not e.ground and absf(float(e.pos.y) - player_y) < 3.0 and absf(float(e.pos.x) - cx) < 1.1:
				cost += 8.0
		if cost < best:
			best = cost
			best_x = cx
	if absf(best_x - player_x) < 0.15:
		return 0
	return 1 if best_x > player_x else -1
