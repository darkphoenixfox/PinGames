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
const GROUND_SHADER = preload("res://games/shmup/shaders/ground.gdshader")
const BULLET_SHADER = preload("res://games/shmup/shaders/bullet.gdshader")
const EXPLOSION_SHADER = preload("res://games/shmup/shaders/explosion.gdshader")
const RING_SHADER = preload("res://games/shmup/shaders/ring.gdshader")
const CLOUD_SHADER = preload("res://games/shmup/shaders/cloud.gdshader")
const HitFx = preload("res://games/shmup/hit_fx.gd")

const ACCENT := Color("ff4f6d")
const TITLE_FONT := "squadron"
const MODELS := "res://assets/models/shmup/%s.glb"
## D-572: the director's jets stand in for these placeholders.
const MODEL_OF := {"player": "hero", "fighter": "bandit", "heli": "attack_heli", "gunboat": "small_gunboat"}

const CAM_HEIGHT := 34.0      # above the play plane
const CAM_Z := 12.0           # the camera stands below the bottom of the field
const GROUND_Y := -5.0
const KG := (CAM_HEIGHT - GROUND_Y) / CAM_HEIGHT   # ground things are this much bigger, to look their size
const CLOUD_Y := -2.2
const DECK_Y := {"carrier": 0.9, "strip": 0.07}   # the landing zones' deck heights (their models')
const ZONE_HALF := {"carrier": Vector2(3.0, 8.5), "strip": Vector2(6.5, 17.5)}   # kept clear of scenery (world units)
const TERRAINS := {"ocean": 0, "desert": 1, "jungle": 2}
const CAM_NEAR := 2.0
const FIELD_PX := 9.0 / 16.0  # the field's width as a share of the TABLE's height

const PU_COLOURS := {"P": Color(1.0, 0.25, 0.2), "S": Color(0.25, 0.6, 1.0), "K": Color(0.3, 0.9, 0.4),
	"B": Color(1.0, 0.8, 0.2), "H": Color(0.75, 0.4, 1.0)}
const PU_NAMES := {"P": "SS_PU_P", "S": "SS_PU_S", "K": "SS_PU_K", "B": "SS_PU_B", "H": "SS_PU_H"}
const SCENERY_NAMES := {"ocean": "SS_SCENERY_OCEAN", "desert": "SS_SCENERY_DESERT", "jungle": "SS_SCENERY_JUNGLE"}
const BOSS_NAMES := {"battleship": "SS_BOSS_BATTLESHIP", "fortress": "SS_BOSS_FORTRESS", "flying_wing": "SS_BOSS_WING"}
const LAND_NAMES := {"perfect": "SS_LAND_PERFECT", "good": "SS_LAND_GOOD", "rough": "SS_LAND_ROUGH", "miss": "SS_LAND_MISS"}
const DIFF_NAMES := {"easy": "SS_DIFF_EASY", "normal": "SS_DIFF_NORMAL", "hard": "SS_DIFF_HARD"}
const UP_SCREEN := ["gunboat", "battleship", "fortress", "flying_wing"]   # these travel the way we do

const SELECT_IDLE_SECONDS := 30.0
const OVER_TEXT_AT := 1.6
const OVER_SKIP_AT := 2.8

