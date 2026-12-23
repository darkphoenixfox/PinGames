## Turbo Run's simulated car engine (D-932): the native EngineSound stream
## (native/enginesound/, Firing Order's simulation), driven by the race. Where
## it isn't built (web, Android, macOS) `make` returns null and the synthesised
## loops play instead (D-116).
extends AudioStreamPlayer

## Which of EngineSound.engine_names() each car has.
const CAR_ENGINES := [7, 2, 3]     # easy: turbo straight-six; normal: flat-plane V8; hard: V10
const POLICE_ENGINE := 0           # muscle V8
const H_TOP := 0.8                 # H's share of the rev range: top speed cruises (D-499)
const NITRO_LIFT := 0.1
const SHIFT_CUT := 0.09            # s without spark at a gear change

var _sound: AudioStream
var _engine := -1


static func available() -> bool:
	return ClassDB.class_exists(&"EngineSound")


## Levels every engine the race can use now, so none hitches when first heard.
static func make(extra := -1) -> AudioStreamPlayer:
	if not available():
		return null
	for i in CAR_ENGINES + [POLICE_ENGINE, extra]:
		if i >= 0:
			(ClassDB.instantiate(&"EngineSound") as AudioStream).call(&"set_engine", i)
	return load("res://games/racer/engine_voice.gd").new()


static func engine_for(car: int, police: bool) -> int:
	return POLICE_ENGINE if police else int(CAR_ENGINES[clampi(car, 0, CAR_ENGINES.size() - 1)])


## The race's tachometer (0..1) as the engine's revs.
static func revs(tacho: float, high: bool, boost: bool, idle: float, redline: float) -> float:
	var t := tacho * (H_TOP if high else 1.0) + (NITRO_LIFT if boost else 0.0)
	return lerpf(idle, redline, clampf(t, 0.0, 1.0))


## Every frame. A playing voice keeps its engine, so a new car starts it again.
func drive(engine: int, tacho: float, high: bool, boost: bool, throttle: float, limiter: bool) -> void:
	if engine != _engine:
		_engine = engine
		stop()
		_sound = ClassDB.instantiate(&"EngineSound")
		_sound.call(&"set_engine", engine)
		stream = _sound
		play()
	_sound.call(&"drive", revs(tacho, high, boost, _sound.call(&"get_idle"), _sound.call(&"get_redline")), throttle)
	_sound.call(&"set_limiter", limiter)


func shift_cut() -> void:
	if _sound != null:
		_sound.call(&"cut", SHIFT_CUT)
