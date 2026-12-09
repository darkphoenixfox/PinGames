## D-875: the jukebox's visualizer: the music's spectrum as bars across the
## screen, mirrored about the middle, in the playing game's colour. It reads
## a spectrum analyser it puts on the Music bus (and takes off again).
## D-877: it paints the background too: dark, its colour drifting round the
## hues and swelling with the bass, leaning to the playing game's colour.
extends Control

const BANDS := 48
const FREQ := Vector2(40.0, 14000.0)   # the lowest and highest, spaced as the ear hears them
const DB_FLOOR := 62.0                 # dB under full scale that reads as nothing
const RISE := 18.0                     # how fast a bar follows the music up ...
const FALL := 3.2                      # ... and down
const PEAK_FALL := 0.35                # the caps' fall, of the height a second

var color := Color(1.0, 0.82, 0.24)
var _bass := 0.0               # D-877: the low bands, smoothed
var _level := 0.0              # all of them
var _hue := 0.0
var _levels := PackedFloat32Array()
var _peaks := PackedFloat32Array()
var _bus := -1
var _fx: AudioEffectSpectrumAnalyzer
var _analyzer: AudioEffectSpectrumAnalyzerInstance


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_levels.resize(BANDS)
	_peaks.resize(BANDS)
	_bus = AudioServer.get_bus_index("Music")
	if _bus < 0:
		return
	_fx = AudioEffectSpectrumAnalyzer.new()
	_fx.buffer_length = 0.1
	_fx.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_2048
	AudioServer.add_bus_effect(_bus, _fx)
	_analyzer = AudioServer.get_bus_effect_instance(_bus, AudioServer.get_bus_effect_count(_bus) - 1) as AudioEffectSpectrumAnalyzerInstance


func _exit_tree() -> void:
	if _bus < 0 or _fx == null:
		return
	for i in AudioServer.get_bus_effect_count(_bus):
		if AudioServer.get_bus_effect(_bus, i) == _fx:
			AudioServer.remove_bus_effect(_bus, i)
			break


func _process(delta: float) -> void:
	var span := FREQ.y / FREQ.x
	for i in BANDS:
		var want := 0.0
		if _analyzer != null:
			var f0 := FREQ.x * pow(span, float(i) / BANDS)
			var f1 := FREQ.x * pow(span, float(i + 1) / BANDS)
			var m := _analyzer.get_magnitude_for_frequency_range(f0, f1).length()
			want = clampf((linear_to_db(maxf(m, 0.000001)) + DB_FLOOR) / DB_FLOOR, 0.0, 1.0)
		var l := _levels[i]
		l = lerpf(l, want, minf(1.0, delta * (RISE if want > l else FALL)))
		_levels[i] = l
		_peaks[i] = maxf(l, _peaks[i] - PEAK_FALL * delta)
	var bass := 0.0
	var all := 0.0
	for i in BANDS:
		all += _levels[i]
		if i < BANDS / 6:
			bass += _levels[i]
	bass /= float(BANDS / 6)
	all /= float(BANDS)
	_bass = lerpf(_bass, bass, minf(1.0, delta * (10.0 if bass > _bass else 2.5)))
	_level = lerpf(_level, all, minf(1.0, delta * 3.0))
	_hue = fmod(_hue + delta * (0.012 + 0.06 * _level), 1.0)   # it turns faster when the music is loud
	queue_redraw()


func _draw() -> void:
	# D-877: the background: dark at the top and bottom, coloured through the middle.
	var drift := Color.from_hsv(_hue, 0.8, 1.0)
	var mid_c := drift.lerp(color, 0.45) * (0.07 + 0.32 * _bass + 0.1 * _level)
	mid_c.a = 1.0
	var edge_c := drift.lerp(color, 0.45) * (0.025 + 0.06 * _level)
	edge_c.a = 1.0
	var h2 := size.y * 0.5
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, h2), Vector2(0, h2)]),
		PackedColorArray([edge_c, edge_c, mid_c, mid_c]))
	draw_polygon(PackedVector2Array([Vector2(0, h2), Vector2(size.x, h2), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([mid_c, mid_c, edge_c, edge_c]))
	var w := size.x / BANDS
	var mid := size.y * 0.5
	var tall := size.y * 0.42
	for i in BANDS:
		var h := maxf(2.0, _levels[i] * tall)
		var x := i * w + w * 0.15
		var bw := w * 0.7
		var c := color.lerp(Color.WHITE, _levels[i] * 0.35)
		c.a = 0.2 + 0.35 * _levels[i]
		draw_rect(Rect2(x, mid - h, bw, h), c)          # up
		c.a *= 0.45
		draw_rect(Rect2(x, mid, bw, h * 0.7), c)        # its reflection, down
		var cap := color.lerp(Color.WHITE, 0.6)
		cap.a = 0.55
		draw_rect(Rect2(x, mid - maxf(4.0, _peaks[i] * tall) - 6.0, bw, 4.0), cap)
