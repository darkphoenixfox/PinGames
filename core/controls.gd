## D-824: which controls the player has in front of them, and how to draw one.
## Used by the HOW TO PLAY tutorials (core/tutorial.gd) to show the real
## buttons or keys: the cabinet's buttons, a gamepad's (PlayStation or Xbox
## style, by the pad's name), the keyboard's keys, or touch.
## Static helpers only (preload it; no autoload).
extends RefCounted

const Bindings = preload("res://core/util/bindings.gd")

## "cabinet": the 2+1 (or 4+1) button board. "pad_ps" / "pad_xbox": a gamepad on
## one screen. "keys": one screen, no gamepad. "touch": a touch screen, no pad.
static func device() -> String:
	if Config.cli.has("tut-device"):   # dev: force one, for screenshots
		return str(Config.cli["tut-device"])
	if Screens.current_layout != "single":
		return "cabinet"
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		var dev: int = pads[0]
		if CabinetInput.solo_pad >= 0:
			dev = CabinetInput.solo_pad
		elif CabinetInput.play_pad >= 0 and CabinetInput.play_pad in pads:
			dev = CabinetInput.play_pad
		return "pad_ps" if is_playstation(Input.get_joy_name(dev)) else "pad_xbox"
	if (OS.has_feature("android") or OS.has_feature("web")) and DisplayServer.is_touchscreen_available():
		return "touch"
	return "keys"


static func is_pad(dev: String = "") -> bool:
	return (device() if dev.is_empty() else dev).begins_with("pad")


## D-840: the player has a stick with up and down: a gamepad, or the touch
## overlay's virtual one.
static func has_stick(dev: String = "") -> bool:
	var d := device() if dev.is_empty() else dev
	return d.begins_with("pad") or d == "touch"


static func is_playstation(joy_name: String) -> bool:
	var n := joy_name.to_lower()
	for w in ["ps3", "ps4", "ps5", "dualsense", "dualshock", "playstation", "sony", "wireless controller"]:
		if w in n:
			return true
	return false


## What to draw for one token on this device. Tokens: any CabinetInput action
## (flip_l, flip_r, launch, magna_l, magna_r, start, back, exit, gas, up, down,
## coin), and "steer" (left and right together), "move4" (four directions),
## "pad_r2" / "pad_l2" (a pad's triggers). Returns a spec for ControlPrompt:
## {kind: key|face|dpad|shoulder|pill|cab|touch, text, dir, shape, color}.
static func spec(token: String, dev: String = "") -> Dictionary:
	if dev.is_empty():
		dev = device()
	match dev:
		"pad_ps", "pad_xbox":
			return _pad_spec(token, dev == "pad_ps")
		"cabinet":
			return _cab_spec(token)
		"touch":
			return _touch_spec(token)
	return _key_spec(token)


const PS_BLUE := Color("8fb3ff")
const PS_RED := Color("ff6b7d")
const PS_GREEN := Color("4fe0b0")
const PS_PINK := Color("ff8fd8")
const XB_GREEN := Color("5ad25a")
const XB_RED := Color("ff4f4f")
const XB_BLUE := Color("4fa8ff")
const XB_YELLOW := Color("ffd23e")


static func _pad_spec(token: String, ps: bool) -> Dictionary:
	match token:
		"flip_l":
			return {"kind": "dpad", "dir": "left"}
		"flip_r":
			return {"kind": "dpad", "dir": "right"}
		"up":
			return {"kind": "dpad", "dir": "up"}
		"down":
			return {"kind": "dpad", "dir": "down"}
		"steer":
			return {"kind": "dpad", "dir": "lr"}
		"move4":
			return {"kind": "dpad", "dir": "all"}
		"launch":
			return {"kind": "face", "shape": "cross", "color": PS_BLUE} if ps else {"kind": "face", "text": "A", "color": XB_GREEN}
		"back":
			return {"kind": "face", "shape": "circle", "color": PS_RED} if ps else {"kind": "face", "text": "B", "color": XB_RED}
		"exit":
			return {"kind": "face", "shape": "triangle", "color": PS_GREEN} if ps else {"kind": "face", "text": "Y", "color": XB_YELLOW}
		"fire":   # D-844
			return {"kind": "face", "shape": "square", "color": PS_PINK} if ps else {"kind": "face", "text": "X", "color": XB_BLUE}
		"magna_l":
			return {"kind": "shoulder", "text": "L1" if ps else "LB"}
		"magna_r":
			return {"kind": "shoulder", "text": "R1" if ps else "RB"}
		"pad_l2":
			return {"kind": "shoulder", "text": "L2" if ps else "LT"}
		"pad_r2", "gas":
			return {"kind": "shoulder", "text": "R2" if ps else "RT"}
		"start":
			return {"kind": "pill", "text": tr_static("PROMPT_PS_START" if ps else "PROMPT_XB_START")}
		"coin":
			return {"kind": "pill", "text": tr_static("PROMPT_PS_COIN" if ps else "PROMPT_XB_COIN")}
	return {"kind": "pill", "text": token.to_upper()}


