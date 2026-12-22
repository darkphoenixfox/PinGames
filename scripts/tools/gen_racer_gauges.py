"""Turbo Run's HD dashboard (D-926): renders the gauges' and the shifter's parts.

  blender -b --python scripts/tools/gen_racer_gauges.py -- <out dir>

Then `python scripts/tools/prepare_racer_gauges.py <out dir>` prints the scales
and lettering on them and writes assets/textures/racer/hud/. One unit is the
gauge's outer radius, seen from straight above; the shifter has a camera of its own.
"""
import math
import sys

import bpy
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]
FRAMES = 9                    # the lever's positions, H to L
bpy.ops.wm.read_homefile(use_empty=True)   # not read_factory_settings (D-924)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.samples = 96
sc.cycles.use_denoising = True
sc.render.film_transparent = True
sc.render.image_settings.color_mode = "RGBA"
sc.view_settings.view_transform = "Standard"


def node(nt, kind):
    return nt.nodes.new(kind)


def by_type(nt, kind):
    return next(n for n in nt.nodes if n.type == kind)


# A studio for the chrome to mirror: dark floor, bright horizon bands, a soft sky.
w = bpy.data.worlds.new("studio")
sc.world = w
w.use_nodes = True
nt = w.node_tree
bg = by_type(nt, "BACKGROUND")
tc, sep, ramp = node(nt, "ShaderNodeTexCoord"), node(nt, "ShaderNodeSeparateXYZ"), node(nt, "ShaderNodeValToRGB")
mix = node(nt, "ShaderNodeMath")
mix.operation = "MULTIPLY_ADD"        # height, leaning so the light comes from the top left
mix.inputs[1].default_value = 0.35
nt.links.new(tc.outputs["Generated"], sep.inputs[0])
lean = node(nt, "ShaderNodeMath")
lean.operation = "MULTIPLY_ADD"
lean.inputs[1].default_value = -0.45
nt.links.new(sep.outputs[0], lean.inputs[0])
nt.links.new(sep.outputs[1], lean.inputs[2])
nt.links.new(sep.outputs[2], mix.inputs[0])
nt.links.new(lean.outputs[0], mix.inputs[2])
half = node(nt, "ShaderNodeMath")
half.operation = "MULTIPLY_ADD"
half.inputs[1].default_value = 0.36
half.inputs[2].default_value = 0.45
nt.links.new(mix.outputs[0], half.inputs[0])
nt.links.new(half.outputs[0], ramp.inputs[0])
el = ramp.color_ramp.elements
el[0].position, el[0].color = 0.0, (0.03, 0.035, 0.05, 1)
el[1].position, el[1].color = 1.0, (1.0, 1.0, 1.0, 1)
for p, c in ((0.3, (0.10, 0.11, 0.14, 1)), (0.42, (0.55, 0.6, 0.68, 1)), (0.47, (0.05, 0.055, 0.07, 1)), (0.62, (0.2, 0.22, 0.27, 1)), (0.76, (0.95, 0.97, 1.0, 1))):
    e = el.new(p)
    e.color = c
nt.links.new(ramp.outputs[0], bg.inputs[0])
bg.inputs[1].default_value = 1.0


def light(at, size, power, color=(1, 1, 1)):
    d = bpy.data.lights.new("l", "AREA")
    d.size, d.energy, d.color = size, power, color
    o = bpy.data.objects.new("l", d)
    sc.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler()


light((-2.5, 3.0, 4.0), 1.6, 160)
light((3.0, -1.5, 3.0), 1.0, 30, (0.7, 0.8, 1.0))


