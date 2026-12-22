# The jukebox's turntable (D-874): low-poly, flat-shaded, built from code so
# it can be tuned and rebuilt without opening Blender.
# Run: blender -b --python scripts/tools/gen_turntable.py -- [out.glb] [preview.png]
#
# Blender Z is up (Godot Y); the front edge faces Blender -Y (Godot +Z, towards
# the camera). Nodes the game uses:
#   "record"   an empty at the platter's top centre: the game puts the record there
#   "tonearm"  the arm, its origin on its pivot: the game turns it about Z (Godot Y)
#   "stylus"   an empty under the tonearm, at the needle's tip
#   "led"      the power light (the game lights it while a song plays)
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = argv[0] if len(argv) > 0 else os.path.join(ROOT, "assets", "models", "shell", "turntable.glb")
PREVIEW = argv[1] if len(argv) > 1 else ""
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.wm.read_homefile(use_empty=True)   # not read_factory_settings: it uninstalls add-on packages (D-922)

_mats = {}


def _lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(hexcol, rough=0.7, metal=0.0, emit=0.0):
    key = (hexcol, rough, metal, emit)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("m_%s_%d" % (hexcol, len(_mats)))
    try:
        m.use_nodes = True
    except Exception:
        pass
    rgb = [_lin(int(hexcol[i:i + 2], 16) / 255.0) for i in (0, 2, 4)]
    b = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if b is None:
        m.node_tree.nodes.clear()
        b = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
        o = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
        m.node_tree.links.new(b.outputs[0], o.inputs[0])
    b.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0.0:
        b.inputs["Emission Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
        b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = (rgb[0], rgb[1], rgb[2], 1.0)
    _mats[key] = m
    return m


WALNUT = mat("6b4226", 0.6)
WALNUT_DARK = mat("4a2c18", 0.65)
PLATE = mat("1d1f25", 0.45, 0.3)
RUBBER = mat("15161a", 0.9)
ALU = mat("b7bcc4", 0.3, 0.9)
ALU_DARK = mat("70757e", 0.35, 0.85)
CHROME = mat("dfe3e8", 0.15, 1.0)
BLACK = mat("0d0e11", 0.5)
RED = mat("ff2a1a", 0.4, 0.0, 4.0)
ORANGE = mat("f0a020", 0.5)


def _obj(name, bm, material, parent=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = False   # flat shaded
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(material)
    if parent is not None:
        o.parent = parent
    return o


def box(name, size, at, material, parent=None, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=bevel, segments=1, affect='EDGES')
    bmesh.ops.translate(bm, vec=Vector(at), verts=bm.verts)
    return _obj(name, bm, material, parent)


def cyl(name, r, h, at, material, segs=16, parent=None, r2=None, axis='Z'):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r if r2 is None else r2, depth=h)
    if axis == 'X':
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'))
    elif axis == 'Y':
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'X'))
    bmesh.ops.translate(bm, vec=Vector(at), verts=bm.verts)
    return _obj(name, bm, material, parent)