static func _cab_spec(token: String) -> Dictionary:
	match token:
		"flip_l":
			return {"kind": "cab", "text": tr_static("ACTION_FLIP_L"), "color": Color("3e8bff")}
		"flip_r":
			return {"kind": "cab", "text": tr_static("ACTION_FLIP_R"), "color": Color("3e8bff")}
		"steer":
			return {"kind": "cab", "text": tr_static("PROMPT_FLIPPERS"), "color": Color("3e8bff"), "pair": true}
		"launch":
			return {"kind": "cab", "text": tr_static("ACTION_LAUNCH"), "color": Color("ffb43e")}
		"magna_l":
			return {"kind": "cab", "text": tr_static("ACTION_MAGNA_L"), "color": Color("ff4f6d")}
		"magna_r":
			return {"kind": "cab", "text": tr_static("ACTION_MAGNA_R"), "color": Color("ff4f6d")}
		"start":
			return {"kind": "cab", "text": tr_static("ACTION_START"), "color": Color("4fff7a")}
		"exit", "back":
			return {"kind": "cab", "text": tr_static("ACTION_EXIT"), "color": Color("b0b0b8")}
	return {"kind": "pill", "text": token.to_upper()}


## D-840: the touch overlay is a virtual gamepad: its stick, A, B, START and BACK.
static func _touch_spec(token: String) -> Dictionary:
	match token:
		"flip_l":
			return {"kind": "tstick", "dir": "left"}
		"flip_r":
			return {"kind": "tstick", "dir": "right"}
		"steer":
			return {"kind": "tstick", "dir": "lr"}
		"up":
			return {"kind": "tstick", "dir": "up"}
		"down":
			return {"kind": "tstick", "dir": "down"}
		"move4":
			return {"kind": "tstick", "dir": "all"}
		"launch":
			return {"kind": "tbtn", "text": tr_static("TOUCH_A"), "color": Color(0.3, 0.88, 0.55)}
		"back":
			return {"kind": "tbtn", "text": tr_static("TOUCH_B"), "color": Color(1.0, 0.38, 0.38)}
		"exit":
			return {"kind": "pill", "text": tr_static("TOUCH_BACK")}
		"magna_l":
			return {"kind": "touch", "text": tr_static("TOUCH_MAGNA_L")}
		"magna_r":
			return {"kind": "touch", "text": tr_static("TOUCH_MAGNA_R")}
		"start":
			return {"kind": "pill", "text": tr_static("TOUCH_START")}
	return _key_spec(token)


static func _key_spec(token: String) -> Dictionary:
	match token:
		"steer":
			return {"kind": "key", "dir": "lr"}
		"move4":
			return {"kind": "key", "dir": "all"}
	var action := token
	if token == "pad_r2":
		action = "gas"
	var name := ""
	if CabinetInput.DEFAULT_BINDINGS.has(action):
		for b in CabinetInput.get_bindings(StringName(action)):
			if Bindings.kind(str(b)) == "key":
				name = Bindings.describe(str(b))
				break
	match name:
		"LEFT":
			return {"kind": "key", "dir": "left"}
		"RIGHT":
			return {"kind": "key", "dir": "right"}
		"UP":
			return {"kind": "key", "dir": "up"}
		"DOWN":
			return {"kind": "key", "dir": "down"}
		"ESCAPE":
			name = "ESC"
		"BACKSPACE":
			name = "BKSP"
		"":
			name = "?"
	if name.begins_with("L ") or name.begins_with("R "):
		name = name.substr(2)   # "L CTRL": either one does
	return {"kind": "key", "text": name}


## tr() from a static function (no Object to call it on).
static func tr_static(key: String) -> String:
	return TranslationServer.translate(key)
