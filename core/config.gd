## Config autoload: persistent settings in user://pingames.cfg plus CLI overrides.
## All values have defaults here, so a missing/partial file is always valid.
## CLI: any "--section.key=value" overrides that setting for this run; shortcuts
## --layout, --game, --lang are also accepted. Pass game args after "--".
extends Node

const CliUtil = preload("res://core/util/cli.gd")
const PATH := "user://pingames.cfg"

const DEFAULTS := {
	"display": {
		# D-795: false = one screen, full gamepad; true = the pinball cabinet
		# (its layout below, limited buttons). --cabinet / --cabinet=false override it.
		"cabinet": false,
		# The cabinet's layout, used in cabinet mode (D-794): 2screen | 3screen.
		# --layout=windowed|2screen|3screen|single|vr overrides both (D-006, D-013, D-164).
		"layout": "3screen",
		"windowed_monitor": 0,
		"table_monitor": 0,
		"backglass_monitor": 1,
		"dmd_monitor": 2,
		# Clockwise rotation applied in-engine: 0, 90, 180, 270. -1 = auto
		# (270 if the monitor is landscape, else 0) for the table in cabinet layouts.
		"table_rotation": -1,
		"backglass_rotation": 0,
		"dmd_rotation": 0,
		# window | backglass | hardware   (2screen forces backglass unless hardware)
		"dmd_sink": "window",
		# Box for the DMD inside the backglass, as fractions x,y,w,h. The DMD keeps
		# its dot aspect, centred in the box, with a frame around it (D-080).
		"dmd_region": "0.2,0.755,0.6,0.216",
		# "auto" or a number (1.0 = base resolution 1080x1920 for the table)
		"render_scale": "auto",
		# Browser build on touch screens: show the on-screen buttons (D-176).
		"touch_controls": true,
	},
	"dmd": {
		"width": 128,
		"height": 32,
		"color": "ff7319",
		# false = full colour RGB DMD (D-026); true = classic single-colour look
		"mono": false,
		"hardware_host": "127.0.0.1",
		"hardware_port": 6789,
	},
	"operator": {
		"language": "en",
		"free_play": true,
		"balls_per_game": 3,
		# auto | 2 | 4 — number of side buttons (D-022)
		"cabinet_buttons": "auto",
		"attract_delay": 60,
		"attract_sounds": false,
		"volume_master": 8,
		"volume_music": 7,
		"volume_sfx": 8,
		# D-930: the sound device by name ("Default": Windows' own choice, which
		# may be a DualSense just plugged in).
		"audio_output": "Default",
		# D-387: CRT scanlines in the games' 8-BIT / 16-BIT graphics modes.
		"scanlines": false,
		# D-825: the games' HOW TO PLAY at the start of every game (D-824).
		"tutorials": true,
		# D-844: Redline Zero's guns fire by themselves. Off: a button fires
		# (one screen with a gamepad or keys only; elsewhere they still do).
		"rz_auto_fire": true,
		# D-846: Turbo Run: a drift goes on by itself (off: it ends when the steering is let go).
		"rc_drift_hold": true,
		# D-902: a game shakes the gamepad of the player it happens to.
		"rumble": true,
		# D-930: a DualSense's extras: light bar, adaptive triggers, speaker.
		"pad_light": true,
		"pad_triggers": true,
		"pad_speaker": true,
		# D-931: leaning the pad steers (Turbo Run, Tilt Breaker); the touchpad
		# button switches it. And the lean, in degrees, that is a full turn.
		"gyro": false,
		"gyro_range": 30,
		# D-845: the pause menu offers EXIT TO WINDOWS (a public machine turns it off).
		"pause_exit": true,
		# D-379: the first-run controls setup has been completed.
		"setup_done": false,
		# D-818: the game last started from the menu (its id), selected there next run.
		"last_game": "",
	},
	"input": {},  # filled from CabinetInput.DEFAULT_BINDINGS when missing
}

## CLI shortcut -> setting it overrides.
const CLI_SHORTCUTS := {"layout": "display.layout", "lang": "operator.language", "cabinet": "display.cabinet"}

var cli: Dictionary = {}
var _file := ConfigFile.new()


