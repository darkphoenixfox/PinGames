## NEON MAW (D-654): the view of games/well/sim.gd. The well is a real tube
## in 3D, seen from over its rim; everything in it is drawn as light: lines
## with a dark fill, and glow. The sim's lanes and depths are placed on the
## tube by _frame(); nothing here decides anything.
extends "res://core/game_module.gd"

const UI = preload("res://core/ui/ui.gd")
const Sim = preload("res://games/well/sim.gd")
const Synth = preload("res://core/util/synth.gd")
const ScoreTable = preload("res://core/util/score_table.gd")
const DmdAnims = preload("res://games/well/dmd_anims.gd")
const Tutorial = preload("res://core/tutorial.gd")
const Controls = preload("res://core/controls.gd")
const LANE_SHADER = preload("res://games/well/shaders/lane.gdshader")
const SPACE_SHADER = preload("res://games/well/shaders/space.gdshader")

const ACCENT := Color("3ec7ff")
const TITLE_FONT := "metal"
const MSG_FONT := "metal"
const LOGO := "res://assets/textures/well/logo.png"
const DMD_LOGO := "res://assets/textures/well/dmd_logo.png"
const BACKGLASS := "res://assets/textures/well/backglass.png"
const SPACE := "res://assets/textures/well/space.png"
const MUSIC := "res://assets/audio/music/well/%s.ogg"   # attract, play_1..3, boss, over: played if they are there

const RADIUS := 4.0           # the rim's size (the sim's shapes are in a unit circle)
const STRETCH := 1.3          # the rim is drawn taller than wide: the TABLE is
const WIDE_ZOOM := 1.55        # on a wide screen the well is the height that allows, not the 9:16 width
const DEPTH := 24.0           # the well's length
const CAM_Z := 9.6
const CAM_Y := 0.9            # the camera is above the axis: the rim sits low, the bottom is seen past it
const CAM_FOV := 60.0         # across the screen's width
const LINE := 0.055           # a drawn line's thickness
const MODE_NAMES := {"arcade": "NM_MODE_ARCADE", "rush": "NM_MODE_RUSH", "iron": "NM_MODE_IRON"}
const MODE_INFO := {"arcade": "NM_INFO_ARCADE", "rush": "NM_INFO_RUSH", "iron": "NM_INFO_IRON"}
const SELECT_IDLE_SECONDS := 20.0
const OVER_TEXT_AT := 1.4
const OVER_SKIP_AT := 2.6

## Each well's light: [the lanes, the rim walkers' warning].
const PALETTE := [Color(0.1, 0.55, 1.0), Color(0.85, 0.2, 1.0), Color(0.15, 0.95, 0.5), Color(1.0, 0.5, 0.12),
	Color(1.0, 0.16, 0.3), Color(0.35, 0.4, 1.0), Color(0.95, 0.85, 0.2), Color(0.1, 0.9, 0.9)]

const WHITE := Color(1, 1, 1)
const RIDER_COL := Color(0.3, 0.95, 1.0)
const CORE_COL := Color(0.4, 1.0, 0.95)
const BOLT_COL := Color(1.0, 0.9, 0.3)
const KIND_COL := {
	"crawler": Color(1.0, 0.2, 0.25), "weaver": Color(0.3, 1.0, 0.35), "spitter": Color(1.0, 0.85, 0.15),
	"twin": Color(1.0, 0.3, 0.9), "kid": Color(1.0, 0.45, 0.85), "mine": Color(1.0, 0.5, 0.1),
	"dart": Color(0.9, 0.95, 1.0), "brute": Color(0.65, 0.35, 1.0),
}
## What each thing is: closed outlines across its lane (x across, y up from
## the lane's floor, lane width about 2), drawn out along the lane by `len`.
const SHAPES := {
	"rider": {"len": 0.7, "loops": [[Vector2(-0.95, 0.0), Vector2(-0.62, 0.85), Vector2(-0.26, 0.34), Vector2(0.0, 0.52),
		Vector2(0.26, 0.34), Vector2(0.62, 0.85), Vector2(0.95, 0.0), Vector2(0.45, 0.17), Vector2(0.0, 0.05), Vector2(-0.45, 0.17)]]},
	"crawler": {"len": 0.5, "loops": [[Vector2(-0.8, 0.05), Vector2(-0.48, 0.72), Vector2(-0.16, 0.26), Vector2(0.16, 0.26),
		Vector2(0.48, 0.72), Vector2(0.8, 0.05)]]},
	"weaver": {"len": 0.4, "loops": [[Vector2(-0.62, 0.48), Vector2(0.0, 0.94), Vector2(0.62, 0.48), Vector2(0.0, 0.03)],
		[Vector2(-0.24, 0.48), Vector2(0.0, 0.68), Vector2(0.24, 0.48), Vector2(0.0, 0.28)]]},
	"spitter": {"len": 0.8, "loops": [[Vector2(-0.5, 0.25), Vector2(-0.5, 0.75), Vector2(0.0, 1.02), Vector2(0.5, 0.75),
		Vector2(0.5, 0.25), Vector2(0.0, 0.02)], [Vector2(-0.2, 0.4), Vector2(0.2, 0.4), Vector2(0.0, 0.72)]]},
	"twin": {"len": 0.4, "loops": [[Vector2(-0.82, 0.05), Vector2(-0.42, 0.8), Vector2(-0.02, 0.05)],
		[Vector2(0.02, 0.05), Vector2(0.42, 0.8), Vector2(0.82, 0.05)]]},
	"kid": {"len": 0.35, "loops": [[Vector2(-0.42, 0.05), Vector2(0.0, 0.62), Vector2(0.42, 0.05)]]},
	"mine": {"len": 0.3, "loops": [[Vector2(0.0, 1.1), Vector2(0.16, 0.74), Vector2(0.5, 0.9), Vector2(0.34, 0.56),
		Vector2(0.6, 0.4), Vector2(0.3, 0.3), Vector2(0.3, 0.02), Vector2(0.0, 0.2), Vector2(-0.3, 0.02), Vector2(-0.3, 0.3),
		Vector2(-0.6, 0.4), Vector2(-0.34, 0.56), Vector2(-0.5, 0.9), Vector2(-0.16, 0.74)]]},
	"dart": {"len": 1.7, "loops": [[Vector2(-0.3, 0.05), Vector2(0.0, 0.55), Vector2(0.3, 0.05)]]},
	"brute": {"len": 0.8, "loops": [[Vector2(-0.86, 0.04), Vector2(-0.86, 0.8), Vector2(-0.5, 1.08), Vector2(0.5, 1.08),
		Vector2(0.86, 0.8), Vector2(0.86, 0.04)], [Vector2(-0.4, 0.3), Vector2(-0.4, 0.75), Vector2(0.4, 0.75), Vector2(0.4, 0.3)]]},
	"core": {"len": 0.36, "loops": [[Vector2(0.0, 0.62), Vector2(0.26, 0.36), Vector2(0.0, 0.1), Vector2(-0.26, 0.36)]]},
	"bolt": {"len": 1.0, "loops": [[Vector2(-0.14, 0.22), Vector2(0.0, 0.44), Vector2(0.14, 0.22), Vector2(0.0, 0.0)]]},
	"shot": {"len": 1.5, "loops": [[Vector2(-0.07, 0.2), Vector2(0.0, 0.3), Vector2(0.07, 0.2), Vector2(0.0, 0.1)]]},
}

