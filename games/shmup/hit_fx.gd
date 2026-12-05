## Redline Zero hit effects (D-553): Turbo Run's contact effects (D-510) in the
## air. It is that same system (it extends it): the white-hot spark streaks,
## the flat pieces of bodywork and the pooled smoke puffs. What differs is
## where things are: free points in the world here, not places on a road,
## and the pieces tumble away and fall to the ground or the sea (D-586).
## One per view, a child of the world root.
extends "res://games/racer/contact_fx.gd"

const PIECE_LIFE := Vector2(2.2, 2.8)    # s at most; they land first (D-586)
const PIECE_R := Vector2(0.07, 0.17)     # units (a fighter is 0.7 across)
const PIECE_FALL := 9.0                  # u/s2, away from the camera
const PIECES_MAX := 150

var ground_y := -1000.0         # D-586: pieces that fall this far have landed: `landed` is called with (place, size, the piece)
var landed := Callable()
var drift := 0.0                 # u/s everything is carried down the screen (the scenery's speed)
var _pieces: Array = []          # each: {node, pos, vel, axis, ang, spin, t, life, size}
var _emitters: Array = []        # [node, seconds left]
var _mats := {}
var _spark_quad: QuadMesh
var _smoke: Texture2D


## (The racer's _process needs a road; `game` stays null here, so if the
## engine runs it too it does nothing.)
func _process(dt: float) -> void:
	var i := 0
	while i < _pieces.size():
		var d: Dictionary = _pieces[i]
		d.t = float(d.t) + dt
		var k: float = float(d.t) / float(d.life)
		if k >= 1.0:
			(d.node as Node).queue_free()
			_pieces.remove_at(i)
			continue
		var vel: Vector3 = d.vel
		vel.y -= PIECE_FALL * dt
		vel.x *= 1.0 - 1.6 * dt
		vel.z *= 1.0 - 1.6 * dt
		d.vel = vel
		d.pos = (d.pos as Vector3) + (vel + Vector3(0.0, 0.0, drift)) * dt
		d.ang = float(d.ang) + float(d.spin) * dt
		if (d.pos as Vector3).y <= ground_y:
			# (D-597: `landed` answers true when it keeps the piece itself, lying where it fell.)
			if not (landed.is_valid() and d.lands and landed.call(d.pos, float(d.size), d.node)):
				(d.node as Node).queue_free()
			_pieces.remove_at(i)
			continue
		if d.get("trail", false):   # D-773: a burning piece leaves smoke behind it, and a flame at first
			d.owed = float(d.get("owed", 0.0)) + dt
			while float(d.owed) > TRAIL_GAP:
				d.owed = float(d.owed) - TRAIL_GAP
				puff(d.pos, Vector3(0.0, 0.3, drift), Color(0.16, 0.15, 0.15, 0.32 * (1.0 - k)), float(d.size) * 1.8, Vector2(1.0, 2.0), 0.55, 0.15, 1.5)
				if k < 0.45:
					puff(d.pos, Vector3(0.0, 0.2, drift), Color(1.0, 0.55, 0.12, 0.85), float(d.size) * 1.6, Vector2(1.0, 0.4), 0.16, 0.0, 1.0)
		var node: MeshInstance3D = d.node
		# One that never lands shrinks away at the end of its life.
		var size: float = float(d.size) * (1.0 - smoothstep(0.8, 1.0, k))
		node.global_transform = Transform3D(Basis(d.axis as Vector3, float(d.ang)).scaled(Vector3.ONE * maxf(size, 0.001)), d.pos)
		i += 1
	i = 0
	while i < _emitters.size():
		var e: Array = _emitters[i]
		e[1] = float(e[1]) - dt
		if float(e[1]) <= 0.0:
			(e[0] as Node).queue_free()
			_emitters.remove_at(i)
			continue
		i += 1
	_step_puffs(dt)


func _piece_material(col: Color) -> StandardMaterial3D:
	var key := col.to_html(false)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.6
		_mats[key] = m
	return _mats[key]


