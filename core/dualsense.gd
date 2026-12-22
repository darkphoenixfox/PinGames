## DualSense autoload (D-930): what a Sony pad can do beyond rumble: its light
## bar, adaptive triggers, speaker and haptic actuators. All extras (D-007):
## on any other pad, system or cabinet these calls do nothing, or return false
## so that the caller does it the ordinary way.
## A game asks every frame while it plays; HOLD s after the last call the pad
## goes back to normal, so menus, a pause or leaving a game need no clean-up.
## The light works on any pad Godot can light. The rest needs the native
## DualSensePad (native/dualsense/, Windows): triggers by USB or Bluetooth, the
## speaker and the haptics by USB only (the pad is a sound device there).
extends Node

const HOLD := 1.0                 # s
const LIGHT_EVERY := 0.033        # s between two light changes
const IDLE_LIGHT := Color(0.0, 0.0, 0.25)
const SPEAKER_GAIN := 1.3
const SONY := 0x054c
const MODELS := [0x0ce6, 0x0df2]  # DualSense, DualSense Edge

var _native := {}        # device -> DualSensePad (null: not one)
var _asked := {}         # device -> s of the last call for it
var _light_now := {}     # device -> [the colour shown, when it was set]
var _frames := {}        # AudioStream -> its sound as PackedVector2Array
var _has_native := false
var _log := false        # --pad-log


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_has_native = ClassDB.class_exists(&"DualSensePad")
	_log = Config.cli.has("pad-log")
	Input.joy_connection_changed.connect(func(device: int, _on: bool):
		_native.erase(device)
		_asked.erase(device)
		_light_now.erase(device))


# --- trigger effects: what a trigger feels like, as its 11 bytes ---------------------------
## Zones 0..9 are the trigger's travel, strengths 1..8.
static func released() -> PackedByteArray:
	return _effect(0x05)


## Stiff from zone `from` to the end.
static func resist(from: int, strength: int) -> PackedByteArray:
	return _zones(0x21, from, strength)


## Shakes, `hz` times a second, from zone `from` on.
static func shake(from: int, strength: int, hz: int) -> PackedByteArray:
	var b := _zones(0x26, from, strength)
	b[9] = clampi(hz, 1, 255)
	return b


static func _zones(mode: int, from: int, strength: int) -> PackedByteArray:
	var b := _effect(mode)
	var active := 0
	var force := 0
	for z in range(clampi(from, 0, 9), 10):
		active |= 1 << z
		force |= (clampi(strength, 1, 8) - 1) << (3 * z)
	b.encode_u16(1, active)
	b.encode_u32(3, force)
	return b


static func _effect(mode: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(11)
	b[0] = mode
	return b


# --- what games ask for (`player`: 0 or 1; -1 with one player) -------------------------------
func light(player: int, color: Color) -> void:
	if not _wanted("pad_light"):
		return
	for dev in CabinetInput.hand_pads(player):
		_asked[dev] = _now()
		_set_light(dev, color)
		if _pad(dev) != null:   # ready before the first sound or shake
			_wake(dev, _pad(dev))


func triggers(player: int, l2: PackedByteArray, r2: PackedByteArray) -> void:
	if not _wanted("pad_triggers"):
		return
	for dev in CabinetInput.hand_pads(player):
		var pad: RefCounted = _pad(dev)
		if pad != null:
			_wake(dev, pad)
			pad.set_triggers(l2, r2)


## Plays one of Audio's sounds on the player's pad. False: it can't (play it
## the ordinary way).
func speak(player: int, sound_name: String) -> bool:
	var gain := SPEAKER_GAIN * Audio.sfx_gain()
	var stream := Audio.sound(sound_name)
	if gain <= 0.0 or stream == null or not _wanted("pad_speaker"):
		return false
	var done := false
	for dev in CabinetInput.hand_pads(player):
		var pad: RefCounted = _pad(dev)
		if pad == null:
			continue
		_wake(dev, pad)
		if pad.has_speaker() and pad.play(_frames_of(stream), AudioServer.get_mix_rate(), gain, stream.get_instance_id()):
			done = true
	if _log:
		print("PAD speak %s: %s" % [sound_name, "speaker" if done else "main"])
	return done


## speak() on the pad, or else Audio.sfx().
func speak_or_sfx(player: int, sound_name: String) -> AudioStreamPlayer:
	return null if speak(player, sound_name) else Audio.sfx(sound_name)


func hush(player: int, sound_name: String) -> void:
	var stream := Audio.sound(sound_name)
	for dev in CabinetInput.hand_pads(player):
		if stream != null and _native.get(dev) != null:
			_native[dev].stop(stream.get_instance_id())


## A rumble on the haptic actuators (CabinetInput.rumble calls it); `pan` -1 is
## the left hand, 1 the right. False: shake the pad's motors instead.
func haptic(device: int, weak: float, strong: float, seconds: float, pan: float = 0.0) -> bool:
	var pad: RefCounted = _pad(device)
	if pad == null:
		return false
	_wake(device, pad)
	var done: bool = pad.haptic(weak, strong, seconds, pan)
	if not done:   # by Bluetooth, or its sound device is not open yet
		pad.motors_on(weak, strong, seconds)
	if _log:
		print("PAD haptic %.2f %.2f %.2f s pan %.1f: %s" % [weak, strong, seconds, pan, "actuators" if done else "motors"])
	return done


## Decodes a sound ahead of time, so its first speak() costs nothing.
func prepare(sound_name: String) -> void:
	if _has_native and Audio.sound(sound_name) != null:
		_frames_of(Audio.sound(sound_name))


# --- the pads -----------------------------------------------------------------------------
func _process(_delta: float) -> void:
	for dev in _asked.keys():
		if _now() - float(_asked[dev]) > HOLD or not CabinetInput.has_focus:
			_asked.erase(dev)
			if _native.get(dev) != null:
				_native[dev].set_triggers(released(), released())
				_native[dev].set_active(false)
			if _light_now.has(dev):
				Input.set_joy_light(dev, IDLE_LIGHT)
				_light_now.erase(dev)


func _wanted(setting: String) -> bool:
	return CabinetInput.has_focus and bool(Config.get_value("operator", setting))


func _wake(dev: int, pad: RefCounted) -> void:
	_asked[dev] = _now()
	pad.set_active(true)


func _set_light(dev: int, color: Color) -> void:
	if not Input.has_joy_light(dev):
		return
	var was: Array = _light_now.get(dev, [Color.TRANSPARENT, -1.0])
	if _now() - float(was[1]) < LIGHT_EVERY or (was[0] as Color).is_equal_approx(color):
		return
	_light_now[dev] = [color, _now()]
	Input.set_joy_light(dev, color)
	if _log:
		print("PAD light %s" % color.to_html(false))


func _pad(dev: int) -> RefCounted:
	if not _has_native or dev < 0 or not CabinetInput.has_focus:
		return null
	if not _native.has(dev):
		var info := Input.get_joy_info(dev)
		var serial := str(info.get("serial_number", ""))
		_native[dev] = null
		if int(str(info.get("vendor_id", "0"))) == SONY and int(str(info.get("product_id", "0"))) in MODELS and not serial.is_empty():
			var pad: RefCounted = ClassDB.instantiate(&"DualSensePad")
			pad.open(serial)
			_native[dev] = pad
	return _native[dev]


func _frames_of(stream: AudioStream) -> PackedVector2Array:
	if not _frames.has(stream):
		var playback := stream.instantiate_playback()
		playback.start(0.0)
		_frames[stream] = playback.mix_audio(1.0, int(stream.get_length() * AudioServer.get_mix_rate()))
	return _frames[stream]


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
