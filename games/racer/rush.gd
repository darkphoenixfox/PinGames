## TURBO RUN's sense of speed (D-916): the wind streaks a fast car rushes past
## and the marker posts along both edges of the road, which the car can knock
## over; and HD's smoke (D-915). The camera's part is in game.gd.
extends Node3D

const Track = preload("res://games/racer/track.gd")
const Sim = preload("res://games/racer/sim.gd")
const SMOKE_SHADER := preload("res://games/racer/shaders/smoke.gdshader")
const WIND_SHADER := preload("res://games/racer/shaders/wind.gdshader")

# --- wind ---------------------------------------------------------------------------------
const STREAKS := 90
const WIND_FROM := 0.62            # of the car's normal top speed: where the first ones show
const WIND_AHEAD := Vector2(18.0, 85.0)
const WIND_R := Vector2(5.0, 12.0) # m from the car's line: never over the car or the lane ahead
const EXPOSURE := 0.035            # s of travel a streak is long (nitro: twice)
var _wind: MultiMesh
var _wind_node: MultiMeshInstance3D
var _wind_mat: ShaderMaterial
var _streaks := []                 # each its place along the road (s)
var _strength := 0.0


func _ready() -> void:
	_wind_mat = ShaderMaterial.new()
	_wind_mat.shader = WIND_SHADER
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = _wind_mat
	_wind = MultiMesh.new()
	_wind.transform_format = MultiMesh.TRANSFORM_3D
	_wind.mesh = q
	_wind.instance_count = STREAKS
	_wind_node = MultiMeshInstance3D.new()
	_wind_node.multimesh = _wind
	_wind_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wind_node.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	_wind_node.visible = false
	add_child(_wind_node)


func wind_material() -> ShaderMaterial:
	return _wind_mat


## How much wind there is to see at `v` m/s, 0..1.
static func wind_strength(v: float, boosting: bool) -> float:
	var k := smoothstep(WIND_FROM, 1.0, v / Sim.MAX_SPEED)
	return k * (1.0 if boosting else 0.6)


## Each frame: the car at (s, x) doing `v`, the camera at `cam_s` on the road.
func blow(delta: float, track, cam_s: float, x: float, v: float, boosting: bool, night: float) -> void:
	_strength = lerpf(_strength, wind_strength(v, boosting), 1.0 - exp(-delta * 5.0))
	_wind_node.visible = _strength > 0.01
	if not _wind_node.visible:
		_streaks.clear()
		return
	_wind_mat.set_shader_parameter("strength", _strength * lerpf(0.85, 0.4, night))
	_wind_mat.set_shader_parameter("tint", Color(0.8, 0.92, 1.0) if boosting else Color.WHITE)
	var first := _streaks.is_empty()
	for i in STREAKS:
		if first:
			_streaks.append(cam_s + randf_range(0.0, WIND_AHEAD.y))
		elif _streaks[i] < cam_s - 3.0 or _streaks[i] > cam_s + WIND_AHEAD.y + 40.0:   # passed (or the car was moved)
			_streaks[i] = cam_s + randf_range(WIND_AHEAD.x, WIND_AHEAD.y)
		else:
			continue
		var at: float = _streaks[i]
		var a := 0.04 + 1.3 * pow(randf(), 1.8)   # mostly low, beside the road: against the sky they are lost
		if randf() < 0.5:
			a = PI - a
		var r := randf_range(WIND_R.x, WIND_R.y)
		var side := x * 0.85 + cos(a) * r
		var up := 0.5 + sin(a) * r * 0.75
		if track.in_tunnel(at):   # inside its walls and roof
			side = clampf(side, 0.8 - Track.TUNNEL_HALF, Track.TUNNEL_HALF - 0.8)
			up = minf(up, Track.TUNNEL_HEIGHT - 0.8)
		var f: Transform3D = track.frame(at, side, up)
		f.basis = f.basis * Basis.from_scale(Vector3(1.0, 1.0, v * EXPOSURE * (2.0 if boosting else 1.0)))
		_wind.set_instance_transform(i, f)


