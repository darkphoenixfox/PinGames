## CabinetInput autoload: the only place that knows about physical inputs.
## Gameplay code listens to `action_pressed` / `action_released` with logical
## action names and never reads keys/buttons directly (D-007).
## Polls the global Input singleton, so it works whichever window has focus.
## Also provides hold timing (operator combos, bomb charge) and remap capture.
extends Node

signal action_pressed(action: StringName)
signal action_released(action: StringName)

const Bindings = preload("res://core/util/bindings.gd")

## Logical actions. 2+1 baseline: flip_l, flip_r, launch. Guaranteed: start, exit.
## Optional (4+1 cabinets): magna_l, magna_r. Optional: coin.
const ACTIONS: Array[StringName] = [
	&"flip_l", &"flip_r", &"magna_l", &"magna_r", &"launch", &"start", &"coin", &"exit",
	&"back",   # D-260: cancel / go back in menus (a pad's Circle); never quits
	&"gas",    # D-795: Turbo Run's accelerator on a keyboard (a pad uses R2, read as an axis)
	&"up", &"down",   # D-822: extras for menus laid out top to bottom; no game needs them (D-007)
	&"fire",   # D-844: Redline Zero's guns, with the operator's AUTO FIRE off (one screen only; an extra, D-007)
]

## One gamepad layout for every screen layout (D-560; it was two: D-019 and
## D-256). Godot joypad indices use the SDL layout: joy:0 = Cross/A, joy:1 =
## Circle/B, joy:3 = Triangle/Y, joy:4 = Share/Back, joy:6 = Start/Options,
## joy:9 = L1, joy:10 = R1, joy:13 / joy:14 = D-pad left / right, axis:0 = the
## left stick. The right trigger is read directly where a game wants it analog
## (Turbo Run's accelerator, D-252).
const DEFAULT_BINDINGS := {
	"flip_l": ["key:Left", "joy:13", "axis:0-"],   # D-pad or stick left
	"flip_r": ["key:Right", "joy:14", "axis:0+"],  # D-pad or stick right
	"magna_l": ["key:Ctrl@left", "joy:9"],         # L1
	"magna_r": ["key:Ctrl@right", "joy:10"],       # R1
	"launch": ["key:Space", "joy:0"],              # Cross
	"start": ["key:Enter", "key:Kp Enter", "joy:6"],  # Start / Options
	"coin": ["key:5", "joy:4"],                    # Share / Back
	"exit": ["key:Backspace", "joy:3"],            # Triangle (on a single screen it asks first, D-260)
	"back": ["key:Escape", "joy:1"],               # Circle: cancels, never quits (D-260)
	"gas": ["key:Up"],                             # D-795: a pad's R2 is read as an axis instead
	"up": ["key:Up", "joy:11", "axis:1-"],         # D-822: D-pad or stick up (menus only)
	"down": ["key:Down", "joy:12", "axis:1+"],     # D-822: D-pad or stick down (menus only)
	"fire": ["key:X", "joy:2"],                    # D-844: Square / X
}

## The pad's part of the defaults. On the single-screen layout the pad is
## always this (D-256: pad remaps saved for a cabinet's button board don't
## apply there), and it is each player's pad in 2-player games (D-284).
const SINGLE_PAD := {
	"flip_l": ["joy:13", "axis:0-"],
	"flip_r": ["joy:14", "axis:0+"],
	"magna_l": ["joy:9"],
	"magna_r": ["joy:10"],
	"launch": ["joy:0"],
	"start": ["joy:6"],
	"coin": ["joy:4"],
	"exit": ["joy:3"],
	"back": ["joy:1"],
	"gas": [],
	"up": ["joy:11", "axis:1-"],
	"down": ["joy:12", "axis:1+"],
	"fire": ["joy:2"],
}