const ECHO := [0.11, 0.35, 0.3]
const SOUNDS := {
	"nm_shot": {"voices": [[{"f": [1900.0, 700.0], "t": 0.05, "w": "pulse25", "v": 0.06}]]},
	"nm_hit": {"voices": [[{"f": [700.0, 300.0], "t": 0.05, "w": "lfsr", "v": 0.14}]]},
	"nm_kill": {"voices": [[{"f": [520.0, 90.0], "t": 0.16, "w": "noise", "v": 0.22}],
		[{"f": [880.0, 220.0], "t": 0.12, "w": "square", "v": 0.1}]]},
	"nm_big_kill": {"voices": [[{"f": [300.0, 40.0], "t": 0.45, "w": "noise", "v": 0.3}],
		[{"f": [220.0, 55.0], "t": 0.4, "w": "saw", "v": 0.16, "lp": 0.4}]], "echo": ECHO},
	"nm_core": {"voices": [[{"f": [1320.0, 1320.0], "t": 0.04, "w": "triangle", "v": 0.26, "env": "hold"},
		{"f": [1980.0, 1980.0], "t": 0.1, "w": "triangle", "v": 0.26}]]},
	"nm_mult_lost": {"voices": [[{"f": [500.0, 200.0], "t": 0.22, "w": "pulse25", "v": 0.14}]]},
	"nm_dive": {"voices": [[{"f": [1400.0, 110.0], "t": 0.42, "w": "saw", "v": 0.2, "lp": 0.25, "env": "hold"},
		{"f": [110.0, 1600.0], "t": 0.38, "w": "saw", "v": 0.2, "lp": 0.25}]]},
	"nm_surface": {"voices": [[{"f": [200.0, 60.0], "t": 0.25, "w": "noise", "v": 0.26}],
		[{"f": [660.0, 1320.0], "t": 0.14, "w": "pulse25", "v": 0.14}]], "echo": ECHO},
	"nm_no_dive": {"voices": [[{"f": [140.0, 110.0], "t": 0.14, "w": "square", "v": 0.18}]]},
	"nm_ready": {"voices": [[{"f": [880.0, 880.0], "t": 0.05, "w": "pulse25", "v": 0.16, "env": "hold"},
		{"f": [1760.0, 1760.0], "t": 0.12, "w": "pulse25", "v": 0.16}]]},
	"nm_flip": {"voices": [[{"f": [300.0, 2400.0], "t": 0.09, "w": "saw", "v": 0.16, "lp": 0.2},
		{"f": [2400.0, 600.0], "t": 0.08, "w": "saw", "v": 0.12, "lp": 0.2}]]},
	"nm_move": {"voices": [[{"f": [420.0, 380.0], "t": 0.025, "w": "square", "v": 0.07}]]},
	"nm_rim": {"voices": [[{"f": [1100.0, 1100.0], "t": 0.07, "w": "square", "v": 0.16, "env": "hold", "gap": 0.04},
		{"f": [1100.0, 1100.0], "t": 0.07, "w": "square", "v": 0.16, "env": "hold"}]]},
	"nm_hop": {"voices": [[{"f": [260.0, 200.0], "t": 0.05, "w": "square", "v": 0.1}]]},
	"nm_charge": {"voices": [[{"f": [300.0, 1500.0], "t": 0.5, "w": "pulse25", "v": 0.1, "env": "hold", "vib": [30.0, 0.4]}]]},
	"nm_bolt": {"voices": [[{"f": [1500.0, 500.0], "t": 0.16, "w": "saw", "v": 0.14, "lp": 0.2}]]},
	"nm_telegraph": {"voices": [[{"f": [1800.0, 2200.0], "t": 0.8, "w": "pulse12", "v": 0.1, "env": "hold", "vib": [18.0, 1.0]}]]},
	"nm_mine": {"voices": [[{"f": [240.0, 30.0], "t": 0.5, "w": "noise", "v": 0.32}],
		[{"f": [160.0, 40.0], "t": 0.45, "w": "triangle", "v": 0.3}]], "echo": ECHO},
	"nm_dead": {"voices": [[{"f": [900.0, 30.0], "t": 1.1, "w": "noise", "v": 0.34}],
		[{"f": [700.0, 50.0], "t": 1.0, "w": "saw", "v": 0.22, "lp": 0.3, "vib": [14.0, 1.5]}]], "echo": ECHO},
	"nm_respawn": {"voices": [[{"f": [220.0, 880.0], "t": 0.3, "w": "triangle", "v": 0.24}]]},
	"nm_clear": {"voices": [[{"f": [523.0, 523.0], "t": 0.09, "w": "pulse25", "v": 0.2, "env": "hold"},
		{"f": [659.0, 659.0], "t": 0.09, "w": "pulse25", "v": 0.2, "env": "hold"},
		{"f": [784.0, 784.0], "t": 0.09, "w": "pulse25", "v": 0.2, "env": "hold"},
		{"f": [1047.0, 1047.0], "t": 0.3, "w": "pulse25", "v": 0.22, "vib": [8.0, 0.3]}]], "echo": ECHO},
	"nm_warp": {"voices": [[{"f": [60.0, 2400.0], "t": 2.0, "w": "saw", "v": 0.2, "lp": 0.35, "env": "hold"}],
		[{"f": [200.0, 3000.0], "t": 2.0, "w": "noise", "v": 0.1, "a": 1.0}]]},
	"nm_plate": {"voices": [[{"f": [320.0, 180.0], "t": 0.08, "w": "square", "v": 0.16}],
		[{"f": [2400.0, 1200.0], "t": 0.05, "w": "lfsr", "v": 0.1}]]},
	"nm_turn": {"voices": [[{"f": [150.0, 120.0], "t": 0.05, "w": "square", "v": 0.1}]]},
	"nm_boss_hit": {"voices": [[{"f": [400.0, 30.0], "t": 0.7, "w": "noise", "v": 0.34}],
		[{"f": [110.0, 440.0], "t": 0.5, "w": "saw", "v": 0.24, "lp": 0.3, "vib": [20.0, 2.0]}]], "echo": ECHO},
	"nm_boss_dead": {"voices": [[{"f": [600.0, 20.0], "t": 2.2, "w": "noise", "v": 0.38}],
		[{"f": [300.0, 30.0], "t": 2.0, "w": "saw", "v": 0.24, "lp": 0.4, "vib": [9.0, 3.0]}]], "echo": ECHO},
	"nm_warning": {"voices": [[{"f": [660.0, 440.0], "t": 0.3, "w": "square", "v": 0.2, "env": "hold", "gap": 0.1},
		{"f": [660.0, 440.0], "t": 0.3, "w": "square", "v": 0.2, "env": "hold", "gap": 0.1},
		{"f": [660.0, 440.0], "t": 0.3, "w": "square", "v": 0.2, "env": "hold"}]]},
	"nm_extra": {"voices": [[{"f": [784.0, 784.0], "t": 0.08, "w": "triangle", "v": 0.26, "env": "hold"},
		{"f": [1047.0, 1047.0], "t": 0.08, "w": "triangle", "v": 0.26, "env": "hold"},
		{"f": [1568.0, 1568.0], "t": 0.3, "w": "triangle", "v": 0.28, "vib": [9.0, 0.3]}]], "echo": ECHO},
	"nm_confirm": {"voices": [[{"f": [660.0, 660.0], "t": 0.06, "w": "pulse25", "v": 0.2, "env": "hold"},
		{"f": [1320.0, 1320.0], "t": 0.18, "w": "pulse25", "v": 0.2}]], "echo": ECHO},
	"nm_tick": {"voices": [[{"f": [1500.0, 1500.0], "t": 0.03, "w": "square", "v": 0.14}]]},
}

var sim: RefCounted
var _phase := "attract"       # attract | select | play | over | done
var _phase_t := 0.0
var _mode := "arcade"
var _time := 0.0
var _portrait_req := false

var _root: Node3D
var _cam: Camera3D
var _env: Environment
var _space_mat: ShaderMaterial
var _web: Node3D
var _lane_mats: Array = []
var _lane_flash: PackedFloat32Array = PackedFloat32Array()
var _pts: PackedVector2Array = PackedVector2Array()
var _colour := PALETTE[0]
var _web_fade := 0.0
var _scroll := 0.0
var _meshes := {}              # shape name + colour -> [wire mesh, fill mesh]
var _rider: Node3D
var _rider_show := Transform3D.IDENTITY
var _nodes := {}               # enemy id -> Node3D
var _pool := {"shot": [], "core": [], "bolt": []}
var _boss_node: Node3D
var _boss_plates: Array = []
var _boss_heart: Node3D
var _fx: Node3D
var _shake := 0.0
var _warp := 0.0               # 0..1 through the warp
var _intro := 0.0              # 1..0 through a well's arrival
var _was_ready := true

var _ui: Control
var _hud: Hud
var _score_label: Label
var _mult_label: Label
var _well_label: Label
var _msg: Label
var _sub: Label
var _msg_left := 0.0
var _msg_blink := false
var _flash: ColorRect
var _attract_ui: Control
var _attract_blink: Control
var _attract_steps: Array = []
var _attract_step := -1
var _attract_left := 0.0
var _select_ui: Control
var _select_rows: Array = []
var _select_index := 0
var _over_ui: Control
var _over_prompt: Control
var _over_t := 0.0
var _over_go := false
var _bg_well: Label
var _anims := DmdAnims.new()
var _tut: Tutorial             # the HOW TO PLAY (D-824), while it plays
var _tut_keys: Array = []      # the demo's presses in this step: {at, to, key ("l" | "r" | "d"), seen}
var _tut_spawns: Array = []    # what comes up in this step: [at, kind, lane, z]
var _tut_charge := 0.0         # > 0: the dive's charge is shown filling, this much a second
var _anim_prio := -1
var _song := ""


## The status round the well, drawn as light like the rest: the riders left,
## the dive's charge, the multiplier's time.
class Hud:
	extends Control
	var lives := 0
	var dive := 1.0
	var diving := false
	var mult := 1
	var mult_k := 0.0          # how much of its time is left
	var show := false
	var tut := false           # the HOW TO PLAY: no riders left shown
	var t := 0.0
	var colour := Color(0.3, 0.95, 1.0)

	func _draw() -> void:
		if not show:
			return
		# Riders left, top left: the rider's own outline.
		for i in (0 if tut else mini(lives, 6)):
			var o := Vector2(60 + i * 74, 150)
			var pts := PackedVector2Array()
			for p in [Vector2(-0.95, 0.0), Vector2(-0.62, -0.85), Vector2(-0.26, -0.34), Vector2(0.0, -0.52), Vector2(0.26, -0.34),
					Vector2(0.62, -0.85), Vector2(0.95, 0.0), Vector2(0.45, -0.17), Vector2(0.0, -0.05), Vector2(-0.45, -0.17), Vector2(-0.95, 0.0)]:
				pts.append(o + p * 30.0)
			draw_polyline(pts, colour, 4.0, true)
		# The dive's charge, along the bottom: twelve cells.
		var x0 := 190.0
		var w := 700.0
		var y := 1790.0
		var ready := dive >= 1.0 and not diving
		for i in 12:
			var lit := dive >= (i + 1) / 12.0
			var c := (Color(1, 1, 1) if ready and fmod(t, 0.5) < 0.25 else colour) if lit else Color(colour.r, colour.g, colour.b, 0.18)
			var r := Rect2(x0 + i * w / 12.0 + 4, y, w / 12.0 - 8, 30)
			if lit:
				draw_rect(r, c)
			else:
				draw_rect(r, c, false, 3.0)
		# The multiplier's time, under its figure (top right).
		if mult > 1:
			draw_rect(Rect2(820, 236, 220, 10), Color(1, 0.3, 0.9, 0.25))
			draw_rect(Rect2(820, 236, 220 * clampf(mult_k, 0.0, 1.0), 10), Color(1, 0.3, 0.9))


