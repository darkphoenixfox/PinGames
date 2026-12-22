## Audio autoload: buses (Music, SFX, Callouts), volumes from the operator settings,
## a small SFX player pool, and built-in synthesized UI sounds (no asset files).
## Music is always OGG (D-023).
extends Node

const Synth = preload("res://core/util/synth.gd")
const BUSES := ["Music", "SFX", "Callouts"]
const POOL := 8

## Built-in UI sounds, 16-bit style (D-050): name -> synth spec (core/util/synth.gd).
const ECHO := [0.09, 0.32, 0.6]
const UI_SOUNDS := {
	"move": {"voices": [[{"f": [1320.0, 1320.0], "t": 0.035, "w": "pulse12", "v": 0.2}]],
		"echo": [0.06, 0.25, 0.5]},
	"select": {"voices": [[{"f": [880.0, 880.0], "t": 0.14, "w": "pulse25", "v": 0.22, "arp": [0, 7, 12], "arp_rate": 28.0}]],
		"echo": ECHO},
	"back": {"voices": [[{"f": [880.0, 440.0], "t": 0.12, "w": "pulse25", "v": 0.22}]], "echo": [0.07, 0.25, 0.5]},
	"coin": {"voices": [[{"f": [988.0, 988.0], "t": 0.07, "w": "square", "v": 0.22, "env": "hold"},
		{"f": [1319.0, 1319.0], "t": 0.45, "w": "square", "v": 0.22}]], "echo": ECHO},
	"error": {"voices": [[{"f": [140.0, 120.0], "t": 0.28, "w": "saw", "v": 0.3, "vib": [18.0, 0.6], "lp": 0.3, "env": "lin"}]]},
	"start": {"voices": [
		[{"f": [523.0, 523.0], "t": 0.07, "w": "pulse25", "v": 0.2, "env": "hold"},
		 {"f": [659.0, 659.0], "t": 0.07, "w": "pulse25", "v": 0.2, "env": "hold"},
		 {"f": [784.0, 784.0], "t": 0.07, "w": "pulse25", "v": 0.2, "env": "hold"},
		 {"f": [1047.0, 1047.0], "t": 0.4, "w": "pulse25", "v": 0.22, "vib": [6.0, 0.25]}],
		[{"f": [131.0, 131.0], "t": 0.21, "w": "triangle", "v": 0.35, "env": "hold"},
		 {"f": [262.0, 262.0], "t": 0.4, "w": "triangle", "v": 0.35}]], "echo": ECHO},
	"letter": {"voices": [[{"f": [1568.0, 1568.0], "t": 0.035, "w": "triangle", "v": 0.35}]]},
	"fanfare": {"voices": [
		[{"f": [784.0, 784.0], "t": 0.1, "w": "pulse25", "v": 0.2, "env": "hold"},
		 {"f": [784.0, 784.0], "t": 0.1, "w": "pulse25", "v": 0.2, "env": "hold"},
		 {"f": [1047.0, 1047.0], "t": 0.12, "w": "pulse25", "v": 0.2, "env": "hold"},
		 {"f": [1319.0, 1319.0], "t": 0.6, "w": "pulse25", "v": 0.22, "vib": [6.0, 0.3]}],
		[{"f": [196.0, 196.0], "t": 0.2, "w": "triangle", "v": 0.35, "env": "hold"},
		 {"f": [262.0, 262.0], "t": 0.72, "w": "triangle", "v": 0.35}]], "echo": ECHO},
}

## Shared music (D-033). Game-specific tracks live in each game module.
const MUSIC_MAIN := "res://assets/audio/music/main/legends.ogg"
## The game selection menu's song (D-308). D-403: the director's Start Menu
## (was Bogart VGM's Chillwave Nightdrive).
const MUSIC_PICKER := "res://assets/audio/music/shell/start_menu.ogg"

var _music: AudioStreamPlayer
var _music_b: AudioStreamPlayer     # the other player, for crossfades (D-226)
var _xfade_tweens: Array = []
var _music_path := ""
var _music_tween: Tween
var _pool: Array[AudioStreamPlayer] = []
var _sounds := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			var i := AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	apply_volumes()
	apply_output()
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Music"
	add_child(_music_b)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	for sound_name in UI_SOUNDS:
		_sounds[sound_name] = Synth.make(UI_SOUNDS[sound_name])


## Re-reads operator volumes (0..10) into the buses.
func apply_volumes() -> void:
	var map := {"Master": "volume_master", "Music": "volume_music", "SFX": "volume_sfx", "Callouts": "volume_sfx"}
	for bus in map:
		var idx := AudioServer.get_bus_index(bus)
		if idx == -1:
			continue
		var v := clampi(int(Config.get_value("operator", map[bus])), 0, 10)
		AudioServer.set_bus_mute(idx, v == 0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.01) / 10.0))


## D-930: the operator's sound device, while it is there.
func apply_output() -> void:
	var want := str(Config.get_value("operator", "audio_output"))
	if not want in AudioServer.get_output_device_list():
		want = "Default"
	if AudioServer.output_device != want:
		AudioServer.output_device = want