## D-284: local 2-player (single-screen landscape only). Player 2 has its own
## actions; when 2P is on (`set_two_player`), each gamepad is a player (pad 1 =
## P1, pad 2 = P2), one pad alone is P2 with the keyboard as P1, and with no
## pad the keyboard splits: P1 arrows / Space / Ctrl, P2 A D / W / Q E.
const P2_ACTIONS: Array[StringName] = [&"p2_flip_l", &"p2_flip_r", &"p2_launch", &"p2_magna_l", &"p2_magna_r", &"p2_back", &"p2_fire"]
const P2_KEYS := {
	"p2_flip_l": ["key:A"], "p2_flip_r": ["key:D"], "p2_launch": ["key:W"],
	"p2_magna_l": ["key:Q"], "p2_magna_r": ["key:E"], "p2_back": ["key:S"],
	"p2_fire": ["key:F"],   # D-844
}
## Per-player actions: each pad only drives its own player's. D-794: BACK
## (Circle) too, Redline Zero's bomb; in menus only player 1's goes back.
const PLAYER_ACTIONS: Array[StringName] = [&"flip_l", &"flip_r", &"launch", &"magna_l", &"magna_r", &"back", &"fire"]
var two_player := false
var devices := [-1, -1]   # each player's gamepad (-1 = keyboard)
## D-796: the pads two players should have (player 1's first), when a second
## player joins a game player 1 is already flying; -1 = by connection order.
var _prefer := [-1, -1]
## D-796: the pad that last pressed each action (-1: a key, or not known),
## and the pad that last pressed one of a player's actions (who is playing).
var press_pad := {}
var play_pad := -1
var _hand_pad := -1   # D-902: the pad of the last press of a player's action (-1: a key, a cabinet button, touch)
## D-799: one player with more pads connected: only this pad plays and works
## the menus (-1: any pad, as before). The other pads' START is reported by
## `guest_start` (a second player wanting in).
var solo_pad := -1
signal guest_start(device: int)
var _guest_down := {}


## 2P is offered only on a landscape single screen, with keys or two pads.
func two_player_possible() -> bool:
	if Screens.current_layout != "single":
		return false
	var win := Vector2(get_viewport().get_visible_rect().size) if is_inside_tree() else Vector2(1, 0)
	if win.y > win.x:
		return false
	var touch_only := (OS.has_feature("android") or OS.has_feature("web")) and DisplayServer.is_touchscreen_available()
	return not touch_only or Input.get_connected_joypads().size() >= 2


## How many gamepads are connected (D-777: a game for two that needs one each).
func pad_count() -> int:
	return Input.get_connected_joypads().size()


## D-799: only `device` drives the one player and the menus (-1: every pad).
func set_solo_pad(device: int) -> void:
	solo_pad = device
	_guest_down.clear()
	apply_bindings()


func set_two_player(on: bool, p1_pad: int = -1, p2_pad: int = -1) -> void:
	_prefer = [p1_pad, p2_pad] if on else [-1, -1]
	two_player = on
	apply_bindings()
	if on and not Input.joy_connection_changed.is_connected(_on_joy):
		Input.joy_connection_changed.connect(_on_joy)


func _on_joy(_device: int, _connected: bool) -> void:
	if two_player:
		apply_bindings()


## D-799: which player (0 or 1) pressed the action last: player 2's own
## actions, or in a game for two a shared one (START) from player 2's pad.
func player_of(action: StringName) -> int:
	if String(action).begins_with("p2_"):
		return 1
	var dev := int(press_pad.get(action, -1))
	return 1 if two_player and dev >= 0 and dev == devices[1] else 0


## "launch" -> "p2_launch" for player 1 (0-based: 0 is player 1).
static func for_player(action: StringName, player: int) -> StringName:
	return action if player == 0 else StringName("p2_" + String(action))

## Emitted on focus loss/gain (D-069), e.g. for the input monitor.
signal focus_changed(has_focus: bool)

var _down_since := {}  # action -> ticks msec when pressed
var has_focus := true
var _muted := false
var _capture := Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_bindings()