# --- marker posts -------------------------------------------------------------------------
## White posts with a red reflector, close to the road so that they flick by.
## None where there are walls, pavements or people, or by a gate. A car that
## runs one over lays it flat; it costs nothing.
const POST_EVERY := 12.5
const POST_X := Track.ROAD_HALF + Track.RUMBLE + 0.6
const POST_H := 1.05
const GATE_CLEAR := 8.0
static var _post_mesh: ArrayMesh = null
var _down := {}                    # posts run over: [number along the road, side]
var _posts := {}                   # posts standing in the built chunks: the same key -> [MultiMesh, index]


static func has_posts(track, s: float) -> bool:
	if s < Sim.START_LINE + 40.0 or track.area_w(s, "city") > 0.02 or track.in_town(s) or track.tunnel_between(s - 12.0, s + 12.0):
		return false
	return absf(s - roundf(s / Sim.CHECKPOINT_EVERY) * Sim.CHECKPOINT_EVERY) > GATE_CLEAR


static func post_mesh() -> ArrayMesh:
	if _post_mesh != null:
		return _post_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in [[0.0, 0.66, 0.095, Color(0.93, 0.93, 0.9)], [0.66, 0.86, 0.1, Color(0.85, 0.06, 0.04)], [0.86, POST_H, 0.095, Color(0.93, 0.93, 0.9)]]:
		var box := BoxMesh.new()
		box.size = Vector3(float(part[2]) * 2.0, float(part[1]) - float(part[0]), 0.07)
		var a := box.get_mesh_arrays()
		var at := Vector3(0.0, (float(part[0]) + float(part[1])) * 0.5, 0.0)
		for k in a[Mesh.ARRAY_INDEX]:
			st.set_color(part[3])
			st.set_normal(a[Mesh.ARRAY_NORMAL][k])
			st.add_vertex(a[Mesh.ARRAY_VERTEX][k] + at)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.8
	st.set_material(m)
	_post_mesh = st.commit()
	return _post_mesh


## Adds the posts of the road from s0 to s1 to its chunk's node.
func build_posts(parent: Node3D, track, s0: float, s1: float) -> void:
	var keys := []
	var n := ceili(s0 / POST_EVERY)
	while n * POST_EVERY < s1:
		if has_posts(track, n * POST_EVERY):
			keys.append([n, -1])
			keys.append([n, 1])
		n += 1
	if keys.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = post_mesh()
	mm.instance_count = keys.size()
	for i in keys.size():
		mm.set_instance_transform(i, _post_at(track, keys[i], _down.has(keys[i])))
		_posts[keys[i]] = [mm, i]
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	parent.tree_exiting.connect(func():
		for k in keys:
			if _posts.has(k) and _posts[k][0] == mm:
				_posts.erase(k))


func _post_at(track, key: Array, flat: bool) -> Transform3D:
	var f: Transform3D = track.frame(int(key[0]) * POST_EVERY, int(key[1]) * POST_X)
	if flat:   # away from the road, along the way the car went
		f.basis = f.basis * Basis(Vector3.UP, -int(key[1]) * 0.5) * Basis(Vector3.RIGHT, -PI * 0.47)
		f.origin.y += 0.06
	return f


## A car at (s, x): the post it runs over now, if any, goes down. True if one did.
func knock(track, s: float, x: float, half_len: float, half_w: float) -> bool:
	if absf(absf(x) - POST_X) > half_w + 0.08:
		return false
	var key := [roundi(s / POST_EVERY), 1 if x > 0.0 else -1]
	if absf(int(key[0]) * POST_EVERY - s) > half_len or _down.has(key) or not _posts.has(key):
		return false
	_down[key] = true
	(_posts[key][0] as MultiMesh).set_instance_transform(int(_posts[key][1]), _post_at(track, key, true))
	return true


## A new race: every post stands again (the road's chunks are built anew).
func reset() -> void:
	_down.clear()
	_posts.clear()
	_streaks.clear()


# --- HD smoke -----------------------------------------------------------------------------
static var _smoke_mat: ShaderMaterial = null


## The one material of every HD puff (tyres, dust, crashes).
static func smoke_material() -> ShaderMaterial:
	if _smoke_mat == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.03
		n.fractal_octaves = 4
		var img := n.get_seamless_image(128, 128)
		img.generate_mipmaps()
		_smoke_mat = ShaderMaterial.new()
		_smoke_mat.shader = SMOKE_SHADER
		_smoke_mat.set_shader_parameter("noise", ImageTexture.create_from_image(img))
	return _smoke_mat