## The effects' volume (0..1), for a sound played outside the buses (D-930).
func sfx_gain() -> float:
	return clampi(int(Config.get_value("operator", "volume_master")), 0, 10) * clampi(int(Config.get_value("operator", "volume_sfx")), 0, 10) / 100.0


func sound(sound_name: String) -> AudioStream:
	return _sounds.get(sound_name)


func register_sfx(sound_name: String, stream: AudioStream) -> void:
	_sounds[sound_name] = stream


## Plays a sound effect. Returns its player, so a long sound can be cut short
## with stop_sfx() (e.g. a charge-up that is released early).
func sfx(sound_name: String) -> AudioStreamPlayer:
	var t0 := Time.get_ticks_usec()
	var p := _sfx(sound_name)
	var us := Time.get_ticks_usec() - t0
	if us > 8000:
		DebugTools.mark("slow sfx '%s' %d ms" % [sound_name, us / 1000])
	return p


func _sfx(sound_name: String) -> AudioStreamPlayer:
	var stream: AudioStream = _sounds.get(sound_name)
	if stream == null:
		push_warning("Audio: unknown sfx '%s'" % sound_name)
		return null
	for p in _pool:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = 1.0   # a caller may have changed it for its sound (D-601)
			p.volume_db = 0.0     # ... and its loudness (D-802)
			p.play()
			return p
	_pool[0].stream = stream
	_pool[0].pitch_scale = 1.0
	_pool[0].volume_db = 0.0
	_pool[0].play()
	return _pool[0]


## Stops a sound started by sfx(), if it is still that sound playing.
func stop_sfx(player: AudioStreamPlayer, sound_name: String = "") -> void:
	if player == null or not player.playing:
		return
	if not sound_name.is_empty() and player.stream != _sounds.get(sound_name):
		return  # the player was reused for another sound meanwhile
	player.stop()


## Plays a looping music track (res:// path to an .ogg), fading out whatever is
## playing. Calling it again with the same path keeps the track going, unless
## `restart` (D-307): then it starts again from the top. `loop` false (D-311):
## a jingle, played once.
func play_music(path: String, fade: float = 1.0, restart: bool = false, loop: bool = true) -> void:
	if path == _music_path and _music.playing and not restart:
		return
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("Audio: cannot load music '%s'" % path)
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	_music_path = path
	if _music_b.playing:   # cut a crossfade's outgoing song short (D-226)
		_music_b.stop()
	_fade_to(func():
		_music.stream = stream
		_music.stream_paused = false   # (D-874: the jukebox may have left it paused)
		_music.volume_db = -40.0
		_music.play()
		_tween_volume(0.0, fade), fade)


## A true crossfade (D-226): the new song starts `from` s in, rising over
## `seconds` while the current one falls away under it.
func crossfade_music(path: String, seconds: float, from: float = 0.0) -> void:
	if path == _music_path and _music.playing:
		return
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("Audio: cannot load music '%s'" % path)
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_music_path = path
	if _music_tween:
		_music_tween.kill()
	for t in _xfade_tweens:
		if (t as Tween).is_valid():
			(t as Tween).kill()
	_xfade_tweens.clear()
	var old := _music
	_music = _music_b
	_music_b = old
	_music.stream = stream
	_music.stream_paused = false
	_music.volume_db = -30.0
	_music.play(from)
	# D-227: no dip in the middle: the new song comes up fast (eased out, so
	# it's near full early), while the old one holds a moment, then eases away.
	var rise := minf(seconds, 2.5)
	var up := create_tween()
	up.tween_property(_music, "volume_db", 0.0, maxf(rise, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_xfade_tweens.append(up)
	if old.playing:
		var down := create_tween()
		down.tween_interval(minf(1.5, seconds * 0.3))
		down.tween_property(old, "volume_db", -60.0, maxf(seconds - minf(1.5, seconds * 0.3), 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		down.tween_callback(old.stop)
		_xfade_tweens.append(down)


func stop_music(fade: float = 1.0) -> void:
	_music_path = ""
	_music.stream_paused = false
	if _music_b.playing:   # a crossfade's outgoing song (D-226)
		_music_b.stop()
	_fade_to(func(): _music.stop(), fade)


## False once a song played without `loop` has run out (D-565).
func music_playing() -> bool:
	return _music.playing


## D-874: the jukebox's pause. A paused song still counts as playing.
func pause_music(on: bool) -> void:
	_music.stream_paused = on


func music_paused() -> bool:
	return _music.stream_paused


## D-874: the current song's length in seconds (0 with none).
func music_length() -> float:
	return _music.stream.get_length() if _music.stream != null and not _music_path.is_empty() else 0.0


func current_music() -> String:
	return _music_path


## Where the current song is, in seconds (D-363), to pick it up there later
## with `crossfade_music`.
func music_position() -> float:
	return _music.get_playback_position() if _music.playing or _music.stream_paused else 0.0


func _fade_to(then: Callable, fade: float) -> void:
	if _music_tween:
		_music_tween.kill()
	if not _music.playing or fade <= 0.0:
		then.call()
		return
	_music_tween = _tween_volume(-40.0, fade * 0.5)
	_music_tween.finished.connect(then)


func _tween_volume(db: float, seconds: float) -> Tween:
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", db, maxf(seconds, 0.01))
	return _music_tween