const ECHO := [0.085, 0.3, 0.5]
const SOUNDS := {
	"ss_shot": {"voices": [[{"f": [1500.0, 500.0], "t": 0.05, "w": "pulse25", "v": 0.07}]]},
	"ss_hit": {"voices": [[{"f": [900.0, 600.0], "t": 0.04, "w": "lfsr", "v": 0.12}]]},
	"ss_boom": {"voices": [
		[{"f": [220.0, 50.0], "t": 0.28, "w": "triangle", "v": 0.4}],
		[{"f": [2400.0, 300.0], "t": 0.26, "w": "noise", "v": 0.26, "lp": 0.35}]]},
	"ss_boom_big": {"voices": [
		[{"f": [160.0, 30.0], "t": 0.9, "w": "sine", "v": 0.6}],
		[{"f": [1800.0, 120.0], "t": 0.85, "w": "noise", "v": 0.4, "lp": 0.45}],
		[{"f": [90.0, 45.0], "t": 0.7, "w": "saw", "v": 0.2, "lp": 0.5}]], "reverb": [0.9, 0.3]},
	"ss_enemy_fire": {"voices": [[{"f": [420.0, 260.0], "t": 0.07, "w": "square", "v": 0.07}]]},
	"ss_pickup": {"voices": [[{"f": [660.0, 660.0], "t": 0.06, "w": "pulse25", "v": 0.2, "env": "hold"},
		{"f": [990.0, 990.0], "t": 0.06, "w": "pulse25", "v": 0.2, "env": "hold"},
		{"f": [1320.0, 1320.0], "t": 0.2, "w": "pulse25", "v": 0.22, "vib": [9.0, 0.3]}]], "echo": ECHO},
	"ss_medal": {"voices": [[{"f": [1568.0, 1568.0], "t": 0.04, "w": "triangle", "v": 0.25, "env": "hold"},
		{"f": [2093.0, 2093.0], "t": 0.14, "w": "triangle", "v": 0.25}]]},
	"ss_charge": {"voices": [[{"f": [180.0, 1200.0], "t": 1.0, "w": "saw", "v": 0.2, "lp": 0.3, "env": "hold"}]]},
	"ss_bomb": {"voices": [
		[{"f": [1200.0, 60.0], "t": 0.5, "w": "saw", "v": 0.3, "lp": 0.3},
		 {"f": [70.0, 28.0], "t": 1.1, "w": "sine", "v": 0.65}],
		[{"f": [3000.0, 150.0], "t": 1.5, "w": "noise", "v": 0.4, "lp": 0.5}]], "reverb": [1.2, 0.35]},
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
	"ss_fall": {"voices": [   # D-599: the dive siren: the take-off's engine, three times as long, higher, falling
		[{"f": [1100.0, 2300.0], "t": 0.6, "w": "saw", "v": 0.2, "lp": 0.45, "a": 0.2, "env": "hold"},
		 {"f": [2300.0, 520.0], "t": 6.0, "w": "saw", "v": 0.2, "lp": 0.45, "vib": [13.0, 0.35]}],
		[{"f": [1650.0, 3450.0], "t": 0.6, "w": "pulse25", "v": 0.07, "a": 0.2, "env": "hold"},
		 {"f": [3450.0, 780.0], "t": 6.0, "w": "pulse25", "v": 0.07, "vib": [13.0, 0.35]}],
		[{"f": [6000.0, 1200.0], "t": 6.6, "w": "noise", "v": 0.14, "lp": 0.4, "a": 0.5}]]},
	"ss_alarm": {"voices": [   # D-599: the cockpit's master alarm, while the jet goes down
		[{"f": [1480.0, 1480.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}, {"f": [1110.0, 1110.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07},
		 {"f": [1480.0, 1480.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}, {"f": [1110.0, 1110.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07},
		 {"f": [1480.0, 1480.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}, {"f": [1110.0, 1110.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07},
		 {"f": [1480.0, 1480.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}, {"f": [1110.0, 1110.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07},
		 {"f": [1480.0, 1480.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}, {"f": [1110.0, 1110.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07},
		 {"f": [1480.0, 1480.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}, {"f": [1110.0, 1110.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07},
		 {"f": [1480.0, 1480.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}, {"f": [1110.0, 1110.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07},
		 {"f": [1480.0, 1480.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}, {"f": [1110.0, 1110.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07},
		 {"f": [1480.0, 1480.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}, {"f": [1110.0, 1110.0], "t": 0.11, "w": "square", "v": 0.13, "env": "hold", "gap": 0.07}],
		[{"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"}, {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"},
		 {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"}, {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"},
		 {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"}, {"f": [620.0, 880.0], "t": 0.5, "w": "saw", "v": 0.08, "lp": 0.25, "env": "hold"}]]},
	"ss_roll_ready": {"voices": [[{"f": [880.0, 1320.0], "t": 0.09, "w": "triangle", "v": 0.16}]]},
	"ss_extra": {"voices": [[{"f": [784.0, 784.0], "t": 0.08, "w": "square", "v": 0.2, "env": "hold"},
		{"f": [1047.0, 1047.0], "t": 0.08, "w": "square", "v": 0.2, "env": "hold"},
		{"f": [1319.0, 1319.0], "t": 0.08, "w": "square", "v": 0.2, "env": "hold"},
		{"f": [1568.0, 1568.0], "t": 0.3, "w": "square", "v": 0.22}]], "echo": ECHO},
}
const MENU_SFX := ["start", "select", "move", "error"]

var sim: Sim
var _phase := "attract"       # attract | select | play | over
var _phase_t := 0.0
var _portrait_req := false
var _root: Node3D
var _cam: Camera3D
var _ground_mat: ShaderMaterial
var _scroll_w := 0.0          # how far the ground has slid, world units
var _scroll_base := 0.0       # the part of it from before this sim's own scroll
var _terr_a := "ocean"        # the scenery up to _edge_d along the route, and beyond it (D-552)
var _terr_b := "ocean"
var _edge_d := -1.0e6
var _view_x := 0.0            # the middle of the slice of the field on screen
var _zone_at := Vector3(0, 0, 1.0e6)   # the landing zone's spot in the world
var _strip: Node3D
var _hit_fx: Node3D
const LOOP_PEAK := CAM_HEIGHT * 0.8   # D-574: at the top of the take-off loop the jet is 5 times its size on screen
const DIVE_FROM := CAM_HEIGHT * 1.1   # D-583: the height a diving fighter starts from (above the camera)
const LOOP_WIDEN := 1.3              # D-579: at the top of the loop it covers this much more of the screen than at the bottom
const RUN_REACH := 4.6               # D-575: how far up the screen the take-off run carries it before the loop
var _loop := 0.0                     # rad round the loop
const JET_WOBBLE_TIME := 0.7
const JET_WOBBLE_DEG := 30.0   # D-568: seen from straight above, less than this hardly shows
var _jet_shake := 0.0         # s of turbulence left after a hit
var _wing_fires: Array = []
var _burn := 0.0              # the afterburner's flash, 1 fading to 0
var _mm_rockets: MultiMesh
var _player_colours: Array = []
var _props: Node3D
var _prop_d := 0.0
var _prop_rng := RandomNumberGenerator.new()
var _island_in := 6.0
var _carrier: Node3D
var _player: Node3D
var _jet: Node3D
var _flames: Array = []
var _charge_ring: MeshInstance3D
var _charge_mat: ShaderMaterial
var _kicks: Array = []
var _kick_show := [0.0, 0.0]
var _enemy_nodes := {}
var _pickup_nodes := {}
var _flash_mat: StandardMaterial3D
var _mm_shots: MultiMesh
var _mm_balls: MultiMesh
var _mm_shells: MultiMesh
var _fx: Array = []           # {node, mat, t, life, kind}
var _fx_root: Node3D
var _scenes := {}
var _bomb := false
var _roll := false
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
var _select_index := 1
var _select_stage := false    # D-589: the menu's second page: which stage to start on
var _picked_difficulty := "normal"
var _over_t := -1.0
var _over_ui: Control
var _stage_label: Label
var _charge_sound: AudioStreamPlayer
var _shown_score := -1


func get_info() -> Dictionary:
	return {"id": "shmup", "title_key": "GAME_SHMUP_TITLE", "color": ACCENT, "font": TITLE_FONT, "buttons_min": 3, "logo": LOGO, "dmd_logo": DMD_LOGO, "backglass": BACKGLASS}


func start(_players: int) -> void:
	# Like Tilt Breaker (D-262, D-265): a portrait playfield; on a landscape
	# single screen the DMD and BACKGLASS sit in boxes beside it.
	_portrait_req = true
	Screens.want_side_panels(true, null, self)
	for s in SOUNDS:
		Audio.register_sfx(s, Synth.make(SOUNDS[s]))
	sim = Sim.new()
	sim.setup(int(Config.get_value("operator", "balls_per_game")), _start_difficulty(),
		int(str(Config.cli.get("ss-stage", "1"))))
	sim.events.clear()
	_build_world()
	_build_hud()
	_build_backglass()
	DebugTools.debug_action.connect(_on_debug_action)
	if Config.cli.has("ss-skip-intro"):   # dev: straight into play
		_begin_play()
	else:
		_enter_attract()


func on_action(action: StringName, pressed: bool) -> void:
	if not pressed:
		return
	match _phase:
		"attract":
			if action == &"start" or action == &"launch":
				_enter_select()
		"select":
			match action:
				&"flip_l", &"magna_l":
					_move_select(-1)
				&"flip_r", &"magna_r":
					_move_select(1)
				&"launch", &"start":
					_confirm_select()
		"play":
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
			if _over_t >= OVER_SKIP_AT:   # D-571: it stays until a button is pressed; any button will do
				_over_go = true


func back() -> bool:
	if _phase == "select":
		_select_ui.queue_free()
		_enter_attract()
		return true
	return false


func _process(delta: float) -> void:
	if sim == null:
		return
	_phase_t += delta
	if _phase != "play":   # the sim stands still: the scenery drifts on by itself
		_scroll_base += (sim.speed if _phase == "over" else Sim.SCROLL_SPEED) * KG * delta
	match _phase:
		"attract":
			_attract(delta)
		"select":
			if _phase_t > SELECT_IDLE_SECONDS:
				_select_ui.queue_free()
				_enter_attract()
		"play":
			_music_tick(delta)
			_dev_hooks()
			sim.axis = CabinetInput.steer_axis()
			var l := CabinetInput.is_down(&"flip_l")
			var r := CabinetInput.is_down(&"flip_r")
			if Config.cli.has("ss-auto"):   # dev: the autopilot flies
				var d := sim.auto_dir()
				l = d < 0
				r = d > 0
			sim.step(minf(delta, 0.05), l, r, _bomb, _roll)
			_bomb = false
			_roll = false
			_handle_events()
		"over":
			_over(delta)
	_scroll_w = _scroll_base + sim.scroll * KG
	_animate(delta)


func _sfx(sound_name: String) -> AudioStreamPlayer:
	# D-302, D-304: attract and selection screens play menu sounds only.
	if (_phase == "attract" or _phase == "select") and not (sound_name in MENU_SFX):
		return null
	return Audio.sfx(sound_name)


## Dev options (D-030 style): --ss-give=P,K,S  --ss-god  --ss-boss  --ss-clear-at=N
## --ss-over-at=N  --ss-bomb-at=N  --ss-roll-at=N  (seconds into play).
func _dev_hooks() -> void:
	var cli: Dictionary = Config.cli
	if cli.has("ss-god"):
		sim.god = true
	if cli.has("ss-give") and not has_meta("dev_give"):
		set_meta("dev_give", true)
		for k in str(cli["ss-give"]).split(","):
			sim.give(k)
	if sim.state != Sim.State.PLAY:
		return
	if cli.has("ss-boss") and not has_meta("dev_boss"):
		set_meta("dev_boss", true)
		sim.debug_boss()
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
	if cli.has("ss-roll-at") and _phase_t >= float(str(cli["ss-roll-at"])) and not has_meta("dev_roll"):
		set_meta("dev_roll", true)
		_roll = true
	if cli.has("ss-over-at") and _phase_t >= float(str(cli["ss-over-at"])) and not has_meta("dev_over"):
		set_meta("dev_over", true)
		sim.god = false
		sim.safe_t = 0.0
		sim._player_hit(99.0)
		_handle_events()


func _on_debug_action(action: StringName) -> void:
	if sim == null or _phase != "play":
		return
	sim.events.clear()
	match action:
		&"powerup":
			sim.spawn_pickup(sim._next_drop(), Vector2(sim.player_x, -2.0))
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
					_sfx("ss_shot")
			"shot_hit":
				_explode(_to_world(e[1], 0.3), 0.35, 0.16)
				_sfx("ss_hit")
				if _enemy_nodes.has(e[2]):
					var rec: Dictionary = _enemy_nodes[e[2]]
					rec.flash = 0.05
					# D-553: sparks and a piece or two of it fly off (not on every
					# shot of a stream: a few times a second each).
					if float(rec.sparked) <= 0.0:
						rec.sparked = 0.12
						var at := _to_world(e[1], float(rec.y) + 0.3)
						_hit_fx.sparks_at(at, 9, 5.0)
						_hit_fx.pieces(at, rec.colours, 1, 3.5)
			"roll":
				_sfx("ss_roll")
				_sfx("ss_takeoff")   # D-598: the engine opening up
			"roll_ready":
				_sfx("ss_roll_ready")
			"no_roll":
				_sfx("ss_no_bombs")
			"missile_fire":
				_sfx("ss_missile")
			"missile_gone":
				if e[2]:
					_explode(_to_world(e[1], 0.3), 0.9, 0.3)
			"speed_change":
				_burn = 1.0
				_sfx("ss_burner")
				_ring(_to_world(Vector2(sim.player_x, Sim.PLAYER_Y + 0.7), 0.1), 3.2, 0.45, Color(1.0, 0.7, 0.3))
			"enemy_spawn":
				_spawn_enemy_node(e[1], e[2])
			"enemy_gone":
				_free_enemy_node(e[1])
			"enemy_dead":
				_on_enemy_dead(e[1], e[2], e[3], e[4], e[5])
			"enemy_fire":
				_sfx("ss_enemy_fire")
			"bullet_pop":
				_explode(_to_world(e[1], 0.5), 0.4, 0.25)
			"pickup_spawn":
				_spawn_pickup_node(e[1], e[2])
			"pickup_gone":
				_free_pickup_node(e[1])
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
				Dmd.flash(tr("SS_NO_BOMBS"), 0.8, Dmd.RED)
			"bomb":
				_stop_charge()
				_sfx("ss_bomb")
				_shake = 0.6
				_ring(_to_world(e[1], 0.2), 22.0, 0.9, Color(1.0, 0.85, 0.5))
				_ring(_to_world(e[1], 0.2), 14.0, 0.7, Color(1.0, 0.5, 0.2))
				Dmd.flash(tr("SS_BOMB"), 0.9, Dmd.YELLOW)
			"player_hit":   # D-563: the shield took it: the jet and the screen shake
				_sfx("ss_shield")
				_shake = maxf(_shake, 0.3 + 0.25 * float(e[2]))
				_jet_shake = JET_WOBBLE_TIME
				_hit_fx.smoke_at(_to_world(e[1], 0.4), 5 + int(e[3]) * 4, Color(0.2, 0.2, 0.22, 0.6), 0.7, 1.4)
				var hit_at := _to_world(e[1], 0.3)
				_hit_fx.sparks_at(hit_at, 30, 7.0)
				_hit_fx.pieces(hit_at, _player_colours, 3 + int(e[3]) * 5, 5.0)
				if int(e[3]) > 0:
					_ring(_to_world(e[1], 0.2), 3.2, 0.45, Color(1.0, 0.35, 0.2))
					Dmd.flash(tr("SS_SHIELD_LOST"), 1.0, Dmd.RED)
			"player_dead":
				_stop_charge()
				# D-598: the jet goes down, burning, and crashes.
				var down := _model("player")
				_root.add_child(down)
				down.global_transform = _jet.global_transform
				_wreck_fall(down, Vector3(randf_range(-0.7, 0.7), 1.2, -0.5), true, _player_colours, true)
				_sfx("ss_boom_big")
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
				_sfx("ss_no_bombs")
				Dmd.flash(tr("SS_POWER_DOWN"), 1.2, Dmd.ORANGE)
			"extra_life":
				_sfx("ss_extra")
				Dmd.flash(tr("SS_EXTRA_LIFE"), 1.5, Dmd.GREEN)
			"boss_warning":
				# D-552: the boss's own scenery from here on, for as long as the fight lasts.
				_go_terrain(sim.boss_scenery(), 20.0)
				_sfx("ss_warning")
				_say(tr("SS_WARNING"), tr(BOSS_NAMES.get(e[1], "SS_WARNING")), 3.0, true)
				Dmd.flash(tr("SS_WARNING"), 2.5, Dmd.RED)
			"boss_dead":
				Audio.stop_music(3.0)   # D-573: the song fades out; the jingle waits for the landing
				_sfx("ss_boom_big")
				_shake = 0.9
				_say(tr("SS_STAGE_CLEAR"), "", 3.0)
				Dmd.flash(tr("SS_STAGE_CLEAR"), 2.5, Dmd.GREEN)
			"kick_dead":   # D-573: a wingman shot down
				_sfx("ss_boom")
				_explode(_to_world(e[1], 0.0), 1.0, 0.5)
				_hit_fx.pieces(_to_world(e[1], 0.0), _player_colours, 8, 5.0)
			"landing_start":
				Audio.play_music(JINGLE_CLEAR, 0.0, true, false)   # D-570, D-573: 11 s, the length of the landing and the tally
				_update_zone()
				_clear_zone()
				_say(tr("SS_LAND_TITLE"), tr("SS_LAND_HINT" if e[2] == "carrier" else "SS_LAND_HINT_STRIP"), 3.5)
			"landed":
				_sfx("ss_landed")
				var t: Dictionary = e[2]
				_say(tr(LAND_NAMES[e[1]]), tr("SS_TALLY") % [ScoreTable.format_score(int(t.landing_bonus)),
					int(t.bombs), ScoreTable.format_score(int(t.bomb_bonus))], Sim.LANDED_TIME - 0.6)
				Dmd.flash(tr(LAND_NAMES[e[1]]), 2.5, Dmd.GREEN if e[1] != "miss" else Dmd.RED)
			"game_over":
				_begin_over()


## The scenery changes to `terrain`, `ahead` world units up the route (D-552).
func _go_terrain(terrain: String, ahead: float) -> void:
	if terrain == _terr_b:
		return
	_terr_a = _terr_b
	_terr_b = terrain
	_edge_d = _scroll_w + ahead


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
		_say(tr("SS_STAGE") % sim.stage, tr(SCENERY_NAMES.get(terrain, "SS_SCENERY_OCEAN")), 2.6)
	if is_instance_valid(_stage_label):
		_stage_label.text = tr("SS_STAGE") % sim.stage


func _on_enemy_dead(id: int, kind: String, pos: Vector2, ground: bool, boss: bool) -> void:
	var y := GROUND_Y + 0.4 if ground else 0.3
	var big := boss or kind == "bomber" or kind == "gunboat"
	# D-553: what Turbo Run's crashes throw out: sparks, pieces of it, smoke.
	var colours: Array = _enemy_nodes[id].colours if _enemy_nodes.has(id) else []
	var at := _to_world(pos, y)
	_hit_fx.sparks_at(at, 150 if boss else (90 if big else 45), 14.0 if boss else (10.0 if big else 7.5))
	_hit_fx.pieces(at, colours, 30 if boss else (16 if big else 7), 9.0 if big else 5.5,
		Vector3.ZERO if ground else Vector3(0.0, 0.0, 2.0))
	_hit_fx.smoke_at(at, 14 if big else 5, Color(0.3, 0.3, 0.33, 0.4), 1.6 if big else 0.9, 2.2 if big else 1.2)
	if boss:
		for i in 14:
			_explode(_to_world(pos + Vector2(randf_range(-1.6, 1.6), randf_range(-2.4, 2.4)), y),
				randf_range(2.0, 4.5), randf_range(0.7, 1.3), i * 0.16)
	elif big:
		_sfx("ss_boom_big")
		for i in 4:
			_explode(_to_world(pos + Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)), y),
				randf_range(1.4, 2.4), randf_range(0.5, 0.9), i * 0.08)
	else:
		_sfx("ss_boom")
		_explode(_to_world(pos, y), 1.3 if kind == "fighter" else 1.7, 0.5)
	# D-598: a bomber doesn't vanish: what is left of it goes down, smoking, and crashes.
	if kind == "bomber" and _enemy_nodes.has(id):
		var hulk: Node3D = _enemy_nodes[id].root
		_enemy_nodes.erase(id)
		_wreck_fall(hulk, -hulk.global_transform.basis.z.normalized() * 0.7 + Vector3(0.0, 0.0, sim.speed * 0.25), true, colours)
	# D-594: what is destroyed on land leaves a burnt-out crater, smoking, with cinders.
	if ground and not boss and not WAKE_OF.has(kind):
		var gd := _scroll_w - at.z
		var terr: String = _terr_b if gd >= _edge_d else _terr_a
		if terr != "ocean" and not (terr == "jungle" and _in_river(at.x, gd)):
			_scorch(at, 0.75, 7.0, true)
	_free_enemy_node(id)


func _on_pickup(kind: String, pos: Vector2, gain: int) -> void:
	if kind == "M":
		_sfx("ss_medal")
		_popup(ScoreTable.format_score(gain), pos, Color(1.0, 0.85, 0.3))
		return
	_sfx("ss_pickup")
	var col: Color = PU_COLOURS.get(kind, Color.WHITE)
	var text: String = tr(PU_NAMES.get(kind, "SS_PU_P"))
	if gain > 0:
		text = ScoreTable.format_score(gain)
	elif kind == "P" and sim.weapon >= Sim.MAX_WEAPON:
		text = tr("SS_MAX_POWER")
	_popup(text, pos, col)
	Dmd.flash(text, 1.0, col)
	_ring(_to_world(pos, 0.2), 2.4, 0.35, col)


func _stop_charge() -> void:
	if is_instance_valid(_charge_sound):
		Audio.stop_sfx(_charge_sound, "ss_charge")
	_charge_sound = null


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
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.03, 0.2, 0.45)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.environment.ambient_light_energy = 0.6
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
	sun.light_energy = 0.9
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
	ground.material_override = _ground_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(ground)

	_props = Node3D.new()
	_root.add_child(_props)
	_prop_rng.seed = 4242
	_prop_d = -14.0   # fill the first screen
	_fx_root = Node3D.new()
	_root.add_child(_fx_root)

	_carrier = _model("carrier")
	_carrier.scale = Vector3.ONE * KG
	_root.add_child(_carrier)
	_strip = _model("airstrip")
	_strip.scale = Vector3.ONE * KG
	_strip.visible = false
	_root.add_child(_strip)
	_hit_fx = HitFx.new()
	_hit_fx.ground_y = GROUND_Y
	_hit_fx.landed = _piece_landed
	_hit_fx.name = "HitFx"
	_root.add_child(_hit_fx)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1.0, 0.95, 0.8, 0.3)
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

	_build_player()
	_mm_shots = _multimesh(Vector2(0.16, 0.8), Color(0.1, 0.5, 1.0), 0.0, 2, 1)   # D-585: blue energy bolts
	_mm_balls = _multimesh(Vector2(0.3, 0.42), Color(1.0, 0.16, 0.2), 1.0, 4, 2)   # D-585: small red fireballs
	_mm_shells = _multimesh(Vector2(0.7, 0.7), Color(1.0, 0.5, 0.1), 1.0, 4)
	_mm_rockets = _multimesh(Vector2(0.2, 0.62), Color(0.8, 0.9, 1.0), 0.0, 2)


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


func _build_player() -> void:
	_player = Node3D.new()
	_root.add_child(_player)
	_jet = _model("player")
	_player.add_child(_jet)
	_player_colours = _colours_of(_jet)
	for x in [-NOZZLE.x, NOZZLE.x]:
		var f := _plume(0.05)
		f.position = Vector3(x, NOZZLE.y, NOZZLE.z)
		_jet.add_child(f)
		_flames.append(f)
	# Fire and smoke from the wings when the shield is nearly gone (D-563):
	# particles (D-564), left behind in the air as the jet moves.
	for x in [-0.36, 0.36]:
		for smoke in [true, false]:
			var em := _wing_emitter(smoke)
			em.position = Vector3(x, 0.08 if smoke else 0.1, 0.3)
			_jet.add_child(em)
			_wing_fires.append(em)
	# The bomb's charge dial: a flat ring round the jet.
	_charge_ring = _ring_quad(2.6, Color(1.0, 0.8, 0.2), 0.86, 0.09, 0.0)
	_charge_mat = _charge_ring.material_override
	_player.add_child(_charge_ring)
	for sx in [-Sim.SIDEKICK_X, Sim.SIDEKICK_X]:
		var k := _model("player")
		k.scale = Vector3.ONE * 0.55
		k.position = Vector3(sx, 0, 0.5)
		k.visible = false
		_player.add_child(k)
		_kicks.append(k)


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


## D-582: where the director's turret (`turret.glb`, reusable) sits on each
## model that carries it: [place, size]. Its mesh is named "turret", so it
## is aimed like the placeholders' turrets.
const TURRETS := {
	"gunboat": [[Vector3(0.0, 0.29, -0.72), 0.62], [Vector3(0.0, 0.33, 1.02), 0.5]],
}


func _spawn_enemy_node(id: int, kind: String) -> void:
	var red := false
	for e in sim.enemies:
		red = red or (e.id == id and e.get("red", false))
	# D-578: a power-up flight of fighters is the director's red bandit.
	var own_red := red and kind == "fighter"
	var n := _model("red_bandit" if own_red else kind)
	_root.add_child(n)
	for mount in TURRETS.get(kind, []):   # D-582: the director's turret, on its mounts
		var gun := _model("turret")
		gun.position = mount[0]
		gun.scale = Vector3.ONE * float(mount[1])
		n.add_child(gun)
	if kind == "heli":   # D-581: the director's helicopter comes without rotor blades
		n.add_child(_rotor())
	var rec := {"root": n, "kind": kind, "flash": 0.0, "lit": false, "meshes": [], "turrets": [], "rotor": null,
		"colours": _colours_of(n), "sparked": 0.0, "y": 0.0}
	for c in n.find_children("*", "MeshInstance3D", true, false):
		rec.meshes.append(c)
		var cn := String(c.name)
		if cn.begins_with("turret"):
			rec.turrets.append(c)
		elif cn.begins_with("rotor"):
			rec.rotor = c
	if kind == "fighter":   # D-580: enemy jets have plumes too
		for x in [-NOZZLE.x * 0.8, NOZZLE.x * 0.8]:
			var f := _plume(0.04)
			f.position = Vector3(x, NOZZLE.y, 0.0)
			_set_plume(f, NOZZLE.z * 0.8, 0.75)
			n.add_child(f)
	for e in sim.enemies:
		if e.id == id and e.get("red", false) and not own_red:   # other power-up flights are tinted red
			var tint := StandardMaterial3D.new()
			tint.albedo_color = Color(0.9, 0.16, 0.12)
			tint.roughness = 0.5
			for c in rec.meshes:
				var skin := (c as MeshInstance3D).get_active_material(0) as BaseMaterial3D
				if skin != null and skin.albedo_texture != null:   # D-572: a painted model keeps its skin, tinted
					skin = skin.duplicate()
					skin.albedo_color = Color(1.0, 0.3, 0.25)
					(c as MeshInstance3D).set_surface_override_material(0, skin)
				else:
					(c as MeshInstance3D).set_surface_override_material(0, tint)
			rec.colours = [tint.albedo_color, Color(0.5, 0.1, 0.08)]
	_enemy_nodes[id] = rec


func _free_enemy_node(id: int) -> void:
	if _enemy_nodes.has(id):
		(_enemy_nodes[id].root as Node3D).queue_free()
		_enemy_nodes.erase(id)


func _animate_enemies(delta: float) -> void:
	for e in sim.enemies:
		if not _enemy_nodes.has(e.id):
			continue
		var rec: Dictionary = _enemy_nodes[e.id]
		var n: Node3D = rec.root
		var ground: bool = e.ground
		var y := GROUND_Y + 0.03 if ground else (-0.5 if e.kind == "bomber" else 0.0)
		rec.y = y
		rec.sparked = maxf(0.0, float(rec.sparked) - delta)
		var size := (CAM_HEIGHT - y) / CAM_HEIGHT
		# D-583: diving in from above: it starts over the camera and comes down
		# past it (so it really is close and big), nose down.
		var dive := clampf(float(e.get("dive", 0.0)) / Sim.DIVE_TIME, 0.0, 1.4) if e.entering and not e.boss else 0.0
		y += DIVE_FROM * pow(dive, 1.6)
		n.position = _to_world(e.pos, y)
		n.scale = Vector3.ONE * size
		n.rotation.x = -0.75 * minf(dive * 1.6, 1.0)
		var heading: float = -PI * 0.5 if rec.kind in UP_SCREEN else float(e.heading)
		var yaw := -heading - PI * 0.5
		n.rotation.y = yaw
		if e.kind == "fighter":   # D-580: it banks as hard as it turns, wings near upright in a hard turn
			n.rotation.z = lerp_angle(n.rotation.z, clampf(-float(e.get("turn", 0.0)) * 0.32, -1.3, 1.3), minf(1.0, delta * 9.0))
		for t in rec.turrets:
			(t as Node3D).rotation.y = (-float(e.aim) - PI * 0.5) - yaw
		if rec.rotor != null:
			(rec.rotor as Node3D).rotation.y += delta * 30.0
		rec.flash = maxf(0.0, float(rec.flash) - delta)
		var lit: bool = rec.flash > 0.0
		if lit != rec.lit:
			rec.lit = lit
			for c in rec.meshes:
				(c as MeshInstance3D).material_overlay = _flash_mat if lit else null


func _spawn_pickup_node(id: int, kind: String) -> void:
	var n: Node3D
	if kind == "M":
		n = _model("medal")
		n.scale = Vector3.ONE * 1.3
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
		n.scale = Vector3.ONE * 1.25
	_root.add_child(n)
	_pickup_nodes[id] = n


func _free_pickup_node(id: int) -> void:
	if _pickup_nodes.has(id):
		(_pickup_nodes[id] as Node3D).queue_free()
		_pickup_nodes.erase(id)


func _animate_pickups(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for p in sim.pickups:
		if not _pickup_nodes.has(p.id):
			continue
		var n: Node3D = _pickup_nodes[p.id]
		n.position = _to_world(p.pos, 0.1)
		if p.kind == "M":
			n.rotation.y = t * 4.0
		else:
			var s := 1.25 + 0.12 * sin(t * 7.0)   # a slow throb, so it is seen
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
	_fx.append({"node": m, "mat": mat, "t": -delay, "life": life, "kind": "boom"})


## D-586: the ships whose wakes the water draws: half width and half length
## on the water, before KG.
const WAKE_OF := {"gunboat": Vector2(0.33, 1.3), "battleship": Vector2(1.1, 3.9)}
const CARRIER_WAKE := Vector2(1.7, 6.9)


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
		_wake_ship("carrier", _carrier.position, CARRIER_WAKE * KG, delta)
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
	_ground_mat.set_shader_parameter("wake_n", ships.size())
	while ships.size() < WAKE_SHIPS:
		ships.append(Vector4())
		info.append(Vector4())
	while marks.size() < WAKE_SHIPS * TRAIL_MARKS:
		marks.append(Vector4())
	_ground_mat.set_shader_parameter("wakes", ships)
	_ground_mat.set_shader_parameter("wake_info", info)
	_ground_mat.set_shader_parameter("trail", marks)


## D-598: an aircraft shot down falls to the ground: it rolls and noses
## over as it goes, trailing smoke (and flame), and where it comes down
## there is an explosion, wreckage, and a crater on land or a great splash
## on water. `node` is the aircraft's own model; this takes it over.
var _wrecks: Array = []


func _wreck_fall(node: Node3D, vel: Vector3, flames: bool, colours: Array, alarm: bool = false) -> void:
	# D-599: it takes Sim.CRASH_TIME to come down, whatever its height and start.
	var fall := 2.0 * (node.global_position.y - GROUND_Y + vel.y * Sim.CRASH_TIME) / (Sim.CRASH_TIME * Sim.CRASH_TIME)
	var snd := _sfx("ss_fall")
	_wrecks.append({"node": node, "vel": vel, "fall": fall, "snd": snd, "stream": snd.stream if snd != null else null, "alarm": _sfx("ss_alarm") if alarm else null, "spin": randf_range(2.5, 4.5) * (1.0 if randf() < 0.5 else -1.0),
		"flames": flames, "colours": colours, "t": 0.0})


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
		n.rotation.x = move_toward(n.rotation.x, -0.9, delta * 0.4)
		var at := n.global_position
		var key := "wreck%d" % n.get_instance_id()
		for i in _hit_fx.owed(key, 34.0, delta):
			var shade := randf_range(0.08, 0.2)
			_hit_fx.puff(at + Vector3(randf_range(-0.15, 0.15), 0.0, randf_range(-0.15, 0.15)), Vector3(randf_range(-0.3, 0.3), 0.6, _hit_fx.drift),
				Color(shade, shade, shade, 0.55), randf_range(0.28, 0.42), Vector2(1.0, 3.2), randf_range(1.0, 1.7), 0.4, 0.8)
		if wr.flames:
			for i in _hit_fx.owed(key + "f", 26.0, delta):
				_hit_fx.puff(at + Vector3(randf_range(-0.2, 0.2), 0.05, randf_range(-0.2, 0.2)), vel * 0.5,
					Color(1.0, randf_range(0.4, 0.75), 0.1, 0.85), randf_range(0.16, 0.3), Vector2(1.0, 0.4), randf_range(0.18, 0.34), 0.0, 1.0)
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
		_sfx("ss_boom_big")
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
func _in_river(x: float, d: float) -> bool:
	return absf(x - sin(d * 0.13) * 3.2 + 1.2) - 0.75 - 0.3 * sin(d * 0.5) < 0.0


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
		# Cinders: glowing specks carried up on the heat.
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
		em.amount = 22
		em.lifetime = 1.6
		em.lifetime_randomness = 0.5
		em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		em.emission_sphere_radius = 0.3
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
		em.scale = Vector3.ONE / (radius * 2.0)   # (the patch is scaled; the cinders are not)
		em.position.y = 0.05
		n.add_child(em)
		n.set_meta("cinders", em)
	_burns.append({"node": n, "left": smoke, "total": smoke, "crater": crater, "mat": mat, "radius": radius, "age": 0.0})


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
			_hit_fx.puff(at + Vector3(randf_range(-0.1, 0.1), 0.1, randf_range(-0.1, 0.1)) * (2.0 if big else 1.0),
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
			Color(0.78, 0.64, 0.4, 0.7) if terrain == "desert" else Color(0.3, 0.24, 0.14, 0.6), 0.3 * k, Vector2(1.0, 3.0), 0.7, 0.4, 2.5)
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
	_ground_mat.set_shader_parameter("splash_n", list.size())
	while list.size() < SPLASH_MAX:
		list.append(Vector4())
	_ground_mat.set_shader_parameter("splashes", list)


func _ring(at: Vector3, size: float, life: float, tint: Color) -> void:
	var m := _ring_quad(size, tint, 0.1, 0.07, 0.15)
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
				_sfx("ss_boom")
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
			_prop("cloud", _prop_rng.randf_range(-12.0, 12.0), d, CLOUD_Y, _prop_rng.randf_range(4.0, 8.0))
		if land:
			match terrain:
				"desert":
					for i in _prop_rng.randi_range(2, 4):
						var kind: String = ["rock", "cactus", "cactus", "rock", "palm", "cactus", "bunker", "hangar"][_prop_rng.randi() % 8]
						_prop(kind, _prop_x(kind), d + _prop_rng.randf_range(-0.8, 0.8), GROUND_Y,
							_prop_rng.randf_range(0.9, 1.4))
				_:
					for i in _prop_rng.randi_range(4, 8):
						var kind: String = ["tree", "tree", "tree", "tree", "rock", "palm", "bunker"][_prop_rng.randi() % 7]
						_prop(kind, _prop_x(kind), d + _prop_rng.randf_range(-0.8, 0.8), GROUND_Y,
							_prop_rng.randf_range(1.0, 1.7))
		elif not near_edge:
			_island_in -= 1.0
			if _island_in <= 0.0:
				_island_in = _prop_rng.randf_range(3.0, 7.0)
				# Off to the sides, so the middle of the sea stays clear for the ships.
				var side := -1.0 if _prop_rng.randf() < 0.5 else 1.0
				_prop("island", side * _prop_rng.randf_range(6.0, 12.5), d, GROUND_Y, _prop_rng.randf_range(1.0, 1.9))
			elif _prop_rng.randf() < 0.12:
				_prop("rock", _prop_rng.randf_range(-12.5, 12.5), d, GROUND_Y, _prop_rng.randf_range(0.6, 1.0))
	for c in _props.get_children():
		if (c as Node3D).position.z + _props.position.z > 22.0:
			c.queue_free()


## Where across the route a land prop stands. The middle is where tanks, guns
## and the boss are, and they must never be hidden or mistaken: buildings and
## rocks keep to the sides, and so do most trees.
func _prop_x(kind: String) -> float:
	var x := _prop_rng.randf_range(-13.0, 13.0)
	var small := kind == "cactus" or kind == "palm"
	if absf(x) < 5.6 and (not small) and (kind != "tree" or _prop_rng.randf() < 0.75):
		x = (-1.0 if x < 0.0 else 1.0) * _prop_rng.randf_range(5.8, 13.0)
	return x


## Is the point (x across, d along the route) on the landing zone?
func _on_zone(x: float, d: float) -> bool:
	var half: Vector2 = ZONE_HALF[sim.zone]
	return absf(d - (_scroll_w - _zone_at.z)) < half.y and absf(x - _zone_at.x) < half.x


## Where the landing zone is now (it is a place on the ground: D-552).
func _update_zone() -> void:
	_zone_at = _to_world(Vector2(sim.carrier_x, sim.carrier_y), GROUND_Y)


## The zone has just been placed ahead: no scenery stands on it.
func _clear_zone() -> void:
	for c in _props.get_children():
		var n := c as Node3D
		if not n.has_meta("cloud") and _on_zone(n.position.x, -n.position.z):
			n.queue_free()


func _prop(kind: String, x: float, d: float, y: float, size: float) -> void:
	if kind != "cloud" and _on_zone(x, d):
		return
	var n: Node3D
	if kind == "cloud":
		var m := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(size, size * 0.7)
		m.mesh = pm
		var mat := ShaderMaterial.new()
		mat.shader = CLOUD_SHADER
		mat.set_shader_parameter("seed", _prop_rng.randf() * 20.0)
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_meta("cloud", true)
		n = m
	else:
		n = _model(kind)
		n.scale = Vector3.ONE * (minf(size, 1.0) if kind in ["bunker", "hangar"] else size)
		n.rotation.y = _prop_rng.randf() * TAU
	n.position = Vector3(x, y, -d)
	_props.add_child(n)


# --- per-frame ----------------------------------------------------------------------------
func _animate(delta: float) -> void:
	if Screens.side_panels:   # D-267: the side panels keep clear of the field
		var b := Vector2(Screens.table_base())
		Screens.set_play_half_width((Sim.VIEW_HALF + 0.3) / (16.0 * b.x / b.y))
	_set_view(sim.view_x if (_phase == "play" or _phase == "over") else 0.0)
	_ground_mat.set_shader_parameter("scroll", _scroll_w)
	_ground_mat.set_shader_parameter("terrain_a", TERRAINS.get(_terr_a, 0))
	_ground_mat.set_shader_parameter("terrain_b", TERRAINS.get(_terr_b, 0))
	_ground_mat.set_shader_parameter("edge_d", _edge_d)
	_props.position.z = _scroll_w
	_update_zone()
	_hit_fx.drift = sim.speed * 0.5
	_set_wakes(delta)
	_set_splashes(delta)
	_animate_burns(delta)
	_animate_wrecks(delta)
	_spawn_props()
	_animate_player(delta)
	_animate_enemies(delta)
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
	var playing := _phase == "play" or _phase == "over"
	# (0.22: the model's wheels are that far under its middle, D-574.)
	var deck_y := GROUND_Y + float(DECK_Y[sim.zone]) * KG + 0.22
	var y := lerpf(deck_y, 0.0, sim.alt)
	_player.visible = playing and sim.alive
	var size := ((CAM_HEIGHT - y) / CAM_HEIGHT) * lerpf(0.82, 1.0, sim.alt)
	# D-574: the take-off is a loop: off the deck, up to the camera, over on
	# its back at the top and down to the height it fights at.
	_loop = 0.0
	var ahead := 0.0
	if sim.state == Sim.State.TAKEOFF:
		var at := _takeoff_at(sim.state_t / Sim.TAKEOFF_TIME)
		ahead = at.x
		y += at.y   # (not made up for in its size: it really comes close)
		_loop = at.z
	_player.position = _to_world(Vector2(sim.player_x, Sim.PLAYER_Y - ahead), y)
	_player.scale = Vector3.ONE * size
	# Banks into its turns; blinks while it can't be hurt.
	if sim.roll_t > 0.0:   # D-558: one full turn about its nose
		var rk := 1.0 - sim.roll_t / Sim.ROLL_TIME
		_jet.rotation.z = -sim.roll_dir * TAU * smoothstep(0.0, 1.0, rk)
	else:
		_jet.rotation.z = lerp_angle(_jet.rotation.z, -sim.player_vx / Sim.PLAYER_MAX_SPEED * 0.75, minf(1.0, delta * 12.0))
	# It blinks while it can't be hurt: after a respawn or a bomb, and through a roll (D-562).
	var safe := sim.roll_t > 0.0 or (sim.safe_t > 0.0 and sim.state == Sim.State.PLAY)
	_jet.visible = not safe or fmod(sim.time, 0.14) < 0.09
	var thrust := 0.55 + 0.1 * sin(sim.time * 50.0)
	if sim.state == Sim.State.TAKEOFF:
		thrust = 1.3 + 0.2 * sin(sim.time * 60.0)
	elif sim.state == Sim.State.LANDED:
		thrust = 0.0
	elif sim.state == Sim.State.LANDING:
		thrust *= 1.0 - 0.7 * clampf(sim.state_t / Sim.LANDING_TIME, 0.0, 1.0)
	# The afterburner (D-553): a flash and a long flame when the speed changes.
	_burn = maxf(0.0, _burn - delta * 0.8)
	thrust += _burn * (1.6 + 0.3 * sin(sim.time * 70.0))
	for f in _flames:
		var fl: MeshInstance3D = f
		_set_plume(fl, NOZZLE.z, thrust * 1.5, 1.0 + _burn * 1.2)
	# Hit: turbulence (D-564): the nose dips and lifts a few degrees, twice, dying away.
	_jet_shake = maxf(0.0, _jet_shake - delta)
	var wob := _jet_shake / JET_WOBBLE_TIME
	_jet.rotation.x = deg_to_rad(JET_WOBBLE_DEG) * sin((1.0 - wob) * TAU * 2.0) * wob + _loop
	# Nearly out of shield: the wings burn and smoke.
	var burning := playing and sim.alive and sim.alt > 0.5 and sim.shield < Sim.SHIELD_LOW
	for em in _wing_fires:
		(em as CPUParticles3D).emitting = burning
		(em as CPUParticles3D).gravity = Vector3(0.0, 0.0, sim.speed * 2.0)
	var charging := sim.bomb_hold > 0.0
	_charge_ring.visible = charging
	if charging:
		_charge_mat.set_shader_parameter("arc", sim.bomb_hold / Sim.BOMB_HOLD)
	for i in _kicks.size():
		var k: Node3D = _kicks[i]
		_kick_show[i] = move_toward(_kick_show[i], 1.0, delta * 2.5) if sim.kicks[i] else 0.0   # D-573: shot down, it is gone at once
		k.visible = _kick_show[i] > 0.01
		var side := -1.0 if i == 0 else 1.0
		# They fly in from behind and hold station off each wing.
		k.position = Vector3(side * Sim.SIDEKICK_X, 0.0, lerpf(6.0, Sim.SIDEKICK_Y, _kick_show[i]))
		# (After a barrel roll the jet's own angle is a whole turn on: D-579.)
		k.rotation.z = _jet.rotation.z if sim.roll_t > 0.0 else wrapf(_jet.rotation.z, -PI, PI) * 0.8
		k.rotation.x = _jet.rotation.x   # D-573: they pitch with the jet
	# The landing zone, a carrier or a strip (D-552): it stays where it is on
	# the ground, under the jet at take-off and coming up the screen to land on.
	var on_screen := playing and sim.carrier_y > -34.0 and sim.carrier_y < Sim.HALF_H + 22.0
	_carrier.visible = on_screen and sim.zone == "carrier"
	_strip.visible = on_screen and sim.zone == "strip"
	_carrier.position = _zone_at
	_strip.position = _zone_at


func _animate_bullets() -> void:
	var n := mini(sim.shots.size(), _mm_shots.instance_count)
	_mm_shots.visible_instance_count = n
	for i in n:
		var s: Dictionary = sim.shots[i]
		var v: Vector2 = s.vel
		_mm_shots.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -atan2(v.x, -v.y)), _to_world(s.pos, 0.15)))
	var balls := 0
	var shells := 0
	for b in sim.bullets:
		var at := _to_world(b.pos, 0.5)
		if b.kind == "shell":
			if shells < _mm_shells.instance_count:
				_mm_shells.set_instance_transform(shells, Transform3D(Basis(), at))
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
		_mm_rockets.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -atan2(v.x, -v.y)), at))
		_hit_fx.puff(at, Vector3.ZERO, Color(0.9, 0.9, 0.95, 0.35), 0.3, Vector2(0.7, 1.6), 0.35, 0.0, 0.0)


# --- HUD and DMD -----------------------------------------------------------------------
## The TABLE shows only what is needed without looking away: bombs (bottom
## left of the field), jets left (bottom right) and the boss's health (top).
## Every slot is always there, lit or dark (pillar 6). The score is on the DMD.
class Hud extends Control:
	const SIDE_COLOUR := Color(0.02, 0.03, 0.07)
	var bombs := 0
	var max_bombs := 5
	var shield := 3.0
	var shield_cap := 3
	var spare := 0              # D-590: jets in reserve
	var boss := -1.0
	var field_w := 1080.0
	var shown := false
	var blips: Array = []       # the radar (D-556): [x, y, 0 air / 1 ground / 2 boss], in field units
	var view_x := 0.0
	var player_x := 0.0
	var player_on := true
	const RADAR := Rect2(30.0, 112.0, 210.0, 210.0)

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# D-555: the game is drawn in its 9:16 slice only. On a screen wider than
		# that, what lies beside the slice is covered.
		var side := (size.x - field_w) * 0.5
		if side > 0.5:
			draw_rect(Rect2(0.0, 0.0, side, size.y), SIDE_COLOUR)
			draw_rect(Rect2(size.x - side, 0.0, side, size.y), SIDE_COLOUR)
		if not shown:
			return
		# Drawn for a 1080-wide field and scaled to the field's real width (a
		# landscape single screen has a much narrower one).
		var k := field_w / 1080.0
		draw_set_transform(Vector2(size.x * 0.5 - field_w * 0.5, 0.0), 0.0, Vector2(k, k))
		var h := size.y / k
		var y := h - 70.0
		for i in max_bombs:
			var c := Vector2(60.0 + i * 58.0, y)
			var on := i < bombs
			var col := Color(1.0, 0.8, 0.2) if on else Color(0.0, 0.0, 0.0, 0.35)
			draw_circle(c + Vector2(0, 6), 19.0, Color(0, 0, 0, 0.55))
			draw_circle(c + Vector2(0, 6), 15.0, col)
			draw_rect(Rect2(c + Vector2(-6, -22), Vector2(12, 14)), col)
			draw_rect(Rect2(c + Vector2(-14, -28), Vector2(28, 7)), col)
		# The shield (D-563): three levels, bottom right. A level shows how full
		# it is; one that is lost is an empty, dark red frame. Red when nearly out.
		var low := shield < Sim.SHIELD_LOW
		for i in Sim.SHIELD_LEVELS:
			var r := Rect2(1080.0 - 40.0 - (Sim.SHIELD_LEVELS - i) * 96.0, y - 22.0, 84.0, 40.0)
			var fill := clampf(shield - i, 0.0, 1.0)
			var lost := i >= shield_cap
			draw_rect(r.grow(5.0), Color(0, 0, 0, 0.55))
			draw_rect(r, Color(0.25, 0.03, 0.03, 0.7) if lost else Color(0.0, 0.0, 0.0, 0.35))
			if fill > 0.0:
				draw_rect(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)),
					Color(1.0, 0.25, 0.2) if low else Color(0.3, 0.75, 1.0))
			draw_rect(r, Color(0.6, 0.1, 0.1, 0.9) if lost else Color(0.8, 0.95, 1.0, 0.7), false, 3.0)
		# D-590: the jets in reserve, small, above the shield.
		for i in spare:
			var c := Vector2(1080.0 - 62.0 - i * 56.0, y - 70.0)
			var jet := PackedVector2Array([c + Vector2(0, -22), c + Vector2(7, -4), c + Vector2(20, 10), c + Vector2(6, 10), c + Vector2(10, 20), c + Vector2(-10, 20), c + Vector2(-6, 10), c + Vector2(-20, 10), c + Vector2(-7, -4)])
			draw_colored_polygon(jet, Color(0.8, 0.95, 1.0, 0.9))
			draw_polyline(jet + PackedVector2Array([jet[0]]), Color(0, 0, 0, 0.7), 3.0)
		_draw_radar()
		if boss >= 0.0:
			var r := Rect2(108.0, 60.0, 864.0, 26.0)
			draw_rect(r.grow(5.0), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(boss, 0.0, 1.0), r.size.y)),
				Color(1.0, 0.25, 0.2).lerp(Color(1.0, 0.85, 0.2), clampf(boss, 0.0, 1.0)))


	## The radar (D-556): the whole field, see-through, with a dot for every
	## enemy, the jet, and a darker frame round the slice the screen shows.
	func _draw_radar() -> void:
		var r := RADAR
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
			var me := r.position + Vector2((player_x + Sim.HALF_W) * sx, (Sim.PLAYER_Y + Sim.HALF_H) * sy)
			draw_colored_polygon(PackedVector2Array([me + Vector2(0, -8), me + Vector2(6, 6), me + Vector2(-6, 6)]), Color(0.4, 0.8, 1.0, 0.95))


func _build_hud() -> void:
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
	_msg = UI.styled_label("", TITLE_FONT, 3)
	_sub = UI.styled_label("", TITLE_FONT, 1)
	_msg_box.add_child(_msg)
	_msg_box.add_child(_sub)
	_msg_box.add_child(UI.spacer(520))
	_msg_box.modulate.a = 0.0
	_msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_msg_box)


func _say(text: String, sub: String = "", seconds: float = 2.0, blink: bool = false) -> void:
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
	_hud.field_w = b.y * FIELD_PX
	var k := b.y / 1920.0
	_ui.scale = Vector2(k, k)
	_ui.position = Vector2((b.x - 1080.0 * k) * 0.5, 0.0)
	_hud.shown = _phase == "play"
	_hud.bombs = sim.bombs
	_hud.shield = sim.shield
	_hud.shield_cap = sim.shield_cap
	_hud.spare = maxi(0, sim.lives - 1) if sim.alive else sim.lives
	_hud.boss = float(sim.boss.hp) / float(sim.boss.max_hp) if not sim.boss.is_empty() else -1.0
	_hud.view_x = sim.view_x
	_hud.player_x = sim.player_x
	_hud.player_on = sim.alive
	_hud.blips.clear()
	for e in sim.enemies:
		_hud.blips.append([e.pos.x, e.pos.y, 2 if e.boss else (1 if e.ground else 0)])
	_hud.queue_redraw()
	if _shown_score != sim.score:
		_shown_score = sim.score
		score_changed.emit(0, sim.score)


## The DMD in play: the score, and under it the spare jets, the bombs, the
## gun's level and the stage.
func _dmd_draw(p: Variant) -> void:
	var s := ScoreTable.format_score(sim.score)
	p.text_center(s, 2, 2, Dmd.YELLOW)
	# The barrel roll (D-558): a cyclone in the top left corner, lit when it is
	# ready and dark while it recovers (always there: pillar 6).
	var ready: bool = sim.roll_cd <= 0.0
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
		var c: Color = Dmd.RED if i < sim.weapon else Color(0.12, 0.12, 0.14)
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
	_stage_label = UI.styled_label("", TITLE_FONT, 2)
	_stage_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_stage_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_stage_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_stage_label.offset_bottom = -36
	add_to_backglass(_stage_label)


# --- attract, difficulty, play, game over -----------------------------------------------------
func _enter_attract() -> void:
	_phase = "attract"
	_phase_t = 0.0
	_attract_ui = UI.vstack(80)
	_attract_ui.add_child(_logo_rect(960))
	Audio.play_music(MUSIC_ATTRACT)
	_attract_blink = UI.styled_label(tr("SS_PRESS_START"), TITLE_FONT, 2)
	_attract_ui.add_child(_attract_blink)
	_ui.add_child(_attract_ui)
	var title: String = tr("GAME_SHMUP_TITLE")
	_attract_steps = [
		[func(): Dmd.show_image(load(DMD_LOGO)), 3.0],
		[func(): Dmd.show_text(title, tr("SS_PRESS_START"), Dmd.RED, Dmd.WHITE), 2.5],
		[func(): Dmd.show_text(tr("SS_EXTRA_AT"), "  ".join(Sim.EXTRA_LIFE_AT.map(
			func(v): return ScoreTable.format_score(int(v)))), Dmd.CYAN, Dmd.YELLOW), 2.2],
		[func(): Dmd.show_text(tr("ATTRACT_HIGH_SCORES"), "", Dmd.YELLOW), 1.4],
	]
	var table: Array = HighScores.get_table("shmup")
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
	_sfx("select")
	_select_stage = false
	_select_index = maxi(0, Sim.DIFFICULTY_ORDER.find(_start_difficulty()))
	var rows: Array = []
	for d in Sim.DIFFICULTY_ORDER:
		rows.append([tr(DIFF_NAMES[d]), _diff_info(d)])
	_build_select(rows)


## The menu's rows: [big name, small line under it].
func _build_select(rows: Array) -> void:
	if is_instance_valid(_select_ui):
		_select_ui.queue_free()
	# A dark backdrop over the whole TABLE, so the choices read over any scenery (as D-368).
	_select_ui = Control.new()
	_select_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_select_ui.add_child(UI.fill(Color(0.0, 0.02, 0.08, 0.6)))
	var col := UI.vstack(70)
	_select_ui.add_child(col)
	_select_rows.clear()
	for r in rows:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UI.styled_label(r[0], TITLE_FONT, 3))
		row.add_child(UI.label(r[1], 36, UI.WHITE))
		col.add_child(row)
		_select_rows.append(row)
	col.add_child(UI.label(tr("SS_SELECT_HINT"), 36, UI.CYAN))
	_ui.add_child(_select_ui)
	_refresh_select()


func _stage_scenery(i: int) -> String:
	return tr(SCENERY_NAMES.get(str(Sim.STAGES[i].scenery), "SS_SCENERY_OCEAN"))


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
	for i in _select_rows.size():
		# The choice shows by brightness only: nothing moves (pillar 6).
		(_select_rows[i] as Control).modulate = Color.WHITE if i == _select_index else Color(0.45, 0.45, 0.5, 0.55)
	if _select_stage:
		Dmd.show_text(tr("SS_STAGE") % (_select_index + 1), _stage_scenery(_select_index), Dmd.YELLOW, Dmd.WHITE)
		return
	var cur: String = Sim.DIFFICULTY_ORDER[_select_index]
	Dmd.show_text(tr(DIFF_NAMES[cur]), _diff_info(cur), Dmd.YELLOW, Dmd.WHITE)


func _confirm_select() -> void:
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
			_sfx("select")
			var rows: Array = []
			for i in Sim.STAGES.size():
				rows.append([tr("SS_STAGE") % (i + 1), _stage_scenery(i)])
			_build_select(rows)
			return
	else:
		stage = _select_index + 1
	if is_instance_valid(_select_ui):
		_select_ui.queue_free()
	sim = Sim.new()
	sim.setup(int(Config.get_value("operator", "balls_per_game")), _picked_difficulty, stage)
	sim.events.clear()
	_begin_play()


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
	# A strip that clips, just above the bombs and the shield bar.
	_ticker = Control.new()
	_ticker.clip_contents = true
	_ticker.position = Vector2(0, 1722)
	_ticker.size = Vector2(1080, 64)
	_ticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_ticker)
	var l := UI.label(tr("SS_NOW_PLAYING") % tr(SONGS[_song][1]), 48, Color(1.0, 0.85, 0.3))
	l.position = Vector2(1080, 4)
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
	Audio.sfx("start")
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
	_clear_zone()
	_on_stage_start()
	_play_song(_last_song)   # D-570: the song the last game was on


var _over_go := false
var _over_prompt: Control


func _begin_over() -> void:
	_over_go = false
	_phase = "over"
	_over_t = 0.0
	_stop_charge()
	_song = -1
	Audio.play_music(MUSIC_OVER, 0.6, true, false)   # D-570 (it plays on after the game leaves)


func _over(delta: float) -> void:
	var before := _over_t
	_over_t += delta
	if before < OVER_TEXT_AT and _over_t >= OVER_TEXT_AT:
		var shade := UI.fill(Color(0, 0, 0, 0))
		_ui.add_child(shade)
		shade.create_tween().tween_property(shade, "color:a", 0.6, 0.6)
		_over_ui = UI.vstack(50)
		_over_ui.add_child(UI.styled_label(tr("SS_GAME_OVER"), TITLE_FONT, 4))
		_over_ui.add_child(UI.spacer(30))
		_over_ui.add_child(UI.styled_label(tr("SS_FINAL_SCORE"), TITLE_FONT, 2))
		_over_ui.add_child(UI.styled_label(ScoreTable.format_score(sim.score), TITLE_FONT, 3))
		_over_ui.add_child(UI.spacer(60))
		_over_prompt = UI.styled_label(tr("SS_PRESS_BUTTON"), TITLE_FONT, 2)
		_over_prompt.modulate.a = 0.0
		_over_ui.add_child(_over_prompt)
		_over_ui.modulate.a = 0.0
		_ui.add_child(_over_ui)
		_over_ui.create_tween().tween_property(_over_ui, "modulate:a", 1.0, 0.5)
		Dmd.show_text(tr("DMD_GAME_OVER"), ScoreTable.format_score(sim.score), Dmd.RED, Dmd.YELLOW)
	if is_instance_valid(_over_prompt):
		_over_prompt.modulate.a = (1.0 if fmod(_over_t, 0.9) < 0.55 else 0.0) if _over_t >= OVER_SKIP_AT else 0.0
	if _over_go:
		_over_go = false
		_over_t = -1.0
		_phase = "done"
		finished.emit([sim.score])


func _exit_tree() -> void:
	_stop_charge()
	_stop_songs(0.5)
	if _portrait_req:
		Screens.want_side_panels(false, null, self)
	super._exit_tree()