func get_info() -> Dictionary:
	return {"id": "well", "title_key": "GAME_WELL_TITLE", "color": ACCENT, "font": TITLE_FONT, "buttons_min": 3,
		"logo": LOGO, "dmd_logo": DMD_LOGO, "backglass": BACKGLASS,
		"music": [[MUSIC % "attract", "JB_WL_TITLE"], [MUSIC % "play_1", "JB_WL_PLAY_1"], [MUSIC % "play_2", "JB_WL_PLAY_2"],
			[MUSIC % "play_3", "JB_WL_PLAY_3"], [MUSIC % "boss", "JB_WL_BOSS"], [MUSIC % "over", "JB_WL_OVER"]]}   # the jukebox (D-874)


func start(_players: int) -> void:
	_portrait_req = true
	Screens.want_side_panels(true, null, self)
	for s in SOUNDS:
		Audio.register_sfx(s, Synth.make(SOUNDS[s]))
	_build_world()
	_build_hud()
	_build_backglass()
	if Config.cli.has("nm-skip-intro"):   # dev: straight into play
		_mode = str(Config.cli.get("nm-mode", "arcade"))
		_begin_play()
	elif Config.cli.has("tut-step") and Tutorial.enabled():   # dev: straight into the HOW TO PLAY, at that step
		_mode = str(Config.cli.get("nm-mode", "arcade"))
		_begin_tutorial()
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
			if CabinetInput.pad_side(action):
				return   # D-823: the list runs top to bottom: a pad uses up and down
			match action:
				&"flip_l", &"magna_l", &"up":   # D-822
					_move_select(-1)
				&"flip_r", &"magna_r", &"down":
					_move_select(1)
				&"launch", &"start":
					_confirm_select()
		"over":
			if _over_t >= OVER_SKIP_AT:
				_over_go = true


func at_title() -> bool:   # D-784
	return _phase == "attract"


func back() -> bool:
	if _phase == "select":
		_select_ui.queue_free()
		_enter_attract()
		return true
	return false


func _process(delta: float) -> void:
	if sim == null:
		return
	_time += delta
	_phase_t += delta
	var dt := minf(delta, 0.05)
	match _phase:
		"attract", "select":
			# The demo: the autopilot plays behind the title; when it loses, it starts again.
			var inp: Dictionary = sim.auto_input()
			sim.step(dt, inp.left, inp.right, inp.dive)
			_handle_events(true)
			if sim.phase == "over":
				_new_sim("arcade", 1 + randi() % 8)
			if _phase == "attract":
				_attract(delta)
			elif _phase_t > SELECT_IDLE_SECONDS:
				_select_ui.queue_free()
				_enter_attract()
		"play":
			var l := CabinetInput.is_down(&"flip_l") or CabinetInput.is_down(&"magna_l")
			var r := CabinetInput.is_down(&"flip_r") or CabinetInput.is_down(&"magna_r")
			var d := CabinetInput.is_down(&"launch")
			# D-833: a pad can't press left and right at once: up or down
			# (D-pad or stick; the arrow keys too) flips across the well.
			if CabinetInput.is_down(&"up") or CabinetInput.is_down(&"down"):
				l = true
				r = true
			if Config.cli.has("nm-auto"):   # dev: the autopilot plays
				var a: Dictionary = sim.auto_input()
				l = a.left
				r = a.right
				d = a.dive
			sim.step(dt, l, r, d)
			_handle_events(false)
			_pad_feel()
		"over":
			sim.step(dt, false, false, false)
			_over(delta)
		# "tutorial": the HOW TO PLAY steps the sim itself (_tut_tick).
	_animate(delta)
	_refresh_status(delta)


func _sfx(sound_name: String, quiet: bool = false) -> AudioStreamPlayer:
	if quiet and _phase != "tutorial" and not bool(Config.get_value("operator", "attract_sounds")):
		return null
	return Audio.sfx(sound_name)


# --- warm-up ------------------------------------------------------------------------
## D-666: nothing here is lit: no point or spot light variants to compile.
func warmup_lights() -> bool:
	return false


## Shader warm-up (D-178, D-666): what is built only when it happens (a
## burst of sparks, a ring, a score), once behind the loading screen. The
## shell frees them.
func warmup_nodes() -> Array[Node]:
	var out: Array[Node] = []
	# (The well is not built yet and the camera not yet placed: they ride on
	# the camera itself, in the middle of its view.)
	var before := _fx.get_child_count()
	_sparks(Vector3.ZERO, WHITE, 6, 3.0, 0.3)
	for i in range(before, _fx.get_child_count()):
		out.append(_fx.get_child(i))
	out.append(_popup_label("100", 0.3, WHITE))
	for n in out:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		_cam.add_child(n)
		(n as Node3D).position = Vector3(0.0, 0.0, -8.0)
	return out


# --- the world ----------------------------------------------------------------------
func _build_world() -> void:
	_root = Node3D.new()
	_root.name = "NeonMawWorld"
	add_to_table(_root)
	var env := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.0, 0.0, 0.015)
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.glow_enabled = true
	_env.glow_intensity = 0.9
	_env.glow_bloom = 0.12
	_env.glow_hdr_threshold = 0.85
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.environment = _env
	_root.add_child(env)
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = CAM_FOV
	_cam.near = 0.2
	_cam.far = 200.0
	_cam.position = Vector3(0, CAM_Y, CAM_Z)
	_root.add_child(_cam)
	_cam.current = true
	# Space, beyond the well and round it.
	var sky := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(420, 150)
	sky.mesh = qm
	_space_mat = ShaderMaterial.new()
	_space_mat.shader = SPACE_SHADER
	_space_mat.set_shader_parameter("tex", load(SPACE))
	sky.material_override = _space_mat
	sky.position = Vector3(0, 0, -DEPTH - 30.0)
	_root.add_child(sky)
	_web = Node3D.new()
	_root.add_child(_web)
	_fx = Node3D.new()
	_root.add_child(_fx)
	_rider = _thing("rider", RIDER_COL)
	_root.add_child(_rider)


## Where lane `l` is at depth `z`: x along the lane's width, y up from its
## floor (into the well), z out towards the camera.
func _frame(l: int, z: float) -> Transform3D:
	var n := _pts.size()
	var a := _pts[posmod(l, n)]
	var b := _pts[posmod(l + 1, n)]
	var d := (b - a).normalized()
	var mid := (a + b) * 0.5
	return Transform3D(Basis(Vector3(d.x, d.y, 0), Vector3(-d.y, d.x, 0), Vector3(0, 0, 1)), Vector3(mid.x, mid.y, -z * DEPTH))


func _lane_width(l: int) -> float:
	var n := _pts.size()
	return _pts[posmod(l, n)].distance_to(_pts[posmod(l + 1, n)])


## A thing's size in lane `l`: made for a lane 2 wide.
func _fit(l: int) -> float:
	return clampf(_lane_width(l) / 2.1, 0.5, 1.15)


func _build_web(shape: String, lanes: int, closed: bool, colour: Color) -> void:
	for c in _web.get_children():
		c.queue_free()
	_lane_mats.clear()
	_boss_plates.clear()
	_boss_node = null
	_boss_heart = null
	_colour = colour
	_pts = Sim.web_points(shape, lanes, closed)
	for i in _pts.size():
		_pts[i] = Vector2(_pts[i].x * RADIUS, _pts[i].y * RADIUS * STRETCH)
	_lane_flash.resize(lanes)
	_lane_flash.fill(0.0)
	for l in lanes:
		var a := _pts[l]
		var b := _pts[(l + 1) % _pts.size()]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var v := [Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(b.x, b.y, -DEPTH), Vector3(a.x, a.y, -DEPTH)]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[k])
			st.add_vertex(v[k])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var mat := ShaderMaterial.new()
		mat.shader = LANE_SHADER
		mat.set_shader_parameter("colour", colour)
		mat.set_shader_parameter("fade", 0.0)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_web.add_child(mi)
		_lane_mats.append(mat)
	_space_mat.set_shader_parameter("tint", colour.lerp(WHITE, 0.55))
	if not sim.boss.is_empty():
		_build_boss()