def material(name, color, metal, rough, coat=0.0, rings=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = by_type(m.node_tree, "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = coat
    if emit:
        b.inputs["Emission Color"].default_value = (*emit[:3], 1)
        b.inputs["Emission Strength"].default_value = emit[3]
    if rings:   # turned metal: fine grooves round the centre
        n = m.node_tree
        co, wave, bump = node(n, "ShaderNodeTexCoord"), node(n, "ShaderNodeTexWave"), node(n, "ShaderNodeBump")
        wave.wave_type, wave.rings_direction = "RINGS", "Z"
        wave.inputs["Scale"].default_value = rings
        bump.inputs["Strength"].default_value = 0.12
        bump.inputs["Distance"].default_value = 0.01
        n.links.new(co.outputs["Object"], wave.inputs[0])
        n.links.new(wave.outputs["Fac"], bump.inputs["Height"])
        n.links.new(bump.outputs[0], b.inputs["Normal"])
    return m


CHROME = material("chrome", (0.86, 0.88, 0.92), 1.0, 0.09)
STEEL = material("steel", (0.34, 0.36, 0.4), 1.0, 0.3, rings=26)
FACE = material("face", (0.018, 0.02, 0.026), 0.35, 0.42, rings=34)
BLACK = material("black", (0.012, 0.012, 0.015), 0.0, 0.35, coat=0.5)
RUBBER = material("rubber", (0.02, 0.02, 0.022), 0.0, 0.7)
LEATHER = material("leather", (0.028, 0.024, 0.024), 0.0, 0.5, coat=0.2)
NEEDLE = material("needle", (0.75, 0.012, 0.006), 0.0, 0.35, coat=0.4, emit=(1.0, 0.015, 0.005, 0.25))
LENS_OFF = material("lens_off", (0.09, 0.002, 0.003), 0.0, 0.12, coat=1.0)
LENS_ON = material("lens_on", (1.0, 0.05, 0.03), 0.0, 0.12, coat=1.0, emit=(1.0, 0.03, 0.015, 0.9))


def turned(name, profile, mat, steps=160):
    """A body of revolution from [(radius, height), ...]."""
    vs, fs = [], []
    n = len(profile)
    for i in range(steps):
        a = math.tau * i / steps
        vs += [(r * math.cos(a), r * math.sin(a), z) for r, z in profile]
    for i in range(steps):
        j = (i + 1) % steps
        fs += [(i * n + k, j * n + k, j * n + k + 1, i * n + k + 1) for k in range(n - 1)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], fs)
    me.polygons.foreach_set("use_smooth", [True] * len(fs))
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    o.data.materials.append(mat)
    return o


def arc(cr, cz, r, a0, a1, n=14):
    return [(cr + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam


def shoot(name, show, size, wide, at=(0, 0)):
    cam.data.type, cam.data.ortho_scale = "ORTHO", wide
    cam.location, cam.rotation_euler = (at[0], at[1], 6), (0, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = size
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = o not in show
    sc.render.filepath = f"{OUT}/{name}.png"
    bpy.ops.render.render(write_still=True)


# --- the gauge: a chrome bezel, a steel step inside it, a recessed face ---
bezel = turned("bezel", arc(0.945, 0.0, 0.052, 0, 180) + [(0.893, -0.06)], CHROME)
step = turned("step", [(0.893, -0.02), (0.872, -0.045), (0.868, -0.10)], STEEL)
face = turned("face", [(0.88, -0.10), (0.0001, -0.10)], FACE)
dish = turned("dish", arc(0.30, -0.10, 0.012, 0, 180), STEEL)   # a fine ring round the middle
shoot("gauge", [bezel, step, face, dish], (768, 768), 2.04)

# --- the needle, pointing right, and its hub ---
me = bpy.data.meshes.new("needle")
L, T, B = 0.80, 0.011, 0.034
me.from_pydata([(-0.2, -B * 1.15, 0), (-0.2, B * 1.15, 0), (0, B, 0), (L, T, 0), (L, -T, 0), (0, -B, 0),
                (-0.19, 0, 0.03), (0, 0, 0.045), (L - 0.01, 0, 0.02)], [],
               [(0, 5, 7, 6), (5, 4, 8, 7), (4, 3, 8), (3, 2, 7, 8), (2, 1, 6, 7), (1, 0, 6)])
needle = bpy.data.objects.new("needle", me)
sc.collection.objects.link(needle)
needle.data.materials.append(NEEDLE)
shoot("needle", [needle], (768, 96), 1.08, (0.31, 0))
cap = turned("cap", [(0.135, 0.0), (0.135, 0.05)] + arc(0.115, 0.05, 0.02, 0, 90) + [(0.095, 0.068), (0.0001, 0.085)], BLACK)
ring = turned("ring", arc(0.138, 0.04, 0.014, -20, 200), CHROME)
shoot("hub", [cap, ring], (192, 192), 0.34)

# --- the shift lamp ---
rim = turned("rim", arc(0.16, 0.0, 0.035, 0, 180), CHROME)
off = turned("off", [(0.14 * math.cos(math.radians(t)), 0.09 * math.sin(math.radians(t))) for t in range(0, 90, 6)] + [(0.0001, 0.09)], LENS_OFF)
on = turned("on", [(0.14 * math.cos(math.radians(t)), 0.09 * math.sin(math.radians(t))) for t in range(0, 90, 6)] + [(0.0001, 0.09)], LENS_ON)
shoot("lamp_off", [rim, off], (160, 160), 0.42)
shoot("lamp_on", [rim, on], (160, 160), 0.42)


# --- the shifter: a steel gate in a chrome frame, a boot, a lever with a ball knob ---
def slab(name, wx, wy, z0, z1, r, mat, hole=None):
    def outline(ax, ay, rr, n=10):
        out = []
        for cx, cy, a in ((ax - rr, ay - rr, 0), (-ax + rr, ay - rr, 90), (-ax + rr, -ay + rr, 180), (ax - rr, -ay + rr, 270)):
            out += [(cx + rr * math.cos(math.radians(a + 90 * i / n)), cy + rr * math.sin(math.radians(a + 90 * i / n))) for i in range(n + 1)]
        return out
    o1 = outline(wx, wy, r)
    n = len(o1)
    if hole:
        o2 = outline(*hole)
        vs = [(*p, z0) for p in o1] + [(*p, z1) for p in o1] + [(*p, z1) for p in o2] + [(*p, z0) for p in o2]
        fs = []
        for i in range(n):
            j = (i + 1) % n
            fs += [(i, j, n + j, n + i), (n + i, n + j, 2 * n + j, 2 * n + i), (2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i)]
    else:
        vs = [(*p, z0) for p in o1] + [(*p, z1) for p in o1]
        fs = [tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], fs)
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    o.data.materials.append(mat)
    b = o.modifiers.new("b", "BEVEL")
    b.width, b.segments, b.limit_method = 0.018, 3, "ANGLE"
    return o


BRUSHED = material("brushed", (0.10, 0.108, 0.125), 1.0, 0.34)
frame = slab("frame", 0.60, 0.98, -0.1, 0.05, 0.16, CHROME, (0.53, 0.91, 0.11))
plate = slab("plate", 0.54, 0.92, -0.1, 0.02, 0.12, BRUSHED, (0.105, 0.60, 0.10))
lip = slab("lip", 0.135, 0.63, -0.02, 0.036, 0.13, CHROME, (0.10, 0.595, 0.095))
well = slab("well", 0.54, 0.92, -0.32, -0.30, 0.12, RUBBER)
rod = turned("rod", [(0.045, -0.4), (0.045, 0.25), (0.036, 0.55), (0.036, 0.62)], CHROME, 48)
collar = turned("collar", [(0.10, -0.12), (0.095, 0.02), (0.075, 0.05), (0.082, 0.09), (0.06, 0.12), (0.045, 0.15)], RUBBER, 48)
nut = turned("nut", [(0.05, 0.54), (0.088, 0.56), (0.088, 0.62), (0.07, 0.64)], CHROME, 48)
knob = turned("knob", [(0.2 * math.sin(math.radians(t)), 0.80 - 0.2 * math.cos(math.radians(t))) for t in range(18, 146, 4)], BLACK, 96)
top = turned("top", [(0.118, 0.955), (0.118, 0.972), (0.108, 0.98), (0.0001, 0.985)], STEEL, 96)
band = turned("band", arc(0.121, 0.962, 0.010, -40, 200), CHROME, 96)
lever = [rod, collar, nut, knob, top, band]
pivot = bpy.data.objects.new("pivot", None)
sc.collection.objects.link(pivot)
pivot.location = (0, 0, -0.55)
for o in lever:
    o.parent = pivot
    o.location = (0, 0, 0.55)
cam.data.type = "PERSP"
cam.data.lens = 85
cam.location = (0, -2.5, 6.0)
cam.rotation_euler = (Vector((0, 0.02, 0.16)) - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.resolution_x, sc.render.resolution_y = 300, 420
sc.cycles.samples = 64
parts = [frame, plate, lip, well] + lever
for o in sc.objects:
    if o.type == "MESH":
        o.hide_render = o not in parts
for i in range(FRAMES):
    pivot.rotation_euler = (math.radians(-17 + 34 * i / (FRAMES - 1)), 0, 0)
    sc.render.filepath = f"{OUT}/shift_{i}.png"
    bpy.ops.render.render(write_still=True)