def empty(name, at, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    e.location = Vector(at)
    if parent is not None:
        e.parent = parent
    return e


# --- the plinth ------------------------------------------------------------------
W, D, H = 4.8, 4.1, 0.42
root = empty("turntable", (0, 0, 0))
box("plinth", (W, D, H), (0, 0, H * 0.5 + 0.08), WALNUT, root, bevel=0.06)
box("plinth_band", (W + 0.02, D + 0.02, 0.06), (0, 0, 0.14), WALNUT_DARK, root)
TOP = H + 0.08
box("plate", (W - 0.22, D - 0.22, 0.04), (0, 0, TOP + 0.02), PLATE, root, bevel=0.015)
TOP += 0.04
for sx in (-1, 1):
    for sy in (-1, 1):
        cyl("foot", 0.2, 0.1, (sx * (W * 0.5 - 0.35), sy * (D * 0.5 - 0.35), 0.05), RUBBER, 10, root, r2=0.24)

# --- the platter ---------------------------------------------------------------
PC = Vector((-0.5, 0.22, 0.0))   # the platter's centre
cyl("platter_base", 1.45, 0.06, (PC.x, PC.y, TOP + 0.03), ALU_DARK, 40, root)
cyl("platter", 1.62, 0.1, (PC.x, PC.y, TOP + 0.11), ALU, 48, root)
cyl("mat", 1.56, 0.012, (PC.x, PC.y, TOP + 0.166), RUBBER, 48, root)
REC_Z = TOP + 0.172
cyl("spindle", 0.035, 0.16, (PC.x, PC.y, REC_Z + 0.05), CHROME, 8, root)
empty("record", (PC.x, PC.y, REC_Z), root)

# --- the tonearm ---------------------------------------------------------------
PV = Vector((1.72, 1.32, 0.0))   # its pivot
cyl("arm_base", 0.34, 0.1, (PV.x, PV.y, TOP + 0.05), ALU_DARK, 16, root)
cyl("arm_post", 0.12, 0.34, (PV.x, PV.y, TOP + 0.2), ALU, 12, root)
ARM_Z = TOP + 0.42
arm = empty("tonearm", (PV.x, PV.y, ARM_Z), root)
cyl("gimbal", 0.15, 0.16, (0, 0, 0), CHROME, 12, arm, axis='X')
# the arm itself: from the pivot towards the front (-Y), a slight bend at the head
L = 2.35
cyl("arm_tube", 0.035, L - 0.35, (0, -(L - 0.35) * 0.5, 0), CHROME, 8, arm, axis='Y')
cyl("counterweight", 0.13, 0.32, (0, 0.42, 0), ALU_DARK, 12, arm, axis='Y')
cyl("arm_stub", 0.035, 0.32, (0, 0.18, 0), CHROME, 8, arm, axis='Y')
head = empty("headshell_pivot", (0, -(L - 0.35), 0), arm)
head.rotation_euler = (0, 0, math.radians(-22))
box("headshell", (0.16, 0.42, 0.05), (0, -0.2, -0.01), BLACK, head)
box("cartridge", (0.12, 0.16, 0.08), (0, -0.28, -0.07), ORANGE, head)
box("finger_lift", (0.12, 0.03, 0.02), (0.1, -0.34, 0.01), CHROME, head)
empty("stylus", (0, -0.32, -0.12), head)
# the arm's rest, in front of the pivot
cyl("rest_post", 0.05, 0.3, (PV.x, PV.y - 2.0, TOP + 0.15), ALU, 8, root)
box("rest_cradle", (0.16, 0.08, 0.06), (PV.x, PV.y - 2.0, TOP + 0.31), RUBBER, root)

# --- controls ------------------------------------------------------------------
FY = -D * 0.5 + 0.38
box("start_button", (0.5, 0.26, 0.06), (-W * 0.5 + 0.55, FY, TOP + 0.03), ALU, root, bevel=0.01)
box("speed_33", (0.26, 0.2, 0.05), (-W * 0.5 + 1.05, FY, TOP + 0.025), ALU_DARK, root, bevel=0.01)
box("speed_45", (0.26, 0.2, 0.05), (-W * 0.5 + 1.38, FY, TOP + 0.025), ALU_DARK, root, bevel=0.01)
box("pitch_track", (0.12, 1.1, 0.02), (W * 0.5 - 0.35, -0.65, TOP + 0.01), BLACK, root)
box("pitch_knob", (0.24, 0.14, 0.09), (W * 0.5 - 0.35, -0.62, TOP + 0.045), ALU, root, bevel=0.01)
cyl("power_knob", 0.16, 0.12, (-W * 0.5 + 0.38, D * 0.5 - 0.38, TOP + 0.06), ALU, 12, root)
led = cyl("led", 0.05, 0.04, (-W * 0.5 + 0.72, D * 0.5 - 0.38, TOP + 0.02), RED, 8, root)
led.name = "led"

# --- export --------------------------------------------------------------------
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_apply=True, export_yup=True)
tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == 'MESH' for p in o.data.polygons)
print("turntable: %d tris -> %s" % (tris, OUT))

if PREVIEW:
    sc = bpy.context.scene
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.location = (0.0, -7.5, 7.0)
    cam.rotation_euler = (math.radians(48), 0, 0)
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
    sc.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(40), math.radians(15), math.radians(30))
    sun.data.energy = 3.5
    world = bpy.data.worlds.new("w")
    world.color = (0.08, 0.08, 0.1)
    sc.world = world
    sc.render.engine = 'BLENDER_EEVEE' if 'BLENDER_EEVEE' in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items] else 'BLENDER_EEVEE_NEXT'
    sc.render.resolution_x, sc.render.resolution_y = 1000, 800
    sc.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)
