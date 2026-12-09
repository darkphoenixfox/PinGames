## D-824: HOW TO PLAY: a short, non-interactive demo at the start of a game.
## The game plays itself (the game drives its own sim from each step's
## `tick`); this node shows the words, in the game's font, and the real
## buttons or keys for this layout and device (core/controls.gd), lit while
## the demo "presses" them (`press`). Holding any button or key for
## SKIP_HOLD seconds skips it; `finished(skipped)` fires either way.
##
## Use (a game's own UI holder, full rect):
##   var t := Tutorial.new()
##   t.font_style = TITLE_FONT
##   t.steps = [{"text": "TUT_TB_MOVE", "inputs": ["steer"], "time": 5.0,
##               "enter": func(): ..., "tick": func(t, delta): ...}, ...]
##   t.finished.connect(_on_tutorial_done)
##   add_to_play(t); t.begin()
## A step: "text" a key (or an Array of keys, one line each), "inputs" the
## buttons to show (a token, or an Array of tokens meaning "together", shown
## joined by +), "time" in seconds, "enter" / "tick" optional Callables, and
## optional "y" (where its words sit, 0 top .. 1 bottom of this node).
## D-851: also optional "icons" (pictures in a row under the words: each a
## Texture2D, or a Callable that returns a Control, e.g. a piece of the game's
## own HUD) and "figure" (a Callable that returns a Control shown under the
## words, e.g. the HUD with its parts named).
extends Control

const UI = preload("res://core/ui/ui.gd")
const Controls = preload("res://core/controls.gd")
const Prompt = preload("res://core/ui/control_prompt.gd")

signal finished(skipped: bool)

const SKIP_HOLD := 1.5   # D-873 (D-830: 2; D-824: 3)
const SKIP_Y := 0.25     # D-843: the skip prompt's top, of the screen's height


## D-825: whether a game should play its HOW TO PLAY: on unless the operator
## turned the tutorials off, or a dev run asked for none (`--no-tutorial`).
static func enabled() -> bool:
	if Config.cli.has("no-tutorial"):
		return false
	return bool(Config.get_value("operator", "tutorials", true))

var steps: Array = []
var font_style := "metal"
var text_px := 40.0          # the words' size (base px); pixel fonts snap to whole multiples
var head_px := 56.0          # HOW TO PLAY
var prompt_px := 76.0        # the buttons' height
var caption_y := 0.62        # default place of the words, 0 top .. 1 bottom
var caption_width := 0.92    # of this node's width
var skip_px := 24            # HOLD (accept) TO SKIP; the button is twice as tall
var skip_in_box := false     # D-870: the skip prompt inside this node (the game's area), under the dots
var device := ""             # "" = Controls.device()

var index := -1
var step_t := 0.0
var running := false
var _hold := 0.0
var _armed := false          # the press that started the game must be let go first
var _caption: VBoxContainer
var _words: VBoxContainer
var _prompts: HBoxContainer
var _extras: VBoxContainer
var _prompt_nodes := {}      # token -> [ControlPrompt]
var _skip_fill: ColorRect
var _skip_bar: Control
var _dots: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if device.is_empty():
		device = Controls.device()
	_build()


func _build() -> void:
	var head := _label(tr("TUT_HOW_TO_PLAY"), head_px)
	head.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	head.grow_horizontal = Control.GROW_DIRECTION_BOTH
	head.position.y = size.y * 0.035
	head.name = "Head"
	add_child(head)
	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 14)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dots)
	# The words and buttons of the step, on a dark see-through panel.
	_caption = VBoxContainer.new()
	_caption.alignment = BoxContainer.ALIGNMENT_CENTER
	_caption.add_theme_constant_override("separation", 18)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.07, 0.72)
	sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.name = "Caption"
	panel.add_child(_caption)
	add_child(panel)
	_words = VBoxContainer.new()
	_words.add_theme_constant_override("separation", 6)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_child(_words)
	_extras = VBoxContainer.new()   # D-851: the step's figure and icons
	_extras.alignment = BoxContainer.ALIGNMENT_CENTER
	_extras.add_theme_constant_override("separation", 14)
	_extras.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_child(_extras)
	_prompts = HBoxContainer.new()
	_prompts.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompts.add_theme_constant_override("separation", 22)
	_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_child(_prompts)
	# HOLD (accept) TO SKIP, with a bar that fills while anything is held.
	var skip := HBoxContainer.new()
	skip.alignment = BoxContainer.ALIGNMENT_CENTER
	skip.add_theme_constant_override("separation", 14)
	skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# On a dark backing of its own: grey on a grey road could not be read.
	var skip_panel := PanelContainer.new()
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.02, 0.03, 0.07, 0.6)
	ssb.set_corner_radius_all(int(skip_px * 0.6))
	ssb.content_margin_left = skip_px * 0.8
	ssb.content_margin_right = skip_px * 0.8
	ssb.content_margin_top = skip_px * 0.25
	ssb.content_margin_bottom = skip_px * 0.25
	skip_panel.add_theme_stylebox_override("panel", ssb)
	skip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_panel.name = "Skip"
	# D-830: in the screen's bottom right corner (not the game's area, which
	# may be moved or scaled), and only while a key or button is held.
	skip_panel.top_level = not skip_in_box
	skip_panel.modulate.a = 0.0
	skip_panel.add_child(skip)
	skip.add_child(UI.label(tr("TUT_HOLD"), skip_px, UI.WHITE))
	skip.add_child(Prompt.make("launch", skip_px * 1.85, device))
	skip.add_child(UI.label(tr("TUT_TO_SKIP"), skip_px, UI.WHITE))
	_skip_bar = Control.new()
	_skip_bar.custom_minimum_size = Vector2(maxf(110.0, skip_px * 4.4), 12)
	_skip_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.15)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skip_bar.add_child(back)
	_skip_fill = ColorRect.new()
	_skip_fill.color = UI.YELLOW
	_skip_fill.size = Vector2(0, 12)
	_skip_bar.add_child(_skip_fill)
	skip.add_child(_skip_bar)
	add_child(skip_panel)
	resized.connect(_place)
	_place()