func _init() -> void:
	var args := OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	args.append_array(_url_args())
	args.append_array(_file_args())
	cli = CliUtil.parse(args)
	for shortcut in CLI_SHORTCUTS:
		if cli.has(shortcut):
			cli[CLI_SHORTCUTS[shortcut]] = cli[shortcut]
	var err := _file.load(PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("Config: could not read %s (error %d), using defaults" % [PATH, err])


## D-842: Android passes no command line: a dev run there writes its flags
## (one line, as on a command line) to user://dev_args.txt with adb run-as.
## Only on Android, and only while the file is there.
func _file_args() -> PackedStringArray:
	var out := PackedStringArray()
	if not OS.has_feature("android") or not FileAccess.file_exists("user://dev_args.txt"):
		return out
	for part in FileAccess.get_file_as_string("user://dev_args.txt").split(" ", false):
		if not part.strip_edges().is_empty():
			out.append(part.strip_edges())
	return out


## Browser build: the page URL's query works like command-line flags (D-175),
## so ?game=racer&rc-skip-intro becomes --game=racer --rc-skip-intro.
func _url_args() -> PackedStringArray:
	var out := PackedStringArray()
	if not OS.has_feature("web"):
		return out
	var q := str(JavaScriptBridge.eval("window.location.search", true))
	for part in q.trim_prefix("?").split("&", false):
		out.append("--" + part.uri_decode())
	return out


func get_value(section: String, key: String, fallback: Variant = null) -> Variant:
	var def: Variant = fallback
	if DEFAULTS.has(section) and DEFAULTS[section].has(key):
		def = DEFAULTS[section][key]
	if section == "display" and key == "layout":
		# D-268: a build can default to another layout (the PC tester build's
		# override.cfg sets pingames/default_layout = "single").
		if OS.has_feature("single"):
			def = "single"
		if ProjectSettings.has_setting("pingames/default_layout"):
			def = str(ProjectSettings.get_setting("pingames/default_layout"))
	var cli_key := "%s.%s" % [section, key]
	if cli.has(cli_key):
		return coerce(cli[cli_key], def)
	return _file.get_value(section, key, def)


## Setting a value also drops any CLI override for it, so operator-menu changes
## take effect even when the app was launched with overrides.
func set_value(section: String, key: String, value: Variant) -> void:
	_file.set_value(section, key, value)
	cli.erase("%s.%s" % [section, key])


func save() -> void:
	var err := _file.save(PATH)
	if err != OK:
		push_error("Config: failed to save %s (error %d)" % [PATH, err])


func layout() -> String:
	if OS.has_feature("quest"):
		return "vr"   # the Quest build is the VR cabinet (D-170, D-180)
	if OS.has_feature("android") or OS.has_feature("web") or cli.has("single-preview"):
		return "single"   # D-251: Android; D-270: the browser too
	if OS.has_feature("web") or cli.has("web-preview"):
		# The browser and the flat Android build tile all screens on one canvas (D-173, D-180)
		return "web"
	if cli.has("display.layout"):
		return str(cli["display.layout"])
	if not cabinet_mode():
		return "single"   # D-794: no flags = one screen, a normal gamepad
	var saved := str(get_value("display", "layout"))
	return saved if saved in CABINET_LAYOUTS else "3screen"


## D-794: the pinball cabinet version: its screens, its limited buttons (2+1,
## D-007). Otherwise the game is played on one screen with a gamepad's full set
## of buttons. D-795: a setting (operator menu, DISPLAY > MODE); `--cabinet`
## or `--cabinet=false` overrides it for one run.
const CABINET_LAYOUTS := ["2screen", "3screen"]


func cabinet_mode() -> bool:
	if ProjectSettings.get_setting("pingames/cabinet", false) and not cli.has("display.cabinet"):
		return true
	return bool(get_value("display", "cabinet"))


func requested_game() -> String:
	return str(cli.get("game", ""))


## CLI values are strings; convert them to the type of the default.
static func coerce(v: Variant, like: Variant) -> Variant:
	if typeof(v) != TYPE_STRING:
		return v
	match typeof(like):
		TYPE_BOOL:
			return (v as String).to_lower() in ["1", "true", "yes", "on"]
		TYPE_INT:
			return (v as String).to_int()
		TYPE_FLOAT:
			return (v as String).to_float()
	return v