func apply_bindings() -> void:
	if two_player:
		var pads := Input.get_connected_joypads()
		if pads.size() >= 2 and _prefer[0] in pads:
			# D-796, D-799: player 1 keeps their pad; player 2 the one asked for, or the next
			var other: Array = pads.filter(func(d): return d != _prefer[0])
			devices = [_prefer[0], _prefer[1] if _prefer[1] in other else other[0]]
		elif pads.size() >= 2:
			devices = [pads[0], pads[1]]
		elif pads.size() == 1:
			devices = [-1, pads[0]]
		else:
			devices = [-1, -1]
	else:
		devices = [-1, -1]
	for action in P2_ACTIONS:   # D-284
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.5)
		if not two_player:
			continue
		for b in P2_KEYS[String(action)]:
			InputMap.action_add_event(action, Bindings.to_event(str(b)))
		if devices[1] >= 0:
			for b in SINGLE_PAD.get(String(action).trim_prefix("p2_"), []):
				var ev := Bindings.to_event(str(b))
				if ev != null:
					ev.device = devices[1]
					InputMap.action_add_event(action, ev)
	for action in ACTIONS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.5)
		var binds := get_bindings(action)
		if Config.layout() == "single":   # D-256
			binds = binds.filter(func(b): return Bindings.kind(str(b)) == "key")
			binds.append_array(SINGLE_PAD.get(String(action), []))
		if two_player and action in PLAYER_ACTIONS:
			# D-284: player 1's pad (if any) only; the keyboard stays.
			binds = binds.filter(func(b): return Bindings.kind(str(b)) == "key")
			if devices[0] >= 0:
				binds.append_array(SINGLE_PAD.get(String(action), []))
		for b in binds:
			var ev := Bindings.to_event(str(b))
			if ev == null:
				push_warning("CabinetInput: bad binding '%s' for %s" % [b, action])
				continue
			if two_player and action in PLAYER_ACTIONS and Bindings.kind(str(b)) != "key":
				ev.device = devices[0]
			elif not two_player and solo_pad >= 0 and Bindings.kind(str(b)) != "key":
				ev.device = solo_pad   # D-799: the other pads are not player 1's
			InputMap.action_add_event(action, ev)


func get_bindings(action: StringName) -> Array:
	var list: Variant = Config.get_value("input", String(action), DEFAULT_BINDINGS[String(action)])
	return (list as Array).duplicate() if list is Array else []


## Adds a binding to an action, replacing that action's bindings of the same kind
## (keyboard vs joypad) and removing it from any other action that used it.
func set_binding(action: StringName, binding: String) -> void:
	var kind := Bindings.kind(binding)
	for a in ACTIONS:
		if a == action:
			continue
		var other := get_bindings(a)
		if binding in other:
			other.erase(binding)
			Config.set_value("input", String(a), other)
	var list := get_bindings(action).filter(func(b): return Bindings.kind(str(b)) != kind)
	list.append(binding)
	Config.set_value("input", String(action), list)
	apply_bindings()


func reset_bindings() -> void:
	for a in ACTIONS:
		Config.set_value("input", String(a), (DEFAULT_BINDINGS[String(a)] as Array).duplicate())
	apply_bindings()


func describe_bindings(action: StringName) -> String:
	var parts: PackedStringArray = []
	for b in get_bindings(action):
		parts.append(Bindings.describe(str(b)))
	return ", ".join(parts)


## Seconds the action has been held (0 if up).
func held_time(action: StringName) -> float:
	if not Input.is_action_pressed(action) or not _down_since.has(action):
		return 0.0
	return (Time.get_ticks_msec() - int(_down_since[action])) / 1000.0


## Analog gamepad input (D-252), from any connected pad. Left stick X with a
## deadzone (-1 left .. 1 right, rescaled past the deadzone); triggers 0..1.
const STICK_DEAD := 0.18
const TRIGGER_DEAD := 0.06
## D-840: the touch overlay's stick (-1..1 each way, its dead zone already
## taken out). It counts as player 1's stick.
var touch_stick := Vector2.ZERO


## D-931: steer_axis(), or with the operator's GYRO on and the stick and D-pad
## at rest, how far the pad leans to a side. For games that steer by leaning.
## `full`: what a full lean gives, where a game lets it go past the stick's 1
## (small leans stay as fine as ever).
func steer_or_lean(player: int = -1, full: float = 1.0) -> float:
	_lean_asked = Time.get_ticks_msec()
	var stick := steer_axis(player)
	if stick != 0.0 or not has_focus or not bool(Config.get_value("operator", "gyro")):
		return stick
	var who := maxi(player, 0)
	if is_down(for_player(&"flip_l", who)) or is_down(for_player(&"flip_r", who)):
		return 0.0
	for dev in hand_pads(player):
		if not Input.has_joy_motion_sensors(dev):
			continue
		if not Input.is_joy_motion_sensors_enabled(dev):
			Input.set_joy_motion_sensors_enabled(dev, true)
			continue   # (it reads from the next frame on)
		return past_full(lean_of(Input.get_joy_gravity(dev), float(Config.get_value("operator", "gyro_range"))), full)
	return 0.0


