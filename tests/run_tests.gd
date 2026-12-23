## Headless smoke tests. Run: scripts/test.ps1  (or scripts/test.sh)
## Loads pure helpers from core/util (autoloads are also present but not relied on).
extends SceneTree

const CliUtil = preload("res://core/util/cli.gd")
const Bindings = preload("res://core/util/bindings.gd")
const CsvI18n = preload("res://core/util/csv_i18n.gd")
const ScoreTable = preload("res://core/util/score_table.gd")
const Synth = preload("res://core/util/synth.gd")
const DotFont = preload("res://core/dmd/dot_font.gd")
const ConfigScript = preload("res://core/config.gd")

var _failures := 0
var _checks := 0


func _initialize() -> void:
	test_cli()
	test_config_coerce()
	test_bindings()
	test_touch_pad()
	test_score_table()
	test_synth()
	test_dot_font()
	test_translation_keys()
	test_all_scripts_compile()
	test_system_checks()
	test_jukebox()
	test_ball_physics()
	test_breakout_sim()
	test_racer_sim()
	test_racer_time_of_day()
	test_racer_hd_assets()
	test_racer_first_nitro()
	test_racer_rush()
	test_racer_chain()
	test_racer_rivals()
	test_racer_police_rams()
	test_racer_police_backup()
	test_racer_roadblock()
	test_shmup_sim()
	test_shmup_guns()
	test_shmup_scoring()
	test_shmup_d789()
	test_shmup_beam_turns()
	test_shmup_shared_view()
	test_shmup_field()
	test_shmup_two()
	test_shmup_bomb_wipe()
	test_well_sim()
	test_music_files()
	test_setup_wizard()
	test_window_places()
	test_exported_translation()
	test_export_includes_data()
	test_racer_hd_dash()
	test_racer_split_scanlines()
	test_racer_looks()
	test_dualsense()
	test_engine_sound()
	test_transmission()
	print("\n%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + what)


func test_cli() -> void:
	var c := CliUtil.parse(PackedStringArray(["--layout=3screen", "--game=breakout", "--smoke", "junk", "--display.render_scale=1.5"]))
	check(c.get("layout") == "3screen", "cli layout")
	# D-794: no flags = the single-screen gamepad version; --cabinet = the cabinet's screens.
	var cfg = ConfigScript.new()
	cfg._file.clear()   # not the real saved settings
	for k in ["display.layout", "layout", "cabinet", "display.cabinet", "single-preview", "web-preview"]:
		cfg.cli.erase(k)
	check(cfg.layout() == "single", "no flags: single screen")
	cfg.cli["display.cabinet"] = "true"
	check(cfg.layout() in ConfigScript.CABINET_LAYOUTS, "--cabinet: a cabinet layout (%s)" % cfg.layout())
	cfg.cli["display.layout"] = "windowed"
	check(cfg.layout() == "windowed", "--cabinet --layout=windowed")
	cfg.free()
	# D-795: the mode is a setting; --cabinet=false overrides a saved cabinet.
	var cfg2 = ConfigScript.new()
	cfg2._file.clear()
	for k in ["display.layout", "layout", "display.cabinet", "single-preview", "web-preview"]:
		cfg2.cli.erase(k)
	cfg2._file.set_value("display", "cabinet", true)
	cfg2._file.set_value("display", "layout", "2screen")
	check(cfg2.layout() == "2screen", "saved cabinet mode uses the saved cabinet layout")
	cfg2.cli["display.cabinet"] = "false"
	check(cfg2.layout() == "single", "--cabinet=false: one screen")
	cfg2.free()
	check(load("res://core/cabinet_input.gd").DEFAULT_BINDINGS["gas"] == ["key:Up"], "the accelerator key is Up")
	check(load("res://core/cabinet_input.gd").DEFAULT_BINDINGS["fire"] == ["key:X", "joy:2"]
		and load("res://core/cabinet_input.gd").SINGLE_PAD["fire"] == ["joy:2"], "Redline Zero's fire button is Square / X (D-844)")
	check(c.get("game") == "breakout", "cli game")
	check(c.get("smoke") == true, "cli flag")
	check(c.get("display.render_scale") == "1.5", "cli dotted override")
	check(not c.has("junk"), "cli ignores positional")


func test_config_coerce() -> void:
	check(ConfigScript.coerce("false", true) == false, "coerce bool false")
	check(ConfigScript.coerce("on", false) == true, "coerce bool on")
	check(ConfigScript.coerce("42", 1) == 42, "coerce int")
	check(ConfigScript.coerce("auto", "x") == "auto", "coerce string passthrough")


func test_bindings() -> void:
	var k := Bindings.to_event("key:Shift@left") as InputEventKey
	check(k != null and k.physical_keycode == KEY_SHIFT and k.location == KEY_LOCATION_LEFT, "binding left shift")
	var e := Bindings.to_event("key:Space") as InputEventKey
	check(e != null and e.physical_keycode == KEY_SPACE, "binding space")
	var j := Bindings.to_event("joy:9") as InputEventJoypadButton
	check(j != null and j.button_index == 9, "binding joy button")
	var a := Bindings.to_event("axis:5+") as InputEventJoypadMotion
	check(a != null and a.axis == 5 and a.axis_value > 0.0, "binding axis")
	check(Bindings.to_event("key:NotAKey") == null, "binding rejects bad key")
	check(Bindings.to_event("nonsense") == null, "binding rejects bad format")
	var defaults: Dictionary = load("res://core/cabinet_input.gd").DEFAULT_BINDINGS
	for action in defaults:
		for b in defaults[action]:
			var ev := Bindings.to_event(b)
			check(ev != null, "default binding parses: %s %s" % [action, b])
			# Round trip: captured event -> same binding string.
			if ev is InputEventKey:
				(ev as InputEventKey).pressed = true
			elif ev is InputEventJoypadButton:
				(ev as InputEventJoypadButton).pressed = true
			check(Bindings.from_event(ev) == b, "binding round trip %s -> %s" % [b, Bindings.from_event(ev)])
	# D-560: one pad layout for every screen layout.
	var single_pad: Dictionary = load("res://core/cabinet_input.gd").SINGLE_PAD
	for action in defaults:
		var pad: Array = (defaults[action] as Array).filter(func(x): return Bindings.kind(str(x)) == "joy")
		check(pad == single_pad.get(action, []), "the single-screen pad is the default pad: %s" % action)
	check(Bindings.kind("axis:4+") == "joy" and Bindings.kind("key:A") == "key", "binding kind")
	check(Bindings.describe("key:Shift@left") == "L SHIFT", "binding describe")
	var weak := InputEventJoypadMotion.new()
	weak.axis = 4
	weak.axis_value = 0.2
	check(Bindings.from_event(weak) == "", "small axis movement ignored")


## D-840: the touch overlay's virtual gamepad: the sliding stick and the buttons.
func test_touch_pad() -> void:
	var ci := root.get_node_or_null("CabinetInput")
	if ci == null:
		return
	var pad: Control = load("res://core/ui/touch_pad.gd").new()
	pad.size = Vector2(1170, 540)
	pad._place()
	var got := {}
	pad.changed.connect(func(a, on): got[a] = on)
	var touch := func(i: int, p: Vector2, down: bool):
		var t := InputEventScreenTouch.new()
		t.index = i
		t.position = p
		t.pressed = down
		pad.handle(t)
	var drag := func(i: int, p: Vector2):
		var d := InputEventScreenDrag.new()
		d.index = i
		d.position = p
		pad.handle(d)
	var r: float = pad._r
	var at := Vector2(200, 400)
	touch.call(0, at, true)
	check(ci.touch_stick == Vector2.ZERO, "touch pad: the stick starts under the finger, centred")
	drag.call(0, at + Vector2(r * 0.35, 0))   # D-880: full is 0.8 of the rim
	check(ci.touch_stick.x > 0.3 and ci.touch_stick.x < 0.6 and absf(ci.touch_stick.y) < 0.01, "touch pad: half a throw is part of the axis")
	check(got.get(&"flip_r", false) == false, "touch pad: under half way no RIGHT")
	drag.call(0, at + Vector2(r * 3.0, -r * 0.2))
	check(ci.touch_stick.x > 0.95 and got.get(&"flip_r", false), "touch pad: a full push is RIGHT")
	check(ci.steer_axis() > 0.95, "touch pad: the stick steers like a pad's")
	check(pad._base.x > at.x + r, "touch pad: sliding past the rim drags the base along")
	drag.call(0, pad._base + Vector2(0, -r))
	check(got.get(&"up", false) and not got.get(&"flip_r", true) and ci.lift_axis() < -0.95, "touch pad: up, and RIGHT let go")
	touch.call(0, Vector2.ZERO, false)
	check(ci.touch_stick == Vector2.ZERO and not got.get(&"up", true), "touch pad: let go, everything is released")
	touch.call(1, pad._btn[&"launch"].c, true)
	check(got.get(&"launch", false), "touch pad: A is LAUNCH")
	drag.call(1, pad._btn[&"back"].c)
	check(not got.get(&"launch", true) and got.get(&"back", false), "touch pad: sliding from A to B")
	touch.call(1, Vector2.ZERO, false)
	touch.call(2, (pad._btn[&"exit"].rect as Rect2).get_center(), true)
	touch.call(3, (pad._btn[&"start"].rect as Rect2).get_center(), true)
	check(got.get(&"exit", false) and got.get(&"start", false) and not got.get(&"back", true), "touch pad: BACK is EXIT, START is START")
	pad.reset()
	check(not got.get(&"exit", true) and not got.get(&"start", true), "touch pad: reset lets go")
	var e: Rect2 = pad._btn[&"exit"].rect
	var st: Rect2 = pad._btn[&"start"].rect
	check(e.position.x < 100.0 and st.end.x > 1070.0 and absf(e.get_center().y - 270.0) < 2.0 		and absf(st.get_center().y - 270.0) < 2.0, "touch pad: BACK and START at the middle of the left and right edges (D-841)")
	pad.free()


func test_score_table() -> void:
	var t := ScoreTable.defaults(10)
	check(t.size() == 10 and int(t[0][1]) > int(t[9][1]), "defaults sorted")
	check(not ScoreTable.qualifies(t, 1, 10), "low score does not qualify")
	check(ScoreTable.insert(t, "ZZZ", 999999, 10) == 0 and t[0][0] == "ZZZ" and t.size() == 10, "insert top")
	check(ScoreTable.insert(t, "MID", 27500, 10) >= 1, "insert middle")
	check(ScoreTable.insert(t, "LOW", 1, 10) == -1, "reject low")
	check(ScoreTable.format_score(1234567) == "1,234,567" and ScoreTable.format_score(999) == "999", "format score")


func test_synth() -> void:
	var s := Synth.make([[440.0, 440.0, 0.1], [880.0, 220.0, 0.05, "noise"]])
	check(s.data.size() == (int(0.1 * Synth.RATE) + int(0.05 * Synth.RATE)) * 2, "synth length")
	# D-278: sounds made on worker threads are the ones make() then returns.
	var spec := [[330.0, 660.0, 0.08, "square"]]
	var job: Variant = Synth.begin_many([spec, spec])
	if job != null:
		check((job["todo"] as Array).size() == 1, "synth batch skips duplicates")
		Synth.finish_many(job)
		check(Synth.many_done(job), "synth batch done")
	var made := Synth.make(spec)
	check(made.data.size() == int(0.08 * Synth.RATE) * 2, "synth batch length")
	check(Synth.make(spec) == made, "synth cached")
	check(Synth.begin_many([spec]) == null, "synth batch: nothing left to make")


func test_dot_font() -> void:
	check(DotFont.measure("AB", 1) == 11 and DotFont.measure("AB", 2) == 22, "dot font measure")
	for ch in DotFont.GLYPHS:
		var rows: PackedStringArray = DotFont.GLYPHS[ch].split(" ")
		var ok := rows.size() == DotFont.H
		for r in rows:
			ok = ok and r.length() == DotFont.W
		check(ok, "glyph shape '%s'" % ch)


## Every translation key used in code must exist in the English column:
## tr("KEY") calls and any ALL_CAPS_WITH_UNDERSCORE string literal (menu keys etc.).
func test_translation_keys() -> void:
	var data := CsvI18n.parse_file("res://core/locale/strings.csv")
	check(data.has("en"), "strings.csv has en column")
	var en: Dictionary = data.get("en", {})
	var key_re := RegEx.create_from_string("\"([A-Z][A-Z0-9]*_[A-Z0-9_]+)\"")
	var used := {}
	for path in _gd_files("res://"):
		if path.begins_with("res://tests/"):
			continue
		var src := FileAccess.get_file_as_string(path)
		for m in key_re.search_all(src):
			used[m.get_string(1)] = path
	for a in load("res://core/cabinet_input.gd").ACTIONS:
		used["ACTION_" + String(a).to_upper()] = "CabinetInput.ACTIONS"
	for key in used:
		check(en.has(key), "missing translation key %s (%s)" % [key, used[key]])


## Power-ups (D-072) and brick types (D-073).
func test_breakout_powerups(Sim) -> void:
	var dt := 1.0 / 60.0
	var mk := func():
		var x = Sim.new()
		x.setup(3)
		x.step(dt, false, false, true, 0)  # plasma in play
		x.freeze_ball = true
		return x
	# Upward ball passes through the ship (no bounce back down).
	var up = Sim.new()
	up.setup(3)
	up.step(dt, false, false, true, 0)
	up.ball_pos = Vector2(up.paddle_x, Sim.PADDLE_Y + 0.4)
	up.ball_vel = Vector2(0, -8)
	up.step(dt, false, false, false, 0)
	up.step(dt, false, false, false, 0)
	check(up.ball_vel.y < 0.0, "ball rising from below passes through the ship")
	# D-882 (was D-459): the ship's edge goes into each side wall by 10 % of its width.
	var reach = Sim.new()
	reach.setup(3)
	reach.step(dt, false, false, true, 0)
	for i in 300:
		reach.step(dt, false, true, false, 0)
	var right_x: float = reach.paddle_x
	for i in 600:
		reach.step(dt, true, false, false, 0)
	var half_w: float = reach.catch_half_w()
	var into_wall: float = right_x + half_w - reach.field.size.x * 0.5
	check(absf(into_wall - half_w * 0.2) < 0.001 and absf(reach.paddle_x + right_x) < 0.001,
		"the ship goes into each side wall by 10 % of its width (D-882)")
	# Capsule falls onto the ship and is collected.
	var c = mk.call()
	c.spawn_powerup("T", Vector2(c.paddle_x, Sim.PADDLE_Y - 2.0))
	var got := ""
	for k in 120:
		c.step(dt, false, false, false, 0)
		for e in c.events:
			if e[0] == "powerup_collect":
				got = e[1][1]
	check(got == "T" and c.powerup == "T", "power-up capsule collected")
	var rc = mk.call()
	rc.power = 0.1
	rc.spawn_powerup("S", Vector2(rc.paddle_x, Sim.PADDLE_Y - 1.0))
	var ctl = mk.call()
	ctl.power = 0.1
	for k in 90:
		rc.step(dt, false, false, false, 0)
		ctl.step(dt, false, false, false, 0)
	check(absf(rc.power - ctl.power - 1.0 / 3.0) < 0.02, "capsule restores one bar level (+%.2f)" % (rc.power - ctl.power))
	# T: triple laser fires 3 bolts.
	c.power = 1.0
	for k in 50:
		c.step(dt, true, true, false, 0)
	c.step(dt, false, false, false, 0)
	check(c.blasts.size() == 3, "triple laser: 3 bolts (%d)" % c.blasts.size())
	# P: charges 3x faster.
	var pw = mk.call()
	pw.apply_powerup("P")
	for k in int(Sim.BLAST_CHARGE_TIME * 60.0) + 2:
		pw.step(dt, true, true, false, 0)
	check(pw.blasts.size() == 1 and pw.blasts[0].level == 3, "power laser reaches level 3 in one phase and auto-fires")
	var pe = mk.call()
	pe.apply_powerup("P")
	var starts: Array = []
	for k in 60:
		pe.step(dt, true, true, false, 0)
		for e in pe.events:
			if e[0] == "charge_start" or e[0] == "charged":
				starts.append([e[0], e[1]])
	check(starts == [["charge_start", 1], ["charged", 1]], "power laser: one level of charge (D-327) (%s)" % [starts])
	# I: only level 3, full bar, clears the column.
	var ion = mk.call()
	ion.apply_powerup("I")
	for k in 20:
		ion.step(dt, true, true, false, 0)
	ion.step(dt, false, false, false, 0)
	check(ion.power > 0.9, "ion: releasing before level 3 does nothing")
	var before: int = ion.bricks_alive()
	for k in int(Sim.BLAST_CHARGE_TIME * 60.0) + 3:   # D-327: one level of charge
		ion.step(dt, true, true, false, 0)
	ion.step(dt, false, false, false, 0)
	check(ion.power < 0.1 and ion.bricks_alive() <= before - 4, "ion beam fries the column (%d -> %d)" % [before, ion.bricks_alive()])
	# Beam centred on a column gap still burns only one column.
	var ig = mk.call()
	ig.freeze_ball = true
	var xs := {}
	var b0: Dictionary = ig.bricks[0]
	ig._ion_beam(b0.rect.end.x + Sim.BRICK_GAP * 0.5)
	for b in ig.bricks:
		if not b.alive:
			xs[snappedf(b.rect.get_center().x, 0.01)] = true
	check(xs.size() == 1, "ion beam never burns two columns (%d)" % xs.size())
	# B: extra ball; losing the main ball while it lives costs no charge.
	var bb = mk.call()
	bb.apply_powerup("B")
	for k in 50:
		bb.step(dt, true, true, false, 0)
	bb.step(dt, false, false, false, 0)
	check(bb.extra_balls.size() == 1 and bb.power < 0.01, "bounce plasma launches an extra ball for the full bar")
	bb.freeze_ball = false
	bb.ball_pos = Vector2(0, Sim.DRAIN_Y + 1.0)
	bb.ball_vel = Vector2(0, 5)
	bb.extra_balls[0].pos = Vector2(0, -2)
	bb.extra_balls[0].vel = Vector2(0, -5)
	bb.step(dt, false, false, false, 0)
	check(bb.balls_left == 3 and bb.extra_balls.is_empty() and bb.state == Sim.State.PLAY, "extra ball takes over: no charge lost")
	# S: barrier saves one sinking ball, no charged shot.
	var sh = mk.call()
	sh.apply_powerup("S")
	sh.freeze_ball = false
	check(sh.affordable_level() > 0 and sh.padup == "S" and sh.powerup == "", "shield: a paddle upgrade; the blaster still fires (D-327)")
	sh.ball_pos = Vector2(-3.0, Sim.SHIELD_Y - 0.5)
	sh.ball_vel = Vector2(0, 9)
	for k in 10:
		sh.step(dt, false, false, false, 0)
	check(sh.ball_vel.y < 0.0 and not sh.shield_active and sh.balls_left == 3, "shield bounces one ball, then breaks")
	check(sh.padup == "" and sh.affordable_level() > 0, "lost shield empties the paddle slot (D-084, D-327)")
	# L: afterimages trail the moving ship and are cleared with the power-up on death.
	var ls = mk.call()
	ls.apply_powerup("L")
	for k in 12:  # still accelerating, not yet at the wall
		ls.step(dt, false, true, false, 0)
	check(ls.ghost_xs().size() == 2, "lightspeed: two afterimages while moving")
	ls.power = 0.2
	ls._lose_ball()
	check(ls.powerup == "" and ls.padup == "", "power-ups end on death")
	check(ls.power == 1.0, "losing a life refills the power bar (D-102)")
	ls.power = 0.1
	ls._destroy_ship()
	check(ls.power == 1.0, "losing the ship refills the power bar (D-102)")
	# Bricks: lowercase = 2 hits, X = indestructible and doesn't block clearing.
	var lv = Sim.new()
	lv.setup(3)
	lv.bricks.clear()
	lv.bricks.append({"rect": Rect2(0, 0, 1, 0.4), "hp": 2, "alive": true, "row": 0, "col": 0, "colour": "R",
		"points": 180, "metal": false, "armoured": true})
	lv.bricks.append({"rect": Rect2(2, 0, 1, 0.4), "hp": -1, "alive": true, "row": 0, "col": 2, "colour": "X",
		"points": 0, "metal": true, "armoured": false})
	check(not lv._damage_brick(1) and lv.bricks[1].alive, "metal brick is indestructible")
	check(not lv._damage_brick(0) and lv.bricks[0].alive, "armoured brick survives the first hit")
	check(lv._damage_brick(0) and lv.state == Sim.State.LEVEL_CLEAR, "second hit breaks it; metal doesn't block clearing")
	# Levels 1-10 exist and enemies speed up every 5 levels.
	for n in range(1, 11):
		var layout: Array = Sim.level_layout(n)
		check(layout.size() >= 3, "level %d has a layout" % n)
	var t = Sim.new()
	t.setup(3)
	t.level = 6
	check(t.enemy_tier() == 1 and t.enemy_speed_mult() > 1.3, "levels 6-10: faster enemies")


## Tetrahedron enemy (D-052): blocked by a full rack, descends through a gap,
## orbits at the bottom, dies to the plasma, destroys the ship on contact.
## Level complete (D-068): enemies explode, play pauses, next_level loads level 2.
## Difficulty (D-182): plasma start speed and cap, lives from the operator's balls.
func test_breakout_difficulty(Sim) -> void:
	var e = Sim.new()
	e.setup(3, "easy")
	var n = Sim.new()
	n.setup(3)
	var h = Sim.new()
	h.setup(3, "hard")
	check(e.balls_left == 5 and n.balls_left == 3 and h.balls_left == 2, "lives: easy 5, normal 3, hard 2")
	check(e.ball_speed < n.ball_speed and n.ball_speed < h.ball_speed, "serve speed rises with difficulty")
	check(e.ball_max_speed < n.ball_max_speed and n.ball_max_speed < h.ball_max_speed, "speed cap rises with difficulty")
	check(n.ball_speed == Sim.BALL_START_SPEED and n.ball_max_speed == Sim.BALL_MAX_SPEED, "normal keeps the original tuning")
	var one = Sim.new()
	one.setup(1, "hard")
	check(one.balls_left == 1, "hard never goes below one life")
	# D-264: a held charge button charges the shot like both flippers.
	var cb = Sim.new()
	cb.setup(3)
	cb.step(1.0 / 60.0, false, false, true, 0)   # serve
	cb.power = 1.0
	cb.charge_held = true
	for i in 20:
		cb.step(1.0 / 60.0, false, false, false, 0)
	check(cb.state == Sim.State.PLAY and cb.blast_charge > 0.0, "the charge button charges the shot (%.2f)" % cb.blast_charge)
	# D-275: never the power-up you have; the ship enters the next level centred.
	var pw = Sim.new()
	pw.setup(3)
	pw.powerup = "L"
	var same := false
	for i in 300:
		same = same or pw.random_powerup_kind() == "L"
	pw.paddle_x = 3.0
	pw.next_level()
	check(not same and is_equal_approx(pw.paddle_x, Sim.FIELD.get_center().x),
		"no drop of the power-up you have; the ship starts a level in the centre")
	# D-321: extra lives at 20,000 and 50,000, once each.
	var xl = Sim.new()
	xl.setup(3)
	var l0: int = xl.balls_left
	xl.score = 19990
	xl.step(1.0 / 60.0, false, false, false, 0)
	var none: bool = xl.balls_left == l0
	xl.score = 20000
	xl.step(1.0 / 60.0, false, false, false, 0)
	var got1: bool = xl.balls_left == l0 + 1 and xl.events.any(func(e): return e[0] == "extra_life")
	xl.step(1.0 / 60.0, false, false, false, 0)
	var once: bool = xl.balls_left == l0 + 1
	xl.score = 80000
	xl.step(1.0 / 60.0, false, false, false, 0)
	xl.score = 200000
	xl.step(1.0 / 60.0, false, false, false, 0)
	check(none and got1 and once and xl.balls_left == l0 + 2 and xl.balls_total == l0 + 2,
		"extra life at 20,000 and 50,000, once each (lives %d -> %d)" % [l0, xl.balls_left])
	# D-322: the proximity alert: an enemy in the bottom 20% of the field.
	var dz = Sim.new()
	dz.setup(3)
	dz.spawn_enemy(0.0)
	var line: float = dz.field.end.y - dz.field.size.y * 0.2
	dz.enemies[0].pos = Vector2(0.0, line + 0.3)
	var hole: bool = dz.enemy_in_danger()   # still in its wormhole: no alert
	dz.enemies[0].state = "orbit"
	var near: bool = dz.enemy_in_danger()
	dz.enemies[0].pos.y = line - 0.2
	var held: bool = dz.enemy_in_danger(0.45) and not dz.enemy_in_danger()
	check(not hole and near and held, "proximity alert: an enemy out of its wormhole in the bottom 20%, with hysteresis")
	# D-323: the cube enemy heads for the ship more than the tetra.
	var ag = Sim.new()
	ag.setup(3)
	ag.bricks.clear()
	ag.paddle_x = 3.0
	ag.spawn_enemy(-3.0, "tetra")
	ag.spawn_enemy(-3.0, "cube")
	var kinds_ok: bool = ag.enemies[0].kind == "tetra" and ag.enemies[1].kind == "cube"
	for en in ag.enemies:
		en.state = "sweep"
		en.phase = 0.0
		en.dir = 1.0
	var dist := [0.0, 0.0]
	var cube_low := false
	for i in 600:
		ag._update_enemies(1.0 / 60.0)
		for k in 2:
			dist[k] += absf(float(ag.enemies[k].pos.x) - ag.paddle_x)
	cube_low = ag.enemies[1].pos.y > ag.enemies[0].pos.y
	check(kinds_ok and dist[1] < dist[0] * 0.85 and cube_low,
		"cube enemy: nearer the ship (%.0f vs %.0f) and lower than a tetra" % [dist[1], dist[0]])
	# D-335: the level-10 boss.
	var bs = Sim.new()
	bs.setup(3)
	var none_on_1: bool = bs.boss_hp == 0
	bs.level = 10
	bs.build_rack()
	var b_low := -INF
	for i in 600:
		bs.boss_t += 0.1
		b_low = maxf(b_low, bs._boss_path(bs.boss_t).y)
	var stays_up: bool = b_low <= Sim.BOSS_Y.y + 0.001
	bs.step(1.0 / 60.0, false, false, true, 0)   # serve
	bs.freeze_ball = true
	bs.ball_pos = Vector2(-3.5, 3.0)   # out of the ray's way
	bs.boss_fire_in = 0.05
	var b_fired := false
	for i in 10:
		bs.step(1.0 / 60.0, false, false, false, 0)
		for ev in bs.events:
			b_fired = b_fired or ev[0] == "boss_fire"
	var b_through: bool = bs.rays.size() == 1
	var lives_b: int = bs.balls_left
	for i in 400:   # it flies through the bricks onto the ship
		bs.step(1.0 / 60.0, false, false, false, 0)
		if bs.rays.is_empty():
			break
	var ship_hit: bool = bs.balls_left == lives_b - 1
	# The ball stops a ray.
	var bl = Sim.new()
	bl.setup(3)
	bl.level = 10
	bl.build_rack()
	bl.step(1.0 / 60.0, false, false, true, 0)
	bl.freeze_ball = true
	bl.ball_pos = Vector2(0.0, 2.0)
	bl.rays.append({"id": 999, "pos": Vector2(0.0, 1.0), "vel": Vector2(0.0, Sim.RAY_SPEED)})
	for i in 30:
		bl.step(1.0 / 60.0, false, false, false, 0)
	var b_blocked: bool = bl.rays.is_empty() and bl.balls_left == 3
	# No level clear while the boss lives; its death clears an empty level.
	for j in bl.bricks.size():
		if bl.bricks[j].alive and not bl.bricks[j].metal:
			bl.bricks[j].hp = 1
			bl._damage_brick(j)
	var b_waits: bool = bl.state != Sim.State.LEVEL_CLEAR
	bl._hurt_boss(Sim.BOSS_HP)
	check(none_on_1 and stays_up and b_fired and b_through and ship_hit and b_blocked and b_waits and bl.state == Sim.State.LEVEL_CLEAR,
		"boss: level 10 only, stays up, fires through bricks, hits the ship, the ball stops rays, level ends with it")
	# D-342: new bricks, enemies and the level-20 boss.
	var nb = Sim.new()
	nb.setup(3)
	nb.level = 11
	nb.build_rack()
	var ci := -1
	for j in nb.bricks.size():
		if nb.bricks[j].get("charged", false):
			ci = j
			break
	var torp0: int = nb.rays.size()
	nb._damage_brick(ci)
	var torp_ok: bool = ci != -1 and nb.rays.size() == torp0 + 1 and nb.bricks[ci].alive and Vector2(nb.rays[-1].vel).y > 0.0
	nb._damage_brick(ci)
	var torp_once: bool = nb.rays.size() == torp0 + 1 and not nb.bricks[ci].alive
	nb.level = 12
	nb.build_rack()
	var pi := -1
	for j in nb.bricks.size():
		if nb.bricks[j].get("plasma", false):
			pi = j
			break
	nb.extra_balls.clear()
	nb._damage_brick(pi)
	var freed: bool = pi != -1 and nb.extra_balls.size() == 1
	check(torp_ok and torp_once and freed, "charged brick fires one torpedo down on its first hit; a plasma brick frees a ball")
	var mi = Sim.new()
	mi.setup(3)
	mi.level = 11
	mi.build_rack()
	mi.step(1.0 / 60.0, false, false, true, 0)
	mi.freeze_ball = true
	mi.spawn_enemy(0.0, "ico")
	mi.enemies[0].state = "sweep"
	mi.enemies[0].fire_in = 0.5
	var mf := false
	for i in 60:
		mi.step(1.0 / 60.0, false, false, false, 0)
		for ev in mi.events:
			mf = mf or ev[0] == "mini_fire"
	var kinds11 := {}
	for i in 300:
		mi.spawn_enemy()
		kinds11[mi.enemies[-1].kind] = true
	mi.level = 10
	var ico_early := false
	for i in 300:
		mi.spawn_enemy()
		ico_early = ico_early or mi.enemies[-1].kind == "ico"
	check(mf and kinds11.has("ico") and not ico_early and float(mi.rays[0].get("r", 1.0)) < Sim.RAY_R,
		"mini-icosahedron from level 11 fires a smaller torpedo")
	# Corrupted paddle: only where its band is clear; 10 ball hits or 5 weapon hits.
	var bands_ok := true
	for ln in range(15, 20):
		for wide2 in [false, true]:
			var lvd = Sim.new()
			if wide2:
				lvd.setup_two(3)
			else:
				lvd.setup(3)
			lvd.level = ln
			lvd.build_rack()
			bands_ok = bands_ok and lvd.dark_band_clear()
	var dk = Sim.new()
	dk.setup(3)
	dk.level = 15
	dk.build_rack()
	dk.spawn_dark(0.0)
	dk.darks[0].state = "live"
	for i in 9:
		dk._hurt_dark(0, 1)
	var alive9: bool = dk.darks.size() == 1
	dk._hurt_dark(0, 1)
	var dead10: bool = dk.darks.is_empty()
	dk.spawn_dark(0.0)
	for i in 5:
		dk._hurt_dark(0, 2)
	var dead5: bool = dk.darks.is_empty()
	var bounce = Sim.new()
	bounce.setup(3)
	bounce.level = 15
	bounce.build_rack()
	bounce.step(1.0 / 60.0, false, false, true, 0)
	bounce.spawn_dark(0.0)
	bounce.darks[0].state = "live"
	bounce.darks[0].vx = 0.0
	bounce.ball_pos = Vector2(0.0, bounce._dark_y() + 0.6)
	bounce.ball_vel = Vector2(0.0, -8.0)
	for i in 12:
		bounce.step(1.0 / 60.0, false, false, false, 0)
	check(bands_ok and alive9 and dead10 and dead5 and bounce.ball_vel.y > 0.0 and int(bounce.darks[0].hp) == Sim.DARK_HP - 1,
		"corrupted paddle: levels 15-19 leave its band clear; blocks the ball; 10 ball hits or 5 weapon hits")
	# D-346: it chases the ball, slower than the ship can move.
	var ch = Sim.new()
	ch.setup(3)
	ch.level = 15
	ch.build_rack()
	ch.step(1.0 / 60.0, false, false, true, 0)
	ch.freeze_ball = true
	ch.ball_pos = Vector2(2.5, 3.0)
	ch.spawn_dark(-2.5)
	ch.darks[0].state = "live"
	var fastest := 0.0
	for i in 120:
		ch.step(1.0 / 60.0, false, false, false, 0)
		fastest = maxf(fastest, absf(float(ch.darks[0].vx)))
	check(absf(float(ch.darks[0].pos.x) - 2.5) < 0.3 and fastest <= Sim.DARK_SPEED * ch.enemy_speed_mult() + 0.01 and fastest < Sim.PADDLE_MAX_SPEED,
		"corrupted paddle chases the ball (x %.2f), slower than the ship" % float(ch.darks[0].pos.x))
	# D-347: mini-icosahedrons stay in the top 20% (no bricks in the way, a long time).
	var top = Sim.new()
	top.setup(3)
	top.level = 12
	top.build_rack()
	top.bricks.clear()
	top.spawn_enemy(0.0, "ico")
	var lowest := -INF
	for i in 60 * 40:
		top._update_enemies(1.0 / 60.0)
		lowest = maxf(lowest, float(top.enemies[0].pos.y))
	check(lowest <= top.field.position.y + top.field.size.y * 0.2 and top.enemies[0].state != "orbit",
		"mini-icosahedron stays in the top 20%% (lowest %.2f)" % lowest)
	var dd = Sim.new()
	dd.setup(3)
	dd.level = 20
	dd.build_rack()
	dd.step(1.0 / 60.0, false, false, true, 0)
	dd.freeze_ball = true
	dd.ball_pos = Vector2(-3.5, 3.0)
	dd.boss_fire_in = 0.05
	for i in 6:
		dd.step(1.0 / 60.0, false, false, false, 0)
	check(dd.boss_kind == "dodeca" and dd.boss_hp == Sim.DODECA_HP and dd.rays.size() == 3,
		"level 20: the dodecahedron fires three torpedoes (%d)" % dd.rays.size())
	# D-344: no relaunch for 2 s after a lost charge.
	var sl2 = Sim.new()
	sl2.setup(3)
	sl2.step(1.0 / 60.0, false, false, true, 0)
	sl2._lose_ball()
	for i in 60:   # 1 s of launch held
		sl2.step(1.0 / 60.0, false, false, true, 0)
	var still: bool = sl2.state == Sim.State.SERVE
	for i in 70:
		sl2.step(1.0 / 60.0, false, false, true, 0)
	check(still and sl2.state == Sim.State.PLAY, "after a lost charge the plasma can't be launched for 2 s")
	# D-356: a missile homes on a corrupted paddle and blows up on it.
	var mk2 = Sim.new()
	mk2.setup(3)
	mk2.level = 15
	mk2.build_rack()
	mk2.bricks.clear()
	mk2.bricks.append({"rect": Rect2(3.0, -6.0, 0.7, 0.35), "hp": 1, "alive": true, "row": 0, "col": 0, "points": 10, "metal": false})
	mk2.spawn_dark(-2.0)
	mk2.darks[0].state = "live"
	var dhp: int = mk2.darks[0].hp
	mk2.missiles.append({"id": 900, "pos": Vector2(0.0, 4.0), "vel": Vector2.UP * Sim.MISSILE_SPEED, "target": mk2._missile_target(Vector2(0.0, 4.0))})
	for i in 120:
		mk2._update_shots(1.0 / 60.0)
		mk2._update_darks(0.0)
		if mk2.missiles.is_empty():
			break
	check(mk2.darks.is_empty() or int(mk2.darks[0].hp) < dhp, "homing missile targets and hits a corrupted paddle")
	# D-359: a charged brick's torpedo isn't stopped by the ball that just fired it.
	var gt = Sim.new()
	gt.setup(3)
	gt.level = 11
	gt.build_rack()
	gt.step(1.0 / 60.0, false, false, true, 0)
	var cj := -1
	for j in gt.bricks.size():
		if gt.bricks[j].get("charged", false):
			cj = j
			break
	var cr: Rect2 = gt.bricks[cj].rect
	for j in gt.bricks.size():   # clear the way below it
		if j != cj and gt.bricks[j].rect.position.y > cr.position.y:
			gt.bricks[j].alive = false
	gt.ball_pos = Vector2(cr.get_center().x, cr.end.y + Sim.BALL_R + 0.02)
	gt.ball_vel = Vector2(0.0, -8.0)
	gt.ball_speed = 8.0
	gt.step(1.0 / 60.0, false, false, false, 0)
	var fired_now: bool = gt.rays.size() == 1
	gt.step(1.0 / 60.0, false, false, false, 0)
	check(fired_now and gt.rays.size() == 1, "a charged brick's torpedo survives the ball that set it off")
	# D-360: a lost charge sends enemies near the ship back to the top.
	var rt2 = Sim.new()
	rt2.setup(3)
	rt2.spawn_enemy(0.0, "tetra")
	rt2.enemies[0].state = "orbit"
	rt2.enemies[0].pos = Vector2(1.0, Sim.PADDLE_Y - 0.6)
	rt2.spawn_enemy(2.0, "tetra")
	rt2.enemies[1].state = "sweep"
	rt2.enemies[1].pos = Vector2(2.0, -3.0)
	rt2._lose_ball()
	var went: bool = rt2.enemies[0].state == "retreat" and rt2.enemies[1].state == "sweep"
	for i in 120:
		rt2._update_enemies(1.0 / 60.0)
	check(went and float(rt2.enemies[0].pos.y) < -5.0 and rt2.enemies[0].state == "sweep",
		"after a lost charge an enemy by the ship flies back to the top (y %.1f)" % float(rt2.enemies[0].pos.y))
	# D-355: torpedoes pass the Sidekicks; only the ship itself is hit.
	var sk2 = Sim.new()
	sk2.setup(3)
	sk2.step(1.0 / 60.0, false, false, true, 0)
	sk2.freeze_ball = true
	sk2.ball_pos = Vector2(-3.5, -2.0)
	sk2.apply_powerup("K")
	var side_x: float = sk2.paddle_x + Sim.PADDLE_W * 0.5 + Sim.SIDEKICK_W * 0.5
	sk2._spawn_torpedo(Vector2(side_x, sk2.paddle_y - 1.0), Vector2.DOWN, Sim.TORP_BRICK)
	var lives_k: int = sk2.balls_left
	for i in 90:
		sk2.step(1.0 / 60.0, false, false, false, 0)
	check(sk2.balls_left == lives_k, "a torpedo through a Sidekick doesn't cost a charge")
	# D-339: every 4 damage to the boss drops a capsule.
	var bd = Sim.new()
	bd.setup(3)
	bd.level = 10
	bd.build_rack()
	var caps0: int = bd.powerups.size()
	for i in 8:
		bd._hurt_boss(1)
	check(bd.powerups.size() == caps0 + 2 and float(bd.powerups[-1].pos.y) > bd.boss_pos.y,
		"boss: every 4 hits shake a capsule loose (%d)" % (bd.powerups.size() - caps0))
	# D-333: never more than 15 bricks in a row without a drop.
	var pt = Sim.new()
	pt.setup(3)
	var gap := 0
	var worst := 0
	var drops := 0
	for j in pt.bricks.size():
		if not pt.bricks[j].alive or pt.bricks[j].get("metal", false) or pt.bricks_alive() <= 1:
			continue
		var before_n: int = pt.powerups.size()
		pt.bricks[j].hp = 1
		pt._damage_brick(j)
		if pt.powerups.size() > before_n:
			drops += 1
			gap = 0
		else:
			gap += 1
			worst = maxi(worst, gap)
	check(worst <= Sim.DROP_PITY and drops >= 2, "a capsule drops at least every 16 bricks (longest gap %d, %d drops)" % [worst, drops])
	# D-330: brick hits +2%, ship hits +5% of the bar.
	var eg = Sim.new()
	eg.setup(3)
	eg.step(1.0 / 60.0, false, false, true, 0)   # serve
	eg.power = 0.3
	eg._since_blast = 0.0   # no recharge over time in this step
	var bj: Dictionary = eg.bricks[eg.bricks.size() - 1]
	eg.ball_pos = Vector2(bj.rect.get_center().x, bj.rect.end.y + Sim.BALL_R + 0.02)
	eg.ball_vel = Vector2(0.0, -8.0)
	eg.ball_speed = 8.0
	eg.step(1.0 / 60.0, false, false, false, 0)
	var after_brick: float = eg.power
	eg._since_blast = 0.0
	eg.ball_pos = Vector2(eg.paddle_x, Sim.PADDLE_Y - Sim.PADDLE_H * 0.5 - Sim.BALL_R - 0.02)
	eg.ball_vel = Vector2(0.0, 8.0)
	eg.step(1.0 / 60.0, false, false, false, 0)
	check(absf(after_brick - 0.32) < 0.001 and absf(eg.power - 0.37) < 0.001,
		"energy: brick hit +2%% (%.3f), ship hit +5%% (%.3f)" % [after_brick, eg.power])
	# D-329: blaster and paddle drops take turns; capsules caught just under the ship.
	var al = Sim.new()
	al.setup(3)
	var groups := []
	for i in 400:
		var kk: String = al.random_powerup_kind()
		if kk in Sim.INSTANT_KINDS:
			continue
		groups.append("p" if kk in Sim.PADDLE_KINDS else "b")
	var alternates := true
	for i in range(1, groups.size()):
		alternates = alternates and groups[i] != groups[i - 1]
	var cu = Sim.new()
	cu.setup(3)
	cu.spawn_powerup("T", Vector2(cu.paddle_x, Sim.PADDLE_Y + Sim.PADDLE_H * 0.5 + Sim.POWERUP_R + 0.3))
	var caught_under := false
	cu.step(1.0 / 60.0, false, false, false, 0)
	for ev in cu.events:
		caught_under = caught_under or ev[0] == "powerup_collect"
	check(alternates and groups.size() > 300 and caught_under,
		"drops alternate blaster/paddle (%d in a row checked); a capsule just under the ship is caught" % groups.size())
	# D-327: two slots; upgrades charge one level and use their cost per shot.
	var sl = Sim.new()
	sl.setup(3)
	sl.apply_powerup("T")
	sl.apply_powerup("S")
	var both: bool = sl.powerup == "T" and sl.padup == "S"
	sl.apply_powerup("W")
	sl.apply_powerup("L")
	both = both and sl.powerup == "W" and sl.padup == "L" and sl.max_level() == 1
	var tc = Sim.new()
	tc.setup(3)
	tc.step(1.0 / 60.0, false, false, true, 0)   # serve
	tc.freeze_ball = true
	tc.apply_powerup("T")
	for k in int(Sim.BLAST_CHARGE_TIME * 60.0) + 3:
		tc.step(1.0 / 60.0, true, true, false, 0)
	var t_ok: bool = tc.blasts.size() == 3 and absf(tc.power - 2.0 / 3.0) < 0.02 and tc.blasts[0].level == 1
	check(both and t_ok, "two slots; T: level 1 after one charge time, 3 bolts for one cell (power %.2f)" % tc.power)
	# W: snakes up through the bricks, hitting each once.
	var wv = Sim.new()
	wv.setup(3)
	wv.step(1.0 / 60.0, false, false, true, 0)
	wv.freeze_ball = true
	var hp_before := {}
	for j in wv.bricks.size():
		hp_before[j] = wv.bricks[j].hp
	wv.apply_powerup("W")
	for k in int(Sim.BLAST_CHARGE_TIME * 60.0) + 3:
		wv.step(1.0 / 60.0, true, true, false, 0)
	var fired: bool = wv.waves.size() == 1 and wv.power < 0.01
	var lost := 0
	for k in 120:
		wv.step(1.0 / 60.0, false, false, false, 0)
	for j in wv.bricks.size():
		if not wv.bricks[j].alive or wv.bricks[j].hp < hp_before[j]:
			lost += 1
	check(fired and wv.waves.is_empty() and lost >= 4, "wave beam: the full bar, passes through, hits %d bricks once each" % lost)
	# H: homes on the nearest target; 3 hits on everything in a 3x3-brick area.
	var hm = Sim.new()
	hm.setup(3)
	hm.step(1.0 / 60.0, false, false, true, 0)
	hm.freeze_ball = true
	var alive0: int = hm.bricks_alive()
	hm.apply_powerup("H")
	for k in int(Sim.BLAST_CHARGE_TIME * 60.0) + 3:
		hm.step(1.0 / 60.0, true, true, false, 0)
	var launched: bool = hm.missiles.size() == 1
	var blasted := false
	for k in 180:
		hm.step(1.0 / 60.0, false, false, false, 0)
		for ev in hm.events:
			blasted = blasted or ev[0] == "missile_blast"
	check(launched and blasted and hm.missiles.is_empty() and alive0 - hm.bricks_alive() >= 5,
		"homing missile: one blast takes out a 3x3 area (%d bricks)" % (alive0 - hm.bricks_alive()))
	# K: sidekicks widen what catches the plasma and the capsules.
	var sk = Sim.new()
	sk.setup(3)
	var w0: float = sk.catch_rect().size.x
	sk.apply_powerup("K")
	check(is_equal_approx(sk.catch_rect().size.x, w0 + Sim.SIDEKICK_W * 2.0) and sk.affordable_level() > 0,
		"sidekicks: the ship catches %.2f m wider, no energy used" % (Sim.SIDEKICK_W * 2.0))
	# D-326: 1UP and Nuclear, rarer than the others, used on the catch.
	var rp = Sim.new()
	rp.setup(3)
	var counts := {}
	for i in 6000:
		var kk: String = rp.random_powerup_kind()
		counts[kk] = int(counts.get(kk, 0)) + 1
	var rare_ok: bool = counts.get("U", 0) > 70 and counts.get("N", 0) > 70 		and counts.get("U", 0) < counts.get("T", 0) * 0.4 and counts.get("N", 0) < counts.get("T", 0) * 0.4
	var up = Sim.new()
	up.setup(3)
	var lives0: int = up.balls_left
	up.spawn_powerup("U", Vector2(up.paddle_x, Sim.PADDLE_Y - 0.3))
	for i in 20:
		up.step(1.0 / 60.0, false, false, false, 0)
	var nk = Sim.new()
	nk.setup(3)
	nk.spawn_powerup("N", Vector2(nk.paddle_x, Sim.PADDLE_Y - 0.3))
	var score0: int = nk.score
	for i in 20:
		nk.step(1.0 / 60.0, false, false, false, 0)
	check(rare_ok and up.balls_left == lives0 + 1 and up.powerup == "" 		and nk.bricks_alive() == 0 and nk.state == Sim.State.LEVEL_CLEAR and nk.score > score0 and nk.powerups.is_empty(),
		"1UP adds a charge, Nuclear clears the level; both rarer (U %d, N %d, T %d per 6000)" % [counts.get("U", 0), counts.get("N", 0), counts.get("T", 0)])
	# D-324: no cubes before level 3.
	var cl = Sim.new()
	cl.setup(3)
	var early_cube := false
	for lv in [1, 2]:
		cl.level = lv
		for i in 200:
			cl.spawn_enemy()
			early_cube = early_cube or cl.enemies[-1].kind == "cube"
	cl.level = 3
	var late_cube := false
	for i in 200:
		cl.spawn_enemy()
		late_cube = late_cube or cl.enemies[-1].kind == "cube"
	check(not early_cube and late_cube, "cube enemies spawn from level 3 only")
	# D-323: unstuck. An enemy in a brick cup circles up and out after 10 s.
	var us = Sim.new()
	us.setup(3)
	us.bricks.clear()
	var cy := -2.0
	for r in [Rect2(-1.3, cy + 0.4, 2.6, 0.4), Rect2(-1.7, cy - 0.8, 0.4, 1.6), Rect2(1.3, cy - 0.8, 0.4, 1.6)]:
		us.bricks.append({"rect": r, "hp": 1, "alive": true, "row": 0, "points": 0})
	us.spawn_enemy(0.0, "tetra")
	var ue: Dictionary = us.enemies[0]
	ue.state = "sweep"
	ue.pos = Vector2(0.0, cy)
	ue.best_y = cy
	var circled := -1.0
	var out := -1.0
	for i in 60 * 40:
		us._update_enemies(1.0 / 60.0)
		if circled < 0.0 and ue.state == "circle":
			circled = i / 60.0
		if out < 0.0 and float(ue.pos.y) > cy + 1.0:
			out = i / 60.0
		var hit := false
		for b in us.bricks:
			hit = hit or not Sim.BP.collide_circle_rect(ue.pos, Sim.ENEMY_R * 0.9, b.rect).is_empty()
		if hit:
			out = -2.0
			break
	check(circled >= 9.5 and circled < 10.5 and out > circled,
		"stuck enemy: circles at 10 s (%.1f), gets below the cup (%.1f s), never through a brick" % [circled, out])
	# D-285: 2-player Tilt Breaker.
	var tp = Sim.new()
	tp.setup_two(3)
	var bricks2: int = tp.bricks.size()
	var solo = Sim.new()
	solo.setup(3)
	check(tp.two_player and tp.field.size.x > Sim.FIELD.size.x * 1.6 and bricks2 > solo.bricks.size(),
		"2P: a wider field with wider levels (%d bricks vs %d)" % [bricks2, solo.bricks.size()])
	var y0: float = tp.player_get(0, "paddle_y")
	var y1: float = tp.player_get(1, "paddle_y")
	check(y1 < y0 - 0.4, "2P: player 2's ship flies higher, so the ships pass")
	var x1_before: float = tp.player_get(1, "paddle_x")
	for i in 30:
		tp.step_two(1.0 / 60.0, [false, false, false, 0], [true, false, false, 0])
	check(float(tp.player_get(1, "paddle_x")) < x1_before - 0.5 and is_equal_approx(float(tp.player_get(0, "paddle_x")), tp._start_x(0)),
		"2P: each player moves only their own ship")
	tp._use(1)
	tp.apply_powerup("L")
	tp._use(0)
	check(tp.player_get(1, "padup") == "L" and tp.player_get(0, "padup") == "", "2P: power-ups are per ship")
	var lives: int = tp.balls_left
	tp.step_two(1.0 / 60.0, [false, false, true, 0], [false, false, false, 0])   # serve
	tp.ball_pos = Vector2(0.0, Sim.DRAIN_Y + 1.0)
	tp.ball_vel = Vector2(0.0, 5.0)
	tp.step_two(1.0 / 60.0, [false, false, false, 0], [false, false, false, 0])
	check(tp.balls_left == lives - 1 and tp.server == 1 and tp.player_get(1, "padup") == "",
		"2P: a drain costs a shared life, ends both power-ups and passes the serve")
	# D-655: the serve is player 2's, but player 1 may launch too: from their own ship.
	for i in int(3.0 * 60.0):
		tp.step_two(1.0 / 60.0, [false, false, false, 0], [false, false, false, 0])
	check(tp.state == Sim.State.SERVE and tp.server == 1, "2P: the ball waits on player 2's ship")
	tp.step_two(1.0 / 60.0, [false, false, true, 0], [false, false, false, 0])
	check(tp.state == Sim.State.PLAY and tp.server == 0
		and absf(tp.ball_pos.x - float(tp.player_get(0, "paddle_x"))) < 0.5,
		"2P: the other player may launch, from their own ship (D-655)")
	n.set_difficulty("hard", 3)
	check(n.balls_left == 2 and n.balls_total == 2 and n.ball_speed == 10.0 and n.level == 1, "picking later keeps the level")


## D-334: every destructible brick of every level can be reached by the ball:
## from the open space below (and, once a way through opens, above), the ball
## passes through empty cells (an empty cell is wider and taller than it), and
## breaking a reachable brick opens its cell. Metal never breaks. Returns the
## unreachable bricks as "row,col".
func _trapped_bricks(rows: Array, cols: int) -> Array:
	var h := rows.size()
	var grid := []   # "" empty, "X" metal, "b" destructible
	for r in h:
		var line: String = rows[r]
		var row := []
		for c in cols:
			var ch := line[c] if c < line.length() else "."
			row.append("" if ch == "." else ("X" if ch.to_upper() == "X" else "b"))
		grid.append(row)
	var changed := true
	while changed:
		changed = false
		# Flood from the space below (row h) and, if reached, the space above (row -1);
		# rows -1 and h are open space.
		var stack := []
		for c in cols:
			stack.append(Vector2i(h, c))
		var seen := {}
		var top_reached := false
		while not stack.is_empty():
			var v: Vector2i = stack.pop_back()
			var k := "%d,%d" % [v.x, v.y]
			if seen.has(k):
				continue
			seen[k] = true
			if v.x == -1 and not top_reached:
				top_reached = true
				for c in cols:
					stack.append(Vector2i(-1, c))
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = v + d
				if n.y < 0 or n.y >= cols or n.x < -1 or n.x > h:
					continue
				if n.x == -1 or n.x == h or grid[n.x][n.y] == "":
					stack.append(n)
				elif grid[n.x][n.y] == "b":   # touching it: the ball breaks it
					grid[n.x][n.y] = ""
					changed = true
	var out := []
	for r in h:
		for c in cols:
			if grid[r][c] == "b":
				out.append("%d,%d" % [r, c])
	return out


func test_breakout_levels(Sim) -> void:
	# D-334: no level hides a brick the ball can never reach.
	for wide in [false, true]:
		var files: Array = Sim.LEVEL_FILES_2P if wide else Sim.LEVEL_FILES
		for n in files.size():
			var trapped := _trapped_bricks(Sim.level_layout(n + 1, wide), Sim.BRICK_COLS_2P if wide else Sim.BRICK_COLS)
			check(trapped.is_empty(), "%s: every brick reachable %s" % [String(files[n]).get_file(), trapped])
	var lv = Sim.new()
	lv.setup(3)
	lv.spawn_enemy(0.0)
	lv.step(1.0 / 60.0, false, false, true, 0)
	for b in lv.bricks:
		b.alive = false
	lv.bricks[0].alive = true
	var cleared: bool = lv._damage_brick(0)
	check(cleared and lv.state == Sim.State.LEVEL_CLEAR and lv.enemies.is_empty(), "level clear: enemies explode, play pauses")
	check(lv.events.filter(func(e): return e[0] == "enemy_destroyed").size() == 1, "remaining enemy exploded")
	lv.step(1.0 / 60.0, true, false, true, 0)
	check(lv.state == Sim.State.LEVEL_CLEAR, "sim waits during the level-complete sequence")
	lv.power = 0.2
	lv.next_level()
	check(is_equal_approx(lv.power, 1.0), "full power bar at the start of the level (D-076)")
	check(lv.level == 2 and lv.state == Sim.State.SERVE and lv.bricks.size() == lv.bricks_alive() and lv.bricks.size() > 20,
		"next_level loads level 2 (%d bricks)" % lv.bricks.size())


func test_breakout_enemies(Sim) -> void:
	seed(42)
	var blocked = Sim.new()
	blocked.setup(3)
	blocked.spawn_enemy(0.0)
	var max_y := -99.0
	for k in 60 * 20:
		blocked._held_time = 0.0  # no auto-serve
		blocked.step(1.0 / 60.0, false, false, false, 0)
		if not blocked.enemies.is_empty():
			max_y = maxf(max_y, blocked.enemies[0].pos.y)
	check(not blocked.enemies.is_empty() and max_y < Sim.BRICK_TOP, "enemy stays above a full rack (max y %.2f)" % max_y)
	# Open a 3-brick-wide corridor through every row: the enemy gets down and orbits.
	var gap = Sim.new()
	gap.setup(3)
	for bi in gap.bricks.size():
		var col: int = bi % Sim.BRICK_COLS
		if col >= 4 and col <= 6:
			gap.bricks[bi].alive = false
	gap.spawn_enemy(0.0)
	var orbited := false
	for k in 60 * 60:
		gap.paddle_x = -3.0  # keep the ship out of the way
		gap._held_time = 0.0  # no auto-serve: the plasma would kill the enemy
		gap.step(1.0 / 60.0, false, false, false, 0)
		if not gap.enemies.is_empty() and gap.enemies[0].state == "orbit":
			orbited = true
			break
	check(orbited, "enemy descends through a gap and starts orbiting")
	# The plasma destroys an enemy.
	var shot = Sim.new()
	shot.setup(3)
	shot.spawn_enemy(0.0)
	for k in 80:
		shot.step(1.0 / 60.0, false, false, false, 0)
	shot.state = Sim.State.PLAY
	shot.enemies[0].pos = Vector2(0.0, 2.0)
	shot.enemies[0].state = "orbit"
	shot.enemies[0].center = Vector2(0.0, 2.0)
	shot.ball_pos = Vector2(0.0, 3.0)
	shot.ball_vel = Vector2(0.0, -8.0)
	var s0: int = shot.score
	var killed := false
	var rebounded := false
	for k in 30:
		shot.step(1.0 / 60.0, false, false, false, 0)
		for e in shot.events:
			if e[0] == "enemy_destroyed" and not killed:
				killed = true
				rebounded = shot.ball_vel.y > 0.0
	check(killed and rebounded and shot.score >= s0 + Sim.ENEMY_POINTS, "plasma destroys enemy and rebounds")
	# Contact with the ship destroys the ship (one charge) and the enemy.
	var crash = Sim.new()
	crash.setup(3)
	crash.spawn_enemy(0.0)
	for k in 80:
		crash.step(1.0 / 60.0, false, false, false, 0)
	crash.enemies[0].state = "orbit"
	crash.enemies[0].center = Vector2(crash.paddle_x, Sim.PADDLE_Y)
	crash.enemies[0].pos = Vector2(crash.paddle_x, Sim.PADDLE_Y)
	var ship_hit := false
	for k in 5:
		crash.step(1.0 / 60.0, false, false, false, 0)
		for e in crash.events:
			if e[0] == "ship_destroyed":
				ship_hit = true
	check(ship_hit and crash.balls_left == 2 and crash.enemies.is_empty(), "enemy destroys the ship and itself")


## Windows accessibility flag parsing (D-070): 26 = shortcuts off (the director's
## current setting), 510 / 126 = Windows defaults with the shortcut on.
func test_system_checks() -> void:
	var SC = load("res://core/system_checks.gd")
	check(not SC.flags_warn(26), "flags 26 (shortcut off) -> no warning")
	check(SC.flags_warn(510) and SC.flags_warn(126), "default flags (shortcut on) -> warning")
	check(not SC.flags_warn(-1), "unreadable -> no warning")


## Every script in the project must parse/compile (catches errors in scenes the
## other tests never load, e.g. game modules).
func test_all_scripts_compile() -> void:
	for path in _gd_files("res://"):
		if path.begins_with("res://tests/"):
			continue
		var s: Script = load(path)
		check(s != null and s.can_instantiate(), "script compiles: %s" % path)


func test_ball_physics() -> void:
	var BP = load("res://games/breakout/ball_physics.gd")
	var rect := Rect2(0, 0, 2, 1)
	var c: Dictionary = BP.collide_circle_rect(Vector2(1, -0.1), 0.2, rect)
	check(not c.is_empty() and c.normal.is_equal_approx(Vector2.UP) and is_equal_approx(c.depth, 0.1), "circle hits rect top")
	check(BP.collide_circle_rect(Vector2(1, -0.5), 0.2, rect).is_empty(), "circle misses rect")
	var inside: Dictionary = BP.collide_circle_rect(Vector2(0.05, 0.5), 0.1, rect)
	check(not inside.is_empty() and inside.normal == Vector2.LEFT, "centre inside pushes out shallow side")
	check(BP.reflect(Vector2(1, 1), Vector2.UP).is_equal_approx(Vector2(1, -1)), "reflect")
	check(BP.reflect(Vector2(1, -1), Vector2.UP).is_equal_approx(Vector2(1, -1)), "no reflect when leaving")
	var mid: Vector2 = BP.paddle_bounce(0.0, 0.0, 1.0, 10.0, 0.0)
	check(mid.is_equal_approx(Vector2(0, -10)), "centre hit goes straight up")
	var edge: Vector2 = BP.paddle_bounce(1.0, 0.0, 1.0, 10.0, 0.0)
	check(edge.x > 8.0 and edge.y < 0.0 and is_equal_approx(edge.length(), 10.0), "edge hit goes steep right")
	var flat: Vector2 = BP.enforce_min_vertical(Vector2(10, 0.1), 10.0, 0.28)
	check(absf(flat.normalized().y) >= 0.279 and is_equal_approx(flat.length(), 10.0), "min vertical enforced")


## Autopilot plays Tilt Breaker headless: the ball must never leave the walls,
## bricks must break, and the game must end or keep going without errors.
func test_breakout_sim() -> void:
	var Sim = load("res://games/breakout/sim.gd")
	seed(1234)
	var sim = Sim.new()
	sim.setup(3)
	check(sim.bricks.size() == 44, "level 1 built from its file (%d bricks)" % sim.bricks.size())
	var l2: Array = Sim.level_layout(2)
	check(l2.size() >= 5 and l2[0] != l2[l2.size() - 1], "level 2 is not a rectangle")
	var dt := 1.0 / 120.0
	var escaped := false
	var bricks_broken := 0
	var paddle_hits := 0
	for i in int(180.0 / dt):  # 3 simulated minutes
		var target: float = sim.ball_pos.x + 0.35 * sin(i * 0.01)  # imperfect autopilot
		var left: bool = target < sim.paddle_x - 0.15
		var right: bool = target > sim.paddle_x + 0.15
		sim.step(dt, left, right, i % 240 == 0, 0)
		for e in sim.events:
			if e[0] == "brick":
				bricks_broken += 1
			elif e[0] == "paddle":
				paddle_hits += 1
		var f: Rect2 = Sim.FIELD
		if sim.ball_pos.x < f.position.x - 0.01 or sim.ball_pos.x > f.end.x + 0.01 \
				or sim.ball_pos.y < f.position.y - 0.01 or is_nan(sim.ball_pos.x):
			escaped = true
		if sim.state == Sim.State.LEVEL_CLEAR:
			sim.next_level()
		if sim.state == Sim.State.OVER:
			break
	check(not escaped, "ball never escapes the walls")
	check(bricks_broken > 20, "autopilot broke bricks (%d)" % bricks_broken)
	check(paddle_hits > 10, "paddle returned the ball (%d)" % paddle_hits)
	check(sim.score > 0, "score increased (%d)" % sim.score)
	# Dash moves faster than walking and respects the cooldown.
	var d = Sim.new()
	d.setup(3)
	d.step(0.05, false, false, false, 1)
	var after_dash: float = d.paddle_x
	d.step(0.05, false, false, false, 1)
	check(after_dash > 0.5 and d.events.filter(func(e): return e[0] == "dash").is_empty(), "dash + cooldown")
	# Energy blast (D-051, D-054): 0.8 s per level, up to 3 levels, 1/3 power per
	# level, only while the plasma is in play.
	var bl = Sim.new()
	bl.setup(3)
	var tally := {"blast": 0, "blast_fail": 0, "levels": []}
	var stepper := func(both: bool) -> void:
		if bl.state == Sim.State.SERVE and not both:
			bl.step(1.0 / 60.0, false, false, true, 0)  # keep the plasma in play
		else:
			bl.step(1.0 / 60.0, both, both, false, 0)
		for e in bl.events:
			if e[0] == "blast":
				tally.blast += 1
				tally.levels.append(e[1][1])
			elif e[0] == "blast_fail":
				tally.blast_fail += 1
	var serve_test = Sim.new()
	serve_test.setup(3)
	for k in 120:
		serve_test.step(1.0 / 60.0, true, true, false, 0)
	serve_test.step(1.0 / 60.0, false, false, false, 0)
	check(serve_test.blasts.is_empty() and is_equal_approx(serve_test.power, 1.0), "no blast while waiting to fire the plasma")
	stepper.call(false)  # fire the plasma
	bl.freeze_ball = true
	for shot in 3:  # three level-1 blasts (hold 0.9 s)
		for k in 54:
			stepper.call(true)
		stepper.call(false)
	check(tally.blast == 3 and tally.levels == [1, 1, 1], "three level-1 blasts (%s)" % [tally.levels])
	for k in 54:
		stepper.call(true)
	stepper.call(false)
	check(tally.blast == 3 and tally.blast_fail >= 1, "empty bar: no 4th blast, LOW POWER after a long hold")
	var quick = Sim.new()
	quick.setup(3)
	quick.step(1.0 / 60.0, false, false, true, 0)
	quick.freeze_ball = true
	quick.power = 0.0
	var fails := 0
	for k in 20:  # 0.33 s: shorter than LOW_POWER_HOLD
		quick.step(1.0 / 60.0, true, true, false, 0)
		fails += quick.events.filter(func(e): return e[0] == "blast_fail").size()
	check(fails == 0, "quick double-press on an empty bar stays silent (D-075)")
	check(Sim.BLAST_CHARGE_TIME < 0.7, "charge time cut (0.8 -> 0.68)")
	var lv = Sim.new()
	lv.setup(3)
	lv.step(1.0 / 60.0, false, false, true, 0)  # plasma in play
	lv.freeze_ball = true  # the ship can't move while charging; keep the plasma safe
	var reached: Array = []
	var fired: Array = []
	var pierced := 0
	var power_after_fire := -1.0
	for k in 60 * 3:
		lv.step(1.0 / 60.0, true, true, false, 0)
		for e in lv.events:
			if e[0] == "charged":
				reached.append(e[1])
			elif e[0] == "blast":
				fired.append(e[1][1])
				power_after_fire = lv.power
			elif e[0] == "brick":
				pierced += 1
	check(reached == [1, 2, 3], "charges through 3 levels (%s)" % [reached])
	check(fired == [3] and power_after_fire < 0.01, "level 3 fires automatically and spends the full bar (D-074)")
	lv.step(1.0 / 60.0, false, false, false, 0)
	check(lv.events.filter(func(e): return e[0] == "blast").is_empty(), "no second shot on release after auto-fire")
	for k in 120:
		lv.step(1.0 / 60.0, false, false, false, 0)
		pierced += lv.events.filter(func(e): return e[0] == "brick").size()
	check(pierced >= 3, "level-3 blast pierces 3 bricks (%d)" % pierced)
	var cap = Sim.new()
	cap.setup(3)
	cap.step(1.0 / 60.0, false, false, true, 0)
	cap.freeze_ball = true
	cap.power = 0.4  # only 1 level affordable (stays < 2/3 while recharging 3 s)
	for k in 60 * 3:
		cap.step(1.0 / 60.0, true, true, false, 0)
	check(is_equal_approx(cap.blast_charge, 1.0), "charge capped by available power")
	var p0: float = cap.power
	cap.step(1.0 / 60.0, false, false, false, 0)
	for k in 60 * 5:
		cap.step(1.0 / 60.0, false, false, false, 0)
	check(cap.power > p0 - Sim.BLAST_COST + 0.2, "slow recharge after delay")
	# Debug piercing line (D-057): destroys a whole column of bricks.
	var dbg = Sim.new()
	dbg.setup(3)
	dbg.debug_fire_line()
	var broken := 0
	for k in 90:
		dbg.step(1.0 / 60.0, false, false, false, 0)
		broken += dbg.events.filter(func(e): return e[0] == "brick").size()
	check(broken >= 4, "debug line destroys a full column (%d)" % broken)
	test_breakout_levels(Sim)
	test_breakout_difficulty(Sim)
	test_breakout_powerups(Sim)
	test_breakout_enemies(Sim)


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for d in DirAccess.get_directories_at(dir):
		if d.begins_with("."):
			continue
		var sub := dir.path_join(d)
		if sub == "res://android" or sub == "res://addons" or sub == "res://exports":
			continue   # Android build template and third-party plugins (D-170)
		if FileAccess.file_exists(sub.path_join(".gdignore")):
			continue   # folders Godot ignores, e.g. native/third_party (D-418)
		out.append_array(_gd_files(sub))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	return out


## Turbo Run (D-089): track, auto throttle, drift, nitro, checkpoints, traffic.
## Every export must carry the plain data files read with FileAccess
## (D-172): levels (.txt). JSON is a resource and ships anyway. Only the Quest
## build turns OpenXR on (the "quest" feature tag, D-180).
func test_export_includes_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("res://export_presets.cfg") != OK:
		return
	for sec in cfg.get_sections():
		if sec.ends_with(".options"):
			continue
		var preset_name := str(cfg.get_value(sec, "name", sec))
		var inc := str(cfg.get_value(sec, "include_filter", ""))
		check("*.txt" in inc, "the %s export includes the .txt level files" % preset_name)
		var feats := str(cfg.get_value(sec, "custom_features", ""))
		var xr := int(cfg.get_value(sec + ".options", "xr_features/xr_mode", 0))
		check((xr == 1) == ("quest" in feats), "%s: OpenXR mode only with the quest feature" % preset_name)
		if preset_name == "Android":   # D-515
			check(bool(cfg.get_value(sec + ".options", "package/show_in_android_tv", false)), "the Android build shows on Android TV")


## Exported builds don't carry the CSV, only the imported translation (D-171):
## it must load and contain the game's keys.
func test_exported_translation() -> void:
	var t := load("res://core/locale/strings.en.translation") as Translation
	check(t != null and t.get_message("RC_TIME") != "" and t.get_message("GAME_RACER_TITLE") != "",
		"the imported translation (used by exported builds) loads with the game texts")


## Turbo Run time of day (D-193): stages 1-3 day, 4-5 sunset, 6-9 night, dawn at 10.
## HD graphics (D-195): every sprite kind has its HD cut-out and every car model
## its high-res texture in the shipped assets.
## D-197: the race's first nitro canister sits in the player's path.
func test_racer_first_nitro() -> void:
	var Sim = load("res://games/racer/sim.gd")
	var sm = Sim.new()
	sm.setup(7)
	sm.state = Sim.State.RACE
	sm.step(1.0 / 60.0, false, false)
	var first: Dictionary = sm.pickups[0]
	check(absf(float(first.x) - sm.x) < Sim.PICKUP_DX and first.s > sm.s, "the first nitro sits in front of the car")


## D-916, D-917: the sense of speed and the gamepad's road rumble.
func test_racer_rush() -> void:
	var Sim = load("res://games/racer/sim.gd")
	var Rush = load("res://games/racer/rush.gd")
	var sm = Sim.new()
	sm.setup(7)
	sm.track.ensure(30000.0)
	check(Rush.wind_strength(40.0, false) == 0.0 and Rush.wind_strength(80.0, false) > 0.3
		and Rush.wind_strength(100.0, true) > Rush.wind_strength(80.0, false), "wind streaks come with speed, more with nitro")
	var some := 0
	var wrong := 0
	for i in int(27000.0 / Rush.POST_EVERY):
		var at: float = i * Rush.POST_EVERY
		if Rush.has_posts(sm.track, at):
			some += 1
			if sm.track.in_tunnel(at) or sm.track.in_town(at) or sm.track.area_w(at, "city") > 0.5:
				wrong += 1
	check(some > 500 and wrong == 0, "marker posts by the open road, none in tunnels, the city or the town (%d, %d wrong)" % [some, wrong])
	var rush = Rush.new()
	var holder := Node3D.new()
	var n := 40
	while not Rush.has_posts(sm.track, n * Rush.POST_EVERY):
		n += 1
	var s0: float = n * Rush.POST_EVERY
	rush.build_posts(holder, sm.track, s0, s0 + 1.0)
	check(not rush.knock(sm.track, s0, 0.0, 2.6, 1.0), "a car on the road touches no post")
	check(rush.knock(sm.track, s0, Rush.POST_X, 2.6, 1.0) and not rush.knock(sm.track, s0, Rush.POST_X, 2.6, 1.0), "a post goes down once")
	holder.free()
	rush.free()
	var G = load("res://games/racer/game.gd")
	sm.state = Sim.State.RACE
	sm.v = 60.0
	sm.x = 0.0
	check(G.road_hum(sm) == Vector2.ZERO, "a smooth road does not shake the pad")
	sm.x = 8.0
	var edge: Vector2 = G.road_hum(sm)
	sm.x = 12.0
	sm.offroad = true
	check(edge.x > 0.0 and G.road_hum(sm).y > edge.y, "the road's edge shakes it, off the road more")
	sm.v = 0.0
	check(G.road_hum(sm) == Vector2.ZERO, "a car standing still does not")


## D-919: near misses, drifts and perfect shifts chain; a crash ends it.
func test_racer_chain() -> void:
	var Sim = load("res://games/racer/sim.gd")
	var sm = Sim.new()
	sm.setup(7)
	sm.state = Sim.State.RACE
	check(sm.chain_mult() == 1 and sm._link(100.0) == 100 and sm._link(100.0) == 200 and sm._link(100.0) == 300,
		"each link pays one time more")
	for i in 5:
		sm._link(1.0)
	check(sm.chain_mult() == Sim.CHAIN_MAX, "up to a limit")
	sm.drift_points = 2000.0
	var before: int = sm.score
	sm._end_drift()
	check(sm.score - before == 2000 * Sim.CHAIN_MAX and sm.chain_t == Sim.CHAIN_TIME, "a drift is paid by the chain and renews it")
	sm.chain = 1
	sm.drift_points = 100.0
	sm._end_drift()
	check(sm.chain == 1, "a twitch of a drift is no link")
	sm.events.clear()
	sm._crash("car")
	check(sm.chain == 0 and sm.chain_mult() == 1 and sm.events.any(func(e): return e[0] == "chain_lost"), "a crash ends the chain")
	var idle = Sim.new()
	idle.setup(7)
	idle.state = Sim.State.RACE
	idle.freeze_time = true
	idle._link(1.0)
	for i in int((Sim.CHAIN_TIME - 0.5) * 60.0):
		idle.traffic.clear()
		idle.v = 0.0
		idle.step(1.0 / 60.0, false, false)
	var held: bool = idle.chain == 1
	for i in 60:
		idle.traffic.clear()
		idle.v = 0.0
		idle.step(1.0 / 60.0, false, false)
	check(held and idle.chain == 0, "so does time without a link")
	# D-920: a table for each car, one for pursuits, none for practice.
	var game = load("res://games/racer/game.gd").new()
	var names := []
	for i in 3:
		game._chosen_car = i
		names.append(game.score_table())
	game._pursuit = true
	names.append(game.score_table())
	game._start_stage = 5
	names.append(game.score_table())
	check(names == ["racer_easy", "racer_normal", "racer_hard", "racer_pursuit", ""], "Turbo Run's tables (%s)" % [names])
	game.free()


## D-921: five drivers ahead in a solo race.
func test_racer_rivals() -> void:
	var Sim = load("res://games/racer/sim.gd")
	var Rivals = load("res://games/racer/rivals.gd")
	var sm = Sim.new()
	sm.setup(7)
	check(sm.rivals.cars.is_empty() and sm.rivals.finish() == 0, "no rivals unless they are asked for (2P, pursuit)")
	sm.setup_rivals(3)
	check(sm.rivals.cars.size() == 5 and sm.rivals.position() == 6, "the player starts sixth")
	check(sm.rivals.next_up().i == 0 and sm.rivals.order() == [4, 3, 2, 1, 0, -1], "Dolly first up, the Duke in the lead")
	sm.state = Sim.State.RACE
	sm.freeze_time = true
	# Past one: paid once, a link of the chain; it can come back, and is not paid again.
	var dolly: Dictionary = sm.rivals.cars[0]
	var before: int = sm.score
	sm.s = float(dolly.s) + 10.0
	sm.events.clear()
	sm.rivals._places()
	check(sm.rivals.position() == 5 and sm.score - before == int(Rivals.PASS_POINTS) and sm.chain == 1, "overtaking pays and chains")
	sm.s = float(dolly.s) - 10.0
	sm.rivals._places()
	check(sm.rivals.position() == 6 and sm.events.any(func(e): return e[0] == "rival_lost"), "it can take its place back")
	sm.s = float(dolly.s) + 10.0
	before = sm.score
	sm.rivals._places()
	check(sm.rivals.position() == 5 and sm.score == before, "the second time pays nothing")
	# Never through each other; the heavy one shoves harder.
	var shove := []
	for i in [0, 1]:
		var r: Dictionary = sm.rivals.cars[i]
		sm.grace_t = 0.0
		sm.v = 60.0
		r.v = 60.0
		r.s = sm.s
		sm.x = 0.0
		r.x = 1.5
		sm.lat_v = 0.0
		sm.rivals._contact(r)
		shove.append(-float(sm.lat_v))
		check(float(r.x) - float(sm.x) > 1.6, "side by side they bounce apart (%d)" % i)
	check(float(shove[1]) > float(shove[0]) * 1.5, "Moose wins a side bump")
	# No rubber band: the same time gone by, whatever the player does.
	var ends := []
	for fast in [30.0, 85.0]:
		var r = Sim.new()
		r.setup(7)
		r.freeze_time = true
		r.setup_rivals(3)
		r.state = Sim.State.RACE
		for i in 60 * 40:
			r.v = fast
			r.s += fast / 60.0
			r.track.ensure(r.s + 1500.0)
			r.rivals.update(1.0 / 60.0)
		ends.append(float(r.rivals.cars[4].s))
	check(absf(float(ends[0]) - float(ends[1])) < 160.0, "the leader keeps its own pace (%s)" % [ends])
	# The finish: the place's bonus. A later start stage: some are already behind.
	for r in sm.rivals.cars:
		r.ahead = int(r.i) == 4
	check(sm.rivals.finish() == 60000 and sm.rivals.place == 2, "second place pays its bonus")
	var late = Sim.new()
	late.setup(7)
	late.setup_rivals(3)
	late.start_at_stage(6)
	check(late.rivals.position() == 3, "at stage 6 two are left to catch (%d)" % late.rivals.position())
	for look in load("res://games/racer/game.gd").RIVAL_LOOKS:
		check(ResourceLoader.exists(look[1]), "livery %s" % look[1])


## D-198: rams only count close together; running into the police slows it.
func test_racer_police_rams() -> void:
	var Sim = load("res://games/racer/sim.gd")
	var dt := 1.0 / 60.0
	# Two rams, then a long pause: the count starts again.
	var a = Sim.new()
	a.setup(7)
	a.state = Sim.State.RACE
	a.freeze_time = true
	a.grace_t = 0.0
	a.police = {"s": a.s - 2.0, "x": a.x, "v": a.v, "state": "chase", "t": 0.0, "hits": 2, "last_hit_t": 0.0, "side": 1.0}
	a.police.t = Sim.HIT_STREAK + 1.0
	a.police.hit_cd = 9.0   # no new ram this step
	a.step(dt, false, false)
	check(int(a.police.get("hits", 0)) == 0, "rams far apart in time don't add up to a bust")
	# Getting well ahead of it clears the count too.
	var b = Sim.new()
	b.setup(7)
	b.state = Sim.State.RACE
	b.freeze_time = true
	b.police = {"s": b.s - Sim.HIT_RESET_GAP - 10.0, "x": b.x, "v": b.v, "state": "chase", "t": 1.0, "hits": 2, "last_hit_t": 0.5, "side": 1.0}
	b.step(dt, false, false)
	check(int(b.police.get("hits", 0)) == 0, "pulling away from the police clears its rams")
	# Running into it from behind: it slows hard, we lose a little.
	var c = Sim.new()
	c.setup(7)
	c.state = Sim.State.RACE
	c.freeze_time = true
	c.grace_t = 0.0
	c.v = 50.0
	c.police = {"s": c.s + Sim.CAR_LEN * 0.6, "x": c.x, "v": 48.0, "state": "chase", "t": 1.0, "side": 1.0}
	c.step(dt, false, false)
	check(float(c.police.v) < 30.0 and c.v > 40.0 and int(c.police.get("hits", 0)) == 0,
		"running into the police car slows it, not a ram (%.0f / %.0f m/s)" % [float(c.police.v), c.v])
	# D-520: and it stays slow for a while (it was back at speed within a second).
	c.police.hit_cd = 9.0
	for i in 60:
		c.traffic.clear()
		c.v = 50.0
		c.step(dt, false, false)
	check(not c.police.is_empty() and float(c.police.v) < 35.0 and float(c.police.s) - c.s < -15.0,
		"a bumped police car is slow to get going again (%.0f m/s, %.0f m behind after 1 s)" % [float(c.police.get("v", 0.0)), c.s - float(c.police.get("s", 0.0))])


## D-364: speeding past another camera during a chase calls backup.
## D-521: three police cars after the player close the road ahead.
func test_racer_roadblock() -> void:
	var dt := 1.0 / 60.0
	var Sim = load("res://games/racer/sim.gd")
	var Tr = load("res://games/racer/track.gd")
	var a = Sim.new()
	a.setup(7)
	a.state = Sim.State.RACE
	a.freeze_time = true
	a.s = 3000.0
	a.track.ensure(6000.0)
	a.v = 50.0
	a.call_police()
	a.call_backup()
	a.step(dt, false, false)
	check(a.roadblock.is_empty(), "two police cars: no roadblock")
	a.call_backup()
	a.step(dt, false, false)
	var rs: float = a.roadblock.get("s", 0.0)
	check(not a.roadblock.is_empty() and rs >= a.s + Sim.ROADBLOCK_AHEAD - 60.0 and not a.track.in_tunnel(rs),
		"three police cars close the road ahead (%.0f m)" % (rs - a.s))
	# Traffic: none appears near it; what reaches it pulls over and stops, apart.
	a.traffic.clear()
	var shown := true
	for n in 400:
		a._spawn_traffic()
	for t in a.traffic:
		shown = shown and absf(float(t.s) - rs) >= Sim.ROADBLOCK_CLEAR
	check(shown, "no traffic appears near the roadblock")
	a.traffic.clear()
	a.police = {}
	a.backup = []
	a.traffic.append({"id": 801, "s": rs - 150.0, "x": Tr.LANES[2], "lane": 2, "v": 34.0, "hue": 0.0, "weave": 0.0, "last_ds": 500.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W})
	a.traffic.append({"id": 802, "s": rs - 165.0, "x": Tr.LANES[2], "lane": 2, "v": 40.0, "hue": 0.0, "weave": 0.0, "last_ds": 480.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W})
	a.traffic.append({"id": 803, "s": rs + 150.0, "x": Tr.LANES[1], "lane": 1, "v": -30.0, "hue": 0.0, "weave": 0.0, "last_ds": 900.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W})
	var apart := true
	for n in 60 * 14:
		a.v = 0.0
		a.s = rs - 500.0
		a._update_traffic(dt)
		for i in a.traffic.size():
			for j in range(i + 1, a.traffic.size()):
				if absf(float(a.traffic[i].s) - float(a.traffic[j].s)) < Sim.CAR_LEN - 0.05 and absf(float(a.traffic[i].x) - float(a.traffic[j].x)) < Sim.CAR_W - 0.05:
					apart = false
	var stopped: bool = a.traffic.size() == 3
	for t in a.traffic:
		var short: float = (rs - float(t.s)) * signf(float(t.v0))
		stopped = stopped and absf(float(t.v)) < 0.5 and short > 20.0 and bool(t.get("blink", false)) 			and absf(float(t.x)) > Tr.ROAD_HALF - Sim.CAR_W
	check(stopped, "traffic reaching the roadblock pulls over to the kerb, hazards on, and stops short of it")
	check(apart, "traffic cars never overlap each other")
	# Through a barrier: it breaks, the car goes on. Into a police car: a crash.
	a.traffic.clear()
	a.s = rs - 6.0
	# D-532: two police cars and two barriers, the lanes drawn at random.
	var rb_lanes: Array = a.roadblock.cops + a.roadblock.barriers
	rb_lanes.sort()
	check(a.roadblock.cops.size() == 2 and a.roadblock.barriers.size() == 2 and rb_lanes == [0, 1, 2, 3],
		"a roadblock is two police cars and two barriers over the four lanes")
	a.roadblock.cops = [0, 3]
	a.roadblock.barriers = [1, 2]
	a.x = Tr.LANES[2]
	a.v = 60.0
	a.grace_t = 0.0
	for n in 20:
		a.step(dt, false, false)
		a.traffic.clear()
	check(bool(a.roadblock.broken[1]) and not bool(a.roadblock.broken[0]) and a.spin_t <= 0.0 and a.s > rs and a.v > 40.0,
		"driving through a barrier breaks it and the car goes on")
	var c = Sim.new()
	c.setup(7)
	c.state = Sim.State.RACE
	c.freeze_time = true
	c.s = 3000.0
	c.track.ensure(6000.0)
	c.place_roadblock(3050.0)
	c.x = Tr.LANES[int(c.roadblock.cops[0])]
	c.v = 60.0
	c.grace_t = 0.0
	for n in 60:
		c.traffic.clear()
		c.step(dt, false, false)
	check(c.spin_t > 0.0 and c.s < 3050.0, "driving into a roadblock's police car is a crash")
	c.spin_t = 0.0
	c.s = 3050.0 + Sim.ROADBLOCK_PAST + 5.0
	c.step(dt, false, false)
	check(c.roadblock.is_empty(), "the roadblock is cleared away once it is passed")
	var layouts := {}
	for n in 40:
		c.place_roadblock(3050.0)
		layouts[str(c.roadblock.cops)] = true
	c.roadblock = {}
	check(layouts.size() >= 4, "roadblocks differ: %d layouts in 40" % layouts.size())
	# D-525: a wrecked speeder with the police car parked in front of it: traffic
	# drives round the pair (or stops), never through them.
	var w = Sim.new()
	w.setup(7)
	w.setup_pursuit(1)
	w.state = Sim.State.RACE
	w.s = 3000.0
	w.x = Tr.LANES[2] + 2.4
	w.v = 0.0
	w.track.ensure(6000.0)
	w.wreck = {"s": w.s - Sim.ARREST_AHEAD, "x": Tr.LANES[2], "v": 0.0, "sway": 0.0, "side": 1.0, "car": 1}
	w.arrest = {"phase": "fined", "t": 0.0, "pass": 1.0}
	w.traffic.clear()
	w.traffic.append({"id": 811, "s": w.s - 58.0, "x": Tr.LANES[2], "lane": 2, "v": 30.0, "hue": 0.0, "weave": 0.0, "last_ds": -58.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W})
	var through := false
	var car811: Dictionary = w.traffic[0]
	for n in 60 * 20:
		w.arrest.t = 0.0   # held in the fine
		w.v = 0.0
		w._update_traffic(dt)
		for ob in [[w.s, w.x, Sim.CAR_LEN], [float(w.wreck.s), float(w.wreck.x), Sim.CAR_W]]:
			if absf(float(car811.s) - float(ob[0])) < Sim.CAR_LEN - 0.1 and absf(float(car811.x) - float(ob[1])) < (float(ob[2]) + Sim.CAR_W) * 0.5 - 0.1:
				through = true
	check(not through, "traffic never drives through a wrecked speeder or the police car parked at it (D-525)")
	check(float(car811.s) > w.s + 10.0 or absf(float(car811.v)) < 1.0, "it drives round them, or stops short (%.0f m past, %.0f m/s)" % [float(car811.s) - w.s, float(car811.v)])


func test_racer_police_backup() -> void:
	var Sim = load("res://games/racer/sim.gd")
	var dt := 1.0 / 60.0
	# A camera passed too fast while chased: one more car, up to MAX_POLICE.
	var a = Sim.new()
	a.setup(7)
	a.state = Sim.State.RACE
	a.freeze_time = true
	a.autopilot = true
	a.call_police()
	a.track.ensure(20000.0)
	var trap_s := float(a.track.next_trap(0.0).s)
	for n in Sim.MAX_POLICE + 1:
		a.s = trap_s - 1.0   # the same camera again, as if it were the next one
		a._trap_passed = -1.0
		a.v = 70.0
		a.step(dt, false, false)
		a.step(dt, false, false)
	check(a.police_cars().size() == Sim.MAX_POLICE, "each camera passed too fast adds a police car, up to %d (%d)" % [Sim.MAX_POLICE, a.police_cars().size()])
	# The second car comes alongside on the other side from the lead.
	var b = Sim.new()
	b.setup(7)
	b.state = Sim.State.RACE
	b.freeze_time = true
	b.autopilot = true
	b.v = 50.0
	b.call_police()
	b.call_backup()
	b.police.s = b.s - 30.0
	b.backup[0].s = b.s - 45.0
	for n in 60 * 3:
		b.v = 45.0   # a steady cruise the police can keep up with
		b.police.hit_cd = 9.0   # no rams meanwhile (a ram now sets the police car back, D-523)
		b.step(dt, false, false)
	check(b.backup.size() == 1 and b.police.state == "chase" and b.backup[0].state == "chase", "both cars are chasing")
	var lead_ds: float = float(b.police.s) - b.s
	var flank_ds: float = float(b.backup[0].s) - b.s
	var lead_dx: float = float(b.police.x) - b.x
	var flank_dx: float = float(b.backup[0].x) - b.x
	check(lead_ds > -6.0 and flank_ds > -6.0 and lead_dx * flank_dx < 0.0 and absf(flank_dx) > Sim.CAR_W,
		"the lead and the second car are alongside, one on each side (%.1f / %.1f m back, %.1f / %.1f m across)" % [lead_ds, flank_ds, lead_dx, flank_dx])
	# A third car tails behind.
	b.call_backup()
	b.backup[1].s = b.s - 40.0
	for n in 60 * 4:
		b.v = 45.0
		b.police.hit_cd = 9.0   # no rams meanwhile
		b.step(dt, false, false)
	var tail_ds: float = float(b.backup[1].s) - b.s
	check(b.backup.size() == 2 and tail_ds < -5.0 and tail_ds > -16.0, "the third car tails behind (%.1f m)" % tail_ds)
	# Touching a backup car, or steering into the lead's side, is the
	# player's bump: the police car slows, and it isn't a ram.
	var tail_v: float = b.backup[0].v
	b.backup[0].s = b.s - Sim.CAR_LEN * 0.7
	b.backup[0].x = b.x
	b.backup[0].hit_cd = 0.0
	b.police.hit_cd = 9.0
	b.grace_t = 0.0
	b.step(dt, false, false)
	check(float(b.backup[0].v) < tail_v * 0.6 and int(b.backup[0].get("hits", 0)) == 0,
		"bumping a backup car slows it (%.0f -> %.0f m/s)" % [tail_v, float(b.backup[0].v)])
	var s2 = Sim.new()
	s2.setup(7)
	s2.state = Sim.State.RACE
	s2.freeze_time = true
	s2.grace_t = 0.0
	s2.v = 50.0
	s2.lat_v = 4.0
	s2.police = {"s": s2.s - 1.0, "x": s2.x + 1.7, "v": 50.0, "state": "chase", "t": 30.0, "caught": true, "side": 1.0}
	s2.step(dt, false, false)
	check(float(s2.police.v) < 30.0 and int(s2.police.get("hits", 0)) == 0,
		"steering into the police car's side slows it, not a ram (%.0f m/s)" % float(s2.police.v))
	# D-372: two police cars that touch collide: both slow, the one behind more.
	var k2 = Sim.new()
	k2.setup(7)
	k2.state = Sim.State.RACE
	k2.freeze_time = true
	k2.v = 50.0
	k2.police = {"s": k2.s - 60.0, "x": k2.x, "v": 50.0, "state": "chase", "t": 30.0, "caught": true, "side": 1.0}
	k2.backup = [{"s": k2.s - 60.0 - Sim.CAR_LEN * 0.6, "x": k2.x + 0.3, "v": 58.0, "state": "chase", "t": 30.0, "caught": true}]
	k2.step(dt, false, false)
	var clashed := false
	for e in k2.events:
		if e[0] == "police_clash":
			clashed = true
	check(clashed and float(k2.backup[0].v) < 40.0 and float(k2.police.v) < 50.0 and float(k2.police.v) > float(k2.backup[0].v),
		"police cars collide and slow down, the one behind more (%.0f / %.0f m/s)" % [float(k2.police.v), float(k2.backup[0].v)])
	check(absf(float(k2.police.x) - float(k2.backup[0].x)) > 1.5, "the collision shoves them apart")
	# Losing one car isn't an escape while another still chases.
	var c = Sim.new()
	c.setup(7)
	c.state = Sim.State.RACE
	c.freeze_time = true
	c.v = 60.0
	c.police = {"s": c.s - 2.0, "x": c.x + 2.8, "v": c.v, "state": "chase", "t": 30.0, "caught": true, "side": 1.0}
	c.backup = [{"s": c.s - Sim.ESCAPE_GAP - 30.0, "x": c.x, "v": 0.0, "state": "chase", "t": 30.0, "caught": true,
		"lose_t": Sim.ESCAPE_TIME}]
	c.step(dt, false, false)
	var escaped := false
	for e in c.events:
		if e[0] == "police_escape":
			escaped = true
	check(not escaped and c.police.state == "chase" and c.backup[0].state == "giveup", "one car lost, one still chasing: no escape yet")
	# A bust: one car makes it, the other stops behind; both leave afterwards.
	var d = Sim.new()
	d.setup(7)
	d.state = Sim.State.RACE
	d.freeze_time = true
	d.v = 0.0
	d.police = {"s": d.s - 3.0, "x": d.x + 2.8, "v": 0.0, "state": "chase", "t": 30.0, "caught": true, "side": 1.0}
	d.backup = [{"s": d.s - 10.0, "x": d.x, "v": 0.0, "state": "chase", "t": 30.0, "caught": true}]
	d.step(dt, false, false)
	check(d.police.state == "bust" and not d.police.get("wing", false) and d.backup[0].state == "bust" and d.backup[0].get("wing", false),
		"busted: one car makes the bust, the other stops behind")
	var fines := 0
	for n in 60 * 30:
		d.step(dt, false, false)
		for e in d.events:
			if e[0] == "busted":
				fines += 1
	check(fines == 1, "one fine for the bust, however many cars (%d)" % fines)
	check(d.busted_t <= 0.0 and d.police_cars().all(func(car: Dictionary) -> bool: return car.state == "leave"),
		"after the fine every car drives off")


## D-383: a remembered window place is used only if it is still reachable.
func test_window_places() -> void:
	var Scr = load("res://core/screens.gd")
	var mons := [Rect2i(0, 0, 1920, 1040), Rect2i(1920, 0, 1280, 984)]
	var a: Array = Scr.parse_place("100,80,1280,720,0", mons)
	check(a.size() == 2 and a[0] == Rect2i(100, 80, 1280, 720) and a[1] == false, "window place: read back")
	check(Scr.parse_place("2200,50,800,600,1", mons)[1] == true, "window place: maximised, on the second monitor")
	check(Scr.parse_place("5000,80,1280,720,0", mons).is_empty(), "window place: off every monitor is ignored")
	check(Scr.parse_place("100,-700,1280,720,0", mons).is_empty(), "window place: title bar above the screen is ignored")
	check(Scr.parse_place("100,80,10,10,0", mons).is_empty() and Scr.parse_place("", mons).is_empty()
		and Scr.parse_place("a,b,c,d,e", mons).is_empty(), "window place: nonsense is ignored")


## D-379: the first-run controls setup, page by page.
func test_setup_wizard() -> void:
	var Setup = load("res://shell/modes/setup.gd")
	var w = Setup.new()
	w.feed("key:X")
	check(w.stage == "step" and w.step == 0, "setup: any key leaves the intro")
	w.feed("key:Escape")
	check(w.step == 0 and w.picked.is_empty(), "setup: a required button can't be skipped")
	w.feed("key:A")
	w.feed("key:A")
	check(w.step == 1 and w.picked.size() == 1, "setup: a key already used is refused")
	w.feed("key:D")
	w.feed("key:Space")
	check(w.picked.get(&"launch", "") == "key:Space" and not w.picked.has(&"start"), "setup: START is stored as launch")
	w.feed("key:Q")
	w.feed("key:Escape")
	check(w.step == 5 and w.skipped == [&"magna_r"] and w.picked.get(&"magna_l", "") == "key:Q", "setup: an optional button can be skipped")
	w.feed("joy:3")
	check(w.stage == "magna" and w.picked.get(&"exit", "") == "joy:3", "setup: a skipped magna save shows the note")
	w.feed("key:X")
	check(w.stage == "done" and w.feed("key:X"), "setup: the last page ends it")
	w.free()
	var w2 = Setup.new()
	w2.feed("key:X")
	for b in ["key:A", "key:D", "key:Space", "key:Q", "key:E", "key:Backspace"]:
		w2.feed(b)
	check(w2.stage == "done", "setup: with both magna saves set there is no note")
	w2.free()
	# Single screen: a gamepad has a fixed layout, so it skips the setup.
	var w3 = Setup.new()
	w3.fixed_pad = true
	w3.feed("joy:0")
	check(w3.stage == "done" and w3.pad_only and w3.picked.is_empty(), "setup: single screen, a gamepad skips to the end")
	w3.free()
	var w4 = Setup.new()
	w4.fixed_pad = true
	w4.feed("key:X")
	w4.feed("joy:0")
	check(w4.step == 0 and w4.picked.is_empty(), "setup: single screen, only keys can be set")
	w4.free()


## D-362: every radio station has a song, a title, a credit, a frequency and
## a join point, and both of Tilt Breaker's gameplay tracks are there.
## D-908: the lance's bomb: a beam ahead of it.
func _check_lance_bomb() -> void:
	var Sim = load("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	var s = Sim.new()
	s.jet = "lance"
	s.setup(3)
	s.jet = "lance"
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		s.step(dt, false, false)
	s._wave_i = 9999
	s._flank_t = 9999.0
	s.auto_fire = false
	s.player_x = 0.0
	var ahead: Dictionary = s._spawn("fighter", Vector2(0.3, -3.0), "line", {"speed": 0.0, "hp": 500})
	var aside: Dictionary = s._spawn("fighter", Vector2(4.0, -3.0), "line", {"speed": 0.0, "hp": 500})
	s._aimed(Vector2(3.0, -4.0), Vector2(3.0, 4.0), 2.0)
	var had: int = s.bombs
	s.step(dt, false, false, true)
	check(s.bombs == had - 1 and s.cur.lance_t > 0.0 and s.bomb_t == 0.0, "D-908: the lance's bomb is a beam: no climb")
	check(s.bullets.is_empty(), "every bullet goes as it starts")
	s.step(dt, false, false)
	check(not s.enemies.has(ahead) and s.enemies.has(aside) and int(aside.hp) == int(aside.max_hp), "it burns what is ahead and leaves what is to the side")
	s.step(dt, false, false, true)
	check(s.bombs == had - 1, "one at a time")
	var x0: float = s.player_x
	for i in 30:
		s.step(dt, false, true)
	check(s.player_x > x0 + 0.5, "and it steers while it burns")
	for i in int(Sim.LANCE_TIME / dt):
		s.step(dt, false, false)
	check(s.cur.lance_t == 0.0 and s.safe_t > 0.0, "it ends, the jet safe a moment longer")
	# Held on a boss all along it takes LANCE_BOSS of it.
	s.enemies.clear()
	s.player_x = 0.0
	s.player_vx = 0.0
	var big: Dictionary = s._spawn("fighter", Vector2(0.0, -3.0), "line", {"speed": 0.0, "hp": 3000})
	big.boss = true
	big.hp = 3000
	big.max_hp = 3000
	s.cur.lance_t = Sim.LANCE_TIME
	for i in int(Sim.LANCE_TIME / dt) + 2:
		s._lance_beam(dt)
		s.cur.lance_t = maxf(0.0, s.cur.lance_t - dt)
	check(absf(3000.0 * (1.0 - Sim.LANCE_BOSS) - float(big.hp)) < 12.0, "a boss held in it all along loses %d %% (%d left of 3000)" % [int(Sim.LANCE_BOSS * 100), int(big.hp)])
	var e = Sim.new()
	e.setup(3)
	check(str(Sim.JETS[e.jet].bomb) == "blast", "the first jet's bomb is the blast")


func test_shmup_bomb_wipe() -> void:
	_check_lance_bomb()
	var Sim = load("res://games/shmup/sim.gd")
	# D-665: a boss lets go a P at each third of its life lost.
	var bp = Sim.new()
	bp.setup(3)
	bp.pickups.clear()
	var fake := {"id": 1, "kind": "battleship", "boss": true, "entering": false, "hp": 300, "max_hp": 300, "flash": 0.0,
		"pos": Vector2(0, -3), "score": 0, "ground": true, "medals": 0, "group": 0}
	bp.enemies.append(fake)
	bp._hurt(fake, 99)
	var p0: int = bp.pickups.size()
	bp._hurt(fake, 2)
	var p1: int = bp.pickups.size()
	bp._hurt(fake, 100)
	check(p0 == 0 and p1 == 1 and bp.pickups.size() == 2 and Sim.GUNS.has(str(bp.pickups[0].kind)),
		"D-665, D-897: a boss drops a gun at each third of its life lost (%d, %d, %d)" % [p0, p1, bp.pickups.size()])
	# D-663: stage 6 played with nothing shot down: never more than two big planes at once.
	var bg = Sim.new()
	bg.setup(3, "hard", 6)
	bg.god = true
	var most := 0
	for i in 60 * 70:
		bg.step(1.0 / 60.0, false, false)
		var n := 0
		for e in bg.enemies:
			n += 1 if str(e.kind) in Sim.BIG_KINDS else 0
		most = maxi(most, n)
	check(most == 2, "D-663: stage 6: at most two big planes on screen (%d)" % most)
	# D-658: big planes come alone or as a pair of one kind at one moment, then 9 s without another.
	for si in Sim.STAGES.size():
		var last_t := -99.0
		var last_kind := ""
		var ok := true
		for wv in Sim.STAGES[si].waves:
			if str(wv[1]) in ["bomber", "raider"]:
				var t := float(wv[0])
				var pair: bool = is_equal_approx(t, last_t) and str(wv[1]) == last_kind
				ok = ok and (pair or t - last_t >= (9.0 if si >= 2 else 0.0) or si < 2)
				if si >= 2 and not pair and t - last_t < 4.0:
					ok = false
				last_t = t
				last_kind = str(wv[1])
		check(ok, "stage %d: its big planes are spaced out (D-658)" % (si + 1))
	var b = Sim.new()
	b.setup(3)
	b.enemies.clear()
	for k in ["fighter", "heli", "tank", "artillery", "drone", "bomber", "raider"]:
		var e: Dictionary = b._spawn(k, Vector2(0.0, -2.0), "line")
		e.hp = int(e.hp) * 3   # a late stage's toughness
		e.entering = false
	b.bullets.append({"id": 9000, "pos": Vector2(0, 0), "vel": Vector2(0, 1), "r": 0.1, "kind": 0})
	b._bomb_blast()
	var left := []
	for e in b.enemies:
		left.append(str(e.kind))
	left.sort()
	check(left == ["bomber", "raider"] and b.bullets.is_empty(),
		"D-657: a bomb wipes bullets and all but the big ones, however tough (%s left)" % [left])


func test_well_sim() -> void:
	var Sim = load("res://games/well/sim.gd")
	var dt := 1.0 / 60.0
	# Every well has the right number of rim points, all different, inside the frame.
	for i in Sim.WELLS.size():
		var def: Array = Sim.WELLS[i]
		var pts: PackedVector2Array = Sim.web_points(str(def[0]), int(def[1]), bool(def[2]))
		var apart := true
		var inside := true
		for a in pts.size():
			inside = inside and pts[a].length() < 1.5
			for b in a:
				apart = apart and pts[a].distance_to(pts[b]) > 0.08
		check(pts.size() == int(def[1]) + (0 if bool(def[2]) else 1) and apart and inside,
			"well %s: %d rim points, apart and inside" % [def[0], pts.size()])
	var w = Sim.new()
	w.setup(3)
	check(w.phase == "intro" and w.lanes == 12 and w.closed, "well 1: a closed ring of 12, with an intro")
	w._wave = [[9999.0, "crawler", 0]]   # (nothing comes up, and the well is not clear)
	# Steps: one a press, round the ring; held, it keeps going.
	w.step(dt, true, false, false)
	check(w.lane == 11, "a press to the left steps one lane, round the ring (lane %d)" % w.lane)
	for i in 30:
		w.step(dt, true, false, false)
	check(w.lane < 9, "held, it keeps stepping (lane %d)" % w.lane)
	w.step(dt, false, false, false)
	# FLIP: both together, to the lane opposite; the first button's own step is undone.
	w.lane = 2
	w.step(dt, false, true, false)
	w.step(dt, true, true, false)
	check(w.lane == 8, "both flippers: the lane opposite the one it was in (lane %d)" % w.lane)
	w.step(dt, false, false, false)
	for i in 120:
		w.step(dt, false, false, false)
	check(w.phase == "play", "the intro ends by itself")
	# A crawler in its lane is shot (the gun fires by itself), leaves a core; a dive takes it.
	w.enemies.clear()
	w.cores.clear()
	var c: Dictionary = w._add_enemy("crawler", w.lane, 0.5)
	var killed := false
	for i in 60:
		w.step(dt, false, false, false)
		for e in w.events:
			killed = killed or (e[0] == "enemy_dead" and e[1] == c.id)
	check(killed and w.cores.size() == 1 and w.score == 100, "its own gun kills a crawler: 100, and a core (score %d)" % w.score)
	w.dive = 1.0
	w.step(dt, false, false, true)
	check(w.dive_t >= 0.0, "LAUNCH with a full charge: a dive")
	for i in 60:
		w.step(dt, false, false, false)
	check(w.cores.is_empty() and w.mult == 2 and w.dive_t < 0.0, "the dive takes the core: multiplier 2 (%d)" % w.mult)
	# The multiplier runs down.
	for i in int(Sim.MULT_HOLD / dt) + 5:
		w.step(dt, false, false, false)
	check(w.mult == 1, "no core for a while: the multiplier drops")
	# No charge: no dive.
	w.dive = 0.2
	w.step(dt, false, false, true)
	check(w.dive_t < 0.0, "no dive without a full charge")
	w.step(dt, false, false, false)
	# A crawler that reaches the rim walks round it to the rider, and that costs a life...
	w.enemies.clear()
	w.safe_t = 0.0
	var far: int = (w.lane + 3) % w.lanes
	var walker: Dictionary = w._add_enemy("crawler", far, 0.01)
	var lives0: int = w.lives
	for i in 240:
		w.step(dt, false, false, false)
		if not w.alive:
			break
	check(str(walker.state) != "rim" and w.lives == lives0 - 1 and not w.alive,
		"a rim walker reaches the rider: a life (%d -> %d), and it falls back in" % [lives0, w.lives])
	for i in 240:
		w.step(dt, false, false, false)
	check(w.alive and w.dive == 1.0, "the rider is back, with a full charge")
	# ...unless the rider surfaces from a dive beside it.
	w.enemies.clear()
	w.safe_t = 0.0
	w.dive = 1.0
	var beside: Dictionary = w._add_enemy("crawler", (w.lane + 1) % w.lanes, 0.0)
	beside.state = "rim"
	beside.t = 9.0
	beside["life"] = 9.0
	w.step(dt, false, false, true)
	var burst := false
	for i in 70:
		w.step(dt, false, false, false)
		for e in w.events:
			burst = burst or (e[0] == "enemy_dead" and e[5] == "burst")
	check(burst and w.alive, "surfacing from a dive clears the rim walker beside it")
	# A mine sets off what is round it, and another mine.
	w.enemies.clear()
	w.cores.clear()
	w.mult = 1
	var s0: int = w.score
	w._add_enemy("mine", w.lane, 0.5)
	w._add_enemy("crawler", (w.lane + 1) % w.lanes, 0.55)
	w._add_enemy("mine", (w.lane + 1) % w.lanes, 0.4)
	w._add_enemy("crawler", (w.lane + 2) % w.lanes, 0.45)
	w._add_enemy("crawler", (w.lane + 5) % w.lanes, 0.5)
	var chain := 0
	for i in 40:
		w.step(dt, false, false, false)
		for e in w.events:
			if e[0] == "chain":
				chain = e[1]
	check(chain == 3 and w.enemies.size() == 1 and w.score - s0 == 100 + 200 + 300 + 400,
		"a mine's blast chains: 3 more go, each worth more (%d, +%d)" % [chain, w.score - s0])
	# A twin splits in two.
	w.enemies.clear()
	w._add_enemy("twin", w.lane, 0.5)
	for i in 30:
		w.step(dt, false, false, false)
	var kids := 0
	for e in w.enemies:
		kids += 1 if str(e.kind) == "kid" else 0
	check(kids == 2, "a twin shot: two kids, one each side (%d)" % kids)
	# A bolt coming up the rider's lane costs a life; stepping aside does not.
	w.enemies.clear()
	w.safe_t = 0.0
	w.bolts.append({"id": 9000, "lane": w.lane, "z": 0.05})
	w.step(dt, false, true, false)
	for i in 10:
		w.step(dt, false, false, false)
	check(w.alive, "stepping out of a bolt's lane saves the rider")
	# The well clears when its wave is out and dead; the next well is another shape.
	w._wave.clear()
	w.enemies.clear()
	var cleared := false
	for i in 30:
		w.step(dt, false, false, false)
		for e in w.events:
			cleared = cleared or e[0] == "well_clear"
	check(cleared and w.phase == "warp", "wave out and dead: the well is clear, and it warps")
	for i in int(Sim.WARP_TIME / dt) + 5:
		w.step(dt, false, false, false)
	check(w.well == 2 and w.lanes == int(Sim.WELLS[1][1]), "the next well")
	# The boss: plates in the way; a dive on a plate breaks it, a dive in a gap wounds it.
	var b = Sim.new()
	b.setup(3, "arcade", Sim.BOSS_EVERY)
	check(not b.boss.is_empty() and b._wave.is_empty(), "every tenth well has a boss, and no wave")
	for i in 100:
		b.step(dt, false, false, false)
	b.boss.spawn_t = 999.0
	b.boss.turn = 999.0   # it stands still for the test
	b.enemies.clear()
	var hp0: int = b.boss.hp
	var plate: int = b._plate_at(b.lane)
	for i in 120:
		b.step(dt, false, false, false)
	check(int(b.boss.plates[plate]) == 0, "its own gun breaks the plate over the lane")
	b.dive = 1.0
	b.step(dt, false, false, true)
	for i in 60:
		b.step(dt, false, false, false)
	check(int(b.boss.hp) == hp0 - 1 and int(b.boss.plates[plate]) == 2, "a dive through the gap wounds it, and the gap half shuts")
	b.boss.hp = 1
	b.boss.plates[plate] = 0
	b.dive = 1.0
	b.step(dt, false, false, true)
	var boss_dead := false
	for i in 60:
		b.step(dt, false, false, false)
		for e in b.events:
			boss_dead = boss_dead or e[0] == "boss_dead"
	check(boss_dead and b.boss.is_empty(), "its last wound kills it")
	# RUSH: the clock; a death costs time, not a life. IRON: one life.
	var r = Sim.new()
	r.setup(3, "rush")
	for i in 120:
		r.step(dt, false, false, false)
	r.enemies.clear()
	r.safe_t = 0.0
	var t0: float = r.time_left
	r._die("walker")
	check(r.phase != "over" and t0 - r.time_left >= Sim.RUSH_DEATH_COST - 0.01, "rush: a death costs time, not the game")
	r.time_left = 0.05
	for i in 10:
		r.step(dt, false, false, false)
	check(r.phase == "over", "rush: the clock runs out, the game ends")
	var iron = Sim.new()
	iron.setup(3, "iron")
	iron.safe_t = 0.0
	iron._die("walker")
	check(iron.lives == 0 and iron.phase == "over", "iron: one life")
	# The autopilot plays: it scores, clears wells, and lasts a while.
	var a = Sim.new()
	a.setup(3)
	var steps := 0
	while a.phase != "over" and steps < 60 * 150:
		var inp: Dictionary = a.auto_input()
		a.step(dt, inp.left, inp.right, inp.dive)
		steps += 1
	check(a.well >= 3 and a.score > 5000, "the autopilot reaches well 3 or more (well %d, %d points, %d s)" % [a.well, a.score, steps / 60])
	print("  well autopilot: well %d, score %d, lives %d, best mult %d, %d s" % [a.well, a.score, a.lives, a.best_mult, steps / 60])


func test_music_files() -> void:
	var Racer = load("res://games/racer/game.gd")
	var n: int = Racer.MUSIC_RACE.size()
	check(Racer.SONG_KEYS.size() == n and Racer.SONG_BY.size() == n and Racer.SONG_FREQS.size() == n and Racer.MUSIC_SKIP.size() == n,
		"radio: every list has one entry per station")
	for path in Racer.MUSIC_RACE:
		check(ResourceLoader.exists(path), "radio: %s exists" % path)
	check(ResourceLoader.exists(Racer.MUSIC_PURSUIT), "turbo run: the chase theme exists")   # D-363
	var Breaker = load("res://games/breakout/game.gd")
	for path in [Breaker.MUSIC, Breaker.MUSIC_2, Breaker.MUSIC_B, Breaker.MUSIC_BOSS]:
		check(ResourceLoader.exists(path), "tilt breaker: %s exists" % path)


func test_racer_hd_assets() -> void:
	var Sprites = load("res://games/racer/sprites.gd")
	var missing: Array = []
	for kind in Sprites.KINDS:
		var f: String = Sprites.KINDS[kind][0]
		if not ResourceLoader.exists("res://assets/sprites/racer/hd/%s.png" % f):
			missing.append(f)
	check(missing.is_empty(), "HD sprite cut-outs exist (%s missing)" % ", ".join(missing))
	var Game = load("res://games/racer/game.gd")
	var miss_tex: Array = []
	for lo in Game.HD_TEXTURES:
		if not ResourceLoader.exists(Game.HD_TEXTURES[lo]):
			miss_tex.append(Game.HD_TEXTURES[lo])
	check(miss_tex.is_empty() and Game.HD_TEXTURES.size() == 9, "HD textures exist for all nine models")   # D-432: + the saloon; D-436: + the helicopter
	# D-213: the oncoming horn is synthesised quickly, audible and not clipped flat.
	var hg = Game.new()
	var h_t0 := Time.get_ticks_msec()
	var horns: Array = []
	for pat in Game.HORN_PATTERNS:
		horns.append(hg._horn_wav(pat))
	var h_ms := Time.get_ticks_msec() - h_t0
	var h_ok := true
	for i in horns.size():
		var hw: AudioStreamWAV = horns[i]
		var peak := 0
		for j in range(0, hw.data.size(), 64):
			peak = maxi(peak, absi(hw.data.decode_s16(j)))
		h_ok = h_ok and peak > 16000 and hw.get_length() > 0.5
		if OS.has_environment("PG_HORN_OUT"):
			hw.save_to_wav(OS.get_environment("PG_HORN_OUT") + "/horn_%d.wav" % i)
	hg.free()
	check(h_ok and h_ms < 1500, "oncoming horns synthesise (%d ms) and are audible" % h_ms)
	# D-216: areas per stage, and the city's sidewalk barrier.
	var TrackA = load("res://games/racer/track.gd")
	var seq: Array = []
	for k in range(1, 14):
		seq.append(TrackA.stage_area(k))
	check(seq == ["beach", "beach", "forest", "forest", "desert", "desert", "city", "city", "fields", "fields", "snow", "snow", "snow"],
		"areas by stage (D-225, D-519: %s)" % ", ".join(seq))
	var SimA = load("res://games/racer/sim.gd")
	var cs = SimA.new()
	cs.setup(5)
	cs.state = SimA.State.RACE
	cs.s = 6.0 * SimA.CHECKPOINT_EVERY + 500.0   # stage 7: the city (D-519)
	cs.track.ensure(cs.s + 600.0)
	cs.x = 20.0
	cs.v = 30.0
	cs.step(1.0 / 60.0, false, false)
	check(cs.track.area_at(cs.s) == "city" and cs.x <= TrackA.CITY_WALL, "in town the car is held off the sidewalk (x %.1f)" % cs.x)
	var nb := 0
	for o in cs.track.objects_between(cs.s - 200.0, cs.s + 400.0):
		if o.kind == "building":
			nb += 1
	# D-514: an urban motorway: walls, overpasses clear of the tunnels, tunnels in town.
	cs.track.ensure(8.0 * SimA.CHECKPOINT_EVERY)
	var city_tunnels := 0
	var over_ok := true
	for tv in cs.track.tunnels:
		if cs.track.area_at(tv.x) == "city":
			city_tunnels += 1
	for ov in cs.track.overpasses:
		if cs.track.in_tunnel(ov - 30.0) or cs.track.in_tunnel(ov + 30.0) or cs.track.area_at(ov) != "city":
			over_ok = false
	check(nb > 10 and cs.track.overpasses.size() >= 5 and over_ok, "the city has buildings (%d) and overpasses (%d), none at a tunnel" % [nb, cs.track.overpasses.size()])
	check(city_tunnels >= 1, "the city has tunnels (%d)" % city_tunnels)
	# D-526: no building stands in a deck's way, however the road bends.
	var deck_clear := true
	for ov in cs.track.overpasses:
		for o in cs.track.objects_between(float(ov) - 300.0, float(ov) + 300.0):
			if o.kind == "building" and cs.track._in_deck(float(ov), float(o.s), float(o.x), float(o.w), float(o.d), float(o.dir)):
				deck_clear = false
	check(deck_clear, "no building stands in the way of an overpass")
	check(is_equal_approx(cs.track.city_wall_h(cs.s), TrackA.CITY_WALL_H) and cs.track.city_wall_h(1000.0) == 0.0, "the city road has walls, the beach none")
	# D-221: the end of the last stage is the finish line.
	var fs = SimA.new()
	fs.setup(4)
	fs.state = SimA.State.RACE
	fs.checkpoints = SimA.FINISH_STAGE - 1
	fs.next_checkpoint = SimA.FINISH_STAGE * SimA.CHECKPOINT_EVERY
	fs.s = fs.next_checkpoint - 5.0
	fs.track.ensure(fs.s + 800.0)
	fs.traffic.clear()
	fs.v = 40.0
	fs.time_left = 12.0
	var score0: int = fs.score
	var fin_ev := false
	for i in 900:
		fs.traffic.clear()
		fs.step(1.0 / 60.0, false, false)
		for e in fs.events:
			if e[0] == "finish":
				fin_ev = true
		if fs.done:
			break
	check(fs.finished and fin_ev and fs.done and fs.time_bonus == 12 * SimA.TIME_BONUS_PER_S
		and fs.score - score0 >= SimA.FINISH_BONUS + fs.time_bonus,
		"crossing the end of stage %d finishes the race with the bonuses" % SimA.FINISH_STAGE)
	# D-223: slow crashes only slow you; traffic behind waits; none past the finish.
	var sb = SimA.new()
	sb.setup(4)
	sb.state = SimA.State.RACE
	sb.s = 1000.0
	sb.track.ensure(2000.0)
	sb.traffic.clear()
	sb.x = TrackA.LANES[3]
	sb.v = 20.0   # about 38 mph
	sb.traffic.append({"id": 900, "s": sb.s + 3.0, "x": TrackA.LANES[3], "lane": 3, "v": 5.0, "hue": 0.0,
		"weave": 0.0, "last_ds": 6.0, "kind": "truck", "len": SimA.TRUCK_LEN, "w": SimA.TRUCK_W})
	sb.step(1.0 / 60.0, false, false)
	check(sb.spin_t <= 0.0 and not sb.flipping and sb.v < 20.0, "a slow knock into a truck only slows the car (%.1f m/s)" % sb.v)
	var sw = SimA.new()
	sw.setup(4)
	sw.state = SimA.State.RACE
	sw.s = 1000.0
	sw.track.ensure(2000.0)
	sw.traffic.clear()
	sw.x = TrackA.LANES[3]
	sw.v = 0.0
	sw.spin_t = 2.5
	sw.traffic.append({"id": 901, "s": sw.s - 60.0, "x": TrackA.LANES[3], "lane": 3, "v": 35.0, "v0": 35.0, "hue": 0.0,
		"weave": 0.0, "last_ds": -60.0, "kind": "car", "len": SimA.CAR_LEN, "w": SimA.CAR_W})
	for i in 150:
		sw.spin_t = maxf(sw.spin_t, 1.0)
		sw.v = 0.0
		sw._update_traffic(1.0 / 60.0)
	var waiter: Dictionary = sw.traffic[0] if not sw.traffic.is_empty() else {}
	check(not waiter.is_empty() and float(waiter.v) < 1.0 and sw.s - float(waiter.s) > SimA.CAR_LEN,
		"traffic behind a crash stops and waits")
	# D-460: PURSUIT. The road loops: after the twelve stages (D-519), the forest, then
	# the beach of stage 1 again; no finish town.
	var lt = TrackA.new()
	lt.loop = true
	check(lt.area_of_stage(12) == "snow" and lt.area_of_stage(13) == "forest" and lt.area_of_stage(14) == "beach"
		and lt.area_of_stage(26) == "forest" and lt.area_of_stage(27) == "beach" and lt.finish_s() == 0.0,
		"pursuit: the stages loop (snow, forest, back to the beach), no finish")
	var pu = SimA.new()
	pu.setup(4)
	pu.setup_pursuit(1)
	pu.state = SimA.State.RACE
	check(pu.pursuit and is_equal_approx(pu.time_left, SimA.PURSUIT_TIME) and not pu.speeder.is_empty()
		and float(pu.speeder.s) - pu.s > 500.0 and is_equal_approx(pu.top_speed(), float(SimA.PURSUIT_CAR.top)),
		"pursuit: the police car, 90 s, the speeder well up the road")
	# Close in: the chase comes on, and the speeder stays close ahead (on
	# screen) while we keep after it.
	pu.s = float(pu.speeder.s) - 140.0
	pu.x = float(pu.speeder.x)
	pu.v = 75.0
	pu.gear = SimA.Gear.HIGH
	pu.autopilot = true
	var max_gap := 0.0
	var on_t := -1.0
	for i in 1500:
		pu.traffic.clear()
		pu.pickups.clear()
		pu.step(1.0 / 60.0, false, false)
		if pu.engaged and on_t < 0.0:
			on_t = i / 60.0
		if on_t >= 0.0 and not pu.speeder.is_empty():
			max_gap = maxf(max_gap, pu.speeder_gap())
	check(pu.time_left > SimA.PURSUIT_TIME + SimA.REACH_TIME - 30.0, "pursuit: reaching the speeder extends the clock (D-465)")
	check(on_t >= 0.0 and pu.engaged and max_gap < SimA.STAY_GAP + 50.0 and pu.spin_t <= 0.0,
		"pursuit: within range the chase is on and the speeder stays in sight ahead (gap up to %.0f m)" % max_gap)
	# D-530: the police car in front of it and in its way: it swerves round.
	var bx = SimA.new()
	bx.setup(4)
	bx.setup_pursuit(1)
	bx.state = SimA.State.RACE
	bx.engaged = true
	bx.gear = SimA.Gear.HIGH
	bx.speeder.s = bx.s + 300.0
	bx.speeder.v = 70.0
	bx.s = float(bx.speeder.s) + 9.0
	bx.x = float(bx.speeder.x)
	bx.v = 66.0
	var lane0 := int(bx.speeder.lane)
	var hits0 := float(bx.speeder.dmg)
	for i in 90:
		bx.traffic.clear()
		bx.pickups.clear()
		bx.x = SimA.Track.LANES[lane0]
		bx.v = 66.0
		bx.step(1.0 / 60.0, false, false)
	check(not bx.speeder.is_empty() and int(bx.speeder.lane) != lane0 and absf(float(bx.speeder.x) - bx.x) > SimA.CAR_W
		and is_equal_approx(float(bx.speeder.dmg), hits0),
		"pursuit: a speeder with the police car in front of it swerves round, without a bump (D-530)")
	# D-534: damage mends down to the threshold below it, never across.
	var hl = SimA.new()
	hl.setup(4)
	hl.setup_pursuit(1)
	hl.state = SimA.State.RACE
	hl.speeder.dmg = 0.55
	hl.speeder.calm = 99.0
	for i in 1200:
		hl.traffic.clear()
		hl.pickups.clear()
		hl.time_left = 60.0
		hl.step(1.0 / 60.0, false, false)
	var held_at: float = hl.speeder.dmg
	hl.speeder.dmg = 0.2
	for i in 1200:
		hl.traffic.clear()
		hl.pickups.clear()
		hl.time_left = 60.0
		hl.step(1.0 / 60.0, false, false)
	check(is_equal_approx(held_at, 0.5) and float(hl.speeder.dmg) < 0.01,
		"pursuit: damage mends to the threshold below it and no further (55 %% -> %.0f %%; D-534)" % (held_at * 100.0))
	# D-531: a crash costs the police car points, never below 0.
	var pn = SimA.new()
	pn.setup(4)
	pn.setup_pursuit(1)
	pn.state = SimA.State.RACE
	pn._add_score(8000.0 - pn.score)
	var before_pen: int = pn.score
	pn._crash("car")
	var after_one: int = pn.score
	pn.spin_t = 0.0
	pn._crash("car")
	check(before_pen - after_one == int(SimA.CRASH_PENALTY) and pn.score == 0,
		"pursuit: a crash costs points, and the score stops at 0 (D-531)")
	var np_ = SimA.new()
	np_.setup(4)
	np_.state = SimA.State.RACE
	np_._add_score(8000.0)
	var race_before: int = np_.score
	np_._crash("car")
	check(np_.score == race_before, "a crash costs no points in a race")
	# D-463: flat out we gain on it slowly; with nitro, much faster.
	var gains := []
	for boost in [false, true]:
		var gq = SimA.new()
		gq.setup(4)
		gq.setup_pursuit(1)
		gq.state = SimA.State.RACE
		# On a straight stretch (the test's autopilot is no drifter).
		gq.track.ensure(30000.0)
		var st := 1000.0
		while st < 28000.0:
			var straight := true
			for k in 26:
				if absf(gq.track.curvature(st + k * 20.0)) > 0.0025:
					straight = false
					break
			if straight:
				break
			st += 50.0
		gq.speeder.s = st + 85.0
		gq.s = st
		gq.x = float(gq.speeder.x)
		gq.v = 80.0
		gq.gear = SimA.Gear.HIGH
		gq.autopilot = true
		for i in 60:   # into the chase
			gq.traffic.clear()
			gq.pickups.clear()
			gq.step(1.0 / 60.0, false, false)
		var g0: float = gq.speeder_gap()
		if boost:
			gq.boosting = true
			gq.boost_t = SimA.NITRO_TIME
		for i in 120:
			gq.traffic.clear()
			gq.pickups.clear()
			gq.step(1.0 / 60.0, false, false)
		gains.append(g0 - gq.speeder_gap())
	check(float(gains[0]) > 5.0 and float(gains[1]) > float(gains[0]) * 1.8,
		"pursuit: flat out the police car gains on the speeder (%.0f m in 2 s), with nitro much faster (%.0f m)" % [gains[0], gains[1]])
	# D-496: left alone, its damage slowly goes down (after a short wait).
	var he = SimA.new()
	he.setup(7)
	he.setup_pursuit(1)
	he.state = SimA.State.RACE
	he.speeder.dmg = 0.7   # (D-534: clear of a threshold)
	he.speeder.calm = 0.0
	var heal_wait := 0.0
	for i in 600:
		he.traffic.clear()
		he.pickups.clear()
		he.s = float(he.speeder.s) - 100.0   # behind it, never touching
		he.step(1.0 / 60.0, false, false)
		if i == 150:
			heal_wait = float(he.speeder.dmg)
	check(is_equal_approx(heal_wait, 0.7) and float(he.speeder.dmg) < 0.6 and float(he.speeder.dmg) > 0.5,
		"pursuit: a speeder left alone keeps its damage 3 s, then loses it slowly (0.70 to %.2f in 10 s)" % float(he.speeder.dmg))
	# Nitro can't carry the police car far past it.
	pu.s = float(pu.speeder.s) + 15.0
	pu.v = 98.0
	pu.boosting = true
	pu.boost_t = 5.0
	for i in 120:
		pu.traffic.clear()
		pu.step(1.0 / 60.0, false, false)
	check(pu.s - float(pu.speeder.s) < 40.0, "pursuit: nitro doesn't carry the police car far past the speeder")
	# Ramming it wrecks it: BUSTED, more time, the next one up the road.
	pu.autopilot = false
	var t_before: float = pu.time_left
	var rams := 0
	for i in 2400:
		if pu.speeder.is_empty():
			break
		pu.traffic.clear()
		pu.x = float(pu.speeder.x)
		pu.s = minf(pu.s, float(pu.speeder.s) - SimA.CAR_LEN * 0.9)
		pu.v = minf(float(pu.speeder.v), 80.0) + 8.0
		pu.step(1.0 / 60.0, false, false)
		for e in pu.events:
			if e[0] == "speeder_hit":
				rams += 1
	var busted_ok: bool = pu.speeder.is_empty() and pu.busts == 1 and not pu.wreck.is_empty() \
		and pu.time_left > t_before + SimA.PURSUIT_BONUS_TIME - 30.0 and rams >= 3
	# D-466: the arrest: we park across in front of it, the fine, the clock
	# stopped meanwhile; then we drive on and the next one is called in.
	var t_arrest: float = pu.time_left
	var fined := false
	var parked_ahead := false
	var clock_held := true
	for i in 1200:
		pu.traffic.clear()
		pu.step(1.0 / 60.0, false, false)
		if not pu.arrest.is_empty():
			clock_held = clock_held and is_equal_approx(pu.time_left, t_arrest)
		for e in pu.events:
			if e[0] == "speeder_fined":
				fined = true
				parked_ahead = not pu.wreck.is_empty() and pu.s > float(pu.wreck.s) + SimA.CAR_LEN and pu.v < 2.0 					and pu.arrest_swing > 0.3
		if not pu.speeder.is_empty():
			break
	check(busted_ok and fined and parked_ahead and clock_held and pu.arrest.is_empty() and not pu.speeder.is_empty()
		and float(pu.speeder.s) - pu.s > 600.0 and float(pu.speeder.dmg) == 0.0,
		"pursuit: rams wreck the speeder (%d rams); we park across in front, fine it, drive on; the next one up the road" % rams)
	check(not pu.speeder.is_empty() and float(pu.speeder.top) > float(SimA.CARS[1].top)
		and float(pu.speeder.per_ram) < float(SimA.TARGETS[1].dmg) and int(pu.speeder.paint) >= 0,
		"pursuit: each next speeder is faster and tougher, in a random paint (D-468)")
	# D-452: a fast car catching a slow one in its lane follows it, never
	# through it; one behind a stopped car stops short of it.
	# D-453: with the other lane clear, it changes lanes and passes instead.
	for passing in [false, true]:
		var fo = SimA.new()
		fo.setup(4)
		fo.state = SimA.State.OVER   # traffic moves, nothing spawns
		fo.s = 1000.0
		fo.track.ensure(3000.0)
		fo.x = TrackA.LANES[0]
		fo.v = 0.0
		fo.traffic.clear()
		var cars := [[970, 200.0, 3, 21.0, "truck"], [971, 120.0, 3, 44.0, "car"],
			[972, 400.0, 1, -0.001, "car"], [976, 400.0, 0, -0.001, "car"], [973, 480.0, 1, -34.0, "car"]]
		if not passing:
			cars.append([974, 200.0, 2, 21.0, "car"])   # alongside the truck: no way past
		for c in cars:
			var big: bool = c[4] == "truck"
			fo.traffic.append({"id": c[0], "s": fo.s + c[1], "x": TrackA.LANES[c[2]], "lane": c[2],
				"v": c[3], "v0": c[3], "hue": 0.0, "weave": 0.0, "last_ds": c[1], "kind": c[4],
				"len": SimA.TRUCK_LEN if big else SimA.CAR_LEN, "w": SimA.TRUCK_W if big else SimA.CAR_W})
		var fo_ok := true
		for i in 600:
			for t in fo.traffic:
				t.weave = 0.0
			fo._update_traffic(1.0 / 60.0)
			for a in fo.traffic.size():
				for b in range(a + 1, fo.traffic.size()):
					var ta: Dictionary = fo.traffic[a]
					var tb: Dictionary = fo.traffic[b]
					if absf(float(ta.x) - float(tb.x)) < (float(ta.w) + float(tb.w)) * 0.5 - 0.05 \
							and absf(float(ta.s) - float(tb.s)) < (float(ta.len) + float(tb.len)) * 0.5 - 0.05:
						fo_ok = false
		var by_id := {}
		for t in fo.traffic:
			by_id[int(t.id)] = t
		if passing:
			check(fo_ok and by_id.has(971) and int(by_id[971].lane) == 2 and float(by_id[971].s) > float(by_id[970].s) + 10.0,
				"traffic held up by a slower car changes lanes and passes it, never driving through anything")
		else:
			check(fo_ok and by_id.has(971) and absf(float(by_id[971].v) - 21.0) < 1.5
				and by_id.has(973) and absf(float(by_id[973].v)) < 1.0,
				"traffic with no way past follows a slower car and stops short of stopped ones, never driving through")
	var sf = SimA.new()
	sf.setup(4)
	sf.state = SimA.State.RACE
	sf.s = SimA.FINISH_STAGE * SimA.CHECKPOINT_EVERY - 150.0
	sf.track.ensure(sf.s + 1500.0)
	sf.traffic.clear()
	for i in 200:
		sf._spawn_traffic()
	var past := 0
	for t in sf.traffic:
		if float(t.s) > SimA.FINISH_STAGE * SimA.CHECKPOINT_EVERY:
			past += 1
	check(past == 0 and sf.traffic_target() <= 11, "no traffic spawns past the finish line; at most 11 cars")
	# D-239: a side swipe turns both cars away from each other.
	var sws = SimA.new()
	sws.setup(4)
	sws.state = SimA.State.RACE
	sws.s = 1000.0
	sws.track.ensure(2000.0)
	sws.traffic.clear()
	sws.x = 3.6
	sws.v = 30.0
	sws.traffic.append({"id": 950, "s": sws.s + 0.5, "x": 1.875, "lane": 2, "v": 30.0, "hue": 0.0,
		"weave": 0.0, "last_ds": 0.5, "kind": "car", "len": SimA.CAR_LEN, "w": SimA.CAR_W})
	sws.step(1.0 / 60.0, false, false)
	var tsw: float = float(sws.traffic[0].get("sway", 0.0)) if not sws.traffic.is_empty() else 0.0
	# We're on its right (+x): our nose swings right (negative), its nose left (positive).
	check(sws.sway < -0.1 and tsw > 0.1, "a side swipe turns both cars away from each other (%.2f, %.2f)" % [sws.sway, tsw])
	# D-252: the analog stick steers proportionally.
	var xs: Array = []
	for amt in [0.5, 1.0]:
		var an = SimA.new()
		an.setup(4)
		an.state = SimA.State.RACE
		an.s = 600.0
		an.track.ensure(1500.0)
		an.v = 30.0
		an.gear = SimA.Gear.HIGH
		for i in 30:
			an.traffic.clear()
			an.steer_axis = amt
			an.step(1.0 / 60.0, false, false)
		xs.append(an.x)
	check(xs[0] > 0.05 and xs[1] > xs[0] * 1.3, "half stick steers less than full stick (%.2f vs %.2f m)" % [xs[0], xs[1]])
	# D-258: the accelerator revs on the grid.
	var rg = SimA.new()
	rg.setup(4)
	rg.gas_axis = 0.6
	for i in 60:
		rg.step(1.0 / 60.0, false, false)
	check(rg.state == SimA.State.COUNTDOWN and rg.rpm > 0.5 and rg.rpm < 0.65, "R2 revs on the grid in proportion (rpm %.2f)" % rg.rpm)
	# D-794: a gamepad on one screen: the stick doesn't rev, no throttle without R2.
	var pd = SimA.new()
	pd.setup(4)
	pd.pedal = true
	pd.manual = true
	pd.gas_axis = 0.0
	for i in 60:
		pd.step(1.0 / 60.0, true, false)
	check(pd.rpm < 0.01, "pedal: steering on the grid doesn't rev (rpm %.2f)" % pd.rpm)
	pd.state = SimA.State.RACE
	pd.v = 0.0
	for i in 60:
		pd.step(1.0 / 60.0, false, false)
	check(pd.v < 0.5, "pedal: no automatic throttle (v %.2f)" % pd.v)
	pd.gas_axis = 1.0
	for i in 60:
		pd.step(1.0 / 60.0, false, false)
	check(pd.v > 2.0, "pedal: R2 accelerates (v %.2f)" % pd.v)
	# D-271: oncoming traffic never drives through a crashed car.
	var od = SimA.new()
	od.setup(4)
	od.state = SimA.State.RACE
	od.s = 1000.0
	od.track.ensure(2000.0)
	od.traffic.clear()
	od.x = TrackA.LANES[1]
	od.v = 0.0
	od.traffic.append({"id": 960, "s": od.s + 150.0, "x": TrackA.LANES[1], "lane": 1, "v": -30.0, "v0": -30.0, "hue": 0.0,
		"weave": 0.0, "last_ds": 150.0, "kind": "car", "len": SimA.CAR_LEN, "w": SimA.CAR_W})
	var hit := false
	for i in 600:
		od.spin_t = 1.0
		od.v = 0.0
		od._update_traffic(1.0 / 60.0)
		for t in od.traffic:
			if absf(float(t.s) - od.s) < SimA.CAR_LEN and absf(float(t.x) - od.x) < SimA.CAR_W:
				hit = true
	check(not hit, "oncoming traffic avoids a crashed car instead of driving through it")
	# D-284: 2P input: player 2's actions and keys.
	var CI = load("res://core/cabinet_input.gd")
	check(CI.for_player(&"launch", 1) == &"p2_launch" and CI.for_player(&"launch", 0) == &"launch"
		and CI.P2_ACTIONS.size() == 7 and CI.P2_KEYS.has("p2_fire"), "2P input: player 2's actions and keys")
	# D-219: random weather spells: at least WEATHER_MIN long, suited to the
	# area, different per seed, the same for the same seed.
	var spell_ok := true
	var clear_ok := true
	var firsts := {}
	for sd in range(1, 9):
		var wt = TrackA.new()
		wt.avoid_every = SimA.CHECKPOINT_EVERY
		wt.setup(3)
		wt.weather_seed = sd
		wt.ensure(12.0 * SimA.CHECKPOINT_EVERY)
		wt.weather(12.0 * SimA.CHECKPOINT_EVERY)
		firsts[int(float(wt.spells[0].a))] = true
		for sp in wt.spells:
			spell_ok = spell_ok and float(sp.b) - float(sp.a) >= TrackA.WEATHER_MIN
			var mid := (float(sp.a) + float(sp.b)) * 0.5
			var suits: Array = TrackA.AREA_WEATHER[wt.area_at(mid)]
			spell_ok = spell_ok and (sp.kind in suits or (suits.is_empty() and sp.kind == ""))
			if sp.kind != "":
				var w_mid: Dictionary = wt.weather(mid)
				spell_ok = spell_ok and (not w_mid.is_empty() or wt.area_at(mid) != wt.area_at(float(sp.a)))
		spell_ok = spell_ok and wt.weather(float(wt.spells[0].a) - 10.0).is_empty()
		# D-456: never any weather on the beach or in the desert.
		var sx := 0.0
		while sx < 12.0 * SimA.CHECKPOINT_EVERY:
			if wt.area_w(sx, "beach") + wt.area_w(sx, "desert") > 0.999:
				clear_ok = clear_ok and wt.weather(sx).is_empty()
			sx += 50.0
	check(spell_ok and firsts.size() >= 6, "weather comes in random spells of at least %d m, suited to the area (D-219)" % int(TrackA.WEATHER_MIN))
	check(clear_ok, "no rain, fog or haze on the beach or in the desert (D-456)")


func test_racer_time_of_day() -> void:
	var T = load("res://games/racer/sky.gd")
	var el := func(p: float) -> float: return T.sun_elevation(T.hour_at(p))
	# D-517: a cycle of 6 stages: day 2, sunset 1, night 2, dawn 1.
	var day_ok := true
	for p in [0.0, 0.5, 1.0, 1.5, 1.99, 6.0, 7.0]:
		day_ok = day_ok and el.call(p) > 15.0 and T.night_level(el.call(p)) < 0.01
	check(day_ok, "day lasts 2 stages of the cycle: the sun is well up (D-517)")
	check(el.call(2.0) > 0.0 and el.call(2.0) < 25.0 and el.call(2.7) > 0.0 and el.call(2.7) < 8.0, "sunset lasts 1 stage: the sun is low")
	check(el.call(2.99) < 0.0, "the sun has set by the end of the sunset stage")
	var night_ok := true
	for p in [3.2, 4.0, 4.9, 9.2, 10.0]:
		night_ok = night_ok and T.night_level(el.call(p)) > 0.5
	check(night_ok, "night lasts 2 stages (lights on), and comes round again")
	check(el.call(5.0) < 0.0 and el.call(5.6) > 0.0 and el.call(5.99) > 15.0, "dawn lasts 1 stage: first light, then the sun comes up")
	# One sun: its direction is a single unit vector, ahead of the road at sunset.
	var sd: Vector3 = T.sun_dir(18.0)
	check(is_equal_approx(sd.length(), 1.0) and sd.z < -0.9, "the sun sets ahead of the road's start")
	var md: Vector3 = T.moon_dir(24.0)
	check(md.y > 0.3 and md.z < 0.0, "the moon is up ahead at midnight")
	var a: Dictionary = T.palette(10.0)
	var b: Dictionary = T.palette(10.5)
	check((a.zenith as Color).is_equal_approx(b.zenith) == false and absf((a.zenith as Color).b - (b.zenith as Color).b) < 0.05,
		"the palette changes smoothly with the sun's elevation")


func test_racer_sim() -> void:
	var Sim = load("res://games/racer/sim.gd")
	var dt := 1.0 / 60.0
	# D-317: rear-ending a truck: it's shoved on, the car rolls off beside it, never through it.
	var rt = Sim.new()
	rt.setup(7)
	rt.state = Sim.State.RACE
	rt.time_left = 99.0
	rt.v = 60.0
	rt.x = float(Sim.Track.LANES[3])
	rt.traffic = [{"id": 900, "s": rt.s + 9.0, "x": rt.x, "lane": 3, "v": 22.0, "hue": 0.0, "weave": 0.0,
		"last_ds": 9.0, "kind": "truck", "len": Sim.TRUCK_LEN, "w": Sim.TRUCK_W}]
	var inside := false
	var truck_v0 := 22.0
	var max_tv := 0.0
	for k in 240:
		rt.step(dt, false, false)
		for t in rt.traffic:
			if int(t.id) == 900:
				max_tv = maxf(max_tv, float(t.v))
				if absf(rt.s - float(t.s)) < (Sim.CAR_LEN + Sim.TRUCK_LEN) * 0.5 - 0.3 						and absf(rt.x - float(t.x)) < (Sim.CAR_W + Sim.TRUCK_W) * 0.5 - 0.3:
					inside = true
	check(rt.flipping or rt.spin_t > 0.0 or rt.grace_t > 0.0, "D-317: rear-ending a truck at speed rolls the car")
	check(not inside, "D-317: the rolling car never passes through the truck")
	check(max_tv > truck_v0 + 3.0, "D-317: the truck is shoved forward")
	# D-288: 2-player Turbo Run.
	var r2 = Sim.new()
	r2.setup_two(7, [0, 2])
	check(r2.player_get(0, "car") == 0 and r2.player_get(1, "car") == 2 		and float(r2.player_get(0, "x")) < 0.0 and float(r2.player_get(1, "x")) > 0.0,
		"2P racer: each player's own car, side by side on the grid")
	var idle := [false, false, false]
	for k in 400:   # countdown, then player 2 steers right (after the launch lock)
		r2.step_two(dt, [idle, [false, k > 300, false]])
	check(float(r2.player_get(1, "x")) > float(r2.player_get(0, "x")) + 3.0 and float(r2.player_get(0, "s")) > 60.0,
		"2P racer: each player steers only their own car; both drive")
	check(float(r2.player_get(0, "time_left")) >= 98.9, "2P racer: no clock")
	# Side by side and touching: both bounce apart.
	r2._use(0)
	r2.player_set(0, "x", 0.0)
	r2.player_set(1, "x", 1.2)
	r2.player_set(1, "s", float(r2.player_get(0, "s")))
	r2.player_set(0, "spin_t", 0.0)
	r2.player_set(1, "spin_t", 0.0)
	r2._rival_contact()
	check(float(r2.player_get(0, "lat_v")) < 0.0 and float(r2.player_get(1, "lat_v")) > 0.0, "2P racer: a side-swipe pushes both apart")
	# The first across the last line wins.
	r2.player_set(1, "checkpoints", Sim.FINISH_STAGE - 1)
	r2.player_set(1, "next_checkpoint", float(r2.player_get(1, "s")) + 5.0)
	for k in 60:
		r2.step_two(dt, [idle, idle])
	check(r2.winner == 1 and r2.player_get(1, "finished") and not r2.player_get(0, "finished"), "2P racer: the first to finish wins")
	for k in int(Sim.WIN_WAIT * 60.0) + 10:
		r2.step_two(dt, [idle, idle])
	check(r2.race_over, "2P racer: the race ends a while after the winner crosses")
	# D-501: 2P catch-up for the car behind only.
	var rb = Sim.new()
	rb.setup_two(7, [0, 0])
	check(is_zero_approx(rb.catch_up()), "D-501: no catch-up side by side")
	rb.player_set(1, "s", float(rb.player_get(0, "s")) + Sim.CATCH_FULL + 50.0)
	rb._use(0)
	var behind: float = rb.catch_up()
	rb._use(1)
	check(is_equal_approx(behind, 1.0) and is_zero_approx(rb.catch_up()), "D-501: full catch-up for the car far behind, none for the leader")
	rb._use(0)
	var solo_rb = Sim.new()
	solo_rb.setup(7)
	check(is_zero_approx(solo_rb.catch_up()), "D-501: no catch-up in 1P")
	# D-510: shards show the car's own paintwork, and stay low and stop.
	var RG = load("res://games/racer/game.gd")
	var CF = load("res://games/racer/contact_fx.gd")
	var red_cells: PackedVector2Array = CF.paint_cells(RG.CAR_TEXTURE)
	var red_img: Image = (load(RG.CAR_TEXTURE) as Texture2D).get_image()
	if red_img.is_compressed():
		red_img.decompress()
	var reds := 0
	for uv in red_cells:
		var px: Color = red_img.get_pixel(int(uv.x * red_img.get_width()), int(uv.y * red_img.get_height()))
		if px.r > px.g * 1.5 and px.r > px.b * 1.5:
			reds += 1
	check(red_cells.size() > 20 and reds * 10 >= red_cells.size() * 9, "D-510: the red car's shards come from its red paintwork (%d of %d)" % [reds, red_cells.size()])
	check(CF.paint_cells(RG.TRUCK_TEXTURE).size() > 20 and CF.paint_cells(RG.POLICE_TEXTURE, true).size() > 4,
		"D-510: trucks and the police car have shard patches too")
	var shard := {"s": 0.0, "x": 0.0, "h": 0.6, "vs": 70.0, "vx": 3.9, "vh": 2.7, "ang": 0.0, "spin": 20.0, "life": 0.0, "down": false}
	var shard_top := 0.0
	for k in 600:
		CF.step_shard(shard, dt)
		shard_top = maxf(shard_top, float(shard.h))
	check(shard_top < 1.2 and shard.down and is_zero_approx(float(shard.vs)) and float(shard.h) <= CF.GROUND + 0.001,
		"D-510: a shard stays below a metre, lands and skids to a stop (top %.2f)" % shard_top)
	check(RG._traffic_kind({"id": 3, "kind": "truck"}) == "truck2" and RG._traffic_kind({"id": 5, "kind": "car"}) == "car",
		"D-510: a traffic vehicle's model is fixed by its id")
	# D-502: the 2P map runs from the start to the finish line.
	var SM = load("res://games/racer/split_map.gd")
	check(is_zero_approx(SM.progress(0.0)) and is_equal_approx(SM.progress(Sim.CHECKPOINT_EVERY), 1.0 / Sim.FINISH_STAGE) 		and is_equal_approx(SM.progress(Sim.FINISH_STAGE * Sim.CHECKPOINT_EVERY + 500.0), 1.0),
		"D-502: the 2P map places a car by its share of the race")
	# D-500: fixed-width digits in the styled fonts' tabular versions.
	var SF = load("res://core/ui/styled_fonts.gd")
	for style in ["sunset_metal", "sunset_8", "sunset_8_b", "sunset_16s", "sunset_16"]:
		var tf: FontFile = SF.get_font(style, true)
		var pf: FontFile = SF.get_font(style)
		var widths := {}
		for code in range(48, 58):
			widths[tf.get_glyph_advance(0, tf.fixed_size, code).x] = true
		check(widths.size() == 1 and tf != pf, "D-500: %s digits share one width in the tabular font" % style)
	# D-183: the cars set the clock: the easy car gets the most time, the hard car the least.
	var times: Array = []
	var bonuses: Array = []
	var floors: Array = []
	for i in Sim.CARS.size():
		var c = Sim.new()
		c.setup(7)
		c.car = i
		c.trans = Sim.Trans.AUTO   # D-936: the clock as it was
		times.append(c.start_time())
		bonuses.append(c.checkpoint_bonus())
		c.checkpoints = 50
		floors.append(c.checkpoint_bonus())
	check(times[0] > times[1] and times[1] > times[2], "start clock: easy > normal > hard")
	check(bonuses[0] > bonuses[1] and bonuses[1] > bonuses[2], "checkpoint time: easy > normal > hard")
	check(floors[0] > floors[1] and floors[1] > floors[2] and floors[2] > 0.0, "checkpoint floor: easy > normal > hard")
	check(times[1] == Sim.START_TIME and bonuses[1] == Sim.CHECKPOINT_BONUS, "normal car keeps the original clock")
	var a = Sim.new()
	a.setup(7)
	var b = Sim.new()
	b.setup(7)
	a.track.ensure(5000.0)
	b.track.ensure(5000.0)
	check(a.track.center(4000.0).is_equal_approx(b.track.center(4000.0)), "racer track is deterministic per seed")
	var hills := 0.0
	var curves := 0
	for i in 2000:
		hills = maxf(hills, absf(a.track.center(i * 2.5).y))
		if absf(a.track.curvature(i * 2.5)) > 1.0 / 120.0:
			curves += 1
	check(hills > 5.0 and curves > 0, "racer track has hills (%.1f m) and sharp curves" % hills)
	var steep := 0.0
	a.track.ensure(20000.0)
	for i in 8000:
		steep = maxf(steep, absf(a.track.slope(i * 2.5)))
	check(steep > 0.18, "the road has some steep climbs and drops (max grade %.0f %%)" % (steep * 100.0))
	var steep_tunnel := false
	for tv in a.track.tunnels:
		var ss: float = tv.x
		while ss < tv.y:
			steep_tunnel = steep_tunnel or absf(a.track.slope(ss)) > 0.12
			ss += 5.0
	check(not steep_tunnel, "tunnels don't go through steep hills")
	# The road never doubles back: heading stays within the limit and no stretch
	# passes near an earlier one (hillsides would cross the track, D-094).
	for seed_i in [1, 7, 42]:
		var t = load("res://games/racer/track.gd").new()
		t.setup(seed_i)
		t.ensure(30000.0)
		var max_h := 0.0
		var near := false
		for i in 6000:
			max_h = maxf(max_h, absf(t.heading(i * 5.0)))
		for i in range(0, 6000, 4):
			var p: Vector3 = t.center(i * 5.0)
			for j in range(i + 80, 6000, 4):   # 400 m or more further along
				var q: Vector3 = t.center(j * 5.0)
				if Vector2(p.x - q.x, p.z - q.z).length() < 160.0:
					near = true
					break
			if near:
				break
		check(max_h < deg_to_rad(85.0) and not near,
			"racer road (seed %d) never doubles back (max heading %.0f deg)" % [seed_i, rad_to_deg(max_h)])
	# Tunnels (D-127): some exist, clear of checkpoints, with nothing inside;
	# their walls hold the car on the road.
	var tt_ = load("res://games/racer/track.gd").new()
	tt_.avoid_every = 2300.0
	tt_.setup(7)
	tt_.ensure(30000.0)
	var clear := true
	for tv in tt_.tunnels:
		var k := ceilf((tv.x - 60.0) / 2300.0) * 2300.0
		clear = clear and k > tv.y + 60.0
		for o in tt_.objects_between(tv.x, tv.y):
			if o.kind != "building":   # D-514: in town the blocks stand on beside the tunnel
				clear = false
	check(tt_.tunnels.size() >= 3 and clear, "tunnels appear, clear of checkpoints and empty (%d)" % tt_.tunnels.size())
	var goal_clear := true   # D-518
	for tv in tt_.tunnels:
		goal_clear = goal_clear and not (tv.y > tt_.finish_s() - 800.0 and tv.x < tt_.finish_s() + 700.0)
	check(goal_clear, "no tunnel in the finish town or within 200 m before it (D-518)")
	for sd in [1, 7, 42, 99]:
		var gt = load("res://games/racer/track.gd").new()
		gt.avoid_every = 2300.0
		gt.setup(sd)
		gt.ensure(6900.0)
		check(not gt.tunnels.is_empty() and (gt.tunnels[0] as Vector2).y < 6900.0 - 60.0,
			"seed %d: a tunnel comes in the forest, before stage 4 (D-132, D-225)" % sd)
	var tn = Sim.new()
	tn.setup(7)
	tn.track.ensure(30000.0)
	var tun: Vector2 = tn.track.tunnels[0]
	tn.state = Sim.State.RACE
	tn.gear = Sim.Gear.HIGH
	tn.s = tun.x + 10.0
	tn.v = 50.0
	var scraped := false
	for i in 90:
		tn.traffic.clear()
		tn.step(dt, false, true)
		for e in tn.events:
			scraped = scraped or e[0] == "scrape"
	check(tn.in_tunnel and tn.x <= tn.track.TUNNEL_HALF - Sim.CAR_W * 0.5 + 0.01 and scraped,
		"tunnel walls hold the car on the road (x %.1f)" % tn.x)
	# Speed traps + police (D-135).
	var pt = Sim.new()
	pt.setup(7)
	pt.track.ensure(20000.0)
	var first_trap: Dictionary = pt.track.next_trap(0.0)
	check(not first_trap.is_empty() and first_trap.s > Sim.CHECKPOINT_EVERY * 3.0,
		"speed cameras start after stage 3 (first at %.0f m)" % first_trap.get("s", 0.0))
	pt.state = Sim.State.RACE
	pt.gear = Sim.Gear.HIGH
	pt.s = first_trap.s - 300.0
	pt.v = 30.0
	pt.step(dt, false, false)
	check(pt.radar > 0.2 and pt.radar < 0.5, "the radar detector picks up a camera ahead (%.2f)" % pt.radar)
	# 99 mph past it: nothing happens.
	pt.v = 99.0 / Sim.MPH
	pt.s = first_trap.s - 0.3
	pt.traffic.clear()
	pt.step(dt, false, false)
	check(pt.police.is_empty(), "passing a camera slowly doesn't call the police")
	var cop = Sim.new()
	cop.setup(7)
	cop.track.ensure(20000.0)
	cop.state = Sim.State.RACE
	cop.gear = Sim.Gear.HIGH
	cop.s = first_trap.s - 0.3
	cop.next_checkpoint = cop.s + 99999.0   # no checkpoint points in the way
	cop.v = 101.0 / Sim.MPH   # just over 100 mph
	cop.score = 100000
	cop._score_f = 100000.0
	cop.step(dt, false, false)
	check(not cop.police.is_empty() and cop.police.s < cop.s - 100.0, "speeding past a camera calls a police car from behind")
	# Slow right down with the police close: busted, fined, held.
	# 20 m back is not close enough to bust (D-157)...
	cop.police.s = cop.s - 20.0
	cop.police.v = 0.0
	cop.v = 15.0
	cop.traffic.clear()
	cop.step(dt, false, false)
	check(cop.police.state == "chase", "slowing down with the police 20 m back is no bust yet")
	# ...right on you, it is.
	cop.police.s = cop.s - 8.0
	cop.v = 15.0
	var fined := 0
	var before: int = cop.score
	var lit_till_fine := true
	for i in 900:
		cop.traffic.clear()
		var lit_before: bool = cop.police_lights()
		cop.step(dt, false, false)
		for e in cop.events:
			if e[0] == "busted":
				fined = int(e[1])
				lit_till_fine = lit_till_fine and lit_before and not cop.police_lights()
		if fined > 0:
			break
		lit_till_fine = lit_till_fine and (i < 3 or cop.police_lights())
	check(fined == Sim.FINE and cop.score < before - Sim.FINE + 2000 and cop.busted_t > 0.0, "slowing down with the police close is a bust and a fine")
	check(lit_till_fine and cop.police.state == "bust", "the police lights stay on until the fine, then go off before it leaves (D-230)")
	for i in int((Sim.BUST_TIME + 1.0) * 60.0):
		cop.traffic.clear()
		cop.step(dt, false, false)
	check(cop.busted_t <= 0.0 and (cop.police.is_empty() or cop.police.state == "leave"), "after the fine the police drive off")
	# The police stays with the player instead of driving past (D-137).
	var pc = Sim.new()
	pc.setup(7)
	pc.state = Sim.State.RACE
	pc.manual = true
	pc.gear = Sim.Gear.HIGH
	pc.grace_t = 99.0          # no ramming: just watch it hold station
	pc.police = {"s": pc.s - 100.0, "x": 0.0, "v": 40.0, "state": "chase", "t": 0.0}
	var max_ahead := -999.0
	for i in 60 * 8:
		pc.s = clampf(pc.s, 0.0, 1e9)
		pc.v = 40.0 if i < 240 else 25.0
		pc.x = 0.0
		pc.traffic.clear()
		pc.step(dt, false, false, true)
		if i > 120:
			max_ahead = maxf(max_ahead, pc.police.s - pc.s)
	check(max_ahead < 4.0 and pc.police.s - pc.s > -15.0,
		"the police keeps alongside the player, not past (max %.1f m ahead)" % max_ahead)
	var pb = Sim.new()
	pb.setup(7)
	pb.state = Sim.State.RACE
	pb.police = {"s": pb.s - 3.0, "x": 0.0, "v": 80.0, "state": "chase", "t": 0.0}   # rams at full speed
	pb.v = 10.0
	for i in 60 * 3:
		pb.traffic.clear()
		pb.step(dt, false, false)
	check(not pb.police_lights(), "after the fine the police lights and siren go off (D-147)")
	check(pb.police.state == "bust" and absf(pb.police.s - pb.s - Sim.BLOCK_AHEAD) < 2.5
		and absf(float(pb.police.x) - pb.x) < 1.5,
		"on a bust the police stops across the lane in front of the player (%.1f m ahead)" % (pb.police.s - pb.s))
	# ... stays parked for a while, then drives off ahead instead of vanishing (D-139).
	var parked_for := 0.0
	var gone_ahead := false
	for i in 60 * 8:
		pb.traffic.clear()
		pb.step(dt, false, false)
		if not pb.police.is_empty():
			if pb.police.state == "bust":
				parked_for = float(pb.police.get("park_t", 0.0))
			if pb.police.state == "leave" and pb.police.s > pb.s + 30.0:
				gone_ahead = true
	check(parked_for >= Sim.PARK_HOLD - 0.05 and gone_ahead,
		"the police stays parked %.1f s, then drives off ahead" % parked_for)
	# Police hits (D-142): each slows the player and bounces the cars apart;
	# the third spins the player out. Nitro outruns it.
	var ph = Sim.new()
	ph.setup(7)
	ph.state = Sim.State.RACE
	ph.gear = Sim.Gear.HIGH
	ph.v = 70.0
	ph.police = {"s": ph.s, "x": 0.5, "v": 70.0, "state": "chase", "t": 0.0, "side": 1.0}
	ph._police_hit()
	check(ph.spin_t <= 0.0 and ph.v < 70.0 and ph.v > 45.0 and ph.lat_v != 0.0,
		"a police hit slows and shoves the player without stopping it")
	ph.police.hit_cd = 0.0
	ph._police_hit()
	ph.police.hit_cd = 0.0
	ph._police_hit()
	check(ph.spin_t > 0.0, "the third police hit spins the player out")
	var nz = Sim.new()
	nz.setup(7)
	nz.police = {"s": 0.0, "x": 0.0, "v": 0.0, "state": "chase", "t": 0.0}
	nz.v = nz.nitro_speed()
	nz._police_follow(10.0, 0.0, 100.0, 1000.0)
	check(float(nz.police.v) < nz.nitro_speed() - 5.0, "the police can't keep up with nitro")
	# Traffic yields to the police (D-163): pulls to its right-hand edge, slows, indicates.
	var yt = Sim.new()
	yt.setup(7)
	yt.state = Sim.State.RACE
	yt.grace_t = 99.0
	yt.police = {"s": yt.s - 50.0, "x": 0.0, "v": 0.0, "state": "chase", "t": 0.0}
	yt.traffic = [{"id": 1, "s": yt.s + 100.0, "x": 1.875, "lane": 2, "v": 40.0, "hue": 0.0, "weave": 0.0,
		"last_ds": 100.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W},
		{"id": 2, "s": yt.s + 150.0, "x": -1.875, "lane": 1, "v": -30.0, "hue": 0.0, "weave": 0.0,
		"last_ds": 150.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W}]
	for i in 60 * 3:
		yt.police.s = yt.s - 50.0
		yt.police.t = 0.0
		yt.step(dt, false, false)
	var ours: Dictionary = yt.traffic[0]
	var theirs: Dictionary = yt.traffic.filter(func(t): return t.id == 2)[0] if yt.traffic.any(func(t): return t.id == 2) else {}
	check(ours.blink and ours.x > 5.5 and ours.v < 30.0 and (theirs.is_empty() or theirs.x < -5.5),
		"traffic pulls over to its own right-hand edge for the police, indicating")
	# D-200: it only gives up once you've stayed far enough ahead long enough;
	# close behind you, it never does, however long the chase.
	var close_cop = Sim.new()
	close_cop.setup(7)
	close_cop.state = Sim.State.RACE
	close_cop.freeze_time = true
	close_cop.grace_t = 999.0
	close_cop.v = 50.0
	close_cop.police = {"s": close_cop.s - 30.0, "x": 5.0, "v": 50.0, "state": "chase", "t": 500.0, "side": 1.0}
	for i in 60 * 10:
		close_cop.traffic.clear()
		close_cop.v = 50.0
		close_cop.step(dt, false, false)
	check(not close_cop.police.is_empty() and close_cop.police.state == "chase",
		"a police car close behind never gives up, however long the chase")
	# D-203: a fresh chase (it appears POLICE_BEHIND back) can't be lost, and
	# the police closes in even on a car flat out.
	var fresh = Sim.new()
	fresh.setup(7)
	fresh.state = Sim.State.RACE
	fresh.freeze_time = true
	fresh.grace_t = 999.0
	fresh.gear = Sim.Gear.HIGH
	fresh.v = fresh.top_speed()
	fresh.police = {"s": fresh.s - Sim.POLICE_BEHIND, "x": 0.0, "v": fresh.v, "state": "chase", "t": 0.0, "side": 1.0}
	var gap0: float = fresh.s - float(fresh.police.s)
	for i in 60 * 8:
		fresh.traffic.clear()
		fresh.v = fresh.top_speed()
		fresh.step(dt, false, false)
	check(not fresh.police.is_empty() and fresh.police.state == "chase" and fresh.s - float(fresh.police.s) < gap0 - 10.0,
		"a fresh chase can't be lost: the police closes in on a car flat out")
	# D-201: flat out in H, every car slowly pulls away from the police.
	for ci in Sim.CARS.size():
		var flat = Sim.new()
		flat.setup(7)
		flat.car = ci
		flat.state = Sim.State.RACE
		flat.freeze_time = true
		flat.grace_t = 999.0
		flat.gear = Sim.Gear.HIGH
		flat.v = flat.top_speed()
		flat.police = {"s": flat.s - 20.0, "x": 5.0, "v": flat.v, "state": "chase", "t": 1.0, "side": 1.0}
		for i in 60 * 10:
			flat.traffic.clear()
			flat.v = flat.top_speed()
			flat.step(dt, false, false)
		check(flat.police.is_empty() or float(flat.police.s) < flat.s - 40.0,
			"car %d at its top speed pulls away from the police" % ci)
	var run = Sim.new()
	run.setup(7)
	run.state = Sim.State.RACE
	run.freeze_time = true
	run.police = {"s": run.s - Sim.ESCAPE_GAP - 30.0, "x": 0.0, "v": 0.0, "state": "chase", "t": 1.0, "caught": true}
	run.v = 60.0
	run.gear = Sim.Gear.HIGH
	var esc := false
	var check_ok := true
	var esc_steps := 0
	while not esc and esc_steps < int(60 * (Sim.ESCAPE_TIME + 1.0)):
		run.traffic.clear()
		run.step(dt, false, false)
		esc_steps += 1
		for e in run.events:
			esc = esc or e[0] == "police_escape"
	check(esc and esc_steps >= int(60 * Sim.ESCAPE_TIME) - 1 and run.police.state == "giveup" and not run.police_lights(),
		"staying %d m ahead for %d s loses the police, lights off" % [int(Sim.ESCAPE_GAP), int(Sim.ESCAPE_TIME)])
	# D-443: a police car still catching up gives up too, once it has had
	# ESCAPE_GRACE s, if the player stays out of range.
	var far = Sim.new()
	far.setup(7)
	far.state = Sim.State.RACE
	far.freeze_time = true
	far.police = {"s": far.s - Sim.ESCAPE_GAP - 60.0, "x": 0.0, "v": 0.0, "state": "chase", "t": 0.0}
	var far_steps := 0
	var far_esc := false
	while not far_esc and far_steps < 60 * 20:
		far.traffic.clear()
		far.v = far.top_speed()
		far.step(dt, false, false)
		far_steps += 1
		for e in far.events:
			far_esc = far_esc or e[0] == "police_escape"
	check(far_esc and far_steps >= int(60 * Sim.ESCAPE_GRACE) and far_steps <= int(60 * (Sim.ESCAPE_GRACE + Sim.ESCAPE_TIME + 1.0)),
		"out of range while it's still catching up: the police gives up after %.1f s (%.1f s)" % [Sim.ESCAPE_GRACE + Sim.ESCAPE_TIME, far_steps / 60.0])
	for i in 60 * 6:
		run.traffic.clear()
		run.step(dt, false, false)
		check_ok = check_ok and (run.police.is_empty() or run.police.s < run.s)
	check(check_ok, "an escaped police car drops behind instead of passing")
	# Countdown, then automatic throttle.
	var c = Sim.new()
	c.setup(7)
	for i in 60 * 3 + 5:
		c.step(dt, false, false)
	check(c.state == Sim.State.RACE, "racer countdown ends in RACE")
	# Flippers rev the engine on the grid (D-112).
	var rv = Sim.new()
	rv.setup(7)
	for i in 45:
		rv.step(dt, true, false)
	var revved: float = rv.rpm
	for i in 60:
		rv.step(dt, false, false)
	check(revved > 0.8 and rv.rpm < 0.2 and rv.v == 0.0, "flippers rev the engine during the countdown (%.2f)" % revved)
	# Steering scales with speed (D-119): a slow car barely moves sideways.
	var slow = Sim.new()
	slow.setup(7)
	slow.state = Sim.State.RACE
	slow.manual = true
	slow.v = 5.0
	var fast = Sim.new()
	fast.setup(7)
	fast.state = Sim.State.RACE
	fast.gear = Sim.Gear.HIGH
	fast.v = 50.0
	for i in 60:
		slow.v = 5.0
		slow.s = Sim.START_S + 50.0
		fast.s = Sim.START_S + 50.0
		slow.step(dt, false, true)
		fast.step(dt, false, true)
	check(slow.x < 2.0 and fast.x > 6.0, "sideways movement scales with speed (%.1f m slow, %.1f m fast)" % [slow.x, fast.x])
	# Handling by gear (D-120): in the same bend at the same speed, H drifts
	# further to the outside than L.
	var hg = Sim.new()
	hg.setup(7)
	hg.track.ensure(8000.0)
	var bend := -1.0
	for i in 4000:
		if absf(hg.track.curvature(i * 2.0)) > 1.0 / 160.0:
			bend = i * 2.0
			break
	var lg = Sim.new()
	lg.setup(7)
	lg.track.ensure(8000.0)
	for sim_g in [hg, lg]:
		sim_g.state = Sim.State.RACE
		sim_g.manual = true
		sim_g.s = bend
	hg.gear = Sim.Gear.HIGH
	for i in 45:
		hg.v = 44.0
		lg.v = 44.0
		hg.step(dt, false, false, true)
		lg.step(dt, false, false, true)
	var cb: float = hg.track.curvature(bend)
	check(bend > 0.0 and hg.x * signf(cb) > lg.x * signf(cb) + 0.5,
		"high gear slides wider in a bend than low (%.1f vs %.1f m)" % [hg.x * signf(cb), lg.x * signf(cb)])
	# Car choice (D-122): the hard car is faster but slides wider than the easy one.
	var cars := []
	for ci in 3:
		var cs = Sim.new()
		cs.setup(7)
		cs.track.ensure(8000.0)
		cs.car = ci
		cs.state = Sim.State.RACE
		cs.manual = true
		cs.gear = Sim.Gear.HIGH
		cs.s = bend
		for i in 45:
			cs.v = 44.0
			cs.step(dt, false, false, true)
		cars.append(cs)
	check(cars[0].top_speed() < cars[1].top_speed() and cars[1].top_speed() < cars[2].top_speed()
		and cars[0].x * signf(cb) < cars[2].x * signf(cb) - 0.5,
		"easy car is slower but grips; hard car is fastest but slides wide")
	# Perfect start (D-118): revs in the perfect band at GO launch the car.
	var good = Sim.new()
	good.setup(7)
	var plain = Sim.new()
	plain.setup(7)
	var launched := false
	for i in 60 * 3 + 10:
		var hold: bool = good.rpm < (Sim.START_FROM + Sim.START_TO) * 0.5
		good.step(dt, hold, false)
		plain.step(dt, false, false)
		for e in good.events:
			launched = launched or e[0] == "perfect_start"
	var hr = Sim.new()
	hr.setup(7)
	for i in 60 * 3 + 40:
		hr.step(dt, true, false)
	var held_x: float = hr.x
	for i in 30:
		hr.step(dt, false, false)
		hr.step(dt, true, false)
	check(absf(held_x) < 0.01 and hr.x < -0.1,
		"a flipper held to rev at GO doesn't steer until it is released and pressed again (D-131)")
	check(launched and good.v > plain.v + 8.0, "a perfect rev at GO launches faster (%.0f vs %.0f m/s)" % [good.v, plain.v])
	good.freeze_time = true
	var t_before: float = good.time_left
	for i in 60:
		good.step(dt, false, false)
	check(good.time_left == t_before, "the debug cheat freezes the clock")
	# Gears (D-103): L tops out at its rev limit; both flippers held 0.5 s shift
	# to H, which then reaches top speed. H is slow off the line. (The first
	# canister sits in the car's path since D-197: keep nitro out of this.)
	for i in 60 * 8:
		c.pickups.clear()
		c.boost_t = 0.0
		c.boosting = false
		c.step(dt, false, false)
	check(c.gear == Sim.Gear.LOW and absf(c.v - c.l_top()) < 2.0 and c.rpm > Sim.REDLINE,
		"low gear tops out at its rev limit (%.0f m/s, rpm %.2f)" % [c.v, c.rpm])
	var shifted := false
	for i in 40:
		c.s = Sim.START_S + 100.0   # stay on the straight: no steering while shifting
		c.step(dt, true, true)
		for e in c.events:
			shifted = shifted or e[0] == "shift"
	check(shifted and c.gear == Sim.Gear.HIGH, "holding both flippers 0.5 s shifts to high gear")
	for i in 20:
		c.s = Sim.START_S + 100.0
		c.step(dt, true, true)
	check(c.gear == Sim.Gear.HIGH, "keeping them held does not shift again")
	c.traffic.clear()
	for i in 60 * 8:
		c.s = Sim.START_S + 100.0   # on the straight
		c.x = 0.0
		c.step(dt, false, false)
		c.traffic.clear()
	check(c.v > c.top_speed() - 3.0, "high gear reaches top speed (%.0f m/s)" % c.v)
	check(roundi(Sim.CARS[2].top * Sim.MPH) == 168,
		"the fastest car's top speed reads 168 mph / 270 km/h (D-147)")
	var lo = Sim.new()
	lo.setup(7)
	lo.state = Sim.State.RACE
	var hi = Sim.new()
	hi.setup(7)
	hi.state = Sim.State.RACE
	hi.gear = Sim.Gear.HIGH
	for i in 60 * 2:
		lo.step(dt, false, false)
		hi.step(dt, false, false)
	check(lo.v > hi.v * 1.5, "low gear pulls away much faster than high (%.0f vs %.0f m/s)" % [lo.v, hi.v])
	# Perfect shift (D-116): upshifting inside the window gives a boost; at the
	# redline it doesn't.
	var ps = Sim.new()
	ps.setup(7)
	ps.state = Sim.State.RACE
	ps.v = Sim.GEAR_L_TOP * 0.82
	ps.rpm = 0.82
	var v0: float = ps.v
	ps.shift(Sim.Gear.HIGH)
	var perfect_ev: bool = ps.events.any(func(e): return e[0] == "perfect_shift")
	check(perfect_ev and ps.v > v0 + 2.0 and ps.perfect_t > 0.0, "a perfect upshift gives a boost")
	var late = Sim.new()
	late.setup(7)
	late.state = Sim.State.RACE
	late.rpm = 0.95
	late.shift(Sim.Gear.HIGH)
	check(not late.events.any(func(e): return e[0] == "perfect_shift"), "an upshift at the redline is not perfect")
	var q = Sim.new()
	q.setup(7)
	q.state = Sim.State.RACE
	for i in 10:
		q.step(dt, true, true)
	q.step(dt, false, false)
	check(q.gear == Sim.Gear.LOW, "a short both-flipper tap does not shift")
	# Nitro canisters on the road (D-103): drive through one for 5 s of boost.
	var n = Sim.new()
	n.setup(7)
	n.state = Sim.State.RACE
	n.gear = Sim.Gear.HIGH
	n.step(dt, false, false)
	check(n.pickups.size() > 0, "nitro canisters are placed on the road ahead")
	var pk: Dictionary = n.pickups[0]
	n.s = pk.s - 1.0
	n.x = pk.x
	n.v = 50.0
	n.traffic.clear()
	var got := false
	n.step(dt, false, false)
	for e in n.events:
		got = got or e[0] == "nitro"
	check(got and n.boosting and absf(n.boost_t - Sim.NITRO_TIME) < 0.05, "driving through a canister starts 5 s of nitro")
	var ended := false
	for i in 60 * 5 + 10:
		n.traffic.clear()
		n.step(dt, false, false)
		for e in n.events:
			ended = ended or e[0] == "nitro_end"
	check(ended and not n.boosting, "nitro ends by itself after 5 s")
	# Drift: steering into a sharp curve at speed breaks loose and scores.
	var d = Sim.new()
	d.setup(7)
	d.state = Sim.State.RACE
	var s_curve := -1.0
	d.track.ensure(8000.0)
	for i in 4000:
		if absf(d.track.curvature(i * 2.0)) > 1.0 / 110.0:
			s_curve = i * 2.0
			break
	d.s = s_curve
	d.gear = Sim.Gear.HIGH
	d.v = 70.0
	var cv: float = d.track.curvature(d.s)
	var drifted := false
	for i in 30:
		d.step(dt, cv > 0.0, cv < 0.0)
		drifted = drifted or d.drifting
	check(s_curve > 0.0 and drifted and d.v > 60.0, "steering into a sharp curve at speed drifts and keeps speed")
	d.traffic.clear()
	var d_banked := 0
	for i in 30:
		d.step(dt, false, false)
		for e in d.events:
			d_banked += int(e[0] == "drift_end")
	check(d.drifting and d_banked == 0, "letting go of the steering keeps the drift going (D-846)")
	for i in 12:   # the other way
		d.step(dt, cv < 0.0, cv > 0.0)
		for e in d.events:
			d_banked += int(e[0] == "drift_end")
	check(not d.drifting and d_banked == 0 and d.drift_points > 0.0, "steering the other way ends the drift; its points wait (D-430, D-846)")
	# D-847: on a straight nothing holds the drift's angle: the car comes round and the drift ends.
	var ds = Sim.new()
	ds.setup(7)
	ds.state = Sim.State.RACE
	ds.track.ensure(8000.0)
	var s_flat := -1.0
	for i in 4000:
		var flat := true
		for j in 60:
			flat = flat and absf(ds.track.curvature(i * 2.0 + j * 2.0)) < Sim.DRIFT_MIN_CURV * 0.25
		if flat:
			s_flat = i * 2.0
			break
	ds.s = s_flat
	ds.gear = Sim.Gear.HIGH
	ds.v = 70.0
	ds.traffic.clear()
	ds.drifting = true
	ds.drift_dir = 1.0
	ds.drift_angle = Sim.DRIFT_ANGLE
	for i in 12:
		ds.step(dt, false, false)
	var still: bool = ds.drifting and absf(ds.drift_angle) < Sim.DRIFT_ANGLE
	for i in 40:
		ds.step(dt, false, false)
	check(s_flat >= 0.0 and still and not ds.drifting, "a drift on a straight comes round to the road and ends at a low angle (D-847)")
	# D-846: with AUTOMATIC DRIFTING off, letting go ends it (D-430).
	var dn = Sim.new()
	dn.setup(7)
	dn.state = Sim.State.RACE
	dn.track.ensure(8000.0)
	dn.s = s_curve
	dn.gear = Sim.Gear.HIGH
	dn.v = 70.0
	dn.drift_hold = false
	dn.traffic.clear()
	for i in 30:
		dn.step(dt, cv > 0.0, cv < 0.0)
	var dn_drifted: bool = dn.drifting
	for i in 30:
		dn.step(dt, false, false)
	check(dn_drifted and not dn.drifting and dn.drift_points > 0.0, "automatic drifting off: releasing the steering ends the drift (D-430)")
	# D-846: the brake ends it too, but not the press that flicked it in.
	var db = Sim.new()
	db.setup(7)
	db.state = Sim.State.RACE
	db.track.ensure(8000.0)
	db.s = s_curve
	db.gear = Sim.Gear.HIGH
	db.v = 70.0
	db.manual = true
	db.traffic.clear()
	for i in 6:
		db.step(dt, cv > 0.0, cv < 0.0, false, true)
	var flicked: bool = db.drifting
	for i in 6:
		db.step(dt, false, false, false, false)
	var kept: bool = db.drifting
	db.step(dt, false, false, false, true)
	check(flicked and kept and not db.drifting, "brake and steer flicks into a drift; a new press of the brake ends it (D-846)")
	for i in 60:
		d.step(dt, false, false)
		for e in d.events:
			d_banked += int(e[0] == "drift_end")
	check(not d.drifting and d_banked == 1 and d.score > 0 and d.drift_points == 0.0, "a second later with no new drift, the points are banked")
	# D-430: steering back in within DRIFT_RESUME carries on the same drift.
	var dc = Sim.new()
	dc.setup(7)
	dc.trans = Sim.Trans.AUTO   # D-936: the grip these drifts were set up with
	dc.state = Sim.State.RACE
	dc.track.ensure(8000.0)
	dc.s = s_curve
	dc.gear = Sim.Gear.HIGH
	dc.v = 70.0
	var banks := 0
	var starts := 0
	for k in 3:
		for i in 30:
			dc.traffic.clear()
			dc.step(dt, cv > 0.0, cv < 0.0)
			for e in dc.events:
				starts += int(e[0] == "drift_start")
				banks += int(e[0] == "drift_end")
		var pts_before: float = dc.drift_points
		for i in 24:
			dc.traffic.clear()
			dc.step(dt, i < 12 and cv < 0.0, i < 12 and cv > 0.0)   # D-846: out of it by steering the other way, then let go
			for e in dc.events:
				banks += int(e[0] == "drift_end")
		check(k > 0 or (dc.drift_points >= pts_before and pts_before > 0.0 and not dc.drifting and dc.drift_resume_t > 0.0), "a broken drift keeps its points while it can resume")
	check(starts >= 2 and banks == 0 and dc.drift_points > 0.0, "re-steering within a second carries on the same drift, no points banked yet")
	for i in 120:
		dc.traffic.clear()
		dc.step(dt, false, false)
		for e in dc.events:
			banks += int(e[0] == "drift_end")
	check(banks == 1 and dc.drift_points == 0.0, "the whole chain banks once, as one drift")
	# Same curve without drifting: auto-brake slows the car instead.
	var ab = Sim.new()
	ab.setup(7)
	ab.track.ensure(8000.0)
	ab.state = Sim.State.RACE
	ab.s = s_curve
	ab.gear = Sim.Gear.HIGH
	ab.v = 75.0
	ab.x = 4.0 if cv > 0.0 else -4.0  # already on the outside
	var braked := false
	for i in 40:
		ab.step(dt, false, false)
		braked = braked or ab.auto_braking
	check(braked and not ab.drifting, "auto mode brakes when a corner would throw the car off")
	# Checkpoint extends the time; running out ends the race.
	var cp = Sim.new()
	cp.setup(7)
	cp.state = Sim.State.RACE
	cp.s = Sim.CHECKPOINT_EVERY - 0.5
	cp.v = 60.0
	var t0: float = cp.time_left
	cp.step(dt, false, false)
	check(cp.checkpoints == 1 and cp.time_left > t0 + 20.0, "checkpoint extends the clock")
	cp.time_left = 0.01
	cp.step(dt, false, false)
	check(cp.state == Sim.State.OVER, "time up ends the race")
	# Reaching a checkpoint on momentum after TIME UP puts the time back (D-103).
	cp.s = cp.next_checkpoint - 30.0
	cp.v = 40.0
	cp.traffic.clear()
	var saved := false
	for i in 120:
		cp.traffic.clear()
		cp.step(dt, false, false)
		for e in cp.events:
			saved = saved or (e[0] == "checkpoint" and e[3])
	check(saved and cp.state == Sim.State.RACE and cp.time_left > 15.0 and not cp.done,
		"a checkpoint reached by coasting after TIME UP extends the time and the race goes on")
	cp.time_left = 0.01
	cp.step(dt, false, false)
	cp.v = 10.0
	for i in 60 * 4:
		cp.traffic.clear()
		cp.step(dt, false, false)
	check(cp.state == Sim.State.OVER and cp.done, "coasting to a stop short of a checkpoint ends the game")
	# Rear-ending a slower car at speed crashes; passing close is a near miss.
	var tr = Sim.new()
	tr.setup(7)
	tr.state = Sim.State.RACE
	tr.s = 100.0
	tr.gear = Sim.Gear.HIGH
	tr.v = 75.0
	tr.x = 1.875
	tr.traffic = [{"id": 1, "s": 104.2, "x": 1.875, "lane": 2, "v": 30.0, "hue": 0.3, "weave": 0.0, "last_ds": 4.6}]
	tr.step(dt, false, false)
	check(tr.spin_t > 0.0 and tr.v <= 14.0 and not tr.flipping, "rear-ending traffic at speed spins out")
	# D-455: the car we hit is knocked too: shoved on, spun round, hazards on,
	# skids to a stop and waits, then drives off straightening up.
	var hit_car: Dictionary = tr.traffic[0] if not tr.traffic.is_empty() else {}
	var pushed: bool = not hit_car.is_empty() and float(hit_car.v) > 30.0
	for i in 150:
		tr._move_traffic(hit_car, dt, tr._players_view())
	var knocked: bool = pushed and absf(float(hit_car.v)) < 0.5 and bool(hit_car.blink) \
		and absf(float(hit_car.hit_yaw)) > 0.3 and absf(float(hit_car.shove)) > 0.3
	for i in 600:
		tr._move_traffic(hit_car, dt, tr._players_view())
	check(float(hit_car.x) > 1.875 + 0.3, "a car we crash into slides out towards its own road edge, not the middle (D-470)")
	check(knocked and absf(float(hit_car.v)) < 0.1 and bool(hit_car.blink) and absf(float(hit_car.shove)) > 0.3,
		"the car we crash into is shoved, spun and stopped with its hazards on, and stays stopped")
	# D-457: in a tunnel, a car knocked towards the wall stops against it.
	var tw_sim = Sim.new()
	tw_sim.setup(7)
	tw_sim.track.ensure(12.0 * Sim.CHECKPOINT_EVERY)
	var tun_s := -1.0
	var ss := 0.0
	while ss < 12.0 * Sim.CHECKPOINT_EVERY and tun_s < 0.0:
		if tw_sim.track.in_tunnel(ss) and tw_sim.track.in_tunnel(ss + 120.0):
			tun_s = ss + 40.0
		ss += 20.0
	var held := true
	if tun_s > 0.0:
		tw_sim.s = tun_s - 3.0
		tw_sim.x = 4.6
		var wc := {"id": 5, "s": tun_s, "x": 5.625, "lane": 3, "v": 30.0, "v0": 30.0, "hue": 0.0, "weave": 0.0,
			"last_ds": 3.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W}
		tw_sim.traffic = [wc]
		tw_sim._knock_traffic(wc, 1.0, 40.0, false)
		for i in 240:
			tw_sim._move_traffic(wc, dt, tw_sim._players_view())
			var yw: float = absf(float(wc.get("hit_yaw", 0.0)) + float(wc.get("sway", 0.0)))
			var reach: float = Sim.CAR_W * 0.5 * cos(yw) + Sim.CAR_LEN * 0.5 * sin(yw)
			held = held and absf(float(wc.x)) + reach <= tw_sim.track.TUNNEL_HALF + 0.001
	check(tun_s > 0.0 and held, "a car knocked aside (and spun) in a tunnel stops against the wall, no corner through it")
	# Side-swipe (D-152): touching a car alongside bumps both apart, no crash.
	var sw = Sim.new()
	sw.setup(7)
	sw.state = Sim.State.RACE
	sw.gear = Sim.Gear.HIGH
	sw.s = 100.0
	sw.v = 50.0
	sw.x = 0.1
	sw.traffic = [{"id": 1, "s": 100.5, "x": 1.875, "lane": 2, "v": 40.0, "hue": 0.0, "weave": 0.0,
		"last_ds": 0.5, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W}]
	sw.step(dt, false, false)
	check(sw.spin_t <= 0.0 and sw.v < 50.0 and sw.v > 44.0 and sw.lat_v < 0.0 and float(sw.traffic[0].shove) > 0.0,
		"a side-swipe bumps both cars apart without a crash")
	# Every crash ends stopped dead for CRASH_STOP s, then the car drives on (D-101).
	tr.traffic.clear()
	var stopped_for := 0.0
	var steps := 0
	while tr.spin_t > 0.0 and steps < 600:
		tr.step(dt, false, false)
		tr.traffic.clear()
		steps += 1
		if tr.stalled() and tr.v == 0.0:
			stopped_for += dt
	for i in 30:
		tr.step(dt, false, false)
	check(absf(stopped_for - Sim.CRASH_STOP) < 0.05 and tr.v > 0.0,
		"a crash ends with the car stopped for %.2f s, then it drives on" % stopped_for)
	# Then 3 s of immunity to traffic (D-125).
	check(tr.grace_t > 2.0, "after a crash the car is immune to traffic for a while")
	tr.traffic = [{"id": 9, "s": tr.s + 1.0, "x": tr.x, "lane": 2, "v": -25.0, "hue": 0.0, "weave": 0.0,
		"last_ds": 1.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W}]
	tr.step(dt, false, false)
	check(tr.spin_t <= 0.0, "an immune car drives through traffic")
	# Traffic keeps to its side (D-099): right lanes go our way, left lanes come
	# at us; some of it is trucks.
	var tf = Sim.new()
	tf.setup(7)
	tf.state = Sim.State.RACE
	var lanes_ok := true
	var seen := {"ahead": 0, "oncoming": 0, "truck": 0}
	for i in 400:
		tf.traffic.clear()
		tf._spawn_traffic()
		for t in tf.traffic:
			lanes_ok = lanes_ok and ((t.v < 0.0 and t.x < 0.0) or (t.v > 0.0 and t.x > 0.0))
			seen["oncoming" if t.v < 0.0 else "ahead"] += 1
			if t.kind == "truck":
				seen.truck += 1
	check(lanes_ok and seen.ahead > 100 and seen.oncoming > 100 and seen.truck > 40,
		"traffic drives on its own side, both directions, with trucks (%s)" % str(seen))
	# D-483: random traffic always leaves two lanes open, at any player speed.
	var open_ok := true
	var open_cars := 0
	var open_sig := {}
	for seed_i in 12:
		var ot = Sim.new()
		ot.setup(7)
		ot.randomize_traffic(seed_i)
		ot.state = Sim.State.RACE
		ot.s = 1000.0
		ot.track.ensure(4000.0)
		ot.traffic.clear()
		for i in 300:
			ot._spawn_traffic()
		open_cars += ot.traffic.size()
		var sig := ""
		for t in ot.traffic:
			sig += "%d:%d " % [int(t.lane), int(t.s)]
		open_sig[sig] = true
		var vp := 20.0
		while vp <= 110.0:
			for t in ot.traffic:
				var ct: float = vp - float(t.v)
				if ct <= 3.0:
					continue
				var lanes := {int(t.lane): true}
				for o in ot.traffic:
					var co: float = vp - float(o.v)
					var gap: float = (float(o.s) - ot.s) / maxf(co, 0.001) - (float(t.s) - ot.s) / ct
					if co > 3.0 and gap >= 0.0 and gap < 1.5:
						lanes[int(o.lane)] = true
				open_ok = open_ok and lanes.size() <= 2
			vp += 5.0
	check(open_ok and open_cars >= 12 * 8 and open_sig.size() == 12,
		"random traffic differs by seed and never fills more than two lanes at once (%d cars over 12 seeds)" % open_cars)
	var ho = Sim.new()
	ho.setup(7)
	ho.state = Sim.State.RACE
	ho.s = 100.0
	ho.v = 40.0
	ho.x = -1.875
	ho.traffic = [{"id": 1, "s": 104.6, "x": -1.875, "lane": 1, "v": -25.0, "hue": 0.0, "weave": 0.0,
		"last_ds": 5.2, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W}]
	ho.step(dt, false, false)
	check(ho.spin_t > 0.0 and not ho.flipping, "a head-on with an oncoming car crashes")
	# Oncoming drivers flash their high beams at a car in their lane (D-105).
	var hb = Sim.new()
	hb.setup(7)
	hb.state = Sim.State.RACE
	hb.s = 100.0
	hb.v = 30.0
	hb.x = -5.625
	hb.traffic = [{"id": 1, "s": 200.0, "x": -5.625, "lane": 0, "v": -25.0, "hue": 0.0, "weave": 0.0,
		"last_ds": 100.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W},
		{"id": 2, "s": 200.0, "x": -1.875, "lane": 1, "v": -25.0, "hue": 0.0, "weave": 0.0,
		"last_ds": 100.0, "kind": "car", "len": Sim.CAR_LEN, "w": Sim.CAR_W}]
	hb.step(dt, false, false)
	var honks := 0
	for e in hb.events:
		if e[0] == "high_beams":
			honks += 1
	check(hb.traffic[0].flash and not hb.traffic[1].flash and honks == 1,
		"an oncoming car flashes its high beams only at a car in its lane")
	hb.step(dt, false, false)
	check(hb.events.filter(func(e): return e[0] == "high_beams").is_empty(), "it honks only once")
	var tk = Sim.new()
	tk.setup(7)
	tk.state = Sim.State.RACE
	tk.s = 100.0
	tk.gear = Sim.Gear.HIGH
	tk.v = 70.0
	tk.x = 5.0
	tk.traffic = [{"id": 1, "s": 107.5, "x": 5.625, "lane": 3, "v": 22.0, "hue": 0.0, "weave": 0.0,
		"last_ds": 7.6, "kind": "truck", "len": Sim.TRUCK_LEN, "w": Sim.TRUCK_W}]
	tk.step(dt, false, false)
	check(tk.flipping, "rear-ending a truck at speed rolls the car over")
	# A big roadside object rolls the car over, away from the obstacle (D-098).
	var fl = Sim.new()
	fl.setup(7)
	fl.track.ensure(12000.0)   # past the beach stages, which have no rocks (D-225)
	var rock: Dictionary = {}
	for o in fl.track.objects:
		if o.kind == "rock":
			rock = o
			break
	fl.state = Sim.State.RACE
	fl.s = rock.s
	fl.x = rock.x - signf(rock.x) * 0.5
	fl.gear = Sim.Gear.HIGH
	fl.v = 60.0
	fl.step(dt, false, false)
	check(fl.flipping and fl.spin_t > Sim.SPIN_TIME and fl.flip_dir == -signf(rock.x),
		"hitting a rock flips the car over, away from it")
	check(fl.gear == Sim.Gear.LOW, "a crash shifts down to low gear by itself (D-112)")
	# The roll-over tumbles on down the road, then stops (D-105).
	check(fl.flip_turns == (2 if 60.0 * Sim.MPH >= Sim.DOUBLE_FLIP_MPH else 1),
		"a roll-over at 100+ mph rolls twice (D-206)")
	var s_hit: float = fl.s
	for i in int(fl.crash_anim * 60.0) + 2:
		fl.traffic.clear()
		fl.step(dt, false, false)
	check(fl.s - s_hit > 25.0 and fl.v > 10.0, "the car keeps advancing as it rolls over (%.0f m)" % (fl.s - s_hit))
	# ... then slides on its side, slowing down, before the stop (D-106).
	var slid := false
	var n_steps := 0
	while not fl.stalled() and n_steps < 600:
		fl.traffic.clear()
		fl.step(dt, false, false)
		slid = slid or fl.crash_slide
		n_steps += 1
	# Off-road crash: the car is put back on the road by the end of the stop (D-114).
	var off_x: float = fl.x
	while fl.spin_t > 0.0:
		fl.traffic.clear()
		fl.step(dt, false, false)
	check(absf(off_x) > Sim.RECOVER_X and absf(fl.x) <= Sim.RECOVER_X + 0.01,
		"a crash that ends off the road is put back on it (x %.1f -> %.1f)" % [off_x, fl.x])
	check(slid and fl.s - s_hit > 40.0,
		"after the roll the car slides to a stop (%.0f m in all), then stays stopped" % (fl.s - s_hit))
	fl.spin_t = 0.0
	fl.flipping = false
	fl._crash("chevron", 1.0)
	check(not fl.flipping, "a small sign only spins the car")
	var nm = Sim.new()
	nm.setup(7)
	nm.state = Sim.State.RACE
	nm.s = 100.0
	nm.gear = Sim.Gear.HIGH
	nm.v = 75.0
	nm.x = -1.0
	nm.traffic = [{"id": 1, "s": 100.5, "x": 1.875, "lane": 2, "v": 30.0, "hue": 0.3, "weave": 0.0, "last_ds": 0.5}]
	var near := false
	for i in 3:
		nm.step(dt, false, false)
		for e in nm.events:
			near = near or e[0] == "near_miss"
	check(near, "passing traffic closely scores a near miss")
	# Manual mode: no gas = no acceleration.
	var m = Sim.new()
	m.setup(7)
	m.state = Sim.State.RACE
	m.manual = true
	for i in 60:
		m.step(dt, false, false, false, false)
	check(m.v > 8.0, "4-button mode: the throttle is automatic (D-189)")
	var mv0: float = m.v
	for i in 30:
		m.step(dt, false, false, false, true)
	check(m.v < mv0 - 5.0 and m.braking, "4-button mode: the left magna brakes")
	# The shifter button flips the gear once per press; both flippers don't shift.
	var g0: int = m.gear
	m.shift_request = true
	m.step(dt, false, false)
	check(m.gear != g0 and not m.shift_request, "4-button shifter flips the gear")
	var g1: int = m.gear
	for i in 60:
		m.step(dt, true, true)
	check(m.gear == g1, "4-button mode: holding both flippers doesn't shift")
	m.state = Sim.State.COUNTDOWN
	m.shift_request = true
	m.step(dt, false, false)
	check(not m.shift_request, "a shifter press on the grid is dropped")


## Redline Zero (D-545): the pure simulation, played by its own autopilot.
## D-884: the three main guns are pick-ups.
func test_shmup_guns() -> void:
	const Sim = preload("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	var g = Sim.new()
	g.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		g.step(dt, false, false)
	g._wave_i = 9999
	g._flank_t = 9999.0
	g.enemies.clear()
	check(g.gun == "P" and g.weapon == 1, "the eagle starts with the red gun")
	var lance = Sim.new()
	lance.jet = "lance"
	check(lance.gun == "D", "the lance starts with the blue gun")
	g.give("P")
	g.give("P")
	g.give("P")
	check(g.gun == "P" and g.weapon == 4, "red pick-ups raise the red gun")
	g.give("G")
	check(g.gun == "G" and g.weapon == 1 and g.levels.P == 4, "another gun: Smart at level 1, and Vulkan keeps its 4")
	g.give("G")
	check(g.gun == "G" and g.weapon == 2, "the same gun again raises it")
	g.give("P")
	check(g.gun == "P" and g.weapon == 5 and g.levels.G == 2, "back to Vulkan: 5, and Smart keeps its 2")
	g.give("D")
	g.give("D")
	check(g.gun == "D" and g.weapon == 2 and g.levels.P == 5 and g.levels.G == 2, "each gun has its own level")
	var dying = Sim.new()
	dying.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		dying.step(dt, false, false)
	for k in ["P", "P", "P", "G", "G", "D"]:
		dying.give(k)
	var lv_before: Dictionary = dying.levels.duplicate()
	dying.safe_t = 0.0
	dying._player_hit(99.0)
	check(not dying.alive and dying.levels.P == int(lv_before.P) - 1 and dying.levels.G == int(lv_before.G) - 1 and dying.levels.D == 1,
		"a lost jet takes a level off every gun (%s, then %s)" % [str(lv_before), str(dying.levels)])
	var lance2 = Sim.new()
	lance2.jet = "lance"
	check(lance2.levels.D == 1 and lance2.levels.P == 0, "the lance holds the Laser at 1 and nothing else")
	var low = Sim.new()
	low.setup(3)
	low.give("G")
	check(low.gun == "G" and low.weapon == 1 and low.levels.P == 1, "a first Smart is level 1")
	# The green gun: weak shots that turn towards an enemy.
	g.give("G")
	g.give("G")
	g.give("G")
	check(g.gun == "G", "green")
	g.enemies.clear()
	g.shots.clear()
	g._fire_t = 0.0
	g._spawn("fighter", Vector2(g.player_x + 3.0, g.player_y - 8.0), "cork", {"speed": 0.0, "hp": 999})
	g.step(dt, false, false)
	check(g.shots.size() >= 3 and g.shots.all(func(s): return s.has("home") and is_equal_approx(float(s.dmg), float(Sim.GREEN_DMG[g.weapon - 1]))), "Smart shots do their level's damage and home")
	check(is_equal_approx(g._fire_t, Sim.FIRE_INTERVAL * Sim.GREEN_GAP - dt), "and come at their own pace")
	var vx0 := 0.0
	for s in g.shots:
		vx0 += float(s.vel.x)
	for i in 3:
		g.step(dt, false, false)
		g.enemies[0].pos = Vector2(g.player_x + 3.0, g.player_y - 8.0)
	var vx_far := 0.0
	for s in g.shots:
		vx_far += float(s.vel.x)
	check(absf(vx_far - vx0) < 0.001, "an enemy far off does not draw them (radius %.1f)" % (g.view_half * 2.0 * Sim.HOME_RADIUS))
	# D-886: near one, they turn towards it.
	g.shots.clear()
	g._fire_t = 0.0
	g.enemies[0].pos = Vector2(g.player_x + 1.2, g.player_y - 2.2)
	g.step(dt, false, false)
	vx0 = 0.0
	for s in g.shots:
		vx0 += float(s.vel.x)
	for i in 3:
		g.enemies[0].pos = Vector2(g.player_x + 1.2, g.player_y - 2.2)
		g.step(dt, false, false)
	var vx1 := 0.0
	for s in g.shots:
		vx1 += float(s.vel.x)
	check(vx1 > vx0 + 0.5, "near an enemy they turn towards it (%.1f then %.1f across)" % [vx0, vx1])
	# Two half points make one.
	var hp0: int = int(g.enemies[0].hp)
	g.shots.clear()
	g.shots.append({"id": 99001, "pos": g.enemies[0].pos, "vel": Vector2(0, -1), "dmg": 0.5, "by": 0})
	g.shots.append({"id": 99002, "pos": g.enemies[0].pos, "vel": Vector2(0, -1), "dmg": 0.5, "by": 0})
	g._move_shots(dt)
	check(int(g.enemies[0].hp) == hp0 - 1, "two half hits do one point (%d, %d)" % [hp0, int(g.enemies[0].hp)])
	# D-898: parts over a point carry on to the next hit: 1.5 and 1.5 make 3.
	hp0 = int(g.enemies[0].hp)
	for i in 2:
		g.shots.append({"id": 99003 + i, "pos": g.enemies[0].pos, "vel": Vector2(0, -1), "dmg": 1.5, "by": 0})
	g._move_shots(dt)
	check(int(g.enemies[0].hp) == hp0 - 3, "two hits of one and a half do three points")
	# D-897: a Smart shot turns at its own pilot's level, whatever the first pilot flies.
	var turned: Array = []
	for lead_level in [1, 5]:
		var co = Sim.new()
		co.set_players(2)
		co.setup(3)
		co.pilots[0].levels.P = lead_level
		co._spawn("fighter", Vector2(1.0, 0.0), "cork", {"speed": 0.0, "hp": 999})
		co.cur = co.pilots[1]
		co.gun = "G"
		co.player_x = 0.0
		co.player_y = 1.6
		co._fire_t = 0.0
		co._fire(dt)
		co.cur = co._lead()
		co._steer_shot(co.shots[0], dt)
		turned.append(float(co.shots[0].vel.x))
	check(turned[0] > 0.1 and is_equal_approx(turned[0], turned[1]), "player 2's Smart does not turn by player 1's gun (%s)" % str(turned))
	check(Sim.DROP_CYCLE.has("D") and Sim.DROP_CYCLE.has("G") and Sim.DROP_CYCLE.has("S"), "the guns and the shield all drop")
	# D-885: a gun capsule turns through the three guns while it is out.
	var cyc = Sim.new()
	cyc.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		cyc.step(dt, false, false)
	cyc._wave_i = 9999
	cyc._flank_t = 9999.0
	cyc.spawn_pickup("P", Vector2(cyc.player_x + 3.0, -3.0))
	cyc.pickups[0].vel = Vector2.ZERO   # (it hangs where it is, out of the jet's reach)
	var seen := {}
	var first := str(cyc.pickups[0].kind)
	for i in int((Sim.GUN_CYCLE - 0.3) / dt):
		cyc.step(dt, false, false)
	var before := str(cyc.pickups[0].kind)
	for i in int(0.6 / dt):
		cyc.step(dt, false, false)
	check(first == "P" and before == "P" and str(cyc.pickups[0].kind) == "D", "an uncollected gun capsule changes gun every %.0f s" % Sim.GUN_CYCLE)
	for i in int(2.0 * Sim.GUN_CYCLE / dt):
		if cyc.pickups.is_empty():
			break
		seen[str(cyc.pickups[0].kind)] = true
		cyc.step(dt, false, false)
	check(seen.size() == 3, "and goes through all three (%s)" % str(seen.keys()))


## D-900, D-901, D-903: points for flying well, the stage's results, a table for each difficulty.
func test_shmup_scoring() -> void:
	const Sim = preload("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	var s = Sim.new()
	s.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		s.step(dt, false, false)
	s._wave_i = 9999
	s._flank_t = 9999.0
	s.enemies.clear()
	var pay := func(escapes: bool) -> int:
		var before: int = s.score
		var gid: int = s._group(2, false)
		var a: Dictionary = s._spawn("fighter", Vector2(0, -2), "cork", {"group": gid})
		var b: Dictionary = s._spawn("fighter", Vector2(1, -2), "cork", {"group": gid})
		s._hurt(a, 999)
		if escapes:
			s.enemies.erase(b)
			s._group_lost(b, false)
			return s.score - before - 100
		s._hurt(b, 999)
		return s.score - before - 200
	check(pay.call(false) == Sim.FLIGHT_BONUS and pay.call(false) == 2 * Sim.FLIGHT_BONUS, "whole flights in a row pay more each time")
	check(pay.call(true) == 0 and s.flight_chain == 0, "one that gets away: no bonus, and the chain ends")
	check(pay.call(false) == Sim.FLIGHT_BONUS, "and starts again from one")
	s.flight_chain = 50
	check(pay.call(false) == Sim.FLIGHT_BONUS * Sim.FLIGHT_CHAIN_MAX, "the chain's pay has a ceiling")
	check(s.stage_flights == 4 and s.stage_enemies >= 10, "the stage counts its flights and enemies")
	# A roll that throws back a ball and a shell.
	s.enemies.clear()
	s.shots.clear()
	s.roll_t = 0.1
	var was: int = s.score
	for kind in ["ball", "shell"]:
		s._bullet(Vector2(s.player_x, s.player_y), Vector2(0, 1), kind)
	var told := 0
	for i in 12:
		s.step(dt, false, false)
		for e in s.events:
			if e[0] == "thrown_bonus":
				told = int(e[2])
	check(s.score - was == 3 * Sim.THROWN_BONUS and told == 3 * Sim.THROWN_BONUS, "thrown-back bullets pay, a shell twice (%d, told %d)" % [s.score - was, told])
	s.stage_thrown_points = Sim.THROWN_STAGE_MAX
	was = s.score
	s.roll_t = 0.1
	s._bullet(Vector2(s.player_x, s.player_y), Vector2(0, 1), "ball")
	s._move_bullets(dt)
	check(s.score == was, "but only so much a stage")
	# A stage without a hit, and one with.
	for hits in [0, 1]:
		var l = Sim.new()
		l.setup(3)
		for i in int(Sim.TAKEOFF_TIME / dt) + 2:
			l.step(dt, false, false)
		if hits > 0:
			l.safe_t = 0.0
			l._player_hit()
		l.debug_clear()
		var before: int = 0
		for i in int((Sim.CLEAR_TIME + Sim.LANDING_TIME + 1.0) / dt):
			if l.state != Sim.State.LANDED:
				before = l.score
			l.step(dt, false, false)
		var t: Dictionary = l.tally
		check(l.state == Sim.State.LANDED and t.clean == ([0] if hits == 0 else []), "no damage: only without a hit (%d)" % hits)
		check(l.score - before == int(t.landing_bonus) + int(t.bomb_bonus) + (Sim.NO_DAMAGE_BONUS if hits == 0 else 0), "and it is paid at the landing (%d)" % hits)
		check(int(t.kills) <= int(t.enemies), "no more shot down than were sent (%d of %d)" % [int(t.kills), int(t.enemies)])
	# The tables.
	var hs = load("res://core/high_scores.gd").new()
	check(hs.shown_table("breakout") == "breakout" and hs.shown_table("shmup").begins_with("shmup_") and hs.shown_table("racer").begins_with("racer_"),
		"Redline Zero and Turbo Run show a difficulty's table, the others their own")
	check(hs.table_note("breakout") == "" and hs.table_note("shmup_hard") != "" and hs.table_note("racer_pursuit") != "", "and names it")
	hs.free()
	var game = load("res://games/shmup/game.gd").new()
	game.sim = Sim.new()
	game.sim.setup(3, "hard")
	check(game.score_table() == "shmup_hard", "a full run goes to its difficulty's table")
	game._practice = true
	check(game.score_table() == "", "a practice run to none")
	game.free()


func test_shmup_sim() -> void:
	var Sim = load("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	# D-844: with auto fire off, nothing is fired until the button is pressed; a press is a burst (D-850: eight shots) in a row.
	var mf = Sim.new()
	mf.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		mf.step(dt, false, false)
	mf._wave_i = 9999
	mf._flank_t = 9999.0
	mf.god = true
	mf.enemies.clear()
	mf.shots.clear()
	mf.auto_fire = false
	var burst_n := 0
	for i in 120:
		mf.step(dt, false, false)
		burst_n += mf.events.count(["fire"])
	check(burst_n == 0, "shmup: auto fire off: no shots without a press")
	mf.step(dt, false, false, false, false, true)
	burst_n = mf.events.count(["fire"])
	check(burst_n == 1, "shmup: auto fire off: the press fires at once")
	for i in 120:
		mf.step(dt, false, false)
		burst_n += mf.events.count(["fire"])
	check(burst_n == Sim.BURST_SHOTS, "shmup: auto fire off: a press is a whole burst, and no more")
	mf.auto_fire = true
	burst_n = 0
	for i in 60:
		mf.step(dt, false, false)
		burst_n += mf.events.count(["fire"])
	check(burst_n >= 7, "shmup: auto fire on: the guns fire by themselves")
	# Every stage script is in time order, ends with its boss, and names known waves.
	for st in Sim.STAGES:
		var last := -1.0
		var ordered := true
		for w in st.waves:
			ordered = ordered and float(w[0]) >= last
			last = float(w[0])
		check(ordered and str(st.waves[-1][1]) == "boss", "stage %s: waves in order, boss last" % st.scenery)
		# D-675: as played: half as long again, still in order, and quiet before the boss.
		var played: Array = Sim.stretched(st.waves)
		var in_order := true
		for i in range(1, played.size()):
			in_order = in_order and float(played[i][0]) >= float(played[i - 1][0])
		check(in_order and played.size() > st.waves.size() and str(played[-1][1]) == "boss"
			and float(played[-1][0]) >= float(st.waves[-1][0]) * 1.5 - 0.01
			and float(played[-1][0]) - float(played[-2][0]) >= Sim.BOSS_QUIET - 0.01,
			"stage %s: played half as long again, a quiet stretch before its boss" % st.scenery)
	# D-650: the kamikaze drones and the raider.
	var dr = Sim.new()
	dr.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		dr.step(dt, false, false)
	dr._wave_i = 9999
	dr._flank_t = 9999.0
	dr.god = true
	dr.enemies.clear()
	dr._wave("drones", 0.0, {})
	var drone_n: int = dr.enemies.size()
	var d0: Dictionary = dr.enemies[0]
	var shot_by_drones := 0
	for n in 100:
		dr.shots.clear()
		shot_by_drones += dr.bullets.size()
		dr.bullets.clear()
		dr.step(dt, false, true)
	check(drone_n >= 6 and shot_by_drones == 0 and float(d0.pos.x) > 0.3,
		"drones: six come, none shoots, they turn onto the jet (x %.2f)" % float(d0.pos.x))
	# D-775: the patrol boats (two abreast, fans of three) and the missile truck (rockets).
	dr.enemies.clear()
	dr._wave("patrol", 0.0, {})
	var boats: int = dr.enemies.size()
	var boat_balls := 0
	for n in 420:
		dr.shots.clear()
		boat_balls += dr.bullets.size()
		dr.bullets.clear()
		dr.step(dt, false, true)
	check(boats == 2 and boat_balls >= 6 and boat_balls % 3 == 0, "patrol boats: two come and fire fans of three (%d, %d)" % [boats, boat_balls])
	dr.enemies.clear()
	dr.bullets.clear()
	dr._wave("sams", 2.0, {})
	var sam_rockets := 0
	for n in 420:
		dr.shots.clear()
		for ev in dr.events:
			if str(ev[0]) == "enemy_spawn" and str(ev[2]) == "rocket":
				sam_rockets += 1
		dr.step(dt, false, true)
	check(sam_rockets >= 1, "the missile truck fires rockets at the jet (%d)" % sam_rockets)
	# D-772: an ace fighter has twice a plain one's hit points; a stinger drone shoots.
	dr.enemies.clear()
	dr._wave("v", 0.0, {})
	var plain_hp: int = dr.enemies[0].hp / (2 if dr.enemies[0].get("elite", false) else 1)
	dr.enemies.clear()
	dr._wave("aces", 1.0, {})
	check(dr.enemies.size() == 3 and int(dr.enemies[0].hp) == plain_hp * 2, "aces: three, twice the hit points (%d, %d)" % [int(dr.enemies[0].hp), plain_hp])
	dr.enemies.clear()
	dr.bullets.clear()
	dr._wave("stingers", 0.0, {})
	var stings := 0
	for n in 360:
		dr.shots.clear()
		stings += dr.bullets.size()
		dr.bullets.clear()
		dr.step(dt, false, true)
	check(stings >= 5, "stinger drones hover and shoot (%d)" % stings)
	dr.enemies.clear()
	dr._wave("raider", 0.0, {})
	var rd: Dictionary = dr.enemies[0]
	var from_below: bool = float(rd.pos.y) > Sim.HALF_H
	var rd_fired := 0
	dr.god = false
	var lives0: int = dr.lives
	var shield0: float = dr.shield
	for n in 150:   # it comes up past us: nothing is lost
		dr.shots.clear()
		dr.bullets.clear()
		dr.step(dt, false, false)
	var unhurt: bool = dr.lives == lives0 and dr.shield == shield0
	dr.god = true
	for n in 300:
		dr.shots.clear()
		rd_fired += dr.bullets.size()
		dr.bullets.clear()
		dr.step(dt, false, false)
	check(from_below and unhurt and int(rd.phase) >= 1 and float(rd.pos.y) < 0.0 and rd_fired > 6,
		"raider: comes up from behind without ramming, holds ahead and fires back (%d bullets)" % rd_fired)
	check(Sim.BOSSES.size() == Sim.STAGES.size(), "a boss for every stage")
	# Take-off, then play on autopilot with nothing able to hurt it, up to stage 2.
	var sim = Sim.new()
	sim.setup(3, "normal")
	check(sim.state == Sim.State.TAKEOFF and sim.alt == 0.0 and sim.shield == 3.0 and sim.shield_cap == 3, "starts on the deck with a full shield")
	sim.god = true
	var spawned := {}
	var fired := false
	var bullets := 0
	var cleared := false
	var landed := ""
	var in_field := true
	for i in int(240.0 / dt):
		var d: int = sim.auto_dir()
		sim.step(dt, d < 0, d > 0, false)
		in_field = in_field and absf(sim.player_x) <= Sim.PLAYER_REACH + 0.001
		for e in sim.events:
			match e[0]:
				"enemy_spawn": spawned[e[2]] = true
				"fire": fired = true
				"enemy_fire": bullets += 1
				"boss_dead": cleared = true
				"landed": landed = e[1]
		if sim.stage == 2:
			break
	check(in_field, "the jet stays inside its reach")
	check(fired and sim.score > 5000, "auto-fire scores (%d)" % sim.score)
	for k in ["fighter", "heli", "bomber", "gunboat", "battleship"]:
		check(spawned.has(k), "stage 1 brings a %s" % k)
	check(bullets > 20, "enemies fire back (%d bullets)" % bullets)
	check(cleared and landed != "" and sim.stage == 2, "boss down, landed (%s), on to stage 2 (stage %d)" % [landed, sim.stage])
	check(landed == "perfect" or landed == "good", "the autopilot lines up with the deck (%s)" % landed)
	# Power-ups: each does its job; a second one of a kind is points.
	var p = Sim.new()
	p.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		p.step(dt, false, false)
	check(p.state == Sim.State.PLAY and p.alt == 1.0, "airborne after take-off")
	var tk = Sim.new()   # D-607: nothing steers it through the take-off loop, the stick included
	tk.setup(3)
	tk.axis = 1.0
	for i in int(Sim.TAKEOFF_TIME / dt) - 2:
		tk.step(dt, false, true)
	check(tk.state == Sim.State.TAKEOFF and absf(tk.player_x) < 0.001, "no steering through the take-off loop, by button or stick (%.2f)" % tk.player_x)
	for i in 30:
		tk.step(dt, false, true)
	check(tk.player_x > 0.5, "and then it steers")
	p._wave_i = 9999
	p.shots.clear()
	p._fire_t = 0.0
	p.step(dt, false, false)
	var w1: int = p.shots.size()
	p.give("P")
	check(p.weapon == 2, "P raises the gun a level")
	p.shots.clear()
	p._fire_t = 0.0
	p.step(dt, false, false)
	check(w1 == 1 and p.shots.size() == 2, "one line of shots to begin with, two at the next level (%d, then %d)" % [w1, p.shots.size()])
	for i in 6:
		p.give("P")
	check(p.weapon == Sim.MAX_WEAPON and p.score >= 2000, "the gun stops at its top level; extra P scores")
	# D-594: the top level lasts 10 s, then it is the level below.
	for i in int((Sim.TOP_WEAPON_TIME - 0.5) / dt):
		p.step(dt, false, false)
	var still_top: bool = p.weapon == Sim.MAX_WEAPON
	for i in int(1.0 / dt):
		p.step(dt, false, false)
	check(still_top and p.weapon == Sim.MAX_WEAPON - 1, "the top level runs out after %d s" % int(Sim.TOP_WEAPON_TIME))
	p.give("P")
	check(p.weapon == Sim.MAX_WEAPON and is_equal_approx(p.weapon_t, Sim.TOP_WEAPON_TIME), "and a P brings it back")
	p.give("S")
	p.give("K")
	p.give("B")
	check(p.shield == 3.0 and p.score >= 4000 and p.sidekicks and p.bombs == Sim.START_BOMBS + 1, "wingmen and a bomb; S with a full shield scores")
	# A capsule falling onto the jet is caught.
	p.spawn_pickup("B", Vector2(p.player_x, Sim.PLAYER_Y - 1.5))
	p.pickups[-1].vel = Vector2(0.0, 2.0)
	for i in 90:
		p.step(dt, false, false)
	check(p.bombs == Sim.START_BOMBS + 2, "a falling capsule is caught (%d bombs)" % p.bombs)
	# Medals chain up, and a missed one breaks the chain.
	var s0: int = p.score
	p.give("M")
	p.give("M")
	check(p.score - s0 == int(Sim.MEDAL_VALUES[0]) + int(Sim.MEDAL_VALUES[1]) and p.medal_chain == 2, "medals chain")
	p.spawn_pickup("M", Vector2(-3.5 if p.player_x > 0.0 else 3.5, Sim.HALF_H))
	for i in 30:
		p.step(dt, false, false)
	check(p.medal_chain == 0, "a missed medal breaks the chain")
	# The shield (D-563): a hit takes part of a level, which comes back; a level emptied is lost.
	p.difficulty = "hard"   # (whole hits: D-800 gave normal 0.85 of each)
	p.safe_t = 0.0
	p._bullet(Vector2(p.player_x, Sim.PLAYER_Y - 0.3), Vector2(0, 5.0))
	for i in 10:
		p.step(dt, false, false)
	check(p.alive and is_equal_approx(p.shield, 3.0 - Sim.DMG_BULLET) and p.shield_cap == 3, "a bullet takes part of a shield level (%.2f)" % p.shield)
	check(p.weapon == Sim.MAX_WEAPON and p.sidekicks, "and nothing else")
	for i in int((Sim.SHIELD_REGEN_DELAY + Sim.DMG_BULLET / Sim.SHIELD_REGEN + 0.5) / dt):
		p.step(dt, false, false)
	check(p.shield == 3.0, "the shield comes back slowly")
	p.safe_t = 0.0
	p._player_hit(Sim.DMG_CRASH)
	check(Sim.DMG_CRASH > Sim.DMG_SHELL and Sim.DMG_SHELL > Sim.DMG_BULLET, "a crash costs more than a shell, a shell more than a bullet")
	check(is_equal_approx(p.shield, 3.0 - Sim.DMG_CRASH) and p.shield_cap == 2, "a crash empties a level: that level is lost")
	for i in int(20.0 / dt):
		p.step(dt, false, false)
	check(p.shield == 2.0, "it only recovers up to the levels it still has (%.2f)" % p.shield)
	p.give("S")
	check(p.shield == 3.0 and p.shield_cap == 3, "an S capsule gives a level back")
	p.safe_t = 0.0
	p._player_hit(1.0)
	p.safe_t = 0.0
	p._player_hit(1.0)
	check(p.alive and p.shield == 1.0 and p.shield_cap == 1 and p.shield >= Sim.SHIELD_LOW, "two levels gone, one left")
	p.safe_t = 0.0
	p._player_hit(0.5)
	check(p.alive and p.shield < Sim.SHIELD_LOW, "under a quarter of the whole bar the jet is in trouble")
	p.safe_t = 0.0
	p.lives = 1
	p._player_hit(0.5)
	check(not p.alive and p.shield == 0.0, "with all three levels gone the jet is lost")
	for i in int((Sim.RESPAWN_DELAY + 0.3) / dt):
		p.step(dt, false, false)
	check(p.state == Sim.State.OVER, "and with no spare jets the game is over")
	# Fighters go where they point and turn onto the jet (D-580).
	var dg = Sim.new()
	dg.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		dg.step(dt, false, false)
	dg._wave_i = 9999
	dg.god = true
	var hunter: Dictionary = dg._spawn("fighter", Vector2(-5.0, -Sim.HALF_H + 1.5), "hunt", {"speed": 4.6, "side": 1.0, "phase": 1})
	var straight := true
	var closest := 99.0
	var max_turn := 0.0
	for i in 240:
		var before: Vector2 = hunter.pos
		dg.step(dt, false, false)
		if not dg.enemies.has(hunter):
			break
		var moved: Vector2 = hunter.pos - before
		if moved.length() > 0.001:
			straight = straight and absf(wrapf(moved.angle() - float(hunter.heading), -PI, PI)) < 0.01
		closest = minf(closest, (hunter.pos as Vector2).distance_to(Vector2(dg.player_x, Sim.PLAYER_Y)))
		max_turn = maxf(max_turn, absf(float(hunter.turn)))
	check(straight, "a hunter always moves the way it points")
	check(closest < 4.0 and int(hunter.phase) == 2, "it turns onto the jet, closes in (%.1f) and breaks away" % closest)
	check(max_turn <= Sim.BREAK_TURN + 0.01 and max_turn > Sim.HUNT_TURN, "it turns no harder than a fighter can; hardest in the break")
	var cork: Dictionary = dg._spawn("fighter", Vector2(2.0, -Sim.HALF_H + 1.0), "cork", {"speed": 5.2, "side": 1.0})
	var turned := 0.0
	for i in 200:
		var h0 := float(cork.heading)
		dg.step(dt, false, false)
		turned += absf(wrapf(float(cork.heading) - h0, -PI, PI))
	check(turned > TAU * 0.95, "a corkscrew flies a full hard turn (%.1f rad)" % turned)
	# Diving in from above (D-583): out of the fight until it is down.
	var diver: Dictionary = dg._spawn("fighter", Vector2(0.0, -5.0), "hunt", {"speed": 4.6, "phase": 1, "entering": true, "dive": Sim.DIVE_TIME, "heading": -PI * 0.5})
	dg.god = false
	dg.safe_t = 0.0
	dg.bullets.clear()
	var h_before := float(diver.heading)
	var total := 0.0
	for i in int(Sim.DIVE_TIME / dt) - 2:
		var h0 := float(diver.heading)
		dg.step(dt, false, false)
		total += absf(wrapf(float(diver.heading) - h0, -PI, PI))
	check(dg.enemies.has(diver) and diver.entering and not dg._targetable(diver) and dg.bullets.is_empty(), "a diving fighter is out of reach and holds its fire")
	check(total > PI * 0.85 and total < PI * 1.05, "it comes down in one half turn (%.1f rad)" % total)
	for i in 6:
		dg.step(dt, false, false)
	check(not diver.entering, "and then it is in the fight")
	check(absf(wrapf(float(diver.heading) - PI * 0.5, -PI, PI)) < 0.6, "nose down the screen (%.2f rad)" % float(diver.heading))
	# Wingmen are shot down one at a time (D-573).
	var w = Sim.new()
	w.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		w.step(dt, false, false)
	w._wave_i = 9999
	w.give("K")
	w._bullet(Vector2(w.player_x - Sim.SIDEKICK_X, Sim.PLAYER_Y + Sim.SIDEKICK_Y - 0.4), Vector2(0, 5.0))
	for i in 12:
		w.step(dt, false, false)
	check(w.kicks[0] and w.kick_hp[0] == Sim.KICK_HP - 1 and w.bullets.is_empty(), "D-658: a bullet hurts the left wingman, it flies on")
	for n in Sim.KICK_HP - 1:
		for i in 30:
			w.step(dt, false, false)
		w._bullet(Vector2(w.player_x - Sim.SIDEKICK_X, Sim.PLAYER_Y + Sim.SIDEKICK_Y - 0.4), Vector2(0, 5.0))
		for i in 12:
			w.step(dt, false, false)
	check(not w.kicks[0] and w.kicks[1] and w.shield == 3.0 and w.bullets.is_empty(), "three bullets shoot down the left wingman only")
	w.give("K")
	check(w.kicks[0] and w.kicks[1] and w.kick_hp[0] == Sim.KICK_HP, "a K capsule brings the lost wingman back, whole")
	# Bombs: holding both flippers for BOMB_HOLD drops one; it clears bullets and hurts everything.
	var b = Sim.new()
	b.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		b.step(dt, false, false)
	b._wave_i = 9999
	var tank: Dictionary = b._spawn("tank", Vector2(3.5, -3), "ground")
	b._bullet(Vector2(3.0, -6.0), Vector2(0, 1.0))
	var x0: float = b.player_x
	for i in int(Sim.BOMB_HOLD / dt) - 5:
		b.step(dt, true, true)
	check(b.bombs == Sim.START_BOMBS and b.bomb_hold > 0.0, "the bomb charges while both flippers are held")
	b.step(dt, false, false)
	check(b.bombs == Sim.START_BOMBS and b.bomb_hold == 0.0, "letting go early cancels it at no cost")
	for i in int(Sim.BOMB_HOLD / dt) + 3:
		b.step(dt, true, true)
	check(b.bombs == Sim.START_BOMBS - 1 and b.enemies.has(tank) and b.bomb_up > 0.0, "the bomb is let go: the jet climbs, nothing has gone off yet (D-604)")
	for i in int((Sim.BOMB_CLIMB + Sim.BOMB_FALL) / dt) + 2:
		b.step(dt, true, true)
	check(b.bullets.is_empty() and not b.enemies.has(tank), "it goes off in the middle: clears bullets and destroys a tank")
	check(b.safe_t > 0.0, "nothing can touch the jet meanwhile")
	check(absf(b.player_x - x0) < 0.01, "the jet holds still while both flippers are held")
	for i in 30:
		b.step(dt, true, true)
	check(b.bombs == Sim.START_BOMBS - 1, "one hold, one bomb")
	b.bomb_t = 0.0
	b.step(dt, false, false, true)
	check(b.bombs == Sim.START_BOMBS - 2, "a magna save drops a bomb at once")
	b.bomb_t = 0.0
	b.step(dt, false, false, true)
	check(b.bombs == 0, "no bombs left: nothing drops")
	# D-609: no S for a full shield; no steering at the end of the approach;
	# flights from the sides; the boss's spiral and beam.
	var hd = Sim.new()
	hd.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		hd.step(dt, false, false)
	hd._drop_i = 1   # the cycle's first S
	var in_place := {}
	for i in 60:
		hd._drop_i = 1
		in_place[hd._next_drop()] = true
	check(in_place.size() == 3 and Sim.GUNS.all(func(k): return in_place.has(k)), "a full shield: the S capsule is any of the guns (%s)" % str(in_place.keys()))
	hd._drop_i = 1
	hd.shield = 1.5
	hd.shield_cap = 2
	check(hd._next_drop() == "S", "a worn shield still gets its S")
	hd.shield = 3.0
	hd.shield_cap = 3
	hd.god = true
	hd.enemies.clear()
	hd._flank_t = 0.01
	hd.step(dt, false, false)
	var outside := 0
	for e in hd.enemies:
		if absf(e.pos.x) > Sim.HALF_W:
			outside += 1
	check(outside >= 3, "a flight comes in from the side (%d)" % outside)
	for i in int(3.2 / dt):
		hd.shots.clear()   # (they cross the jet's line of fire)
		hd.step(dt, false, false)
	var inside := 0
	for e in hd.enemies:
		if e.path in ["flank", "hunt"] and absf(e.pos.x) < Sim.HALF_W:
			inside += 1
	check(inside >= 2, "and flies into the fight, one well behind the other (%d)" % inside)
	hd.debug_boss()
	var hurt_early := false
	var fired_early := false
	for i in 900:
		var n_shots: int = hd.shots.size()
		hd.step(dt, false, false)
		hd.player_x = 0.0   # under it, firing all the way
		if not hd.boss.is_empty() and hd.boss.entering:
			fired_early = fired_early or hd.shots.size() > n_shots
			hd._hurt(hd.boss, 50)
			hurt_early = hurt_early or int(hd.boss.hp) < int(hd.boss.max_hp)
		if not hd.boss.is_empty() and not hd.boss.entering:
			break
	check(not hurt_early and int(hd.boss.hp) == int(hd.boss.max_hp), "a boss can't be hurt while it comes in (D-616)")
	check(not fired_early, "D-797: the jet holds its fire from the WARNING until the boss is in place")
	hd._hurt(hd.boss, 5)
	check(int(hd.boss.hp) == int(hd.boss.max_hp) - 5, "once in place it can")
	var shots_before: int = hd.shots.size()
	hd._fire(1.0)
	check(hd.shots.size() > shots_before, "D-797: and the jet fires again once it is in place")
	hd.shots.resize(shots_before)
	check(not hd.boss.is_empty() and not hd.boss.entering, "the boss is in place")
	check(not (4 in hd.boss.attacks) and hd.boss.attacks.size() == 5, "the first boss has its turrets' four attacks and a ring: no beam yet (D-613, D-771)")
	hd.step(dt, false, false)
	check(hd.boss.aims.size() == 5 and absf(float(hd.boss.aims[0]) - float(hd.boss.aims[3])) > 0.001, "each of its five turrets aims on its own (D-613)")
	hd.boss.attacks = [5]
	hd.boss.fire = 0.0
	hd.bullets.clear()
	hd.step(dt, false, false)
	var shells := 0
	for bl in hd.bullets:
		if bl.kind == "shell": shells += 1
	check(shells == 6, "the bow turrets fire three shells each (%d)" % shells)
	var tip: Vector2 = hd.boss_mouth()
	# D-761: the barrel's end as the view sees it: at its turret's height, up the slope.
	var mm: Array = hd.boss.mounts[int(hd.boss.main)]
	var bore := Vector2.from_angle(float(hd.boss.aims[int(hd.boss.main)]))
	var seen: Vector2 = hd._mount(hd.boss, mm[0], bore * float(mm[1]), float(mm[3]))
	var turret: Vector2 = hd._mount(hd.boss, mm[0], Vector2.ZERO, float(mm[3]))
	check(tip.distance_to(seen) < 0.01 and tip.distance_to(turret) > Sim.BOSS_SIZE, "it fires from the tips of its barrels, as they are seen (D-611, D-761)")
	hd.boss.attacks = [3]
	hd.boss.phase = 0
	hd.boss.burst = 0
	hd.boss.fire = 0.0
	hd.bullets.clear()
	for i in 70:
		hd.step(dt, false, false)
	var up := 0
	var down := 0
	for bl in hd.bullets:
		if bl.vel.y < 0.0: up += 1
		else: down += 1
	check(up >= 3 and down >= 3, "the boss fires a spiral, all the way round (%d up, %d down)" % [up, down])
	hd.boss.attacks = [4]
	hd.boss.phase = 0
	hd.boss.burst = 0
	hd.boss.fire = 0.0
	hd.god = false
	hd.step(dt, false, false)
	check(int(hd.boss.beam) == 1, "then its beam charges")
	for i in int(Sim.BEAM_CHARGE / dt) - 4:
		hd.bullets.clear()
		hd.safe_t = 0.0
		hd.player_x = hd.boss_mouth().x
		hd.step(dt, false, false)
	check(int(hd.boss.beam) == 1 and hd.shield == 3.0, "the charge hurts nothing")
	for i in 12:
		hd.bullets.clear()
		hd.player_x = hd.boss_mouth().x
		hd.step(dt, false, false)
	check(int(hd.boss.beam) == 2 and hd.shield < 3.0, "the beam burns what is under it (shield %.1f)" % hd.shield)
	hd.god = true
	for i in int(Sim.BEAM_TIME * float(hd.boss.get("beam_long", 1.0)) / dt) + 2:   # D-744: the wing's lasts twice as long
		hd.step(dt, false, false)
	check(int(hd.boss.beam) == 0, "and stops")
	# D-751, D-753: the robot's laser follows the jet as it charges, from its
	# muzzle (off to one side) through the jet's middle, and holds on where it was.
	var rb = Sim.new()
	rb.setup(3, "normal", 5)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		rb.step(dt, false, false)
	rb.god = true
	rb.enemies.clear()
	rb.debug_boss()
	for i in 900:
		rb.step(dt, false, false)
		if not rb.boss.is_empty() and not rb.boss.entering:
			break
	check(str(rb.boss.get("kind", "")) == "mecha_tank" and rb.boss.get("beam_track", false), "stage 5's boss has a tracking laser")
	rb.boss.attacks = [4]
	rb.boss.phase = 0
	rb.boss.fire = 0.0
	var miss := 99.0
	for i in 600:
		rb.player_x = 3.0
		rb.bullets.clear()
		rb.step(dt, false, false)
		if int(rb.boss.beam) == 2:
			var line := Vector2.from_angle(float(rb.boss.aim))
			miss = absf((Vector2(rb.player_x, rb.player_y) - rb.boss_mouth()).cross(line))
			break
	check(miss < 0.15, "it fires through the jet's middle, off to the side (%.2f off)" % miss)
	# D-769: the second jet: faster, hurt more by each hit, one narrow line of fire that hits harder.
	var lj = Sim.new()
	lj.jet = "lance"
	lj.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		lj.step(dt, false, false)
	lj._wave_i = 9999
	lj._flank_t = 9999.0
	lj.enemies.clear()
	lj.weapon = 5
	lj.weapon_t = 99.0
	lj.shots.clear()
	lj._fire_t = 0.0
	lj.step(dt, false, false)
	var widest := 0.0
	var volley := 0
	for sh in lj.shots:
		widest = maxf(widest, absf(float(sh.pos.x) - lj.player_x))
		volley += int(sh.dmg)
		check(absf(float(sh.vel.x)) < 0.001, "the lance's shots fly straight ahead")
	check(lj.shots.size() == 3 and widest < 0.2 and volley == 12, "at full power the lance fires three hard shots close together (%d, %.2f, %d)" % [lj.shots.size(), widest, volley])
	var before_hit: float = lj.shield
	lj.safe_t = 0.0
	lj._player_hit(Sim.DMG_BULLET)
	check(absf((before_hit - lj.shield) - Sim.DMG_BULLET * 1.4 * float(Sim.DIFFICULTIES[lj.difficulty].damage)) < 0.001, "a hit takes 1.4 times as much of its shield")
	var top_vx := 0.0
	for i in 20:
		lj.step(dt, false, true)
		top_vx = maxf(top_vx, lj.player_vx)
	check(top_vx > Sim.PLAYER_MAX_SPEED * Sim.DIGITAL_SPEED * 1.2, "and it flies a quarter faster across (%.1f)" % top_vx)
	# D-771: every boss goes through all of its attacks, and each one fires.
	for bs in Sim.BOSSES.size():
		var bt = Sim.new()
		bt.setup(3, "normal", bs + 1)
		for i in int(Sim.TAKEOFF_TIME / dt) + 2:
			bt.step(dt, false, false)
		bt.god = true
		bt.enemies.clear()
		bt.debug_boss()
		var attacks_seen := {}
		var attacks_fired := {}
		for i in int(150.0 / dt):
			var had: int = bt.bullets.size() + bt.enemies.size()
			bt.step(dt, false, false)
			bt.shots.clear()
			bt.player_x = sin(i * 0.01) * 3.0
			if bt.boss.is_empty():
				break
			if not bt.boss.entering:
				var now_attack: int = int(bt.boss.attacks[int(bt.boss.phase) % (bt.boss.attacks as Array).size()])
				attacks_seen[now_attack] = true
				if bt.bullets.size() + bt.enemies.size() > had or int(bt.boss.beam) != 0:
					attacks_fired[now_attack] = true
		var every_attack := true
		for at in bt.boss.attacks:
			every_attack = every_attack and attacks_fired.has(int(at))
		check(every_attack, "boss %d (%s) fires in every one of its attacks %s (%s)" % [bs + 1, str(Sim.BOSSES[bs].kind), str(Sim.BOSSES[bs].attacks), str(attacks_fired.keys())])
	# D-764: the hovercraft's rear corner guns fire too, from behind its middle.
	var hv = Sim.new()
	hv.setup(3, "normal", 6)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		hv.step(dt, false, false)
	hv.god = true
	hv.enemies.clear()
	hv.debug_boss()
	for i in 900:
		hv.step(dt, false, false)
		if not hv.boss.is_empty() and not hv.boss.entering:
			break
	hv.boss.attacks = [0]
	var rear_shots := 0
	for i in 300:
		hv.bullets.clear()
		hv.step(dt, false, false)
		for bl in hv.bullets:
			if (bl.pos as Vector2).y < float(hv.boss.pos.y) - 0.5:
				rear_shots += 1
	check(str(hv.boss.get("kind", "")) == "hovertank" and rear_shots >= 4, "stage 6's boss fires from its rear guns (%d)" % rear_shots)
	var ld = Sim.new()
	ld.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		ld.step(dt, false, false)
	ld._wave_i = 9999
	ld.state = Sim.State.LANDING
	ld._land_from = ld.scroll
	ld.zone_s = ld.scroll + Sim.ZONE_AHEAD
	ld.state_t = Sim.LANDING_TIME * 0.5
	var lx: float = ld.player_x
	for i in 6:
		ld.step(dt, false, true)
	check(ld.player_x > lx + 0.05, "the approach is steered")
	ld.state_t = Sim.LANDING_TIME * (Sim.LAND_LOCK + 0.03)
	ld.step(dt, false, false)
	# (D-906: committed, it flies itself to the clear lane: the buttons change nothing.)
	var ends: Array = []
	var from := [ld.player_x, ld.player_vx, ld.state_t, ld.scroll]
	for steer in [-1, 1]:
		ld.player_x = from[0]
		ld.player_vx = from[1]
		ld.state_t = from[2]
		ld.scroll = from[3]
		for i in 6:
			ld.step(dt, steer < 0, steer > 0)
		ends.append(ld.player_x)
	check(ld.state == Sim.State.LANDING and absf(float(ends[0]) - float(ends[1])) < 0.001, "but not its end: the jet is committed before it is down")
	# D-629: a bomber shot down after a jet is lost drops a 1UP, once a stage.
	var oneup = Sim.new()
	oneup.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		oneup.step(dt, false, false)
	oneup._wave_i = 9999
	oneup._flank_t = 9999.0
	var rates: Array = []
	for lost in 3:
		oneup.lives = oneup.lives_total - lost
		var ones := 0
		for n in 2000:
			if oneup._next_drop() == "L": ones += 1
		rates.append(ones / 2000.0)
	check(rates[0] == 0.0 and absf(rates[1] - 0.1) < 0.03 and absf(rates[2] - 0.3) < 0.04,
		"1UPs: never with every jet, 1 in 10 with one lost, 3 in 10 with two lost (%.2f, %.2f, %.2f)" % rates)
	oneup.lives = oneup.lives_total
	oneup.give("L")
	check(oneup.lives == oneup.lives_total + 1, "a 1UP is a jet more, past what the game started with (D-674)")
	for n in 6:
		oneup.give("L")
	check(oneup.lives == Sim.LIVES_MAX, "but never more than LIVES_MAX")
	# D-627: a bomber comes down to its place, then flies on ahead. D-735: a U-turn between.
	var bm = Sim.new()
	bm.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		bm.step(dt, false, false)
	bm._wave_i = 9999
	bm._flank_t = 9999.0
	bm.god = true
	var big: Dictionary = bm._spawn("bomber", Vector2(3.0, -8.6), "bomber")
	var low_y := -99.0
	var r: Vector2 = Sim.BOMBER_TURN_R
	for i in int(16.0 / dt):
		bm.step(dt, false, false)
		bm.shots.clear()
		low_y = maxf(low_y, big.pos.y)
	check(absf(low_y - (Sim.BOMBER_HOLD_Y + r.y)) < 0.3 and big.pos.y < low_y - 0.5 and absf(float(big.heading) + PI * 0.5) < 0.01
		and absf(big.pos.x - (3.0 - 2.0 * r.x)) < 0.3,
		"a bomber comes down the screen, U-turns inwards (D-763), then flies on ahead, nose forward (%.1f, then %.1f, x %.1f)" % [low_y, big.pos.y, big.pos.x])
	# D-763: a pair: one U-turn inside the other, never crossing, nor ever close.
	var bp = Sim.new()
	bp.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		bp.step(dt, false, false)
	bp._wave_i = 9999
	bp._flank_t = 9999.0
	bp.god = true
	bp.enemies.clear()
	bp._wave("bomber", -2.0, {"pair": true})
	bp._wave("bomber", 2.0, {"pair": true})
	var pair: Array = bp.enemies.duplicate()
	var pair_gap := 99.0
	for i in int(9.0 / dt):
		bp.step(dt, false, false)
		bp.shots.clear()
		if bp.enemies.has(pair[0]) and bp.enemies.has(pair[1]) and not pair[0].entering:
			pair_gap = minf(pair_gap, (pair[0].pos as Vector2).distance_to(pair[1].pos))
	check(pair.size() == 2 and float(pair[0].side) == float(pair[1].side) and float(pair[0].hold_y) < float(pair[1].hold_y) and pair_gap > 2.0,
		"a pair of bombers turn the same way, the outer one higher, and keep apart (%.1f)" % pair_gap)
	# D-767: a stage's pair really comes in as two, together (stage 4's at 29.5 s).
	var s4 = Sim.new()
	s4.setup(3, "normal", 4)
	s4.god = true
	var most_bombers := 0
	for i in int(45.0 / dt):
		s4.step(dt, false, false)
		s4.shots.clear()
		var nb := 0
		for e in s4.enemies:
			if e.kind == "bomber": nb += 1
		most_bombers = maxi(most_bombers, nb)
	check(most_bombers == 2, "stage 4 sends its bombers in as a pair (%d at once)" % most_bombers)
	# D-624: no steering while the bomb's sequence runs.
	var bl = Sim.new()
	bl.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		bl.step(dt, false, false)
	bl._wave_i = 9999
	bl.bombs = 1
	bl.step(dt, false, false, true)
	for i in 10:
		bl.step(dt, false, false)
	var held: float = bl.player_x
	var moved := 0.0
	for i in int(Sim.BOMB_TOTAL / dt) - 14:
		bl.step(dt, false, true)
		moved = maxf(moved, absf(bl.player_x - held))
	check(bl.bomb_t > 0.0 and moved < 0.3, "the stick does nothing while the bomb is dropped (moved %.2f)" % moved)
	for i in int(1.0 / dt):
		bl.step(dt, false, true)
	check(bl.player_x - held > 1.0, "and works again after it")
	# D-615: a power-up stays at the bottom of the screen, circling, then falls away.
	var ob = Sim.new()
	ob.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		ob.step(dt, false, false)
	ob._wave_i = 9999
	ob.player_x = -5.5
	ob.spawn_pickup("P", Vector2(3.0, 0.0))
	var lo_y := 99.0
	var hi_y := -99.0
	for i in int(8.0 / dt):
		ob.step(dt, false, false)
		ob.player_x = -5.5
		if i > int(4.0 / dt) and not ob.pickups.is_empty():
			lo_y = minf(lo_y, ob.pickups[0].pos.y)
			hi_y = maxf(hi_y, ob.pickups[0].pos.y)
	check(ob.pickups.size() == 1 and hi_y < Sim.HALF_H and hi_y - lo_y > 1.5 and lo_y > 0.0,
		"a power-up circles at the bottom of the screen (y %.1f to %.1f)" % [lo_y, hi_y])
	for i in int((Sim.ORBIT_STAY - 2.0) / dt):
		ob.step(dt, false, false)
		ob.player_x = -5.5
	check(ob.pickups.is_empty(), "and falls away in the end")
	# D-610: the carrier's landing strip and catapult are apart: it lands aft and taxis forward.
	var cvn = Sim.new()
	cvn.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		cvn.step(dt, false, false)
	cvn.debug_clear()
	for i in int((Sim.CLEAR_TIME + Sim.LANDING_TIME + 0.3) / dt):
		cvn.step(dt, cvn.auto_dir() < 0, cvn.auto_dir() > 0)
	var aft: float = Sim.ZONE_LAND["carrier"].y
	check(cvn.state == Sim.State.LANDED and cvn.zone == "carrier" and absf(cvn.carrier_y - (Sim.PLAYER_Y - aft)) < 0.01,
		"it lands on the carrier's strip, the catapult %.1f ahead (%.2f)" % [aft, Sim.PLAYER_Y - cvn.carrier_y])
	check(absf(cvn.player_x - cvn.land_x()) < Sim.DECK_HALF, "on the strip (%.2f off)" % absf(cvn.player_x - cvn.land_x()))
	for i in int((Sim.TAXI_TO - 0.2) / dt):
		cvn.step(dt, false, false)
	check(cvn.state == Sim.State.LANDED and absf(cvn.carrier_y - Sim.PLAYER_Y) < 0.01 and absf(cvn.player_x - cvn.carrier_x) < 0.01
		and absf(cvn.deck_yaw) < 0.01, "and taxis to the catapult, nose ahead")
	# D-906: however far off the line it comes in, the jet is over everything
	# until it is over the deck, and is in the clear lane before the tower.
	for zn in ["carrier", "strip"]:
		for side in [-9.0, -3.5, -1.4, 1.0, 1.4, 3.5, 9.0]:
			var far = Sim.new()
			far.setup(3, "normal", 1 if zn == "carrier" else 2)
			for i in int(Sim.TAKEOFF_TIME / dt) + 2:
				far.step(dt, false, false)
			far.debug_clear()
			var low := 9.0
			var jump := 0.0
			var was: float = far.player_x
			for i in int((Sim.CLEAR_TIME + Sim.LANDING_TIME + 0.3) / dt):
				var gap: float = (far.land_x() + side - far.player_x) if far.state == Sim.State.LANDING else 0.0
				far.step(dt, gap < -0.14, gap > 0.14)
				jump = maxf(jump, absf(far.player_x - was))
				was = far.player_x
				if far.state == Sim.State.LANDING and absf(far.player_x - far.land_x()) > 1.9:
					low = minf(low, far.air)
			check(far.zone == zn and far.state == Sim.State.LANDED and low > 0.65 and jump < 13.0 * dt,
				"%s, %.1f off the line: it stays high till it is over the deck (%.2f) and never jumps (%.2f)" % [zn, side, low, jump])
			var lane: Vector2 = Sim.LAND_LANE[zn]
			var at: float = far.player_x - far.land_x()
			check(far.air == 0.0 and at > lane.x - 0.02 and at < lane.y + 0.02, "and comes down in the clear lane (%.2f)" % at)
			if absf(side) != 1.4:   # (1.4: right at the deck's edge, either way)
				check((far.landing == "miss") == (absf(side) > Sim.DECK_HALF), "and it is judged by where it was steered (%s)" % far.landing)
	# Landing: lined up is PERFECT, off the deck is waved off; then the next stage.
	for want in ["perfect", "miss"]:
		var l = Sim.new()
		l.setup(3)
		for i in int(Sim.TAKEOFF_TIME / dt) + 2:
			l.step(dt, false, false)
		l.debug_clear()
		check(l.state == Sim.State.CLEAR, "the end of the boss clears the stage")
		var got := ""
		for i in int((Sim.CLEAR_TIME + Sim.LANDING_TIME + 1.0) / dt):
			var d := 0
			if l.state == Sim.State.LANDING:
				var tx: float = l.land_x() if want == "perfect" else (-4.0 if l.land_x() > 0.0 else 4.0)
				d = 0 if absf(tx - l.player_x) < 0.1 else (1 if tx > l.player_x else -1)
			l.step(dt, d < 0, d > 0)
			for e in l.events:
				if e[0] == "landed":
					got = e[1]
		check(got == want and l.alt == 0.0, "landing %s (got %s)" % [want, got])
		check(int(l.tally.landing_bonus) == int(Sim.LAND_BONUS[want]), "landing bonus for %s" % want)
		for i in int((Sim.LANDED_TIME + 0.5) / dt):
			l.step(dt, false, false)
		check(l.stage == 2 and l.state == Sim.State.TAKEOFF, "the next stage starts from the deck")
	# Game over when the last jet is lost; the stages loop and get tougher.
	var o = Sim.new()
	o.setup(1, "normal")
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		o.step(dt, false, false)
	o.safe_t = 0.0
	check(o.lives == Sim.LIVES, "three jets a game (D-590)")
	o._player_hit(99.0)
	for i in int((Sim.RESPAWN_DELAY + 0.3) / dt):
		o.step(dt, false, false)
	check(o.alive and o.lives == Sim.LIVES - 1 and o.shield_cap == Sim.SHIELD_LEVELS and is_equal_approx(o.shield, float(Sim.SHIELD_LEVELS)), "the next jet comes with a whole shield")
	o.lives = 1
	o.safe_t = 0.0
	o._player_hit(99.0)
	for i in int((Sim.RESPAWN_DELAY + 0.3) / dt):
		o.step(dt, false, false)
	check(o.state == Sim.State.OVER and o.lives == 0, "the last jet lost ends the game")
	var e2 = Sim.new()
	e2.setup(3, "easy")
	var h2 = Sim.new()
	h2.setup(3, "hard")
	check(float(Sim.DIFFICULTIES.easy.damage) < float(Sim.DIFFICULTIES.normal.damage) and float(Sim.DIFFICULTIES.normal.damage) <= float(Sim.DIFFICULTIES.hard.damage) and h2._bullet_speed() > e2._bullet_speed(), "easy has a stronger shield and slower bullets than hard")
	var lp = Sim.new()
	lp.setup(3, "normal", Sim.stage_count() + 1)
	check(lp.loop() == 1 and lp.stage_def().scenery == Sim.STAGES[0].scenery and lp._rate() > 1.0, "after the last stage the first returns, tougher")


## Redline Zero (D-551 to D-554): the wide field and its panning view, landing
## zones that stay put, stage speeds and homing missiles.
## D-809: two players on a narrow screen (its 9-wide slice): neither jet can
## leave the slice; one alone (or a wide screen) still reaches the field's edge.
func test_shmup_shared_view() -> void:
	var Sim = load("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	var s = Sim.new()
	s.set_players(2)
	s.setup(3, "normal", 1)
	s.god = true
	s.view_half = Sim.VIEW_HALF
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		s.step(dt, false, false)
	s._wave_i = 9999
	var worst := 0.0
	for i in int(6.0 / dt):
		s.set_input(1, false, true, false, false)
		s.step(dt, true, false)
		for pl in s.pilots:
			worst = maxf(worst, absf(pl.player_x - s.view_x))
	check(worst <= Sim.VIEW_HALF - Sim.VIEW_EDGE + 0.01, "D-809: two on a narrow screen: both jets stay in its slice (%.2f from its middle)" % worst)
	# D-815: one jet held left, the other still in the middle: the view goes left
	# until the other is at the right edge.
	s.view_x = 2.25   # (the view at the field's right, as the director had it)
	s.pilots[0].player_x = 2.25
	s.pilots[1].player_x = 2.25
	for i in int(6.0 / dt):
		s.set_input(1, false, false, false, false)
		s.pilots[1].player_x = 2.25
		s.step(dt, true, false)
	var lim: float = Sim.VIEW_HALF - Sim.VIEW_EDGE
	check(s.pilots[1].player_x - s.view_x > lim - 0.2, "D-815: the jet against the left edge takes the view left until the other is at the right edge (%.2f)" % (s.pilots[1].player_x - s.view_x))
	# D-819: then player 2 flies left too (player 1 still holding left): the
	# view moves on without a jump.
	var jump := 0.0
	for i in int(3.0 / dt):
		var was: float = s.view_x
		s.set_input(1, true, false, false, false)
		s.step(dt, true, false)
		jump = maxf(jump, absf(s.view_x - was))
	check(jump <= Sim.VIEW_FOLLOW * dt + 0.001 and s.view_x < -1.6, "D-819: the other jet joining the push moves the view smoothly (largest step %.3f, view at %.2f)" % [jump, s.view_x])
	s.pilots[1].out = true
	for i in int(6.0 / dt):
		s.step(dt, false, true)
	check(s.pilots[0].player_x > Sim.VIEW_HALF, "D-809: one player alone still flies past the slice (the view follows)")


## D-791: with two players a boss's tracking beams take turns between the jets.
func test_shmup_beam_turns() -> void:
	var Sim = load("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	var s = Sim.new()
	s.set_players(2)
	s.setup(3, "normal", 7)
	s.god = true
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		s.step(dt, false, false)
	s._wave_i = 9999
	s._flank_t = 1.0e9
	s.enemies.clear()
	s.pilots[0].player_x = -3.0
	s.pilots[1].player_x = 3.0
	s._wave("boss", 0.0, {})
	s.boss.attacks = [4]
	var aims: Array = []
	var was_beam := 0
	for i in int(40.0 / dt):
		s.pilots[0].player_x = -3.0
		s.pilots[1].player_x = 3.0
		s.step(dt, false, false)
		s.shots.clear()
		s.bullets.clear()
		if s.boss.is_empty():
			break
		s.boss.hp = int(s.boss.max_hp)
		if int(s.boss.beam) == 2 and was_beam == 1:
			aims.append(signf(float(s.boss.get("beam_at", Vector2.ZERO).x)))
		was_beam = int(s.boss.beam)
	var alternates := aims.size() >= 3
	for i in range(1, aims.size()):
		alternates = alternates and aims[i] != aims[i - 1]
	check(alternates, "D-791: two players: the boss's beams take turns, one jet then the other (%s)" % [aims])


## D-789: bomber pairs as played, the raider's rush in, roof guns, round two.
func test_shmup_d789() -> void:
	var Sim = load("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	# D-789: every pair of every stage as played (the replayed stretch is mirrored: there
	# the right-hand one comes first), with each way of turning: same way, never close.
	var pairs_ok := true
	var pairs_seen := 0
	var worst_gap := 99.0
	for si in Sim.stage_count():   # (D-857: the mixed stages' too)
		var ps = Sim.new()
		ps.setup(3, "normal", si + 1)
		var script: Array = ps.stage_waves()
		for wi in script.size() - 1:
			var bw0: Array = script[wi]
			var bw1: Array = script[wi + 1]
			if str(bw0[1]) != "bomber" or str(bw1[1]) != "bomber" or not is_equal_approx(float(bw0[0]), float(bw1[0])):
				continue
			for rs in 4:
				var pq = Sim.new()
				pq.setup(3, "normal", si + 1)
				for i in int(Sim.TAKEOFF_TIME / dt) + 2:
					pq.step(dt, false, false)
				pq._wave_i = 9999
				pq._flank_t = 9999.0
				pq.god = true
				pq.enemies.clear()
				pq._rng.seed = 1000 + rs
				pq._pair_side = 1.0 if rs % 2 == 0 else -1.0   # (what the last pair left)
				pq._wave("bomber", float(bw0[2]), bw0[3])
				pq._wave("bomber", float(bw1[2]), bw1[3])
				var two: Array = pq.enemies.duplicate()
				var gap := 99.0
				for i in int(9.0 / dt):
					pq.step(dt, false, false)
					pq.shots.clear()
					if pq.enemies.has(two[0]) and pq.enemies.has(two[1]) and not two[0].entering and not two[1].entering:
						gap = minf(gap, (two[0].pos as Vector2).distance_to(two[1].pos))
				pairs_seen += 1
				worst_gap = minf(worst_gap, gap)
				pairs_ok = pairs_ok and float(two[0].side) == float(two[1].side) and gap > 2.0
	check(pairs_ok and pairs_seen >= 8 * 4, "D-789: every stage's bomber pairs, replayed ones too, turn the same way and keep apart (%d runs, closest %.1f)" % [pairs_seen, worst_gap])
	# D-789: a raider rushes in from under the bottom edge and slows to a stop at its place.
	var rz = Sim.new()
	rz.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		rz.step(dt, false, false)
	rz._wave_i = 9999
	rz._flank_t = 9999.0
	rz.god = true
	rz.enemies.clear()
	rz._wave("raider", 2.5, {})
	var rr: Dictionary = rz.enemies[0]
	var ry: Array = [float(rr.pos.y)]
	for i in int(2.0 / dt):
		rz.step(dt, false, false)
		rz.shots.clear()
		ry.append(float(rr.pos.y))
	var v_in: float = (ry[0] - ry[6]) / (6.0 * dt)
	var v_late: float = (ry[int(1.4 / dt)] - ry[int(1.4 / dt) + 6]) / (6.0 * dt)
	check(v_in > 12.0 and v_late < 2.0 and int(rr.phase) == 1 and absf(float(rr.pos.y) - Sim.RAIDER_HOLD_Y) < 0.01
		and absf(Sim.raider_y(Sim.RAIDER_DIVE) - Sim.RAIDER_START_Y) < 0.05,
		"D-789: a raider comes in fast (%.1f u/s), slows (%.1f), and holds at its place by %.1f s" % [v_in, v_late, Sim.RAIDER_IN])
	# D-789: guns on the roofs of the metropolis: they slide by faster than the street and fire.
	var has_roofs := false
	for xw in Sim.EXTRA_WAVES[6]:
		has_roofs = has_roofs or str(xw[1]) == "roofs"
	var rf = Sim.new()
	rf.setup(3, "normal", 7)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		rf.step(dt, false, false)
	rf._wave_i = 9999
	rf._flank_t = 9999.0
	rf.god = true
	rf.enemies.clear()
	rf._wave("roofs", -1.0, {})
	var guns: Array = rf.enemies.duplicate()
	var g0 := float(guns[0].pos.y)
	var gg0 := float(guns[0].g.y)
	var roof_fired := 0
	for i in int(3.0 / dt):
		rf.step(dt, false, false)
		rf.shots.clear()
		roof_fired += rf.bullets.size()
		rf.bullets.clear()
	check(has_roofs and guns.size() == 2 and float(guns[0].pos.x) < 0.0 and float(guns[1].pos.x) > 0.0
		and float(guns[0].pos.y) - g0 > (float(guns[0].g.y) - gg0) * 1.03 and roof_fired > 0,
		"D-789: the metropolis has guns on its roofs, seen sliding faster than the street, firing (%d)" % roof_fired)
	# D-789: the second time round: bullets half as fast again; the citadel 2100. D-865: enemies 15 % tougher (was 50 %).
	var l1 = Sim.new()
	l1.setup(3, "normal", 1)
	var l2 = Sim.new()
	l2.setup(3, "normal", 1 + Sim.stage_count())
	var b1: float = l1._bullet_speed() / (1.0 + Sim.BULLET_PER_STAGE * 0.0)
	var b2: float = l2._bullet_speed()   # (D-865: the stage's 2 % counts from the round's first)
	var h1: int = l1._spawn("bomber", Vector2.ZERO, "down").hp
	var h2: int = l2._spawn("bomber", Vector2.ZERO, "down").hp
	check(absf(b2 / b1 - 1.5) < 0.001 and int(Sim.BOSSES[6].hp) == 2100 and absf(float(h2) / float(h1) - (1.0 + Sim.LOOP_TOUGH)) < 0.03,
		"D-789, D-865: round two: bullets x%.2f, hit points %d -> %d, the citadel %d" % [b2 / b1, h1, h2, int(Sim.BOSSES[6].hp)])
	_test_shmup_mixed_stages()


func test_shmup_field() -> void:
	var Sim = load("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	check(is_equal_approx(Sim.HALF_W, Sim.VIEW_HALF * 1.5), "the field is a quarter of the view wider on each side")
	var s = Sim.new()
	s.setup(3)
	check(s.zone == "carrier" and s.speed == 0.0, "the first take-off is from a carrier, standing still")
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		s.step(dt, false, false)
	check(s.carrier_y > Sim.PLAYER_Y + 3.0 and is_equal_approx(s.carrier_y, Sim.PLAYER_Y + s.scroll), "the carrier stays where it is: it falls behind as far as the jet has flown")
	s._wave_i = 9999
	for i in 40:
		s.step(dt, false, false)
	check(absf(s.view_x) < 0.01, "the view holds still while the jet is near its middle")
	for i in 180:
		s.step(dt, false, true)
	var room: float = Sim.HALF_W - Sim.VIEW_HALF
	check(is_equal_approx(s.player_x, Sim.PLAYER_REACH) and absf(s.view_x - room) < 0.05, "at the field's edge the view has panned all the way (%.2f)" % s.view_x)
	check(absf(s.player_x - s.view_x) < Sim.VIEW_HALF, "the jet is still on screen there")
	# Out of the slice on screen, nothing fires.
	var far: Dictionary = s._spawn("tank", Vector2(-Sim.HALF_W + 1.0, -4.0), "ground")
	far.fire = 0.0
	s.speed = 0.0
	s._speed_target = 0.0
	s.step(dt, false, false)
	check(s.bullets.is_empty(), "an enemy off the side of the screen holds its fire")
	# D-671: a tank drives over the ground and steers, its turret on the jet.
	var driver: Dictionary = s._spawn("tank", Vector2(0.0, -6.0), "ground")
	driver.fire = 99.0
	var turned := 0.0
	for i in 240:
		s.step(dt, false, false)
		turned = maxf(turned, absf(float(driver.heading) - PI * 0.5))
	check(float(driver.pos.y) > -6.0 + Sim.TANK_SPEED * 2.0 and turned > 0.3, "a tank drives forward and turns (%.2f rad)" % turned)
	check(is_equal_approx(float(driver.aim), (Vector2(s.player_x, Sim.PLAYER_Y) - (driver.pos as Vector2)).angle()), "its turret stays on the jet")
	s.enemies.clear()
	# Stage speeds: the cruise follows the script, with an event for the afterburner.
	var cruise := float(Sim.STAGES[0].speed)
	s._speed_target = cruise
	s._wave("speed", cruise + 1.0, {})
	var flagged := false
	for e in s.events:
		flagged = flagged or e[0] == "speed_change"
	for i in 120:
		s.step(dt, false, false)
	check(flagged and is_equal_approx(s.speed, cruise + 1.0), "a speed wave changes the cruise and says so (%.2f)" % s.speed)
	# Homing missiles turn onto a target off to the side and are lost with the jet.
	s.give("H")
	check(s.missiles, "H arms the homing missiles")
	var prey: Dictionary = s._spawn("bomber", Vector2(s.player_x - 3.0, -2.0), "bomber")
	prey.hp = 8
	s.safe_t = 99.0
	var launched := false
	for i in 240:
		s.step(dt, false, false)
		launched = launched or not s.rockets.is_empty()
		s.shots.clear()   # the guns don't help
	check(launched and not s.enemies.has(prey), "missiles find and destroy a target the guns can't reach")
	s.safe_t = 0.0
	s._player_hit(99.0)
	check(not s.missiles, "a lost jet loses its missiles")
	# The landing zone is a place: the jet brakes to a stop on it, and the
	# next stage takes off from that same spot.
	var l = Sim.new()
	l.setup(3, "normal", 2)
	check(l.start_scenery() == "ocean" and l.zone == "carrier", "stage 2 takes off from stage 1's carrier")
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		l.step(dt, false, false)
	l.debug_clear()
	for i in int((Sim.CLEAR_TIME + 0.2) / dt):
		l.step(dt, false, false)
	check(l.state == Sim.State.LANDING and l.zone == "strip", "a land boss ends at a landing strip")
	check(l.speed > float(Sim.STAGES[1].speed), "the run in starts fast")
	var zone_s: float = l.zone_s
	for i in int((Sim.LANDING_TIME + 0.5) / dt):
		l.step(dt, false, false)
	check(l.state == Sim.State.LANDED and l.speed == 0.0 and is_equal_approx(l.scroll, zone_s), "the jet stops on the zone's landing spot")
	var cx: float = l.carrier_x
	for i in int((Sim.LANDED_TIME + 0.2) / dt):
		l.step(dt, false, false)
	check(l.stage == 3 and l.zone == "strip" and is_equal_approx(l.zone_s, zone_s) and l.carrier_x == cx, "stage 3 takes off from that same strip")
	check(l.boss_scenery(1) == "ocean" and l.boss_scenery(2) == "desert" and l.boss_scenery(3) == "jungle", "each boss is fought over its own kind of scenery")
	# The barrel roll (D-558): nothing hurts the jet during it; ready again 5 s after it started.
	var r = Sim.new()
	r.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		r.step(dt, false, false)
	r._wave_i = 9999
	r.safe_t = 0.0
	check(r.rolls == 2 and Sim.DIFFICULTIES.hard.rolls == 3 and Sim.DIFFICULTIES.easy.rolls == 1, "D-661: rolls held: 1, 2, 3 by the difficulty")
	r.rolls = 1
	r.step(dt, false, false, false, true)
	check(r.roll_t > 0.0 and is_equal_approx(r.roll_cd, r.roll_cooldown() - dt) and r.roll_cooldown() == float(Sim.DIFFICULTIES.normal.roll_cd), "START rolls the jet")
	r._bullet(Vector2(r.player_x, Sim.PLAYER_Y - 0.3), Vector2(0, 5.0))
	for i in 12:
		r.step(dt, false, false)
	var thrown := false
	for sh in r.shots:
		thrown = thrown or sh.get("back", false)
	check(r.alive and r.shield == 3.0 and r.bullets.is_empty() and thrown, "D-659: a rolling jet throws a bullet back")
	for i in int(Sim.ROLL_TIME / dt):
		r.step(dt, false, false)
	r.step(dt, false, false, false, true)
	check(r.roll_t == 0.0 and r.roll_cd > 2.5, "no second roll while it recovers")
	r._bullet(Vector2(r.player_x, Sim.PLAYER_Y - 0.3), Vector2(0, 5.0))
	for i in 12:
		r.step(dt, false, false)
	check(r.shield < 3.0 and r.safe_t > 1.0, "and then a bullet hits as usual, and the jet is safe for 1.5 s (D-661, D-717)")
	var q = Sim.new()
	q.setup(3)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		q.step(dt, false, false)
	q._wave_i = 9999
	q.step(dt, false, false, false, true)
	q.rolls = 0
	for i in int(q.roll_cooldown() / dt) + 2:
		q.step(dt, false, false)
	q.step(dt, false, false, false, true)
	check(q.roll_t > 0.0, "ready again after %d s" % int(Sim.ROLL_COOLDOWN))


## D-777: two players.
func test_shmup_two() -> void:
	var Sim = load("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	# D-796: a second player joins a game in play.
	var j = Sim.new()
	j.setup(3)
	check(not j.can_join() and not j.join("lance"), "no joining on the deck or in the take-off")
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		j.step(dt, false, false)
	j.pilots[0].lives = 1
	check(j.can_join() and j.join("lance"), "player 2 joins in play")
	var jp = j.pilots[1]
	check(j.pilots.size() == 2 and jp.jet == "lance" and jp.lives == Sim.LIVES and jp.alive and jp.safe_t > 0.0
		and absf(jp.player_x - j.pilots[0].player_x) > 1.0 and j.cur == j.pilots[0] and j.vertical,
		"the joined jet: its own kind, three jets, safe for a moment, beside the first")
	check(not j.can_join(), "only one can join")
	for i in 30:
		j.step(dt, false, false)
	check(jp.alive and j.state == Sim.State.PLAY, "the game goes on with two")
	# D-799: a continue for one player.
	check(not j.revive(1), "a pilot still flying can't continue")
	jp.out = true
	jp.alive = false
	jp.lives = 0
	jp.score = 500
	j.score = 800
	check(j.revive(1) and not jp.out and jp.alive and jp.lives == Sim.LIVES and jp.score == 0 and j.score == 300,
		"player 2 continues mid-game: three jets again, their points from nothing")
	for pl in j.pilots:
		pl.out = true
		pl.alive = false
	j._state_before_over = Sim.State.PLAY
	j.state = Sim.State.OVER
	check(j.revive(0) and j.state == Sim.State.PLAY and not j.pilots[0].out and j.pilots[1].out,
		"after GAME OVER the one who continues is back; the other stays out")
	var GameS = load("res://games/shmup/game.gd")
	check(GameS.FREE_CONTINUES == {"easy": 5, "normal": 3, "hard": 1}, "free play continues: 5 easy, 3 normal, 1 hard")
	var s = Sim.new()
	s.set_players(2)
	s.setup(3)
	var p1 = s.pilots[0]
	var p2 = s.pilots[1]
	check(s.pilots.size() == 2 and s.vertical and p1.lives == Sim.LIVES and p2.lives == Sim.LIVES,
		"two players: a jet and three lives each, flying in four directions")
	check(is_equal_approx(p2.player_y, Sim.PLAYER_Y + Sim.TANDEM) and is_equal_approx(p2.player_x, p1.player_x),
		"the second jet stands astern of the first")
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		s.step(dt, false, false)
	check(p2.player_x - p1.player_x > Sim.TAKEOFF_PART * 1.8, "two jets part through the take-off loop: the first left, the second right")
	check(absf(p2.player_y - Sim.PLAYER_Y) < 0.01 and absf(p1.player_y - Sim.PLAYER_Y) < 0.01,
		"D-792: after the take-off loop the second jet is level with the first, clear of the HUD (%.2f)" % p2.player_y)
	var mid_x: float = (p1.player_x + p2.player_x) * 0.5
	p1.player_x = mid_x
	p2.player_x = mid_x
	s._wave_i = 9999
	s._flank_t = 1.0e9
	for i in 30:
		s.set_input(1, true, false)
		s.step(dt, false, true)
	check(p1.player_x > 1.0 and p2.player_x < -1.0, "each player steers its own jet (%.1f, %.1f)" % [p1.player_x, p2.player_x])
	check(s.cur == p1 and is_equal_approx(s.player_x, p1.player_x), "between steps the sim's own names are the first pilot's")
	var by := [0, 0]
	for sh in s.shots:
		by[int(sh.by)] += 1
	check(by[0] > 0 and by[1] > 0, "each one's shots are marked as its own (%d, %d)" % [by[0], by[1]])
	p2.lift = -1.0
	for i in 20:
		s.step(dt, false, false)
	check(p2.player_y < Sim.PLAYER_Y and is_equal_approx(p1.player_y, Sim.PLAYER_Y), "the stick moves its own jet up the screen")
	p2.lift = 0.0
	# A bullet on the second jet hurts that one only.
	p1.safe_t = 0.0
	p2.safe_t = 0.0
	s._bullet(Vector2(p2.player_x, p2.player_y - 0.05), Vector2(0.0, 1.0))
	s.step(dt, false, false)
	check(p2.shield < float(Sim.SHIELD_LEVELS) and is_equal_approx(p1.shield, float(Sim.SHIELD_LEVELS)), "a hit takes its own jet's shield")
	# An enemy goes for the nearest jet.
	check(s._nearest(Vector2(p2.player_x, -3.0)) == p2 and s._nearest(Vector2(p1.player_x, -3.0)) == p1, "an enemy goes for the nearest jet")
	# One bomb at a time.
	var bombs0: int = p1.bombs + p2.bombs
	s.set_input(1, false, false, true)
	s.step(dt, false, false, true)
	check(p1.bombs + p2.bombs == bombs0 - 1, "one bomb at a time, whoever's")
	for i in int((Sim.BOMB_TOTAL + Sim.BOMB_SAFE) / dt) + 5:
		s.step(dt, false, false)
	# Out of jets, a player is out; the other plays on.
	s.bullets.clear()
	p2.lives = 1
	p2.safe_t = 0.0
	s.cur = p2
	s._player_hit(99.0)
	for i in int(Sim.RESPAWN_DELAY / dt) + 3:
		s.step(dt, false, false)
	check(p2.out and not p2.alive and s.state == Sim.State.PLAY and p1.alive, "out of jets, a player is out and the other plays on")
	check(s._nearest(Vector2(p2.player_x, -3.0)) == p1, "nothing goes for a jet that is not there")
	# A 1UP caught then is theirs.
	s.cur = p1
	var had: int = p1.lives
	s.give("L")
	for i in 5:
		s.step(dt, false, false)
	check(not p2.out and p2.alive and p1.lives == had, "a 1UP brings the other player back")
	# With both out, the game is over.
	for q in [p1, p2]:
		q.lives = 1
		q.safe_t = 0.0
		q.roll_t = 0.0
		s.cur = q
		s._player_hit(99.0)
	for i in int(Sim.RESPAWN_DELAY / dt) + 3:
		s.step(dt, false, false)
	check(s.state == Sim.State.OVER, "the game is over when both are out")
	# D-785: a continue: both back with a full set of jets, the points from nothing, the game on.
	p1.score = 500
	s.continue_game()
	check(s.state == Sim.State.PLAY and not p1.out and not p2.out and p1.alive and p2.alive
		and p1.lives == Sim.LIVES and p2.lives == Sim.LIVES and p1.score == 0 and s.score == 0,
		"a continue: both back with all their jets, the points from nothing")
	# D-785: each player's points are their own: a kill counts for whoever's shot it was.
	s.enemies.clear()
	s.shots.clear()
	var e: Dictionary = s._spawn("fighter", Vector2(p2.player_x, -2.0), "down")
	e.entering = false
	s.shots.append({"id": s._id(), "pos": Vector2(e.pos.x, e.pos.y + 0.1), "vel": Vector2(0.0, -Sim.SHOT_SPEED), "dmg": 99, "by": 1})
	s.step(dt, false, false)
	check(p2.score > 0 and p1.score == 0 and s.score == p1.score + p2.score, "a kill's points go to the player whose shot it was")
	# One player: nothing of it.
	var one = Sim.new()
	one.setup(3)
	check(one.pilots.size() == 1 and not one.vertical, "one player: one jet, as before")


## D-857: stages 8 to 16: each crosses from one of the first seven lands to
## another, and ends with two bosses at once that never meet.
func _test_shmup_mixed_stages() -> void:
	var Sim = load("res://games/shmup/sim.gd")
	var dt := 1.0 / 60.0
	var n7: int = Sim.STAGES.size()
	check(Sim.stage_count() == 16 and Sim.MIXES.size() == 9, "D-857: sixteen stages, nine of them mixed")
	var lands_ok := true
	var scripts_ok := true
	var pairs := {}
	var harder := true
	for mi in Sim.MIXES.size():
		var i: int = n7 + mi
		var md: Dictionary = Sim.def_of(i)
		var was: Dictionary = Sim.def_of(i - 1)
		harder = harder and float(md.tough) <= Sim.TOUGH_MAX and float(md.rate) > float(was.rate) and float(md.speed) > float(was.speed)
		if md.get("rush", false):
			continue   # (D-861: the boss rush, below)
		lands_ok = lands_ok and int(md.lands[0]) != int(md.lands[1]) and int(md.lands[0]) < n7 and int(md.lands[1]) < n7
		var bd: Array = Sim.boss_defs_of(i)
		var key := "%s+%s" % [str(bd[0].kind), str(bd[1].kind)]
		lands_ok = lands_ok and str(bd[0].kind) != str(bd[1].kind) and not pairs.has(key)
		pairs[key] = true
		# D-860: one flying, one on the ground or the sea; a ship only over the sea
		lands_ok = lands_ok and (str(bd[0].arena) == "air") != (str(bd[1].arena) == "air")
		for k in 2:
			if str(bd[k].arena) == "sea":
				lands_ok = lands_ok and str(md.scenery2) == "ocean"
		var sc: Array = Sim.played_waves(i)
		var terr_t := -1.0
		var in_order := true
		var fits := true
		for wi in sc.size():
			var w: Array = sc[wi]
			if wi > 0:
				in_order = in_order and float(w[0]) >= float(sc[wi - 1][0])
			var now_land := str(md.scenery) if terr_t < 0.0 else str(md.scenery2)
			if str(w[1]) == "terrain":
				terr_t = float(w[0])
				fits = fits and str(w[3].land) == str(md.scenery2)
			elif str(w[1]) in Sim.GROUND_WAVES and terr_t >= 0.0:
				fits = fits and float(w[0]) >= terr_t + Sim.MIX_GROUND_WAIT - 0.01
			if str(w[1]) in ["gunboat", "patrol"]:
				fits = fits and now_land == "ocean"
			if str(w[1]) == "roofs":
				fits = fits and now_land == "metro"
		scripts_ok = scripts_ok and in_order and fits and terr_t > 0.0 and str(sc[-1][1]) == "boss" \
			and float(sc[-1][0]) - float(sc[-2][0]) >= Sim.BOSS_QUIET - 0.01
	check(lands_ok and pairs.size() == Sim.MIXES.size() - 1, "D-857: each mixed stage has two different lands and its own two bosses, one flying and one on the ground or sea; a ship only at sea (D-860)")
	check(scripts_ok, "D-857: each mixed stage's script is in order, brings its second land in, keeps each land's units on it, and ends quiet before the bosses")
	check(harder, "D-857, D-866: from stage 8 to 16 each stage is faster and fires more than the last; armour no more than stage 7's")
	# D-866: armour has a ceiling on every stage and round; past stage 7 bullets and numbers grow instead.
	var capped := true
	var hps: Array = []
	for st in [7, 8, 12, 15, 17, 23, 40]:
		var ct = Sim.new()
		ct.setup(3, "normal", st)
		var fh: int = ct._spawn("heli", Vector2.ZERO, "hover", {"red": true}).hp   # (red: never a gold one)
		capped = capped and fh <= roundi(9 * Sim.TOUGH_MAX * 0.68)
		hps.append([st, fh, ct._more(), snappedf(ct._bullet_speed(), 0.01)])
	check(capped and hps[0][2] == 0 and hps[3][2] == Sim.MORE_MAX and hps[3][3] > hps[0][3] and hps[6][2] == Sim.MORE_MAX,
		"D-866: helicopters' armour held (stage, hp, more, bullet speed: %s)" % str(hps))
	# The fight: two bosses, apart all the time, one beam at a time; the stage is won when both are down.
	var apart := true
	var inside := true
	var one_beam := true
	var two_bars := true
	var won := true
	var closest := 99.0
	var small := true    # D-869
	var crossed := 0
	for mi in Sim.MIXES.size():
		if Sim.def_of(n7 + mi).get("rush", false):
			continue
		var fs = Sim.new()
		fs.setup(3, "normal", n7 + mi + 1)
		for i in int(Sim.TAKEOFF_TIME / dt) + 2:
			fs.step(dt, false, false)
		fs.god = true
		fs.debug_boss()
		fs._run_waves()
		two_bars = two_bars and fs.bosses.size() == 2 and fs.duo.size() == 2 and fs.land == str(Sim.def_of(n7 + mi).scenery2)
		if fs.bosses.size() != 2:
			continue
		var bl: Dictionary = fs.bosses[0]
		var br: Dictionary = fs.bosses[1]
		var need: float = float(bl.half.x) + float(br.half.x) + Sim.DUO_MIN_GAP - 0.001
		for b2 in [bl, br]:
			var d0: Dictionary = Sim.BOSSES.filter(func(x): return x.kind == b2.kind)[0]
			small = small and is_equal_approx(float(b2.size), Sim.BOSS_SIZE) and (b2.half as Vector2).is_equal_approx((d0.half as Vector2) * Sim.BOSS_SIZE)
		var over := false
		for i in int(45.0 / dt):
			fs.step(dt, false, false)
			fs.shots.clear()
			fs.player_x = sin(i * 0.013) * 5.0
			var gap := float(br.pos.x) - float(bl.pos.x)
			closest = minf(closest, gap - (float(bl.half.x) + float(br.half.x)))
			if bl.ground and br.ground:
				apart = apart and gap >= need
			over = over or gap < 0.0
			inside = inside and (fs.bosses.size() < 2 or (float(bl.pos.x) - float(bl.half.x) > -Sim.HALF_W - 0.01 and float(br.pos.x) + float(br.half.x) < Sim.HALF_W + 0.01))
			one_beam = one_beam and not (int(bl.beam) > 0 and int(br.beam) > 0)
		crossed += 1 if over else 0
		two_bars = two_bars and int(bl.max_hp) > 0 and int(br.max_hp) > 0 and not bl.entering and not br.entering
		fs._hurt(bl, 99999)
		var still: bool = fs.state == Sim.State.PLAY and fs.boss == br and fs.bosses.size() == 1 and fs.duo.size() == 2
		fs._hurt(br, 99999)
		won = won and still and fs.state == Sim.State.CLEAR and fs.bosses.is_empty()
	check(inside, "D-857: both bosses of a pair stay inside the field")
	check(small and crossed >= 4, "D-869: a pair's bosses are %d%% size, and the one flying crosses over the other (%d pairs of 8 did in 45 s)" % [roundi(Sim.BOSS_SIZE * 100.0), crossed])
	check(two_bars and apart and one_beam, "D-857: two bosses come in over the second land, each with its life, the two on the ground never closer than %.1f apart (closest %.2f), one beam at a time" % [Sim.DUO_MIN_GAP, closest])
	check(won, "D-857: with one of the two down the other fights on; the stage is won when both are")
	# D-863: the boss rush starts with a pack (P, P, H, K) for each player; two packs keep to their own halves.
	var packs_ok := true
	for np in [1, 2]:
		var pk = Sim.new()
		if np == 2:
			pk.set_players(2)
		pk.setup(3, "normal", Sim.stage_count())
		for i in int(Sim.TAKEOFF_TIME / dt) + 2:
			pk.step(dt, false, false)
		var got := {}
		for p in pk.pickups:
			got[str(p.kind)] = int(got.get(str(p.kind), 0)) + 1
		packs_ok = packs_ok and pk.pickups.size() == 4 * np and int(got.get("P", 0)) == 2 * np and int(got.get("H", 0)) == np and int(got.get("K", 0)) == np
		if np == 2:
			pk.god = true
			for i in int(8.0 / dt):   # (nobody picks them up: the jets stay put)
				pk.step(dt, false, false)
				for p in pk.pickups:
					var side := -1.0 if int(p.get("pack", 0)) == 0 else 1.0
					packs_ok = packs_ok and (float(p.pos.x) - pk.view_x) * side > 0.0
	check(packs_ok, "D-863: the boss rush starts with two P, an H and a K for each player, each pack on its own half")
	# D-864: a bomb takes all of a small enemy, 80 % of a big one, 10 % of a boss (of each one's own full strength).
	var bb = Sim.new()
	bb.setup(3, "hard", 12)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		bb.step(dt, false, false)
	bb._wave_i = 9999
	bb._flank_t = 9999.0
	bb.enemies.clear()
	var sf: Dictionary = bb._spawn("fighter", Vector2(0.0, -2.0), "line", {"skin": "ace"})
	var sb: Dictionary = bb._spawn("bomber", Vector2(1.0, -2.0), "line")
	var sbs: Dictionary = bb._spawn("battleship", Vector2(-2.0, -3.0), "boss", {"hp": 3000, "boss": true})
	bb.bosses.append(sbs)
	bb.boss = sbs
	bb._bomb_blast()
	check(not bb.enemies.has(sf) and int(sb.hp) == int(sb.max_hp) - ceili(int(sb.max_hp) * 0.8) and int(sbs.hp) == 2700,
		"D-864: a bomb: a small one gone, a big one down to %d of %d, a boss %d of 3000" % [int(sb.hp), int(sb.max_hp), int(sbs.hp)])
	# D-864: fewer gold elites in the mixed stages (0.3 of those that can be, was 0.6).
	var el = Sim.new()
	el.setup(3, "normal", 10)
	var golds := 0
	for i in 400:
		golds += 1 if el._spawn("fighter", Vector2.ZERO, "line").get("elite", false) else 0
	check(golds > 80 and golds < 160, "D-864: stage 10: %d of 400 fighters gold" % golds)
	# D-862: a jet lost gives back every barrel roll.
	var rr = Sim.new()
	rr.setup(3, "hard")
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		rr.step(dt, false, false)
	rr.rolls = 0
	rr.safe_t = 0.0
	rr._player_hit(99.0)
	check(not rr.alive and rr.rolls == rr.roll_max() and rr.roll_max() == 3, "D-862: a jet lost gives back all its barrel rolls (%d of %d)" % [rr.rolls, rr.roll_max()])
	# D-861: the last stage is a boss rush: every boss of stages 1 to 7 in their order, each over its own land.
	var last: int = Sim.stage_count()
	check(Sim.def_of(last - 1).get("rush", false), "D-861: the last stage is the boss rush")
	var rs = Sim.new()
	rs.setup(3, "normal", last)
	for i in int(Sim.TAKEOFF_TIME / dt) + 2:
		rs.step(dt, false, false)
	rs.god = true
	var kinds: Array = []
	var lands: Array = []
	var others := 0
	var cleared := false
	for i in int(240.0 / dt):
		rs.step(dt, false, false)
		rs.shots.clear()
		for en in rs.enemies:
			others += 0 if en.boss else 1
		if rs.state == Sim.State.CLEAR:
			cleared = true
			break
		if not rs.boss.is_empty() and not rs.boss.entering:
			kinds.append(str(rs.boss.kind))
			lands.append(rs.land)
			rs._hurt(rs.boss, 999999)
	var want_kinds: Array = []
	var want_lands: Array = []
	for bi in Sim.BOSSES.size():
		want_kinds.append(str(Sim.BOSSES[bi].kind))
		want_lands.append("ocean" if str(Sim.BOSSES[bi].arena) == "sea" else str(Sim.STAGES[bi].scenery))
	check(kinds == want_kinds and lands == want_lands and others == 0 and cleared,
		"D-861: the boss rush: %s over %s, nothing else, then the stage is won" % [str(kinds), str(lands)])


## D-874: the jukebox has every song in the bundle, and only songs that are there.
func test_jukebox() -> void:
	var Jukebox = load("res://shell/modes/jukebox.gd")
	var listed: Array = Jukebox.all_tracks()
	var missing: Array = []
	var dirs := ["res://assets/audio/music"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(d):
			dirs.append(d + "/" + sub)
		for f in DirAccess.get_files_at(d):
			if f.get_extension() == "ogg" and not listed.has(d + "/" + f):
				missing.append(f)
	var gone := listed.filter(func(p): return not ResourceLoader.exists(p))
	check(missing.is_empty() and gone.is_empty() and listed.size() >= 30,
		"D-874: the jukebox lists every song (%d; not listed: %s; not there: %s)" % [listed.size(), str(missing), str(gone)])


## D-926: HD's gauges and shifter leave the pixel modes' own as they were.
func test_racer_hd_dash() -> void:
	var dial: Control = load("res://games/racer/dial.gd").new()
	dial.setup(150.0, 16, [[0.0, "0"], [1.0, "8"]])
	var lever: Control = load("res://games/racer/gear_lever.gd").new()
	lever._ready()   # (never in the tree here)
	var box := dial.custom_minimum_size
	var point: Vector2 = dial.arc_point(0.5)
	var filter := dial.texture_filter
	for g in [dial, lever]:
		g.set_hd(true)
	check(dial.custom_minimum_size.y > box.y and not dial.get_child(0).visible, "HD shows the round gauge without the pixel numbers")
	check(dial.arc_point(0.5) == point, "the REV! hand's target does not move in HD")
	for g in [dial, lever]:
		g.set_hd(false)
	check(dial.custom_minimum_size == box and dial.texture_filter == filter, "the pixel dial gets its size back")
	check(dial.get_child(0).visible and lever._h_label.visible and not dial._arc.visible and not dial._top.visible, "the pixel dial and lever get their drawing back")
	dial.free()
	lever.free()


## D-928: each half's scanlines read a copy of the screen made just before them
## (else player 2's half goes black).
func test_racer_split_scanlines() -> void:
	var game = load("res://games/racer/game.gd").new()
	var half := Control.new()
	game._host = half
	game._build_scan()
	var at: int = game._scan.get_index()
	check(at > 0 and half.get_child(at - 1) is BackBufferCopy \
		and half.get_child(at - 1).copy_mode == BackBufferCopy.COPY_MODE_VIEWPORT, "the scanlines come right after a fresh copy of the screen")
	half.free()
	game._owned.clear()
	game.free()


## D-929: four looks for each of the player's cars.
## D-933: AUTOMATIC, L-H and the sequential MANUAL box.
func test_transmission() -> void:
	var S = load("res://games/racer/sim.gd")
	var t = S.new(7)
	t.trans = S.Trans.MANUAL
	t.car = 0
	check(t.gears() == 5, "the easy car has 5 gears")
	t.car = 1
	check(t.gears() == 6, "the normal car has 6")
	t.car = 2
	check(t.gears() == 6 and t.top_gear() == 5 and t.can_upshift(), "the hard car has 6")
	check(is_equal_approx(t.l_top(), t.top_speed() * S.GEAR_L_TOP / S.MAX_SPEED), "L is as before")
	t.state = S.State.RACE
	var last := 0.0
	for g in 6:
		t.gear = g
		check(t.gear_top() > last, "gear %d reaches further" % (g + 1))
		last = t.gear_top()
	check(is_equal_approx(last, t.top_speed() * S.MANUAL_TOP), "top gear goes a little past the car's top speed")
	t.gear = 0
	t.shift(1)
	t.shift(2)
	check(t.gear == 2, "one gear at a time, up")
	t.v = t.top_speed()
	t.shift(1)
	check(t.gear == 2, "a downshift that would over-rev is refused")
	t.shift(0, true)
	check(t.gear == 0, "a crash drops to first at any speed")
	t.shift(99)
	check(t.gear == 5, "never past top")
	# D-935: the needle and the engine drop at each upshift.
	for g in 5:
		t.gear = g
		t.v = t.gear_top() * 0.99
		var before: float = t.revs()
		t.gear = g + 1
		check(before > 0.9 and t.revs() < S.MANUAL_REV_DROP + 0.01, "the revs fall from gear %d to %d" % [g + 1, g + 2])
	# D-936: less grip and more time where you can shift.
	var full = S.new(7)
	full.trans = S.Trans.AUTO
	for mode in [S.Trans.LH, S.Trans.MANUAL]:
		t.trans = mode
		t.car = full.car
		check(t.grip() < full.grip() and t.start_time() > full.start_time() and t.checkpoint_bonus() > full.checkpoint_bonus(), "shifting: less grip, more time")
	t.trans = S.Trans.MANUAL
	t.car = 2
	# The buttons: up and down, and both flippers down with 2+1.
	t.gear = 2
	t.v = 10.0
	t.shift_request = true
	t._sequential_input(0.02, false)
	t.shift_request = false
	t.down_request = true
	t._sequential_input(0.02, false)
	t.down_request = false
	check(t.gear == 2, "up, then down")
	for i in 30:
		t._sequential_input(0.02, true)
	check(t.gear == 1, "both flippers held shift down once")
	# Automatic: never a player's shift, never a perfect one.
	var a = S.new(7)
	a.trans = S.Trans.AUTO
	a.state = S.State.RACE
	check(not a.can_upshift(), "automatic: nothing to shift")
	a.rpm = 0.8
	a.events.clear()
	a.shift(S.Gear.HIGH)
	check(a.events.size() == 1, "automatic earns no perfect shift")


## D-932: the simulated engine: which one each car has and how the tachometer
## maps to its revs; the native stream where it is built.
func test_engine_sound() -> void:
	var E = load("res://games/racer/engine_voice.gd")
	check(E.engine_for(0, false) == E.CAR_ENGINES[0] and E.engine_for(2, false) == E.CAR_ENGINES[2], "each car has its engine")
	check(E.engine_for(2, true) == E.POLICE_ENGINE, "the police car has its own")
	check(is_equal_approx(E.revs(0.0, false, false, 900.0, 8900.0), 900.0) and is_equal_approx(E.revs(1.0, false, false, 900.0, 8900.0), 8900.0), "L: idle to the redline")
	check(E.revs(1.0, true, false, 900.0, 8900.0) < 7500.0 and E.revs(1.0, true, true, 900.0, 8900.0) > E.revs(1.0, true, false, 900.0, 8900.0), "H cruises lower; nitro lifts it")
	if OS.get_name() != "Windows":
		return
	check(E.available(), "the engine sound's native part is loaded")
	var names: PackedStringArray = ClassDB.class_call_static(&"EngineSound", &"engine_names")
	check(names.size() == 19, "19 engines")
	for i in E.CAR_ENGINES + [E.POLICE_ENGINE]:
		var s: AudioStream = ClassDB.instantiate(&"EngineSound")
		s.call(&"set_engine", i)
		check(s.call(&"get_redline") > s.call(&"get_idle"), "engine %d" % i)
		var p := s.instantiate_playback()
		p.start()
		s.call(&"drive", s.call(&"get_redline") * 0.7, 1.0)
		var peak := 0.0
		for k in 40:
			for f in p.mix_audio(1.0, 735):
				peak = maxf(peak, absf(f.x))
		check(peak > 0.02 and peak <= 1.0, "engine %d is heard" % i)


## D-930, D-931: the DualSense's extras and leaning to steer, without a pad.
func test_dualsense() -> void:
	var D = load("res://core/dualsense.gd")
	var C = load("res://core/cabinet_input.gd")
	var r: PackedByteArray = D.resist(8, 3)
	check(r.size() == 11 and r[0] == 0x21 and r.decode_u16(1) == 0x300 and r.decode_u32(3) == (2 << 24) | (2 << 27), "a stiff trigger: zones 8 and 9, strength 3")
	var k: PackedByteArray = D.shake(0, 8, 28)
	check(k[0] == 0x26 and k.decode_u16(1) == 0x3ff and k.decode_u32(3) == 0x3fffffff and k[9] == 28, "a shaking trigger")
	check(D.released()[0] == 0x05 and D.released().size() == 11, "a released trigger")
	if OS.get_name() == "Windows":
		check(ClassDB.class_exists(&"DualSensePad"), "the native part is loaded")
	var pads = D.new()
	check(not pads.haptic(-1, 1.0, 1.0, 0.1) and not pads.speak(-1, "select"), "with no pad: the ordinary way")
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 48000
	var data := PackedByteArray()
	data.resize(9600)
	for i in 4800:
		data.encode_s16(i * 2, 16000)
	s.data = data
	var frames: PackedVector2Array = pads._frames_of(s)
	check(frames.size() > 1000 and absf(frames[frames.size() / 2].x - 0.488) < 0.02, "a sound is decoded for the speaker (%d)" % frames.size())
	pads.free()
	# Leaning: Godot's gravity points down: right side down is +x.
	check(C.lean_of(Vector3.ZERO, 30.0) == 0.0 and C.lean_of(Vector3(0.2, -9.8, 0.0), 30.0) == 0.0, "level: straight on")
	var lean := func(deg: float) -> Vector3: return Vector3(sin(deg_to_rad(deg)), -cos(deg_to_rad(deg)), 0.0) * 9.8
	check(C.lean_of(lean.call(30.0), 30.0) == 1.0 and C.lean_of(lean.call(-50.0), 30.0) == -1.0, "a full lean is full lock")
	check(absf(C.lean_of(lean.call(15.0), 30.0) - 12.5 / 27.5) < 0.01, "half way is about half")
	var upright := Vector3(sin(deg_to_rad(30.0)), 0.0, -cos(deg_to_rad(30.0))) * 9.8
	check(C.lean_of(upright, 30.0) > 0.99, "held up like a wheel it is the same")
	check(C.past_full(1.0, 1.7) == 1.7 and C.past_full(-1.0, 1.7) == -1.7 and C.past_full(0.1, 1.7) < 0.11, "a full lean may pass the stick, a small one hardly")
	var ship = load("res://games/breakout/sim.gd").new()
	var top := 0.0
	for i in 25:
		ship.paddle_axis = 1.7
		ship.step(0.01, false, false, false, 0)
		top = maxf(top, ship.paddle_vx)
	check(absf(top - 11.0 * 1.7) < 0.01, "Tilt Breaker's ship reaches the lean's own top speed (%.1f)" % top)
	# The games' light bars and pedals.
	var RS = load("res://games/racer/sim.gd")
	var RG = load("res://games/racer/game.gd")
	var rs = RS.new()
	rs.gear = RS.Gear.LOW
	rs.rpm = 0.8
	check(RG.pad_light(rs, 0.0).g > 0.9 and RG.pad_light(rs, 0.0).r < 0.1, "revs: green is the time to shift")
	rs.rpm = 0.95
	check(RG.pad_light(rs, 0.0).r > 0.9 and RG.pad_light(rs, 0.0).g < 0.1, "revs: red is too late")
	check(RG.pad_pedals(rs, false)[1][0] == 0x26 and RG.pad_pedals(rs, true)[1] == D.shake(0, 8, 28), "the accelerator flutters on the limiter and kicks at a shift")
	rs.rpm = 0.4
	check(RG.pad_pedals(rs, false)[1][0] == 0x21, "else it is a light pedal")
	rs.pursuit = true
	rs.engaged = true
	check(RG.pad_light(rs, 0.0).r == 1.0 and RG.pad_light(rs, 0.2).b == 1.0, "our own police lights")
	var BG = load("res://games/breakout/game.gd")
	check(BG.pad_light(1.0, 0.0, 0.0).b > 0.6 and BG.pad_light(0.99, 0.0, 0.0).b == 0.0, "energy: blue only when full")
	check(BG.pad_light(0.5, 1.9, 0.0).g > BG.pad_light(0.5, 1.1, 0.0).g, "it brightens as a level charges")
	var ZG = load("res://games/shmup/game.gd")
	check(ZG.pad_light(3.0, 0.0).b > 0.9 and ZG.pad_light(1.0, 0.0).b < 0.05 and ZG.pad_light(0.0, 0.0).r < 0.2, "shield: blue whole, warm when low, dark with none")


func test_racer_looks() -> void:
	var L = load("res://games/racer/looks.gd")
	var cars: int = load("res://games/racer/sim.gd").CARS.size()
	var texts := FileAccess.get_file_as_string("res://core/locale/strings.csv")
	check(L.LOOKS.size() == cars and L.ART.size() == cars and L.REF.size() == cars, "every car has its looks")
	var seen := {}
	var named := true
	for i in cars:
		var art = load(L.ART[i])
		check(art is TextureLayered and art.get_layers() == L.COUNT, "car %d: a picture for each look" % i)
		for k in L.COUNT:
			var h: float = L.hue_of(i, k)
			seen[h] = true
			named = named and L.of(h) == L.LOOKS[i][k] and ("\n%s," % L.of(h)[2]) in texts and int(h + 0.5) % 4 == k
			check(L.is_look(h) and L.other(h) != h and L.of(L.other(h)) in L.LOOKS[i], "a second player's look differs, on the same car")
	check(named and seen.size() == cars * L.COUNT and not L.is_look(0.99), "each look has a number and a colour name of its own")