func _place() -> void:
	var head := get_node_or_null("Head") as Control
	if head:
		head.position = Vector2((size.x - head.size.x) * 0.5, size.y * 0.035)
	_dots.position = Vector2((size.x - _dots.size.x) * 0.5, size.y * 0.035 + head_px * 1.35)
	var panel := get_node("Caption") as Control
	var w := size.x * caption_width
	panel.custom_minimum_size.x = w
	for l in _words.get_children():
		(l as Label).custom_minimum_size.x = w - 56
	panel.size = Vector2(w, 0)
	panel.reset_size()
	var y := caption_y
	if index >= 0 and index < steps.size():
		y = float((steps[index] as Dictionary).get("y", caption_y))
	panel.position = Vector2((size.x - panel.size.x) * 0.5, clampf(size.y * y - panel.size.y * 0.5, 0.0, size.y - panel.size.y))
	_place_skip()


## D-843: the skip prompt at the right edge of the screen, a quarter of the
## way down (this viewport: the TABLE, which is the whole window on one
## screen). The bottom right corner (D-830) is where the touch buttons are.
func _place_skip() -> void:
	var skip := get_node("Skip") as Control
	skip.reset_size()
	if skip_in_box:   # D-870: in the middle, under HOW TO PLAY's dots, at the screen's pixels (as it was in the corner)
		var k := 1.0 / maxf(get_global_transform_with_canvas().get_scale().y, 0.001)
		k = minf(k, size.x * 0.96 / maxf(skip.size.x, 1.0))   # (never wider than the game's area)
		skip.scale = Vector2(k, k)
		skip.position = Vector2((size.x - skip.size.x * k) * 0.5, size.y * 0.035 + head_px * 1.35 + 44.0)
		return
	var vp := get_viewport_rect().size
	var m := vp.y * 0.03
	# D-838: left of the BACKGLASS and DMD when they stand on the right (Tilt
	# Breaker on one screen, D-806), not under them.
	var right := vp.x * clampf(Screens.panels_x, 0.0, 1.0)
	var at := Vector2(right - skip.size.x - m, vp.y * SKIP_Y)
	# Not under a BACKGLASS panel that stands at the right edge: above it.
	var panel := Rect2(Screens.right_panel.position * vp, Screens.right_panel.size * vp)
	if panel.has_area() and Rect2(at, skip.size).grow(m * 0.5).intersects(panel):
		at.y = maxf(m, panel.position.y - skip.size.y - m)
	skip.position = at


func begin(from: int = 0) -> void:
	running = true
	_armed = not Input.is_anything_pressed()
	for c in _dots.get_children():
		c.queue_free()
	for i in steps.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(14, 14)
		d.color = UI.GREY
		_dots.add_child(d)
	_go(clampi(from, 0, maxi(steps.size() - 1, 0)))   # `from`: dev runs start at a later step