## The boss: a plate over each lane, and its heart behind them.
func _build_boss() -> void:
	_boss_node = Node3D.new()
	_web.add_child(_boss_node)
	var centre := Vector2.ZERO
	for p in _pts:
		centre += p
	centre /= _pts.size()
	var heart: Array = []
	for l in sim.lanes:
		var a := _pts[l]
		var b := _pts[(l + 1) % _pts.size()]
		var a2 := a.lerp(centre, 0.52)
		var b2 := b.lerp(centre, 0.52)
		var loop := [Vector3(a.x, a.y, 0).lerp(Vector3(a2.x, a2.y, 0), 0.04), Vector3(b.x, b.y, 0).lerp(Vector3(b2.x, b2.y, 0), 0.04),
			Vector3(b2.x, b2.y, 0), Vector3(a2.x, a2.y, 0)]
		var plate := Node3D.new()
		for hp in 3:   # a mesh for each strength, one shown
			var col: Color = [Color(1.0, 0.85, 0.3), Color(1.0, 0.5, 0.15), Color(1.0, 0.15, 0.25)][hp]
			var m := _poly_meshes([loop], col, 0.22 + hp * 0.14)
			var holder := Node3D.new()
			holder.add_child(m[0])
			holder.add_child(m[1])
			plate.add_child(holder)
		_boss_node.add_child(plate)
		_boss_plates.append(plate)
		heart.append(Vector3(a.x, a.y, 0).lerp(Vector3(centre.x, centre.y, 0), 0.6) - Vector3(centre.x, centre.y, 0))
	_boss_heart = Node3D.new()
	var hm := _poly_meshes([heart], Color(1.0, 0.25, 0.9), 0.5)
	_boss_heart.add_child(hm[0])
	_boss_heart.add_child(hm[1])
	var inner: Array = []
	for p in heart:
		inner.append((p as Vector3) * 0.5)
	var im := _poly_meshes([inner], WHITE, 0.6)
	_boss_heart.add_child(im[0])
	_boss_heart.position = Vector3(centre.x, centre.y, -0.6)
	_boss_node.add_child(_boss_heart)


# --- things drawn as light --------------------------------------------------------------
func _glow_mat(col: Color, power: float = 2.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r * power, col.g * power, col.b * power)
	return m


## Meshes for polygons in 3D: [their edges as lines of light, their faces filled dark].
func _poly_meshes(polys: Array, col: Color, fill: float = 0.12) -> Array:
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seen := {}
	for poly in polys:
		var n: int = (poly as Array).size()
		for i in n:
			var a: Vector3 = poly[i]
			var b: Vector3 = poly[(i + 1) % n]
			var key := [a.snappedf(0.01), b.snappedf(0.01)]
			var back := [key[1], key[0]]
			if not seen.has(key) and not seen.has(back):
				seen[key] = true
				_add_line(wire, a, b, LINE)
			if i >= 1 and i < n - 1:
				for p in [poly[0], poly[i], poly[i + 1], poly[0], poly[i + 1], poly[i]]:   # both sides
					solid.add_vertex(p)
	var wm := MeshInstance3D.new()
	wm.mesh = wire.commit()
	wm.material_override = _glow_mat(col)
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := MeshInstance3D.new()
	sm.mesh = solid.commit()
	sm.material_override = _glow_mat(col, fill)
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [wm, sm]


## A line from a to b as a thin box.
func _add_line(st: SurfaceTool, a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3(0, 0, 1))
	if side.length() < 0.01:
		side = d.cross(Vector3(0, 1, 0))
	side = side.normalized() * w * 0.5
	var up := d.cross(side).normalized() * w * 0.5
	var c := [a - side - up, a + side - up, a + side + up, a - side + up, b - side - up, b + side - up, b + side + up, b - side + up]
	for f in [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]:
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(c[f[k]])


## One of SHAPES, as a node: its outlines drawn out along the lane.
func _thing(shape: String, col: Color) -> Node3D:
	var key := shape + col.to_html()
	if not _meshes.has(key):
		var def: Dictionary = SHAPES[shape]
		var half := float(def.len) * 0.5
		var polys: Array = []
		for loop in def.loops:
			var front: Array = []
			var rear: Array = []
			for p in loop:
				front.append(Vector3(p.x, p.y, half))
				rear.append(Vector3(p.x * 0.8, p.y * 0.8, -half))   # it narrows down the well
			polys.append(front)
			polys.append(rear)
			for i in front.size():
				var j := (i + 1) % front.size()
				polys.append([front[i], front[j], rear[j], rear[i]])
		var made := _poly_meshes(polys, col)
		_meshes[key] = [(made[0] as MeshInstance3D).mesh, (made[1] as MeshInstance3D).mesh,
			(made[0] as MeshInstance3D).material_override, (made[1] as MeshInstance3D).material_override]
		made[0].free()
		made[1].free()
	var n := Node3D.new()
	var body := Node3D.new()
	body.name = "body"
	n.add_child(body)
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _meshes[key][i]
		mi.material_override = _meshes[key][2 + i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)
	return n


## Sparks: a burst of light at `at`.
func _sparks(at: Vector3, col: Color, count: int, speed: float, life: float = 0.5) -> void:
	var p := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.13, 0.13)
	var mat := _glow_mat(col, 3.0)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	qm.material = mat
	p.mesh = qm
	p.amount = count
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = life
	p.direction = Vector3(0, 0, 1)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3.ZERO
	p.damping_min = speed * 0.8
	p.damping_max = speed * 1.2
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.position = at
	_fx.add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


## A ring of light that opens and fades, lying across lane `l` at `z`.
func _ring(l: int, z: float, col: Color, size: float, life: float) -> void:
	var loop: Array = []
	for i in 14:
		var a := TAU * i / 14.0
		loop.append(Vector3(cos(a), sin(a), 0.0))
	var m := _poly_meshes([loop], col, 0.0)
	var n := Node3D.new()
	n.add_child(m[0])
	m[1].free()
	n.transform = _frame(l, z)
	n.position += n.basis.y * 0.4
	n.scale = Vector3.ONE * 0.2
	_fx.add_child(n)
	var tw := n.create_tween().set_parallel(true)
	tw.tween_property(n, "scale", Vector3.ONE * size, life).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(n.queue_free)