## Which way is down, as the pad feels it (Godot's own mix of its gyroscope and
## accelerometer, so it never drifts), as steering: -1 leaning left .. 1 right,
## full at `full_deg`. The pad may lie flat or stand up like a wheel.
const LEAN_DEAD := 2.5   # degrees
static func lean_of(gravity: Vector3, full_deg: float) -> float:
	if gravity.length() < 1.0:   # no reading yet
		return 0.0
	var deg := rad_to_deg(asin(clampf(gravity.normalized().x, -1.0, 1.0)))
	return signf(deg) * clampf((absf(deg) - LEAN_DEAD) / maxf(full_deg - LEAN_DEAD, 1.0), 0.0, 1.0)


static func past_full(lean: float, full: float) -> float:
	return lean * lerpf(1.0, full, absf(lean))


var _lean_asked := -100000   # when a game last asked for it (ms)
var _touchpad_down := false


## D-931: the touchpad button switches GYRO while a game that uses it plays.
func _poll_lean_switch() -> void:
	var down := false
	for dev in Input.get_connected_joypads():
		down = down or Input.is_joy_button_pressed(dev, JOY_BUTTON_TOUCHPAD) and Input.has_joy_motion_sensors(dev)
	if down and not _touchpad_down and has_focus and Time.get_ticks_msec() - _lean_asked < 300:
		var on := not bool(Config.get_value("operator", "gyro"))
		Config.set_value("operator", "gyro", on)
		Config.save()
		Audio.sfx("select" if on else "back")
		Dmd.flash(tr("DMD_GYRO_ON" if on else "DMD_GYRO_OFF"))
	_touchpad_down = down


func steer_axis(player: int = -1) -> float:
	var best := 0.0
	if player <= 0 and absf(touch_stick.x) > 0.0:   # D-840
		return touch_stick.x
	for dev in _pads_of(player):
		var v := Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)
		if absf(v) > absf(best):
			best = v
	if absf(best) < STICK_DEAD:
		return 0.0
	return signf(best) * (absf(best) - STICK_DEAD) / (1.0 - STICK_DEAD)


## D-823: a menu laid out top to bottom ignores this press: left or right
## from a gamepad on one screen (the pad has up and down for it). Keys, touch
## and a cabinet's buttons keep left and right (D-007: they may have no up).
func pad_side(action: StringName) -> bool:
	if Screens.current_layout != "single":
		return false
	if not StringName(String(action).trim_prefix("p2_")) in [&"flip_l", &"flip_r"]:
		return false
	return int(press_pad.get(action, -1)) >= 0


## D-701: up and down on a pad, its stick or its D-pad: -1 is up. An extra:
## no game needs it (D-007), and it is not one of the actions.
func lift_axis(player: int = -1) -> float:
	var best := 0.0
	if player <= 0 and absf(touch_stick.y) > 0.0:   # D-840
		return touch_stick.y
	for dev in _pads_of(player):
		var v := Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP):
			v = -1.0
		elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN):
			v = 1.0
		if absf(v) > absf(best):
			best = v
	if absf(best) < STICK_DEAD:
		return 0.0
	return signf(best) * (absf(best) - STICK_DEAD) / (1.0 - STICK_DEAD)


## D-883: a D-pad up or down is held on a pad (lift_axis gives -1 or 1 for it,
## as for a stick pushed to the end).
func lift_dpad(player: int = -1) -> bool:
	for dev in _pads_of(player):
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP) or Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN):
			return true
	return false


func trigger(right: bool, player: int = -1) -> float:
	var best := 0.0
	for dev in _pads_of(player):
		best = maxf(best, Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT if right else JOY_AXIS_TRIGGER_LEFT))
	return 0.0 if best < TRIGGER_DEAD else best


## The pads whose sticks count for a player (-1 = anyone, D-284).
func _pads_of(player: int) -> Array:
	if player < 0 or not two_player:
		return Input.get_connected_joypads()
	return [] if devices[player] < 0 else [devices[player]]


