## TURBO RUN night (D-113): from stage 5 the race fades into night. The lights
## are faked with transparent, additive flat polygons, no real light sources:
##   - cars (player + traffic): a low-beam cone on the road in front, small
##     headlight glows and red tail lights
##   - lamp posts: a pool of light on the road under the head, a faint cone of
##     light from the head down, and a glow at the head
## Every light material is shared and fades in with set_level(night 0..1).
extends RefCounted

const SUNSET_STAGE := 4         # D-191: stages 1-3 daylight, 4-5 sunset
const NIGHT_STAGE := 6          # the stage where night falls (D-191: was 5)
const DAWN_STAGE := 10          # the sun comes back up (D-143)
const FADE := 8.0               # s for day -> night
const BEAM := Color(1.0, 0.92, 0.65)
const LAMP := Color(1.0, 0.8, 0.45)
const TAIL := Color(1.0, 0.12, 0.08)

static var _mats: Array = []    # [material, base alpha]
static var _lamp_mesh: Mesh
static var _cones := {}
static var _dot_mesh: Mesh
static var _tail_mesh: Mesh
static var level := 0.0


static func _mat(billboard: bool = false, tex: Texture2D = null, base_alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.disable_receive_shadows = true
	m.vertex_color_use_as_albedo = tex == null
	if tex != null:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
	m.albedo_color = Color(1, 1, 1, 0)
	_mats.append([m, base_alpha])
	return m


## Fades every night light in or out (0 = day, 1 = night).
static func set_level(k: float) -> void:
	level = k
	for e in _mats:
		var m: StandardMaterial3D = e[0]
		var c := m.albedo_color
		c.a = k * float(e[1])
		m.albedo_color = c


# --- meshes ----------------------------------------------------------------------------
## The light two headlamps throw on the road (D-918): a strip on the ground
## from z0 to z0 + BEAM_LONG along +Z with a painted light on it: two soft
## pools that run into one, no edges.
const BEAM_LONG := 64.0
const BEAM_WIDE := 24.0

static func _cone(z0: float, side: float, a0: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 12
	for r in ROWS:
		for c in [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]:
			var t := float(r + c[1]) / ROWS
			st.set_uv(Vector2(float(c[0]), t))
			st.add_vertex(Vector3((float(c[0]) - 0.5) * BEAM_WIDE, 0.0, z0 + t * BEAM_LONG))
	var m := st.commit()
	var mat := _mat(false, _beam_texture(side), a0)
	mat.texture_repeat = false
	m.surface_set_material(0, mat)
	return m


## The painted light, in its colours (added to the road): across, the strip's
## width; down, its length from the bumper on.
static func _beam_texture(side: float) -> Texture2D:
	const W := 64
	const H := 128
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	for y in range(1, H - 1):   # (black all round: it ends in nothing)
		var z := (y + 0.5) / H * BEAM_LONG
		var along := smoothstep(0.0, 6.0, z) * exp(-z / 12.0) * (1.0 - smoothstep(12.0, BEAM_LONG * 0.95, z)) * 1.7
		var wide := 1.1 + 0.17 * z
		for x in range(1, W - 1):
			var at := ((x + 0.5) / W - 0.5) * BEAM_WIDE
			var v := 0.0
			for lamp in [-side, side]:
				var d: float = (at - lamp * (1.0 + 0.035 * z)) / wide
				v += exp(-d * d) * 0.62
			v *= along * (1.0 - smoothstep(BEAM_WIDE * 0.36, BEAM_WIDE * 0.49, absf(at)))
			img.set_pixel(x, y, Color(BEAM.r * v, BEAM.g * v, BEAM.b * v))
	return ImageTexture.create_from_image(img)


## Ellipse fan: bright centre, transparent rim. `vertical` = in the XY plane.
static func _disc(st: SurfaceTool, c: Vector3, rx: float, ry: float, col: Color, a: float, vertical: bool) -> void:
	const SEG := 16
	for i in SEG:
		var a0 := TAU * i / SEG
		var a1 := TAU * (i + 1) / SEG
		var p0 := Vector3(cos(a0) * rx, sin(a0) * ry, 0) if vertical else Vector3(cos(a0) * rx, 0, sin(a0) * ry)
		var p1 := Vector3(cos(a1) * rx, sin(a1) * ry, 0) if vertical else Vector3(cos(a1) * rx, 0, sin(a1) * ry)
		st.set_color(Color(col, a))
		st.add_vertex(c)
		st.set_color(Color(col, 0))
		st.add_vertex(c + p0)
		st.set_color(Color(col, 0))
		st.add_vertex(c + p1)


## Lamp-post light in the lamp's own space (its arm reaches to -x 2.2 m, head
## at 6.85 m): a pool on the ground, a faint cone down from the head, and a
## glow round the head with a starburst (D-225).
static func lamp_mesh() -> Mesh:
	if _lamp_mesh != null:
		return _lamp_mesh
	var head := Vector3(-2.2, 6.7, 0.0)
	var am := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_disc(st, Vector3(head.x, 0.1, 0.0), 5.5, 4.5, LAMP, 0.55, false)
	st.commit(am)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cone of light: a vertical fan from the head down to the pool's width.
	var g0 := Vector3(head.x - 3.6, 0.1, 0.0)
	var g1 := Vector3(head.x + 3.6, 0.1, 0.0)
	for v in [[head, 0.22], [g0, 0.0], [g1, 0.0]]:
		st.set_color(Color(LAMP, v[1]))
		st.add_vertex(v[0])
	st.commit(am)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_disc(st, head, 1.3, 1.0, LAMP, 0.9, true)
	# Starburst (D-225): thin rays out of the head, like a lamp seen at night
	# through a lens.
	for k in 4:
		var ang := PI * 0.25 * k + 0.2
		var d := Vector3(cos(ang), sin(ang), 0.0)
		var n := Vector3(-d.y, d.x, 0.0) * (0.07 if k % 2 == 0 else 0.045)
		var reach := 3.6 if k % 2 == 0 else 2.4
		for sgn in [-1.0, 1.0]:
			var tip: Vector3 = head + d * reach * sgn
			st.set_color(Color(LAMP.lightened(0.4), 0.75))
			st.add_vertex(head + n)
			st.set_color(Color(LAMP.lightened(0.4), 0.75))
			st.add_vertex(head - n)
			st.set_color(Color(LAMP, 0.0))
			st.add_vertex(tip)
	st.commit(am)
	for i in am.get_surface_count():
		am.surface_set_material(i, _mat())
	_lamp_mesh = am
	return am


## D-918: HD's lamps glow softly (`soft`); the pixel modes keep their dots.
static func set_glow(tex: Texture2D) -> void:
	for q in [_dot_mesh, _tail_mesh]:
		if q != null:
			((q as QuadMesh).material as StandardMaterial3D).albedo_texture = tex


## Adds the night lights to a car or truck model (model space: front is +Z,
## origin on the ground). Returns the holder so it can be hidden.
## `tail_at` (D-198): where a car model's rear lamps are (x = half width);
## they get soft red glows at night, kept in the holder's "tails" meta so
## braking can make them bigger.
static func add_car_lights(node: Node3D, kind: String, glow_tex: Texture2D, tail_at := Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.name = "NightLights"
	node.add_child(holder)
	var front := 2.2 if kind == "car" else 5.05
	var side := 0.62 if kind == "car" else 0.95
	var up := 0.62 if kind == "car" else 0.95
	if not _cones.has(kind):
		_cones[kind] = _cone(front - 0.4, side, 0.75)
	var cone := MeshInstance3D.new()
	cone.mesh = _cones[kind]
	cone.position.y = 0.07
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(cone)
	if _dot_mesh == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.4, 0.4)
		q.material = _mat(true, glow_tex)
		q.material.albedo_color = Color(BEAM, 0)
		_mats[_mats.size() - 1][1] = 1.0
		_dot_mesh = q
		var t := QuadMesh.new()
		t.size = Vector2(0.28, 0.28)
		t.material = _mat(true, glow_tex)
		t.material.albedo_color = Color(TAIL, 0)
		_mats[_mats.size() - 1][1] = 0.6   # a soft halo, not a solid disc (D-198)
		_tail_mesh = t
	# Cars light their own lamp texels (car.gdshader, D-120); trucks (another
	# model) keep glow dots.
	if kind == "car":
		var tails: Array = []
		if tail_at != Vector3.ZERO:
			for sx in [-tail_at.x, tail_at.x]:
				var tl := MeshInstance3D.new()
				tl.mesh = _tail_mesh
				tl.position = Vector3(sx, tail_at.y, tail_at.z)
				tl.scale = Vector3.ONE * 1.0
				holder.add_child(tl)
				tails.append(tl)
		holder.set_meta("tails", tails)
		holder.visible = false
		return holder
	for sx in [-side, side]:
		var d := MeshInstance3D.new()
		d.mesh = _dot_mesh
		d.position = Vector3(sx, up, front + 0.05)
		holder.add_child(d)
		var tl := MeshInstance3D.new()
		tl.mesh = _tail_mesh
		tl.position = Vector3(sx * 0.95, up + 0.1, -front - 0.05)
		if tail_at != Vector3.ZERO:   # this truck's own lamps
			tl.position = Vector3(signf(sx) * tail_at.x, tail_at.y, tail_at.z)
		holder.add_child(tl)
	holder.visible = false
	return holder