func _go(i: int) -> void:
	if i >= steps.size():
		_end(false)
		return
	index = i
	step_t = 0.0
	var st: Dictionary = steps[i]
	for c in _words.get_children():
		_words.remove_child(c)   # out now, so the panel is sized without it
		c.queue_free()
	var keys: Array = st.text if st.get("text") is Array else [st.get("text", "")]
	for k in keys:
		var l := _label(tr(str(k)), text_px)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_words.add_child(l)
	for c in _extras.get_children():
		_extras.remove_child(c)
		c.queue_free()
	var figure: Variant = st.get("figure")
	if figure is Callable and (figure as Callable).is_valid():
		var fig: Control = (figure as Callable).call()
		fig.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_extras.add_child(fig)
	var icons: Array = st.get("icons", [])
	if not icons.is_empty():
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 26)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for ic in icons:
			if ic is Callable:
				var made: Control = (ic as Callable).call()
				made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(made)
			elif ic is Texture2D:
				var pic := TextureRect.new()
				pic.texture = ic
				pic.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
				pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				pic.custom_minimum_size.y = prompt_px
				pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(pic)
		_extras.add_child(row)
	_extras.visible = _extras.get_child_count() > 0
	for c in _prompts.get_children():
		_prompts.remove_child(c)
		c.queue_free()
	_prompt_nodes.clear()
	var first := true
	for group in st.get("inputs", []):
		var tokens: Array = group if group is Array else [group]
		if not first:
			_prompts.add_child(UI.label("/", roundi(text_px * 1.5), UI.WHITE))   # PinPixel: the title fonts may lack it
		first = false
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 10)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		for j in tokens.size():
			if j > 0:
				box.add_child(UI.label("+", roundi(text_px), UI.WHITE))
			var p := Prompt.make(str(tokens[j]), prompt_px, device)
			box.add_child(p)
			var list: Array = _prompt_nodes.get(str(tokens[j]), [])
			list.append(p)
			_prompt_nodes[str(tokens[j])] = list
		_prompts.add_child(box)
	_prompts.visible = _prompts.get_child_count() > 0
	for j in _dots.get_child_count():
		(_dots.get_child(j) as ColorRect).color = UI.YELLOW if j == i else (UI.WHITE if j < i else UI.GREY)
	var enter: Variant = st.get("enter")
	if enter is Callable and (enter as Callable).is_valid():
		(enter as Callable).call()
	_place.call_deferred()


## Lights a shown button (the demo pressing it). Tokens as in the step's inputs.
func press(token: String, on: bool) -> void:
	for p in _prompt_nodes.get(token, []):
		if is_instance_valid(p):
			p.pressed = on


## The time spent in the current step.
func t() -> float:
	return step_t


func _process(delta: float) -> void:
	if not running:
		return
	if _ending:
		# D-834: the demo plays on under the fade to black.
		step_t += delta
		var cur: Dictionary = steps[index]
		var tk: Variant = cur.get("tick")
		if tk is Callable and (tk as Callable).is_valid():
			(tk as Callable).call(step_t, delta)
		return
	# Skip: any button or key held SKIP_HOLD seconds (after letting go of the
	# one that started the game).
	var held := Input.is_anything_pressed()
	if not held:
		_armed = true
	if held and _armed:
		_hold += delta
	else:
		_hold = 0.0
	_skip_fill.size.x = _skip_bar.size.x * clampf(_hold / SKIP_HOLD, 0.0, 1.0)
	# D-830: shown while anything is held, fading out after it is let go.
	var skip := get_node("Skip") as Control
	skip.modulate.a = move_toward(skip.modulate.a, 1.0 if held else 0.0, delta * (8.0 if held else 2.5))
	if Config.cli.has("tut-show-skip"):   # dev: shown without a press (screenshots)
		skip.modulate.a = 1.0
	if skip.modulate.a > 0.0:
		_place_skip()
	if _hold >= SKIP_HOLD:
		_end(true)
		return
	step_t += delta
	var st: Dictionary = steps[index]
	var tick: Variant = st.get("tick")
	if tick is Callable and (tick as Callable).is_valid():
		(tick as Callable).call(step_t, delta)
	if not running:
		return
	if step_t >= float(st.get("time", 4.0)):
		_go(index + 1)


## D-834: the end (or a skip) fades the game to black; the game is set up
## for play behind it (`finished`), then the black fades away into it, so the
## player sees the tutorial is over.
const FADE_OUT := 0.45
const FADE_IN := 0.6
var _ending := false


func _end(skipped: bool) -> void:
	if not running or _ending:
		return
	_ending = true
	CabinetInput.mute_until_release()   # the held button must not reach the game
	var skip := get_node("Skip") as Control
	skip.create_tween().tween_property(skip, "modulate:a", 0.0, 0.2)
	# On the viewport, not in this node: it outlives the tutorial, and covers
	# the whole screen whatever area the game gave the tutorial.
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.modulate.a = 0.0
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.size = get_viewport_rect().size
	var layer := CanvasLayer.new()   # over every layer of the game's HUD
	layer.layer = 90
	layer.name = "TutorialFade"
	layer.add_child(black)
	get_viewport().add_child(layer)
	var tw := black.create_tween()
	tw.tween_property(black, "modulate:a", 1.0, FADE_OUT)
	tw.tween_callback(func():
		running = false
		finished.emit(skipped)
		queue_free())
	tw.tween_property(black, "modulate:a", 0.0, FADE_IN)
	tw.tween_callback(layer.queue_free)


func _label(text: String, px: float) -> Label:
	var l := UI.styled_label(text, font_style, 1)
	var f := l.get_theme_font("font")
	var unit := float(l.get_theme_font_size("font_size"))
	if f != null and f.has_meta("smooth"):
		l.add_theme_font_size_override("font_size", roundi(px))
	else:
		l.add_theme_font_size_override("font_size", int(unit * maxf(1.0, roundf(px / maxf(unit, 1.0)))))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