func _popup(text: String, l: int, z: float, col: Color) -> void:
	var lab := _popup_label(text, z, col)
	var f := _frame(l, z)
	lab.position = f.origin + f.basis.y * 1.2
	_fx.add_child(lab)
	var tw := lab.create_tween().set_parallel(true)
	tw.tween_property(lab, "position", lab.position + f.basis.y * 1.0, 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_property(lab, "modulate:a", 0.0, 0.4).set_delay(0.45)
	tw.tween_property(lab, "outline_modulate:a", 0.0, 0.4).set_delay(0.45)
	tw.chain().tween_callback(lab.queue_free)


## The label of a score pop-up (also made once by the warm-up, D-666).
func _popup_label(text: String, z: float, col: Color) -> Label3D:
	var lab := Label3D.new()
	lab.text = text
	lab.font = load("res://assets/fonts/pinpixel.ttf")
	lab.font_size = 48
	lab.pixel_size = 0.011 * lerpf(1.0, 2.6, z)   # the further down, the bigger it is drawn: it stays readable
	lab.no_depth_test = true
	lab.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	lab.modulate = col.lerp(WHITE, 0.35)
	lab.outline_size = 12
	lab.outline_modulate = Color(0, 0, 0, 0.85)
	lab.render_priority = 6
	return lab


# --- events -------------------------------------------------------------------------
## D-930: what each event shakes: the light motor, the heavy one, how long (s).
const RUMBLES := {
	"flip": [0.3, 0.1, 0.08], "dive": [0.4, 0.5, 0.2], "dive_end": [0.3, 0.4, 0.12], "dive_bounce": [0.6, 0.7, 0.2],
	"mine_blast": [0.5, 0.7, 0.25], "telegraph": [0.35, 0.0, 0.15], "boss_hit": [0.7, 0.8, 0.35], "boss_pulse": [0.7, 0.8, 0.4],
	"player_dead": [1.0, 1.0, 0.7], "boss_dead": [1.0, 1.0, 0.9], "well_clear": [0.4, 0.4, 0.5],
}


## D-930: the pad's light bar takes the well's colour, brighter with every
## flash of the screen; red once the rider is lost.
func _pad_feel() -> void:
	if _phase != "play":
		return
	var col: Color = PALETTE[(sim.well - 1) % PALETTE.size()]
	if not sim.alive:
		col = Color(1.0, 0.0, 0.0)
	DualSense.light(-1, col * clampf(0.45 + _shake, 0.45, 1.0))


func _handle_events(demo: bool) -> void:
	for e in sim.events:
		if not demo and RUMBLES.has(e[0]):
			CabinetInput.rumble(-1, RUMBLES[e[0]][0], RUMBLES[e[0]][1], RUMBLES[e[0]][2])
		match e[0]:
			"well_start":
				_build_web(str(e[2]), sim.lanes, sim.closed, PALETTE[(int(e[1]) - 1) % PALETTE.size()])
				for id in _nodes.keys():
					(_nodes[id] as Node3D).queue_free()
				_nodes.clear()
				_intro = 1.0
				_warp = 0.0
				_rider_show = _frame(sim.lane, 0.0)
				if not demo:
					if sim.is_boss_well():
						_sfx("nm_warning")
						_say(tr("NM_WARNING"), tr("NM_BOSS"), 2.6, true)
						_scene("warning", [tr("NM_WARNING"), tr("NM_BOSS")])
					else:
						_say(tr("NM_WELL") % int(e[1]), "", 1.6)
						_scene("well", [tr("NM_WELL") % int(e[1]), _pts_unit()])
					# D-662: one song from a boss to the next (was a new one every two wells).
					_play_song("boss" if sim.is_boss_well() else "play_%d" % (1 + ((int(e[1]) - 1) / Sim.BOSS_EVERY) % 3))
				if is_instance_valid(_bg_well):
					_bg_well.text = tr("NM_WELL") % int(e[1])
			"shot":
				_sfx("nm_shot", demo)
			"shot_hit":
				_sparks(_at(e[1], e[2], 0.4), WHITE, 6, 5.0, 0.25)
			"enemy_hurt":
				_sfx("nm_hit", demo)
				if _nodes.has(e[1]):
					(_nodes[e[1]] as Node3D).set_meta("hurt", 0.12)
			"enemy_rim":
				_sfx("nm_rim", demo)
				_lane_flash[int(e[2])] = 1.0
			"walker_move":
				_sfx("nm_hop", demo)
				_lane_flash[int(e[2])] = 0.7
			"enemy_dead":
				var col: Color = KIND_COL.get(str(e[2]), WHITE)
				var big := str(e[2]) == "brute" or str(e[5]) == "dive"
				_sfx("nm_big_kill" if big else "nm_kill", demo)
				_sparks(_at(e[3], e[4], 0.45), col, 26 if big else 14, 9.0 if big else 6.0, 0.55)
				_ring(e[3], e[4], col, 2.2 if big else 1.4, 0.35)
				if int(e[6]) > 0:
					_popup(ScoreTable.format_score(int(e[6])), e[3], e[4], col)
				_shake = maxf(_shake, 0.25 if big else 0.08)
				if not demo and big and str(e[5]) != "dive":
					_scene("kill", [str(e[2]), ScoreTable.format_score(int(e[6]))])
			"mine_blast":
				_sfx("nm_mine", demo)
				_sparks(_at(e[1], e[2], 0.5), KIND_COL["mine"], 40, 12.0, 0.7)
				_ring(e[1], e[2], KIND_COL["mine"], 5.0, 0.5)
				for dl in [-1, 0, 1]:
					_lane_flash[posmod(int(e[1]) + dl, sim.lanes)] = 1.0
				_shake = maxf(_shake, 0.4)
			"chain":
				_say(tr("NM_CHAIN") % int(e[1]), "", 1.2)
				if not demo:
					_scene("chain", [tr("NM_CHAIN") % int(e[1])])
			"core_get":
				var s := _sfx("nm_core", demo)
				if s != null:
					s.pitch_scale = minf(2.0, 0.8 + 0.07 * sim.mult)
				_sparks(_at(e[2], e[3], 0.4), CORE_COL, 10, 5.0, 0.35)
			"mult":
				if not bool(e[2]):
					_sfx("nm_mult_lost", demo)
				elif not demo and int(e[1]) % 5 == 0:
					_scene("mult", [int(e[1])])
			"dive":
				_sfx("nm_dive", demo)
				if not demo:
					_scene("dive", [tr("NM_DIVE")])
			"dive_end":
				_sfx("nm_surface", demo)
				_ring(e[1], 0.0, RIDER_COL, 4.2, 0.4)
				_shake = maxf(_shake, 0.2)
			"dive_bounce":
				_sfx("nm_plate", demo)
				_shake = maxf(_shake, 0.3)
			"no_dive":
				_sfx("nm_no_dive", demo)
			"flip":
				_sfx("nm_flip", demo)
				_ring(e[1], 0.0, RIDER_COL, 2.0, 0.3)
				_ring(e[2], 0.0, RIDER_COL, 2.6, 0.35)
			"move":
				_sfx("nm_move", demo)
			"telegraph":
				_sfx("nm_telegraph", demo)
				_lane_flash[int(e[1])] = 1.6
			"spit_charge":
				_sfx("nm_charge", demo)
				_lane_flash[int(e[2])] = 0.9
			"bolt":
				_sfx("nm_bolt", demo)
			"player_dead":
				_sfx("nm_dead", demo)
				_sparks(_at(e[1], 0.0, 0.4), RIDER_COL, 70, 14.0, 1.0)
				_sparks(_at(e[1], 0.0, 0.4), WHITE, 30, 8.0, 0.8)
				_ring(e[1], 0.0, RIDER_COL, 7.0, 0.7)
				_shake = 0.8
				_flash.color = Color(1.0, 0.3, 0.3, 0.35)
				if not demo:
					_scene("dead", [tr("NM_RIDER_LOST")])
			"respawn":
				_sfx("nm_respawn", demo)
				_ring(e[1], 0.0, RIDER_COL, 3.0, 0.5)
			"extra_life":
				_sfx("nm_extra", demo)
				_say(tr("NM_EXTRA"), "", 1.8)
				if not demo:
					_scene("extra", [tr("NM_EXTRA")])
			"boss_plate":
				_sfx("nm_plate", demo)
				_lane_flash[int(e[1])] = 0.6
				_sparks(_at(e[1], float(sim.boss.z) if not sim.boss.is_empty() else 0.9, 0.5), Color(1.0, 0.6, 0.2), 8, 5.0, 0.3)
			"boss_hit":
				_sfx("nm_boss_hit", demo)
				_shake = 0.6
				_flash.color = Color(1.0, 0.4, 0.9, 0.3)
				_say(tr("NM_BOSS_HIT"), "", 1.0)
				if not demo:
					_scene("boss_hit", [tr("NM_BOSS_HIT"), int(e[1])])
			"boss_pulse":
				_sfx("nm_mine", demo)
				_flash.color = Color(1.0, 0.2, 0.3, 0.5)
				_shake = 0.7
			"boss_dead":
				_sfx("nm_boss_dead", demo)
				_shake = 1.2
				_flash.color = Color(1.0, 1.0, 1.0, 0.8)
				for i in 8:
					_sparks(Vector3(randf_range(-3, 3), randf_range(-3, 3), -DEPTH * 0.8), Color(1.0, 0.4, 0.9), 40, 16.0, 1.2)
				if is_instance_valid(_boss_node):
					_boss_node.queue_free()
				_boss_node = null
				_boss_plates.clear()
				_say(tr("NM_BOSS_DEAD"), ScoreTable.format_score(10000 * int(e[1]) * sim.mult), 2.4)
				if not demo:
					_scene("boss_dead", [tr("NM_BOSS_DEAD")])
			"well_clear":
				_sfx("nm_clear", demo)
				_sfx("nm_warp", demo)
				_warp = 0.001
				if not demo:
					_say(tr("NM_FLAWLESS") if bool(e[3]) else tr("NM_CLEAR"), tr("NM_BONUS") % ScoreTable.format_score(int(e[2])), 2.0)
					_scene("warp", [tr("NM_FLAWLESS") if bool(e[3]) else tr("NM_CLEAR"), tr("NM_BONUS") % ScoreTable.format_score(int(e[2]))])
			"time_up":
				_say(tr("NM_TIME_UP"), "", 2.0)
			"game_over":
				if not demo:
					_begin_over()


## The rim's shape in a unit circle, for the DMD.
func _pts_unit() -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in _pts:
		out.append(Vector2(p.x / RADIUS, p.y / RADIUS / STRETCH))
	if sim.closed:
		out.append(out[0])
	return out


func _at(l: int, z: float, lift: float) -> Vector3:
	var f := _frame(l, z)
	return f.origin + f.basis.y * lift


## A DMD scene, unless a more important one is playing.
func _scene(scene: String, args: Array = []) -> void:
	var prio: int = DmdAnims.PRIORITY[scene]
	if Dmd.is_animating() and (prio < _anim_prio or (prio == 0 and _anim_prio == 0)):
		return
	_anim_prio = prio
	Dmd.clear_flash()
	Dmd.play(Callable(_anims, scene).bindv(args), DmdAnims.DURATIONS[scene])


func _play_song(song: String) -> void:
	var path := MUSIC % song
	if song == _song:
		return
	_song = song
	if ResourceLoader.exists(path):
		Audio.play_music(path, 0.8, true, song != "over")   # the game-over piece plays once (and on, after the game leaves)
	elif song.begins_with("play") and ResourceLoader.exists(MUSIC % "play_1"):
		Audio.play_music(MUSIC % "play_1", 0.8)


# --- every frame --------------------------------------------------------------------
func _animate(delta: float) -> void:
	var k := 1.0 - exp(-delta * 22.0)
	# The well arriving, and the warp out of it.
	_intro = maxf(0.0, _intro - delta / Sim.INTRO_TIME)
	if _warp > 0.0:
		_warp = minf(1.0, _warp + delta / Sim.WARP_TIME)
	_web_fade = move_toward(_web_fade, 1.0 if _intro < 0.7 else 0.0, delta * 3.0)
	var warp_in := _warp * _warp * _warp
	_scroll += delta * (0.25 + 14.0 * warp_in)
	_shake = maxf(0.0, _shake - delta * 2.2)
	var ease_in := _intro * _intro
	_cam.position = Vector3(randf_range(-1, 1) * _shake * 0.25, CAM_Y + randf_range(-1, 1) * _shake * 0.25,
		CAM_Z + ease_in * 26.0 - warp_in * (DEPTH + CAM_Z - 2.0))
	# The view is made for the 9:16 TABLE. On a wider screen (the single
	# layout) it keeps its height, and space fills the sides.
	var b := Vector2(Screens.table_base())
	var wide := b.x / b.y > 9.0 / 16.0 + 0.01
	var fov := CAM_FOV + warp_in * 38.0
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT if wide else Camera3D.KEEP_WIDTH
	_cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * 16.0 / 9.0 / lerpf(WIDE_ZOOM, 1.0, warp_in))) if wide else fov
	if Screens.side_panels:
		Screens.set_play_half_width(0.5 * (b.y * 9.0 / 16.0) / b.x)
	_cam.rotation.z = warp_in * 1.4 - ease_in * 0.9
	_space_mat.set_shader_parameter("drift", _time)
	_space_mat.set_shader_parameter("bright", 1.0 + warp_in * 3.0)
	if _warp > 0.85:
		_flash.color = Color(1, 1, 1, (_warp - 0.85) / 0.15)
	_flash.color.a = maxf(0.0, _flash.color.a - delta * 1.6)
	for l in _lane_mats.size():
		var mat: ShaderMaterial = _lane_mats[l]
		_lane_flash[l] = maxf(0.0, _lane_flash[l] - delta * 1.8)
		mat.set_shader_parameter("hot", 1.0 if (l == sim.lane and sim.alive) else 0.0)
		mat.set_shader_parameter("flash", minf(_lane_flash[l], 1.0) * (0.6 + 0.4 * sin(_time * 30.0)))
		mat.set_shader_parameter("fade", _web_fade)
		mat.set_shader_parameter("scroll", _scroll)
	# The rider.
	if _pts.is_empty():
		return
	var diving: bool = sim.dive_t >= 0.0
	var want := _frame(sim.lane, sim.dive_z if diving else 0.0)
	_rider_show = _rider_show.interpolate_with(want, 1.0 if diving else k)
	_rider.transform = _rider_show
	_rider.scale = Vector3.ONE * _fit(sim.lane) * (1.0 + 0.5 * sin(PI * clampf(sim.dive_t / Sim.DIVE_TIME, 0.0, 1.0)) if diving else 1.0)
	_rider.visible = sim.alive and _warp < 0.5 and (sim.safe_t <= 0.0 or diving or fmod(_time, 0.12) < 0.07)
	var body := _rider.get_node("body") as Node3D
	body.rotation.z = lerp_angle(body.rotation.z, 0.0, k)
	if diving:
		body.rotation.z = sim.dive_t * 14.0
		if Engine.get_process_frames() % 2 == 0:
			_sparks(_rider.position, RIDER_COL, 3, 3.0, 0.3)
	# Enemies: a node each, where the sim has them.
	var live := {}
	for e in sim.enemies:
		var id: int = e.id
		live[id] = true
		var n: Node3D = _nodes.get(id)
		var on_rim: bool = str(e.state) == "rim"
		var f := _frame(e.lane, e.z)
		if n == null:
			n = _thing(str(e.kind), KIND_COL.get(str(e.kind), WHITE))
			_web.add_child(n)
			_nodes[id] = n
			n.transform = f
		n.transform = n.transform.interpolate_with(f, k * 0.6)
		var size := _fit(e.lane) * (1.0 + 0.9 * float(e.z))   # drawn bigger down the well, where all is small
		if on_rim:
			size *= 1.25 + 0.15 * sin(_time * 18.0)
		elif str(e.state) == "tele":
			size *= 0.3 + 0.3 * absf(sin(_time * 20.0))
		n.scale = Vector3.ONE * size
		var eb := n.get_node("body") as Node3D
		match str(e.kind):
			"mine":
				eb.rotation.z += delta * 2.5
			"weaver":
				eb.rotation.z = sin(_time * 5.0 + id) * 0.35
			"spitter":
				eb.scale = Vector3.ONE * (1.25 if e.get("charging", false) and fmod(_time, 0.1) < 0.05 else 1.0)
			"crawler", "kid", "twin":
				eb.rotation.z = (sin(_time * 9.0 + id) * 0.22) if not on_rim else sin(_time * 22.0) * 0.4
		var hurt: float = n.get_meta("hurt", 0.0)
		if hurt > 0.0:
			n.set_meta("hurt", hurt - delta)
			n.scale *= 1.3
	for id in _nodes.keys():
		if not live.has(id):
			(_nodes[id] as Node3D).queue_free()
			_nodes.erase(id)
	_sync_pool("shot", sim.shots, WHITE)
	_sync_pool("core", sim.cores, CORE_COL)
	_sync_pool("bolt", sim.bolts, BOLT_COL)
	# The boss.
	if is_instance_valid(_boss_node) and not sim.boss.is_empty():
		_boss_node.position.z = -float(sim.boss.z) * DEPTH
		for l in _boss_plates.size():
			var hp: int = sim.boss.plates[sim._plate_at(l)]
			var plate: Node3D = _boss_plates[l]
			for i in 3:
				(plate.get_child(i) as Node3D).visible = hp == i + 1
		var hurt_k: float = sim.boss.hurt_t
		_boss_heart.scale = Vector3.ONE * (1.0 + 0.12 * sin(_time * (5.0 + 2.0 * (int(sim.boss.max_hp) - int(sim.boss.hp)))) + hurt_k)
		_boss_heart.rotation.z += delta * 0.8 * float(sim.boss.dir)


