## Game module: REDLINE ZERO, a vertical shooter (D-545). The rules are in
## sim.gd (pure, testable); this file draws them in 3D and turns cabinet
## actions into the sim's inputs, the way Tilt Breaker is built (D-040).
##
## The view: a camera straight above the action with an off-centre frustum.
## The play plane (y = 0) maps exactly onto the sim's field, of which the
## screen shows a 9 x 16 slice that pans sideways with the jet (D-551), and
## everything below it (the ground, ships, tanks) leans away from a point
## under the bottom of the screen, which gives the scenery real depth.
## Ground things are drawn at GROUND_Y, scaled up so they look their sim size.
extends "res://core/game_module.gd"

const Sim = preload("res://games/shmup/sim.gd")
const UI = preload("res://core/ui/ui.gd")
const Synth = preload("res://core/util/synth.gd")
const ScoreTable = preload("res://core/util/score_table.gd")
const SFX_FALL := "res://assets/audio/sfx/shmup/jet_fall.ogg"   # D-601: the director's jet, going down
## D-603: the director's explosion, cut to several lengths (3 small, 2 big).
const SFX_BOOM := "res://assets/audio/sfx/shmup/boom_%s.ogg"
const BOOMS := 3
const BIG_BOOMS := 2
const GROUND_SHADER = preload("res://games/shmup/shaders/ground.gdshader")          # the land
const SEA_SHADER = preload("res://games/shmup/shaders/ground_sea.gdshader")         # D-842
const BULLET_SHADER = preload("res://games/shmup/shaders/bullet.gdshader")
const EXPLOSION_SHADER = preload("res://games/shmup/shaders/explosion.gdshader")
const RING_SHADER = preload("res://games/shmup/shaders/ring.gdshader")
const BEAM_SHADER = preload("res://games/shmup/shaders/beam.gdshader")              # D-609
const BURST_SHADER = preload("res://games/shmup/shaders/beam_burst.gdshader")
const CHARGE_SHADER = preload("res://games/shmup/shaders/beam_charge.gdshader")
const LANCE_SHADER = preload("res://games/shmup/shaders/lance_beam.gdshader")       # D-910
const BLAST_SHADER = preload("res://games/shmup/shaders/bomb_blast.gdshader")       # D-604
const SHOCK_SHADER = preload("res://games/shmup/shaders/shockwave.gdshader")        # D-604
const BLAST_SHEET := "res://assets/textures/shmup/bomb_blast.png"                   # the director's sprite sheet
const SFX_BLASTER := "res://assets/audio/sfx/shmup/blaster.ogg"   # D-630: the director's: the hero's guns
const SFX_SHOT := "res://assets/audio/sfx/shmup/shot.ogg"         # D-630: the director's: missiles and big guns
const SFX_BLASTER2 := "res://assets/audio/sfx/shmup/blaster2.ogg"   # D-632: the director's: the enemies' guns
const SFX_BOMB := "res://assets/audio/sfx/shmup/bomb.ogg"                           # the director's recording
const BOMB_CLIMB_H := 19.0    # D-604: how far up the jet goes to drop a bomb (the camera is at 34)
const CLOUD_SHADER = preload("res://games/shmup/shaders/cloud.gdshader")
const HitFx = preload("res://games/shmup/hit_fx.gd")
const DmdAnims = preload("res://games/shmup/dmd_anims.gd")   # D-653

const ACCENT := Color("ff4f6d")
const TITLE_FONT := "squadron"   # the shell's (its menu entry)
const MSG_FONT := "metal_red"   # D-642: the same letters in red (D-639: "metal")
const PLANE_SIZE := 1.1          # D-627: every aircraft is drawn this much bigger, the hero too
const BOMBER_SIZE := 1.1         # and bombers this much on top of that
const MODELS := "res://assets/models/shmup/%s.glb"
## D-572: the director's jets stand in for these placeholders.
const MODEL_OF := {"player": "hero", "lance": "lance",
	 "fighter": "bandit", "heli": "attack_heli", "gunboat": "small_gunboat",
	"bomber": "heavy_bomber",   # D-608
	"carrier": "hero_carrier",   # D-610
	"battleship": "battleship_boss",   # D-613
	"bomb": "energy_bomb",   # D-619
	"airstrip": "airfield",   # D-628
	"island": "isle", "tank": "tank_hull",   # D-649: the director's
	"drone": "drone_blue", "raider": "raider_jet",   # D-650, D-651
	"tree": "tree_oak", "pine": "pine_tree", "cactus": "cactus_tall",
	"palm": "palm_tree", "artillery": "turret_aa", "flying_wing": "wing_boss", "heli_boss": "heli_boss",
	"patrol": "patrol_boat", "sam": "sam_truck",   # D-775
	"roof": "turret_aa",   # D-789: the AA gun, on a roof
	"citadel": "citadel",   # D-770, D-775: its own model
	"rocket": "boss_rocket",   # D-698
	"fortress": "fortress_boss", "desert_tank": "desert_tank_boss", "mecha_tank": "mecha_base", "hovertank": "hovertank_boss", "rock": "rocks", "bunker": "bunker_post", "hangar": "hangar_shed",
	"ruin_a": "ruin_block", "ruin_b": "ruin_tower", "ruin_c": "ruin_wrecks", "snow_rock": "snow_crag", "cabin": "snow_cabin"}   # D-651: made from the racing game's palm and the director's picture

const CAM_HEIGHT := 34.0      # above the play plane
const CAM_Z := 12.0           # the camera stands below the bottom of the field
const GROUND_Y := -5.0
const KG := (CAM_HEIGHT - GROUND_Y) / CAM_HEIGHT   # ground things are this much bigger, to look their size
const CLOUD_Y := -2.2
const PICKUP_LEAN := 0.95      # rad the P and S spheres lean back, to show their letter (D-647)
const CLOUD_HIGH_Y := 3.0      # D-646: a few big faint ones above the jets
const CLOUD_HIGH_DRIFT := 1.3  # u/s they slide down faster than the ground
const CLOUD_TEX := "res://assets/textures/shmup/clouds/cloud_%d.png"   # D-646: the director's, 1 to 3
const STRIP_SKIRT_SHADER = preload("res://games/shmup/shaders/strip_skirt.gdshader")
const STRIP_SKIRT := Vector2(19.0, 44.0)   # D-675 (the airfield's own units)
const DECK_Y := {"carrier": 1.0, "strip": 0.1}   # the landing zones' deck heights (their models')
const ZONE_HALF := {"carrier": Vector2(4.2, 8.2), "strip": Vector2(7.2, 14.8)}   # kept clear of scenery (world units)
## D-610: the middle of each zone's model from its origin (the take-off spot): x right, y astern.
const ZONE_MID := {"carrier": Vector2(-1.02, 1.8), "strip": Vector2(-1.64, -4.8)}
## D-628: the director's airfield, from its origin (x right, z astern): the
## doors of its three hangars (left of the runway, facing it), nearest first,
## where a spare jet stands half out; and where helicopters are parked on the
## apron on the other side.
const HANGAR_DOORS := [Vector3(-3.5, 0.0, 1.01), Vector3(-3.5, 0.0, -4.8), Vector3(-3.5, 0.0, -10.61)]
const APRON_HELIS := [Vector3(2.4, 0.0, -2.2), Vector3(2.4, 0.0, -7.4)]
## D-610: the director's carrier: its three lifts, from its origin (x right, z astern).
## A helicopter stands on the port one; a jet on each starboard one for each spare jet.
const LIFT_PORT := Vector3(-2.8, 0.0, 5.85)
const LIFTS_STARBOARD := [Vector3(1.05, 0.0, 2.2), Vector3(1.1, 0.0, 0.47)]   # (D-906: the second was at 0.94, its wing in the way of the taxi)
const TERRAINS := {"ocean": 0, "desert": 1, "jungle": 2, "forest": 3, "city": 4, "snow": 5, "metro": 6}   # D-652
const GROUND_TEX := "res://assets/textures/shmup/ground/%s.png"   # D-652: a painted ground for each land
## D-652: what stands on each land, picked at random (a name more than once: more of it),
## how many to a row of the route, and how big.
const LAND_PROPS := {
	"desert": [["rock", "cactus", "cactus", "rock", "palm", "cactus", "bunker", "hangar", "pumpjack", "pumpjack", "fuel_depot", "radar_dish"], Vector2i(2, 4), Vector2(0.9, 1.4)],
	"jungle": [["tree", "tree", "tree", "tree", "rock", "palm", "palm", "bunker", "temple_ruin", "watchtower"], Vector2i(4, 8), Vector2(1.0, 1.7)],
	"forest": [["tree", "pine", "tree", "pine", "pine", "tree", "pine", "rock", "bunker", "watchtower", "watchtower", "fuel_depot"], Vector2i(8, 13), Vector2(1.0, 1.7)],
	"city": [["ruin_a", "ruin_b", "ruin_a", "ruin_b", "ruin_c", "ruin_c", "bunker", "fuel_depot"], Vector2i(3, 5), Vector2(1.0, 1.5)],
	# D-856: more trees (the forest's green pine among the snowy ones) and more buildings, all from other lands.
	"snow": [["snow_pine", "snow_pine", "snow_pine", "snow_pine", "snow_pine", "pine", "pine", "pine", "snow_rock", "snow_rock", "cabin", "cabin",
		"bunker", "radar_dish", "fuel_depot", "watchtower", "hangar"], Vector2i(7, 11), Vector2(1.0, 1.6)],
}
const DUST := {"desert": Color(0.78, 0.64, 0.4, 0.7), "city": Color(0.5, 0.5, 0.5, 0.7), "metro": Color(0.42, 0.42, 0.44, 0.7), "snow": Color(0.95, 0.97, 1.0, 0.8)}   # what a crash throws up
const BUILDINGS := ["bunker", "hangar", "cabin", "ruin_a", "ruin_b", "ruin_c",
	"pumpjack", "fuel_depot", "radar_dish", "temple_ruin", "watchtower", "oil_rig", "sea_rock"]   # D-776   # never scaled past their own size
const CAM_NEAR := 2.0
const FIELD_PX := 9.0 / 16.0  # the field's width as a share of the TABLE's height

const PU_COLOURS := {"P": Color(1.0, 0.25, 0.2), "S": Color(0.55, 0.9, 1.0), "K": Color(0.7, 0.35, 1.0),
	"D": Color(0.2, 0.5, 1.0), "G": Color(0.25, 0.95, 0.3),   # D-884: the blue and green guns; S, the shield, is light blue
	"B": Color(0.95, 0.1, 0.25), "H": Color(1.0, 0.5, 0.1), "L": Color(0.8, 0.95, 1.0)}   # D-627: H is orange, like its canister
const VOICES := {"P": "ss_voice_power_up", "D": "ss_voice_power_up", "G": "ss_voice_power_up", "S": "ss_voice_shields_up", "H": "ss_voice_missiles", "B": "ss_voice_plasma_bomb", "K": "ss_voice_drones"}   # D-637, D-638: the director's voice, by pick-up
const PU_NAMES := {"P": "SS_PU_P", "D": "SS_PU_D", "G": "SS_PU_G", "S": "SS_PU_S", "K": "SS_PU_K", "B": "SS_PU_B", "H": "SS_PU_H", "L": "SS_PU_L"}
const SCENERY_NAMES := {"ocean": "SS_SCENERY_OCEAN", "desert": "SS_SCENERY_DESERT", "jungle": "SS_SCENERY_JUNGLE",
	"forest": "SS_SCENERY_FOREST", "city": "SS_SCENERY_CITY", "snow": "SS_SCENERY_SNOW", "metro": "SS_SCENERY_METRO"}   # D-652
const BOSS_NAMES := {"battleship": "SS_BOSS_BATTLESHIP", "fortress": "SS_BOSS_FORTRESS", "desert_tank": "SS_BOSS_DESERT_TANK", "mecha_tank": "SS_BOSS_MECHA_TANK", "hovertank": "SS_BOSS_HOVERTANK", "flying_wing": "SS_BOSS_WING", "heli_boss": "SS_BOSS_HELI", "citadel": "SS_BOSS_CITADEL"}
const LAND_NAMES := {"perfect": "SS_LAND_PERFECT", "good": "SS_LAND_GOOD", "rough": "SS_LAND_ROUGH", "miss": "SS_LAND_MISS"}
const DIFF_NAMES := {"easy": "SS_DIFF_EASY", "normal": "SS_DIFF_NORMAL", "hard": "SS_DIFF_HARD"}
const UP_SCREEN := ["gunboat", "patrol", "battleship", "fortress", "desert_tank", "mecha_tank", "hovertank", "flying_wing", "raider", "citadel"]   # these travel the way we do

const SELECT_IDLE_SECONDS := 30.0
const OVER_TEXT_AT := 1.6
const OVER_SKIP_AT := 2.8

const ECHO := [0.085, 0.3, 0.5]
const SOUNDS := {
	"ss_shot": {"voices": [[{"f": [1500.0, 500.0], "t": 0.05, "w": "pulse25", "v": 0.07}]]},
	"ss_hit": {"voices": [[{"f": [900.0, 600.0], "t": 0.04, "w": "lfsr", "v": 0.12}]]},
	"ss_enemy_fire": {"voices": [[{"f": [420.0, 260.0], "t": 0.07, "w": "square", "v": 0.07}]]},
	"ss_crush": {"voices": [   # D-755: a tree going down under a boss: a light crack and rustle
		[{"f": [2400.0, 500.0], "t": 0.16, "w": "noise", "v": 0.1, "lp": 0.35}],
		[{"f": [180.0, 90.0], "t": 0.09, "w": "square", "v": 0.04, "lp": 0.3}]]},
	"ss_pickup": {"voices": [[{"f": [660.0, 660.0], "t": 0.06, "w": "pulse25", "v": 0.2, "env": "hold"},
		{"f": [990.0, 990.0], "t": 0.06, "w": "pulse25", "v": 0.2, "env": "hold"},
		{"f": [1320.0, 1320.0], "t": 0.2, "w": "pulse25", "v": 0.22, "vib": [9.0, 0.3]}]], "echo": ECHO},
	"ss_medal": {"voices": [[{"f": [1568.0, 1568.0], "t": 0.04, "w": "triangle", "v": 0.25, "env": "hold"},
		{"f": [2093.0, 2093.0], "t": 0.14, "w": "triangle", "v": 0.25}]]},
	"ss_charge": {"voices": [[{"f": [180.0, 1200.0], "t": 1.0, "w": "saw", "v": 0.2, "lp": 0.3, "env": "hold"}]]},
	"ss_boss_charge": {"voices": [   # D-609: a boss's beam charging
		[{"f": [110.0, 1500.0], "t": 1.5, "w": "saw", "v": 0.2, "lp": 0.3, "env": "hold"}],
		[{"f": [220.0, 3000.0], "t": 1.5, "w": "pulse25", "v": 0.06, "env": "hold", "vib": [22.0, 0.3]}]]},
	"ss_beam": {"voices": [   # D-609: and burning
		[{"f": [95.0, 70.0], "t": 1.3, "w": "saw", "v": 0.34, "lp": 0.5, "a": 0.03}],
		[{"f": [1500.0, 900.0], "t": 1.3, "w": "noise", "v": 0.24, "lp": 0.4, "a": 0.03}],
		[{"f": [660.0, 620.0], "t": 1.3, "w": "pulse25", "v": 0.08, "vib": [30.0, 0.3]}]]},
	"ss_no_bombs": {"voices": [[{"f": [220.0, 220.0], "t": 0.08, "w": "pulse25", "v": 0.2, "env": "hold", "gap": 0.04},
		{"f": [165.0, 165.0], "t": 0.16, "w": "pulse25", "v": 0.2}]]},
	"ss_shield": {"voices": [
		[{"f": [700.0, 200.0], "t": 0.35, "w": "triangle", "v": 0.35, "vib": [25.0, 1.0]}],
		[{"f": [4000.0, 900.0], "t": 0.25, "w": "noise", "v": 0.15, "lp": 0.3}]], "echo": ECHO},
	"ss_warning": {"voices": [[{"f": [520.0, 780.0], "t": 0.32, "w": "saw", "v": 0.26, "lp": 0.2, "env": "hold", "gap": 0.1},
		{"f": [520.0, 780.0], "t": 0.32, "w": "saw", "v": 0.26, "lp": 0.2, "env": "hold", "gap": 0.1},
		{"f": [520.0, 780.0], "t": 0.32, "w": "saw", "v": 0.26, "lp": 0.2, "env": "hold"}]], "echo": ECHO},
	"ss_takeoff": {"voices": [
		[{"f": [80.0, 420.0], "t": 2.2, "w": "saw", "v": 0.26, "lp": 0.45, "a": 0.3}],
		[{"f": [900.0, 5000.0], "t": 2.2, "w": "noise", "v": 0.2, "lp": 0.4, "a": 0.5}]]},
	"ss_landed": {"voices": [[{"f": [523.0, 523.0], "t": 0.1, "w": "pulse25", "v": 0.22, "env": "hold"},
		{"f": [659.0, 659.0], "t": 0.1, "w": "pulse25", "v": 0.22, "env": "hold"},
		{"f": [784.0, 784.0], "t": 0.1, "w": "pulse25", "v": 0.22, "env": "hold"},
		{"f": [1047.0, 1047.0], "t": 0.4, "w": "pulse25", "v": 0.24, "vib": [7.0, 0.3]}]], "echo": ECHO},
	"ss_burner": {"voices": [
		[{"f": [140.0, 520.0], "t": 0.9, "w": "saw", "v": 0.3, "lp": 0.4, "a": 0.05}],
		[{"f": [1200.0, 6000.0], "t": 0.9, "w": "noise", "v": 0.3, "lp": 0.45, "a": 0.03}]]},
	"ss_missile": {"voices": [[{"f": [2600.0, 700.0], "t": 0.22, "w": "noise", "v": 0.14, "lp": 0.3}]]},
	"ss_roll": {"voices": [[{"f": [500.0, 2400.0], "t": 0.22, "w": "noise", "v": 0.22, "lp": 0.35, "a": 0.04},
		{"f": [2400.0, 400.0], "t": 0.36, "w": "noise", "v": 0.2, "lp": 0.35}]]},
	"ss_alarm": {"voices": [   # D-599: the cockpit's master alarm, while the jet goes down
		# D-643: the quick two-tone beep that played over it is gone.
		[{"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"}, {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"},
		 {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"}, {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"},
		 {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"}, {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"}]]},
	"ss_roll_ready": {"voices": [[{"f": [880.0, 1320.0], "t": 0.09, "w": "triangle", "v": 0.16}]]},
	"ss_extra": {"voices": [[{"f": [784.0, 784.0], "t": 0.08, "w": "square", "v": 0.2, "env": "hold"},
		{"f": [1047.0, 1047.0], "t": 0.08, "w": "square", "v": 0.2, "env": "hold"},
		{"f": [1319.0, 1319.0], "t": 0.08, "w": "square", "v": 0.2, "env": "hold"},
		{"f": [1568.0, 1568.0], "t": 0.3, "w": "square", "v": 0.22}]], "echo": ECHO},
}
const MENU_SFX := ["start", "select", "move", "error", "ss_confirm"]

var sim: Sim
var _phase := "attract"       # attract | select | play | over
var _phase_t := 0.0
var _portrait_req := false
var _root: Node3D
var _cam: Camera3D
var _ground_mat: ShaderMaterial
var _sea_mat: ShaderMaterial   # D-842: the sea is a plane and a shader of its own
var _ground: MeshInstance3D
var _sea: MeshInstance3D
var _scroll_w := 0.0          # how far the ground has slid, world units
var _scroll_base := 0.0       # the part of it from before this sim's own scroll
var _terr_a := "ocean"        # the scenery up to _edge_d along the route, and beyond it (D-552)
var _terr_b := "ocean"
var _edge_d := -1.0e6
var _view_x := 0.0            # the middle of the slice of the field on screen
var _zone_at := Vector3(0, 0, 1.0e6)   # the landing zone's spot in the world
var _strip: Node3D
var _hit_fx: Node3D
var _anims := DmdAnims.new()   # D-653: the DMD's scenes
var _anim_prio := -1           # the priority of the scene playing (see DmdAnims.PRIORITY)
const LOOP_PEAK := CAM_HEIGHT * 0.8   # D-574: at the top of the take-off loop the jet is 5 times its size on screen
const DIVE_FROM := CAM_HEIGHT * 1.1   # D-583: the height a diving fighter starts from (above the camera)
## D-763: a bomber shows up twice its size: half as far from the camera (from
## its height, -0.5, it is DIVE_FROM * BOMBER_HIGH^1.6 up). (D-728: 0.72, near three times.)
const BOMBER_HIGH := 0.6158
const LOOP_WIDEN := 1.3              # D-579: at the top of the loop it covers this much more of the screen than at the bottom
const RUN_REACH := 4.6               # D-575: how far up the screen the take-off run carries it before the loop
var _loop := 0.0                     # rad round the loop
const JET_WOBBLE_TIME := 0.7
const JET_WOBBLE_DEG := 30.0   # D-568: seen from straight above, less than this hardly shows
var _jet_shake := 0.0         # s of turbulence left after a hit
var _wing_fires: Array = []
var _low_alarm: AudioStreamPlayer   # D-724
var _low_stream: AudioStream
var _burn := 0.0              # the afterburner's flash, 1 fading to 0
var _mm_rockets: MultiMesh
const ROCKET_SIZE := 0.8      # D-717: of the boss's rocket
var _rocket_fix := Transform3D.IDENTITY
var _player_colours: Array = []
var _props: Node3D
var _high_clouds: Array = []   # D-646
var _prop_d := 0.0
var _prop_rng := RandomNumberGenerator.new()
var _island_in := 6.0
var _carrier: Node3D
var _player: Node3D
var _jet: Node3D
var _flames: Array = []
var _charge_ring: MeshInstance3D
var _roll_bubble: MeshInstance3D   # D-852: the energy bubble of a barrel roll
var _roll_hits: Array = []         # D-853: where bullets struck it: [the place on the sphere (unit), its age in s]
const ROLL_HIT_TIME := 0.45
const ROLL_HIT_MAX := 6            # (as many as the shader takes)
const ROLL_TINTS := [Color(1.0, 0.5, 0.45), Color(0.45, 1.0, 0.55)]   # D-853: player 1's reddish, player 2's greenish
var _charge_mat: ShaderMaterial
var _kicks: Array = []
var _kick_show := [0.0, 0.0]
var _enemy_nodes := {}
var _pickup_nodes := {}
var _flash_mat: StandardMaterial3D
var _mm_shots: MultiMesh
var _mm_lance: MultiMesh
var _mm_home: MultiMesh   # D-884: the green gun's shots
var _impact_spark_at := 0
var _mm_balls: MultiMesh
var _mm_back: MultiMesh
const SHOT_RED := Color(1.0, 0.12, 0.15)     # D-693: the jet's shots are red (they were blue)
const BULLET_BLUE := Color(0.4, 0.78, 1.0)   # ... and the enemy's bullets light blue (they were red)
var _mm_back_shells: MultiMesh
var _mm_shells: MultiMesh
var _fx: Array = []           # {node, mat, t, life, kind}
var _fx_root: Node3D
var _scenes := {}
var _bomb := false
var _fire_snd_at := 0          # D-632: and a small one
var _shell_snd_at := 0         # D-630: when a big gun was last heard (ms)
var _roll := false
var _fire := false   # D-844: the fire button was pressed (AUTO FIRE off)
var _shot_n := 0
var _shake := 0.0
var _hud: Hud
var _ui: Control
var _msg: Label
var _sub: Label
var _msg_box: Control
var _msg_left := 0.0
var _msg_blink := false
var _attract_ui: Control
var _attract_blink: Control
var _attract_steps: Array = []
var _attract_step := -1
var _attract_left := 0.0
var _select_ui: Control
var _select_rows: Array = []
var _select_lines: Array = []   # D-857: each row's small line, for a two-column list
var _select_line: Label        # ... where the picked one's shows
var _select_index := 1
var _select_from := false     # D-707: its third page: from the stage's start, or straight to its boss
var _picked_stage := 1
var _from_boss := false
var _practice := false         # D-903: not begun at stage 1's start: its points go to no table
var _select_stage := false    # D-589: the menu's second page: which stage to start on
var _picked_difficulty := "normal"
var _over_t := -1.0
var _over_ui: Control
var _stage_label: Label
var _charge_sound: AudioStreamPlayer
var _shown_score := -1
var _score_label: Label        # D-644
var _score2_label: Label       # D-785
var _best := [0, 0]            # D-785: each player's best score of the game (a continue starts the count again)
var _over_shade: ColorRect
var _over_count := -1
var _green_mat: ShaderMaterial


## D-785: the red letters in green (player 2's): red and green change places.
func _green_text() -> ShaderMaterial:
	if _green_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV) * COLOR;\n\tCOLOR = vec4(c.g, c.r, c.g, c.a);\n}\n"
		_green_mat = ShaderMaterial.new()
		_green_mat.shader = sh
	return _green_mat
var _score_shown := -1
var _blue_mat: ShaderMaterial
var _join_label: Label         # D-796: PRESS START where player 2's score goes
var _join_label1: Label        # D-799: player 1's, out of jets with a continue left


## D-796: the red letters in blue (player 2's PRESS START): red and blue change places.
func _blue_text() -> ShaderMaterial:
	if _blue_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(c.b, c.g, c.r, c.a);
}
"
		_blue_mat = ShaderMaterial.new()
		_blue_mat.shader = sh
	return _blue_mat


## D-903: a table for each difficulty, for games flown from the start of stage 1.
func score_table() -> String:
	return "" if _practice else "shmup_" + sim.difficulty


func get_info() -> Dictionary:
	return {"id": "shmup", "title_key": "GAME_SHMUP_TITLE", "color": ACCENT, "font": TITLE_FONT, "buttons_min": 3, "logo": LOGO, "dmd_logo": DMD_LOGO, "backglass": BACKGLASS,
		"music": [[MUSIC_ATTRACT, "JB_SS_REDLINE_ZERO"]] + SONGS + [[JINGLE_CLEAR, "JB_SS_MISSION"], [MUSIC_OVER, "JB_SS_GAME_OVER"]]}   # the jukebox (D-874)


## D-701: started with UP held on the pad, the jet flies up and down as well.
var _vertical := false

## D-777: two players. What the view keeps for one jet is in the members named
## here; `_use` puts another pilot's there, and makes that pilot the sim's `cur`.
const RIG_KEYS := ["_player", "_jet", "_flames", "_wing_fires", "_roll_lit", "_roll_bubble", "_roll_hits", "_player_colours", "_charge_ring",
	"_charge_mat", "_kicks", "_kick_show", "_jet_shake", "_bomb_up_was", "_bomb_side", "_jet_kind"]
const P2_TINT := Color(0.34, 0.42, 0.66)   # the second player's jet: muted navy
const P2_SHOT := Color(0.25, 1.0, 0.3)    # ... and its shots
const P_COLOURS := [Color(1.0, 0.25, 0.25), Color(0.3, 1.0, 0.4)]   # each player's, in the HUD
var _rigs: Array = [{}]
var _rig := 0
var _two := false               # this game is for two
var _select_players := false    # the menu's first page: 1 or 2 players
var _bomb2 := false
var _roll2 := false
var _fire2 := false
var _jets := ["eagle", "eagle"]   # each player's
var _hangar_player := 0
var _hangar_who: Label
var _mm_shots2: MultiMesh
var _mm_lance2: MultiMesh


func _use(i: int) -> void:
	sim.cur = sim.pilots[mini(i, sim.pilots.size() - 1)]
	if i == _rig or i >= _rigs.size():
		return
	for k in RIG_KEYS:
		_rigs[_rig][k] = get(k)
	_rig = i
	for k in RIG_KEYS:
		set(k, _rigs[i][k])


func _lead_i() -> int:
	return mini(sim._lead().index, _rigs.size() - 1)


## The second player's jet, with all that goes with it (once).
func _build_rig2() -> void:
	if _rigs.size() > 1:
		return
	_use(0)
	for k in RIG_KEYS:
		_rigs[0][k] = get(k)
	_rigs.append({})
	_rig = 1
	_player = null
	_jet = null
	_flames = []
	_wing_fires = []
	_roll_lit = false
	_charge_ring = null
	_charge_mat = null
	_roll_bubble = null
	_roll_hits = []
	_kicks = []
	_kick_show = [0.0, 0.0]
	_jet_shake = 0.0
	_bomb_up_was = 0.0
	_bomb_side = 0.0
	_build_player()
	_player.visible = false
	for k in RIG_KEYS:
		_rigs[1][k] = get(k)
	_use(0)


## The second player's colours on a jet's model.
func _tint_jet(n: Node3D) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si) as BaseMaterial3D
			if m != null:
				m = m.duplicate()
				m.albedo_color = P2_TINT
				mi.set_surface_override_material(si, m)


## Two players, or one: player 2's controls, and no DMD for two.
func _set_two(on: bool, p1_pad: int = -1, p2_pad: int = -1) -> void:
	if on == _two:
		return
	_two = on
	CabinetInput.set_two_player(on, p1_pad if p1_pad >= 0 else CabinetInput.solo_pad, p2_pad)   # D-799: player 1 keeps their pad
	Screens.show_single_dmd(not on)
	if on:
		_build_rig2()


## Two can play where each has a pad (four directions each), on one landscape screen.
func _two_possible() -> bool:
	if Config.cli.has("ss-two"):   # dev: offered whatever is plugged in
		return true
	# D-812: on a narrow (or portrait) single screen too: the two share its
	# slice (D-809) and the simpler panels (D-808).
	return Screens.current_layout == "single" and CabinetInput.pad_count() >= 2


## The jets standing by, all told.
func _spares() -> int:
	var n := 0
	for pl in sim.pilots:
		n += maxi(0, pl.lives - 1) if pl.alive else pl.lives
	return n


func start(_players: int) -> void:
	# D-794: on one screen (a gamepad) the jet always flies up and down too;
	# on a cabinet only for a game started with UP held (D-701).
	_vertical = _pad_controls() or CabinetInput.lift_axis() < -0.5 or Config.cli.has("ss-vertical")
	# Like Tilt Breaker (D-262, D-265): a portrait playfield; on a landscape
	# single screen the DMD and BACKGLASS sit in boxes beside it.
	_portrait_req = true
	Screens.want_side_panels(true, null, self)
	Screens.want_dmd_over_play(true)   # D-722
	for s in SOUNDS:
		Audio.register_sfx(s, Synth.make(SOUNDS[s]))
	Audio.register_sfx("ss_fall", load(SFX_FALL))
	Audio.register_sfx("ss_dive", load(SFX_FALL))   # D-602: the same jet, played lower
	Audio.register_sfx("ss_bomb", load(SFX_BOMB))
	Audio.register_sfx("ss_shot", load(SFX_BLASTER))     # D-630 (they replace the synth sounds of these names)
	Audio.register_sfx("ss_missile", load(SFX_SHOT))
	Audio.register_sfx("ss_shell", load(SFX_SHOT))
	Audio.register_sfx("ss_voice_plasma_bomb", load("res://assets/audio/sfx/shmup/voice_plasma_bomb.ogg"))   # D-640
	Audio.register_sfx("ss_voice_drones", load("res://assets/audio/sfx/shmup/voice_drones.ogg"))   # D-705
	Audio.register_sfx("ss_voice_warning", load("res://assets/audio/sfx/shmup/voice_warning.ogg"))   # D-711
	Audio.register_sfx("ss_voice_eject", load("res://assets/audio/sfx/shmup/voice_eject.ogg"))   # D-713
	Audio.register_sfx("ss_voice_missiles", load("res://assets/audio/sfx/shmup/voice_missiles.ogg"))     # D-638
	Audio.register_sfx("ss_voice_shields_up", load("res://assets/audio/sfx/shmup/voice_shields_up.ogg"))   # D-638
	Audio.register_sfx("ss_voice_power_up", load("res://assets/audio/sfx/shmup/voice_power_up.ogg"))   # D-637: the director's voice
	Audio.register_sfx("ss_boss_charge", load("res://assets/audio/sfx/shmup/beam_charge.ogg"))   # D-636: the director's: a boss's beam charging
	Audio.register_sfx("ss_warning", load("res://assets/audio/sfx/shmup/boss_alert.ogg"))   # D-635: the director's alert, three times (it replaces the synth one)
	Audio.register_sfx("ss_power_up", load("res://assets/audio/sfx/shmup/powerup.ogg"))   # D-634: the same, backwards
	Audio.register_sfx("ss_power_down", load("res://assets/audio/sfx/shmup/powerdown.ogg"))   # D-634: the director's: the weapon loses a level
	Audio.register_sfx("ss_confirm", load("res://assets/audio/sfx/shmup/confirm.ogg"))   # D-633: the director's: menu confirmations
	Audio.register_sfx("ss_enemy_fire", load(SFX_BLASTER2))   # D-632
	for i in BOOMS:
		Audio.register_sfx("ss_boom_%d" % (i + 1), load(SFX_BOOM % ("%d" % (i + 1))))
	for i in BIG_BOOMS:
		Audio.register_sfx("ss_boom_big_%d" % (i + 1), load(SFX_BOOM % ("big_%d" % (i + 1))))
	sim = Sim.new()
	if Config.cli.has("ss-jet") and Sim.JETS.has(str(Config.cli["ss-jet"])):   # D-769 (dev)
		sim.jet = str(Config.cli["ss-jet"])
		_jet_kind = sim.jet
		_jets[0] = sim.jet
	if Config.cli.has("ss-two"):   # D-777 (dev): two players, whatever is plugged in
		sim.set_players(2)
		_jets[1] = str(Config.cli.get("ss-jet2", "eagle"))
		sim.pilots[1].jet = _jets[1] if Sim.JETS.has(_jets[1]) else "eagle"
	sim.setup(int(Config.get_value("operator", "balls_per_game")), _start_difficulty(),
		int(str(Config.cli.get("ss-stage", "1"))))
	sim.events.clear()
	_build_world()
	_build_hud()
	_build_backglass()
	if Config.cli.has("ss-two"):
		_set_two(true)
		_use(1)
		_apply_jet(sim.pilots[1].jet)
		_use(0)
	DebugTools.debug_action.connect(_on_debug_action)
	CabinetInput.guest_start.connect(_on_guest_start)   # D-799
	if Config.cli.has("ss-hangar"):   # dev: the jets, to choose from (D-769)
		_picked_difficulty = _start_difficulty()
		_start_stage = int(str(Config.cli.get("ss-stage", "1")))
		_enter_hangar()
		if Config.cli.has("ss-hangar-jet"):
			_move_hangar(1)
	elif Config.cli.has("ss-skip-intro"):   # dev: straight into play
		_begin_play()
	elif Config.cli.has("ss-stage-menu"):   # dev (D-857): the stage list, the saved difficulty taken
		_enter_attract()
		_enter_select()
		if _select_players:
			_select_players = false
			_select_difficulty()
		_confirm_select()
	else:
		_enter_attract()


func on_action(action: StringName, pressed: bool) -> void:
	if not pressed:
		return
	if _pick_input(action):   # D-801: the player choosing a jet
		return
	match _phase:
		"attract":
			if action == &"start" or action == &"launch":
				# D-799: with more pads, the one that started is player 1's alone
				# (the others can't fly their jet or work the menus).
				var dev := int(CabinetInput.press_pad.get(action, -1))
				if dev >= 0 and CabinetInput.pad_count() >= 2:
					CabinetInput.set_solo_pad(dev)
				_enter_select()
		"select":
			if CabinetInput.pad_side(action):
				return   # D-823: the list runs top to bottom: a pad uses up and down
			match action:
				&"flip_l", &"magna_l", &"p2_flip_l", &"up":   # D-822
					_move_select(-1)
				&"flip_r", &"magna_r", &"p2_flip_r", &"down":
					_move_select(1)
				&"launch", &"start", &"p2_launch":
					_confirm_select()
		"hangar":
			# D-793: with two players, only the one choosing moves the hangar's pick
			# (start, the cabinet's one shared button, counts for either).
			if _two and action != &"start" and (_hangar_player == 1) != CabinetInput.P2_ACTIONS.has(action):
				return
			match action:
				&"flip_l", &"magna_l", &"p2_flip_l", &"p2_magna_l":
					_move_hangar(-1)
				&"flip_r", &"magna_r", &"p2_flip_r", &"p2_magna_r":
					_move_hangar(1)
				&"up", &"down":
					_move_hangar(-1 if action == &"up" else 1)
				&"launch", &"start", &"p2_launch":
					_confirm_hangar()
		"play":
			if _two:
				# D-794 (was D-777): the same for both: Cross (LAUNCH) rolls,
				# Circle (BACK) or a magna save (L1, R1) drops a bomb. START is
				# the QUIT GAME? menu (the shell's).
				match action:
					&"launch":
						_roll = true
					&"back", &"magna_l", &"magna_r":
						_bomb = true
					&"p2_launch":
						_roll2 = true
					&"p2_back", &"p2_magna_l", &"p2_magna_r":
						_bomb2 = true
					&"fire":   # D-844
						_fire = true
					&"p2_fire":
						_fire2 = true
				return
			if _pad_controls():
				# D-794: a gamepad's own layout: Cross rolls, Circle drops a bomb
				# (L1 / R1 too, D-546); START opens QUIT GAME? (shell).
				match action:
					&"launch":
						_roll = true
					&"back", &"magna_l", &"magna_r":
						_bomb = true
					&"fire":   # D-844: Square / X (a burst, with AUTO FIRE off)
						_fire = true
				return
			match action:
				&"magna_l", &"magna_r":   # D-546: a magna save drops a bomb at once
					_bomb = true
				&"launch":   # D-560: the bomb, on every layout (D-025 kept it free on a cabinet)
					_bomb = true
				&"start":   # D-558: in play START is the barrel roll; everywhere else it is START
					_roll = true
				&"back":   # D-559, D-560: Circle (BACK) rolls in play too, on every layout
					_roll = true
		"over":
			if _over_t >= OVER_SKIP_AT:
				if not _can_continue:   # D-571: it stays until a button is pressed; any button will do
					_over_go = true
				elif action == &"launch" or action == &"start" or action == &"p2_launch":   # D-785, D-799: the one who pressed
					var who := CabinetInput.player_of(action)
					if _can_revive(who):
						_open_pick(who, "revive")
				elif action == &"flip_l" or action == &"flip_r" or action == &"p2_flip_l" or action == &"p2_flip_r":
					_over_t += 1.0   # a second off the count
					_sfx("move")


func at_title() -> bool:   # D-784
	return _phase == "attract"


func in_play() -> bool:   # D-794
	return _phase == "play"


## D-796: in a one-player game on one screen, START on another pad than the
## one flying brings in player 2.
func start_in_play() -> bool:
	if not _pick.is_empty():   # D-801: START picks the jet for whoever is choosing
		return _pick_input(&"start")
	if _two:   # D-799: a player out of jets continues with START
		var who := CabinetInput.player_of(&"start")
		if _can_revive(who):
			_open_pick(who, "revive")
			return true
		return false
	if not _join_possible():
		return false
	var p2 := int(CabinetInput.press_pad.get(&"start", -1))
	var p1 := CabinetInput.play_pad
	if p2 < 0 or p1 < 0 or p1 == p2:
		return false   # player 1's own START: QUIT GAME?
	_open_pick(1, "join", p1, p2)
	return true


## D-799: another pad than player 1's pressed START.
func _on_guest_start(device: int) -> void:
	if _join_possible() and _pick.is_empty():
		_open_pick(1, "join", CabinetInput.solo_pad, device)


## D-796: player 2 can join now (a second pad, a landscape screen, in play).
func _join_possible() -> bool:
	if _phase != "play" or _two or sim == null or not sim.can_join() or not _pick.is_empty():
		return false
	if Config.cli.has("ss-join-at"):   # dev
		return true
	return _pad_controls() and _two_possible()


## D-796: player 2 joins with the jet player 1 did not pick, in their colours.
func _join(jet2: String, p1_pad: int, p2_pad: int) -> void:
	if not sim.join(jet2):
		return
	_jets[1] = jet2
	_set_two(true, p1_pad, p2_pad)
	_use(1)
	_apply_jet(jet2)
	_use(0)
	_sfx("ss_extra")
	_say(tr("SS_PLAYER_2"), tr("SS_JOINED"), 2.0)


# --- D-801: the jet, for a player joining or continuing ------------------------
## A box above the player's panel: both jets' pictures and names, the chosen
## one marked in the player's colour, the other greyed. Their flippers (D-pad,
## stick) or magna saves choose; LAUNCH (Cross) or START flies. It flies by
## itself after PICK_SECONDS. The game goes on meanwhile (after GAME OVER it waits).
const PICK_SECONDS := 10.0
var _pick := {}


func _open_pick(who: int, kind: String, p1_pad: int = -1, p2_pad: int = -1) -> void:
	if not _pick.is_empty():
		return
	if kind == "join":
		# Player 2's pad now drives player 2's actions (player 1 keeps theirs).
		CabinetInput.set_two_player(true, p1_pad if p1_pad >= 0 else CabinetInput.solo_pad, p2_pad)
	var jet: String = sim.pilots[who].jet if who < sim.pilots.size() else ("lance" if sim.pilots[0].jet != "lance" else "eagle")
	_pick = {"who": who, "kind": kind, "idx": maxi(0, Sim.JET_ORDER.find(jet)), "t": 0.0, "go": false,
		"p1": p1_pad, "p2": p2_pad}
	_build_pick()
	_sfx("ss_confirm")


func _build_pick() -> void:
	var who: int = _pick.who
	var col: Color = P_COLOURS[who]
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.06, 0.82)
	sb.border_color = col
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	box.add_theme_stylebox_override("panel", sb)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col_box := UI.vstack(10)
	var title := UI.styled_label(tr("SS_PLAYER_%d" % (who + 1)), MSG_FONT, 1)
	title.add_theme_font_size_override("font_size", 46)
	if who == 1:
		title.material = _green_text()
	col_box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var mats: Array = []
	var marks: Array = []
	for i in Sim.JET_ORDER.size():
		var cell := UI.vstack(6)
		var frame := PanelContainer.new()
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = Color(0, 0, 0, 0)
		fsb.border_color = col
		fsb.set_border_width_all(4)
		fsb.set_corner_radius_all(6)
		fsb.set_content_margin_all(6)
		frame.add_theme_stylebox_override("panel", fsb)
		var pic := _jet_picture(i)
		pic.custom_minimum_size = Vector2(260, 130)
		var mat := pic.material as ShaderMaterial
		frame.add_child(pic)
		cell.add_child(frame)
		var name_l := UI.label(tr(JET_NAMES[Sim.JET_ORDER[i]]), 36, UI.WHITE)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(name_l)
		row.add_child(cell)
		mats.append(mat)
		marks.append([fsb, name_l])
	col_box.add_child(row)
	var hint := UI.label(tr("SS_PICK_HINT"), 24, UI.CYAN)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col_box.add_child(hint)
	box.add_child(col_box)
	box.z_index = 5
	_ui.add_child(box)
	_pick.node = box
	_pick.mats = mats
	_pick.marks = marks
	_pick.hint = hint
	_refresh_pick()


func _refresh_pick() -> void:
	var col: Color = P_COLOURS[_pick.who]
	for i in (_pick.mats as Array).size():
		var on: bool = i == int(_pick.idx)
		(_pick.mats[i] as ShaderMaterial).set_shader_parameter("shade", 0.0 if on else 1.0)
		var m: Array = _pick.marks[i]
		(m[0] as StyleBoxFlat).border_color = col if on else Color(col, 0.0)
		(m[1] as Label).modulate = Color(1, 1, 1, 1.0 if on else 0.45)
	var left := maxi(0, ceili(PICK_SECONDS - float(_pick.t)))
	(_pick.hint as Label).text = tr("SS_PICK_HINT") + "   %d" % left


## A press while someone chooses: true if it was theirs (and is used up).
func _pick_input(action: StringName) -> bool:
	if _pick.is_empty() or CabinetInput.player_of(action) != int(_pick.who):
		return false
	match StringName(String(action).trim_prefix("p2_")):
		&"flip_l", &"magna_l":
			_move_pick(-1)
		&"flip_r", &"magna_r":
			_move_pick(1)
		&"launch", &"start":
			_pick.go = true
	return true


func _move_pick(d: int) -> void:
	var n := Sim.JET_ORDER.size()
	var to := clampi(int(_pick.idx) + d, 0, n - 1)
	if to != int(_pick.idx):
		_pick.idx = to
		_sfx("move")
		_refresh_pick()


## Each frame: place the box over the player's panel; fly when chosen (or the time is up) and it can.
func _pick_tick(delta: float) -> void:
	if _pick.is_empty():
		return
	if _phase != "play" and _phase != "over":
		_close_pick()
		return
	var before := ceili(PICK_SECONDS - float(_pick.t))
	_pick.t = float(_pick.t) + delta
	if ceili(PICK_SECONDS - float(_pick.t)) != before:
		_refresh_pick()
	if float(_pick.t) >= PICK_SECONDS:
		_pick.go = true
	var box: Control = _pick.node
	var slot := _slot_ui(int(_pick.who))
	box.reset_size()
	var edge := (_hud.field_w / maxf(_ui.scale.x, 0.001) - 1080.0) * 0.5
	var x := clampf(slot.get_center().x - box.size.x * 0.5, -edge + 10.0, 1080.0 + edge - 10.0 - box.size.x)
	box.position = Vector2(x, slot.position.y - box.size.y - 16.0)
	if not bool(_pick.go):
		return
	var who: int = _pick.who
	var jet: String = Sim.JET_ORDER[int(_pick.idx)]
	if _pick.kind == "join":
		if not sim.can_join():
			return   # (on a deck or in a landing: it flies in when play goes on)
		var p1: int = _pick.p1
		var p2: int = _pick.p2
		_close_pick()
		_join(jet, p1 if p1 >= 0 else CabinetInput.solo_pad, p2)
	else:
		if sim.state != Sim.State.PLAY and sim.state != Sim.State.OVER:
			return
		_close_pick()
		if not _can_revive(who):
			return
		sim.pilots[who].jet = jet
		_jets[who] = jet
		var was := _rig
		_use(who)
		_apply_jet(jet)
		_use(was)
		_revive(who)


func _close_pick() -> void:
	if _pick.is_empty():
		return
	if is_instance_valid(_pick.node):
		(_pick.node as Node).queue_free()
	if _pick.kind == "join" and not _two:
		CabinetInput.set_two_player(false)   # (no one joined after all)
	_pick = {}


## D-801: player i's panel (where it is, or would be for player 2), in `_ui`'s units.
func _slot_ui(i: int) -> Rect2:
	var r: Rect2 = _hud.slot_rect(i)
	var k := maxf(_ui.scale.x, 0.001)
	return Rect2((r.position - _ui.position) / k, r.size / k)


## D-794: the single-screen (gamepad) controls, not the cabinet's.
func _pad_controls() -> bool:
	return Screens.current_layout == "single"


## D-844: the guns fire only when their button is pressed: the operator's
## AUTO FIRE is off, on one screen with a gamepad or keys. A cabinet has no
## button for it (D-007), nor has the touch overlay; Android keeps auto fire.
func _manual_fire() -> bool:
	if bool(Config.get_value("operator", "rz_auto_fire")) or not _pad_controls():
		return false
	return not OS.has_feature("android") and Controls.device() != "touch"


func back() -> bool:
	if _phase == "hangar":
		_leave_hangar()
		_enter_attract()
		return true
	if _phase == "select":
		_select_ui.queue_free()
		_enter_attract()
		return true
	return false


func _process(delta: float) -> void:
	if sim == null:
		return
	_phase_t += delta
	_pick_tick(delta)
	if _phase != "play" and _phase != "tutorial":   # the sim stands still: the scenery drifts on by itself
		_scroll_base += (sim.speed if _phase == "over" else Sim.SCROLL_SPEED) * KG * delta
	match _phase:
		"attract":
			_attract(delta)
		"select":
			if _phase_t > SELECT_IDLE_SECONDS:
				_select_ui.queue_free()
				_enter_attract()
		"hangar":
			if _phase_t > SELECT_IDLE_SECONDS:
				_leave_hangar()
				_enter_attract()
		"play":
			_music_tick(delta)
			_dev_hooks()
			_use(0)
			sim.axis = _digital(CabinetInput.steer_axis(0 if CabinetInput.two_player else -1), 0)   # (D-801: player 2 may be choosing a jet)
			sim.vertical = _vertical or _two   # D-701, D-777
			sim.lift = float(str(Config.cli.get("ss-lift", "0"))) if Config.cli.has("ss-lift") else _digital(CabinetInput.lift_axis(0 if CabinetInput.two_player else -1), 1)
			sim.axis_digital = CabinetInput.touch_stick != Vector2.ZERO   # D-883: 10 % slower than an analog stick
			sim.lift_digital = sim.axis_digital or CabinetInput.lift_dpad(0 if CabinetInput.two_player else -1)
			if _two:
				var p2: Sim.Pilot = sim.pilots[1]
				p2.axis = CabinetInput.steer_axis(1)
				p2.lift = CabinetInput.lift_axis(1)
				p2.lift_digital = CabinetInput.lift_dpad(1)
				if Config.cli.has("ss-auto2"):   # dev: it weaves about by itself
					p2.axis = sin(sim.time * 0.9) * 0.8
					p2.lift = sin(sim.time * 0.55) * 0.7
				sim.set_input(1, CabinetInput.is_down(&"p2_flip_l"), CabinetInput.is_down(&"p2_flip_r"), _bomb2, _roll2, _fire2)
				_bomb2 = false
				_roll2 = false
				_fire2 = false
			var l := CabinetInput.is_down(&"flip_l")
			var r := CabinetInput.is_down(&"flip_r")
			if Config.cli.has("ss-auto"):   # dev: the autopilot flies
				var d := sim.auto_dir()
				if Config.cli.has("ss-land-off") and sim.state == Sim.State.LANDING:   # D-906 (dev): it lands this far off the line
					var gap: float = sim.land_x() + float(str(Config.cli["ss-land-off"])) - sim.player_x
					d = 0 if absf(gap) < 0.1 else int(signf(gap))
				l = d < 0
				r = d > 0
			sim.auto_fire = not _manual_fire()
			sim.step(minf(delta, 0.05), l, r, _bomb, _roll, _fire)
			_bomb = false
			_roll = false
			_fire = false
			_handle_events()
			_pad_feel()
		"tutorial":   # D-XXX: the demo flies itself
			_tut_step_sim(delta)
		"over":
			_over(delta)
	_scroll_w = _scroll_base + sim.scroll * KG
	_animate(delta)


func _sfx(sound_name: String) -> AudioStreamPlayer:
	if _warming:   # D-666: the warm-up builds effects, silently
		return null
	# D-302, D-304: attract and selection screens play menu sounds only.
	if (_phase == "attract" or _phase == "select" or _phase == "hangar") and not (sound_name in MENU_SFX):
		return null
	return Audio.sfx(sound_name)


## Dev options (D-030 style): --ss-give=P,K,S  --ss-god  --ss-boss  --ss-attack=N  --ss-clear-at=N
## --ss-over-at=N  --ss-bomb-at=N  --ss-roll-at=N  (seconds into play).
func _dev_hooks() -> void:
	var cli: Dictionary = Config.cli
	if cli.has("ss-god"):
		sim.god = true
	# --ss-dmd=scene[:kind]: that DMD scene, over and over (D-653).
	if cli.has("ss-dmd") and (not Dmd.is_animating() or str(cli["ss-dmd"]) == "sheet"):
		var want := str(cli["ss-dmd"]).split(":")
		var k := want[1] if want.size() > 1 else ""
		var land := k if k != "" else "desert"
		var boss_kind := k if k != "" else "battleship"
		var samples := {
			"takeoff": [tr("SS_STAGE") % 4, tr("SS_SCENERY_FOREST"), k == "", land], "pickup": [k if k != "" else "P", tr("SS_PU_P"), Color(1.0, 0.25, 0.2)],
			"medal": ["2,000"], "bomb": [tr("SS_BOMB")], "bomb_blast": [tr("SS_BOMB")], "no_bombs": [tr("SS_NO_BOMBS")],
			"hit": [], "shield_lost": [tr("SS_SHIELD_LOST")], "dead": [tr("SS_DMD_DOWN"), k == ""],
			"weapon_down": [tr("SS_POWER_DOWN"), 2, 5], "shield_up": [tr("SS_EXTRA_LIFE")],
			"warning": [tr("SS_WARNING"), tr(BOSS_NAMES[boss_kind]), boss_kind], "boss_dead": [tr("SS_STAGE_CLEAR"), boss_kind],
			"approach": [tr("SS_LAND_TITLE"), k == "", land], "landed": [tr(LAND_NAMES.get(k, LAND_NAMES["perfect"])), k if k != "" else "perfect", true, land],
			"game_over": [tr("DMD_GAME_OVER"), "1,234,500"], "roll": [tr("SS_DMD_ROLL")], "beam": [tr("SS_DMD_BEAM"), boss_kind],
			"wingman_lost": [tr("SS_DMD_WINGMAN")], "flight_down": [tr("SS_DMD_FLIGHT")], "kill": [k if k != "" else "bomber", "1,500"],
		}
		_anim_prio = -1
		if want[0] == "sheet":   # every scene, four moments of each, saved as dots to user://dmd_sheet/
			var n: int = get_meta("dmd_sheet", 0)
			var names: Array = samples.keys()
			if n >= 2 and (n - 2) / 8 < names.size():
				var was: String = names[((n - 2) / 2) / 4]
				DirAccess.make_dir_recursive_absolute("user://dmd_sheet")
				if n % 2 == 1:
					Dmd.viewport.get_texture().get_image().save_png("user://dmd_sheet/%s_%d.png" % [was, ((n - 2) / 2) % 4])
			set_meta("dmd_sheet", n + 1)
			var shot := (n - 1) / 2
			if n >= 1 and shot < names.size() * 4:
				var nm: String = names[shot / 4]
				_scene(nm, samples[nm])
				Dmd._anim_t = DmdAnims.DURATIONS[nm] * [0.15, 0.4, 0.65, 0.9][shot % 4]
			return
		_scene(want[0], samples[want[0]])
	# --ss-drop=P,S,H: those pick-ups, floating, 6 s into play (D-647).
	if cli.has("ss-drop") and _phase_t >= 6.0 and not has_meta("dev_drop"):
		set_meta("dev_drop", true)
		var kinds := str(cli["ss-drop"]).split(",")
		sim.events.clear()
		for i in kinds.size():
			sim.spawn_pickup(kinds[i], Vector2((i - (kinds.size() - 1) * 0.5) * 1.6, -1.0))
		_handle_events()   # raised between steps: handle now
	if cli.has("ss-give") and not has_meta("dev_give"):
		set_meta("dev_give", true)
		for k in str(cli["ss-give"]).split(","):
			sim.give(k)
	if sim.state != Sim.State.PLAY:
		return
	if (cli.has("ss-boss") or _from_boss) and not has_meta("dev_boss"):
		set_meta("dev_boss", true)
		_from_boss = false
		if cli.has("ss-rush-at"):   # D-861 (dev): the boss rush from its Nth boss (1 the ship)
			sim.rush_i = clampi(int(str(cli["ss-rush-at"])) - 1, 0, Sim.BOSSES.size() - 1)
		sim.debug_boss()
		_handle_events()
	if cli.has("ss-attack") and not sim.boss.is_empty() and not has_meta("dev_attack"):   # D-740: --ss-attack=N: only that boss attack
		set_meta("dev_attack", true)
		sim.boss.attacks = [int(str(cli["ss-attack"]))]
	# D-763: --ss-wave=kind[:pair]: that wave 3 s in (a pair: two, at -2 and 2, as the stages have them).
	if cli.has("ss-wave") and _phase_t >= 3.0 and not has_meta("dev_wave"):
		set_meta("dev_wave", true)
		var wv := str(cli["ss-wave"]).split(":")
		if wv.size() > 1 and wv[1] == "pair":
			sim._wave(wv[0], -2.0, {"pair": true})
			sim._wave(wv[0], 2.0, {"pair": true})
		else:
			sim._wave(wv[0], -1.5, {})
		_handle_events()
	if cli.has("ss-clear-at") and _phase_t >= float(str(cli["ss-clear-at"])) and not has_meta("dev_clear"):
		set_meta("dev_clear", true)
		sim.debug_clear()
		_handle_events()
	if cli.has("ss-bomb-at") and _phase_t >= float(str(cli["ss-bomb-at"])) and not has_meta("dev_bomb"):
		set_meta("dev_bomb", true)
		_bomb = true
	if cli.has("ss-hurt") and _phase_t >= 4.0 and not has_meta("dev_hurt"):   # --ss-hurt=N: N shield levels of damage, 4 s in
		set_meta("dev_hurt", true)
		var was: bool = sim.god
		sim.god = false
		sim.safe_t = 0.0
		sim._player_hit(float(str(cli["ss-hurt"])))
		sim.god = was
		_handle_events()
	if cli.has("ss-join-at") and _phase_t >= float(str(cli["ss-join-at"])) and not has_meta("dev_join") and sim.can_join():
		set_meta("dev_join", true)   # D-796 (dev): player 2 joins, on the keyboard (A D, W, Q E, S)
		_open_pick(1, "join", -1, -1)
	if cli.has("ss-roll-at") and _phase_t >= float(str(cli["ss-roll-at"])) and not has_meta("dev_roll"):
		set_meta("dev_roll", true)
		_roll = true
	if cli.has("ss-over-at") and _phase_t >= float(str(cli["ss-over-at"])) and not has_meta("dev_over"):
		set_meta("dev_over", true)
		sim.god = false
		for q in sim.pilots:   # every jet's last: the game is over
			sim.cur = q
			sim.lives = 1
			sim.safe_t = 0.0
			sim._player_hit(99.0)
		sim.cur = sim.pilots[0]
		_handle_events()


func _on_debug_action(action: StringName) -> void:
	if action == &"next_song":   # D-749: N skips to the next song (in any phase, while one plays)
		if _song >= 0:
			_play_song(_song + 1)
		return
	if sim == null or _phase != "play":
		return
	sim.events.clear()
	match action:
		&"powerup":
			sim.spawn_pickup(sim._next_drop(), Vector2(sim.player_x, -2.0))
		&"all_powerups":   # D-669: one of each, in a row above the jet
			var kinds := ["P", "D", "G", "S", "K", "B", "H", "L"]
			for i in kinds.size():
				sim.spawn_pickup(kinds[i], Vector2(_view_x + (i - (kinds.size() - 1) * 0.5) * 1.2, -2.0))
		&"clear_level", &"skip_stage":
			sim.debug_clear()
		&"fire_line":
			sim.debug_boss()
	_handle_events()   # raised between steps: handle now (events clear on the next step)


# --- sim -> view ----------------------------------------------------------------------
## A sim position (screen units) at world height y, where it shows on screen.
func _to_world(p: Vector2, y: float = 0.0) -> Vector3:
	var k := (CAM_HEIGHT - y) / CAM_HEIGHT
	return Vector3(p.x * k, y, CAM_Z + (p.y - CAM_Z) * k)


func _handle_events() -> void:
	for e in sim.events:
		match e[0]:
			"stage_start":
				if _song >= 0 and Audio.current_music() != SONGS[_song][0]:   # after the jingle: the next song
					_play_song(_song + 1)
				_on_stage_start()
			"fire":
				_shot_n += 1
				if _shot_n % 3 == 0:
					_sfx("ss_shot")   # D-632: always at its own pitch
			"shot_hit":
				# D-708: what is hit no longer flashes: a burst of energy where the shot struck.
				var hit_y := float(_enemy_nodes[e[2]].y) + 0.6 if _enemy_nodes.has(e[2]) else 0.3
				var splash := _fx_quad(IMPACT_SHADER, IMPACT_SIZE * randf_range(0.85, 1.2), 3)
				splash.position = _to_world(e[1], hit_y)
				splash.rotation.y = randf_range(-0.25, 0.25)
				(splash.material_override as ShaderMaterial).set_shader_parameter("seed", randf() * 100.0)
				_fx.append({"node": splash, "mat": splash.material_override, "t": 0.0, "life": IMPACT_LIFE, "kind": "wave"})
				var spark_now := Time.get_ticks_msec()
				if spark_now - _impact_spark_at > 70:   # D-773: and a few sparks off what is hit (not for every shot of a volley)
					_impact_spark_at = spark_now
					_hit_fx.sparks_at(splash.position, 5, 3.4)
				_sfx("ss_hit")
				if _enemy_nodes.has(e[2]):
					var rec: Dictionary = _enemy_nodes[e[2]]
					# D-553: sparks and a piece or two of it fly off (not on every
					# shot of a stream: a few times a second each).
					if float(rec.sparked) <= 0.0:
						rec.sparked = 0.12
						var at := _to_world(e[1], float(rec.y) + 0.3)
						_hit_fx.sparks_at(at, 9, 5.0)
						_hit_fx.pieces(at, rec.colours, 1, 3.5)
			"roll":
				_scene("roll", [tr("SS_DMD_ROLL")])
				_sfx("ss_roll")
				_roll_engine()   # D-598: the engine opening up (D-798: on its own player)
			"roll_ready":
				_pad_sfx("ss_roll_ready", int(e[1]))   # D-930
			"no_roll":
				_pad_sfx("ss_no_bombs", int(e[1]))   # D-930
			"missile_fire":
				var launch := _sfx("ss_missile")
				if launch != null:
					launch.pitch_scale = randf_range(1.12, 1.22)   # D-630: a little higher than the big guns
			"missile_gone":
				if e[2]:
					_explode(_to_world(e[1], 0.3), 0.9, 0.3)
			"speed_change":
				_burn = 1.0
				_sfx("ss_burner")
				_ring(_to_world(Vector2(sim.player_x, sim.player_y + 0.7), 0.1), 3.2, 0.45, Color(1.0, 0.7, 0.3))
			"enemy_spawn":
				if str(e[2]) == "roof":
					_seat_roof_gun(e[1])
				_spawn_enemy_node(e[1], e[2])
				_dive_sound(e[1])
			"enemy_gone":
				_free_enemy_node(e[1])
			"enemy_dead":
				_on_enemy_dead(e[1], e[2], e[3], e[4], e[5])
			"enemy_fire":
				if str(e[2]) != "rocket":   # D-758: a cannon's shot leaves in a flash
					_muzzle_flash(e[1], e[3] if e.size() > 3 else Vector2(0.0, 1.0), str(e[2]) == "shell")
				if str(e[2]) == "shell" or str(e[2]) == "rocket":   # D-630: a big gun; one sound for a salvo
					var now := Time.get_ticks_msec()
					if now - _shell_snd_at > 70:
						_shell_snd_at = now
						var boom := _sfx("ss_shell")
						if boom != null:
							boom.pitch_scale = randf_range(0.76, 0.86)
				else:   # D-632: the director's enemy blaster, the pitch a little different each time
					var at := Time.get_ticks_msec()
					if at - _fire_snd_at > 60:
						_fire_snd_at = at
						var zap := _sfx("ss_enemy_fire")
						if zap != null:
							zap.pitch_scale = randf_range(0.9, 1.12)
			"bullet_pop":
				_explode(_to_world(e[1], 0.5), 0.4, 0.25)
			"pickup_spawn":
				_spawn_pickup_node(e[1], e[2])
			"pickup_gone":
				_free_pickup_node(e[1])
			"pickup_kind":   # D-885: a gun capsule turned into the next gun
				_free_pickup_node(e[1])
				_spawn_pickup_node(e[1], e[2])
			"pickup":
				_free_pickup_node(e[1])
				_on_pickup(e[2], e[3], e[4])
			"medal_lost":
				pass
			"bomb_charge":
				_charge_sound = _sfx("ss_charge")
			"bomb_cancel":
				_stop_charge()
			"no_bombs":
				_sfx("ss_no_bombs")
				_scene("no_bombs", [tr("SS_NO_BOMBS")])
			"bomb":
				# D-604: the jet climbs with it (afterburner); it goes off later.
				_stop_charge()
				_burn = 1.0
				_sfx("ss_burner")
				_scene("bomb", [tr("SS_BOMB")])
			"bomb_blast":
				_scene("bomb_blast", [tr("SS_BOMB")])
				_rumble(-1, 0.6, 0.9, 0.6)
				_bomb_blast(e[1])
				_bomb_crater(e[1])   # D-672
			"lance":   # D-908: the lance's bomb: a beam from its nose
				_stop_charge()
				_burn = 1.0
				_shake = 0.5
				_flash_a = 0.35
				_lance_sound = _sfx("ss_beam")
				_sfx("ss_burner")
				_scene("bomb_blast", [tr("SS_LANCE_BEAM")])
				_rumble(int(e[2]), 0.5, 0.7, Sim.LANCE_TIME)
			"boss_charge":   # D-609
				_beam_sound = _sfx("ss_boss_charge")
				var bb: Dictionary = sim.beam_boss()   # D-857: the one charging
				if not bb.is_empty():
					_scene("beam", [tr("SS_DMD_BEAM"), str(bb.kind)])
				# D-636: the director's sound is as long as the charge; a faster charge plays it faster.
				if _beam_sound != null and not bb.is_empty():
					_beam_sound.pitch_scale = clampf(1.48 / maxf(0.5, float(bb.beam_t)), 1.0, 1.6)
			"boss_beam":
				_beam_sound = _sfx("ss_beam")
				_rumble(-1, 0.35, 0.15, 0.5)
				_shake = maxf(_shake, 0.4)
			"player_hit":   # D-563: the shield took it: the jet and the screen shake
				_use(int(e[4]))
				_boom(false)   # D-643: an explosion (was a synth zap)
				_rumble(int(e[4]), 0.4, 0.35 + 0.3 * float(e[2]), 0.22)
				_shake = maxf(_shake, 0.3 + 0.25 * float(e[2]))
				_jet_shake = JET_WOBBLE_TIME
				_hit_fx.smoke_at(_to_world(e[1], 0.4), 5 + int(e[3]) * 4, Color(0.2, 0.2, 0.22, 0.6), 0.7, 1.4)
				var hit_at := _to_world(e[1], 0.3)
				_hit_fx.sparks_at(hit_at, 30, 7.0)
				_hit_fx.pieces(hit_at, _player_colours, 3 + int(e[3]) * 5, 5.0)
				if int(e[3]) > 0:
					_ring(_to_world(e[1], 0.2), 3.2, 0.45, Color(1.0, 0.35, 0.2))
					_scene("shield_lost", [tr("SS_SHIELD_LOST")])
				else:
					_scene("hit")
			"player_dead":
				_rumble(int(e[2]), 1.0, 1.0, 0.8)
				_sfx("ss_voice_eject")   # D-713, D-714: "eject", three times
				_scene("dead", [tr("SS_DMD_DOWN"), _land() == "ocean"])
				_stop_charge()
				# D-598: the jet goes down, burning, and crashes.
				_use(int(e[2]))
				var down := _jet_node()
				if _rig == 1:
					_tint_jet(down)
				_root.add_child(down)
				down.global_transform = _jet.global_transform
				_wreck_fall(down, Vector3(randf_range(-0.7, 0.7), 1.2, -0.5), true, _player_colours, true)
				_set_ablaze(down)   # D-742: it goes down well alight
				_boom(true)
				_shake = 0.5
				var wreck := _to_world(e[1], 0.3)
				_hit_fx.sparks_at(wreck, 110, 11.0)
				_hit_fx.pieces(wreck, _player_colours, 16, 7.0)
				_hit_fx.smoke_at(wreck, 12, Color(0.35, 0.35, 0.38, 0.4), 1.3, 2.0)
				for i in 5:
					_explode(_to_world(e[1] + Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)), 0.3),
						randf_range(1.2, 2.2), randf_range(0.5, 0.9), i * 0.07)
			"respawn":
				pass
			"weapon_down":
				_sfx("ss_power_down")   # D-634: the director's sound
				_scene("weapon_down", [tr("SS_POWER_DOWN"), sim.weapon, Sim.MAX_WEAPON])
			"extra_life":
				_sfx("ss_extra")
				_scene("shield_up", [tr("SS_EXTRA_LIFE")])
			"boss_warning":
				# D-552: the boss's own scenery from here on, for as long as the fight lasts.
				_go_terrain(sim.boss_scenery(), 20.0)
				_sfx("ss_warning")
				_sfx("ss_voice_warning")   # D-711: and the director's voice, three times
				var who := tr(BOSS_NAMES.get(e[1], "SS_WARNING"))
				if str(e[2]) != "":   # D-857: two at once
					who = tr("SS_BOSS_PAIR") % [who, tr(BOSS_NAMES.get(e[2], "SS_WARNING"))]
				_say(tr("SS_WARNING"), who, 3.0, true)
				_scene("warning", [tr("SS_WARNING"), who, str(e[1])])
			"terrain":   # D-857: a mixed stage's second land, from just beyond the top of the screen
				_go_terrain(str(e[1]), MIX_EDGE_AHEAD)
			"boss_down":   # D-857: the first of two (its explosion is its enemy_dead's)
				_rumble(-1, 0.6, 0.8, 0.5)
				_shake = maxf(_shake, 0.7)
			"boss_dead":
				_rumble(-1, 0.8, 1.0, 1.0)
				Audio.stop_music(3.0)   # D-573: the song fades out; the jingle waits for the landing
				_boom(true)
				_shake = 0.9
				_say(tr("SS_STAGE_CLEAR"), "", 3.0)
				_scene("boss_dead", [tr("SS_STAGE_CLEAR"), str(sim.boss_def().kind)])
			"flight_bonus":   # D-900
				_popup(tr("SS_FLIGHT_CHAIN") % [int(e[2]), ScoreTable.format_score(int(e[3]))], e[1], Color(1.0, 0.85, 0.3))
			"thrown_bonus":
				_popup(tr("SS_THROWN") % ScoreTable.format_score(int(e[2])), e[1], P_COLOURS[int(e[3])] if _two else Color(1.0, 0.85, 0.3))
			"group_clear":
				_scene("flight_down", [tr("SS_DMD_FLIGHT")])
			"reflect":   # D-659: a bullet thrown back by the roll
				_sfx("ss_hit")
				_hit_fx.pieces(_to_world(e[1], 0.6), [Color(1.0, 0.3, 0.25), Color(1.0, 0.9, 0.8)], 2, 3.0)
				# D-853: a flash and a ripple on the bubble, where the bullet is seen to strike it.
				var who := int(e[2])
				var flat: Vector2 = ((e[1] as Vector2) - (e[3] as Vector2)) / ROLL_BUBBLE_R
				if flat.length() > 0.96:
					flat = flat.normalized() * 0.96
				var hits: Array = _roll_hits if who == _rig or who >= _rigs.size() else _rigs[who]["_roll_hits"]
				if hits.size() >= ROLL_HIT_MAX:
					hits.pop_front()
				hits.append([Vector3(flat.x, sqrt(1.0 - flat.length_squared()), flat.y), 0.0])
			"kick_hit":   # D-658: a wingman hit, still flying
				_sfx("ss_hit")
				_hit_fx.pieces(_to_world(e[1], 0.0), _player_colours, 3, 4.0)
			"kick_dead":   # D-573: a wingman shot down
				_scene("wingman_lost", [tr("SS_DMD_WINGMAN")])
				_boom(false)
				_explode(_to_world(e[1], 0.0), 1.0, 0.5)
				_hit_fx.pieces(_to_world(e[1], 0.0), _player_colours, 8, 5.0)
			"landing_start":
				if _phase != "tutorial":   # D-XXX: the demo's landing keeps the menu's music
					Audio.play_music(JINGLE_CLEAR, 0.0, true, false)   # D-570, D-573: 11 s, the length of the landing and the tally
				_update_zone()
				_clear_zone()
				_scene("approach", [tr("SS_LAND_TITLE"), e[2] == "carrier", sim.boss_scenery()])
				_say(tr("SS_LAND_TITLE"), tr("SS_LAND_HINT" if e[2] == "carrier" else "SS_LAND_HINT_STRIP"), 3.5)
			"landed":
				_sfx("ss_landed")
				var t: Dictionary = e[2]
				_say(tr(LAND_NAMES[e[1]]), _results(t), Sim.LANDED_TIME - 0.4)
				_scene("landed", [tr(LAND_NAMES[e[1]]), str(e[1]), sim.zone == "carrier", sim.boss_scenery()])
			"game_over":
				_begin_over()
		_use(_lead_i())


## D-902: the gamepad shakes (player `who`'s; -1: everyone's). Not in the demo.
func _rumble(who: int, weak: float, strong: float, seconds: float) -> void:
	if _phase == "play":
		CabinetInput.rumble(who, weak, strong, seconds)


# --- a DualSense's extras (D-930) ------------------------------------------------------
## A sound for player `who` alone: on their pad's speaker, or as ever.
func _pad_sfx(sound_name: String, who: int) -> void:
	if _phase != "play" or not DualSense.speak(who if _two else -1, sound_name):
		_sfx(sound_name)


func _pad_feel() -> void:
	for i in sim.pilots.size() if _two else 1:
		var p: Sim.Pilot = sim.pilots[i]
		DualSense.light(i if _two else -1, pad_light(p.shield if p.alive and not p.out else 0.0, sim.time))


## The light bar: the shield's level, blue (whole), green, amber, and red that
## beats when nearly out; hardly lit with none.
static func pad_light(shield: float, t: float) -> Color:
	if shield <= 0.0:
		return Color(0.12, 0.0, 0.0)
	if shield < Sim.SHIELD_LOW:
		return Color(1.0, 0.0, 0.0) * (0.35 + 0.65 * absf(sin(t * 6.0)))
	var steps := [Color(1.0, 0.1, 0.0), Color(1.0, 0.5, 0.0), Color(0.1, 1.0, 0.1), Color(0.1, 0.5, 1.0)]
	var at := clampf(shield / Sim.SHIELD_LEVELS, 0.0, 1.0) * (steps.size() - 1)
	var i := mini(int(at), steps.size() - 2)
	return (steps[i] as Color).lerp(steps[i + 1], at - i)


## D-901: the stage's results, a line each, under how the landing went.
func _results(t: Dictionary) -> String:
	var out: PackedStringArray = [tr("SS_RES_ENEMIES") % [int(t.kills), int(t.enemies)]]
	if int(t.flights) > 0:
		out.append(tr("SS_RES_FLIGHTS") % [int(t.flights), ScoreTable.format_score(int(t.flight_points))])
	if int(t.thrown_points) > 0:
		out.append(tr("SS_RES_THROWN") % ScoreTable.format_score(int(t.thrown_points)))
	for i in t.clean:
		var line := tr("SS_RES_CLEAN") % ScoreTable.format_score(Sim.NO_DAMAGE_BONUS)
		out.append(line if not _two else tr("SS_PLAYER_%d" % (int(i) + 1)) + ": " + line)
	out.append(tr("SS_RES_LANDING") % ScoreTable.format_score(int(t.landing_bonus)))
	if int(t.bombs) > 0:
		out.append(tr("SS_RES_BOMBS") % [int(t.bombs), ScoreTable.format_score(int(t.bomb_bonus))])
	return "\n".join(out)


## D-653: plays a DMD scene, unless a more important one is playing (two of
## the smallest never cut each other short either).
func _scene(scene: String, args: Array = []) -> void:
	if _two:   # D-777: no DMD for two
		return
	_anims.jet = "lance" if sim.jet == "lance" else "hero"   # D-775: the DMD's scenes show the jet flown
	var prio: int = DmdAnims.PRIORITY[scene]
	if Dmd.is_animating() and (prio < _anim_prio or (prio == 0 and _anim_prio == 0)):
		return
	_anim_prio = prio
	Dmd.clear_flash()
	Dmd.play(Callable(_anims, scene).bindv(args), DmdAnims.DURATIONS[scene])


## The land the jet takes off from: the one the last stage's boss was fought over.
## (D-857: its scenery's name, which the DMD's pictures know; the boss's arena was given.)
func _prev_land() -> String:
	return sim.boss_scenery(sim.stage - 1) if sim.stage > 1 else "ocean"


func _land() -> String:
	return sim.land   # D-857: a mixed stage's second land once it has come in


## The scenery changes to `terrain`, `ahead` world units up the route (D-552).
func _go_terrain(terrain: String, ahead: float) -> void:
	if terrain == _terr_b:
		return
	_terr_a = _terr_b
	_terr_b = terrain
	_edge_d = _scroll_w + ahead
	if terrain == "jungle":   # D-720: the river turns in after this edge...
		_river_span = Vector2(_edge_d, 1.0e6)
	elif _terr_a == "jungle":   # ... and away before this one
		_river_span.y = _edge_d


func _on_stage_start() -> void:
	var def: Dictionary = sim.stage_def()
	var terrain := str(def.scenery)
	# The stage's own scenery starts beyond the landing zone it takes off from.
	_go_terrain(terrain, 34.0)
	for id in _enemy_nodes.keys():
		_free_enemy_node(id)
	for id in _pickup_nodes.keys():
		_free_pickup_node(id)
	if _phase == "play":
		_sfx("ss_takeoff")
		_say(tr("SS_STAGE") % sim.stage, _stage_scenery(sim.stage_index()), 2.6)
		_scene("takeoff", [tr("SS_STAGE") % sim.stage, _stage_scenery(sim.stage_index()),
			sim.zone == "carrier", _prev_land()])
	if is_instance_valid(_stage_label):
		_stage_label.text = tr("SS_STAGE") % sim.stage


func _on_enemy_dead(id: int, kind: String, pos: Vector2, ground: bool, boss: bool) -> void:
	if DmdAnims.KILL_SPRITE.has(kind) and not boss:   # D-653
		_scene("kill", [kind, ScoreTable.format_score(int(Sim.KINDS[kind].score))])
	var y := GROUND_Y + 0.4 if ground else 0.3
	if kind == "roof" and _enemy_nodes.has(id):   # D-789: up on its roof
		y = float(_enemy_nodes[id].y) + 0.4
	var big := boss or kind == "bomber" or kind == "gunboat"
	# D-553: what Turbo Run's crashes throw out: sparks, pieces of it, smoke.
	var colours: Array = _enemy_nodes[id].colours if _enemy_nodes.has(id) else []
	var at := _to_world(pos, y)
	_hit_fx.sparks_at(at, 150 if boss else (90 if big else 45), 14.0 if boss else (10.0 if big else 7.5))
	_hit_fx.pieces(at, colours, 30 if boss else (16 if big else 7), 9.0 if big else 5.5,
		Vector3.ZERO if ground else Vector3(0.0, 0.0, 2.0))
	_hit_fx.smoke_at(at, 14 if big else 5, Color(0.3, 0.3, 0.33, 0.4), 1.6 if big else 0.9, 2.2 if big else 1.2)
	# D-773: its fire, the embers that fly out of it, the smoke it leaves, and (the big ones) burning pieces.
	_hit_fx.embers(at, 60 if boss else (34 if big else 12), 9.0 if big else 6.0)
	_hit_fx.smoke_column(at, 2.0 if boss else (1.4 if big else 0.8), 7 if big else 3)
	if big:
		_hit_fx.burning_pieces(at, colours, 9 if boss else 5, 9.0, Vector3.ZERO if ground else Vector3(0.0, 0.0, 2.0))
		_ring(at, 7.0 if boss else 4.5, 0.5, Color(1.0, 0.75, 0.4))
	if boss:
		for i in 14:
			_explode(_to_world(pos + Vector2(randf_range(-1.6, 1.6), randf_range(-2.4, 2.4)), y),
				randf_range(2.0, 4.5), randf_range(0.7, 1.3), i * 0.16)
	elif big:
		_boom(true)
		for i in 4:
			_explode(_to_world(pos + Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)), y),
				randf_range(1.4, 2.4), randf_range(0.5, 0.9), i * 0.08)
	else:
		_boom(false)
		_explode(_to_world(pos, y), 1.3 if kind == "fighter" else 1.7, 0.5)
	# D-598: a bomber doesn't vanish: what is left of it goes down, smoking, and crashes. D-687: the raider too.
	if (kind == "bomber" or kind == "raider") and _enemy_nodes.has(id):
		var hulk: Node3D = _enemy_nodes[id].root
		_enemy_nodes.erase(id)
		# D-689: the bomber's model sits tail first in its node (it flies up the
		# screen with its node turned round): its nose is its +Z, and it dives that way.
		var tail_first := kind == "bomber"
		var nose := hulk.global_transform.basis.z.normalized() * (1.0 if tail_first else -1.0)
		_wreck_fall(hulk, nose * (1.3 if tail_first else 0.7) + Vector3(0.0, 0.0, sim.speed * (0.0 if tail_first else 0.25)), true, colours, false, tail_first)
		_set_ablaze(hulk, ABLAZE_OF[kind], 1.2 if tail_first else 1.0, -1.0 if tail_first else 1.0)   # D-750: burning as the hero's does
	# D-594: what is destroyed on land leaves a burnt-out crater, smoking, with cinders.
	if ground and not boss and not WAKE_OF.has(kind) and kind != "roof":
		var gd := _scroll_w - at.z
		var terr: String = _terr_b if gd >= _edge_d else _terr_a
		if terr != "ocean" and not (terr == "jungle" and _in_river(at.x, gd)):
			_scorch(at, 0.75, 7.0, true)
	# D-787: nor does a ship: a gunboat or a patrol boat sinks while it blows up.
	if not boss and WAKE_OF.has(kind) and _enemy_nodes.has(id):
		var ship: Dictionary = _enemy_nodes[id]
		_enemy_nodes.erase(id)
		for c in ship.meshes:
			(c as MeshInstance3D).material_overlay = null
		_sinking.append({"node": ship.root, "t": 0.0, "y0": (ship.root as Node3D).position.y, "ground": true, "small": true,
			"from": (ship.root as Node3D).position, "pos": pos, "scroll": _scroll_w,
			"list": randf_range(0.3, 0.5) * (1.0 if randf() < 0.5 else -1.0)})
	# D-677: a boss does not vanish: it goes down while it blows up.
	if boss and _enemy_nodes.has(id):
		var rec: Dictionary = _enemy_nodes[id]
		_enemy_nodes.erase(id)
		for c in rec.meshes:
			(c as MeshInstance3D).material_overlay = null
		if kind in BLOWN_APART:
			# D-706: it does not go down: it is blown to pieces where it stands, and leaves a crater.
			_shake = maxf(_shake, 0.9)
			for i in 5:
				var by := at + Vector3(randf_range(-1.5, 1.5), 0.6, randf_range(-1.8, 1.8))
				_hit_fx.pieces(by, colours, 34, 12.0)
				_hit_fx.sparks_at(by, 90, 14.0)
			_hit_fx.smoke_at(at, 18, Color(0.3, 0.3, 0.33, 0.4), 1.8, 3.0)
			_bomb_crater(pos)
			(rec.root as Node3D).queue_free()
			_free_enemy_node(id)
			return
		_sinking.append({"node": rec.root, "t": 0.0, "y0": (rec.root as Node3D).position.y, "ground": ground,
			"from": (rec.root as Node3D).position, "pos": pos, "scroll": _scroll_w,
			"list": randf_range(0.16, 0.3) * (1.0 if randf() < 0.5 else -1.0)})
	_free_enemy_node(id)


## D-677: a boss shot down sinks while its explosions go off: a ship or a
## ground boss down through the surface, heeling over, and then it is gone.
## D-686: one in the air comes down, rolling, hits the ground and blows up
## there, leaving the bomb's crater (or its wave, on water).
const SINK_TIME := 3.0
const SINK_DEPTH := 3.4       # a ground boss: under the surface by the end
const SHIP_SINK_TIME := 2.2   # D-787: a gunboat or a patrol boat
const SHIP_SINK_DEPTH := 1.5
const CRASH_FALL := 2.2       # D-686: s one in the air takes to come down
var _sinking: Array = []


const BLOWN_APART := ["mecha_tank"]   # D-706


func _animate_sinking(delta: float) -> void:
	var keep: Array = []
	for sk in _sinking:
		var n: Node3D = sk.node
		if not is_instance_valid(n):
			continue
		sk.t = float(sk.t) + delta
		var small: bool = sk.get("small", false)   # D-787: a boat, not a boss
		var k := clampf(float(sk.t) / ((SHIP_SINK_TIME if small else SINK_TIME) if sk.ground else CRASH_FALL), 0.0, 1.0)
		var down := k * k
		# D-726: destroyed, it no longer drives: the ground carries it down the screen.
		var gone := Vector3(0.0, 0.0, _scroll_w - float(sk.scroll))
		if sk.ground:
			n.position.y = float(sk.y0) - down * (SHIP_SINK_DEPTH if small else SINK_DEPTH)
			n.position.z = (sk.from as Vector3).z + gone.z
		else:   # D-686: one in the air comes down onto the ground under it
			n.position = (sk.from as Vector3).lerp(_to_world(sk.pos, GROUND_Y + 0.4) + gone, down)
		n.rotation.z = float(sk.list) * down * (1.0 if sk.ground else 2.2)
		n.rotation.x = (0.12 if sk.ground else -0.5) * down
		if small:   # its explosions, one after the other, as it goes
			for i in _hit_fx.owed("sinkx%d" % n.get_instance_id(), 3.5, delta):
				_explode(n.global_position + Vector3(randf_range(-0.3, 0.3), 0.5, randf_range(-0.9, 0.9)), randf_range(0.9, 1.6), randf_range(0.4, 0.7))
		for i in _hit_fx.owed("sink%d" % n.get_instance_id(), 6.0 if small else 16.0, delta):
			var shade := randf_range(0.1, 0.25)
			_hit_fx.puff(n.global_position + Vector3(randf_range(-1.4, 1.4), 0.6, randf_range(-2.0, 2.0)), Vector3(randf_range(-0.3, 0.3), 0.9, 0.0),
				Color(shade, shade, shade, 0.5), randf_range(0.3, 0.45), Vector2(1.0, 3.0), randf_range(1.0, 1.6), 0.4, 0.8)
		if k >= 1.0:
			if not sk.ground:   # D-686: it hits the ground: a last great explosion, and a crater (a wave on water)
				var hit := _to_world(sk.pos, GROUND_Y + 0.4) + gone
				_boom(true)
				_shake = maxf(_shake, 0.8)
				_hit_fx.sparks_at(hit, 150, 14.0)
				_hit_fx.smoke_at(hit, 14, Color(0.3, 0.3, 0.33, 0.4), 1.6, 2.2)
				for i in 6:
					_explode(hit + Vector3(randf_range(-1.6, 1.6), 0.0, randf_range(-1.4, 1.4)), randf_range(2.5, 5.0), randf_range(0.7, 1.2), i * 0.07)
				_bomb_crater((sk.pos as Vector2) + Vector2(0.0, gone.z / KG))
			n.queue_free()
		else:
			keep.append(sk)
	_sinking = keep


func _on_pickup(kind: String, pos: Vector2, gain: int) -> void:
	if kind == "M":
		_sfx("ss_medal")
		_popup(ScoreTable.format_score(gain), pos, Color(1.0, 0.85, 0.3))
		_scene("medal", [ScoreTable.format_score(gain)])
		return
	_sfx("ss_power_up" if kind == "P" else "ss_pickup")   # D-634: the power down sound, backwards, for a P
	if VOICES.has(kind):   # D-637, D-638: and the director's voice
		_sfx(VOICES[kind])
	var col: Color = PU_COLOURS.get(kind, Color.WHITE)
	var text: String = tr(PU_NAMES.get(kind, "SS_PU_P"))
	if gain > 0:
		text = ScoreTable.format_score(gain)
	elif kind in Sim.GUNS and sim.weapon >= Sim.MAX_WEAPON and gain > 0:
		text = tr("SS_MAX_POWER")
	_popup(text, pos, col)
	_scene("pickup", [kind if kind != "L" else "1", text, col])
	_ring(_to_world(pos, 0.2), 2.4, 0.35, col)


func _stop_charge() -> void:
	if is_instance_valid(_charge_sound):
		Audio.stop_sfx(_charge_sound, "ss_charge")
	_charge_sound = null


## D-880: the touch stick flies the jet as a digital pad: each way is all or
## nothing (a pad's stick stays analog).
func _digital(v: float, axis: int) -> float:
	var ts := CabinetInput.touch_stick
	if ts == Vector2.ZERO or absf(ts[axis]) <= 0.0 or v != ts[axis]:
		return v
	return signf(v) if absf(v) > 0.12 else 0.0   # (just past the stick's own dead zone)


# --- warm-up --------------------------------------------------------------------------
var _warming := false


## D-666: the sun is the only light here: no point or spot light variants to compile.
func warmup_lights() -> bool:
	return false


## Shader warm-up (D-178, D-666): one of everything that is otherwise built
## only when it comes up, made the way the game makes it (so its materials
## are the very ones it will draw with), in view behind the loading screen.
## It also reads each model's paints (`_colours_of`), which in a browser is
## a slow read back from the graphics card the first time. The shell frees
## the returned nodes; what frees itself (explosions, sparks) is left to.
func warmup_nodes() -> Array[Node]:
	var out: Array[Node] = []
	_warming = true
	var fx0 := _fx.size()
	var burns0 := _burns.size()
	var n := 0
	# Every enemy and boss, and the three ways a flight is painted.
	var list: Array = []
	var kinds: Array = Sim.KINDS.keys()
	for b in Sim.BOSSES:
		if not kinds.has(b.kind):
			kinds.append(b.kind)
	for kind in kinds:
		list.append([kind, {}])
	list.append(["fighter", {"red": true}])
	list.append(["fighter", {"dive": 1.0}])
	list.append(["fighter", {"skin": "ace"}])   # D-775
	list.append(["heli", {"skin": "heavy"}])
	list.append(["heli", {"red": true}])
	for v in list:
		var id := -1000 - n
		var fake := {"id": id}
		fake.merge(v[1])
		sim.enemies.append(fake)
		_spawn_enemy_node(id, v[0])
		sim.enemies.erase(fake)
		var rec: Dictionary = _enemy_nodes[id]
		_enemy_nodes.erase(id)
		(rec.root as Node3D).position = _warm_at(n)
		if n == 0:   # the white flash of a hit
			for c in rec.meshes:
				(c as MeshInstance3D).material_overlay = _flash_mat
		out.append(rec.root)
		n += 1
	# Every pick-up.
	for kind in ["M", "P", "D", "G", "S", "L", "H", "B", "K"]:
		var id := -2000 - n
		_spawn_pickup_node(id, kind)
		var pu: Node3D = _pickup_nodes[id]
		_pickup_nodes.erase(id)
		pu.position = _warm_at(n)
		out.append(pu)
		n += 1
	# The jet as it is in a roll (red lightning), and the scenery of every land.
	var roller := _model("player")
	_root.add_child(roller)
	roller.position = _warm_at(n)
	if _roll_mat == null:
		_roll_mat = ShaderMaterial.new()
		_roll_mat.shader = ROLL_SHADER
	for c in roller.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_overlay = _roll_mat
	out.append(roller)
	n += 1
	var props := {"cloud": true, "island": true, "rock": true, "oil_rig": true, "sea_rock": true}
	for land in LAND_PROPS:
		for kind in (LAND_PROPS[land] as Array)[0]:
			props[kind] = true
	for kind in props:
		var before := _props.get_child_count()
		_prop(kind, 0.0, 0.0, CLOUD_Y if kind == "cloud" else GROUND_Y, 1.0)
		if _props.get_child_count() > before:
			var prop := _props.get_child(before) as Node3D
			_props.remove_child(prop)
			_root.add_child(prop)
			prop.position = _warm_at(n)
			out.append(prop)
			n += 1
	# The effects: hits, kills, the bomb, the boss's beam, burnt ground, score pop-ups.
	var at := Vector2(0.0, 0.0)
	var w := _to_world(at, 0.3)
	_explode(w, 1.0, 0.3)
	_hit_fx.sparks_at(w, 12, 5.0)
	_hit_fx.pieces(w, [Color(0.5, 0.5, 0.55), Color(0.9, 0.2, 0.15)], 3, 3.0)
	_hit_fx.smoke_at(w, 3, Color(0.3, 0.3, 0.33, 0.4), 0.9, 1.2)
	_ring(w, 2.4, 0.3, Color(1.0, 0.7, 0.3))
	_hit_fx.fireball(w, 0.6)   # D-774: the new fire and embers (D-773), so their first use does not stall
	_hit_fx.embers(w, 4, 3.0)
	_bomb_blast(at)
	var land_a := _terr_a   # D-672: the crater (it is only left on land)
	var land_b := _terr_b
	_terr_a = "desert"
	_terr_b = "desert"
	_bomb_crater(at)
	_terr_a = "ocean"   # D-673: and the wave it makes on water
	_terr_b = "ocean"
	_bomb_crater(at)
	_terr_a = land_a
	_terr_b = land_b
	_shake = 0.0
	_flash_a = 0.0
	_scorch(_to_world(Vector2(1.5, 0.0), GROUND_Y), 0.75, 1.0, true)
	_scorch(_to_world(Vector2(-1.5, 0.0), GROUND_Y), 0.5, 1.0, false)
	_popup("100", at, Color(1.0, 0.85, 0.3))
	for f in _fx.slice(fx0):   # ours: shown at once, and freed by the shell, not left to play
		(f.node as Node3D).visible = true
		out.append(f.node)
	_fx.resize(fx0)
	for bn in _burns.slice(burns0):
		out.append(bn.node)
	_burns.resize(burns0)
	var tracked := {}   # D-671: a strip of tank track
	_lay_track(tracked, _to_world(Vector2(2.0, 1.0), GROUND_Y), 0.62)
	var was := _terr_a
	var was_b := _terr_b
	_terr_a = "desert"
	_terr_b = "desert"
	var strips := _props.get_child_count()
	_lay_track(tracked, _to_world(Vector2(2.0, 2.0), GROUND_Y), 0.62)
	_terr_a = was
	_terr_b = was_b
	if _props.get_child_count() > strips:
		var strip := _props.get_child(strips)
		_props.remove_child(strip)
		_root.add_child(strip)
		(strip as Node3D).position = _to_world(Vector2(2.0, 1.5), GROUND_Y + 0.02)
		out.append(strip)
	var beam := _fx_quad(BEAM_SHADER, 1.0, 4)
	beam.position = _to_world(Vector2(0.0, 2.0), 0.3)
	out.append(beam)
	for shader in [LANCE_SHADER, BURST_SHADER, CHARGE_SHADER]:
		var quad := _fx_quad(shader, 1.0, 5)
		quad.position = _to_world(Vector2(1.0, 2.0), 0.3)
		out.append(quad)
	for smoke in [true, false]:
		var em := _wing_emitter(smoke)
		_root.add_child(em)
		em.position = _to_world(Vector2(0.0, -2.0), 0.3)
		em.emitting = true
		out.append(em)
	_warming = false
	return out


## Where the warm-up's thing `n` stands: a grid over the field, in view.
func _warm_at(n: int) -> Vector3:
	return _to_world(Vector2(_view_x + (float(n % 5) - 2.0) * 1.2, (float(n / 5 % 7) - 3.0) * 1.8), 0.0)


# --- world ----------------------------------------------------------------------------
func _model(model_name: String) -> Node3D:
	if not _scenes.has(model_name):
		_scenes[model_name] = load(MODELS % MODEL_OF.get(model_name, model_name))
	return (_scenes[model_name] as PackedScene).instantiate() as Node3D


func _build_world() -> void:
	_root = Node3D.new()
	_root.name = "RedlineZeroWorld"
	add_to_table(_root)

	var env := WorldEnvironment.new()
	_world_env = env
	env.environment = Environment.new()
	_env = env.environment
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.03, 0.2, 0.45)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.environment.ambient_light_energy = 0.95   # D-726: the models were too dark (0.6)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR   # arcade colours stay saturated (D-040)
	env.environment.glow_enabled = true
	env.environment.glow_intensity = 0.4
	env.environment.glow_bloom = 0.03
	env.environment.glow_hdr_threshold = 1.0
	_root.add_child(env)

	# A high sun from the upper left: every jet drops a shadow on the ground
	# a little down and to the right, which is what gives it height.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-68, 28, 0)
	sun.light_energy = 1.05   # D-726 (0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = CAM_HEIGHT + 30.0
	sun.shadow_blur = 0.6
	sun.shadow_opacity = 0.6
	_root.add_child(sun)

	_cam = Camera3D.new()
	_root.add_child(_cam)
	_cam.look_at_from_position(Vector3(0, CAM_HEIGHT, CAM_Z), Vector3(0, 0, CAM_Z), Vector3(0, 0, -1))
	_set_view(0.0)
	_cam.current = true

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 100)
	ground.mesh = pm
	ground.position = Vector3(0, GROUND_Y, -4.0)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = GROUND_SHADER
	for land in ["desert", "jungle", "forest", "city", "snow", "metro"]:   # D-652, D-770
		_ground_mat.set_shader_parameter("tex_" + land, load(GROUND_TEX % land))
	ground.material_override = _ground_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(ground)
	_ground = ground
	# D-842: the sea (and the jungle's river): the same plane, a hair lower,
	# seen wherever the land's shader leaves a pixel out.
	_sea = MeshInstance3D.new()
	_sea.mesh = pm
	_sea.position = ground.position - Vector3(0, 0.02, 0)
	_sea_mat = ShaderMaterial.new()
	_sea_mat.shader = SEA_SHADER
	_sea.material_override = _sea_mat
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(_sea)

	_props = Node3D.new()
	_root.add_child(_props)
	_prop_rng.seed = 4242
	_prop_d = -14.0   # fill the first screen
	_fx_root = Node3D.new()
	_root.add_child(_fx_root)

	_carrier = _model("carrier")
	_carrier.scale = Vector3.ONE * KG
	_root.add_child(_carrier)
	# D-610: what stands on its lifts.
	var heli := _model("heli")
	var rotor := _rotor()   # blades only, and still
	rotor.get_child(1).queue_free()
	rotor.rotation.y = PI * 0.25   # D-643: the blades as an X
	heli.add_child(rotor)
	heli.rotation.y = 0.5
	_park(heli, LIFT_PORT)
	for at in LIFTS_STARBOARD:
		var spare := _model("player")
		spare.rotation.y = 0.45
		# D-627: exactly the size the hero's jet is, standing on this deck
		# (the carrier's own scale taken out again).
		var on_deck := GROUND_Y + float(DECK_Y["carrier"]) * KG + 0.22
		spare.scale = Vector3.ONE * (((CAM_HEIGHT - on_deck) / CAM_HEIGHT) * 0.82 * PLANE_SIZE / KG)
		_park(spare, at)
		_deck_jets.append(spare)
	_strip = _model("airstrip")
	_strip.scale = Vector3.ONE * KG
	# D-675: the ground round it: gravel at its edges, the runway's overrun at each end.
	var skirt := MeshInstance3D.new()
	var skirt_quad := PlaneMesh.new()
	skirt_quad.size = STRIP_SKIRT
	skirt.mesh = skirt_quad
	var skirt_mat := ShaderMaterial.new()
	skirt_mat.shader = STRIP_SKIRT_SHADER
	skirt_mat.set_shader_parameter("quad", STRIP_SKIRT)
	skirt_mat.render_priority = -2
	skirt.material_override = skirt_mat
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skirt.position = Vector3(-1.39, 0.03, -4.78)   # the slab's middle (the model's)
	_strip.add_child(skirt)
	# D-628: a spare jet half out of each hangar's door, nose to the runway
	# (the hangar hides its tail), and helicopters parked across the runway.
	var on_strip := GROUND_Y + float(DECK_Y["strip"]) * KG + 0.22
	for at in HANGAR_DOORS:
		var spare := _model("player")
		spare.rotation.y = -PI * 0.5
		spare.scale = Vector3.ONE * (((CAM_HEIGHT - on_strip) / CAM_HEIGHT) * 0.82 * PLANE_SIZE / KG)
		_park(spare, at, "strip")
		_strip_jets.append(spare)
	for i in APRON_HELIS.size():
		var parked := _model("heli")
		var blades := _rotor()   # blades only, and still
		blades.get_child(1).queue_free()
		blades.rotation.y = PI * 0.25   # D-643
		parked.add_child(blades)
		parked.rotation.y = 0.35 - 0.6 * i
		_park(parked, APRON_HELIS[i], "strip")
	_strip.visible = false
	_root.add_child(_strip)
	_hit_fx = HitFx.new()
	_hit_fx.ground_y = GROUND_Y
	_hit_fx.landed = _piece_landed
	_hit_fx.name = "HitFx"
	_root.add_child(_hit_fx)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1.0, 0.95, 0.8, 0.15)   # D-676: half as bright
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

	_build_player()
	_mm_shots = _multimesh(Vector2(0.16, 0.8), SHOT_RED, 0.0, 2, 1)   # D-585: blue energy bolts
	_mm_lance = _multimesh(Vector2(0.16, 1.1), LANCE_BLUE, 0.0, 2, 1)   # D-769: the lance's: blue, long
	_mm_home = _missile_multimesh(Vector2(0.2, 0.8))   # D-884; D-907: thin green missiles
	_mm_shots2 = _multimesh(Vector2(0.16, 0.8), P2_SHOT, 0.0, 2, 1)     # D-777: the second player's: green
	_mm_lance2 = _multimesh(Vector2(0.16, 1.1), P2_SHOT, 0.0, 2, 1)
	# D-691: thrown back by a roll: the enemy's own bullets (the fireball, and
	# the bigger flashing shell), their colours changed over.
	# D-695: red, like the jet's own shots (they were the enemy's blue).
	_mm_back = _multimesh(Vector2(0.3, 0.42), SHOT_RED, 1.0, 4, 2)
	(_mm_back.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("invert", 1.0)
	_mm_back_shells = _multimesh(Vector2(0.3, 0.42) * 1.25, SHOT_RED, 1.0, 4, 2)
	(_mm_back_shells.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("flash_dark", Color(0.45, 0.0, 0.02))
	(_mm_back_shells.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("flash", 1.0)
	(_mm_back_shells.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("invert", 1.0)
	_mm_balls = _multimesh(Vector2(0.3, 0.42), BULLET_BLUE, 1.0, 4, 2)   # D-585: small red fireballs
	(_mm_balls.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("flash", 1.0)   # D-856: blue and red in turn, as the shells
	# D-611: shells are the fireball too, a quarter bigger, flashing red, orange and white.
	_mm_shells = _multimesh(Vector2(0.3, 0.42) * 1.25, BULLET_BLUE, 1.0, 4, 2)
	(_mm_shells.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("flash", 1.0)
	# D-789: the enemy's hearts flash white and yellow, to be followed on a small screen.
	for mm in [_mm_balls, _mm_shells]:
		((mm as MultiMesh).mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("core_flash", 1.0)
	_mm_rockets = _multimesh(Vector2(0.2, 0.62), Color(0.8, 0.9, 1.0), 0.0, 2)
	# D-717: the jet's homing missiles are the director's rocket (the desert tank's), in white.
	var rocket := _model("rocket")
	for c in rocket.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var mesh := mi.mesh.duplicate() as Mesh
		var skin := mi.get_active_material(0) as BaseMaterial3D
		if skin != null:
			skin = skin.duplicate()
			skin.albedo_texture = load("res://assets/textures/shmup/rocket_white.png")
			skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mesh.surface_set_material(0, skin)
		_mm_rockets.mesh = mesh
		_rocket_fix = Transform3D(mi.transform.basis.scaled(Vector3.ONE * ROCKET_SIZE), mi.transform.origin * ROCKET_SIZE)
	rocket.free()


## The camera looks at the slice of the field around x (D-551). It doesn't
## move: its frustum slides sideways, so the whole field is one fixed
## picture and what is on the ground stays put while the view pans over it.
func _set_view(x: float) -> void:
	_view_x = x
	# The 16-unit field height at the play plane, shifted up so the field's
	# middle (z = 0) is the middle of the screen, and across to x.
	_cam.set_frustum(16.0 * CAM_NEAR / CAM_HEIGHT, Vector2(x, CAM_Z) * CAM_NEAR / CAM_HEIGHT, CAM_NEAR, 120.0)


func _multimesh(size: Vector2, tint: Color, pulse: float, priority: int, shape: int = 0) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := PlaneMesh.new()
	pm.size = size
	var mat := ShaderMaterial.new()
	mat.shader = BULLET_SHADER
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("pulse", pulse)
	mat.set_shader_parameter("shape", shape)
	mat.render_priority = priority
	pm.material = mat
	mm.mesh = pm
	mm.instance_count = 400
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 20, 80))
	_root.add_child(mmi)
	return mm


## D-907: the Smart gun's shots: thin green missiles, nose along their way (D-885 had round flames).
func _missile_multimesh(size: Vector2) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := PlaneMesh.new()
	pm.size = size
	var mat := ShaderMaterial.new()
	mat.shader = SMART_MISSILE_SHADER
	mat.render_priority = 2
	pm.material = mat
	mm.mesh = pm
	mm.instance_count = 200
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 20, 80))
	_root.add_child(mmi)
	return mm


func _build_player() -> void:
	_player = Node3D.new()
	_root.add_child(_player)
	_mount_jet()
	# The bomb's charge dial: a flat ring round the jet.
	_charge_ring = _ring_quad(2.6, Color(1.0, 0.8, 0.2), 0.86, 0.09, 0.0)
	_charge_mat = _charge_ring.material_override
	_player.add_child(_charge_ring)
	# D-852: the bubble of a barrel roll (on the jet's place, not the jet: it doesn't turn or blink with it).
	_roll_bubble = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = ROLL_BUBBLE_R
	ball.height = ROLL_BUBBLE_R * 2.0
	ball.radial_segments = 32
	ball.rings = 16
	_roll_bubble.mesh = ball
	var bubble_mat := ShaderMaterial.new()
	bubble_mat.shader = ROLL_BUBBLE_SHADER
	bubble_mat.render_priority = 3
	bubble_mat.set_shader_parameter("tint", ROLL_TINTS[mini(_rig, 1)])
	_roll_bubble.material_override = bubble_mat
	_roll_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_roll_bubble.visible = false
	_player.add_child(_roll_bubble)
	for sx in [-Sim.SIDEKICK_X, Sim.SIDEKICK_X]:
		var k := _model("drone_red")   # D-651: the director's quadcopter (they were small jets)
		k.scale = Vector3.ONE * 1.2
		k.position = Vector3(sx, 0, 0.5)
		k.visible = false
		_drone_rotors(k)   # D-670
		_player.add_child(k)
		_kicks.append(k)


## D-769: the jets to fly (the sim's JETS): its model, and its engine nozzles
## (as NOZZLE: half apart, up, astern).
const JET_MODEL := {"eagle": "player", "lance": "lance"}
const JET_NOZZLE := {"eagle": Vector3(0.085, -0.01, 0.54), "lance": Vector3(0.1, 0.0, 0.5)}
const JET_NAMES := {"eagle": "SS_JET_EAGLE", "lance": "SS_JET_LANCE"}
const JET_INFO := {"eagle": "SS_JET_EAGLE_INFO", "lance": "SS_JET_LANCE_INFO"}
## Fixed airframe ratings in the hangar: speed and armour out of five.
const JET_STATS := {"eagle": [3, 4], "lance": [5, 2]}
const LANCE_BLUE := Color(0.25, 0.75, 1.0)   # its shots
const RETICLE_SHADER := preload("res://games/shmup/shaders/reticle.gdshader")   # D-887
var _reticles := {}   # enemy id -> its lock-on reticle
const SMART_MISSILE_SHADER := preload("res://games/shmup/shaders/smart_missile.gdshader")   # D-907
var _jet_kind := "eagle"


## A jet's model, as it stands (the hero's own, or a spare, a wreck...).
func _jet_node(kind: String = "") -> Node3D:
	return _model(JET_MODEL[kind if kind != "" else _jet_kind])


## The jet the player flies: its model, flames, and the fires its wings can
## have. Again when another jet is chosen (D-769).
func _mount_jet() -> void:
	if is_instance_valid(_jet):
		_jet.queue_free()
	_flames.clear()
	_wing_fires.clear()
	_roll_lit = false
	_jet = _jet_node()
	if _rig == 1:
		_tint_jet(_jet)
	_player.add_child(_jet)
	_player_colours = _colours_of(_jet)
	var nz: Vector3 = JET_NOZZLE[_jet_kind]
	for x in [-nz.x, nz.x]:
		var f := _plume(0.05)
		f.position = Vector3(x, nz.y, nz.z)
		_jet.add_child(f)
		_flames.append(f)
	# Fire and smoke from the wings when the shield is nearly gone (D-563):
	# particles (D-564), left behind in the air as the jet moves.
	# D-750: the crash's fire (D-742), thinner: it is only starting.
	for x in [-0.36, 0.36]:
		for smoke in [true, false]:
			var em := _smoke_trail_emitter(0.8, 0.4) if smoke else _flame_emitter(0.8, 0.6)
			em.position = Vector3(x, 0.08 if smoke else 0.1, 0.3)
			_jet.add_child(em)
			_wing_fires.append(em)


## D-769: the chosen jet everywhere it shows: the one flown, and the spare
## ones on the carrier's lifts and at the hangars' doors.
func _apply_jet(kind: String) -> void:
	if kind == _jet_kind:
		return
	_jet_kind = kind
	_mount_jet()
	for list in ([_deck_jets, _strip_jets] if _rig == 0 else []):   # (the spare ones are the first player's kind)
		for i in (list as Array).size():
			var old: Node3D = list[i]
			var spare := _jet_node()
			spare.transform = old.transform
			spare.visible = old.visible
			old.get_parent().add_child(spare)
			old.queue_free()
			list[i] = spare


func _ring_quad(size: float, tint: Color, radius: float, width: float, fill: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	m.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = RING_SHADER
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("width", width)
	mat.set_shader_parameter("fill", fill)
	mat.render_priority = 3
	m.material_override = mat
	m.position.y = 0.25
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


var _tex_colours := {}


func _texture_colours(tex: Texture2D) -> Array:
	if not _tex_colours.has(tex):
		var out: Array = []
		var img := tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			img.resize(4, 4, Image.INTERPOLATE_LANCZOS)
			for i in 16:
				var c := img.get_pixel(i % 4, i / 4)
				c.a = 1.0
				out.append(c)
		_tex_colours[tex] = out
	return _tex_colours[tex]


# --- enemies and pick-ups -----------------------------------------------------------------
## The paints of a model, for the pieces that fly off it (D-553).
func _colours_of(n: Node) -> Array:
	var out: Array = []
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m == null or m.emission_enabled:
				continue
			if m.albedo_texture != null:   # D-572: a painted model: a few colours off its skin
				out.append_array(_texture_colours(m.albedo_texture))
			elif not out.has(m.albedo_color):
				out.append(m.albedo_color)
	return out


## D-581: main rotor blades for the attack helicopter: four blades and the
## faint disc they blur into, on its mast. Named "rotor", so it is spun
## like the placeholder's was.
const ROTOR_AT := Vector3(0.0, 0.27, -0.13)   # the mast's top on the prepared model
const ROTOR_R := 0.95
var _rotor_parts: Array = []


## D-670: the drones' rotors turn: a blurred disc (`rotor.gdshader`) over each
## of the four hubs of the director's quadcopter, turning opposite ways on
## each diagonal as a real one's do.
const ROTOR_SHADER = preload("res://games/shmup/shaders/rotor.gdshader")
const HELI_BOSS_HUB := Vector3(0.0, 0.47, -0.6)   # D-731: the gunship's mast top, on the prepared model
const HELI_BOSS_ROTOR_R := 2.7
const DRONE_HUBS := [Vector3(-0.248, 0.13, -0.146), Vector3(0.248, 0.13, -0.146), Vector3(-0.226, 0.13, 0.204), Vector3(0.226, 0.13, 0.204)]
const DRONE_ROTOR_R := 0.17
var _drone_rotor_parts: Array = []


func _drone_rotors(n: Node3D) -> void:
	if _drone_rotor_parts.is_empty():
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * DRONE_ROTOR_R * 2.0
		_drone_rotor_parts.append(pm)
		for way in [1.0, -1.0]:
			var mat := ShaderMaterial.new()
			mat.shader = ROTOR_SHADER
			mat.set_shader_parameter("speed", 38.0 * way)
			mat.set_shader_parameter("phase", 0.0 if way > 0.0 else 1.1)
			mat.render_priority = 1
			_drone_rotor_parts.append(mat)
	for i in DRONE_HUBS.size():
		var d := MeshInstance3D.new()
		d.mesh = _drone_rotor_parts[0]
		d.material_override = _drone_rotor_parts[1 + (i % 2 if i < 2 else (i + 1) % 2)]
		d.position = DRONE_HUBS[i]
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(d)


func _rotor() -> MeshInstance3D:
	if _rotor_parts.is_empty():
		var blade := BoxMesh.new()
		blade.size = Vector3(ROTOR_R * 2.0, 0.012, 0.075)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.1, 0.1, 0.11)
		dark.roughness = 0.7
		blade.material = dark
		var disc := CylinderMesh.new()
		disc.top_radius = ROTOR_R
		disc.bottom_radius = ROTOR_R
		disc.height = 0.004
		disc.radial_segments = 24
		var blur := StandardMaterial3D.new()
		blur.albedo_color = Color(0.1, 0.1, 0.12, 0.16)
		blur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blur.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		disc.material = blur
		_rotor_parts = [blade, disc]
	var r := MeshInstance3D.new()
	r.name = "rotor"
	r.mesh = _rotor_parts[0]
	r.position = ROTOR_AT
	var cross := MeshInstance3D.new()
	cross.mesh = _rotor_parts[0]
	cross.rotation.y = PI * 0.5
	r.add_child(cross)
	var d := MeshInstance3D.new()
	d.mesh = _rotor_parts[1]
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(d)
	return r


## D-745: which of a boss's TURRETS are the sim's side turrets ([+x, -x]);
## by default the two after the main one.
const SIDE_GUNS := {"heli_boss": [0, 1]}


## D-582: where the director's turret (`turret.glb`, reusable) sits on each
## model that carries it: [place, size]. Its mesh is named "turret", so it
## is aimed like the placeholders' turrets.
const TURRET_CAMO := "res://assets/textures/shmup/turret_desert_camo.png"   # D-697
var _camo_skin: BaseMaterial3D
const TURRETS := {
	"gunboat": [[Vector3(0.0, 0.29, -0.72), 0.62], [Vector3(0.0, 0.33, 1.02), 0.5]],
	"tank": [[Vector3(0.0, 0.34, -0.08), 0.8]],
	# D-651: the wing: its main turret amidships and one out on each wing (the sim's "gun" and "side").
	# D-731: the gunship: a small turret in the ring at each wing tip (the sim's "side"); its nose gun is the model's.
	"heli_boss": [[Vector3(1.59, -0.05, -0.17), 0.62], [Vector3(-1.59, -0.05, -0.17), 0.62]],
	"flying_wing": [[Vector3(0.0, 0.3, -0.1), 1.25], [Vector3(1.9, 0.14, 0.35), 0.85], [Vector3(-1.9, 0.14, 0.35), 0.85]],
	# D-651: the fortress: the main turret on its tower, one in each corner pit (the front two are the sim's "side").
	"mecha_tank": [[Vector3(0.0, 1.1, 0.0), 1.0, "mecha_top"]],   # D-704: the robot, in the base's ring
	"fortress": [[Vector3(0.0, 3.0, 0.0), 1.2], [Vector3(1.26, 1.1, 1.26), 0.85], [Vector3(-1.26, 1.1, 1.26), 0.85],
		[Vector3(1.26, 1.1, -1.26), 0.85], [Vector3(-1.26, 1.1, -1.26), 0.85]],
	# D-672: the hovercraft: the triple turret in its middle ring, a gun in each corner ring (the front two are the sim's "side").
	# (D-673: all of it 25% bigger.)
	# D-775: the flying fortress: the triple turret in the hull's ring nearest us, a gun on each
	# of its four engine pods (the two nearest us are the sim's "side", the far two its "rear").
	"citadel": [[Vector3(0.0, 0.96, 1.0), 1.25, "tri_turret"], [Vector3(2.0, 0.93, 2.0), 1.0], [Vector3(-2.0, 0.93, 2.0), 1.0],
		[Vector3(2.3, 1.05, -0.3), 1.0], [Vector3(-2.3, 1.05, -0.3), 1.0]],
	"hovertank": [[Vector3(0.0, 1.0, 0.0), 1.25, "tri_turret"], [Vector3(0.975, 0.775, 1.84), 1.0], [Vector3(-0.975, 0.775, 1.84), 1.0],
		[Vector3(0.975, 0.775, -1.84), 1.0], [Vector3(-0.975, 0.775, -1.84), 1.0]],
	# D-697: the desert tank: its own main turret in the middle ring, a small turret in desert camouflage in each corner ring.
	# (Measured on the model: the rings are 0.94 up, the middle one's floor 1.05; the hull is not quite the same left and right.)
	"desert_tank": [[Vector3(0.0, 1.05, 0.0), 1.0, "desert_turret"], [Vector3(1.2, 0.94, 1.23), 1.0, "turret_camo"], [Vector3(-1.19, 0.94, 1.23), 1.0, "turret_camo"],
		[Vector3(1.2, 0.94, -1.22), 1.0, "turret_camo"], [Vector3(-1.19, 0.94, -1.22), 1.0, "turret_camo"]],   # D-712: measured again
	# D-613: the stage 1 boss, on its red circles, in the order of the sim's
	# "mounts" (each is aimed on its own): [place, size, model].
	# D-617: the bow turrets stand on raised platforms ([.., the deck's height
	# under it]), the foremost the higher, so each fires aft over what is
	# behind it: the other turret, then the bridge (2.1 high at its front).
	"battleship": [[Vector3(0.0, 2.3, -2.49), 1.4, "tri_turret", 0.79], [Vector3(0.0, 1.75, -1.47), 1.4, "tri_turret", 1.05],
		[Vector3(0.0, 0.73, 2.84), 1.4, "tri_turret"], # D-642: the small ones were half sunk in the superstructure: bigger, and on posts of their own.
		[Vector3(0.76, 1.62, 0.45), 0.85, "turret", 1.2], [Vector3(-0.76, 1.62, 0.45), 0.85, "turret", 1.2]],
}


const ELITE_SKIN := Color(1.0, 0.72, 0.18)    # D-681: over a painted model's skin
## D-772: over the skins of the other kinds: violet aces, dark green heavy
## gunships and tanks, orange stinger drones.
const SKIN_TINT := {"ace": Color(0.78, 0.5, 1.25), "heavy": Color(0.55, 0.85, 0.5), "sting": Color(1.3, 0.75, 0.25)}
const ELITE_PAINT := Color(0.85, 0.6, 0.12)   # ... and for one with no skin


func _spawn_enemy_node(id: int, kind: String) -> void:
	var red := false
	for e in sim.enemies:
		red = red or (e.id == id and e.get("red", false))
	# D-578: a power-up flight of fighters is the director's red bandit.
	var own_red := red and kind == "fighter"
	# D-619: the fast ones (the dive-ins and the flights from the sides) are the director's second bandit.
	var fast := false
	for e in sim.enemies:
		if e.id == id and kind == "fighter":
			fast = float(e.get("dive", 0.0)) > 0.0 or str(e.get("path", "")) == "flank"
	# D-775: an ace (the sim's SKINS) flies the interceptor, a delta of its own.
	var ace := false
	for e in sim.enemies:
		ace = ace or (e.id == id and kind == "fighter" and str(e.get("skin", "")) == "ace")
	var n := _model("interceptor" if ace else ("red_bandit" if own_red else ("bandit2" if fast else kind)))
	if kind == "drone":   # D-658: half the size
		n.scale = Vector3.ONE * 0.5
	_root.add_child(n)
	var guns: Array = []
	for mount in TURRETS.get(kind, []):   # D-582: the director's turret, on its mounts
		var gun_model := str(mount[2]) if (mount as Array).size() > 2 else "turret"
		var gun := _model("turret" if gun_model == "turret_camo" else gun_model)
		if gun_model == "turret_camo":   # D-697: the small turret, in digital desert camouflage
			for c in gun.find_children("*", "MeshInstance3D", true, false):
				var skin := (c as MeshInstance3D).get_active_material(0) as BaseMaterial3D
				if skin != null:
					if _camo_skin == null:
						_camo_skin = skin.duplicate()
						_camo_skin.albedo_texture = load(TURRET_CAMO)
					(c as MeshInstance3D).set_surface_override_material(0, _camo_skin)
		if kind == "flying_wing":   # D-738: its turrets as dark as its hull
			_darken(gun, WING_GUN_SHADE)
		gun.position = mount[0]
		gun.scale = Vector3.ONE * float(mount[1])
		n.add_child(gun)
		guns.append(gun)
		if (mount as Array).size() > 3:   # D-617: on a raised platform
			var deck := float(mount[3])
			var post := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.3 * float(mount[1])
			cm.bottom_radius = 0.36 * float(mount[1])
			cm.height = (mount[0] as Vector3).y - deck
			cm.radial_segments = 10
			var steel := StandardMaterial3D.new()
			steel.albedo_color = Color(0.33, 0.37, 0.42)
			steel.metallic = 0.4
			steel.roughness = 0.55
			cm.material = steel
			post.mesh = cm
			post.position = Vector3((mount[0] as Vector3).x, deck + cm.height * 0.5, (mount[0] as Vector3).z)
			n.add_child(post)
	if kind == "heli":   # D-581: the director's helicopter comes without rotor blades
		n.add_child(_rotor())
	var rec := {"root": n, "kind": kind, "flash": 0.0, "lit": false, "meshes": [], "turrets": [], "rotor": null,
		"colours": _colours_of(n), "sparked": 0.0, "y": 0.0, "guns": guns}
	for c in n.find_children("*", "MeshInstance3D", true, false):
		rec.meshes.append(c)
		var cn := String(c.name)
		if cn.begins_with("turret") or cn.begins_with("desert_turret") or cn.begins_with("mecha_top") or cn.begins_with("tri_turret"):   # D-700: the rocket turret turns too (D-745: and the hovercraft's triple one)
			rec.turrets.append(c)
		elif cn.begins_with("rotor"):
			rec.rotor = c
	# (Added after the meshes are listed: these are not part of the hull, and do not flash when it is hit.)
	if kind == "hovertank":   # D-672: no tracks: its fans blow the snow out from under it
		var spray := MeshInstance3D.new()
		var sq := PlaneMesh.new()
		sq.size = Vector2(9.5, 11.75)
		spray.mesh = sq
		var sm := ShaderMaterial.new()
		sm.shader = SNOW_SPRAY_SHADER
		sm.set_shader_parameter("quad", sq.size)
		spray.material_override = sm
		spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spray.position.y = 0.02
		spray.name = "spray"
		n.add_child(spray)
	if kind == "heli_boss":   # D-731: its rotor, drawn by a shader (the model has none)
		var disc := MeshInstance3D.new()
		var dq := PlaneMesh.new()
		dq.size = Vector2.ONE * HELI_BOSS_ROTOR_R * 2.0
		disc.mesh = dq
		var dm := ShaderMaterial.new()
		dm.shader = ROTOR_SHADER
		dm.set_shader_parameter("speed", 24.0)
		dm.set_shader_parameter("blades", 4.0)
		dm.set_shader_parameter("strength", 1.3)
		dm.render_priority = 1
		disc.material_override = dm
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disc.position = HELI_BOSS_HUB
		disc.name = "disc"
		n.add_child(disc)
	if kind == "drone":   # D-670: its rotors turn
		_drone_rotors(n)
	if kind in ["flying_wing", "raider"]:   # D-738: a stream of hot sparks from each engine (D-747: the raider's too)
		var nz: Vector3 = WING_NOZZLE if kind == "flying_wing" else RAIDER_NOZZLE
		for x in [-nz.x, nz.x]:
			var ex := _exhaust_emitter(1.0 if kind == "flying_wing" else 0.65)
			ex.position = Vector3(x, nz.y, nz.z)
			n.add_child(ex)
			ex.emitting = true
	if kind == "bomber":   # D-804: the same stream from its two jet engines (the model sits tail first: they blow to -Z)
		for x in [-BOMBER_NOZZLE.x, BOMBER_NOZZLE.x]:
			var ex := _exhaust_emitter(0.8)
			ex.position = Vector3(x, BOMBER_NOZZLE.y, BOMBER_NOZZLE.z)
			ex.rotation.y = PI
			n.add_child(ex)
			ex.emitting = true
	if kind == "fighter":   # D-580: enemy jets have plumes too
		for x in [-NOZZLE.x * 0.8, NOZZLE.x * 0.8]:
			var f := _plume(0.04)
			f.position = Vector3(x, NOZZLE.y, 0.0)
			_set_plume(f, NOZZLE.z * 0.8, 0.75)
			n.add_child(f)
	for e in sim.enemies:
		# D-681: the harder kind of an ordinary enemy wears other colours: black and gold.
		var elite: bool = e.id == id and e.get("elite", false)
		# D-772: the other kinds (the sim's SKINS) wear their own colours.
		var skin_of := str(e.get("skin", "")) if e.id == id else ""
		if SKIN_TINT.has(skin_of):
			var st := StandardMaterial3D.new()
			st.albedo_color = (SKIN_TINT[skin_of] as Color).darkened(0.35)
			st.roughness = 0.5
			for c in rec.meshes:
				if String(c.name).begins_with("rotor") or String(c.get_parent().name).begins_with("rotor"):
					continue
				var sk := (c as MeshInstance3D).get_active_material(0) as BaseMaterial3D
				if sk != null and sk.albedo_texture != null:
					sk = sk.duplicate()
					sk.albedo_color = SKIN_TINT[skin_of]
					(c as MeshInstance3D).set_surface_override_material(0, sk)
				else:
					(c as MeshInstance3D).set_surface_override_material(0, st)
			rec.colours = [st.albedo_color, (SKIN_TINT[skin_of] as Color).darkened(0.7)]
		if (e.id == id and e.get("red", false) and not own_red) or elite:   # other power-up flights are tinted red
			var tint := StandardMaterial3D.new()
			tint.albedo_color = ELITE_PAINT if elite else Color(0.9, 0.16, 0.12)
			tint.roughness = 0.5
			for c in rec.meshes:
				# D-702: not its rotor: the see-through disc of the blades came out a solid gold plate.
				if String(c.name).begins_with("rotor") or String(c.get_parent().name).begins_with("rotor"):
					continue
				var skin := (c as MeshInstance3D).get_active_material(0) as BaseMaterial3D
				if skin != null and skin.albedo_texture != null:   # D-572: a painted model keeps its skin, tinted
					skin = skin.duplicate()
					skin.albedo_color = ELITE_SKIN if elite else Color(1.0, 0.3, 0.25)
					(c as MeshInstance3D).set_surface_override_material(0, skin)
				else:
					(c as MeshInstance3D).set_surface_override_material(0, tint)
			rec.colours = [tint.albedo_color, Color(0.15, 0.12, 0.05) if elite else Color(0.5, 0.1, 0.08)]
	_enemy_nodes[id] = rec


## D-603: an explosion: one of the cuts of the director's recording, at a
## random pitch, so no two sound alike in length or in tone.
const BOOM_DB := -2.82   # D-803 (D-802: -1.41): twice 15 % quieter, 0.72 of the amplitude


func _boom(big: bool) -> void:
	var snd := _sfx("ss_boom_big_%d" % randi_range(1, BIG_BOOMS) if big else "ss_boom_%d" % randi_range(1, BOOMS))
	if snd != null:
		snd.pitch_scale = randf_range(0.7, 0.95) if big else randf_range(0.85, 1.3)
		snd.volume_db = BOOM_DB


## D-604: the bomb goes off: the director's sprite sheet (a ring of energy
## opening out), a shock wave that bends the picture as it runs out, two
## rings of light, and the sound, which starts as the blast starts to grow.
func _bomb_blast(at2: Vector2) -> void:
	_sfx("ss_bomb")
	_shake = 0.7
	_flash_a = 0.6   # D-609: the screen flashes (D-694: less, and redder: the white flash washed the blast out)
	# D-606: all of it is under the jet, which is high above: these are depth
	# tested (the other effects are not) and drawn before the jet's flames.
	var at := _to_world(at2, 0.2)
	var shock := _fx_quad(SHOCK_SHADER, 44.0, 0)
	shock.position = at - Vector3(0.0, 0.05, 0.0)
	_fx.append({"node": shock, "mat": shock.material_override, "t": 0.0, "life": 1.1, "kind": "shock"})
	var blast := _fx_quad(BLAST_SHADER, 30.0, 0)
	(blast.material_override as ShaderMaterial).set_shader_parameter("sheet", load(BLAST_SHEET))
	blast.position = at
	blast.rotation.y = randf() * TAU
	_fx.append({"node": blast, "mat": blast.material_override, "t": 0.0, "life": 1.25, "kind": "blast"})
	_ring(at, 26.0, 0.8, Color(1.0, 0.55, 0.4), true)   # D-684: red (they were blue)
	_ring(at, 16.0, 0.6, Color(1.0, 0.25, 0.15), true)


const IMPACT_SHADER = preload("res://games/shmup/shaders/shot_impact.gdshader")   # D-708
const IMPACT_SIZE := 2.8
const IMPACT_LIFE := 0.3


func _fx_quad(shader: Shader, size: float, priority: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	m.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_root.add_child(m)
	return m


## D-604: the bomb itself, from the jet (high up) down to where it goes off.
const PICKUP_SIZE := 0.94   # D-625: the pick-ups, a quarter smaller (was 1.25)
const GLOW_SHADER = preload("res://games/shmup/shaders/bomb_glow.gdshader")   # D-619
const ROLL_BUBBLE_SHADER = preload("res://games/shmup/shaders/roll_bubble.gdshader")
const ROLL_BUBBLE_R := 0.92              # D-852
const ROLL_SHADER = preload("res://games/shmup/shaders/roll_lightning.gdshader")   # D-645
var _roll_mat: ShaderMaterial
var _roll_lit := false
var _bomb_node: Node3D
var _bomb_from := Vector3.ZERO
var _bomb_up_was := 0.0
var _bomb_side := 0.0          # D-614: which way it swings out as it climbs
const BOMB_SWING := 3.2        # how far (field units)


func _animate_bomb(delta: float) -> void:
	var el := sim.bomb_elapsed()
	var falling := sim.bomb_t > 0.0 and el >= Sim.BOMB_CLIMB and el < Sim.BOMB_CLIMB + Sim.BOMB_FALL
	if not falling:
		if is_instance_valid(_bomb_node):
			_bomb_node.visible = false
		return
	if not is_instance_valid(_bomb_node):
		_bomb_node = _model("bomb")   # D-619: the director's bomb, glowing blue
		_bomb_node.scale = Vector3.ONE * 0.9
		_paint_red(_bomb_node)
		_glow_blue(_bomb_node, 1.1, BOMB_GLOW)   # D-688: red
		_bomb_node.visible = false
		_root.add_child(_bomb_node)
	if not _bomb_node.visible:
		_bomb_node.visible = true
		_bomb_from = _player.position
		_bomb_node.position = _bomb_from
	var k := (el - Sim.BOMB_CLIMB) / Sim.BOMB_FALL
	var to := _to_world(sim.bomb_at, 0.2)
	var was := _bomb_node.position
	# It goes on ahead as it leaves the jet, and falls faster all the way.
	var flat := _bomb_from.lerp(to, k)
	_bomb_node.position = Vector3(flat.x, lerpf(_bomb_from.y, to.y, k * k), flat.z)
	var vel := _bomb_node.position - was
	if vel.length() > 0.001 and delta > 0.0:   # it points the way it falls
		_bomb_node.quaternion = Quaternion(Vector3.FORWARD, vel.normalized())


## D-908, D-910: the lance's beam (its bomb), one for each player: a wide
## column up the screen with the jet in its foot. It opens fast and closes thin.
var _lance_nodes: Array = []
var _lance_sound: AudioStreamPlayer
var _lance_hit: MeshInstance3D   # D-910: the flare where it meets a boss
var _lance_sparks: CPUParticles3D   # D-911: and what flies off it
const LANCE_W := 1.6      # its half width, ragged edge and all (what burns is the sim's LANCE_HALF)
const LANCE_BACK := 2.4   # how far its picture goes on behind the jet


func _animate_lances() -> void:
	var burning := false
	if is_instance_valid(_lance_hit):
		_lance_hit.visible = false
		_lance_sparks.emitting = false
	for i in sim.pilots.size():
		var pl = sim.pilots[i]
		while _lance_nodes.size() <= i:
			_lance_nodes.append(null)
		var on: bool = pl.lance_t > 0.0 and pl.alive
		if not is_instance_valid(_lance_nodes[i]):
			if not on:
				continue
			_lance_nodes[i] = _fx_quad(LANCE_SHADER, 1.0, 5)
			_beam_colours(_lance_nodes[i], BEAM_GREEN if i == 1 else BEAM_BLUE)
		var n: MeshInstance3D = _lance_nodes[i]
		n.visible = on
		if not on:
			continue
		burning = true
		if pl.lance_t > 0.4 and not (is_instance_valid(_lance_sound) and _lance_sound.playing):
			_lance_sound = _sfx("ss_beam")   # (it is shorter than the beam)
		var from := _to_world(Vector2(pl.player_x, pl.player_y), 0.4)
		var top := _to_world(Vector2(pl.player_x, -Sim.HALF_H - 2.0), 0.4)
		var size := Vector2(LANCE_W * 2.9, from.z - top.z + LANCE_BACK)
		var pm := n.mesh as PlaneMesh
		pm.size = size
		pm.subdivide_depth = 48   # (its shader moves its points)
		var mat := n.material_override as ShaderMaterial
		mat.set_shader_parameter("size", size)
		mat.set_shader_parameter("start", LANCE_BACK)
		mat.set_shader_parameter("power", 1.0)
		var open := smoothstep(0.0, 0.14, Sim.LANCE_TIME - pl.lance_t) * smoothstep(0.0, 0.25, pl.lance_t)
		mat.set_shader_parameter("half_w", LANCE_W * open * (1.0 + 0.025 * sin(sim.time * 55.0)))
		n.rotation.y = PI   # the picture runs down the screen: this one goes up it
		n.position = from + Vector3(0.0, 0.0, LANCE_BACK - size.y * 0.5)
		for b in sim.bosses:
			if b.entering or absf(float(b.pos.x) - pl.player_x) > Sim.LANCE_HALF + float(b.half.x):
				continue
			if not is_instance_valid(_lance_hit):
				_lance_hit = _fx_quad(BURST_SHADER, 9.0, 6)
				(_lance_hit.material_override as ShaderMaterial).set_shader_parameter("lean", 0.0)
				_lance_sparks = _muzzle_sparks()
				_lance_sparks.amount = 160
				_lance_sparks.lifetime = 0.5
				_lance_sparks.initial_velocity_max = 17.0
				_lance_sparks.emission_sphere_radius = 0.9
			_spark_colours(_lance_sparks, (BEAM_GREEN if i == 1 else BEAM_BLUE)[1])
			_beam_colours(_lance_hit, BEAM_GREEN if i == 1 else BEAM_BLUE)
			_lance_hit.visible = true
			_lance_hit.scale = Vector3.ONE * maxf(open, 0.01)
			_lance_hit.position = _to_world(Vector2(pl.player_x, float(b.pos.y) + float(b.half.y) * 0.3), 0.5)
			_lance_sparks.position = _lance_hit.position   # (they fly back towards the jet, and out)
			_lance_sparks.emitting = true
			if randf() < 0.25:
				_hit_fx.smoke_at(_lance_hit.position + Vector3(randf_range(-1.2, 1.2), 0.0, randf_range(-0.4, 0.8)), 1, Color(0.3, 0.32, 0.36, 0.45), 0.8, 1.2)
		_shake = maxf(_shake, 0.12)
	if not burning and _lance_sound != null:
		if is_instance_valid(_lance_sound) and _lance_sound.playing and _lance_sound.stream == Audio._sounds.get("ss_beam"):
			_lance_sound.stop()
		_lance_sound = null


## D-609, D-910: a boss's beam. While it charges, orbs of light are drawn in to
## the tip of its gun from all round, a ball swells there, and a thin line
## blinks where the beam will be; then the beam burns down the screen from the
## gun, out of a flare (D-911).
var _beam_node: MeshInstance3D
var _beam_burst: MeshInstance3D
var _beam_charge: MeshInstance3D
var _beam_sparks: CPUParticles3D   # D-757: sparks bursting from the muzzle while it fires
var _beam_blue := false
var _charge_from := 0.0  # how long this charge takes, s (shorter as the boss rages)
const BEAM_W := 4.0      # D-739: the beam's picture, across (what hurts is the sim's BEAM_HALF)
const BEAM_BACK := 1.4   # and how far it starts behind the gun
const BURST_SIZE := 5.4
const CHARGE_SIZE := 8.0
## D-910: the beams' colours: [outer edge, inside it, next to the white].
const BEAM_RED := [Color(0.85, 0.08, 0.04), Color(1.0, 0.45, 0.12), Color(1.0, 0.92, 0.6)]
const BEAM_BLUE := [Color(0.08, 0.3, 0.95), Color(0.2, 0.68, 1.0), Color(0.68, 0.97, 1.0)]
const BEAM_GREEN := [Color(0.02, 0.5, 0.18), Color(0.2, 0.92, 0.35), Color(0.78, 1.0, 0.72)]
const MIX_EDGE_AHEAD := 20.0   # D-857: world units up the route a mixed stage's second land starts, when it is called
const BEAM_REACH := 30.0 # D-751: how long a beam at an angle is drawn (past any edge)
var _beam_sound: AudioStreamPlayer
var _flash: ColorRect      # D-609: the bomb's flash, over the whole TABLE
var _flash_a := 0.0


func _animate_beam(_delta: float) -> void:
	_animate_lances()
	var b: Dictionary = sim.beam_boss()   # D-857: one beam at a time, of either boss
	var mode := 0 if b.is_empty() else int(b.get("beam", 0))
	if mode == 0:
		_charge_from = 0.0
		if is_instance_valid(_beam_node) and (_beam_node.visible or _beam_charge.visible):
			_beam_node.visible = false
			_beam_burst.visible = false
			_beam_charge.visible = false
			_beam_sparks.emitting = false
			if b.is_empty() and is_instance_valid(_beam_sound) and _beam_sound.playing \
					and _beam_sound.stream in [Audio._sounds.get("ss_beam"), Audio._sounds.get("ss_boss_charge")]:
				_beam_sound.stop()   # the boss went down in the middle of it
		return
	# D-704, D-741, D-758: the robot's, the wing's and the hovercraft's are blue, the others' red.
	var blue: bool = b.kind in ["mecha_tank", "flying_wing", "hovertank"]
	if not is_instance_valid(_beam_node):
		_beam_node = _fx_quad(BEAM_SHADER, 1.0, 4)
		_beam_burst = _fx_quad(BURST_SHADER, BURST_SIZE, 5)
		_beam_charge = _fx_quad(CHARGE_SHADER, CHARGE_SIZE, 5)
		(_beam_charge.material_override as ShaderMaterial).set_shader_parameter("span", CHARGE_SIZE)
		# D-757: sparks from the muzzle, along the beam and out to the sides.
		_beam_sparks = _muzzle_sparks()
		_tint_beam(blue)
	if blue != _beam_blue:
		_tint_beam(blue)
	var mouth := sim.boss_mouth()
	var at := _to_world(mouth, 0.15)
	# D-751: along the beam's way (the robot's follows the jet), out past the edge of the field.
	var bdir := sim.beam_dir()
	var reach := (Sim.HALF_H + 1.5 - mouth.y) if bdir.y > 0.999 else BEAM_REACH
	var far := _to_world(mouth + bdir * reach, 0.15)
	var firing := mode == 2
	_beam_node.visible = true
	# D-739: the quad starts BEAM_BACK behind the gun and is wide enough for
	# what winds round the core; the shader works in field units.
	var way := (far - at).normalized()
	var top := at - way * BEAM_BACK
	var length := top.distance_to(far)
	_beam_node.position = (top + far) * 0.5
	_beam_node.rotation.y = atan2(way.x, way.z)   # (its quad's +Z along the beam)
	_beam_node.scale = Vector3(BEAM_W, 1.0, length)
	var bm := _beam_node.material_override as ShaderMaterial
	bm.set_shader_parameter("power", 1.0 if firing else 0.0)
	bm.set_shader_parameter("size", Vector2(BEAM_W, length))
	bm.set_shader_parameter("start", BEAM_BACK)
	_beam_burst.visible = firing
	_beam_burst.position = at
	_beam_burst.rotation.y = _beam_node.rotation.y
	_beam_charge.visible = not firing
	_beam_charge.position = at
	if firing:
		_charge_from = 0.0
	else:
		if _charge_from == 0.0:
			(_beam_charge.material_override as ShaderMaterial).set_shader_parameter("seed", float(randi() % 90))
		_charge_from = maxf(_charge_from, float(b.beam_t))
		(_beam_charge.material_override as ShaderMaterial).set_shader_parameter("lasts", maxf(_charge_from, 0.01))
		(_beam_charge.material_override as ShaderMaterial).set_shader_parameter("charge", clampf(1.0 - float(b.beam_t) / maxf(_charge_from, 0.01), 0.0, 1.0))
	_beam_sparks.position = at
	_beam_sparks.rotation.y = _beam_node.rotation.y
	_beam_sparks.emitting = firing
	if firing:
		_shake = maxf(_shake, 0.12)
		# D-744: a beam longer than its sound (the wing's) plays it again.
		if not (is_instance_valid(_beam_sound) and _beam_sound.playing):
			_beam_sound = _sfx("ss_beam")


func _tint_beam(blue: bool) -> void:
	_beam_blue = blue
	var colours: Array = BEAM_BLUE if blue else BEAM_RED
	for n in [_beam_node, _beam_burst, _beam_charge]:
		_beam_colours(n, colours)
	_spark_colours(_beam_sparks, colours[1])


## Sparks bursting down the screen and out to the sides.
func _muzzle_sparks() -> CPUParticles3D:
	var em := _wing_emitter(false)
	em.emitting = false
	em.amount = 110
	em.lifetime = 0.35
	em.lifetime_randomness = 0.5
	em.direction = Vector3(0.0, 0.0, 1.0)
	em.spread = 80.0
	em.initial_velocity_min = 5.0
	em.initial_velocity_max = 12.0
	em.damping_min = 8.0
	em.damping_max = 14.0
	em.scale_amount_min = 0.2
	em.scale_amount_max = 0.45
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = 0.2
	_fx_root.add_child(em)
	return em


func _spark_colours(em: CPUParticles3D, c: Color) -> void:
	if em.has_meta("tint") and em.get_meta("tint") == c:
		return
	em.set_meta("tint", c)
	var ramp := Gradient.new()   # (over 1: they glow)
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray([Color(2.0, 2.0, 1.9), Color(c.r * 2.0, c.g * 2.0, c.b * 2.0), Color(c.r, c.g, c.b, 0.0)])
	em.color_ramp = ramp


func _beam_colours(n: MeshInstance3D, colours: Array) -> void:
	var mat := n.material_override as ShaderMaterial
	mat.set_shader_parameter("tint", colours[0])
	mat.set_shader_parameter("body_tint", colours[1])
	mat.set_shader_parameter("pale_tint", colours[2])


## D-602: a flight diving in is heard coming: the jet recording, lower than
## a jet going down (D-601), once for the flight, a little different each time.
var _dive_snd_at := -10.0


func _dive_sound(id: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _dive_snd_at < 1.5:
		return
	for e in sim.enemies:
		if e.id == id and e.entering and not e.boss:
			_dive_snd_at = now
			var snd := _sfx("ss_dive")
			if snd != null:
				snd.pitch_scale = randf_range(0.64, 0.74)


## D-610: stands a model on the carrier's deck at `at` (the carrier's own
## units), its lowest point on the deck.
var _deck_jets: Array = []
var _strip_jets: Array = []   # D-628


func _park(n: Node3D, at: Vector3, zone: String = "carrier") -> void:
	var low := 0.0
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh != null and mi.name != "rotor" and mi.get_parent().name != "rotor":
			low = minf(low, (mi.transform * mi.mesh.get_aabb()).position.y)
	n.position = Vector3(at.x, float(DECK_Y[zone]) - low * n.scale.y, at.z)
	(_carrier if zone == "carrier" else _strip).add_child(n)


func _free_enemy_node(id: int) -> void:
	if _enemy_nodes.has(id):
		(_enemy_nodes[id].root as Node3D).queue_free()
		_enemy_nodes.erase(id)


## D-887: a reticle round each enemy a Smart shot is chasing.
func _update_reticles() -> void:
	var live := {}
	for e in sim.enemies:
		if not sim.chased.has(e.id) or not _enemy_nodes.has(e.id):
			continue
		live[e.id] = true
		var r: MeshInstance3D = _reticles.get(e.id)
		if r == null:
			r = MeshInstance3D.new()
			r.mesh = PlaneMesh.new()
			var mat := ShaderMaterial.new()
			mat.shader = RETICLE_SHADER
			mat.render_priority = 4
			r.material_override = mat
			r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_root.add_child(r)
			_reticles[e.id] = r
		var half: Vector2 = e.half
		var sz := maxf(half.x, half.y) * 2.0 + 0.5
		(r.mesh as PlaneMesh).size = Vector2(sz, sz)
		# At the enemy's own height, so the camera's perspective can't shift it off the hull.
		var ry := float(_enemy_nodes[e.id].y) + 0.05
		sz *= (CAM_HEIGHT - ry) / CAM_HEIGHT
		(r.mesh as PlaneMesh).size = Vector2(sz, sz)
		r.position = _to_world(e.pos, ry)
		r.rotation.y = Time.get_ticks_msec() / 1000.0 * 2.5
	for id in _reticles.keys():
		if not live.has(id):
			(_reticles[id] as Node3D).queue_free()
			_reticles.erase(id)


func _animate_enemies(delta: float) -> void:
	_update_reticles()
	for e in sim.enemies:
		if not _enemy_nodes.has(e.id):
			continue
		var rec: Dictionary = _enemy_nodes[e.id]
		var n: Node3D = rec.root
		var ground: bool = e.ground
		var y := GROUND_Y + 0.03 if ground else (-0.5 if e.kind == "bomber" else 0.0)
		if e.kind == "roof":   # D-789: on its building's roof
			y = GROUND_Y + float(e.roof_h) + 0.02
		rec.y = y
		rec.sparked = maxf(0.0, float(rec.sparked) - delta)
		var size := (CAM_HEIGHT - y) / CAM_HEIGHT
		if e.kind == "roof":
			size *= ROOF_GUN_SIZE
		if e.kind == "fighter":   # D-627
			size *= PLANE_SIZE
		elif e.kind == "bomber":
			size *= PLANE_SIZE * BOMBER_SIZE
		size *= float(e.get("size", 1.0))   # D-869: a boss of a pair, smaller
		# D-583: diving in from above: it starts over the camera and comes down
		# past it (so it really is close and big), nose down.
		var dive := clampf(float(e.get("dive", 0.0)) / Sim.DIVE_TIME, 0.0, 1.4) if e.entering and not e.boss else 0.0
		if dive > 0.0 and e.kind == "bomber":   # D-728: from high up, in its short dive
			dive = BOMBER_HIGH * float(e.dive) / Sim.BOMBER_DIVE
		elif dive > 0.0 and e.kind == "raider":   # D-736: high, from just under the bottom edge
			dive = 0.72 * float(e.dive) / Sim.RAIDER_DIVE
		y += DIVE_FROM * pow(dive, 1.6)
		n.position = _to_world(e.pos, y)
		n.scale = Vector3.ONE * size
		# (D-734: the bomber's model sits tail first, so its nose goes down the other way.)
		n.rotation.x = (0.75 if e.kind == "bomber" else -0.75) * minf(dive * 1.6, 1.0)
		var heading: float = -PI * 0.5 if rec.kind in UP_SCREEN else float(e.heading)
		if rec.kind == "bomber":   # D-735: its model sits tail first (D-689); the sim's heading is its way
			heading += PI
		# D-678: a boss on the ground steers: its nose follows its way over the
		# ground (its sway across, the scroll along), not straight up the screen.
		if e.boss and ground:   # (D-703: the sim's, so its shots leave from where its turrets are)
			heading += float(e.get("steer", 0.0))
		var yaw := -heading - PI * 0.5
		n.rotation.y = yaw
		if e.has("bank"):   # D-733: the gunship leans into its side-slips
			n.rotation.z = -float(e.bank) * 0.5
		if e.kind == "bomber":   # D-735: a gentle lean into its U-turn (the other sign: tail-first model)
			n.rotation.z = lerp_angle(n.rotation.z, clampf(float(e.get("turn", 0.0)) * 0.4, -0.4, 0.4), minf(1.0, delta * 3.0))
		if e.kind == "flying_wing":   # D-738: it banks into its sway, as the jets do
			var vx := (float(e.pos.x) - float(rec.get("last_x", e.pos.x))) / maxf(delta, 0.0001)
			rec.last_x = float(e.pos.x)
			n.rotation.z = lerp_angle(n.rotation.z, clampf(-vx / WING_BANK_SPEED, -1.0, 1.0) * WING_BANK, minf(1.0, delta * 4.0))
		if e.kind == "fighter":   # D-580: it banks as hard as it turns, wings near upright in a hard turn
			n.rotation.z = lerp_angle(n.rotation.z, clampf(-float(e.get("turn", 0.0)) * 0.32, -1.3, 1.3), minf(1.0, delta * 9.0))
		if e.has("aims") and (rec.guns as Array).size() == (e.aims as Array).size():
			for i in (rec.guns as Array).size():   # D-613: each turret on its own aim
				(rec.guns[i] as Node3D).rotation.y = (-float(e.aims[i]) - PI * 0.5) - yaw
		else:
			for t in rec.turrets:
				(t as Node3D).rotation.y = (-float(e.aim) - PI * 0.5) - yaw
		if e.has("side_aims") and not e.has("aims"):
			# D-745: the side turrets point where the sim has them (where they fire;
			# D-740: the wing's spinning for its spiral); any other but the main one
			# (the fortress's and the hovercraft's rear corners) watches the jet.
			var sides: Array = SIDE_GUNS.get(rec.kind, [1, 2])
			var guns: Array = rec.guns
			for gi in guns.size():
				var a: float
				if gi in sides:
					a = float(e.side_aims[sides.find(gi)])
				elif (gi == 3 or gi == 4) and e.get("rear", Vector2.ZERO) != Vector2.ZERO:   # D-764: the rear guns fire: where the sim aims them
					a = float(e.rear_aims[gi - 3])
				elif gi == 0 and not SIDE_GUNS.has(rec.kind):
					continue   # the main one: e.aim, above
				else:
					var g := (guns[gi] as Node3D).global_position
					a = atan2(_player.global_position.z - g.z, _player.global_position.x - g.x)
				for t in rec.turrets:
					if (guns[gi] as Node).is_ancestor_of(t):
						(t as Node3D).rotation.y = (-a - PI * 0.5) - yaw
		if rec.rotor != null:
			(rec.rotor as Node3D).rotation.y += delta * 30.0
		if rec.kind == "rocket":   # D-698: its trail of smoke
			var tail := n.position - Vector3(cos(heading), 0.0, sin(heading)) * 0.42
			for i in _hit_fx.owed("rk%d" % int(e.id), 45.0, delta):
				_hit_fx.puff(tail, Vector3.ZERO, Color(0.88, 0.86, 0.82, 0.5), 0.26, Vector2(0.8, 2.0), 0.55, 0.0, 0.0)
		if TRACK_WIDTH.has(rec.kind):   # D-671
			_lay_track(rec, n.position, float(TRACK_WIDTH[rec.kind]))
		rec.flash = maxf(0.0, float(rec.flash) - delta)
		var lit: bool = rec.flash > 0.0
		if lit != rec.lit:
			rec.lit = lit
			for c in rec.meshes:
				(c as MeshInstance3D).material_overlay = _flash_mat if lit else null


## D-671: what drives on the ground leaves tracks in the sand: a strip
## (`track.gdshader`) laid behind it each time it has gone TRACK_STEP over
## the ground. They lie on `_props`, so they slide away with the scenery
## and are cleared with it. The width is the hull's, track to track.
const TRACK_SHADER = preload("res://games/shmup/shaders/track.gdshader")
const TRACK_WIDTH := {"tank": 0.62, "fortress": 4.3, "desert_tank": 3.85, "mecha_tank": 3.0}   # D-678: the fortress's wider (3.5), each band too
const TRACK_STEP := 0.3
var _track_parts: Array = []


func _lay_track(rec: Dictionary, at: Vector3, width: float) -> void:
	var here := Vector3(at.x, GROUND_Y + 0.015, at.z - _props.position.z)
	if not rec.has("track_at"):
		rec["track_at"] = here
		return
	var from: Vector3 = rec.track_at
	var step := here - from
	if step.length() < TRACK_STEP:
		return
	rec["track_at"] = here
	var d := _scroll_w - at.z
	if (_terr_b if d >= _edge_d else _terr_a) != "desert":
		return
	if _track_parts.is_empty():
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE
		_track_parts.append(pm)
	if not rec.has("track_mat"):
		var mat := ShaderMaterial.new()
		mat.shader = TRACK_SHADER
		mat.set_shader_parameter("tread", 0.2 if width < 1.0 else 0.24)
		mat.render_priority = -1
		rec["track_mat"] = mat
	var strip := MeshInstance3D.new()
	strip.mesh = _track_parts[0]
	strip.material_override = rec.track_mat
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.position = (from + here) * 0.5
	strip.rotation.y = atan2(step.x, step.z)
	strip.scale = Vector3(width, 1.0, step.length() + 0.02)
	_props.add_child(strip)


const CAPSULE_SKINS := {"H": "res://assets/textures/shmup/capsule_h.png", "K": "res://assets/textures/shmup/capsule_k.png",
	"S": "res://assets/textures/shmup/capsule_s.png",   # D-884: the shield, a light blue one
	"B": "res://assets/textures/shmup/capsule_b.png"}   # D-715 (scripts/tools/make_capsule_hues.py)
var _capsule_mats := {}


func _spawn_pickup_node(id: int, kind: String) -> void:
	var n: Node3D
	if kind == "M":
		n = _model("medal")
		n.scale = Vector3.ONE * 0.98   # D-625: a quarter smaller (was 1.3)
	elif kind in Sim.GUNS:   # D-622: the director's spheres, their letter on them; D-884: red, blue, green
		n = _model("shieldup" if kind == "D" else "powerup")
		n.scale = Vector3.ONE * PICKUP_SIZE * 0.9   # D-626: P and S a tenth smaller again
		# D-647: the letter is on the sphere's far shoulder, turned away from
		# the eye: the sphere leans back so the letter faces up.
		n.rotation.x = PICKUP_LEAN
		if kind == "G":   # D-884: the red sphere's texture, its hue turned (scripts/tools/make_sphere_hues.py)
			if not _capsule_mats.has(kind):
				var gskin: BaseMaterial3D = null
				for c in n.find_children("*", "MeshInstance3D", true, false):
					gskin = (c as MeshInstance3D).get_active_material(0) as BaseMaterial3D
				if gskin != null:
					gskin = gskin.duplicate()
					gskin.albedo_texture = load("res://assets/textures/shmup/sphere_g.png")
				_capsule_mats[kind] = gskin
			if _capsule_mats[kind] != null:
				for c in n.find_children("*", "MeshInstance3D", true, false):
					(c as MeshInstance3D).set_surface_override_material(0, _capsule_mats[kind])
		_flat_lit(n)
	elif kind == "L":   # D-629: the director's toy jet: a 1UP
		n = _model("toy_jet")
		n.scale = Vector3.ONE * PICKUP_SIZE
	elif CAPSULE_SKINS.has(kind):
		# D-715: the missiles', the drones' and the bomb's pick-ups are the director's
		# plain capsule, its texture's hue turned to the pick-up's colour (they were
		# three detailed models, too fine to tell apart at this size).
		n = _model("item_capsule")
		n.scale = Vector3.ONE * PICKUP_SIZE
		if not _capsule_mats.has(kind):
			var skin: BaseMaterial3D = null
			for c in n.find_children("*", "MeshInstance3D", true, false):
				skin = (c as MeshInstance3D).get_active_material(0) as BaseMaterial3D
			if skin != null:
				skin = skin.duplicate()
				skin.albedo_texture = load(CAPSULE_SKINS[kind])
			_capsule_mats[kind] = skin
		if _capsule_mats[kind] != null:
			for c in n.find_children("*", "MeshInstance3D", true, false):
				(c as MeshInstance3D).set_surface_override_material(0, _capsule_mats[kind])
		_flat_lit(n)
	else:
		n = _model("capsule")
		var col: Color = PU_COLOURS.get(kind, Color.WHITE)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.6
		mat.metallic = 0.4
		mat.roughness = 0.3
		for c in n.find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).material_override = mat
		var l := Label3D.new()   # the letter on top, flat towards the camera
		l.text = kind
		l.font = load("res://assets/fonts/pinpixel.ttf")
		l.font_size = 48
		l.pixel_size = 0.0085
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		l.outline_size = 12
		l.outline_modulate = Color(0, 0, 0, 0.85)
		l.no_depth_test = true
		l.render_priority = 5
		l.rotation.x = -PI * 0.5
		l.position.y = 0.2
		l.set_meta("letter", true)
		n.add_child(l)
		n.scale = Vector3.ONE * PICKUP_SIZE
	_root.add_child(n)
	_pickup_nodes[id] = n
	# D-679: its name under it, in its colour, edged white; it goes where the icon goes.
	if PU_NAMES.has(kind) and id >= 0:
		var tag := Label3D.new()
		tag.text = tr(PU_NAMES[kind])
		tag.font = load("res://assets/fonts/pinpixel.ttf")
		tag.font_size = 36
		tag.pixel_size = 0.0075
		tag.no_depth_test = true
		tag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		tag.modulate = Color.BLACK if kind == "L" else PU_COLOURS.get(kind, Color.WHITE)   # D-688: the 1UP's is black
		tag.outline_size = 10
		tag.outline_modulate = Color.WHITE
		tag.render_priority = 5
		tag.rotation.x = -PI * 0.5
		_root.add_child(tag)
		_pickup_tags[id] = tag


const BOMB_GLOW := Color(1.0, 0.04, 0.02)   # D-688, D-692: a deep red (a lighter one over the grey metal came out salmon)
const BOMB_PAINT := Color(1.0, 0.2, 0.17)   # D-692: over the bomb's own colours


## D-692: the bomb's metal is light grey: under a red glow it was pink. Its
## own colours are turned red as well.
func _paint_red(n: Node3D) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as BaseMaterial3D
			if mat != null:
				var red := mat.duplicate() as BaseMaterial3D
				red.albedo_color = BOMB_PAINT
				mi.set_surface_override_material(i, red)
const PICKUP_TAG_DROP := 0.62   # D-679: how far under the icon its name is
var _pickup_tags := {}


## D-619: lays the blue glow over every mesh of `n`.
func _glow_blue(n: Node3D, power: float = 1.0, tint: Color = Color(0.25, 0.7, 1.0)) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = GLOW_SHADER
	mat.set_shader_parameter("power", power)
	mat.set_shader_parameter("tint", tint)
	for c in n.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_overlay = mat


## D-648: a pick-up with a letter is drawn in its own colours only (no light,
## no shine): the scene's highlights washed the letter out.
func _flat_lit(n: Node3D) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as BaseMaterial3D
			if mat != null:
				var flat := mat.duplicate() as BaseMaterial3D
				flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mi.set_surface_override_material(i, flat)


func _free_pickup_node(id: int) -> void:
	if _pickup_nodes.has(id):
		(_pickup_nodes[id] as Node3D).queue_free()
		_pickup_nodes.erase(id)
	if _pickup_tags.has(id):
		(_pickup_tags[id] as Node3D).queue_free()
		_pickup_tags.erase(id)


func _animate_pickups(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for p in sim.pickups:
		if not _pickup_nodes.has(p.id):
			continue
		var n: Node3D = _pickup_nodes[p.id]
		n.position = _to_world(p.pos, 0.1)
		if _pickup_tags.has(p.id):
			(_pickup_tags[p.id] as Node3D).position = _to_world(p.pos + Vector2(0.0, PICKUP_TAG_DROP), 0.1)
		if p.kind == "M":
			n.rotation.y = t * 4.0
		elif p.kind in ["B", "H", "L", "K"]:   # D-619, D-623, D-629, D-668: it turns slowly, flat
			n.rotation.y = t * 1.6
			if p.kind == "L":   # D-715: only the toy jet now: a capsule keeps its emblem up   # D-671: the canisters roll about their length as well
				n.rotation.z = t * 1.1
			n.scale = Vector3.ONE * (PICKUP_SIZE + 0.09 * sin(t * 7.0))
		else:
			var s := (PICKUP_SIZE + 0.09 * sin(t * 7.0)) * (0.9 if p.kind in Sim.GUNS else 1.0)   # a slow throb, so it is seen
			n.scale = Vector3.ONE * s


# --- effects --------------------------------------------------------------------------
func _explode(at: Vector3, size: float, life: float, delay: float = 0.0) -> void:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	m.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = EXPLOSION_SHADER
	mat.set_shader_parameter("seed", randf() * 10.0)
	mat.render_priority = 1
	m.material_override = mat
	m.position = at
	m.scale = Vector3.ONE * size * ((CAM_HEIGHT - at.y) / CAM_HEIGHT)
	m.rotation.y = randf() * TAU
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = delay <= 0.0
	_fx_root.add_child(m)
	_fx.append({"node": m, "mat": mat, "t": -delay, "life": life, "kind": "boom", "size": size})
	if delay <= 0.0 and not _warming:   # D-773: its fire (a later one's: when it goes off)
		_hit_fx.fireball(at, size * 0.55)


## D-586: the ships whose wakes the water draws: half width and half length
## on the water, before KG.
const WAKE_OF := {"gunboat": Vector2(0.33, 1.3), "patrol": Vector2(0.4, 1.1), "battleship": Vector2(1.1, 3.9)}
const CARRIER_WAKE := Vector2(2.3, 6.9)


## D-593: a wake is a trail the ship lays, not a shape fixed to it. Every
## TRAIL_EVERY s a ship leaves a mark at its stern; a mark stays with the
## water (or, for a ship that is itself carried along with the water, is
## left astern at WAKE_ASTERN u/s), ages, and is gone after TRAIL_LIFE. The
## water's shader draws foam along the marks. So a wake grows out of a ship
## that has just arrived, bends when the ship turns, and stays and fades
## when the ship is sunk.
const WAKE_SHIPS := 6
const TRAIL_MARKS := 10
const TRAIL_EVERY := 0.32
const TRAIL_LIFE := 3.0        # s (the shader's too)
const WAKE_ASTERN := 1.7
var _wake_of := {}             # ship key -> {marks: [[x, z, age]], next, drift, at, half, alive, age, seen}


func _wake_ship(key: Variant, at: Vector3, half: Vector2, delta: float) -> void:
	if not _wake_of.has(key):
		_wake_of[key] = {"marks": [], "next": 0.0, "drift": 0.0, "at": at, "half": half, "alive": true, "age": 0.0, "vz": 0.0}
	var st: Dictionary = _wake_of[key]
	if at.distance_to(st.at) > 3.0:   # it has been put somewhere else: that is not a trail
		(st.marks as Array).clear()
		st.at = at
	st.vz = clampf((at.z - (st.at as Vector3).z) / maxf(delta, 0.0001), -20.0, 20.0)
	st.at = at
	st.alive = true
	st.age = float(st.age) + delta
	st.next = float(st.next) - delta
	if float(st.next) <= 0.0:
		st.next = TRAIL_EVERY
		(st.marks as Array).push_front([at.x, at.z + half.y * 0.7, 0.0])
		if (st.marks as Array).size() > TRAIL_MARKS - 1:
			(st.marks as Array).pop_back()


func _set_wakes(delta: float) -> void:
	for key in _wake_of:
		_wake_of[key].alive = false
	if _carrier.visible:
		var cmid: Vector2 = (ZONE_MID["carrier"] as Vector2) * KG
		_wake_ship("carrier", _carrier.position + Vector3(cmid.x, 0.0, cmid.y), CARRIER_WAKE * KG, delta)
	for e in sim.enemies:
		if WAKE_OF.has(e.kind) and _enemy_nodes.has(e.id):
			# (Where the sim has it: its node is not yet in its place on the frame it appears.)
			_wake_ship(e.id, _to_world(e.pos, GROUND_Y + 0.03), (WAKE_OF[e.kind] as Vector2) * KG, delta)
	var ground := sim.speed * KG
	var ships: Array = []
	var info: Array = []
	var marks: Array = []
	for key in _wake_of.keys():
		var st: Dictionary = _wake_of[key]
		# The marks go with the water, and astern of a ship the water carries.
		var go := maxf(float(st.vz) + WAKE_ASTERN, ground) if st.alive else maxf(ground, 0.3)
		st.drift = float(st.drift) + (go - ground) * delta
		var keep: Array = []
		for m in st.marks:
			m[1] = float(m[1]) + go * delta
			m[2] = float(m[2]) + delta
			if float(m[2]) < TRAIL_LIFE:
				keep.append(m)
		st.marks = keep
		if not st.alive and keep.is_empty():
			_wake_of.erase(key)
			continue
		if ships.size() >= WAKE_SHIPS:
			continue
		var at: Vector3 = st.at
		var half: Vector2 = st.half
		var line: Array = []
		if st.alive:
			line.append(Vector4(at.x, at.z + half.y * 0.7, 0.0, 0.0))   # the stern, now
		for m in keep:
			line.append(Vector4(m[0], m[1], m[2], 0.0))
		var reach := half.y * 4.5
		for m in line:
			reach = maxf(reach, Vector2(m.x - at.x, m.y - at.z).length() + half.x * 4.0)
		ships.append(Vector4(at.x, at.z, half.x, half.y))
		info.append(Vector4(line.size(), float(st.drift), clampf(float(st.age) / 1.5, 0.0, 1.0) if st.alive else 0.0, reach))
		while line.size() < TRAIL_MARKS:
			line.append(Vector4())
		marks.append_array(line)
	_gset("wake_n", ships.size())
	while ships.size() < WAKE_SHIPS:
		ships.append(Vector4())
		info.append(Vector4())
	while marks.size() < WAKE_SHIPS * TRAIL_MARKS:
		marks.append(Vector4())
	_gset("wakes", ships)
	_gset("wake_info", info)
	_gset("trail", marks)


## D-598: an aircraft shot down falls to the ground: it rolls and noses
## over as it goes, trailing smoke (and flame), and where it comes down
## there is an explosion, wreckage, and a crater on land or a great splash
## on water. `node` is the aircraft's own model; this takes it over.
var _wrecks: Array = []


func _wreck_fall(node: Node3D, vel: Vector3, flames: bool, colours: Array, alarm: bool = false, tail_first: bool = false) -> void:
	# D-599: it takes Sim.CRASH_TIME to come down, whatever its height and start.
	var fall := 2.0 * (node.global_position.y - GROUND_Y + vel.y * Sim.CRASH_TIME) / (Sim.CRASH_TIME * Sim.CRASH_TIME)
	var snd := _sfx("ss_fall")
	if snd != null:
		snd.pitch_scale = randf_range(0.94, 1.08)   # D-601: no two go down alike
	_wrecks.append({"node": node, "vel": vel, "fall": fall, "snd": snd, "stream": snd.stream if snd != null else null, "alarm": _sfx("ss_alarm") if alarm else null,   # D-599: the synth alarm (D-714 tried the boss's alert; the director took this back)
		 "spin": randf_range(2.5, 4.5) * (1.0 if randf() < 0.5 else -1.0),
		"flames": flames, "colours": colours, "t": 0.0, "pitch": 0.9 if tail_first else -0.9})


## D-742: the hero's jet going down burns hard: big glowing flames from both
## wings and the engines, a thick trail of dark smoke, embers flying off.
## Particles in the world, so they stream out behind it as it falls; the
## scroll carries them down the screen (as the wing fires, D-563).
## D-750: these are every fire's: `_flame_emitter`, `_smoke_trail_emitter`,
## `_ember_emitter` (`k` sizes them, `rate` thins them; `back` is the way the
## model's tail points, +1 for +Z).
const ABLAZE := [Vector3(-0.36, 0.1, 0.25), Vector3(0.36, 0.1, 0.25), Vector3(0.0, 0.05, 0.5)]
## D-750: where the other aircraft burn as they go down (their models' own units; the bomber's tail is -Z).
const ABLAZE_OF := {
	"bomber": [Vector3(-0.6, 0.1, 0.0), Vector3(0.6, 0.1, 0.0), Vector3(0.0, 0.1, -0.7)],
	"raider": [Vector3(-0.4, 0.1, 0.5), Vector3(0.4, 0.1, 0.5), Vector3(0.0, 0.09, 1.27)],
}


func _flame_emitter(k: float = 1.0, rate: float = 1.0, back: float = 1.0) -> CPUParticles3D:
	var fire := _wing_emitter(false)
	fire.amount = maxi(8, int(90.0 * rate))
	fire.lifetime = 0.45
	fire.lifetime_randomness = 0.45
	fire.scale_amount_min = 1.0 * k
	fire.scale_amount_max = 1.8 * k
	fire.direction = Vector3(0.0, 0.0, back)
	fire.spread = 18.0   # tongues of flame streaming back off it
	fire.initial_velocity_min = 2.0 * k
	fire.initial_velocity_max = 3.6 * k
	fire.gravity = Vector3(0.0, 0.0, _carry_speed() * 1.2)
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = Vector3(0.14, 0.02, 0.06) * k
	var fr := Gradient.new()   # (over 1: it glows)
	fr.offsets = PackedFloat32Array([0.0, 0.15, 0.45, 0.75, 1.0])
	fr.colors = PackedColorArray([Color(1.6, 1.4, 0.8, 0.85), Color(1.5, 0.85, 0.15, 1.0), Color(1.3, 0.38, 0.05, 0.9), Color(0.7, 0.12, 0.02, 0.6), Color(0.15, 0.04, 0.02, 0.0)])
	fire.color_ramp = fr
	return fire


func _smoke_trail_emitter(k: float = 1.0, rate: float = 1.0, back: float = 1.0) -> CPUParticles3D:
	var smoke := _wing_emitter(true)
	smoke.amount = maxi(8, int(160.0 * rate))
	smoke.lifetime = 2.6
	smoke.lifetime_randomness = 0.3
	smoke.scale_amount_min = 1.6 * k
	smoke.scale_amount_max = 2.6 * k
	smoke.direction = Vector3(0.0, 0.0, back)
	smoke.spread = 20.0
	smoke.initial_velocity_min = 1.0 * k
	smoke.initial_velocity_max = 2.0 * k
	smoke.gravity = Vector3(0.0, 0.0, _carry_speed() * 2.0)
	var sr := Gradient.new()
	sr.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
	sr.colors = PackedColorArray([Color(0.3, 0.12, 0.04, 0.0), Color(0.07, 0.065, 0.065, 0.95), Color(0.13, 0.13, 0.14, 0.75), Color(0.25, 0.25, 0.27, 0.0)])
	smoke.color_ramp = sr
	return smoke


func _ember_emitter(k: float = 1.0, rate: float = 1.0) -> CPUParticles3D:
	var embers := _wing_emitter(false)
	embers.amount = maxi(6, int(60.0 * rate))
	embers.lifetime = 0.9
	embers.lifetime_randomness = 0.5
	embers.scale_amount_min = 0.2 * k
	embers.scale_amount_max = 0.35 * k
	embers.spread = 180.0
	embers.initial_velocity_min = 1.5 * k
	embers.initial_velocity_max = 3.5 * k
	embers.gravity = Vector3(0.0, 0.0, _carry_speed() * 2.0)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(0.4, 0.05, 0.3) * k
	var er := Gradient.new()
	er.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	er.colors = PackedColorArray([Color(2.0, 1.6, 0.6), Color(1.8, 0.6, 0.1), Color(0.8, 0.15, 0.02, 0.0)])
	embers.color_ramp = er
	return embers


## How fast the scroll carries what is left in the air (before the sim exists: a stage's usual).
func _carry_speed() -> float:
	return sim.speed if sim != null else 2.4


## Fire, smoke and embers at each of `points` on `n` (its own units).
func _set_ablaze(n: Node3D, points: Array = ABLAZE, k: float = 1.0, back: float = 1.0) -> void:
	for i in points.size():
		var at: Vector3 = points[i]
		var smoke := _smoke_trail_emitter(k, 1.0, back)
		smoke.position = at + Vector3(0.0, -0.05, 0.15 * back)
		n.add_child(smoke)
		var fire := _flame_emitter(k, 1.0 if i < 2 else 0.67, back)
		fire.position = at
		n.add_child(fire)
		smoke.emitting = true
		fire.emitting = true
	var embers := _ember_emitter(k)
	n.add_child(embers)
	embers.emitting = true


func _animate_wrecks(delta: float) -> void:
	var keep: Array = []
	for wr in _wrecks:
		var n: Node3D = wr.node
		var vel: Vector3 = wr.vel
		vel.y -= float(wr.fall) * delta
		wr.vel = vel
		wr.t = float(wr.t) + delta
		n.position += vel * delta
		n.rotation.z += float(wr.spin) * 0.6 * delta
		n.rotation.x = move_toward(n.rotation.x, float(wr.get("pitch", -0.9)), delta * 0.4)
		var at := n.global_position
		var key := "wreck%d" % n.get_instance_id()
		for i in _hit_fx.owed(key, 34.0, delta):
			var shade := randf_range(0.08, 0.2)
			_hit_fx.puff(at + Vector3(randf_range(-0.15, 0.15), 0.0, randf_range(-0.15, 0.15)), Vector3(randf_range(-0.3, 0.3), 0.6, _hit_fx.drift),
				Color(shade, shade, shade, 0.55), randf_range(0.28, 0.42), Vector2(1.0, 3.2), randf_range(1.0, 1.7), 0.4, 0.8)
		# (D-750: its flames are particles of its own: _set_ablaze.)
		if at.y > GROUND_Y and float(wr.t) < Sim.CRASH_TIME + 1.0:
			keep.append(wr)
			continue
		# It is down: the siren stops with the crash.
		var snd: AudioStreamPlayer = wr.snd
		if is_instance_valid(snd) and snd.playing and snd.stream == wr.stream:
			snd.stop()
		var alarm: AudioStreamPlayer = wr.alarm
		if is_instance_valid(alarm) and alarm.playing:
			alarm.stop()
		var on := Vector3(at.x, GROUND_Y + 0.3, at.z)
		_boom(true)
		_shake = maxf(_shake, 0.35)
		for i in 3:
			_explode(on + Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5)), randf_range(1.6, 2.6), randf_range(0.5, 0.9), i * 0.07)
		_hit_fx.sparks_at(on, 70, 9.0)
		_hit_fx.pieces(on, wr.colours, 10, 6.0, Vector3(0.0, 0.0, sim.speed * KG))
		_hit_fx.smoke_at(on, 10, Color(0.25, 0.25, 0.27, 0.45), 1.4, 2.0)
		var d := _scroll_w - at.z
		var terr: String = _terr_b if d >= _edge_d else _terr_a
		if terr == "ocean" or (terr == "jungle" and _in_river(at.x, d)):
			_splashes.append([at.x, at.z, 0.0, 1.5])
		else:
			_scorch(on, 1.0, 8.0, true)
		n.queue_free()
	_wrecks = keep


## The jungle's river, as the ground's shader draws it (`d`: along the route).
const RIVER_IN := 7.0       # D-720 (as in ground.gdshader)
const RIVER_TURN := 3.2
const RIVER_REACH := 10.0
var _river_span := Vector2(-1.0e6, 1.0e6)   # where the jungle begins and ends along the route


func _in_river(x: float, d: float) -> bool:
	var mid := sin(d * 0.13) * 3.2 - 1.2
	# D-675: it bends round the airfield.
	mid = lerpf(mid, _gap.z, smoothstep(_gap.y + RIVER_BEND, _gap.y + 2.0, absf(d - _gap.x)) * _gap.w)
	# D-720: its turns in and out at the jungle's ends (the shader's).
	var u := d - (_river_span.x + RIVER_IN)
	var v := (_river_span.y - RIVER_IN) - d
	if u <= 0.0 or v <= 0.0:
		return false
	var across := absf(x - mid)
	var shift := RIVER_TURN / RIVER_REACH
	if u < RIVER_REACH:
		var dx := x - mid - shift
		across = maxf(absf(dx * u + RIVER_TURN) / Vector2(u, dx).length(), dx)
	elif v < RIVER_REACH:
		var dx := x - mid + shift
		across = maxf(absf(dx * v - RIVER_TURN) / Vector2(v, dx).length(), -dx)
	return across - 0.75 - 0.3 * sin(d * 0.5) < 0.0


## D-675: the jungle's river keeps clear of the airfield: along the strip
## (and RIVER_BEND before and after it) it swings out past its far side.
## `_gap`: where along the route, half how long, the x the river goes to,
## and how much (it eases in when a strip is placed ahead, in sight).
const RIVER_BEND := 16.0
const RIVER_CLEAR := 3.0
var _gap := Vector4(-1.0e6, 0.0, 0.0, 0.0)


func _update_gap(delta: float, now: bool = false) -> void:
	if sim.zone != "strip":
		_gap.w = 0.0
	else:
		var half: Vector2 = ZONE_HALF["strip"]
		var mid: Vector2 = (ZONE_MID["strip"] as Vector2) * KG
		var d := _scroll_w - _zone_at.z - mid.y
		if absf(d - _gap.x) > 1.0:
			_gap.w = 0.0
		_gap.x = d
		_gap.y = half.y
		_gap.z = _zone_at.x + mid.x + half.x + RIVER_CLEAR
		_gap.w = 1.0 if now else minf(1.0, _gap.w + delta / 1.5)
	_gset("strip_gap", _gap)


## D-594: fire on the ground at `at` (world): a scorched patch `radius`
## across with charred bits on it, which smokes for `smoke` s; `crater`:
## a burnt-out crater with a rim, embers and cinders rising. It lies on the
## ground and goes by with it (a child of _props).
const SCORCH_SHADER = preload("res://games/shmup/shaders/scorch.gdshader")
const BURNS_SMOKING := 18
const SCORCH_IN := 0.7         # D-595: s a mark takes to appear
var _burns: Array = []        # each: {node, left, total, crater, mat}
var _scorch_quad: PlaneMesh
var _cinder_mesh: QuadMesh


func _scorch(at: Vector3, radius: float, smoke: float, crater: bool) -> void:
	var local := Vector3(at.x, GROUND_Y + (0.03 if crater else 0.02), at.z - _props.position.z)
	if not crater:
		for bn in _burns:   # pieces that fall together burn as one patch
			if not bn.crater and (bn.node as Node3D).position.distance_to(local) < 0.45:
				bn.left = maxf(float(bn.left), smoke)
				return
	if _scorch_quad == null:
		_scorch_quad = PlaneMesh.new()
		_scorch_quad.size = Vector2.ONE
	var n := MeshInstance3D.new()
	n.mesh = _scorch_quad
	var mat := ShaderMaterial.new()
	mat.shader = SCORCH_SHADER
	mat.set_shader_parameter("seed", randf() * 50.0)
	mat.set_shader_parameter("crater", 1.0 if crater else 0.0)
	mat.set_shader_parameter("texels", clampf(round(radius * 2.0 * 10.0), 6.0, 40.0))
	mat.set_shader_parameter("glow", 1.0)
	mat.set_shader_parameter("show", 0.0)
	mat.render_priority = -1
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = local
	n.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	n.rotation.y = randf() * TAU
	_props.add_child(n)
	# Charred bits lying on it (they keep their size whatever the patch's).
	for i in (5 if crater else 0):   # (debris lies there itself, D-597)
		var bit := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(randf_range(0.05, 0.14), 0.03, randf_range(0.04, 0.1)) / (radius * 2.0)
		bit.mesh = box
		bit.material_override = _hit_fx._piece_material(Color(0.07, 0.06, 0.06))
		var a := randf() * TAU
		var r := randf_range(0.05, 0.36)
		bit.position = Vector3(cos(a) * r, 0.02, sin(a) * r)
		bit.rotation.y = randf() * TAU
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(bit)
	if crater:
		var em := _cinders(22, 0.3)
		em.scale = Vector3.ONE / (radius * 2.0)   # (the patch is scaled; the cinders are not)
		em.position.y = 0.05
		n.add_child(em)
		n.set_meta("cinders", em)
	_burns.append({"node": n, "left": smoke, "total": smoke, "crater": crater, "mat": mat, "radius": radius, "age": 0.0})


## Cinders: glowing specks carried up on the heat.
func _cinders(amount: int, spread: float) -> CPUParticles3D:
	if _cinder_mesh == null:
		_cinder_mesh = QuadMesh.new()
		_cinder_mesh.size = Vector2(0.05, 0.05)
		var cm := StandardMaterial3D.new()
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cm.vertex_color_use_as_albedo = true
		cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		cm.billboard_keep_scale = true
		_cinder_mesh.material = cm
	var em := CPUParticles3D.new()
	em.mesh = _cinder_mesh
	em.amount = amount
	em.lifetime = 1.6
	em.lifetime_randomness = 0.5
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = spread
	em.direction = Vector3.UP
	em.spread = 35.0
	em.initial_velocity_min = 0.8
	em.initial_velocity_max = 2.4
	em.gravity = Vector3(0.0, 0.6, 0.0)
	em.damping_min = 0.3
	em.damping_max = 1.0
	em.scale_amount_min = 0.5
	em.scale_amount_max = 1.5
	var heat := Gradient.new()
	heat.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	heat.colors = PackedColorArray([Color(1.0, 0.85, 0.4), Color(1.0, 0.4, 0.08), Color(0.5, 0.05, 0.0, 0.0)])
	em.color_ramp = heat
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return em


## D-672: where the bomb goes off over land it leaves a big round crater:
## the director's picture, its cracks glowing and cooling, smoke over it
## (`bomb_crater.gdshader`), with cinders and real smoke rising while it is
## hot. It lies on the scenery and slides away with it.
const CRATER_SHADER = preload("res://games/shmup/shaders/bomb_crater.gdshader")
const SNOW_SPRAY_SHADER = preload("res://games/shmup/shaders/snow_spray.gdshader")
const WAVE_SHADER = preload("res://games/shmup/shaders/bomb_wave.gdshader")
const WAVE_SIZE := 17.0      # D-673: across, when it has spread
const WAVE_LIFE := 2.6
const CRATER_ART := "res://assets/textures/shmup/bomb_crater.png"
const CRATER_SIZE := 8.75    # across, on the ground (7 at first; the director: 25% bigger)
const BLASTED := ["tree", "pine", "palm", "cactus", "snow_pine"]   # D-674: what the bomb's crater flattens
const CRATER_CLEARS := 0.8   # of its radius (the rest is its ragged edge)
const CRATER_HOT := 14.0     # s it glows and smokes


func _bomb_crater(at2: Vector2) -> void:
	var at := _to_world(at2, GROUND_Y)
	var d := _scroll_w - at.z
	var terr: String = _terr_b if d >= _edge_d else _terr_a
	if terr == "ocean" or (terr == "jungle" and _in_river(at.x, d)):
		# D-673: over water: a round wall of water rolls out from it.
		var wave := _fx_quad(WAVE_SHADER, WAVE_SIZE, -1)
		(wave.material_override as ShaderMaterial).set_shader_parameter("seed", randf() * 50.0)
		wave.position = at + Vector3(0.0, 0.04, 0.0)
		_fx.append({"node": wave, "mat": wave.material_override, "t": 0.0, "life": WAVE_LIFE, "kind": "wave", "ground": true})
		return
	if _scorch_quad == null:
		_scorch_quad = PlaneMesh.new()
		_scorch_quad.size = Vector2.ONE
	var n := MeshInstance3D.new()
	n.mesh = _scorch_quad
	var mat := ShaderMaterial.new()
	mat.shader = CRATER_SHADER
	mat.set_shader_parameter("art", load(CRATER_ART))
	mat.set_shader_parameter("seed", randf() * 50.0)
	mat.set_shader_parameter("show", 0.0)
	mat.render_priority = -1
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = Vector3(at.x, GROUND_Y + 0.04, at.z - _props.position.z)
	n.scale = Vector3(CRATER_SIZE, 1.0, CRATER_SIZE)
	n.rotation.y = randf() * TAU
	# D-674: no tree is left standing in it.
	for c in _props.get_children():
		if c.has_meta("prop") and str(c.get_meta("prop")) in BLASTED:
			var off: Vector3 = (c as Node3D).position - n.position
			if Vector2(off.x, off.z).length() < CRATER_SIZE * 0.5 * CRATER_CLEARS:
				c.queue_free()
	_props.add_child(n)
	var em := _cinders(60, CRATER_SIZE * 0.22)
	em.scale = Vector3.ONE / CRATER_SIZE
	em.position.y = 0.05
	n.add_child(em)
	n.set_meta("cinders", em)
	_burns.append({"node": n, "left": CRATER_HOT, "total": CRATER_HOT, "crater": true, "mat": mat, "radius": CRATER_SIZE * 0.5,
		"age": 0.0, "wide": CRATER_SIZE * 0.14})


func _animate_burns(delta: float) -> void:
	var keep: Array = []
	var smoking := 0
	for bn in _burns:
		if not is_instance_valid(bn.node):
			continue   # it has gone off the bottom with the ground
		bn.left = float(bn.left) - delta
		bn.age = float(bn.age) + delta
		var k := clampf(float(bn.left) / float(bn.total), 0.0, 1.0)
		(bn.mat as ShaderMaterial).set_shader_parameter("glow", k)
		# D-595: the mark burns in over the first moments, from its middle.
		(bn.mat as ShaderMaterial).set_shader_parameter("show", clampf(float(bn.age) / (SCORCH_IN * (1.6 if bn.crater else 1.0)), 0.0, 1.0))
		if float(bn.left) <= 0.0:
			if (bn.node as Node).has_meta("cinders"):
				((bn.node as Node).get_meta("cinders") as CPUParticles3D).emitting = false
			continue   # burnt out: the patch stays, nothing more to do
		keep.append(bn)
		smoking += 1
		if smoking > BURNS_SMOKING:
			continue
		var at: Vector3 = (bn.node as Node3D).global_position
		var big: bool = bn.crater
		for i in _hit_fx.owed("burn%d" % (bn.node as Node).get_instance_id(), 9.0 if big else 4.0, delta):
			var shade := randf_range(0.1, 0.24)
			_hit_fx.puff(at + Vector3(randf_range(-0.1, 0.1), 0.1, randf_range(-0.1, 0.1)) * (2.0 if big else 1.0) * float(bn.get("wide", 1.0)),
				Vector3(randf_range(-0.25, 0.25), randf_range(1.3, 2.2), sim.speed * KG + randf_range(-0.2, 0.2)),
				Color(shade, shade, shade * 1.05, (0.5 if big else 0.36) * (0.4 + 0.6 * k)),
				(0.34 if big else 0.2), Vector2(1.0, 3.4), randf_range(0.9, 1.5), 0.5, 0.6)
	_burns = keep


## D-591: a piece of wreckage has come down. On the sea it is a splash in
## the water itself: the ground's shader draws the rings and the foam.
const SPLASH_LIFE := 1.8      # s (the shader's too)
const SPLASH_MAX := 24
var _splashes: Array = []     # each: [x, z, age, size]; they go by with the water


func _piece_landed(at: Vector3, size: float, piece: MeshInstance3D) -> bool:
	var d := _scroll_w - at.z
	var terrain: String = _terr_b if d >= _edge_d else _terr_a
	if terrain == "jungle" and _in_river(at.x, d):
		terrain = "ocean"   # D-594: the river is water
	if terrain != "ocean":
		# D-594: on land a piece lies where it fell, burning: a scorched
		# patch, charred bits, a first burst of dust, then smoke.
		var k := 0.6 + size * 4.0
		_hit_fx.puff(Vector3(at.x, GROUND_Y + 0.1, at.z), Vector3(0.0, 1.4, sim.speed * KG),
			DUST.get(terrain, Color(0.3, 0.24, 0.14, 0.6)), 0.3 * k, Vector2(1.0, 3.0), 0.7, 0.4, 2.5)
		_scorch(at, 0.32 + size * 2.4, 3.5, false)
		# D-597: the piece itself stays: it lies flat where it fell, charred,
		# and goes by with the ground.
		var was := piece.material_override as StandardMaterial3D
		piece.material_override = _hit_fx._piece_material((was.albedo_color if was != null else Color(0.3, 0.3, 0.3)).darkened(0.55))
		piece.get_parent().remove_child(piece)
		piece.top_level = false
		_props.add_child(piece)
		piece.transform = Transform3D((Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5)).scaled(Vector3.ONE * size),
			Vector3(at.x, GROUND_Y + 0.05 + randf() * 0.01, at.z - _props.position.z))
		return true
	# Pieces that come down together make one bigger splash.
	for sp in _splashes:
		if float(sp[2]) < 0.25 and Vector2(float(sp[0]) - at.x, float(sp[1]) - at.z).length() < 0.6:
			sp[3] = minf(float(sp[3]) + 0.12, 1.5)
			return false
	_splashes.append([at.x, at.z, 0.0, 0.26 + size * 2.4])
	if _splashes.size() > SPLASH_MAX:
		_splashes.pop_front()
	return false   # it has sunk


func _set_splashes(delta: float) -> void:
	var list: Array = []
	var keep: Array = []
	for sp in _splashes:
		sp[2] = float(sp[2]) + delta
		sp[1] = float(sp[1]) + sim.speed * KG * delta
		if float(sp[2]) < SPLASH_LIFE:
			keep.append(sp)
			list.append(Vector4(sp[0], sp[1], sp[2], sp[3]))
	_splashes = keep
	_gset("splash_n", list.size())
	while list.size() < SPLASH_MAX:
		list.append(Vector4())
	_gset("splashes", list)


## `under` (D-606): a ring that things above it hide (the bomb's, under the jet).
var _ring_under_shader: Shader


func _ring(at: Vector3, size: float, life: float, tint: Color, under: bool = false) -> void:
	var m := _ring_quad(size, tint, 0.1, 0.07, 0.15)
	if under:
		if _ring_under_shader == null:
			_ring_under_shader = Shader.new()
			_ring_under_shader.code = RING_SHADER.code.replace("depth_test_disabled, ", "")
		(m.material_override as ShaderMaterial).shader = _ring_under_shader
		(m.material_override as ShaderMaterial).render_priority = 0
	m.position = at
	_fx_root.add_child(m)
	_fx.append({"node": m, "mat": m.material_override, "t": 0.0, "life": life, "kind": "ring"})


func _animate_fx(delta: float) -> void:
	var keep: Array = []
	for f in _fx:
		f.t += delta
		var n: MeshInstance3D = f.node
		if f.t < 0.0:
			keep.append(f)
			continue
		if not n.visible:
			n.visible = true
			if f.kind == "boom":
				_boom(false)
				_hit_fx.fireball(n.position, float(f.get("size", 1.5)) * 0.55)   # D-773
				_hit_fx.embers(n.position, 10, 6.0)
		if f.has("ground"):   # it lies on the water, which goes by
			n.position.z += sim.speed * KG * delta
		var k: float = f.t / float(f.life)
		if k >= 1.0:
			n.queue_free()
			continue
		var mat: ShaderMaterial = f.mat
		if f.kind == "boom":
			mat.set_shader_parameter("age", k)
			n.position.z += sim.speed * 0.5 * delta   # smoke is left behind
		elif f.kind == "blast":   # D-604
			mat.set_shader_parameter("age", k)
			n.scale = Vector3.ONE * lerpf(0.55, 1.0, 1.0 - (1.0 - k) * (1.0 - k))
		elif f.kind == "wave":   # D-673
			mat.set_shader_parameter("age", k)
		elif f.kind == "shock":   # D-604
			mat.set_shader_parameter("radius", lerpf(0.02, 0.95, 1.0 - (1.0 - k) * (1.0 - k)))
			mat.set_shader_parameter("fade", 1.0 - k * k)
		else:
			mat.set_shader_parameter("radius", lerpf(0.05, 0.92, 1.0 - (1.0 - k) * (1.0 - k)))
			mat.set_shader_parameter("alpha", 1.0 - k)
		keep.append(f)
	_fx = keep


func _popup(text: String, at: Vector2, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/fonts/pinpixel.ttf")
	l.font_size = 48
	l.pixel_size = 0.0075
	l.no_depth_test = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.modulate = col.lerp(Color.WHITE, 0.3)
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.render_priority = 6
	l.rotation.x = -PI * 0.5
	l.position = _to_world(Vector2(clampf(at.x, _view_x - 3.2, _view_x + 3.2), at.y - 0.6), 0.8)
	l.scale = Vector3.ONE * 0.5
	_root.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:z", l.position.z - 1.0, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.4)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.5).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)


# --- scenery ---------------------------------------------------------------------------
## Props are placed in rows ahead of the view as the ground slides, by where
## along the route (d) the row is: islands and rocks at sea, and each
## terrain's own things on land. They ride on _props, which slides with the
## ground, so they need no upkeep until they leave the bottom of the screen.
func _spawn_props() -> void:
	while _prop_d < _scroll_w + 22.0:
		var d := _prop_d
		_prop_d += _prop_rng.randf_range(1.5, 2.6)
		var terrain := _terr_b if d >= _edge_d else _terr_a
		var near_edge := _terr_a != _terr_b and absf(d - _edge_d) < 4.5
		var land := terrain != "ocean" and not near_edge
		if _prop_rng.randf() < (0.1 if land else 0.25):
			if _prop_rng.randf() < 0.2:   # D-646: a high one
				_prop("cloud", _prop_rng.randf_range(-9.0, 9.0), d, CLOUD_HIGH_Y, _prop_rng.randf_range(9.0, 13.0))
			else:
				_prop("cloud", _prop_rng.randf_range(-12.0, 12.0), d, CLOUD_Y, _prop_rng.randf_range(4.5, 8.0))
		if land and terrain == "metro":   # D-770: its buildings stand in blocks (below)
			pass
		elif land:
			var set: Array = LAND_PROPS.get(terrain, LAND_PROPS["jungle"])   # D-652
			for i in _prop_rng.randi_range((set[1] as Vector2i).x, (set[1] as Vector2i).y):
				var kind: String = (set[0] as Array)[_prop_rng.randi() % (set[0] as Array).size()]
				_prop(kind, _prop_x(kind), d + _prop_rng.randf_range(-0.8, 0.8), GROUND_Y,
					_prop_rng.randf_range((set[2] as Vector2).x, (set[2] as Vector2).y))
		elif not near_edge:
			_island_in -= 1.0
			if _island_in <= 0.0:
				_island_in = _prop_rng.randf_range(3.0, 7.0)
				# Off to the sides, so the middle of the sea stays clear for the ships.
				var side := -1.0 if _prop_rng.randf() < 0.5 else 1.0
				# D-776: one in three is an oil platform or a rock with a lighthouse.
				var pick := _prop_rng.randf()
				var sea_kind := "oil_rig" if pick < 0.17 else ("sea_rock" if pick < 0.34 else "island")
				_prop(sea_kind, side * _prop_rng.randf_range(6.0, 12.5), d, GROUND_Y, _prop_rng.randf_range(1.0, 1.9))
			elif _prop_rng.randf() < 0.12:
				_prop("rock", _prop_rng.randf_range(-12.5, 12.5), d, GROUND_Y, _prop_rng.randf_range(0.6, 1.0))
	if _terr_a == "metro" or _terr_b == "metro":
		_spawn_metro(_scroll_w + 22.0 + METRO_BLOCK)
	for c in _props.get_children():
		if (c as Node3D).position.z + _props.position.z > 30.0:   # (a block is long: D-770; was 22)
			c.queue_free()


## D-770: the metropolis: buildings on the blocks between the streets the
## ground shader draws (the same numbers as its METRO_ ones). A block at a
## time: two columns of lots each side (between the boulevard and the side
## street, and beyond it), each split along the route into two or three
## buildings: a box with rows of windows (`metro_wall.gdshader`) and one of
## six painted roofs (Qwen-Image), as high as it likes: the jets fly far above.
const METRO_BLOCK := 14.0
const METRO_COLS := [[3.75, 8.05], [9.75, 13.6]]   # each side: from, to (across)
const METRO_END := 2.05          # a block's buildings stop this far from the cross streets' middles
const METRO_GAP := 0.28          # between two buildings
const METRO_HEIGHT := Vector2(0.9, 3.1)
const METRO_WALL_SHADER = preload("res://games/shmup/shaders/metro_wall.gdshader")
const METRO_ROOF := "res://assets/textures/shmup/metro/roof_%d.png"
const METRO_WALLS := [Color(0.52, 0.52, 0.55), Color(0.62, 0.58, 0.5), Color(0.4, 0.43, 0.48), Color(0.58, 0.45, 0.38), Color(0.7, 0.7, 0.68), Color(0.33, 0.36, 0.4)]
const METRO_GLASS := [Color(0.1, 0.18, 0.28), Color(0.08, 0.2, 0.24), Color(0.14, 0.16, 0.2)]
var _metro_block := -1000000     # the next block to build on
var _metro_wall_mat: ShaderMaterial
var _metro_roofs: Array = []


func _spawn_metro(ahead: float) -> void:
	# (Blocks lie between cross streets, whose middles are at whole multiples of METRO_BLOCK.)
	var first := int(floor((_scroll_w - 16.0) / METRO_BLOCK))
	if _metro_block < first:
		_metro_block = first
	while _metro_block * METRO_BLOCK < ahead:
		var from := _metro_block * METRO_BLOCK + METRO_END
		var to := (_metro_block + 1) * METRO_BLOCK - METRO_END
		_metro_block += 1
		var mid := (from + to) * 0.5
		var terrain := _terr_b if mid >= _edge_d else _terr_a
		if terrain != "metro" or (_terr_a != _terr_b and absf(mid - _edge_d) < METRO_BLOCK * 0.6):
			continue
		# D-775: cars and buses left in the streets: parked along the boulevard's kerbs, in the
		# side streets, and on the cross street (off the boulevard, which is the tanks').
		for side in [-1.0, 1.0]:
			for i in _prop_rng.randi_range(2, 4):
				_metro_car(side * (METRO_KERB + _prop_rng.randf_range(-0.05, 0.05)), _prop_rng.randf_range(from, to), 0.0 if side < 0.0 else PI)
			for i in _prop_rng.randi_range(1, 3):
				var lane := -0.3 if _prop_rng.randf() < 0.5 else 0.3
				_metro_car(side * 8.9 + lane, _prop_rng.randf_range(from, to), 0.0 if lane > 0.0 else PI)
			for i in _prop_rng.randi_range(1, 2):
				var lane := -0.45 if _prop_rng.randf() < 0.5 else 0.45
				_metro_car(side * _prop_rng.randf_range(4.2, 13.0), (_metro_block - 1) * METRO_BLOCK + lane, PI * 0.5 if lane > 0.0 else -PI * 0.5)
		for side in [-1.0, 1.0]:
			for col in METRO_COLS:
				# Two or three along the block, of uneven lengths.
				var cuts: Array = [0.5] if _prop_rng.randf() < 0.4 else [_prop_rng.randf_range(0.28, 0.38), _prop_rng.randf_range(0.62, 0.72)]
				cuts.append(1.0)
				var at := 0.0
				for c in cuts:
					var d0 := lerpf(from, to, at) + METRO_GAP * 0.5
					var d1 := lerpf(from, to, float(c)) - METRO_GAP * 0.5
					at = float(c)
					var inset := _prop_rng.randf_range(0.0, 0.5)   # some stand back from the street
					var x0 := float(col[0]) + inset
					var x1 := float(col[1]) - _prop_rng.randf_range(0.0, 0.3)
					_metro_building(side * (x0 + x1) * 0.5, (d0 + d1) * 0.5, x1 - x0, d1 - d0)


const METRO_KERB := 2.62         # D-775: where the cars parked along the boulevard stand (its kerb is at 3.0)
const METRO_CARS := ["city_car_a", "city_car_b", "city_car_a", "city_car_b", "city_car_a", "city_bus"]


## D-775: a car or a bus standing in a street of the metropolis, its nose turned `yaw`.
func _metro_car(x: float, d: float, yaw: float) -> void:
	if _on_zone(x, d):
		return
	var n := _model(METRO_CARS[_prop_rng.randi() % METRO_CARS.size()])
	n.scale = Vector3.ONE * KG
	n.rotation.y = yaw + _prop_rng.randf_range(-0.06, 0.06)
	n.set_meta("prop", "car")
	n.position = Vector3(x, GROUND_Y, -d)
	_props.add_child(n)


func _metro_building(x: float, d: float, w: float, l: float, height: float = -1.0) -> Node3D:
	if _on_zone(x, d) or _on_zone(x - w * 0.5, d - l * 0.5) or _on_zone(x + w * 0.5, d + l * 0.5):
		return null
	if _metro_wall_mat == null:
		_metro_wall_mat = ShaderMaterial.new()
		_metro_wall_mat.shader = METRO_WALL_SHADER
		for i in 6:
			var rm := StandardMaterial3D.new()
			rm.albedo_texture = load(METRO_ROOF % (i + 1))
			rm.roughness = 0.95
			rm.albedo_color = Color(0.8, 0.8, 0.82)   # (the pale ones glared)
			_metro_roofs.append(rm)
	var h := _prop_rng.randf_range(METRO_HEIGHT.x, METRO_HEIGHT.y)
	if _prop_rng.randf() < 0.12:
		h *= 1.35   # a tower now and then
	if height > 0.0:
		h = height
	var n := Node3D.new()
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(w, h, l)
	box.material = _metro_wall_mat
	body.mesh = box
	body.position.y = h * 0.5
	body.set_instance_shader_parameter("wall", METRO_WALLS[_prop_rng.randi() % METRO_WALLS.size()])
	body.set_instance_shader_parameter("glass", METRO_GLASS[_prop_rng.randi() % METRO_GLASS.size()])
	body.set_instance_shader_parameter("seed", _prop_rng.randf() * 100.0)
	n.add_child(body)
	var roof := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	# (A roof's picture is square: turned a quarter when the building lies the other way, so it is stretched least.)
	var turned := _prop_rng.randf() < 0.5
	pm.size = Vector2(l, w) if turned else Vector2(w, l)
	roof.mesh = pm
	roof.material_override = _metro_roofs[_prop_rng.randi() % _metro_roofs.size()]
	roof.rotation.y = (PI * 0.5 if turned else 0.0) + (PI if _prop_rng.randf() < 0.5 else 0.0)
	roof.position.y = h + 0.01
	n.add_child(roof)
	n.set_meta("prop", "building")
	n.set_meta("lot", Rect2(x - w * 0.5, d - l * 0.5, w, l))   # D-789: across and along the route
	n.set_meta("h", h)
	n.position = Vector3(x, GROUND_Y, -d)
	_props.add_child(n)
	return n


## D-789: a gun on a roof (the sim's "roof") is stood on the nearest building
## of the first row on its side, on the boulevard side of its roof. With none
## near (a cross street, the edge of the city), a building is put up under it.
const ROOF_GUN_SIZE := 0.8
const ROOF_GUN_IN := 0.8        # from the roof's edge on the boulevard side
const ROOF_SNAP := Vector2(4.0, 2.0)   # how far further up / back down the route it may move (field units)


func _seat_roof_gun(id: int) -> void:
	var e: Dictionary = {}
	for en in sim.enemies:
		if int(en.id) == id:
			e = en
	if e.is_empty():
		return
	var g: Vector2 = e.g
	var side := signf(g.x)
	var gz := CAM_Z + (g.y - CAM_Z) * KG   # its ground point, in the world
	var gd := _props.position.z - gz      # ... along the route
	var best: Node3D = null
	var best_d := INF
	for c in _props.get_children():
		if not (c as Node).has_meta("lot") or (c as Node).is_queued_for_deletion():
			continue
		var lot: Rect2 = c.get_meta("lot")
		var cx := lot.get_center().x
		if signf(cx) != side or absf(cx) > float(METRO_COLS[0][1]) + 0.5:
			continue
		var dd := lot.get_center().y - gd   # + further up the route
		if dd > ROOF_SNAP.x * KG or -dd > ROOF_SNAP.y * KG:
			continue
		if absf(dd) < best_d:
			best_d = absf(dd)
			best = c
	if best == null:
		var terr: String = _terr_b if gd >= _edge_d else _terr_a
		var w := float(METRO_COLS[0][1]) - float(METRO_COLS[0][0])
		if terr == "metro" and absf(gd - _edge_d) > METRO_BLOCK:
			best = _metro_building(side * (float(METRO_COLS[0][0]) + w * 0.5), gd, w, 3.2)
		if best == null:   # (outside the city, or on a landing zone: on the ground)
			sim.place_roof(id, g, 0.0)
			return
	var at: Rect2 = best.get_meta("lot")
	var near_edge := at.position.x + at.size.x if side < 0.0 else at.position.x   # the roof's boulevard side
	var wx := near_edge + side * ROOF_GUN_IN
	var wz := _props.position.z - at.get_center().y
	sim.place_roof(id, Vector2(wx / KG, CAM_Z + (wz - CAM_Z) / KG), float(best.get_meta("h")))


## Where across the route a land prop stands. The middle is where tanks, guns
## and the boss are, and they must never be hidden or mistaken: buildings and
## rocks keep to the sides, and so do most trees.
func _prop_x(kind: String) -> float:
	var x := _prop_rng.randf_range(-13.0, 13.0)
	var small := kind == "cactus" or kind == "palm"
	if absf(x) < 5.6 and (not small) and (not (kind in ["tree", "pine", "snow_pine"]) or _prop_rng.randf() < 0.75):
		x = (-1.0 if x < 0.0 else 1.0) * _prop_rng.randf_range(5.8, 13.0)
	return x


## Is the point (x across, d along the route) on the landing zone?
func _on_zone(x: float, d: float) -> bool:
	var half: Vector2 = ZONE_HALF[sim.zone]
	var mid: Vector2 = (ZONE_MID[sim.zone] as Vector2) * KG
	return absf(d - (_scroll_w - _zone_at.z - mid.y)) < half.y and absf(x - _zone_at.x - mid.x) < half.x


## Where the landing zone is now (it is a place on the ground: D-552).
func _update_zone() -> void:
	_zone_at = _to_world(Vector2(sim.carrier_x, sim.carrier_y), GROUND_Y)


## The zone has just been placed ahead: no scenery stands on it.
func _clear_zone() -> void:
	for c in _props.get_children():
		var n := c as Node3D
		if not n.has_meta("cloud") and _on_zone(n.position.x, -n.position.z):
			n.queue_free()


## D-685: the pine's own colours are very dark against the forest floor:
## its materials are drawn brighter (one brighter copy of each, shared).
const PROP_GAIN := {"pine": 1.6, "rock": 1.5}   # D-725: the rocks were nearly black
var _bright_mats := {}


func _brighten(n: Node3D, gain: float) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as BaseMaterial3D
			if mat == null:
				continue
			if not _bright_mats.has(mat):
				var lit := mat.duplicate() as BaseMaterial3D
				lit.albedo_color = Color(mat.albedo_color.r * gain, mat.albedo_color.g * gain, mat.albedo_color.b * gain, mat.albedo_color.a)
				_bright_mats[mat] = lit
			mi.set_surface_override_material(i, _bright_mats[mat])


func _prop(kind: String, x: float, d: float, y: float, size: float) -> void:
	if kind != "cloud" and _on_zone(x, d):
		return
	var n: Node3D
	if kind == "cloud":
		# D-646: one of the director's three painted clouds, turned, flipped
		# and faded so that three pictures do not look like three.
		var high := y > 0.0
		var tex: Texture2D = load(CLOUD_TEX % _prop_rng.randi_range(1, 3))
		var m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(size, size)
		m.mesh = pm
		var mat := ShaderMaterial.new()
		mat.shader = CLOUD_SHADER
		mat.set_shader_parameter("tex", tex)
		mat.set_shader_parameter("alpha", _prop_rng.randf_range(0.13, 0.2) if high else _prop_rng.randf_range(0.6, 0.88))
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.rotation.y = _prop_rng.randf_range(-0.6, 0.6)
		m.scale.x = -1.0 if _prop_rng.randf() < 0.5 else 1.0
		m.set_meta("cloud", true)
		if high:
			_high_clouds.append(m)
		else:   # its shadow on the ground, a little down and to the right
			var sh := MeshInstance3D.new()
			sh.mesh = pm
			var dark := ShaderMaterial.new()
			dark.shader = CLOUD_SHADER
			dark.set_shader_parameter("tex", tex)
			dark.set_shader_parameter("tint", Color(0.0, 0.03, 0.08))
			dark.set_shader_parameter("flat_colour", 1.0)
			dark.set_shader_parameter("alpha", 0.2)
			sh.material_override = dark
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sh.position = Vector3(1.1 * m.scale.x, GROUND_Y + 0.06 - y, 0.9)
			m.add_child(sh)
		n = m
	else:
		n = _model(kind)
		n.scale = Vector3.ONE * (minf(size, 1.0) if kind in BUILDINGS else size)
		if PROP_GAIN.has(kind):   # D-685
			_brighten(n, float(PROP_GAIN[kind]))
		n.rotation.y = _prop_rng.randf() * TAU
		n.set_meta("prop", kind)
	n.position = Vector3(x, y, -d)
	_props.add_child(n)


## D-758: every cannon shot leaves in a muzzle flash, blue-white, and a few
## sparks the way it goes. D-760: the flash starts at the cannon's tip and
## points the way the cannon does (`muzzle_flash.gdshader`, a flat quad on the
## field from the tip out along the shot). From a pool, so a dense stream
## costs nothing.
const MUZZLE_FLASH_SHADER = preload("res://games/shmup/shaders/muzzle_flash.gdshader")
const FLASH_POOL := 32
const FLASH_LIFE := 0.09
const FLASH_COLOUR := Color(0.55, 0.8, 1.0)
const FLASH_SIZE := Vector2(0.6, 1.1)        # across, along (a shell's is 1.4 times)
const FLASH_SPARK_GAP := 0.05                # s between two bursts of sparks (a stream is dense)
var _flashes: Array = []    # each: [node, age 0..1, material]
var _flash_i := 0
var _flash_spark_at := -10.0
var _flash_spark_frame := -1   # D-766: every gun firing in the same frame gets its sparks


func _muzzle_flash(at2: Vector2, vel: Vector2, big: bool) -> void:
	if _flashes.is_empty():
		var q := PlaneMesh.new()
		q.size = Vector2.ONE
		for i in FLASH_POOL:
			var f := MeshInstance3D.new()
			f.mesh = q
			var m := ShaderMaterial.new()
			m.shader = MUZZLE_FLASH_SHADER
			m.set_shader_parameter("colour", FLASH_COLOUR)
			m.render_priority = 6
			f.material_override = m
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.visible = false
			_fx_root.add_child(f)
			_flashes.append([f, 1.0, m])
	var dir := vel.normalized() if vel.length() > 0.001 else Vector2(0.0, 1.0)
	var size := FLASH_SIZE * (1.4 if big else 1.0) * randf_range(0.85, 1.15)
	var tip := _to_world(at2, 0.5)
	var out := _to_world(at2 + dir * size.y, 0.5)
	var slot: Array = _flashes[_flash_i]
	_flash_i = (_flash_i + 1) % FLASH_POOL
	var f: MeshInstance3D = slot[0]
	f.position = (tip + out) * 0.5
	f.rotation.y = atan2(out.x - tip.x, out.z - tip.z)   # (its quad's +Z, UV.y 1, out along the shot)
	f.scale = Vector3(size.x, 1.0, tip.distance_to(out))
	(slot[2] as ShaderMaterial).set_shader_parameter("seed", randf() * 10.0)
	(slot[2] as ShaderMaterial).set_shader_parameter("fade", 0.0)
	slot[1] = 0.0
	f.visible = true
	var now := Time.get_ticks_msec() / 1000.0
	var frame := Engine.get_process_frames()
	if now - _flash_spark_at >= FLASH_SPARK_GAP or frame == _flash_spark_frame:
		_flash_spark_at = now
		_flash_spark_frame = frame
		_hit_fx.sparks_at(_to_world(at2 + dir * 0.25, 0.5), 6 if big else 4, 2.4)


func _animate_flashes(delta: float) -> void:
	for slot in _flashes:
		if float(slot[1]) >= 1.0:
			continue
		slot[1] = float(slot[1]) + delta / FLASH_LIFE
		var k := clampf(float(slot[1]), 0.0, 1.0)
		(slot[0] as MeshInstance3D).visible = k < 1.0
		(slot[2] as ShaderMaterial).set_shader_parameter("fade", k * k)


## D-755: a boss on the ground runs over the trees (and cacti) in its way:
## each breaks apart, in pieces of its own colours and a puff of smoke (snow
## on snow), with a light crunch. What the bomb's crater flattens (BLASTED).
const CRUSH_HULL := 0.9      # of the boss's half size: what is under it
const CRUSH_SOUND_GAP := 0.12
var _crush_snd_at := -10.0


func _crush_scenery() -> void:
	var hulls: Array = []
	for e in sim.enemies:
		if e.boss and e.ground and _enemy_nodes.has(e.id):   # (D-761: as it comes in too)
			hulls.append([_enemy_nodes[e.id].root, e.half])
	if hulls.is_empty():
		return
	for c in _props.get_children():
		if not (c.has_meta("prop") and str(c.get_meta("prop")) in BLASTED) or c.is_queued_for_deletion():
			continue
		var at := (c as Node3D).global_position
		for h in hulls:
			var n: Node3D = h[0]
			var half: Vector2 = h[1]
			var off := (at - n.global_position).rotated(Vector3.UP, -n.rotation.y)
			if absf(off.x) < half.x * CRUSH_HULL and absf(off.z) < half.y * CRUSH_HULL:
				_break_prop(c as Node3D)
				break


func _break_prop(c: Node3D) -> void:
	var at := c.global_position + Vector3(0.0, 0.4, 0.0)
	var snow := str(c.get_meta("prop")) == "snow_pine"
	var carry := Vector3(0.0, 0.0, sim.speed * KG)   # (it was on the ground: the pieces go with it)
	_hit_fx.pieces(at, _colours_of(c), 9, 3.5, carry)
	_hit_fx.smoke_at(at, 6, Color(0.92, 0.94, 0.97, 0.6) if snow else Color(0.42, 0.38, 0.3, 0.5), 0.9, 1.0)
	c.queue_free()
	var now := Time.get_ticks_msec() / 1000.0
	if now - _crush_snd_at >= CRUSH_SOUND_GAP:
		_crush_snd_at = now
		var snd := _sfx("ss_crush")
		if snd != null:
			snd.pitch_scale = randf_range(0.85, 1.2)


# --- per-frame ----------------------------------------------------------------------------
## D-732: the director's recording of a helicopter, looping: loud while the
## gunship is there, low while any other helicopter is.
const HELI_LOOP := "res://assets/audio/sfx/shmup/helicopter.ogg"
const HELI_BOSS_DB := -5.0
const HELI_DB := -19.0
var _heli_snd: AudioStreamPlayer
var _roll_snd: AudioStreamPlayer


## D-798: the take-off engine for a roll, on a player of its own: through the
## shared pool (8 voices, D-598) the guns and hits of a fight cut it off at once.
func _roll_engine() -> void:
	if _warming:
		return
	if _roll_snd == null:
		_roll_snd = AudioStreamPlayer.new()
		_roll_snd.bus = "SFX"
		_roll_snd.stream = Synth.make(SOUNDS["ss_takeoff"])
		add_child(_roll_snd)
	_roll_snd.play()


func _heli_sound(delta: float) -> void:
	var want := -80.0
	if (_phase == "play" or _phase == "tutorial") and not _warming:
		for e in sim.enemies:
			if e.kind == "heli_boss":
				want = HELI_BOSS_DB
				break
			if e.kind == "heli":
				want = HELI_DB
	if _heli_snd == null:
		if want < -60.0:
			return
		_heli_snd = AudioStreamPlayer.new()
		_heli_snd.bus = "SFX"
		var st := (load(HELI_LOOP) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		st.loop = true
		_heli_snd.stream = st
		_heli_snd.volume_db = -40.0
		add_child(_heli_snd)
	if want > -60.0:
		if not _heli_snd.playing:
			_heli_snd.volume_db = -40.0
			_heli_snd.play()
		_heli_snd.volume_db = move_toward(_heli_snd.volume_db, want, delta * 40.0)
	elif _heli_snd.playing:   # it fades away, then stops
		_heli_snd.volume_db = move_toward(_heli_snd.volume_db, -50.0, delta * 50.0)
		if _heli_snd.volume_db <= -49.0:
			_heli_snd.stop()


## D-729: a landscape screen (one screen) shows the whole field, side to
## side, not a 9-wide slice of it that follows the jet; no radar then.
func _wide() -> bool:
	var b := Vector2(Screens.table_base())
	return b.x > b.y * 1.2


var _water_t := 0.0


## The ground's shader settings go through here (D-842).
## Both its shaders get them: the land's and the sea's.
func _gset(param: String, value: Variant) -> void:
	_ground_mat.set_shader_parameter(param, value)
	_sea_mat.set_shader_parameter(param, value)


func _animate(delta: float) -> void:
	if Screens.side_panels:   # D-267: the side panels keep clear of the field
		var b := Vector2(Screens.table_base())
		Screens.set_play_half_width(((Sim.HALF_W if _wide() else Sim.VIEW_HALF + 0.3)) / (16.0 * b.x / b.y))
	sim.view_half = Sim.HALF_W if _wide() else Sim.VIEW_HALF   # D-729
	_set_view(sim.view_x if (_phase == "play" or _phase == "over" or _phase == "tutorial") else 0.0)
	_heli_sound(delta)
	_gset("scroll", _scroll_w)
	_water_t += delta   # D-842: the water's own clock (full precision on every GPU)
	_gset("t_now", _water_t)
	var kind_a: int = TERRAINS.get(_terr_a, 0)
	var kind_b: int = TERRAINS.get(_terr_b, 0)
	_gset("terrain_a", kind_a)
	_gset("terrain_b", kind_b)
	# D-842: each plane only while it has something to show (water: the sea, 0, and the jungle's river, 2).
	_ground.visible = kind_a != 0 or kind_b != 0
	_sea.visible = kind_a == 0 or kind_b == 0 or kind_a == 2 or kind_b == 2
	_gset("edge_d", _edge_d)
	_gset("river_span", _river_span)
	_props.position.z = _scroll_w
	_high_clouds = _high_clouds.filter(func(c): return is_instance_valid(c))
	for c in _high_clouds:   # D-646: nearer the eye, so faster
		(c as Node3D).position.z += delta * CLOUD_HIGH_DRIFT
	_update_zone()
	_update_gap(delta)
	_animate_sinking(delta)
	_hit_fx.drift = sim.speed * 0.5
	_set_wakes(delta)
	_set_splashes(delta)
	_animate_burns(delta)
	_animate_wrecks(delta)
	_spawn_props()
	_animate_player(delta)
	for pl in sim.pilots:   # (one bomb at a time, D-777)
		if pl.bomb_t > 0.0:
			_use(pl.index)
	_animate_bomb(delta)
	_use(_lead_i())
	_animate_beam(delta)
	_flash_a = maxf(0.0, _flash_a - delta * 2.8)
	if is_instance_valid(_flash):
		_flash.color.a = _flash_a * _flash_a
	_animate_enemies(delta)
	_crush_scenery()
	_animate_flashes(delta)
	_animate_pickups(delta)
	_animate_bullets()
	_animate_fx(delta)
	# Screen shake: the camera slides in its own plane (never tilts, so the
	# field stays mapped).
	_shake = maxf(0.0, _shake - delta * 1.6)
	_cam.position = Vector3(randf_range(-1, 1) * _shake * 0.25, CAM_HEIGHT, CAM_Z + randf_range(-1, 1) * _shake * 0.25)
	_refresh_status(delta)


## A soft round dot for particles.
var _dot_tex: Texture2D


## D-580: an exhaust plume: a cone with its wide end on the nozzle, trailing
## behind (+Z). Its length is its `scale.y`; `_set_plume` keeps the wide end
## on the nozzle whatever the length.
const NOZZLE := Vector3(0.085, -0.01, 0.54)   # the hero's (and, at 0.8, the bandits') engine nozzles
const PLUME_SHADER = preload("res://games/shmup/shaders/plume.gdshader")
var _plume_mesh := {}


func _plume(radius: float) -> MeshInstance3D:
	if not _plume_mesh.has(radius):
		var cone := CylinderMesh.new()
		cone.top_radius = radius * 0.12
		cone.bottom_radius = radius
		cone.height = 1.0
		cone.radial_segments = 8
		cone.rings = 6
		cone.cap_top = false
		cone.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = PLUME_SHADER
		cone.material = m
		_plume_mesh[radius] = cone
	var f := MeshInstance3D.new()
	f.mesh = _plume_mesh[radius]
	f.rotation.x = PI * 0.5           # the wide end (the cone's -Y) on the nozzle, the point behind (+Z)
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return f


func _set_plume(f: MeshInstance3D, nozzle_z: float, length: float, wide: float = 1.0) -> void:
	f.scale = Vector3(wide, maxf(0.01, length), wide)
	f.position.z = nozzle_z + length * 0.5


## D-738: the flying wing: its engines (measured on the model: the notches
## in its trailing edge), how dark its turrets are, and how it banks.
const WING_NOZZLE := Vector3(0.58, 0.28, 1.22)
const WING_GUN_SHADE := 0.5
const RAIDER_NOZZLE := Vector3(0.18, 0.09, 1.27)   # D-747: the raider's two, measured the same way
const BOMBER_NOZZLE := Vector3(0.49, 0.1, -0.31)   # D-804: the heavy bomber's two nacelles, their back ends (measured on the model)
const WING_BANK := 0.35            # rad at full sway speed
const WING_BANK_SPEED := 0.55 * 1.2 * Sim.XS   # its sway's top speed (sim's _move_boss)


## Multiply the albedo of every mesh under `n` by `shade` (its skin kept).
func _darken(n: Node, shade: float) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m != null:
				m = m.duplicate()
				m.albedo_color = m.albedo_color * Color(shade, shade, shade, 1.0)
				mi.set_surface_override_material(i, m)


## D-738: a jet engine's exhaust as particles: small hot sparks streaming back
## (+Z, down the screen), white at the nozzle, orange, then gone.
func _exhaust_emitter(k: float = 1.0) -> CPUParticles3D:
	var em := _wing_emitter(false)
	em.amount = 90
	em.lifetime = 0.26
	em.lifetime_randomness = 0.25
	em.spread = 4.0
	# D-871: shot back well faster than the ground scrolls by (it was 4 to 5.5,
	# about the ground's speed: the sparks seemed to drop onto it), and they keep
	# most of their size (shrinking to 0.15 read as falling away from the camera).
	em.initial_velocity_min = 9.0
	em.initial_velocity_max = 12.0
	var keep := Curve.new()
	keep.add_point(Vector2(0.0, 1.0))
	keep.add_point(Vector2(1.0, 0.6))
	em.scale_amount_curve = keep
	em.scale_amount_min = 0.9 * k
	em.scale_amount_max = 1.3 * k
	em.initial_velocity_min *= k
	em.initial_velocity_max *= k
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	em.emission_box_extents = Vector3(0.1, 0.02, 0.02) * k
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(1.6, 1.5, 1.3), Color(1.4, 0.95, 0.4), Color(1.0, 0.45, 0.12, 0.75), Color(0.7, 0.15, 0.03, 0.0)])   # (over 1: it glows)
	em.color_ramp = ramp
	return em


func _wing_emitter(smoke: bool) -> CPUParticles3D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_dot_tex = t
	var em := CPUParticles3D.new()   # (GPU particles don't move in our TABLE viewports)
	em.emitting = false
	em.local_coords = false
	em.amount = 22 if smoke else 30
	em.lifetime = 1.0 if smoke else 0.32
	em.lifetime_randomness = 0.4
	em.direction = Vector3(0.0, 0.0, 1.0)
	em.spread = 14.0 if smoke else 9.0
	em.gravity = Vector3.ZERO
	em.initial_velocity_min = 2.5 if smoke else 2.2
	em.initial_velocity_max = 4.0 if smoke else 3.6
	em.scale_amount_min = 0.7
	em.scale_amount_max = 1.2
	var size := Curve.new()
	var ramp := Gradient.new()
	if smoke:
		size.add_point(Vector2(0.0, 0.3))
		size.add_point(Vector2(1.0, 1.0))
		ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		ramp.colors = PackedColorArray([Color(0.1, 0.1, 0.11, 0.0), Color(0.13, 0.13, 0.15, 0.55), Color(0.3, 0.3, 0.33, 0.0)])
	else:
		size.add_point(Vector2(0.0, 1.0))
		size.add_point(Vector2(1.0, 0.15))
		ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
		ramp.colors = PackedColorArray([Color(1.0, 0.95, 0.6), Color(1.0, 0.62, 0.12), Color(1.0, 0.25, 0.04, 0.8), Color(0.5, 0.05, 0.0, 0.0)])
	em.scale_amount_curve = size
	em.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (0.8 if smoke else 0.3)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _dot_tex
	if not smoke:
		m.render_priority = 2   # over the smoke
	q.material = m
	em.mesh = q
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return em


## D-576: the take-off as one flight. The jet gathers speed along the deck and
## keeps it: from there its nose comes up and round, and where it goes is
## its speed along its nose, added up (so nothing stops and starts again).
## `k` 0..1 through the take-off -> (up the screen, height, angle round the loop).
var _takeoff_path: Array = []
const TAKEOFF_STEPS := 240


func _takeoff_at(k: float) -> Vector3:
	if _takeoff_path.is_empty():
		# Its height first (the speed up its nose, added up), then its way over
		# the screen. D-579: the loop is an oval, not a circle: the higher the
		# jet is, the further it travels over the screen, so that it sweeps
		# over the top (where it is big and close) and doesn't hang there;
		# and it turns fastest there.
		var angs: Array = []
		var ups: Array = []
		var vs: Array = []
		var up := 0.0
		var top := 0.0001
		for i in TAKEOFF_STEPS + 1:
			var t := float(i) / TAKEOFF_STEPS
			var u := clampf((t - Sim.TAKEOFF_RUN) / (1.0 - Sim.TAKEOFF_RUN), 0.0, 1.0)
			var ang := TAU * lerpf(u, u * u * (3.0 - 2.0 * u), 0.85)
			var v := minf(t / Sim.TAKEOFF_RUN, 1.0)   # full speed as it leaves the deck
			angs.append(ang)
			ups.append(maxf(up, 0.0))
			vs.append(v)
			up += v * sin(ang)
			top = maxf(top, up)
		var ahead := 0.0
		var rows: Array = []
		for i in TAKEOFF_STEPS + 1:
			rows.append(ahead)
			ahead += float(vs[i]) * cos(float(angs[i])) * (1.0 + LOOP_WIDEN * float(ups[i]) / top)
		var run: float = rows[int(TAKEOFF_STEPS * Sim.TAKEOFF_RUN)]
		var end: float = rows[TAKEOFF_STEPS]
		for i in rows.size():
			var u := clampf((float(i) / TAKEOFF_STEPS - Sim.TAKEOFF_RUN) / (1.0 - Sim.TAKEOFF_RUN), 0.0, 1.0)
			# It ends back on its line: that drift is eased in and out over the loop.
			var x := (float(rows[i]) - end * smoothstep(0.45, 1.0, u)) * RUN_REACH / run
			_takeoff_path.append(Vector3(x, float(ups[i]) / top * LOOP_PEAK, float(angs[i])))
	var f := clampf(k, 0.0, 1.0) * TAKEOFF_STEPS
	var i0 := mini(int(f), TAKEOFF_STEPS - 1)
	return (_takeoff_path[i0] as Vector3).lerp(_takeoff_path[i0 + 1], f - i0)


func _animate_player(delta: float) -> void:
	var playing := _phase == "play" or _phase == "over" or _phase == "tutorial"
	# The afterburner (D-553): a flash and a long flame when the speed changes.
	_burn = maxf(0.0, _burn - delta * 0.8)
	var burning := false
	for i in mini(sim.pilots.size(), _rigs.size()):
		_use(i)
		if _animate_jet(delta, playing):
			burning = true
	_use(_lead_i())
	if _rigs.size() > 1 and sim.pilots.size() < 2:
		(_rigs[1]["_player"] as Node3D).visible = false
	# D-724: and the cockpit's alarm sounds (the crash's), over and over, until
	# the jet goes down or has a shield back.
	if burning:
		if not (is_instance_valid(_low_alarm) and _low_alarm.playing and _low_alarm.stream == _low_stream):
			_low_alarm = _sfx("ss_alarm")
			_low_stream = _low_alarm.stream if _low_alarm != null else null
	elif _low_alarm != null:
		if is_instance_valid(_low_alarm) and _low_alarm.playing and _low_alarm.stream == _low_stream:
			_low_alarm.stop()
		_low_alarm = null
	_animate_zone(playing)


## One jet (the one in `_use`). True while it burns: nearly out of shield.
func _animate_jet(delta: float, playing: bool) -> bool:
	# (0.22: the model's wheels are that far under its middle, D-574.)
	var deck_y := GROUND_Y + float(DECK_Y[sim.zone]) * KG + 0.22
	var y := lerpf(deck_y, 0.0, sim.air)   # D-906: its own height
	_player.visible = playing and sim.alive
	var size := ((CAM_HEIGHT - y) / CAM_HEIGHT) * lerpf(0.82, 1.0, sim.air) * PLANE_SIZE
	# D-574: the take-off is a loop: off the deck, up to the camera, over on
	# its back at the top and down to the height it fights at.
	_loop = 0.0
	var ahead := 0.0
	if sim.state == Sim.State.TAKEOFF:
		var at := _takeoff_at(sim.state_t / Sim.TAKEOFF_TIME)
		ahead = at.x
		y += at.y   # (not made up for in its size: it really comes close)
		_loop = at.z
	# D-604: up it goes to drop a bomb (not made up for in its size either).
	y += sim.bomb_up * BOMB_CLIMB_H
	var climb_rate := (sim.bomb_up - _bomb_up_was) / maxf(delta, 0.0001)
	_bomb_up_was = sim.bomb_up
	# D-612: and it rolls right round, once, on the way up (D-609 had it loop).
	var bomb_roll := -1.0
	if sim.bomb_t > 0.0 and sim.bomb_elapsed() < Sim.BOMB_CLIMB:
		bomb_roll = sim.bomb_elapsed() / Sim.BOMB_CLIMB
	# D-614: the climb is half a wide circle in the plane it rolls in: out to
	# one side (the one with more room) and back over where it was, at the top.
	var swing := 0.0
	if sim.bomb_t > 0.0 and sim.bomb_elapsed() < Sim.BOMB_CLIMB:
		if sim.bomb_elapsed() <= delta * 1.5 or _bomb_side == 0.0:
			_bomb_side = -1.0 if sim.player_x > sim.view_x else 1.0
		swing = _bomb_side * BOMB_SWING * sin(PI * sim.bomb_elapsed() / Sim.BOMB_CLIMB)
	elif sim.bomb_t <= 0.0:
		_bomb_side = 0.0
	_player.position = _to_world(Vector2(sim.player_x + swing, sim.player_y - ahead), y)
	_player.scale = Vector3.ONE * size
	_player.rotation.y = -sim.deck_yaw   # D-610: on a deck it points the way it rolls
	# Banks into its turns; blinks while it can't be hurt.
	if bomb_roll >= 0.0:
		_jet.rotation.z = -(_bomb_side if _bomb_side != 0.0 else 1.0) * TAU * smoothstep(0.0, 1.0, bomb_roll)
	elif sim.roll_t > 0.0:   # D-558: one full turn about its nose
		var rk := 1.0 - sim.roll_t / Sim.ROLL_TIME
		_jet.rotation.z = -sim.roll_dir * TAU * 2.0 * smoothstep(0.0, 1.0, rk)   # D-658: two turns
	else:
		_jet.rotation.z = lerp_angle(_jet.rotation.z, -sim.player_vx / Sim.PLAYER_MAX_SPEED * 0.75, minf(1.0, delta * 12.0))
	# D-645: red lightning over it for as long as the roll lasts.
	var rolling := sim.roll_t > 0.0 and bomb_roll < 0.0
	if rolling != _roll_lit:
		_roll_lit = rolling
		if _roll_mat == null:
			_roll_mat = ShaderMaterial.new()
			_roll_mat.shader = ROLL_SHADER
		for c in _jet.find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).material_overlay = _roll_mat if rolling else null
	# D-852: and an energy bubble round it: it swells out as the roll starts, and
	# flickers through the last fifth of it (the jet is about to be open to hits again).
	_roll_bubble.visible = rolling
	if rolling:
		var bk := 1.0 - sim.roll_t / Sim.ROLL_TIME
		var a := smoothstep(0.0, 0.08, bk) * (1.0 - smoothstep(0.93, 1.0, bk))
		if bk > 0.8:
			a *= 1.0 if fmod(sim.time * 11.0, 1.0) > 0.5 else 0.45
		_roll_bubble.scale = Vector3.ONE * (0.55 + 0.45 * smoothstep(0.0, 0.1, bk))
		var bubble_mat := _roll_bubble.material_override as ShaderMaterial
		bubble_mat.set_shader_parameter("alpha", a)
		var dirs := PackedVector3Array()
		var ages := PackedFloat32Array()
		for hi in range(_roll_hits.size() - 1, -1, -1):
			_roll_hits[hi][1] = float(_roll_hits[hi][1]) + delta
			if float(_roll_hits[hi][1]) >= ROLL_HIT_TIME:
				_roll_hits.remove_at(hi)
		for hi in ROLL_HIT_MAX:
			dirs.append(_roll_hits[hi][0] if hi < _roll_hits.size() else Vector3.UP)
			ages.append(float(_roll_hits[hi][1]) / ROLL_HIT_TIME if hi < _roll_hits.size() else 1.0)
		bubble_mat.set_shader_parameter("hit_dir", dirs)
		bubble_mat.set_shader_parameter("hit_age", ages)
	else:
		_roll_hits.clear()
	# It blinks while it can't be hurt: after a respawn or a bomb, and through a roll (D-562).
	# (Not while it is up dropping a bomb, D-606: it is seen over the blast all the time.)
	var safe := sim.bomb_t <= 0.0 and sim.cur.lance_t <= 0.0 and (sim.roll_t > 0.0 or (sim.safe_t > 0.0 and sim.state == Sim.State.PLAY))
	_jet.visible = not safe or fmod(sim.time, 0.14) < 0.09
	var thrust := 0.55 + 0.1 * sin(sim.time * 50.0)
	if sim.state == Sim.State.TAKEOFF:
		thrust = 1.3 + 0.2 * sin(sim.time * 60.0)
	elif sim.state == Sim.State.LANDED:
		thrust = 0.0
	elif sim.state == Sim.State.LANDING:
		thrust *= 1.0 - 0.7 * clampf(sim.state_t / Sim.LANDING_TIME, 0.0, 1.0)
	thrust += _burn * (1.6 + 0.3 * sin(sim.time * 70.0))
	for f in _flames:
		var fl: MeshInstance3D = f
		_set_plume(fl, float(JET_NOZZLE[_jet_kind].z), thrust * 1.5, 1.0 + _burn * 1.2)
	# Hit: turbulence (D-564): the nose dips and lifts a few degrees, twice, dying away.
	_jet_shake = maxf(0.0, _jet_shake - delta)
	var wob := _jet_shake / JET_WOBBLE_TIME
	_jet.rotation.x = deg_to_rad(JET_WOBBLE_DEG) * sin((1.0 - wob) * TAU * 2.0) * wob + _loop \
		+ clampf(climb_rate * 0.3, -0.45, 0.9)   # D-604: nose up as it climbs, down as it comes back
	# Nearly out of shield: the wings burn and smoke.
	var burning := playing and sim.alive and sim.alt > 0.5 and sim.shield < Sim.SHIELD_LOW
	for em in _wing_fires:
		(em as CPUParticles3D).emitting = burning
		(em as CPUParticles3D).gravity = Vector3(0.0, 0.0, sim.speed * 2.0)
	var charging := sim.bomb_hold > 0.0
	_charge_ring.visible = charging
	if charging:
		_charge_mat.set_shader_parameter("arc", sim.bomb_hold / Sim.BOMB_HOLD)
	# D-906: the wingmen do not land (the carrier's tower is in their way): they
	# stay up, fly on ahead over the zone, and join it again after its take-off.
	var away := 0.0
	if sim.state == Sim.State.LANDING:
		away = smoothstep(0.35, 0.75, sim.state_t / Sim.LANDING_TIME)
	var grounded := sim.state == Sim.State.LANDED or away >= 1.0 \
		or (sim.state == Sim.State.TAKEOFF and sim.state_t < Sim.TAKEOFF_TIME * 0.85)
	for i in _kicks.size():
		var k: Node3D = _kicks[i]
		_kick_show[i] = move_toward(_kick_show[i], 1.0, delta * 2.5) if sim.kicks[i] and not grounded else 0.0   # D-573: shot down, it is gone at once
		k.visible = _kick_show[i] > 0.01
		var side := -1.0 if i == 0 else 1.0
		# They fly in from behind and hold station off each wing.
		k.position = Vector3(side * Sim.SIDEKICK_X, 0.0, lerpf(6.0, Sim.SIDEKICK_Y, _kick_show[i]))
		if sim.state == Sim.State.LANDING:
			k.position += Vector3(0.0, maxf(0.0, -y) / size, -26.0 * away)
		# (After a barrel roll the jet's own angle is a whole turn on: D-579.)
		k.rotation.z = _jet.rotation.z if sim.roll_t > 0.0 else wrapf(_jet.rotation.z, -PI, PI) * 0.8
		k.rotation.x = _jet.rotation.x   # D-573: they pitch with the jet
		# D-658: on its last hit it trails smoke.
		if k.visible and away == 0.0 and int(sim.kick_hp[i]) == 1 and playing and Engine.get_process_frames() % 4 == 0:
			_hit_fx.smoke_at(_to_world(Vector2(sim.player_x + side * Sim.SIDEKICK_X, sim.player_y + Sim.SIDEKICK_Y + 0.2), 0.3),
				1, Color(0.16, 0.16, 0.18, 0.6), 0.5, 0.35)
	return burning


func _animate_zone(playing: bool) -> void:
	# The landing zone, a carrier or a strip (D-552): it stays where it is on
	# the ground, under the jet at take-off and coming up the screen to land on.
	var on_screen := playing and sim.carrier_y > -34.0 and sim.carrier_y < Sim.HALF_H + 22.0
	_carrier.visible = on_screen and sim.zone == "carrier"
	for i in _deck_jets.size():   # D-610: a jet on a lift for each spare one (two lifts)
		(_deck_jets[i] as Node3D).visible = i < _spares()
	_strip.visible = on_screen and sim.zone == "strip"
	for i in _strip_jets.size():   # D-628: a jet at a hangar's door for each spare one (three hangars)
		(_strip_jets[i] as Node3D).visible = i < _spares()
	_carrier.position = _zone_at
	_strip.position = _zone_at
	_animate_land_lights(on_screen)


## D-727: a strip of lights on the deck, along the line of a perfect landing:
## they run up it one after the other, to the landing spot, while the jet
## comes in.
const LAND_LIGHTS := 7
const LAND_LIGHT_GAP := 0.42      # between two of them, along the deck
const LAND_LIGHT_RATE := 14.0     # lights a second
const LAND_LIGHT_ON := Color(0.6, 2.6, 1.0)
const LAND_LIGHT_OFF := Color(0.05, 0.22, 0.1)
var _land_lights: Node3D
var _land_light_mats: Array = []


func _animate_land_lights(on_screen: bool) -> void:
	if _land_lights == null:
		_land_lights = Node3D.new()
		_land_lights.scale = Vector3.ONE * KG
		_root.add_child(_land_lights)
		var quad := PlaneMesh.new()
		quad.size = Vector2(0.16, 0.16)
		for i in LAND_LIGHTS:
			var m := MeshInstance3D.new()
			m.mesh = quad
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = LAND_LIGHT_OFF
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.position = Vector3(0.0, 0.0, (LAND_LIGHTS - 1 - i) * LAND_LIGHT_GAP)   # 0: the farthest astern... the last is on the spot
			_land_lights.add_child(m)
			_land_light_mats.append(mat)
	_land_lights.visible = on_screen and sim.state == Sim.State.LANDING
	if not _land_lights.visible:
		return
	var spot: Vector2 = Sim.ZONE_LAND[sim.zone]
	_land_lights.position = _zone_at + Vector3(spot.x, float(DECK_Y[sim.zone]) + 0.05, spot.y) * KG
	var head := fmod(Time.get_ticks_msec() / 1000.0 * LAND_LIGHT_RATE, LAND_LIGHTS + 3.0)
	for i in LAND_LIGHTS:
		var behind := head - i   # how long ago the run passed this one, in lights
		var k := clampf(1.0 - behind / 3.0, 0.0, 1.0) if behind >= 0.0 else 0.0
		(_land_light_mats[i] as StandardMaterial3D).albedo_color = LAND_LIGHT_OFF.lerp(LAND_LIGHT_ON, k)


func _animate_bullets() -> void:
	var n := 0
	var back := 0
	var back_shells := 0
	var lances := 0
	var homes := 0
	var n2 := 0
	var lances2 := 0
	for s in sim.shots:
		var v: Vector2 = s.vel
		var tf := Transform3D(Basis(Vector3.UP, -atan2(v.x, -v.y)), _to_world(s.pos, 0.15))
		if s.has("back"):   # D-680, D-691
			tf.origin = _to_world(s.pos, 0.5)   # (as high as the enemy's bullets fly)
			if str(s.get("of", "")) == "shell":
				if back_shells < _mm_back_shells.instance_count:
					_mm_back_shells.set_instance_transform(back_shells, tf)
					back_shells += 1
			elif back < _mm_back.instance_count:
				_mm_back.set_instance_transform(back, tf)
				back += 1
		elif s.has("home"):   # D-884 (D-907: either player's)
			if homes < _mm_home.instance_count:
				_mm_home.set_instance_transform(homes, tf)
				homes += 1
		elif int(s.get("by", 0)) == 1:   # D-777: the second player's
			if s.has("lance"):
				if lances2 < _mm_lance2.instance_count:
					tf.basis = tf.basis.scaled(Vector3(0.7 + 0.3 * float(s.dmg), 1.0, 1.0))
					_mm_lance2.set_instance_transform(lances2, tf)
					lances2 += 1
			elif n2 < _mm_shots2.instance_count:
				_mm_shots2.set_instance_transform(n2, tf)
				n2 += 1
		elif s.has("lance"):   # D-769: wider the harder it hits
			if lances < _mm_lance.instance_count:
				tf.basis = tf.basis.scaled(Vector3(0.7 + 0.3 * float(s.dmg), 1.0, 1.0))
				_mm_lance.set_instance_transform(lances, tf)
				lances += 1
		elif n < _mm_shots.instance_count:
			_mm_shots.set_instance_transform(n, tf)
			n += 1
	_mm_shots.visible_instance_count = n
	_mm_lance.visible_instance_count = lances
	_mm_home.visible_instance_count = homes
	_mm_shots2.visible_instance_count = n2
	_mm_lance2.visible_instance_count = lances2
	_mm_back.visible_instance_count = back
	_mm_back_shells.visible_instance_count = back_shells
	var balls := 0
	var shells := 0
	for b in sim.bullets:
		var at := _to_world(b.pos, 0.5)
		if b.kind == "shell":
			if shells < _mm_shells.instance_count:
				var sv: Vector2 = b.vel
				_mm_shells.set_instance_transform(shells, Transform3D(Basis(Vector3.UP, -atan2(sv.x, -sv.y)), at))
				shells += 1
		elif balls < _mm_balls.instance_count:
			var bv: Vector2 = b.vel   # nose first (D-585)
			_mm_balls.set_instance_transform(balls, Transform3D(Basis(Vector3.UP, -atan2(bv.x, -bv.y)), at))
			balls += 1
	_mm_balls.visible_instance_count = balls
	_mm_shells.visible_instance_count = shells
	# Homing missiles (D-554), each with a thin trail of smoke.
	var rockets := mini(sim.rockets.size(), _mm_rockets.instance_count)
	_mm_rockets.visible_instance_count = rockets
	for i in rockets:
		var r: Dictionary = sim.rockets[i]
		var v: Vector2 = r.vel
		var at := _to_world(r.pos, 0.2)
		_mm_rockets.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -atan2(v.x, -v.y)), at) * _rocket_fix)
		_hit_fx.puff(at, Vector3.ZERO, Color(0.9, 0.9, 0.95, 0.35), 0.3, Vector2(0.7, 1.6), 0.35, 0.0, 0.0)


# --- HUD and DMD -----------------------------------------------------------------------
## The TABLE shows only what is needed without looking away: bombs (bottom
## left of the field), jets left (bottom right) and the boss's health (top).
## Every slot is always there, lit or dark (pillar 6). The score is on the DMD.
## D-851: HOW TO PLAY's pictures of the player's panel, painted by the HUD
## itself (`Hud.paint_full`), so they are the panel's own icons.
## One part of it (`part`: a rectangle of the panel), showing what the player
## has right now, on a dark plate.
class HudPart extends Control:
	const PARTS := {
		"shield": Rect2(12.0, 0.0, 278.0, 56.0), "jets": Rect2(290.0, -2.0, 132.0, 60.0),
		"bombs": Rect2(12.0, 56.0, 136.0, 48.0), "gun": Rect2(152.0, 56.0, 120.0, 48.0), "rolls": Rect2(282.0, 56.0, 140.0, 48.0),
	}
	var hud: Hud
	var part := Rect2()
	var zoom := 1.6
	var sample := {}   # shown when the HUD has no player yet

	func _init(of: Hud, which: String, z: float = 1.6) -> void:
		hud = of
		part = PARTS[which]
		zoom = z
		custom_minimum_size = part.size * zoom + Vector2(16.0, 12.0)
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _process(_delta: float) -> void:
		queue_redraw()   # (it follows the game: a roll recharging, a bomb gone)

	func _draw() -> void:
		draw_style_box(_plate(), Rect2(Vector2.ZERO, size))
		var d: Dictionary = hud.pl[0] if not hud.pl.is_empty() else sample
		if d.is_empty():
			return
		draw_set_transform((size - part.size * zoom) * 0.5 - part.position * zoom, 0.0, Vector2(zoom, zoom))
		hud.paint_full(self, d, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	static func _plate() -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.05, 0.1, 0.85)
		sb.border_color = Color(0.45, 0.6, 0.85, 0.5)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		return sb


## D-851: the whole panel, big, each of its parts named: a line from the name to the part.
class PanelGuide extends Control:
	const ZOOM := 1.7
	const TOP := 120.0      # room over the panel for the top row's names
	const BOTTOM := 96.0    # and under it for the bottom row's
	const NAME_PX := 36
	const SAMPLE := {"shield": 3.0, "cap": 3, "spare": 2, "bombs": 3, "weapon": 3, "weapon_t": 0.0, "rolls": 2, "roll_max": 3, "out": false}
	var hud: Hud
	## [name, the part's middle on the panel, above (true) or below, the name's middle x on the panel]
	var names: Array = []

	func _init(of: Hud, texts: Dictionary) -> void:
		hud = of
		names = [
			[texts.shield, Vector2(151.0, 8.0), true, 120.0], [texts.jets, Vector2(338.0, 8.0), true, 345.0],
			[texts.bombs, Vector2(78.0, 98.0), false, 45.0], [texts.gun, Vector2(214.0, 98.0), false, 214.0], [texts.rolls, Vector2(350.0, 98.0), false, 385.0],
		]
		var pn := Hud.PANEL
		custom_minimum_size = Vector2((pn.x + 28.0) * ZOOM + 160.0, TOP + (pn.y + 26.0) * ZOOM + BOTTOM)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _draw() -> void:
		var pn := Hud.PANEL
		var base := Vector2((size.x - pn.x * ZOOM) * 0.5, TOP)
		hud.paint_frame(self, base, ZOOM, pn)
		hud.paint_full(self, SAMPLE, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var font: Font = hud._font
		var yellow := Color(1.0, 0.85, 0.25)
		for n in names:
			var at: Vector2 = base + (n[1] as Vector2) * ZOOM
			var above: bool = n[2]
			var mid_x: float = base.x + float(n[3]) * ZOOM
			var line_y := 58.0 if above else size.y - 52.0   # where the name's line starts
			var text_y := 40.0 if above else size.y - 12.0   # the name's baseline
			draw_line(Vector2(mid_x, line_y), at, Color(0, 0, 0, 0.8), 7.0, true)
			draw_line(Vector2(mid_x, line_y), at, yellow, 3.0, true)
			draw_circle(at, 7.0, Color(0, 0, 0, 0.8))
			draw_circle(at, 5.0, yellow)
			var w := font.get_string_size(str(n[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX).x
			var pos := Vector2(clampf(mid_x - w * 0.5, 0.0, size.x - w), text_y)
			draw_string_outline(font, pos, str(n[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX, 8, Color(0, 0, 0, 0.85))
			draw_string(font, pos, str(n[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX, Color.WHITE)


class Hud extends Control:
	const SIDE_COLOUR := Color(0.02, 0.03, 0.07)
	## D-805: the director's paintings beside the field (left, right), where it
	## was plain dark: each fills its side, cut to its shape from the middle.
	const WALLS := ["res://assets/textures/shmup/wall1.jpg", "res://assets/textures/shmup/wall2.jpg"]
	const WALL_SHADE := Color(0.85, 0.85, 0.85)   # a touch darker, so the field stands out
	var _walls: Array = []
	var bombs := 0
	var max_bombs := 5
	var shield := 3.0
	var shield_cap := 3
	var spare := 0              # D-590: jets in reserve
	var rolls := 0              # D-644, D-661: the barrel rolls in hand
	var roll_max := 1
	var bosses: Array = []      # D-857: each boss's health (0 to 1), left first
	var top := 0.0              # D-722: what the DMD covers at the top (single screen), in px
	var field_w := 1080.0
	var shown := false
	var blips: Array = []       # the radar (D-556): [x, y, 0 air / 1 ground / 2 boss], in field units
	var view_x := 0.0
	var player_x := 0.0
	var player_on := true
	var player_y := 4.8   # D-701
	var dmd_mid := -1.0         # D-781: the middle of the DMD's height when it lies at the bottom, or -1
	var two := false            # D-777: two players: `pl` has what each one's panel shows
	var pl: Array = []
	const RADAR := Rect2(30.0, 112.0, 210.0, 210.0)

	# D-778: the director's panel: a dark grid edged in the player's colour, and
	# its icons, cut from the picture (the old bomb panel and shield plate are gone).
	const PANEL := Vector2(430.0, 104.0)       # drawn 1.3 times this for two players, 1.5 for one (1.0 beside the DMD)
	var _frame: StyleBoxTexture                # the metal frame of the old shield plate (D-621), closed
	var _cell_full: Texture2D
	var _cell_low: Texture2D
	var _cell_empty: Texture2D
	var _gun_on: Texture2D
	var _gun_tex := {}   # D-884: the steps' flames in each gun's colour
	var _gun_off: Texture2D


	## D-884: the picture with its hue turned to `hue` (orange flames to blue or green).
	func _hued(tex: Texture2D, hue: float) -> Texture2D:
		var img := tex.get_image()
		if img == null:
			return tex
		if img.is_compressed():
			img.decompress()
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.s > 0.05:
					c.h = fposmod(c.h + hue - 0.07, 1.0)
					img.set_pixel(x, y, c)
		return ImageTexture.create_from_image(img)
	var _bomb_on: Texture2D
	var _bomb_off: Texture2D
	var _font: Font
	var _life_icon: Texture2D                  # D-629: the director's toy jet, three-quarter view
	var _roll_icon: Texture2D                  # D-644: the director's hurricane

	## D-805: a painting covering `r` (cut from its middle to `r`'s shape), with a
	## soft shadow along the field's edge.
	func _draw_wall(i: int, r: Rect2) -> void:
		if _walls.is_empty():
			for path in WALLS:
				_walls.append(load(path))
		var tex: Texture2D = _walls[i]
		if tex == null:
			draw_rect(r, SIDE_COLOUR)
			return
		var ts := Vector2(tex.get_size())
		var k := maxf(r.size.x / ts.x, r.size.y / ts.y)
		var src_size := r.size / k
		var src := Rect2((ts - src_size) * 0.5, src_size)
		draw_texture_rect_region(tex, r, src, WALL_SHADE)
		var w := minf(r.size.x, 40.0 * size.y / 1080.0)
		var edge_x := r.end.x - w if i == 0 else r.position.x
		var dark := Color(0.0, 0.0, 0.0, 0.7)
		var clear := Color(0.0, 0.0, 0.0, 0.0)
		var cols := PackedColorArray([clear, dark, dark, clear]) if i == 0 else PackedColorArray([dark, clear, clear, dark])
		draw_polygon(PackedVector2Array([Vector2(edge_x, 0.0), Vector2(edge_x + w, 0.0), Vector2(edge_x + w, r.size.y), Vector2(edge_x, r.size.y)]), cols)


	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var dir := "res://assets/textures/shmup/hud/"
		_frame = StyleBoxTexture.new()
		_frame.texture = load(dir + "panel_frame.png")
		_frame.texture_margin_left = 200.0
		_frame.texture_margin_right = 200.0
		_frame.texture_margin_top = 100.0
		_frame.texture_margin_bottom = 100.0
		_cell_full = load(dir + "cell_full.png")
		_cell_low = load(dir + "cell_low.png")
		_cell_empty = load(dir + "cell_empty.png")
		_gun_on = load(dir + "gun_on.png")
		_gun_tex = {"P": _gun_on, "D": _hued(_gun_on, 0.6), "G": _hued(_gun_on, 0.33)}
		_gun_off = load(dir + "gun_off.png")
		_bomb_on = load(dir + "bomb_on.png")
		_bomb_off = load(dir + "bomb_off.png")
		_life_icon = load(dir + "life_icon.png")
		_font = load("res://assets/fonts/pinpixel.ttf")
		_roll_icon = load(dir + "roll_icon.png")

	## D-618: a bar like Turbo Run's damage bar (D-492): see-through, a metal
	## frame of three rims (7 px) and a fill that is not quite solid.
	func _bar(r: Rect2, fill: float, col: Color, back: Color = Color(0, 0, 0, 0)) -> void:
		var inner := r.grow(-7.0)
		if back.a > 0.0:
			draw_rect(inner, back)
		if fill > 0.0:
			draw_rect(Rect2(inner.position, Vector2(inner.size.x * clampf(fill, 0.0, 1.0), inner.size.y)), Color(col, 0.68))
		var inset := 0.0
		for rim in [[2.0, Color(0.07, 0.07, 0.1)], [3.0, Color(0.86, 0.89, 0.94)], [2.0, Color(0.42, 0.46, 0.54)]]:
			var w: float = rim[0]
			draw_rect(r.grow(-(inset + w * 0.5)), rim[1], false, w)
			inset += w

	func _draw() -> void:
		# D-555: the game is drawn in its 9:16 slice only. On a screen wider than
		# that, what lies beside the slice is covered.
		var side := (size.x - field_w) * 0.5
		if side > 0.5:
			_draw_wall(0, Rect2(0.0, 0.0, side, size.y))
			_draw_wall(1, Rect2(size.x - side, 0.0, side, size.y))
		if not shown:
			return
		# Drawn for a 1080-wide field and scaled to the field's real width (a
		# landscape single screen has a much narrower one).
		var k := size.y / 1920.0
		var fw := field_w / k   # D-729: 1080, or the whole field's width
		draw_set_transform(Vector2(size.x * 0.5 - field_w * 0.5, 0.0), 0.0, Vector2(k, k))
		var h := size.y / k
		for i in pl.size():
			_draw_pilot(i, fw, h)
		if fw < 1090.0:   # D-729: the whole field is on screen: no radar
			_draw_radar()
		# D-857: two bosses, two bars side by side, each over its own half.
		var n := bosses.size()
		for i in n:
			var w := 864.0 if n == 1 else 420.0
			var bx := fw * 0.5 - 432.0 + (444.0 * i if n > 1 else 0.0)
			var life := float(bosses[i])
			_bar(Rect2(bx, 54.0 + top, w, 38.0), life, Color(1.0, 0.06, 0.06).lerp(Color(1.0, 0.85, 0.2), clampf(life, 0.0, 1.0)))


	func _zoom(fw: float) -> float:
		if _compact(fw):
			return COMPACT_ZOOM
		return 1.3 if two else (1.0 if fw > 1090.0 else 1.5)


	## D-808: two players on a narrow screen (the radar's, D-729): the two full
	## panels don't fit side by side, so each is a smaller, simpler one.
	const COMPACT := Vector2(300.0, 104.0)
	const COMPACT_ZOOM := 1.55

	func _compact(fw: float) -> bool:
		return two and fw < 1090.0

	func _panel(fw: float) -> Vector2:
		return COMPACT if _compact(fw) else PANEL


	## The panel's top left (in the 1080-wide units), for player i (player 2's mirrors the first's).
	func _corner(i: int, fw: float, h: float, z: float) -> Vector2:
		# (The frame reaches 14 beyond the panel at the sides, 31 above it and 26 below.)
		var pn := _panel(fw)
		var corner := Vector2(8.0 + 14.0 * z if i == 0 else fw - 8.0 - (pn.x + 14.0) * z, h - 4.0 - (pn.y + 26.0) * z)
		if dmd_mid >= 0.0 and not two:   # D-781: level with the DMD beside it (the frame's middle is 2.5 above the panel's)
			corner.y = dmd_mid - (pn.y * 0.5 - 2.5) * z
		return corner


	## D-801: player i's panel with its frame, in this control's pixels (player
	## 2's place too before they join).
	func slot_rect(i: int) -> Rect2:
		var k := size.y / 1920.0
		var fw := field_w / k
		var h := size.y / k
		var z := _zoom(fw)
		var base := Vector2(size.x * 0.5 - field_w * 0.5, 0.0) + _corner(i, fw, h, z) * k
		var r := Rect2(base + Vector2(-14.0, -31.0) * z * k, (_panel(fw) + Vector2(28.0, 57.0)) * z * k)
		if i == 1 and not two and fw < 1090.0:
			# D-812: one player on a narrow screen: player 2's place is what is
			# left right of player 1's panel (theirs would lie over it).
			var p1 := slot_rect(0)
			var right := size.x * 0.5 + field_w * 0.5 - 8.0 * k
			r = Rect2(Vector2(p1.end.x + 8.0 * k, p1.position.y), Vector2(maxf(right - p1.end.x - 8.0 * k, 1.0), p1.size.y))
		return r


	## D-777, D-778: a player's panel, after the director's picture: bottom left
	## (and bottom right for player 2), a dark grid edged in the player's colour.
	## Top row: the shield's three cells and the gun's level; under it the bombs,
	## the rolls and the spare jets. Every slot is always there, lit or dark (pillar 6).
	func _draw_pilot(i: int, fw: float, h: float) -> void:
		var d: Dictionary = pl[i]
		var k := size.y / 1920.0
		# One player on a wide screen: small enough to stay left of the see-through DMD (D-729).
		var z := _zoom(fw)
		var corner := _corner(i, fw, h, z)
		var base := Vector2(size.x * 0.5 - field_w * 0.5, 0.0) + corner * k
		var dim := 0.35 if d.out else 1.0
		var lit := Color(1, 1, 1, dim)
		var col: Color = d.col
		# The frame, 0.3 of its picture's size; its glass is half see-through.
		var pn := _panel(fw)
		paint_frame(self, base, k * z, pn)
		if two:   # a bar in the player's colour
			draw_rect(Rect2(2.0, 8.0, 8.0, pn.y - 16.0), Color(col, 0.9 * dim))
		if _compact(fw):
			_draw_compact(d, dim, fw)
			return
		paint_full(self, d, dim)
		draw_set_transform(Vector2(size.x * 0.5 - field_w * 0.5, 0.0), 0.0, Vector2(k, k))


	## The panel's frame (0.3 of its picture's size; its glass is half see-through)
	## and the faint grid on the glass, on `ci`, the panel's top left at `base`,
	## `s` times its size. Leaves `ci` set to draw the panel's contents.
	func paint_frame(ci: CanvasItem, base: Vector2, s: float, pn: Vector2) -> void:
		ci.draw_set_transform(base, 0.0, Vector2(s * 0.3, s * 0.3))
		ci.draw_style_box(_frame, Rect2(Vector2(-14.0, -31.0) / 0.3, (pn + Vector2(28.0, 57.0)) / 0.3))
		ci.draw_set_transform(base, 0.0, Vector2(s, s))
		var line := Color(0.3, 0.4, 0.6, 0.16)
		var cols := int(pn.x / PANEL.x * 50.0)
		for gx in range(1, cols):
			ci.draw_line(Vector2(gx * pn.x / cols, 0.0), Vector2(gx * pn.x / cols, pn.y), line, -1.0)
		for gy in range(1, 12):
			ci.draw_line(Vector2(0.0, gy * pn.y / 12.0), Vector2(pn.x, gy * pn.y / 12.0), line, -1.0)


	## D-851: what stands on a full panel, painted on `ci` (this HUD, or the
	## HOW TO PLAY's pictures of it) at the panel's own size: the caller sets the transform.
	func paint_full(ci: CanvasItem, d: Dictionary, dim: float) -> void:
		var lit := Color(1, 1, 1, dim)
		# The shield: a cell for each level, as full as it is; red when nearly out,
		# its frame dark red when the level is lost.
		var low: bool = float(d.shield) < Sim.SHIELD_LOW
		# D-782: the top row is the shield's, big, with the jets in reserve as a
		# jet and a number beside it; the bottom row the bombs, the gun and the rolls.
		var cell := Vector2(86.0, 50.0)
		var tex := _cell_low if low else _cell_full
		for sl in Sim.SHIELD_LEVELS:
			var at := Vector2(16.0 + sl * 90.0, 3.0)
			ci.draw_texture_rect(_cell_empty, Rect2(at, cell), false, Color(0.75, 0.2, 0.2, dim) if sl >= int(d.cap) else lit)
			var fill := clampf(float(d.shield) - sl, 0.0, 1.0)
			if fill > 0.0:
				var u := 1.0 if fill >= 1.0 else 0.07 + fill * 0.86   # the glass is 7 % in from each end
				ci.draw_texture_rect_region(tex, Rect2(at, Vector2(cell.x * u, cell.y)),
					Rect2(Vector2.ZERO, Vector2(tex.get_width() * u, tex.get_height())), lit)
		# The jets in reserve: the jet, and how many.
		ci.draw_texture_rect(_life_icon, Rect2(292.0, -2.0, 60.0, 60.0), false, lit)
		var count := "x%d" % int(d.spare)
		ci.draw_string_outline(_font, Vector2(356.0, 42.0), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 6, Color(0, 0, 0, 0.8 * dim))
		ci.draw_string(_font, Vector2(356.0, 42.0), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 1, dim) if int(d.spare) > 0 else Color(1.0, 0.3, 0.25, dim))
		for bi in max_bombs:
			var br := Rect2(18.0 + bi * 25.0, 60.0, 19.8, 40.0)
			if bi < int(d.bombs):
				ci.draw_texture_rect(_bomb_on, br, false, lit)
			else:   # an empty place: the bomb's dark shape under its outline
				ci.draw_texture_rect(_bomb_on, br, false, Color(0.0, 0.0, 0.04, 0.45 * dim))
				ci.draw_texture_rect(_bomb_off, br, false, lit)
		# The gun's level: steps, in flames up to it.
		for wl in Sim.MAX_WEAPON:
			var tall := 16.0 + wl * 6.0
			var x := 160.0 + wl * 22.0
			ci.draw_texture_rect(_gun_off, Rect2(x, 100.0 - tall, 17.0, tall), false, lit)
			if wl < int(d.weapon):
				if wl == Sim.MAX_WEAPON - 1:   # D-594: the top level's time, running down
					tall *= clampf(float(d.weapon_t) / Sim.TOP_WEAPON_TIME, 0.1, 1.0)
				ci.draw_texture_rect(_gun_tex.get(d.get("gun", "P"), _gun_on), Rect2(x, 100.0 - tall, 17.0, tall), false, lit)
		# The rolls: the hurricane for each in hand, a dark dot for each that is not.
		for ri in int(d.roll_max):
			var c := Vector2(308.0 + ri * 42.0, 80.0)
			if ri < int(d.rolls):
				ci.draw_texture_rect(_roll_icon, Rect2(c - Vector2(19, 19), Vector2(38, 38)), false, lit)
			else:
				ci.draw_circle(c, 12.0, Color(0.2, 0.2, 0.32, 0.65 * dim))


	## D-808: the simpler panel: the shield's three cells and the jets in reserve
	## on top; under them how many bombs and rolls are in hand (an icon and a
	## number, not a place each) and the gun's steps, smaller.
	func _draw_compact(d: Dictionary, dim: float, fw: float) -> void:
		var k := size.y / 1920.0
		var lit := Color(1, 1, 1, dim)
		var low: bool = float(d.shield) < Sim.SHIELD_LOW
		var tex := _cell_low if low else _cell_full
		var cell := Vector2(58.0, 34.0)
		for sl in Sim.SHIELD_LEVELS:
			var at := Vector2(16.0 + sl * 61.0, 10.0)
			draw_texture_rect(_cell_empty, Rect2(at, cell), false, Color(0.75, 0.2, 0.2, dim) if sl >= int(d.cap) else lit)
			var fill := clampf(float(d.shield) - sl, 0.0, 1.0)
			if fill > 0.0:
				var u := 1.0 if fill >= 1.0 else 0.07 + fill * 0.86
				draw_texture_rect_region(tex, Rect2(at, Vector2(cell.x * u, cell.y)),
					Rect2(Vector2.ZERO, Vector2(tex.get_width() * u, tex.get_height())), lit)
		draw_texture_rect(_life_icon, Rect2(200.0, 4.0, 46.0, 46.0), false, lit)
		_count(Vector2(248.0, 40.0), int(d.spare), dim)
		draw_texture_rect(_bomb_on if int(d.bombs) > 0 else _bomb_off, Rect2(18.0, 60.0, 19.8, 40.0), false, lit)
		_count(Vector2(42.0, 92.0), int(d.bombs), dim)
		for wl in Sim.MAX_WEAPON:
			var tall := 14.0 + wl * 5.0
			var x := 108.0 + wl * 16.0
			draw_texture_rect(_gun_off, Rect2(x, 100.0 - tall, 12.0, tall), false, lit)
			if wl < int(d.weapon):
				if wl == Sim.MAX_WEAPON - 1:
					tall *= clampf(float(d.weapon_t) / Sim.TOP_WEAPON_TIME, 0.1, 1.0)
				draw_texture_rect(_gun_tex.get(d.get("gun", "P"), _gun_on), Rect2(x, 100.0 - tall, 12.0, tall), false, lit)
		var rc := Vector2(218.0, 80.0)
		if int(d.rolls) > 0:
			draw_texture_rect(_roll_icon, Rect2(rc - Vector2(17, 17), Vector2(34, 34)), false, lit)
		else:
			draw_circle(rc, 11.0, Color(0.2, 0.2, 0.32, 0.65 * dim))
		_count(Vector2(240.0, 92.0), int(d.rolls), dim)
		draw_set_transform(Vector2(size.x * 0.5 - field_w * 0.5, 0.0), 0.0, Vector2(k, k))


	## "x3" in the panel's font, red at none.
	func _count(at: Vector2, n: int, dim: float) -> void:
		var t := "x%d" % n
		draw_string_outline(_font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 6, Color(0, 0, 0, 0.8 * dim))
		draw_string(_font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 1, 1, dim) if n > 0 else Color(1.0, 0.3, 0.25, dim))


	## The radar (D-556): the whole field, see-through, with a dot for every
	## enemy, the jet, and a darker frame round the slice the screen shows.
	func _draw_radar() -> void:
		var r := RADAR
		r.position.y += top   # D-722
		r.position.x = (field_w / (size.y / 1920.0) - r.size.x) * 0.5   # D-812: centred, clear of both scores
		draw_rect(r, Color(0.0, 0.12, 0.08, 0.28))
		for i in range(1, 4):   # a faint grid
			var g := Color(0.5, 1.0, 0.7, 0.1)
			draw_line(r.position + Vector2(r.size.x * i / 4.0, 0), r.position + Vector2(r.size.x * i / 4.0, r.size.y), g, 1.0)
			draw_line(r.position + Vector2(0, r.size.y * i / 4.0), r.position + Vector2(r.size.x, r.size.y * i / 4.0), g, 1.0)
		var sx := r.size.x / (Sim.HALF_W * 2.0)
		var sy := r.size.y / (Sim.HALF_H * 2.0)
		var view := Rect2(r.position.x + (view_x - Sim.VIEW_HALF + Sim.HALF_W) * sx, r.position.y, Sim.VIEW_HALF * 2.0 * sx, r.size.y)
		draw_rect(view.grow(-2.0), Color(0.0, 0.0, 0.0, 0.55), false, 4.0)
		draw_rect(r, Color(0.5, 1.0, 0.7, 0.45), false, 2.0)
		for b in blips:
			var at := r.position + Vector2((clampf(float(b[0]), -Sim.HALF_W, Sim.HALF_W) + Sim.HALF_W) * sx,
				(clampf(float(b[1]), -Sim.HALF_H, Sim.HALF_H) + Sim.HALF_H) * sy)
			match int(b[2]):
				2: draw_rect(Rect2(at - Vector2(9, 9), Vector2(18, 18)), Color(1.0, 0.2, 0.15, 0.9))
				1: draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.6, 0.15, 0.9))
				_: draw_circle(at, 4.5, Color(1.0, 0.25, 0.2, 0.9))
		if player_on:
			var me := r.position + Vector2((player_x + Sim.HALF_W) * sx, (player_y + Sim.HALF_H) * sy)
			draw_colored_polygon(PackedVector2Array([me + Vector2(0, -8), me + Vector2(6, 6), me + Vector2(-6, 6)]), Color(0.4, 0.8, 1.0, 0.95))


func _build_hud() -> void:
	_flash = ColorRect.new()   # D-609 (under the HUD)
	_flash.color = Color(1.0, 0.5, 0.4, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_table(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud = Hud.new()
	add_to_table(_hud)
	# Everything written on the TABLE is laid out for the 1080 x 1920 slice and
	# scaled with it, so it stays inside it on a wider screen (D-555).
	_ui = Control.new()
	_ui.size = Vector2(1080, 1920)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_table(_ui)
	# Big messages (STAGE 1, WARNING, STAGE CLEAR...), in the upper middle.
	_msg_box = UI.vstack(24)
	_msg = UI.styled_label("", MSG_FONT, 3)
	_sub = UI.styled_label("", MSG_FONT, 1)
	_sub.add_theme_font_size_override("font_size", 46)   # D-639: the metallic font is smaller than the pixel one was
	_msg_box.add_child(_msg)
	_msg_box.add_child(_sub)
	_msg_box.add_child(UI.spacer(520))
	_msg_box.modulate.a = 0.0
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_msg_box)
	# D-644: the score, top right, under the song's line and the boss's bar.
	# Tabular: every figure is as wide as the widest, so it does not jitter.
	_score_label = UI.styled_label("0", MSG_FONT, 2, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_score_label.size = Vector2(700, 70)
	_score_label.position = Vector2(1080 - 20 - 700, 100)
	_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score_label.modulate.a = 0.0
	_ui.add_child(_score_label)
	_score2_label = UI.styled_label("0", MSG_FONT, 2, HORIZONTAL_ALIGNMENT_RIGHT, true)   # D-785: player 2's, green
	_score2_label.size = Vector2(700, 70)
	_score2_label.position = Vector2(1080 - 20 - 700, 100)
	_score2_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_score2_label.modulate.a = 0.0
	_score2_label.material = _green_text()
	_ui.add_child(_score2_label)
	_join_label = UI.styled_label(tr("SS_PRESS_START"), MSG_FONT, 1, HORIZONTAL_ALIGNMENT_CENTER)   # D-796
	_join_label.add_theme_font_size_override("font_size", 46)   # (fits inside a panel's frame)
	_join_label.size = Vector2(600, 70)
	_join_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_join_label.position = _score2_label.position
	_join_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_join_label.modulate.a = 0.0
	_join_label.material = _blue_text()
	_ui.add_child(_join_label)
	_join_label1 = UI.styled_label(tr("SS_PRESS_START"), MSG_FONT, 1, HORIZONTAL_ALIGNMENT_CENTER)
	_join_label1.add_theme_font_size_override("font_size", 46)   # (fits inside a panel's frame)
	_join_label1.size = Vector2(600, 70)
	_join_label1.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_join_label1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_join_label1.modulate.a = 0.0
	_join_label1.material = _blue_text()
	_ui.add_child(_join_label1)


func _say(text: String, sub: String = "", seconds: float = 2.0, blink: bool = false) -> void:
	if _phase == "tutorial":
		return   # D-XXX: the demo's words are the tutorial's
	_msg.text = text
	_sub.text = sub
	_msg_left = seconds
	_msg_blink = blink


func _refresh_status(delta: float) -> void:
	_msg_left = maxf(0.0, _msg_left - delta)
	var a := clampf(_msg_left * 3.0, 0.0, 1.0)
	if _msg_blink and fmod(_msg_left, 0.5) > 0.3:
		a = 0.0
	_msg_box.modulate.a = a
	var b := Vector2(Screens.table_base())
	_hud.field_w = b.y * (Sim.HALF_W / Sim.HALF_H if _wide() else FIELD_PX)
	var k := b.y / 1920.0
	_ui.scale = Vector2(k, k)
	_ui.position = Vector2((b.x - 1080.0 * k) * 0.5, 0.0)
	_hud.shown = _phase == "play" or _phase == "tutorial"
	_hud.bombs = sim.bombs
	_hud.rolls = sim.rolls if sim.alive else 0
	_hud.roll_max = sim.roll_max()
	_score_label.modulate.a = 1.0 if _phase == "play" or _phase == "tutorial" else 0.0
	var two_scores := _two and sim.pilots.size() > 1
	var score_left := two_scores or _pad_controls()   # D-796: player 1's on the left on one screen
	_score2_label.modulate.a = _score_label.modulate.a if two_scores else 0.0
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if score_left else HORIZONTAL_ALIGNMENT_RIGHT
	if _score_shown != sim.score or two_scores:
		_score_shown = sim.score
		_score_label.text = ScoreTable.format_score(sim.pilots[0].score if two_scores else sim.score)
		if two_scores:
			_score2_label.text = ScoreTable.format_score(sim.pilots[1].score)
	_hud.shield = sim.shield
	_hud.shield_cap = sim.shield_cap
	_hud.two = _two and sim.pilots.size() > 1
	_hud.pl.clear()
	for q in sim.pilots:   # D-778: one panel a player, for one player too
		_hud.pl.append({"shield": q.shield, "cap": q.shield_cap, "bombs": q.bombs, "rolls": q.rolls if q.alive else 0,
			"roll_max": sim.roll_max(), "weapon": q.weapon, "gun": q.gun, "weapon_t": q.weapon_t, "out": q.out,
			"spare": maxi(0, q.lives - 1) if q.alive else q.lives, "col": P_COLOURS[q.index]})
	_hud.spare = maxi(0, sim.lives - 1) if sim.alive else sim.lives
	_hud.bosses.clear()   # D-857: a bar for each boss of the fight, left first (an empty one once it is down)
	if not sim.boss.is_empty():
		for bd in sim.duo:
			_hud.bosses.append(maxf(0.0, float(bd.hp)) / float(bd.max_hp))
	_hud.dmd_mid = Screens.dmd_low_mid()
	_hud.view_x = sim.view_x
	_hud.player_x = sim.player_x
	_hud.player_on = sim.alive
	# D-722: everything at the top moves down clear of the DMD when it lies over the play area.
	var over := Screens.dmd_over_px()
	if absf(over - _hud.top) > 0.5:
		_hud.top = over
		_score_label.position.y = 100.0 + over
	_fit_hangar()
	var edge := (_hud.field_w / maxf(_ui.scale.x, 0.001) - 1080.0) * 0.5
	_score2_label.position = Vector2(360.0 + edge, _score_label.position.y)
	_score_label.position.x = (20.0 - edge) if score_left else 360.0 + edge   # D-729: at the field's right edge; D-785: player 1's at its left for two
	# D-796: PRESS START to join; D-799: under the score of a player out of jets who can continue.
	var blink := 1.0 if fmod(_phase_t, 1.0) < 0.6 else 0.0
	# D-801: in the player's panel at the bottom (where player 2's would be), not at the score.
	var picking := not _pick.is_empty()
	var revive2 := _phase == "play" and two_scores and _can_revive(1) and not picking
	var s2 := _slot_ui(1)
	_join_label.position = s2.get_center() - _join_label.size * 0.5
	_join_label.modulate.a = blink if _join_possible() or revive2 else 0.0   # (blinks with modulate.a, D-096)
	var s1 := _slot_ui(0)
	_join_label1.position = s1.get_center() - _join_label1.size * 0.5
	_join_label1.modulate.a = blink if _phase == "play" and two_scores and _can_revive(0) and not picking else 0.0
	if is_instance_valid(_ticker):
		_ticker.position.y = 2.0 + over
	_hud.player_y = sim.player_y
	_hud.blips.clear()
	for e in sim.enemies:
		_hud.blips.append([e.pos.x, e.pos.y, 2 if e.boss else (1 if e.ground else 0)])
	_hud.queue_redraw()
	if _shown_score != sim.score and _phase != "tutorial":   # (D-XXX: not the demo's)
		_shown_score = sim.score
		score_changed.emit(0, sim.score)


## The DMD in play: the score, and under it the spare jets, the bombs, the
## gun's level and the stage.
func _dmd_draw(p: Variant) -> void:
	var s := ScoreTable.format_score(sim.score)
	p.text_center(s, 2, 2, Dmd.YELLOW)
	# The barrel roll (D-558): a cyclone in the top left corner, lit when it is
	# ready and dark while it recovers (always there: pillar 6).
	var ready: bool = sim.rolls > 0
	var arm: Color = Dmd.CYAN if ready else Color(0.12, 0.12, 0.14)
	var eye: Color = Color(0.25, 0.5, 1.0) if ready else Color(0.09, 0.09, 0.11)
	var cx := 6.0
	var cy := 7.0
	p.disc(cx, cy, 2.0, eye)
	for a in 3:
		for i in 9:
			var t := i / 8.0
			var ang := a * TAU / 3.0 + t * 2.6
			var rad := 2.2 + t * 3.6
			p.dot(cx + cos(ang) * rad + 0.5, cy + sin(ang) * rad + 0.5, arm)
	p.dot(cx, cy, Color(0.02, 0.05, 0.2) if ready else Color(0.05, 0.05, 0.06))
	for ri in sim.roll_max():   # D-661: a pip under it for each roll held
		p.block(2 + ri * 4, 14, 3, 2, Dmd.CYAN if ri < sim.rolls else Color(0.12, 0.12, 0.14))
	var y := 23.0
	# The shield's three levels (D-563): how full each is; a lost one is a dark red stub.
	for i in Sim.SHIELD_LEVELS:
		var x := 3.0 + i * 11.0
		var fill := clampf(sim.shield - i, 0.0, 1.0)
		p.block(x, y + 1, 9, 6, Color(0.3, 0.04, 0.04) if i >= sim.shield_cap else Color(0.12, 0.12, 0.14))
		if fill > 0.0:
			p.block(x, y + 1, maxf(1.0, round(9.0 * fill)), 6, Dmd.RED if sim.shield < Sim.SHIELD_LOW else Dmd.CYAN)
	for i in Sim.MAX_BOMBS:
		var c: Color = Dmd.ORANGE if i < sim.bombs else Color(0.12, 0.12, 0.14)
		p.disc(40.0 + i * 6.0, y + 4.0, 2.0, c)
	for i in Sim.MAX_WEAPON:
		var c: Color = {"P": Dmd.RED, "D": Dmd.CYAN, "G": Dmd.GREEN}.get(sim.gun, Dmd.RED) if i < sim.weapon else Color(0.12, 0.12, 0.14)
		var tall := 6.0
		if i == Sim.MAX_WEAPON - 1 and sim.weapon >= Sim.MAX_WEAPON:   # D-594: the top level's time, running down
			c = Dmd.YELLOW
			tall = maxf(1.0, ceil(6.0 * sim.weapon_t / Sim.TOP_WEAPON_TIME))
		p.block(74.0 + i * 5.0, y + 1.0 + (6.0 - tall), 4, tall, c)
	var st: String = tr("SS_DMD_STAGE") % sim.stage
	p.text(st, 127 - p.text_width(st), y, 1, Dmd.DIM)


func _build_backglass() -> void:
	# D-584: the director's art (its logo is part of it); the stage along the bottom.
	var art := TextureRect.new()
	art.texture = load(BACKGLASS)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_backglass(art)
	_stage_label = UI.styled_label("", MSG_FONT, 2)
	_stage_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_stage_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_stage_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_stage_label.offset_bottom = -36
	add_to_backglass(_stage_label)


# --- attract, difficulty, play, game over -----------------------------------------------------
func _enter_attract() -> void:
	_phase = "attract"
	_set_two(false)
	CabinetInput.set_solo_pad(-1)   # D-799: anyone can start
	_phase_t = 0.0
	_attract_ui = UI.vstack(80)
	_attract_ui.add_child(_logo_rect(960))
	Audio.play_music(MUSIC_ATTRACT)
	_attract_blink = UI.styled_label(tr("SS_PRESS_START"), MSG_FONT, 2)
	_attract_ui.add_child(_attract_blink)
	_ui.add_child(_attract_ui)
	var title: String = tr("GAME_SHMUP_TITLE")
	var table_id: String = HighScores.shown_table("shmup")
	_attract_steps = [
		[func(): Dmd.show_image(load(DMD_LOGO)), 3.0],
		[func(): Dmd.show_text(title, tr("SS_PRESS_START"), Dmd.RED, Dmd.WHITE), 2.5],
		[func(): Dmd.show_text(tr("SS_EXTRA_AT"), "  ".join(Sim.EXTRA_LIFE_AT.map(
			func(v): return ScoreTable.format_score(int(v)))), Dmd.CYAN, Dmd.YELLOW), 2.2],
		[func(): Dmd.show_text(tr("ATTRACT_HIGH_SCORES"), HighScores.table_note(table_id), Dmd.YELLOW), 1.4],
	]
	var table: Array = HighScores.get_table(table_id)
	for i in mini(5, table.size()):
		var row: Array = table[i]
		var line := "%d. %s %s" % [i + 1, row[0], ScoreTable.format_score(int(row[1]))]
		var c: Color = Dmd.YELLOW if i == 0 else Dmd.WHITE
		_attract_steps.append([func(): Dmd.show_text(line, "", c), 1.3])
	_attract_steps.append([func(): Dmd.show_text(title, Credits.status_text(), Dmd.RED, Dmd.GREEN), 2.0])
	_attract_step = -1
	_attract_left = 0.0


func _attract(delta: float) -> void:
	_attract_blink.modulate.a = 1.0 if fmod(_phase_t, 1.0) < 0.6 else 0.0   # D-096: alpha, not visible
	_attract_left -= delta
	if _attract_left <= 0.0 and not _attract_steps.is_empty():
		_attract_step = (_attract_step + 1) % _attract_steps.size()
		var step: Array = _attract_steps[_attract_step]
		(step[0] as Callable).call()
		_attract_left = step[1]


func _start_difficulty() -> String:
	var saved := "normal"
	if Config.cli.has("ss-difficulty"):
		saved = str(Config.cli["ss-difficulty"])
	else:
		saved = str(Config.get_value("shmup", "difficulty", "normal"))
	return saved if Sim.DIFFICULTIES.has(saved) else "normal"


func _diff_info(d: String) -> String:
	return tr({"easy": "SS_DIFF_INFO_EASY", "normal": "SS_DIFF_INFO_NORMAL", "hard": "SS_DIFF_INFO_HARD"}[d])


func _enter_select() -> void:
	_phase = "select"
	_phase_t = 0.0
	if is_instance_valid(_attract_ui):
		_attract_ui.queue_free()
	_sfx("ss_confirm")   # D-633
	_set_two(false)
	# D-777: first, where two can play: one player or two (scripted runs go straight on).
	_select_players = _two_possible() and not Config.cli.has("press")
	if _select_players:
		_select_index = 0
		_build_select([[tr("SS_ONE_PLAYER"), tr("SS_ONE_PLAYER_INFO")], [tr("SS_TWO_PLAYERS"), tr("SS_TWO_PLAYERS_INFO")]])
		return
	_select_difficulty()


func _select_difficulty() -> void:
	_select_stage = false
	_select_from = false
	_from_boss = false
	_select_index = maxi(0, Sim.DIFFICULTY_ORDER.find(_start_difficulty()))
	var rows: Array = []
	for d in Sim.DIFFICULTY_ORDER:
		rows.append([tr(DIFF_NAMES[d]), _diff_info(d)])
	_build_select(rows)


## The menu's rows: [big name, small line under it].
## D-857: `cols` 2 for a long list (the sixteen stages): the first half down
## the left, the rest down the right, only their names; the small line of the
## one picked shows once, under them. The choice still steps through in order.
func _build_select(rows: Array, cols: int = 1) -> void:
	if is_instance_valid(_select_ui):
		_select_ui.queue_free()
	# A dark backdrop over the whole TABLE, so the choices read over any scenery (as D-368).
	_select_ui = Control.new()
	_select_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_select_ui.add_child(UI.fill(Color(0.0, 0.02, 0.08, 0.6)))
	var col := UI.vstack(70)
	_select_ui.add_child(col)
	_select_rows.clear()
	_select_lines.clear()
	_select_line = null
	for r in rows:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UI.styled_label(r[0], MSG_FONT, 3))
		if cols == 1:
			row.add_child(UI.label(r[1], 36, UI.WHITE))
		_select_rows.append(row)
		_select_lines.append(r[1])
	if cols == 1:
		for row in _select_rows:
			col.add_child(row)
	else:
		var grid := GridContainer.new()
		grid.columns = cols
		grid.add_theme_constant_override("h_separation", 64)
		grid.add_theme_constant_override("v_separation", 34)
		var per := ceili(float(_select_rows.size()) / cols)
		for r in per:
			for c in cols:
				var i := c * per + r
				grid.add_child(_select_rows[i] if i < _select_rows.size() else Control.new())
		var mid := CenterContainer.new()
		mid.add_child(grid)
		col.add_child(mid)
		_select_line = UI.label("", 36, UI.WHITE)
		col.add_child(_select_line)
	if _select_stage:   # D-903
		col.add_child(UI.label(tr("SS_PRACTICE_HINT"), 36, UI.YELLOW))
	col.add_child(UI.label(tr("SS_SELECT_HINT"), 36, UI.CYAN))
	_ui.add_child(_select_ui)
	_refresh_select()


## Stage i's land (0 the first); D-857: a mixed stage's two.
func _stage_scenery(i: int) -> String:
	var d: Dictionary = Sim.def_of(i)
	if d.get("rush", false):
		return tr("SS_BOSS_RUSH")   # D-861
	var first := tr(SCENERY_NAMES.get(str(d.scenery), "SS_SCENERY_OCEAN"))
	if d.has("scenery2"):
		return tr("SS_SCENERY_MIX") % [first, tr(SCENERY_NAMES.get(str(d.scenery2), "SS_SCENERY_OCEAN"))]
	return first


## Stage i's boss, or (D-857) its two.
func _stage_bosses(i: int) -> String:
	if Sim.def_of(i).get("rush", false):
		return tr("SS_BOSS_RUSH")   # D-861
	var names: Array = []
	for b in Sim.boss_defs_of(i):
		names.append(tr(BOSS_NAMES[str(b.kind)]))
	return names[0] if names.size() == 1 else tr("SS_BOSS_PAIR") % names


func _move_select(step: int) -> void:
	var i := clampi(_select_index + step, 0, _select_rows.size() - 1)
	_phase_t = 0.0
	if i == _select_index:
		_sfx("error")
		return
	_select_index = i
	_sfx("move")
	_refresh_select()


func _refresh_select() -> void:
	if is_instance_valid(_select_line) and _select_index < _select_lines.size():   # D-857
		_select_line.text = str(_select_lines[_select_index])
	for i in _select_rows.size():
		# The choice shows by brightness only: nothing moves (pillar 6).
		(_select_rows[i] as Control).modulate = Color.WHITE if i == _select_index else Color(0.45, 0.45, 0.5, 0.55)
	if _select_players:
		Dmd.show_text(tr("SS_TWO_PLAYERS" if _select_index == 1 else "SS_ONE_PLAYER"),
			tr("SS_TWO_PLAYERS_INFO" if _select_index == 1 else "SS_ONE_PLAYER_INFO"), Dmd.YELLOW, Dmd.WHITE)
		return
	if _select_from:
		Dmd.show_text(tr("SS_STAGE") % _picked_stage, tr("SS_FROM_BOSS" if _select_index == 1 else "SS_FROM_START"), Dmd.YELLOW, Dmd.WHITE)
		return
	if _select_stage:
		Dmd.show_text(tr("SS_STAGE") % (_select_index + 1), _stage_scenery(_select_index), Dmd.YELLOW, Dmd.WHITE)
		return
	var cur: String = Sim.DIFFICULTY_ORDER[_select_index]
	Dmd.show_text(tr(DIFF_NAMES[cur]), _diff_info(cur), Dmd.YELLOW, Dmd.WHITE)


func _confirm_select() -> void:
	if _select_players:
		_select_players = false
		_set_two(_select_index == 1)
		_phase_t = 0.0
		_sfx("ss_confirm")
		_select_difficulty()
		return
	var stage := int(str(Config.cli.get("ss-stage", "1")))
	if not _select_stage:
		_picked_difficulty = Sim.DIFFICULTY_ORDER[_select_index]
		# Remembered for next time (not from scripted test runs, which mustn't save).
		if not Config.cli.has("press") and str(Config.get_value("shmup", "difficulty", "normal")) != _picked_difficulty:
			Config.set_value("shmup", "difficulty", _picked_difficulty)
			Config.save()
		# D-589: then the stage (scripted runs go straight on: they name theirs).
		if not Config.cli.has("press") and not Config.cli.has("ss-stage"):
			_select_stage = true
			_select_index = 0
			_phase_t = 0.0
			_sfx("ss_confirm")   # D-633
			var rows: Array = []
			for i in Sim.stage_count():
				rows.append([tr("SS_STAGE") % (i + 1), _stage_scenery(i)])
			_build_select(rows, 2 if rows.size() > 8 else 1)   # D-857: sixteen: two columns
			return
	elif not _select_from:
		# D-707: then where in it: from its start, or straight to its boss.
		_picked_stage = _select_index + 1
		_select_from = true
		_select_index = 0
		_phase_t = 0.0
		_sfx("ss_confirm")
		_build_select([[tr("SS_FROM_START"), tr("SS_STAGE") % _picked_stage + " - " + _stage_scenery(_picked_stage - 1)],
			[tr("SS_FROM_BOSS"), _stage_bosses(_picked_stage - 1)]])
		return
	else:
		stage = _picked_stage
		_from_boss = _select_index == 1
		if has_meta("dev_boss"):
			remove_meta("dev_boss")
	if is_instance_valid(_select_ui):
		_select_ui.queue_free()
	_start_stage = stage
	_practice = stage != 1 or _from_boss
	# D-769: then the jet, on the carrier (scripted runs name theirs: --ss-jet).
	if Config.cli.has("press") or Config.cli.has("ss-jet"):
		_launch_game(str(Config.cli.get("ss-jet", "eagle")))
	else:
		_enter_hangar()


var _start_stage := 1
var _world_env: WorldEnvironment


## A new game with that jet, from the stage chosen. D-XXX: first HOW TO PLAY.
func _launch_game(kind: String, tutorial: bool = true) -> void:
	if tutorial and _want_tutorial():
		_begin_tutorial(kind)
		return
	_best = [0, 0]
	_use(0)
	sim = Sim.new()
	sim.jet = kind if Sim.JETS.has(kind) else "eagle"
	if _two:
		sim.set_players(2)
		sim.pilots[1].jet = _jets[1] if Sim.JETS.has(_jets[1]) else "eagle"
	sim.setup(int(Config.get_value("operator", "balls_per_game")), _picked_difficulty, _start_stage)
	sim.events.clear()
	_apply_jet(sim.jet)
	if _two:
		_use(1)
		_apply_jet(sim.pilots[1].jet)
		_use(0)
	_begin_play()


# --- D-XXX: HOW TO PLAY ----------------------------------------------------------------
## After the last choice (the hangar), before the game: a 1P demo flown by a
## script through a sim of its own (the stage 1 sea, nothing can hurt it),
## with the words and the real buttons (core/tutorial.gd). Then the game
## starts as chosen (one player or two, their jets) from a new sim.
const Tutorial = preload("res://core/tutorial.gd")
const Controls = preload("res://core/controls.gd")
const TUT_ITEMS := ["P", "D", "G", "S", "K", "H", "B", "L"]
var _tut: Control
var _tut_box: Control
var _tut_kind := "eagle"
var _tut_dev := ""
var _tut_axis := 0.0
var _tut_lift := 0.0
var _tut_roll := false
var _tut_bomb := false
var _tut_heli := -1          # the helicopter whose bullets the roll throws back
var _tut_volleys := 0


func _want_tutorial() -> bool:
	return Tutorial.enabled() and not Config.cli.has("ss-skip-intro")   # (the operator's setting, --no-tutorial)


## D-831: the demo's jet line: higher up the screen than in play (PLAYER_Y 4.8).
const TUT_JET_Y := 3.2

func _begin_tutorial(kind: String) -> void:
	_tut_kind = kind
	_tut_dev = Controls.device()
	_phase = "tutorial"
	_phase_t = 0.0
	_use(0)
	sim = Sim.new()
	sim.jet = kind if Sim.JETS.has(kind) else "eagle"
	sim.setup(int(Config.get_value("operator", "balls_per_game")), _picked_difficulty, 1)
	sim.events.clear()
	_apply_jet(sim.jet)
	# Straight into the air over the sea, the deck left behind; no stage script.
	sim._set_state(Sim.State.PLAY)
	sim.alt = 1.0
	sim.speed = Sim.SCROLL_SPEED
	sim.zone_s = -40.0
	sim._wave_i = sim.stage_waves().size()
	sim.god = true
	# D-831: the demo's jet flies higher than the game's line (the director:
	# it was too low), up and down only with a pad (D-794).
	sim.vertical = true
	sim.player_y = TUT_JET_Y
	if sim.start_scenery() != _terr_b:
		_terr_a = sim.start_scenery()
		_terr_b = _terr_a
		for c in _props.get_children():
			c.queue_free()
		_prop_d = _scroll_w - 14.0
	_on_stage_start()
	Dmd.stop_anim()
	Dmd.show_custom(_dmd_draw)
	_tut_box = Control.new()
	_tut_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_box.z_index = 4
	_ui.add_child(_tut_box)
	_place_tut_box()
	_tut = Tutorial.new()
	_tut.font_style = MSG_FONT
	_tut.skip_px = 25   # D-870: 30% smaller (36; 24 was hard to read on a wide screen), inside the field
	_tut.skip_in_box = true
	_tut.device = _tut_dev
	_tut.text_px = 46.0
	_tut.head_px = 64.0
	_tut.caption_y = 0.5
	_tut.steps = _tut_steps()
	_tut.finished.connect(_end_tutorial)
	_tut_box.add_child(_tut)
	_tut.begin(int(str(Config.cli.get("tut-step", "1"))) - 1)   # dev: --tut-step=N starts at step N (1 = the first)


## The tutorial inside the field: under the DMD when it lies over the top
## (D-722), over the players' panels, no wider than the TABLE's slice.
func _place_tut_box() -> void:
	if not is_instance_valid(_tut_box):
		return
	var top := Screens.dmd_over_px() + 8.0
	var edge := (_hud.field_w / maxf(_ui.scale.x, 0.001) - 1080.0) * 0.5
	if _hud.field_w / maxf(_ui.scale.x, 0.001) < 1090.0:   # the radar at the top (D-556, D-729): under it
		top += Hud.RADAR.end.y
	var bottom := _slot_ui(0).position.y - 12.0
	var w := minf(1080.0, 1080.0 + 2.0 * edge)
	_tut_box.position = Vector2((1080.0 - w) * 0.5, top)
	_tut_box.size = Vector2(w, maxf(400.0, bottom - top))


## Each frame of the demo: the script's inputs into the sim.
func _tut_step_sim(delta: float) -> void:
	_place_tut_box()
	sim.axis = _tut_axis
	sim.lift = _tut_lift
	sim.auto_fire = true   # (the demo's jet fires by itself, whatever the setting)
	sim.step(minf(delta, 0.05), false, false, _tut_bomb, _tut_roll)
	_tut_bomb = false
	_tut_roll = false
	_handle_events()


## Something put into the sim between its steps: shown now (its events are
## cleared at the start of the next step).
func _tut_stage(f: Callable) -> void:
	sim.events.clear()
	f.call()
	_handle_events()


func _tut_press(token: String, on: bool) -> void:
	if is_instance_valid(_tut):
		_tut.press(token, on)


## The jet steered towards x (and, flying up and down, y), lighting the control.
func _tut_fly_to(x: float, token: String, y: float = INF) -> void:
	_tut_axis = clampf((x - sim.player_x) * 0.9, -0.55, 0.55)
	if absf(_tut_axis) < 0.06:
		_tut_axis = 0.0
	_tut_lift = 0.0
	if y < INF and sim.vertical:
		_tut_lift = clampf((y - sim.player_y) * 0.9, -0.6, 0.6)
		if absf(_tut_lift) < 0.06:
			_tut_lift = 0.0
	_tut_press(token, _tut_axis != 0.0 or _tut_lift != 0.0)


var _tut_move := "steer"      # the device's controls for the demo's steps
var _tut_roll_tok := "launch"
var _tut_bomb_toks: Array = []
var _tut_moves: Array = []


func _tut_steps() -> Array:
	var pad := Controls.has_stick(_tut_dev)   # D-840: the touch stick moves all four ways too
	var cab := _tut_dev == "cabinet"
	_tut_move = "move4" if pad else "steer"
	_tut_roll_tok = "start" if cab else "launch"   # D-558 on a cabinet; D-794 on one screen
	# D-560 (cabinet: LAUNCH), D-794 (one screen: Circle / ESC), D-546 (R1 / CTRL too).
	_tut_bomb_toks = ["launch"] if cab else (["back"] if _tut_dev == "touch" else ["back", "magna_r"])   # D-840: B
	var home := TUT_JET_Y
	_tut_moves = [[0.5, -2.6, home], [1.9, 2.6, home], [3.4, 0.0, home]]
	if pad:
		_tut_moves.append_array([[4.4, 0.0, home - 3.2], [5.6, 0.0, home]])
	return [
		{"text": "TUT_SS_MOVE4" if pad else "TUT_SS_MOVE", "inputs": [_tut_move], "time": 7.0 if pad else 5.2,
			"enter": _tut_still, "tick": _tut_tick_move},
		{"text": ["TUT_SS_FIRE_BTN" if _manual_fire() else "TUT_SS_FIRE", "TUT_SS_FIRE_AIM"],   # D-844
			"inputs": ["fire"] if _manual_fire() else [], "time": 5.0, "y": 0.48,
			"icons": [_tut_part.bind("gun")],
			"enter": _tut_enter_fire, "tick": _tut_tick_fire},
		# D-851: the panel, its parts named. The steps after it show the part they are about.
		{"text": "TUT_SS_PANEL", "inputs": [], "time": 7.5, "y": 0.42, "figure": _tut_panel_guide,
			"enter": _tut_still, "tick": _tut_tick_panel},
		{"text": ["TUT_SS_ROLL", "TUT_SS_ROLL_BACK"], "inputs": [_tut_roll_tok], "time": 6.0, "y": 0.48,
			"icons": [_tut_part.bind("rolls")],
			"enter": _tut_enter_roll, "tick": _tut_tick_roll},
		{"text": [tr("TUT_SS_RECHARGE") % int(sim.roll_cooldown()), "TUT_SS_RECHARGE_PANEL"], "inputs": [_tut_roll_tok], "time": 5.2, "y": 0.48,
			"icons": [_tut_part.bind("rolls")],
			"enter": _tut_enter_recharge, "tick": _tut_tick_recharge},
		{"text": ["TUT_SS_BOMB", "TUT_SS_BOMB_FEW"], "inputs": _tut_bomb_toks, "time": 6.5, "y": 0.48,
			"icons": [_tut_part.bind("bombs")],
			"enter": _tut_enter_bomb, "tick": _tut_tick_bomb},
		{"text": ["TUT_SS_ITEMS", "TUT_SS_ITEMS_LIST"], "inputs": [_tut_move], "time": 7.5, "y": 0.3,
			"icons": [_tut_part.bind("gun", 1.25), _tut_part.bind("shield", 1.25), _tut_part.bind("bombs", 1.25), _tut_part.bind("jets", 1.25)],
			"enter": _tut_enter_items, "tick": _tut_tick_items},
		{"text": ["TUT_SS_LAND", "TUT_SS_LAND_LINE"], "inputs": ["steer"], "time": 8.0, "y": 0.3,
			"enter": _tut_enter_land, "tick": _tut_tick_land},
	]


## D-851: a part of the player's panel, for a step's words (the HUD's own drawing of it).
func _tut_part(which: String, zoom: float = 1.6) -> Control:
	return HudPart.new(_hud, which, zoom)


## D-851: the panel with its parts named.
func _tut_panel_guide() -> Control:
	return PanelGuide.new(_hud, {"shield": tr("TUT_SS_UI_SHIELD"), "jets": tr("TUT_SS_UI_JETS"), "bombs": tr("TUT_SS_UI_BOMBS"),
		"gun": tr("TUT_SS_UI_GUN"), "rolls": tr("TUT_SS_UI_ROLLS")})


func _tut_tick_panel(t: float, _d: float) -> void:
	_tut_axis = sin(t * 1.4) * 0.2


func _tut_still() -> void:
	_tut_axis = 0.0
	_tut_lift = 0.0


func _tut_at(t: float, at: float, d: float) -> bool:
	return t >= at and t - d < at


## 1. Moving: left and right (and up and down with a pad: D-794).
func _tut_tick_move(t: float, _d: float) -> void:
	var to: Array = [sim.player_x, sim.player_y]
	if t >= 0.5:
		for m in _tut_moves:
			if t >= float(m[0]):
				to = [m[1], m[2]]
	_tut_fly_to(float(to[0]), _tut_move, float(to[1]))


## 2. The guns fire by themselves: a V of fighters comes down onto them.
func _tut_enter_fire() -> void:
	_tut_still()
	sim.events.clear()
	sim._wave("v", sim.player_x / Sim.XS, {})
	for e in sim.enemies:
		e.hp = 1
		e.fire = 100.0
	_handle_events()


func _tut_tick_fire(t: float, _d: float) -> void:
	_tut_axis = sin((t - 1.2) * 2.2) * 0.32 if t > 1.2 else 0.0
	if _manual_fire():   # D-844: a press for each burst
		_tut_press("fire", fmod(t, Sim.BURST_SHOTS * Sim.FIRE_INTERVAL) < 0.16)


## 3. The barrel roll: a helicopter fires at the jet; it rolls through, and
## the bullets go back at it (D-558, D-659).
func _tut_enter_roll() -> void:
	_tut_still()
	_tut_volleys = 0
	if sim.rolls <= 0:
		sim.rolls = 1
	sim.events.clear()
	var e: Dictionary = sim._spawn("heli", Vector2(sim.player_x + 1.0, -7.2), "hover", {"hold_y": -4.2, "side": -1.0, "fire": 100.0})
	_tut_heli = int(e.id)
	_handle_events()


func _tut_tick_roll(t: float, d: float) -> void:
	_tut_still()
	if _tut_volleys < 4 and t >= 0.9 + _tut_volleys * 0.25:
		_tut_volleys += 1
		for e in sim.enemies:
			if int(e.id) == _tut_heli:
				sim.events.clear()
				var from: Vector2 = e.pos + Vector2(0.0, 0.4)
				var to := (Vector2(sim.player_x, sim.player_y) - from).normalized()
				for a in [-0.06, 0.0, 0.06]:
					sim._bullet(from, to.rotated(a) * 4.0)
				_handle_events()
				break
	if _tut_at(t, 2.3, d):
		_tut_roll = true
	_tut_press(_tut_roll_tok, t >= 2.3 and t < 2.7)


## 4. A used roll comes back by itself (D-661, D-664); then it rolls again.
func _tut_enter_recharge() -> void:
	_tut_still()
	if sim.rolls >= sim.roll_max():
		sim.rolls = sim.roll_max() - 1
	sim.roll_cd = minf(sim.roll_cd, 2.6) if sim.roll_cd > 0.0 else 2.6


func _tut_tick_recharge(t: float, d: float) -> void:
	_tut_axis = sin(t * 1.8) * 0.25
	if _tut_at(t, 3.6, d):
		_tut_roll = true
	_tut_press(_tut_roll_tok, t >= 3.6 and t < 4.0)


## 5. The bomb: fighters, helicopters and their bullets, all gone (D-604, D-657).
func _tut_enter_bomb() -> void:
	_tut_still()
	if sim.bombs <= 0:
		sim.bombs = 1
	sim.events.clear()
	sim._wave("helis", sim.view_x / Sim.XS, {})
	sim._wave("v", sim.view_x / Sim.XS, {})
	_handle_events()


func _tut_tick_bomb(t: float, d: float) -> void:
	_tut_fly_to(sim.view_x, _tut_move)
	if _tut_at(t, 2.0, d):
		_tut_bomb = true
	for b in _tut_bomb_toks:
		_tut_press(str(b), t >= 2.0 and t < 2.4)


## 6. The items, all of them in a row, each with its name (D-679); the jet
## flies along the row and picks them up.
var _tut_row_x := 0.0


## Between two items: closer on a narrow screen (a 9-wide slice), so the
## row stays on it while the jet, at its end, pulls the view along.
func _tut_gap() -> float:
	return 1.3 if _wide() else 1.0


func _tut_enter_items() -> void:
	_tut_still()
	_tut_row_x = sim.view_x
	sim.events.clear()
	for i in TUT_ITEMS.size():
		sim.spawn_pickup(TUT_ITEMS[i], Vector2(sim.view_x + (i - (TUT_ITEMS.size() - 1) * 0.5) * _tut_gap(), TUT_JET_Y - 3.2))
	for i in sim.pickups.size():
		var p: Dictionary = sim.pickups[i]
		p.left = true   # (held where they are by the script, not drifting)
		p.vel = Vector2.ZERO
		p.tut_dy = -0.55 if i % 2 == 1 and not _wide() else 0.0   # (narrow: every other one higher, so the names don't overlap)
		p.pos = (p.pos as Vector2) + Vector2(0.0, float(p.tut_dy))
	_handle_events()


func _tut_tick_items(t: float, d: float) -> void:
	var first := _tut_row_x - 2.5 * _tut_gap()
	if t >= 1.8:
		for p in sim.pickups:
			var at: Vector2 = p.pos
			at.y = move_toward(at.y, TUT_JET_Y + float(p.get("tut_dy", 0.0)), 2.0 * d)
			p.pos = at
	var x := first - 0.3 + maxf(0.0, t - 2.8) * 2.3
	_tut_fly_to(x, _tut_move, TUT_JET_Y)


## 7. Landing, after a boss: the deck comes up the screen; the jet lines up with it.
func _tut_enter_land() -> void:
	_tut_still()
	for id in _enemy_nodes.keys():
		_free_enemy_node(id)
	for id in _pickup_nodes.keys():
		_free_pickup_node(id)
	sim.enemies.clear()
	sim.bullets.clear()
	sim.pickups.clear()
	sim._set_state(Sim.State.CLEAR)
	sim.state_t = Sim.CLEAR_TIME - 0.02


func _tut_tick_land(_t: float, _d: float) -> void:
	if sim.state == Sim.State.LANDING and sim.state_t < Sim.LANDING_TIME * Sim.LAND_LOCK:
		_tut_fly_to(sim.land_x(), "steer")
	else:
		_tut_axis = 0.0
		_tut_press("steer", false)


func _end_tutorial(_skipped: bool) -> void:
	_tut = null
	if is_instance_valid(_tut_box):
		_tut_box.queue_free()
	_tut_axis = 0.0
	_tut_lift = 0.0
	_tut_roll = false
	_tut_bomb = false
	_scroll_base = _scroll_w   # the ground goes on from where the demo left it
	_clear_demo()
	_launch_game(_tut_kind, false)


## Nothing of the demo is left for the game: its enemies, items, wrecks,
## effects, marks, sounds and DMD scene.
func _clear_demo() -> void:
	for id in _enemy_nodes.keys():
		_free_enemy_node(id)
	for id in _pickup_nodes.keys():
		_free_pickup_node(id)
	for f in _fx:
		if is_instance_valid(f.node):
			(f.node as Node).queue_free()
	_fx.clear()
	for wr in _wrecks:
		for k in ["snd", "alarm"]:
			var a: Variant = wr.get(k)
			if is_instance_valid(a) and (a as AudioStreamPlayer).playing:
				(a as AudioStreamPlayer).stop()
		if is_instance_valid(wr.node):
			(wr.node as Node).queue_free()
	_wrecks.clear()
	for sk in _sinking:
		if is_instance_valid(sk.node):
			(sk.node as Node).queue_free()
	_sinking.clear()
	for b in _burns:
		if is_instance_valid(b.node):
			(b.node as Node).queue_free()
	_burns.clear()
	_splashes.clear()
	_stop_charge()
	_flash_a = 0.0
	_shake = 0.0
	_burn = 0.0
	_jet_shake = 0.0
	_kick_show = [0.0, 0.0]
	_msg_left = 0.0
	_anim_prio = -1
	Dmd.stop_anim()


# --- the hangar: choosing a jet (D-769) ------------------------------------------------
const HANGAR_ART := "res://assets/textures/shmup/sortie.png"
const HANGAR_JET_SHADER := "res://games/shmup/shaders/hangar_jet.gdshader"
const HANGAR_ROW := 700.0
var _hangar_ui: Control
var _hangar_index := 0
var _hangar_rows: Array[Control] = []
var _env: Environment


## A single texture keeps the two aircraft and their smaller join portraits identical.
func _jet_picture(i: int) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = load(HANGAR_ART)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	var mat := ShaderMaterial.new()
	mat.shader = load(HANGAR_JET_SHADER)
	mat.set_shader_parameter("plane", float(i))
	pic.material = mat
	return pic


func _fit_hangar() -> void:
	if not is_instance_valid(_hangar_ui):
		return
	var w := _hud.field_w / maxf(_ui.scale.x, 0.001)
	_hangar_ui.position = Vector2(540.0 - w * 0.5, 0)
	_hangar_ui.size = Vector2(w, 1920)
	for row in _hangar_rows:
		(row.material as ShaderMaterial).set_shader_parameter("aspect", w / HANGAR_ROW)


func _hangar_text(text: String, colour: Color) -> Label:
	var caption := UI.label(text, 48, colour)
	caption.add_theme_font_override("font", load("res://assets/fonts/pinpixel.ttf"))
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return caption


func _hangar_row(i: int) -> void:
	var kind: String = Sim.JET_ORDER[i]
	var row := _jet_picture(i)
	_hangar_ui.add_child(row)
	_hangar_rows.append(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = 164 + i * (HANGAR_ROW + 16)
	row.offset_bottom = row.offset_top + HANGAR_ROW
	var info := Control.new()
	row.add_child(info)
	info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	info.offset_top = -208
	var nameplate := UI.styled_label(tr(JET_NAMES[kind]), "metal", 2, HORIZONTAL_ALIGNMENT_LEFT)
	nameplate.position = Vector2(68, 0)
	info.add_child(nameplate)
	var gun: String = Sim.JETS[kind].gun
	# D-908: its gun, and its bomb under it.
	var bomb := tr("SS_BOMB_BEAM") if str(Sim.JETS[kind].bomb) == "beam" else tr("SS_BOMB_BLAST")
	var lines := [[tr("SS_START_GUN"), tr(PU_NAMES[gun]), (PU_COLOURS[gun] as Color).lightened(0.52)], [tr("SS_JET_BOMB"), bomb, Color(1.0, 0.82, 0.45)]]
	for l in lines.size():
		for part in 2:
			var word := _hangar_text(lines[l][part], lines[l][2])
			word.position = Vector2(72 + 152 * part, 78 + 50 * l)
			info.add_child(word)
	var stats := Control.new()
	info.add_child(stats)
	stats.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	stats.offset_left = -522
	for r in 2:
		var caption := _hangar_text(tr("SS_STAT_SPEED") if r == 0 else tr("SS_STAT_ARMOUR"), Color(0.78, 0.88, 1))
		caption.position = Vector2(0, 15 + r * 66)
		stats.add_child(caption)
		for n in 5:
			var cell := ColorRect.new()
			cell.size = Vector2(45, 28)
			cell.position = Vector2(208 + 54 * n, 28 + r * 66)
			cell.color = Color(1, 0.81, 0.3) if n < JET_STATS[kind][r] else Color(0.2, 0.26, 0.38)
			stats.add_child(cell)
	var stripe := ColorRect.new()
	info.add_child(stripe)
	stripe.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	stripe.offset_top = -7
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(12, 15), Vector2(53, 48), Vector2(12, 81)])
	stripe.add_child(arrow)
	arrow.position.y = -200
	stripe.name = "Selection"


func _enter_hangar() -> void:
	_phase = "hangar"
	_phase_t = 0.0
	_sfx("ss_confirm")
	_hangar_index = maxi(0, Sim.JET_ORDER.find(str(Config.get_value("shmup", "jet", "eagle"))))
	_hangar_player = 0
	_hangar_ui = ColorRect.new()
	(_hangar_ui as ColorRect).color = Color(0.012, 0.029, 0.068)
	_ui.add_child(_hangar_ui)
	_hangar_rows.clear()
	for i in Sim.JET_ORDER.size():
		_hangar_row(i)
	_fit_hangar()
	_hangar_who = UI.styled_label("", MSG_FONT, 3)
	_hangar_ui.add_child(_hangar_who)
	_hangar_who.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_hangar_who.offset_bottom = 164
	_hangar_who.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var hints := HBoxContainer.new()
	_hangar_ui.add_child(hints)
	hints.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hints.offset_top = 1598
	hints.offset_bottom = 1692
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	hints.add_theme_constant_override("separation", 20)
	const Prompt = preload("res://core/ui/control_prompt.gd")
	hints.add_child(Prompt.make("steer", 72))
	hints.add_child(_hangar_text(tr("SS_CHOOSE"), UI.WHITE))
	hints.add_child(UI.spacer(0))
	hints.add_child(Prompt.make("launch", 72))
	hints.add_child(_hangar_text(tr("SS_FLY"), UI.WHITE))
	_refresh_hangar()


func _refresh_hangar() -> void:
	var kind: String = Sim.JET_ORDER[_hangar_index]
	var accent: Color = P_COLOURS[_hangar_player] if _two else Color(1, 0.79, 0.16)
	for i in _hangar_rows.size():
		var selected := i == _hangar_index
		var row := _hangar_rows[i]
		(row.material as ShaderMaterial).set_shader_parameter("shade", 0.0 if selected else 1.0)
		var info := row.get_child(0) as Control
		info.modulate = Color.WHITE if selected else Color(0.65, 0.72, 0.84)
		var stripe := info.get_node("Selection") as ColorRect
		stripe.visible = selected
		stripe.color = accent
		(stripe.get_child(0) as Polygon2D).color = accent
	_hangar_who.text = tr("SS_PLAYER_%d" % (_hangar_player + 1)) if _two else tr("SS_HANGAR_TITLE")
	_hangar_who.material = _green_text() if _hangar_player == 1 else null
	Dmd.show_text(tr(JET_NAMES[kind]), tr(JET_INFO[kind]), Dmd.YELLOW, Dmd.WHITE)


func _move_hangar(step: int) -> void:
	var i := clampi(_hangar_index + step, 0, Sim.JET_ORDER.size() - 1)
	_phase_t = 0.0
	if i == _hangar_index:
		_sfx("error")
		return
	_hangar_index = i
	_sfx("move")
	_refresh_hangar()


func _leave_hangar() -> void:
	if is_instance_valid(_hangar_ui):
		_hangar_ui.queue_free()


func _confirm_hangar() -> void:
	var kind: String = Sim.JET_ORDER[_hangar_index]
	if _two:   # D-777: the first player's jet, then the second's
		_jets[_hangar_player] = kind
		if _hangar_player == 0:
			_hangar_player = 1
			_phase_t = 0.0
			_sfx("ss_confirm")
			_refresh_hangar()
			return
		_leave_hangar()
		_launch_game(_jets[0])
		return
	if str(Config.get_value("shmup", "jet", "eagle")) != kind:
		Config.set_value("shmup", "jet", kind)
		Config.save()
	_leave_hangar()
	_launch_game(kind)


# --- music (D-565) ---------------------------------------------------------------------
## The director's songs, played in this order from the start of play, one
## after the other and round again. Each one's title crosses the bottom of
## the TABLE as it starts.
const BACKGLASS := "res://assets/textures/shmup/backglass.png"   # the director's (D-584)
const LOGO := "res://assets/textures/shmup/logo.png"   # the director's (D-567)
const DMD_LOGO := "res://assets/textures/shmup/dmd_logo.png"   # from the director's simple logo (D-569)
const MUSIC_ATTRACT := "res://assets/audio/music/shmup/redline_zero.ogg"   # title screen and difficulty menu (D-567)
const SONGS := [
	["res://assets/audio/music/shmup/redline_intercept.ogg", "SS_SONG_REDLINE"],
	["res://assets/audio/music/shmup/angels_20_bandit.ogg", "SS_SONG_ANGELS"],
	["res://assets/audio/music/shmup/dark_clouds.ogg", "SS_SONG_DARK_CLOUDS"],
	["res://assets/audio/music/shmup/flying_high.ogg", "SS_SONG_FLYING_HIGH"],
	["res://assets/audio/music/shmup/firewall.ogg", "SS_SONG_FIREWALL"],
]
const TICKER_SPEED := 190.0   # px/s (TABLE base coordinates)
const JINGLE_CLEAR := "res://assets/audio/music/shmup/mission_complete.ogg"   # D-570: when a boss goes down
const MUSIC_OVER := "res://assets/audio/music/shmup/game_over.ogg"           # D-570
## D-570: the playlist carries on from one game to the next (while the program runs).
static var _last_song := 0
var _song := -1
var _song_t := 0.0
var _ticker: Control


func _play_song(i: int) -> void:
	_song = posmod(i, SONGS.size())
	_last_song = _song
	_song_t = 0.0
	Audio.play_music(SONGS[_song][0], 0.5, true, false)
	if is_instance_valid(_ticker):
		_ticker.queue_free()
	# A strip that clips, along the top of the screen (D-627; it was just above the bombs).
	_ticker = Control.new()
	_ticker.clip_contents = true
	_ticker.position = Vector2(0, 2)
	_ticker.size = Vector2(1080, 50)
	_ticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_ticker)
	# D-643: in the DMD's dot font, with the track's number.
	var l := UI.label(tr("SS_NOW_PLAYING") % [_song + 1, tr(SONGS[_song][1])], 36, Dmd.ORANGE)
	l.position = Vector2(1080, 6)
	_ticker.add_child(l)
	var w: float = l.get_minimum_size().x
	var tw := _ticker.create_tween()
	tw.tween_property(l, "position:x", -w, (1080.0 + w) / TICKER_SPEED)
	tw.tween_callback(_ticker.queue_free)


## The next song when this one has run out.
func _music_tick(delta: float) -> void:
	if _song < 0:
		return
	_song_t += delta
	if _song_t > 3.0 and Audio.current_music() == SONGS[_song][0] and not Audio.music_playing():
		_play_song(_song + 1)


func _stop_songs(fade: float) -> void:
	if (_song >= 0 and Audio.current_music() == SONGS[_song][0]) or Audio.current_music() == MUSIC_ATTRACT:
		Audio.stop_music(fade)
	_song = -1


func _logo_rect(width: float) -> TextureRect:
	var tex: Texture2D = load(LOGO)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(width, width * tex.get_height() / tex.get_width())
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return r


func _begin_play() -> void:
	if is_instance_valid(_attract_ui):
		_attract_ui.queue_free()
	_phase = "play"
	_phase_t = 0.0
	_reset_continues()
	Audio.sfx("ss_confirm")   # D-633: the director's start sound
	Dmd.stop_anim()
	Dmd.show_custom(_dmd_draw)
	# The take-off's scenery is here already (the title screen flies over the sea).
	var start := sim.start_scenery()
	if start != _terr_b:
		_terr_a = start
		_terr_b = start
		for c in _props.get_children():
			c.queue_free()
		_prop_d = _scroll_w - 14.0
	_update_zone()
	_update_gap(0.0, true)
	_clear_zone()
	_on_stage_start()
	_play_song(_last_song)   # D-570: the song the last game was on


var _over_go := false
var _over_prompt: Label
var _over_hint: Label
const CONTINUE_FROM := 10


var _can_continue := false
## D-799: continues each player has left. In free play by difficulty; with
## coins a continue costs a credit and there is no count.
const FREE_CONTINUES := {"easy": 5, "normal": 3, "hard": 1}
var _continues := [0, 0]


func _reset_continues() -> void:
	var n: int = FREE_CONTINUES.get(sim.difficulty, 3) if Credits.free_play() else 999
	_continues = [n, n]


## D-799: can player i (out of jets) continue now?
func _can_revive(i: int) -> bool:
	return i < sim.pilots.size() and sim.pilots[i].out and _continues[i] > 0 and Credits.can_start()


## D-799: player i continues: back in with a full set of jets, their points
## from nothing (their best so far is kept for the table). After GAME OVER the
## game goes on; the other player, if out, can come back the same way later.
func _revive(i: int) -> void:
	if not _can_revive(i) or not Credits.try_start():
		return
	_continues[i] -= 1
	_best[i] = maxi(int(_best[i]), int(sim.pilots[i].score))
	var was_over := _phase == "over"
	sim.revive(i)
	_sfx("ss_confirm")
	if was_over:
		if is_instance_valid(_over_shade):
			_over_shade.queue_free()
		if is_instance_valid(_over_ui):
			_over_ui.queue_free()
		_phase = "play"
		_play_song(_last_song)
	_handle_events()


func _final_scores() -> Array:
	var out: Array = []
	for i in sim.pilots.size():
		out.append(maxi(int(_best[i]), int(sim.pilots[i].score)))
	return out


func _begin_over() -> void:
	_over_go = false
	_phase = "over"
	_over_t = 0.0
	_over_count = -1
	_can_continue = _can_revive(0) or _can_revive(1)   # D-785, D-799
	_stop_charge()
	_song = -1
	Audio.play_music(MUSIC_OVER, 0.6, true, false)   # D-570 (it plays on after the game leaves)
	Dmd.show_text(tr("DMD_GAME_OVER"), ScoreTable.format_score(sim.score), Dmd.RED, Dmd.YELLOW)
	_scene("game_over", [tr("DMD_GAME_OVER"), ScoreTable.format_score(sim.score)])


func _over(delta: float) -> void:
	if not _pick.is_empty():
		return   # D-801: someone is choosing their jet to continue
	var before := _over_t
	_over_t += delta
	if before < OVER_TEXT_AT and _over_t >= OVER_TEXT_AT:
		_over_shade = UI.fill(Color(0, 0, 0, 0))
		_ui.add_child(_over_shade)
		_over_shade.create_tween().tween_property(_over_shade, "color:a", 0.6, 0.6)
		_over_ui = UI.vstack(50)
		_over_ui.add_child(UI.styled_label(tr("SS_GAME_OVER"), MSG_FONT, 4))
		_over_ui.add_child(UI.spacer(30))
		if _two and sim.pilots.size() > 1:   # D-785: each player's score, in their colour
			for i in sim.pilots.size():
				var who := UI.styled_label(tr("SS_PLAYER_%d" % (i + 1)), MSG_FONT, 2)
				var pts := UI.styled_label(ScoreTable.format_score(int(sim.pilots[i].score)), MSG_FONT, 3)
				if i == 1:
					who.material = _green_text()
					pts.material = _green_text()
				_over_ui.add_child(who)
				_over_ui.add_child(pts)
				_add_continues_left(i)
		else:
			_over_ui.add_child(UI.styled_label(tr("SS_FINAL_SCORE"), MSG_FONT, 2))
			_over_ui.add_child(UI.styled_label(ScoreTable.format_score(sim.score), MSG_FONT, 3))
			_add_continues_left(0)
		if _practice:   # D-903
			_over_ui.add_child(UI.label(tr("SS_PRACTICE"), 36, UI.WHITE))
		_over_ui.add_child(UI.spacer(60))
		_over_prompt = UI.styled_label(tr("SS_PRESS_BUTTON"), MSG_FONT, 2)
		_over_prompt.modulate.a = 0.0
		_over_ui.add_child(_over_prompt)
		if _can_continue:
			_over_hint = UI.label(tr("SS_CONTINUE_HINT"), 36, UI.CYAN)
			_over_hint.modulate.a = 0.0
			_over_ui.add_child(_over_hint)
		_over_ui.modulate.a = 0.0
		_ui.add_child(_over_ui)
		_over_ui.create_tween().tween_property(_over_ui, "modulate:a", 1.0, 0.5)
		Dmd.show_text(tr("DMD_GAME_OVER"), ScoreTable.format_score(sim.score), Dmd.RED, Dmd.YELLOW)
	if _can_continue and _over_t >= OVER_SKIP_AT:
		# D-785: CONTINUE? and a count from 10; at nothing the game is over.
		var n := CONTINUE_FROM - int(floor(_over_t - OVER_SKIP_AT))
		if n < 0:
			_over_go = true
		elif n != _over_count:
			_over_count = n
			if is_instance_valid(_over_prompt):
				_over_prompt.text = tr("SS_CONTINUE") % n
				_over_prompt.modulate.a = 1.0
			if is_instance_valid(_over_hint):
				_over_hint.modulate.a = 1.0
			Dmd.show_text(tr("SS_CONTINUE") % n, tr("SS_CONTINUE_HINT"), Dmd.YELLOW, Dmd.WHITE)
			if n < CONTINUE_FROM:
				_sfx("move")
	elif is_instance_valid(_over_prompt):
		_over_prompt.modulate.a = (1.0 if fmod(_over_t, 0.9) < 0.55 else 0.0) if _over_t >= OVER_SKIP_AT else 0.0
	if _over_go:
		_over_go = false
		_over_t = -1.0
		_phase = "done"
		finished.emit(_final_scores())


## D-799: in free play, how many continues the player has left.
func _add_continues_left(i: int) -> void:
	if Credits.free_play():
		_over_ui.add_child(UI.label(tr("SS_CONTINUES_LEFT") % _continues[i], 36, UI.CYAN))


func _exit_tree() -> void:
	_stop_charge()
	_stop_songs(0.5)
	_set_two(false)
	CabinetInput.set_solo_pad(-1)
	if _portrait_req:
		Screens.want_side_panels(false, null, self)
	super._exit_tree()