## `n` pieces of something painted in `colours`, thrown out from `at` with
## up to `power` u/s (and carried along at `carry`).
## `lands` false: they make nothing where they come down (what a landing throws up).
func pieces(at: Vector3, colours: Array, n: int, power: float, carry: Vector3 = Vector3.ZERO, lands: bool = true) -> void:
	if colours.is_empty():
		colours = [Color(0.5, 0.5, 0.55)]
	for i in n:
		var node := MeshInstance3D.new()
		node.mesh = _shard_mesh(1.0, Vector2(0.5, 0.5))
		node.material_override = _piece_material(colours[_rng.randi() % colours.size()])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.top_level = true
		add_child(node)
		var a := _rng.randf() * TAU
		var v := _rng.randf_range(0.25, 1.0) * power
		var axis := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		if axis.length_squared() < 0.01:
			axis = Vector3.UP
		_pieces.append({"node": node, "pos": at + _jitter(0.15), "vel": Vector3(cos(a) * v, _rng.randf_range(0.5, 2.5), sin(a) * v) + carry,
			"axis": axis.normalized(), "ang": _rng.randf() * TAU, "spin": _rng.randf_range(6.0, 22.0), "t": 0.0, "lands": lands,
			"life": _rng.randf_range(PIECE_LIFE.x, PIECE_LIFE.y), "size": _rng.randf_range(PIECE_R.x, PIECE_R.y) * (1.0 + power * 0.05)})
	while _pieces.size() > PIECES_MAX:
		var old: Dictionary = _pieces.pop_front()
		(old.node as Node).queue_free()


## D-773: an explosion's fire: a burst of soft, glowing blobs that swell out
## from `at`, white-hot, then yellow, orange and dark red as they cool and
## fade. `size`: about how wide it gets.
const TRAIL_GAP := 0.045        # s between two puffs a burning piece leaves
var _fire_mat: StandardMaterial3D
var _fire_quad: QuadMesh
var _fire_ramp: Gradient
var _fire_scale: Curve
var _ember_ramp: Gradient
var _dot_quad: QuadMesh


func _soft_texture() -> Texture2D:
	if _smoke == null:
		var n := 48
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a) * 0.8))
		_smoke = ImageTexture.create_from_image(img)
	return _smoke


func _glow_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_texture()
	m.no_depth_test = true
	m.render_priority = 2
	return m


func fireball(at: Vector3, size: float) -> void:
	if _fire_quad == null:
		_fire_mat = _glow_material()
		_fire_quad = QuadMesh.new()
		_fire_quad.size = Vector2.ONE
		_fire_quad.material = _fire_mat
		_fire_ramp = Gradient.new()
		_fire_ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.3, 0.55, 0.8, 1.0])
		_fire_ramp.colors = PackedColorArray([Color(1.0, 0.97, 0.85, 0.9), Color(1.0, 0.86, 0.4, 0.85), Color(1.0, 0.55, 0.12, 0.7),
			Color(0.85, 0.22, 0.04, 0.5), Color(0.3, 0.07, 0.03, 0.25), Color(0.1, 0.03, 0.02, 0.0)])
		_fire_scale = Curve.new()
		_fire_scale.add_point(Vector2(0.0, 0.35))
		_fire_scale.add_point(Vector2(0.25, 1.0))
		_fire_scale.add_point(Vector2(1.0, 0.55))
	var em := CPUParticles3D.new()
	em.one_shot = true
	em.explosiveness = 0.92
	em.amount = clampi(int(10.0 + size * 9.0), 10, 60)
	em.lifetime = 0.42 + size * 0.12
	em.lifetime_randomness = 0.45
	em.direction = Vector3(0.0, 1.0, 0.0)
	em.spread = 180.0
	em.flatness = 0.7
	em.initial_velocity_min = size * 0.5
	em.initial_velocity_max = size * 2.3
	em.damping_min = size * 3.0
	em.damping_max = size * 6.0
	em.gravity = Vector3(0.0, 0.6, drift)
	em.scale_amount_min = size * 0.3
	em.scale_amount_max = size * 0.75
	em.scale_amount_curve = _fire_scale
	em.color_ramp = _fire_ramp
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = size * 0.12
	em.mesh = _fire_quad
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	em.top_level = true
	add_child(em)
	em.global_position = at
	em.restart()
	_emitters.append([em, em.lifetime + 0.4])


## D-773: embers: small glowing bits thrown up and out of an explosion, which
## arc over and fall, flickering out as they go.
func embers(at: Vector3, amount: int, reach: float) -> void:
	if _dot_quad == null:
		_dot_quad = QuadMesh.new()
		_dot_quad.size = Vector2.ONE
		_dot_quad.material = _glow_material()
		_ember_ramp = Gradient.new()
		_ember_ramp.offsets = PackedFloat32Array([0.0, 0.5, 0.85, 1.0])
		_ember_ramp.colors = PackedColorArray([Color(1.0, 0.9, 0.55), Color(1.0, 0.55, 0.12), Color(0.9, 0.22, 0.04, 0.8), Color(0.4, 0.05, 0.0, 0.0)])
	var em := CPUParticles3D.new()
	em.one_shot = true
	em.explosiveness = 0.85
	em.amount = amount
	em.lifetime = 1.5
	em.lifetime_randomness = 0.5
	em.direction = Vector3(0.0, 1.0, 0.0)
	em.spread = 75.0
	em.initial_velocity_min = reach * 0.3
	em.initial_velocity_max = reach
	em.damping_min = 0.6
	em.damping_max = 1.6
	em.gravity = Vector3(0.0, -7.0, drift)
	em.scale_amount_min = 0.05
	em.scale_amount_max = 0.13
	em.color_ramp = _ember_ramp
	em.mesh = _dot_quad
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	em.top_level = true
	add_child(em)
	em.global_position = at
	em.restart()
	_emitters.append([em, em.lifetime + 0.4])