## D-930: the gamepads in a player's hands: with one player the one they last
## pressed (none while they play on keys); -1 with two players: both.
func hand_pads(player: int) -> Array:
	var pads: Array = [_hand_pad]
	if two_player:
		pads = devices if player < 0 else [devices[player]]
	elif _hand_pad < 0 and Config.cli.has("pad-first"):   # dev: with nobody pressing
		pads = Input.get_connected_joypads()
	return pads.filter(func(d): return int(d) >= 0)


## D-902: shakes a player's gamepad (-1: everyone's): `weak` and `strong` are
## its two motors, 0..1. With one player it is the pad in their hands: nothing
## shakes while they play on keys. An extra: no game may need it (D-007).
## D-930: a DualSense by USB feels it on its haptic actuators (`pan`: -1 the
## left hand .. 1 the right), any other pad on its motors.
func rumble(player: int, weak: float, strong: float, seconds: float, pan: float = 0.0) -> void:
	if not has_focus or not bool(Config.get_value("operator", "rumble")):
		return
	for dev in hand_pads(player):
		if not DualSense.haptic(int(dev), weak, strong, seconds, pan):
			Input.start_joy_vibration(int(dev), clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)


## D-796: the pad holding one of the action's pad inputs now (-1: none).
func _pad_pressing(action: StringName) -> int:
	var binds: Array = SINGLE_PAD.get(String(action).trim_prefix("p2_"), [])
	for dev in Input.get_connected_joypads():
		for b in binds:
			var t := str(b)
			if t.begins_with("joy:") and Input.is_joy_button_pressed(dev, int(t.substr(4))):
				return dev
			if t.begins_with("axis:"):
				var ax := int(t.substr(5, t.length() - 6))
				var v := Input.get_joy_axis(dev, ax)
				if (v > 0.5 and t.ends_with("+")) or (v < -0.5 and t.ends_with("-")):
					return dev
	return -1


func is_down(action: StringName) -> bool:
	return Input.is_action_pressed(action)


## Suppresses action signals until every action is released (used after mode
## switches and remap capture so the triggering press does not leak).
func mute_until_release() -> void:
	_muted = true


## Calls `callback(binding: String)` with the next physical press.
func capture_next(callback: Callable) -> void:
	_capture = callback
	_muted = true


func cancel_capture() -> void:
	_capture = Callable()


func is_capturing() -> bool:
	return _capture.is_valid()


## If the window loses keyboard focus (e.g. a Windows Sticky Keys / Filter Keys
## prompt after repeated Shift presses), key-up events never arrive and actions
## would stay "held". Release everything on focus loss (D-069).
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			has_focus = false
			for a in ACTIONS + P2_ACTIONS:
				if InputMap.has_action(a) and Input.is_action_pressed(a):
					Input.action_release(a)
			focus_changed.emit(false)
		NOTIFICATION_APPLICATION_FOCUS_IN:
			has_focus = true
			focus_changed.emit(true)


func _input(event: InputEvent) -> void:
	if not _capture.is_valid():
		return
	var b := Bindings.from_event(event)
	if b.is_empty():
		return
	var cb := _capture
	_capture = Callable()
	get_viewport().set_input_as_handled()
	cb.call(b)


func _process(_delta: float) -> void:
	_poll_lean_switch()
	var any_down := false
	for action in (ACTIONS + P2_ACTIONS) if two_player else ACTIONS:
		if Input.is_action_pressed(action):
			any_down = true
		if Input.is_action_just_pressed(action):
			_down_since[action] = Time.get_ticks_msec()
			press_pad[action] = _pad_pressing(action)   # D-796
			if action in PLAYER_ACTIONS:
				_hand_pad = press_pad[action]
			if action in PLAYER_ACTIONS and press_pad[action] >= 0:
				play_pad = press_pad[action]
			if not _muted:
				action_pressed.emit(action)
		elif Input.is_action_just_released(action):
			_down_since.erase(action)
			if not _muted:
				action_released.emit(action)
	if solo_pad >= 0 and not two_player:   # D-799: another pad's START
		for dev in Input.get_connected_joypads():
			var down := dev != solo_pad and Input.is_joy_button_pressed(dev, JOY_BUTTON_START)
			if down and not _guest_down.get(dev, false):
				guest_start.emit(dev)
			_guest_down[dev] = down
	if _muted and not any_down and not _capture.is_valid():
		_muted = false
