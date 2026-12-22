## TURBO RUN's looks for the player's cars (D-929): four per car, each with a
## paint of its own and decals (looks_*.png, prepare_racer_looks.py).
## A look travels as a car's `hue`: BASE + car * COUNT + look; below that a hue
## is still a turn of the model's own paint (traffic).
extends RefCounted

const BASE := 20.0
const COUNT := 4
## Per car (Sim.CARS' order): how bright the paintwork is in the model's own
## texture (linear, see game.gd's RIVAL_LOOKS), and the decals: a texture array.
const REF := [0.429, 0.708, 0.930]
const ART := ["res://assets/textures/racer/looks_saloon.png", "res://assets/textures/racer/looks_red_car.png",
	"res://assets/textures/racer/looks_supercar.png"]
## The supercar's white stripes in each look ("" = the paint's own colour).
const STRIPES := [[], [], ["0d0b0c", "0f4a58", "0c0c0e", ""]]
## [paint, paint at the tail (a fade along the car), what a police report calls it]
const LOOKS := [
	[[Color("14286e"), Color("14286e"), "RC_COL_BLUE"], [Color("eceff5"), Color("eceff5"), "RC_COL_WHITE"],
		[Color("434b55"), Color("434b55"), "RC_COL_GREY"], [Color("6a0f22"), Color("6a0f22"), "RC_COL_RED"]],
	[[Color("f2600c"), Color("f2600c"), "RC_COL_ORANGE"], [Color("7fd61a"), Color("7fd61a"), "RC_COL_GREEN"],
		[Color("17161d"), Color("17161d"), "RC_COL_BLACK"], [Color("b4bac4"), Color("b4bac4"), "RC_COL_GREY"]],
	[[Color("ab0d14"), Color("ab0d14"), "RC_COL_RED"], [Color("14161a"), Color("14161a"), "RC_COL_BLACK"],
		[Color("f8b600"), Color("f8b600"), "RC_COL_YELLOW"], [Color("5a1fb8"), Color("0fa39a"), "RC_COL_PURPLE"]],
]


static func hue_of(car: int, look: int) -> float:
	return BASE + car * COUNT + posmod(look, COUNT)


static func is_look(hue: float) -> bool:
	return hue >= BASE - 0.5


static func _index(hue: float) -> int:
	return roundi(hue - BASE)


static func of(hue: float) -> Array:
	var i := _index(hue)
	return LOOKS[i / COUNT][i % COUNT]


static func ref_of(hue: float) -> float:
	return REF[_index(hue) / COUNT]


## The same car's next look: for a second player with the same one.
static func other(hue: float) -> float:
	var i := _index(hue)
	return hue_of(i / COUNT, i % COUNT + 1)


## The car shader's values for car `car`'s model.
static func set_up(mat: ShaderMaterial, car: int) -> void:
	var paint := PackedVector4Array()
	var tail := PackedVector4Array()
	for l in LOOKS[car]:
		for k in 2:
			var c := (l[k] as Color).srgb_to_linear()
			(paint if k == 0 else tail).append(Vector4(c.r, c.g, c.b, 1.0))
	mat.set_shader_parameter("look_paint", paint)
	mat.set_shader_parameter("look_tail", tail)
	var stripe := PackedVector4Array()
	for k in COUNT:
		var s: String = STRIPES[car][k] if not (STRIPES[car] as Array).is_empty() else ""
		var c := Color(s if s != "" else "000000").srgb_to_linear()
		stripe.append(Vector4(c.r, c.g, c.b, 0.0 if (STRIPES[car] as Array).is_empty() else (2.0 if s == "" else 1.0)))
	mat.set_shader_parameter("look_stripe", stripe)
	mat.set_shader_parameter("look_ref", REF[car])
	mat.set_shader_parameter("looks", load(ART[car]))


## A dot of the car's DMD picture (`c`, paintwork) in the look's paint; `z` = 0
## at the tail, 1 at the nose. Dark paints are lifted: the DMD is black.
static func dot(hue: float, c: Color, z: float) -> Color:
	var l := of(hue)
	var p := (l[1] as Color).lerp(l[0], z)
	var top := maxf(p.r, maxf(p.g, p.b))
	p = p * (maxf(top, 0.42) / top) * (0.5 + 0.55 * c.v)
	return Color(minf(p.r, 1.0), minf(p.g, 1.0), minf(p.b, 1.0), c.a)