## Shots, cores and bolts: a few nodes each, used again.
func _sync_pool(shape: String, list: Array, col: Color) -> void:
	var pool: Array = _pool[shape]
	while pool.size() < list.size():
		var n := _thing(shape, col)
		_root.add_child(n)
		pool.append(n)
	for i in pool.size():
		var n: Node3D = pool[i]
		n.visible = i < list.size()
		if n.visible:
			var it: Dictionary = list[i]
			n.transform = _frame(it.lane, it.z)
			n.scale = Vector3.ONE * _fit(it.lane) * (1.0 + 1.1 * float(it.z))
			if shape == "core":
				(n.get_node("body") as Node3D).rotation.z = _time * 4.0 + i
				(n.get_node("body") as Node3D).scale = Vector3.ONE * (1.0 + 0.2 * sin(_time * 9.0 + i))


# --- the HUD ------------------------------------------------------------------------
func _build_hud() -> void:
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_table(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Everything written on the TABLE is laid out for the 1080 x 1920 slice.
	_ui = Control.new()
	_ui.size = Vector2(1080, 1920)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_table(_ui)
	_hud = Hud.new()
	_hud.size = Vector2(1080, 1920)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_hud)
	_score_label = UI.styled_label("0", MSG_FONT, 3, HORIZONTAL_ALIGNMENT_CENTER, true)
	_score_label.size = Vector2(1080, 100)
	_score_label.position = Vector2(0, 18)
	_ui.add_child(_score_label)
	_mult_label = UI.styled_label("", MSG_FONT, 3, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_mult_label.size = Vector2(400, 100)
	_mult_label.position = Vector2(1080 - 40 - 400, 124)
	_ui.add_child(_mult_label)
	_well_label = UI.label("", 36, UI.CYAN)
	_well_label.size = Vector2(1080, 40)
	_well_label.position = Vector2(0, 1840)
	_ui.add_child(_well_label)
	_msg = UI.styled_label("", MSG_FONT, 3)
	_msg.size = Vector2(1080, 110)
	_msg.position = Vector2(0, 300)
	_sub = UI.styled_label("", MSG_FONT, 2)
	_sub.size = Vector2(1080, 80)
	_sub.position = Vector2(0, 410)
	for l in [_score_label, _mult_label, _well_label, _msg, _sub]:
		(l as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg.modulate.a = 0.0
	_sub.modulate.a = 0.0
	_ui.add_child(_msg)
	_ui.add_child(_sub)


func _say(text: String, sub: String = "", seconds: float = 2.0, blink: bool = false) -> void:
	_msg.text = text
	_sub.text = sub
	_msg_left = seconds
	_msg_blink = blink


func _refresh_status(delta: float) -> void:
	var playing := _phase == "play" or _phase == "over"
	var tut := _phase == "tutorial"
	var tb := Vector2(Screens.table_base())
	var uk := tb.y / 1920.0
	_ui.scale = Vector2(uk, uk)
	_ui.position = Vector2((tb.x - 1080.0 * uk) * 0.5, 0.0)
	_msg_left = maxf(0.0, _msg_left - delta)
	var a := clampf(_msg_left * 4.0, 0.0, 1.0) if playing else 0.0
	if _msg_blink and fmod(_time, 0.3) > 0.18:
		a = 0.0
	_msg.modulate.a = a
	_sub.modulate.a = a
	_hud.show = playing or tut   # the HOW TO PLAY shows the dive's charge and the multiplier
	_hud.tut = tut
	_hud.lives = maxi(0, sim.lives - (1 if sim.alive else 0)) if sim.mode != "rush" else 0
	_hud.dive = sim.dive
	_hud.diving = sim.dive_t >= 0.0
	_hud.mult = sim.mult
	_hud.mult_k = sim.mult_t / Sim.MULT_HOLD
	_hud.t = _time
	_hud.queue_redraw()
	var ready: bool = sim.dive >= 1.0
	if ready and not _was_ready and _phase == "play":
		_sfx("nm_ready")
	_was_ready = ready
	_score_label.modulate.a = 1.0 if playing else 0.0
	_mult_label.modulate.a = 1.0 if ((playing or tut) and sim.mult > 1) else 0.0
	_well_label.modulate.a = 1.0 if playing else 0.0
	_score_label.text = ScoreTable.format_score(sim.score)
	_mult_label.text = "x%d" % sim.mult
	if sim.mode == "rush":
		_well_label.text = "%d:%02d" % [int(sim.time_left) / 60, int(sim.time_left) % 60]
		if _phase == "play" and sim.time_left <= 10.0 and int(sim.time_left) != int(sim.time_left + delta):
			_sfx("nm_tick")
	else:
		_well_label.text = (tr("NM_DIVE_READY") if ready and fmod(_time, 0.6) < 0.4 else tr("NM_WELL") % sim.well) if sim.dive_t < 0.0 else tr("NM_DIVE")
	if playing:
		score_changed.emit(0, sim.score)


func _dmd_draw(p: Variant) -> void:
	var s := ScoreTable.format_score(sim.score)
	p.text_center(s, 2, 2, Dmd.CYAN)
	# The dive's charge.
	for i in 12:
		var lit: bool = sim.dive >= (i + 1) / 12.0
		p.block(2 + i * 4, 23, 3, 6, (Dmd.WHITE if sim.dive >= 1.0 and fmod(_time, 0.4) < 0.2 else Dmd.CYAN) if lit else Color(0.1, 0.12, 0.16))
	# The multiplier, and the riders left (or the clock).
	if sim.mult > 1:
		var m := "x%d" % sim.mult
		p.text(m, 64 - p.text_width(m) / 2, 22, 1, Color(1.0, 0.35, 0.9))
	var right := "%d:%02d" % [int(sim.time_left) / 60, int(sim.time_left) % 60] if sim.mode == "rush" else "W%d" % sim.well
	p.text(right, 127 - p.text_width(right), 22, 1, Dmd.DIM)
	if sim.mode != "rush":
		for i in mini(maxi(0, sim.lives - (1 if sim.alive else 0)), 5):
			p.block(96 - i * 5 - p.text_width(right), 24, 3, 4, Dmd.CYAN)


func _build_backglass() -> void:
	var art := TextureRect.new()
	art.texture = load(BACKGLASS)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_backglass(art)
	_bg_well = UI.styled_label("", MSG_FONT, 2)
	_bg_well.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bg_well.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bg_well.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bg_well.offset_bottom = -30
	add_to_backglass(_bg_well)


# --- attract, mode select, play, game over ----------------------------------------------
func _new_sim(mode: String, first_well: int = 1) -> void:
	sim = Sim.new()
	sim.setup(int(Config.get_value("operator", "balls_per_game")), mode, first_well, randi())
	if Config.cli.has("nm-god"):
		sim.god = true
	_handle_events(_phase != "play")


func _best(mode: String) -> int:
	if mode == "arcade":
		var table: Array = HighScores.get_table("well")
		return int(table[0][1]) if not table.is_empty() else 0
	return int(Config.get_value("well", "best_" + mode, 0))


func _enter_attract() -> void:
	_phase = "attract"
	_phase_t = 0.0
	if sim == null or sim.phase == "over" or sim.mode != "arcade":
		_new_sim("arcade", 1 + randi() % 4)
	_attract_ui = UI.vstack(60)
	var logo := TextureRect.new()
	var tex: Texture2D = load(LOGO)
	logo.texture = tex
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(900, 900.0 * tex.get_height() / tex.get_width())
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_attract_ui.add_child(logo)
	_attract_ui.add_child(UI.spacer(380))
	_attract_blink = UI.styled_label(tr("NM_PRESS_START"), MSG_FONT, 2)
	_attract_ui.add_child(_attract_blink)
	for key in ["NM_HOW_1", "NM_HOW_2", "NM_HOW_3"]:
		_attract_ui.add_child(UI.label(tr(key), 48, UI.CYAN))
	_ui.add_child(_attract_ui)
	_play_song("attract")
	var title: String = tr("GAME_WELL_TITLE")
	_attract_steps = [
		[func(): Dmd.show_image(load(DMD_LOGO)), 3.0],
		[func(): Dmd.show_text(title, tr("NM_PRESS_START"), Dmd.CYAN, Dmd.WHITE), 2.5],
		[func(): Dmd.show_text(tr("NM_HOW_3"), "", Dmd.YELLOW), 2.5],
		[func(): Dmd.show_text(tr("ATTRACT_HIGH_SCORES"), "", Dmd.YELLOW), 1.4],
	]
	var table: Array = HighScores.get_table("well")
	for i in mini(5, table.size()):
		var row: Array = table[i]
		var line := "%d. %s %s" % [i + 1, row[0], ScoreTable.format_score(int(row[1]))]
		var c: Color = Dmd.YELLOW if i == 0 else Dmd.WHITE
		_attract_steps.append([func(): Dmd.show_text(line, "", c), 1.3])
	_attract_steps.append([func(): Dmd.show_text(title, Credits.status_text(), Dmd.CYAN, Dmd.GREEN), 2.0])
	_attract_step = -1
	_attract_left = 0.0


func _attract(delta: float) -> void:
	_attract_blink.modulate.a = 1.0 if fmod(_phase_t, 1.0) < 0.6 else 0.0
	_attract_left -= delta
	if _attract_left <= 0.0 and not _attract_steps.is_empty():
		_attract_step = (_attract_step + 1) % _attract_steps.size()
		var step: Array = _attract_steps[_attract_step]
		(step[0] as Callable).call()
		_attract_left = step[1]


func _enter_select() -> void:
	_phase = "select"
	_phase_t = 0.0
	if is_instance_valid(_attract_ui):
		_attract_ui.queue_free()
	_sfx("nm_confirm")
	_select_index = maxi(0, Sim.MODES.find(str(Config.get_value("well", "mode", "arcade"))))
	_select_ui = Control.new()
	_select_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_select_ui.add_child(UI.fill(Color(0.0, 0.0, 0.05, 0.72)))
	var col := UI.vstack(70)
	_select_ui.add_child(col)
	_select_rows.clear()
	for m in Sim.MODES:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(UI.styled_label(tr(MODE_NAMES[m]), MSG_FONT, 3))
		row.add_child(UI.label(tr(MODE_INFO[m]), 36, UI.WHITE))
		row.add_child(UI.label(tr("NM_BEST") % ScoreTable.format_score(_best(m)), 36, UI.YELLOW))
		col.add_child(row)
		_select_rows.append(row)
	col.add_child(UI.label(tr("NM_SELECT_HINT"), 36, UI.CYAN))
	_ui.add_child(_select_ui)
	_refresh_select()


func _move_select(step: int) -> void:
	var i := clampi(_select_index + step, 0, _select_rows.size() - 1)
	_phase_t = 0.0
	if i == _select_index:
		_sfx("nm_no_dive")
		return
	_select_index = i
	_sfx("nm_move")
	_refresh_select()


func _refresh_select() -> void:
	for i in _select_rows.size():
		(_select_rows[i] as Control).modulate = WHITE if i == _select_index else Color(0.45, 0.45, 0.55, 0.7)
	var m: String = Sim.MODES[_select_index]
	Dmd.show_text(tr(MODE_NAMES[m]), tr("NM_BEST") % ScoreTable.format_score(_best(m)), Dmd.CYAN, Dmd.YELLOW)


func _confirm_select() -> void:
	_mode = Sim.MODES[_select_index]
	_select_ui.queue_free()
	if not _dev_run():
		Config.set_value("well", "mode", _mode)
		Config.save()
	if not Tutorial.enabled() or Config.cli.has("nm-skip-intro"):   # (off in OPERATOR, or --no-tutorial)
		_begin_play()
	else:
		_begin_tutorial()


## A dev run saves nothing (CLAUDE.md: screenshot runs use the real user:// data).
func _dev_run() -> bool:
	for key in Config.cli:
		if str(key).begins_with("nm-") or str(key) == "screenshot":
			return true
	return false


func _begin_play() -> void:
	if is_instance_valid(_attract_ui):
		_attract_ui.queue_free()
	_phase = "play"
	_phase_t = 0.0
	_sfx("nm_confirm")
	Dmd.stop_anim()
	Dmd.show_custom(_dmd_draw)
	_song = ""
	_new_sim(_mode if Sim.MODES.has(_mode) else "arcade", int(str(Config.cli.get("nm-well", "1"))))


# --- HOW TO PLAY (D-824) ----------------------------------------------------------------
## A short demo before each game: the real sim and view, played by a script,
## on a well of its own (the first). The game then starts on a fresh one.
func _begin_tutorial() -> void:
	if is_instance_valid(_attract_ui):
		_attract_ui.queue_free()
	_phase = "tutorial"
	_phase_t = 0.0
	Dmd.stop_anim()
	Dmd.show_text(tr("TUT_HOW_TO_PLAY"), tr(MODE_NAMES.get(_mode, "NM_MODE_ARCADE")), Dmd.CYAN, Dmd.WHITE)
	sim = Sim.new()
	sim.setup(3, "arcade", 1, 20261207)
	sim._wave = [[9999.0, "crawler", 0]]   # nothing comes up by itself, and the well is never clear (but in the last step)
	_handle_events(true)
	_tut = Tutorial.new()
	_tut.font_style = MSG_FONT
	_tut.skip_px = 36   # (24 is lost at the bottom of the well)
	_tut.caption_y = 0.2   # over the top of the rim: the rider and its lane are at the bottom
	_tut.steps = [
		{"text": ["TUT_NM_MOVE_1", "TUT_NM_MOVE_2"], "inputs": ["steer"], "time": 6.0,
			"enter": func(): _tut_stage(0), "tick": _tut_tick},
		{"text": ["TUT_NM_FLIP_UP", "TUT_NM_FLIP_2"] if Controls.has_stick() else ["TUT_NM_FLIP_1", "TUT_NM_FLIP_2"],   # D-833, D-840
			"inputs": ["up"] if Controls.has_stick() else [["flip_l", "flip_r"]], "time": 5.0,
			"enter": func(): _tut_stage(1), "tick": _tut_tick, "y": 0.5},   # (it flips to the top: the words keep clear)
		{"text": ["TUT_NM_RIM_1", "TUT_NM_RIM_2"], "inputs": [], "time": 6.0,
			"enter": func(): _tut_stage(2), "tick": _tut_tick},
		{"text": ["TUT_NM_DIVE_1", "TUT_NM_DIVE_2", "TUT_NM_DIVE_3"], "inputs": ["launch"], "time": 6.5,
			"enter": func(): _tut_stage(3), "tick": _tut_tick, "y": 0.215},   # (three lines: clear of the multiplier)
		{"text": ["TUT_NM_BURST_1", "TUT_NM_BURST_2"], "inputs": ["launch"], "time": 6.0,
			"enter": func(): _tut_stage(4), "tick": _tut_tick},
		{"text": ["TUT_NM_CLEAR_1", "TUT_NM_CLEAR_2"], "inputs": [], "time": 6.5,
			"enter": func(): _tut_stage(5), "tick": _tut_tick},
	]
	_tut.finished.connect(_on_tutorial_done)
	_ui.add_child(_tut)
	var from := clampi(int(str(Config.cli.get("tut-step", "1"))), 1, _tut.steps.size()) - 1   # dev: 1 = the first
	if from > 0:
		sim.phase = "play"   # (no arrival: the step is seen as it plays)
		sim.phase_t = 0.0
		_intro = 0.0
	_tut.begin(from)


## Sets the well up for step `i`: the rider at the bottom with a full charge,
## and what that step needs; its presses and what comes up later.
func _tut_stage(i: int) -> void:
	for list in [sim.enemies, sim.shots, sim.cores, sim.bolts]:
		(list as Array).clear()
	sim.alive = true
	sim.dead_t = 0.0
	sim.safe_t = 0.0
	sim.dive_t = -1.0
	sim.dive_z = 0.0
	sim.dive = 1.0
	sim.lives = 3
	sim.mult = 1
	sim.mult_t = 0.0
	sim.lane = 0
	sim._wave = [[9999.0, "crawler", 0]]
	sim._wave_i = 0
	_tut_charge = 0.0
	_tut_keys = []
	_tut_spawns = []
	match i:
		0:   # MOVE: step to a crawler on each side, then back to one coming up the middle
			_tut_add([["crawler", 2, 0.6], ["crawler", 10, 0.75]])
			_tut_tap([[0.7, "r"], [1.0, "r"], [2.2, "l"], [2.45, "l"], [2.7, "l"], [2.95, "l"], [4.0, "r"], [4.25, "r"]])
			_tut_spawns = [[3.2, "crawler", 0, 1.0]]
		1:   # FLIP: two across the well, then one back home
			_tut_add([["crawler", 6, 0.55], ["crawler", 6, 0.8]])
			_tut_tap([[1.0, "l"], [1.0, "r"], [3.2, "l"], [3.2, "r"]], 0.15)
			_tut_spawns = [[2.0, "crawler", 0, 0.7]]
		2:   # THE RIM: one is shot; one gets out three lanes over, walks round and takes the rider
			_tut_add([["crawler", 0, 0.5], ["crawler", 3, 0.15]])
		3:   # CORES AND THE DIVE: two shot leave cores; a brute comes up; the dive takes it all
			_tut_add([["crawler", 0, 0.3], ["crawler", 0, 0.45]])
			_tut_spawns = [[1.6, "brute", 0, 0.95]]
			_tut_tap([[1.9, "d"]])
		4:   # THE CHARGE, AND COMING UP: two walk in from both sides; the dive's surfacing blasts them
			sim.dive = 0.3
			_tut_charge = 0.31
			_tut_add([["crawler", 3, 0.25], ["crawler", 10, 0.3]])
			_tut_tap([[2.45, "d"]])
		5:   # CLEAR: the last two go, and the warp to the next well
			_tut_add([["crawler", 0, 0.55], ["crawler", 1, 0.75]])
			_tut_tap([[0.9, "r"]])
			sim._wave = []


func _tut_add(list: Array) -> void:
	for e in list:
		sim._add_enemy(str(e[0]), int(e[1]), float(e[2]))


## Short presses: [at, key], held `hold` s (each is seen at least one frame).
func _tut_tap(list: Array, hold: float = 0.08) -> void:
	for k in list:
		_tut_keys.append({"at": float(k[0]), "to": float(k[0]) + hold, "key": str(k[1]), "seen": false})


func _tut_tick(t: float, delta: float) -> void:
	while not _tut_spawns.is_empty() and t >= float(_tut_spawns[0][0]):
		var s: Array = _tut_spawns.pop_front()
		sim._add_enemy(str(s[1]), int(s[2]), float(s[3]))
	if _tut_charge > 0.0 and sim.dive_t < 0.0 and t < 2.4:
		sim.dive = minf(1.0, maxf(sim.dive, 0.3 + t * _tut_charge))
	var down := {"l": false, "r": false, "d": false}
	for k in _tut_keys:
		if t >= float(k.at) and (t < float(k.to) or not k.seen):
			down[k.key] = true
			k.seen = true
	if is_instance_valid(_tut):
		_tut.press("steer", down.l or down.r)
		_tut.press("flip_l", down.l)
		_tut.press("flip_r", down.r)
		_tut.press("launch", down.d)
		_tut.press("up", down.l and down.r)
	sim.step(minf(delta, 0.05), down.l, down.r, down.d)
	_handle_events(true)
	if sim.well > 1 and sim._wave.size() > 1:
		sim._wave = [[9999.0, "crawler", 0]]   # the next well, after the last step's warp: nothing comes up


func _on_tutorial_done(_skipped: bool) -> void:
	_tut = null
	# Nothing of the demo is left: its sparks, rings and scores, the shake and the flash.
	for c in _fx.get_children():
		c.queue_free()
	_shake = 0.0
	_warp = 0.0
	_flash.color = Color(1, 1, 1, 0)
	_msg_left = 0.0
	_begin_play()


func _begin_over() -> void:
	_phase = "over"
	_over_t = 0.0
	_over_go = false
	_play_song("over")
	var best := _best(sim.mode)
	var new_best: bool = sim.mode != "arcade" and sim.score > best
	if new_best and not _dev_run():
		Config.set_value("well", "best_" + str(sim.mode), sim.score)
		Config.save()
	set_meta("new_best", new_best)
	Dmd.show_text(tr("DMD_GAME_OVER"), ScoreTable.format_score(sim.score), Dmd.RED, Dmd.YELLOW)
	_scene("game_over", [tr("DMD_GAME_OVER"), ScoreTable.format_score(sim.score)])


func _over(delta: float) -> void:
	var before := _over_t
	_over_t += delta
	if before < OVER_TEXT_AT and _over_t >= OVER_TEXT_AT:
		var shade := UI.fill(Color(0, 0, 0, 0))
		_ui.add_child(shade)
		shade.create_tween().tween_property(shade, "color:a", 0.6, 0.6)
		_over_ui = UI.vstack(50)
		_over_ui.add_child(UI.styled_label(tr("NM_TIME_UP") if sim.mode == "rush" else tr("NM_GAME_OVER"), MSG_FONT, 4))
		_over_ui.add_child(UI.spacer(30))
		_over_ui.add_child(UI.styled_label(tr("NM_FINAL"), MSG_FONT, 2))
		_over_ui.add_child(UI.styled_label(ScoreTable.format_score(sim.score), MSG_FONT, 3))
		_over_ui.add_child(UI.label(tr("NM_REACHED") % [sim.well, sim.best_mult], 36, UI.CYAN))
		if bool(get_meta("new_best", false)):
			_over_ui.add_child(UI.label(tr("NM_NEW_BEST"), 48, UI.YELLOW))
		_over_ui.add_child(UI.spacer(60))
		_over_prompt = UI.styled_label(tr("NM_PRESS_BUTTON"), MSG_FONT, 2)
		_over_prompt.modulate.a = 0.0
		_over_ui.add_child(_over_prompt)
		_over_ui.modulate.a = 0.0
		_ui.add_child(_over_ui)
		_over_ui.create_tween().tween_property(_over_ui, "modulate:a", 1.0, 0.5)
	if is_instance_valid(_over_prompt):
		_over_prompt.modulate.a = (1.0 if fmod(_over_t, 0.9) < 0.55 else 0.0) if _over_t >= OVER_SKIP_AT else 0.0
	if _over_go:
		_over_go = false
		_phase = "done"
		finished.emit([sim.score] if sim.mode == "arcade" else [])


func _exit_tree() -> void:
	if _song != "over":
		Audio.stop_music(0.5)
	if _portrait_req:
		Screens.want_side_panels(false, null, self)
	super._exit_tree()