## D-773: the smoke an explosion leaves: dark, rolling up and out of where
## the fire was, thinning as it goes.
func smoke_column(at: Vector3, size: float, n: int) -> void:
	for i in n:
		var dark := _rng.randf_range(0.1, 0.22)
		puff(at + _jitter(size * 0.25), Vector3(_rng.randf_range(-1, 1) * size * 0.45, _rng.randf_range(0.1, 0.5), _rng.randf_range(-1, 1) * size * 0.45 + drift),
			Color(dark, dark, dark * 1.05, _rng.randf_range(0.2, 0.34)), size * _rng.randf_range(0.3, 0.5), Vector2(0.8, 1.9),
			_rng.randf_range(0.9, 1.6), 0.15, 1.6)


## D-773: `n` burning pieces: thrown further than the rest, each trailing
## flame and smoke until it lands.
func burning_pieces(at: Vector3, colours: Array, n: int, power: float, carry: Vector3 = Vector3.ZERO) -> void:
	var before := _pieces.size()
	pieces(at, colours, n, power, carry)
	for i in range(maxi(0, mini(before, _pieces.size() - n)), _pieces.size()):
		_pieces[i]["trail"] = true
		_pieces[i].vel = (_pieces[i].vel as Vector3) * 1.3 + Vector3(0.0, _rng.randf_range(1.5, 3.5), 0.0)


## Sparks from `at`, flat out across the view (it looks straight down).
func sparks_at(at: Vector3, amount: int, reach: float) -> void:
	var em := CPUParticles3D.new()   # (GPU particles don't move in our TABLE viewports)
	em.one_shot = true
	em.explosiveness = 0.9
	em.amount = amount
	em.lifetime = 0.38
	em.lifetime_randomness = 0.55
	em.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	em.direction = Vector3(0.0, 0.0, 1.0)
	em.spread = 180.0
	em.flatness = 0.85
	em.initial_velocity_min = reach * 0.25
	em.initial_velocity_max = reach
	em.damping_min = 4.0
	em.damping_max = 12.0
	em.gravity = Vector3(0.0, -3.0, drift)
	em.scale_amount_min = 0.5
	em.scale_amount_max = 1.7
	var heat := Gradient.new()   # D-513: light gold, cooling through orange to red
	heat.offsets = PackedFloat32Array([0.0, 0.3, 0.55, 0.8, 1.0])
	heat.colors = PackedColorArray([Color(1.0, 0.95, 0.65), Color(1.0, 0.86, 0.42), Color(1.0, 0.6, 0.15), Color(1.0, 0.3, 0.05, 0.85), Color(0.55, 0.06, 0.0, 0.0)])
	em.color_ramp = heat
	if _spark_quad == null:
		# Its own material: the racer's is shared and may be in its 8-BIT mode.
		_spark_quad = QuadMesh.new()
		_spark_quad.size = Vector2(1.0, 1.0)
		var m := ShaderMaterial.new()
		m.shader = SPARK_SHADER
		m.set_shader_parameter("width", 0.03)
		m.set_shader_parameter("streak", 0.42)
		_spark_quad.material = m
	em.mesh = _spark_quad
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	em.top_level = true
	add_child(em)
	em.global_position = at
	em.restart()
	_emitters.append([em, em.lifetime + 0.4])


## A puff or a cloud of smoke at `at`.
func smoke_at(at: Vector3, n: int, col: Color, size: float, spread: float) -> void:
	for i in n:
		puff(at + _jitter(spread * 0.2), Vector3(_rng.randf_range(-1, 1) * spread, _rng.randf_range(0.0, 0.6), _rng.randf_range(-1, 1) * spread + drift),
			col, size * _rng.randf_range(0.7, 1.2), Vector2(0.6, 1.8), _rng.randf_range(0.5, 0.95), 0.2, 2.2)


func _build_puffs() -> void:
	_soft_texture()
	_puffs = MultiMesh.new()
	_puffs.transform_format = MultiMesh.TRANSFORM_3D
	_puffs.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var sm := StandardMaterial3D.new()
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.billboard_keep_scale = true
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = _smoke
	sm.render_priority = 1
	q.material = sm
	_puffs.mesh = q
	_puffs.instance_count = PUFFS_MAX
	_puffs.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _puffs
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	mmi.top_level = true
	add_child(mmi)
