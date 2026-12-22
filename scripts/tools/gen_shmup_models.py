# Redline Zero's placeholder models (D-545): low-poly, flat-coloured, built
# from code so they can be regenerated and tuned without opening Blender.
# Run: blender -b --python scripts/tools/gen_shmup_models.py -- [out dir] [preview.png]
# Out dir defaults to assets/models/shmup. With a preview path, also renders
# a contact sheet of every model.
#
# Conventions: 1 unit = 1 playfield unit (the field is 9 wide). Models are
# built nose towards Blender +Y, which the glTF exporter turns into Godot -Z
# (up the screen). Moving parts are child nodes with their pivot at their
# origin: "turret", "turret_1"... (aimed by the game) and "rotor" (spun).
import bpy, bmesh, math, os, sys

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = argv[0] if len(argv) > 0 else os.path.join(ROOT, "assets", "models", "shmup")
PREVIEW = argv[1] if len(argv) > 1 else ""
os.makedirs(OUT, exist_ok=True)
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


class Model:
    """Parts grouped by node name; "" is the root mesh."""

    def __init__(self, name):
        self.name = name
        self.parts = {"": []}
        self.pivots = {}

    def node(self, node, pivot):
        self.parts[node] = []
        self.pivots[node] = pivot

    def add(self, geo, material, node="", at=(0, 0, 0), rz=0.0, mirror=False):
        verts, faces = geo
        c, s = math.cos(rz), math.sin(rz)
        out = []
        for (x, y, z) in verts:
            x, y = x * c - y * s, x * s + y * c
            out.append((x + at[0], y + at[1], z + at[2]))
        self.parts[node].append((out, faces, material))
        if mirror:
            self.parts[node].append(([(-x, y, z) for (x, y, z) in out], faces, material))

    def build(self):
        objs = []
        root = None
        for node, parts in self.parts.items():
            bm = bmesh.new()
            me = bpy.data.meshes.new(self.name + ("_" + node if node else ""))
            slots = []
            for verts, faces, material in parts:
                if material not in slots:
                    slots.append(material)
                    me.materials.append(material)
                vs = [bm.verts.new(v) for v in verts]
                for f in faces:
                    try:
                        face = bm.faces.new([vs[i] for i in f])
                        face.material_index = slots.index(material)
                    except ValueError:
                        pass
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(me)
            bm.free()
            ob = bpy.data.objects.new(node if node else self.name, me)
            bpy.context.scene.collection.objects.link(ob)
            if node:
                ob.location = self.pivots[node]
                ob.parent = root
            else:
                root = ob
            objs.append(ob)
        return objs


# --- geometry -----------------------------------------------------------------------
def prism(outline, z0, z1, top=1.0, shift=(0.0, 0.0)):
    """A plan-view outline [(x, y)...] extruded from z0 to z1; `top` scales the
    upper outline about its centre, `shift` slides it."""
    n = len(outline)
    cx = sum(p[0] for p in outline) / n
    cy = sum(p[1] for p in outline) / n
    verts = [(x, y, z0) for (x, y) in outline]
    verts += [(cx + (x - cx) * top + shift[0], cy + (y - cy) * top + shift[1], z1) for (x, y) in outline]
    faces = [tuple(range(n)), tuple(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    return verts, faces


def box(sx, sy, sz, top=1.0):
    return prism([(-sx / 2, -sy / 2), (sx / 2, -sy / 2), (sx / 2, sy / 2), (-sx / 2, sy / 2)], 0.0, sz, top)


def fin(outline_yz, thick):
    """A vertical plate: an outline in (y, z), `thick` wide in x."""
    v, f = prism(outline_yz, -thick / 2, thick / 2)
    return [(z, x, y) for (x, y, z) in v], f


def lathe(profile, segs=8, sx=1.0, sz=1.0, axis="y"):
    """Rings of radius r along an axis: profile [(pos, r)...]; r 0 closes an end."""
    verts, faces, rings = [], [], []
    for (p, r) in profile:
        if r <= 0.0:
            rings.append([len(verts)])
            verts.append((0.0, p, 0.0))
        else:
            ring = []
            for i in range(segs):
                a = math.tau * (i + 0.5) / segs
                ring.append(len(verts))
                verts.append((math.cos(a) * r * sx, p, math.sin(a) * r * sz))
            rings.append(ring)
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        if len(a) == 1 and len(b) == 1:
            continue
        for i in range(segs):
            j = (i + 1) % segs
            if len(a) == 1:
                faces.append((a[0], b[i], b[j]))
            elif len(b) == 1:
                faces.append((a[i], a[j], b[0]))
            else:
                faces.append((a[i], a[j], b[j], b[i]))
    for ring in (rings[0], rings[-1]):
        if len(ring) > 1:
            faces.append(tuple(ring))
    if axis == "z":
        verts = [(x, z, y) for (x, y, z) in verts]
    return verts, faces


def cyl(r, h, segs=10, r2=None):
    """Upright cylinder / cone from z 0 to h."""
    return lathe([(0.0, r), (h, r if r2 is None else r2)], segs, axis="z")


def gun(m, node, barrel_len, r, col, at=(0, 0, 0), dx=(0.0,)):
    """Barrels pointing +Y from a pivot."""
    for x in dx:
        m.add(lathe([(0.0, r), (barrel_len, r * 0.85)], 6), col, node, (at[0] + x, at[1], at[2]))


# --- palette -------------------------------------------------------------------------
NAVY, NAVY_D, WHITE = mat("2f66c4"), mat("1b3a78"), mat("e9eef5")
GLASS = mat("8fe6ff", 0.15, 0.2, 0.6)
GLASS_E = mat("ffb347", 0.2, 0.2, 0.5)
DARK, STEEL, STEEL_D = mat("2b2f36", 0.5, 0.4), mat("8a949e", 0.55, 0.3), mat("59626c", 0.6, 0.3)
YELLOW, RED, RED_D = mat("ffd23e"), mat("cf3a30"), mat("7d241f")
OLIVE, OLIVE_D = mat("6f7f3c"), mat("434f24")
GREEN, GREEN_D = mat("3f7a3a"), mat("275227")
TAN, TAN_D, SAND = mat("b99a5c"), mat("77603a"), mat("d9c48f")
DECK, DECK_D, WOOD = mat("444c56", 0.8), mat("30363e", 0.8), mat("8c6a44", 0.8)
ROCK, ROCK_D, CONCRETE = mat("7b7468", 0.9), mat("57524a", 0.9), mat("a5a39b", 0.85)
LEAF, LEAF_D, TRUNK = mat("3f9a45", 0.8), mat("2a6b33", 0.8), mat("6b4a2c", 0.9)
GLOW_R = mat("ff5a3a", 0.3, 0.0, 2.5)
GLOW_Y = mat("ffe27a", 0.3, 0.0, 2.5)

MODELS = []


def model(name):
    m = Model(name)
    MODELS.append(m)
    return m


# --- the player's jet: twin-tail delta, navy blue --------------------------------------
def jet(name, body, body_d, glass, trim, twin_tail=True, span=0.55, length=1.0):
    m = model(name)
    L = length
    m.add(lathe([(-0.6 * L, 0.08), (-0.45 * L, 0.115), (0.05 * L, 0.125), (0.4 * L, 0.095),
        (0.58 * L, 0.05), (0.68 * L, 0.0)], 8, 1.0, 0.75), body)
    m.add(lathe([(0.08 * L, 0.0), (0.16 * L, 0.062), (0.36 * L, 0.055), (0.47 * L, 0.0)], 6, 0.85, 1.0), glass,
        at=(0, 0, 0.075))
    wing = [(0.09, 0.3 * L), (span, -0.22 * L), (span, -0.36 * L), (0.09, -0.34 * L)]
    m.add(prism(wing, -0.035, 0.015, 0.92), body, mirror=True)
    m.add(prism([(span - 0.16, -0.08 * L), (span, -0.22 * L), (span, -0.36 * L), (span - 0.16, -0.355 * L)],
        0.016, 0.022), trim, mirror=True)
    tail = [(0.1, -0.38 * L), (0.32, -0.57 * L), (0.32, -0.66 * L), (0.1, -0.6 * L)]
    m.add(prism(tail, -0.02, 0.012, 0.9), body_d, mirror=True)
    fin_o = [(-0.62 * L, 0.04), (-0.34 * L, 0.04), (-0.5 * L, 0.3), (-0.64 * L, 0.3)]
    if twin_tail:
        m.add(fin(fin_o, 0.025), body_d, at=(0.13, 0, 0), mirror=True)
        for x in (-0.085, 0.085):
            m.add(lathe([(-0.66 * L, 0.05), (-0.56 * L, 0.062), (-0.3 * L, 0.06)], 8), DARK, at=(x, 0, -0.01))
            m.add(lathe([(-0.665 * L, 0.0), (-0.66 * L, 0.04)], 8), GLOW_Y, at=(x, 0, -0.01))
    else:
        m.add(fin(fin_o, 0.025), body_d)
        m.add(lathe([(-0.66 * L, 0.06), (-0.5 * L, 0.075)], 8), DARK)
        m.add(lathe([(-0.665 * L, 0.0), (-0.66 * L, 0.05)], 8), GLOW_R)
    m.add(lathe([(-0.12 * L, 0.018), (0.2 * L, 0.018), (0.26 * L, 0.0)], 5), trim, at=(span, 0, -0.01), mirror=True)
    return m


jet("player", NAVY, NAVY_D, GLASS, WHITE, True, 0.55, 1.0)
jet("fighter", OLIVE, OLIVE_D, GLASS_E, RED, False, 0.46, 0.8)

# --- helicopter ------------------------------------------------------------------------
m = model("heli")
m.add(lathe([(-0.2, 0.1), (-0.05, 0.19), (0.3, 0.2), (0.5, 0.12), (0.58, 0.0)], 8, 1.0, 0.9), GREEN)
m.add(lathe([(0.3, 0.17), (0.5, 0.105), (0.56, 0.0)], 8, 0.9, 0.8), GLASS_E, at=(0, 0.02, 0.04))
m.add(lathe([(-0.75, 0.035), (-0.2, 0.09)], 6), GREEN_D)
m.add(fin([(-0.82, 0.0), (-0.66, 0.0), (-0.72, 0.26), (-0.84, 0.26)], 0.03), GREEN_D)
m.add(box(0.5, 0.1, 0.03), GREEN_D, at=(0, -0.72, 0.0))
m.add(box(0.9, 0.14, 0.04), GREEN_D, at=(0, 0.12, -0.1))
for x in (-0.42, 0.42):
    m.add(lathe([(-0.12, 0.05), (0.2, 0.05), (0.26, 0.0)], 6), RED, at=(x, 0.1, -0.1))
m.add(cyl(0.05, 0.1, 6), DARK, at=(0, 0.12, 0.17))
m.node("rotor", (0, 0.12, 0.28))
for a in (0.0, math.pi / 2):
    m.add(box(1.5, 0.07, 0.012), DARK, "rotor", rz=a)
m.add(cyl(0.07, 0.03, 8), YELLOW, "rotor")

# --- bomber: four engines, heavy -------------------------------------------------------
m = model("bomber")
m.add(lathe([(-1.05, 0.06), (-0.8, 0.16), (0.5, 0.2), (0.85, 0.16), (1.0, 0.0)], 8, 1.0, 0.9), STEEL)
m.add(lathe([(0.62, 0.17), (0.86, 0.13), (0.96, 0.0)], 8, 0.85, 0.75), GLASS_E, at=(0, 0, 0.06))
m.add(prism([(0.15, 0.45), (1.35, 0.05), (1.35, -0.2), (0.15, -0.25)], -0.04, 0.03, 0.9), STEEL_D, mirror=True)
m.add(prism([(0.95, 0.19), (1.35, 0.05), (1.35, -0.2), (0.95, -0.21)], 0.031, 0.04), RED, mirror=True)
m.add(prism([(0.1, -0.72), (0.55, -0.92), (0.55, -1.05), (0.1, -1.0)], -0.02, 0.02), STEEL_D, mirror=True)
m.add(fin([(-1.08, 0.05), (-0.7, 0.05), (-0.9, 0.5), (-1.1, 0.5)], 0.035), RED)
for x in (0.45, 0.85):
    m.add(lathe([(-0.25, 0.07), (0.25, 0.09), (0.42, 0.08)], 8), DARK, at=(x, 0.1 - (x - 0.45) * 0.3, -0.03), mirror=True)
    m.add(cyl(0.17, 0.012, 10), GLASS, at=(x, 0.53 - (x - 0.45) * 0.3, -0.03), mirror=True)
m.node("turret", (0, 0.1, 0.19))
m.add(cyl(0.11, 0.07, 8, 0.08), DARK, "turret")
gun(m, "turret", 0.26, 0.018, DARK, (0, 0, 0.04), (-0.03, 0.03))

# --- tank ------------------------------------------------------------------------------
m = model("tank")
m.add(box(0.62, 1.0, 0.2, 0.86), TAN, at=(0, 0, 0.1))
m.add(box(0.2, 1.08, 0.2), DARK, at=(0.36, 0, 0), mirror=True)
m.add(box(0.5, 0.2, 0.05), TAN_D, at=(0, -0.42, 0.3))
m.node("turret", (0, -0.02, 0.3))
m.add(lathe([(0.0, 0.26), (0.16, 0.2)], 8, axis="z"), TAN_D, "turret")
m.add(box(0.12, 0.12, 0.04), RED, "turret", at=(0.06, -0.08, 0.16))
gun(m, "turret", 0.62, 0.04, DARK, (0, 0.15, 0.08))

# --- artillery: a gun in a sandbag ring ---------------------------------------------------
m = model("artillery")
m.add(lathe([(0.0, 0.52), (0.14, 0.5), (0.14, 0.38), (0.03, 0.38)], 10, axis="z"), SAND)
m.add(cyl(0.38, 0.03, 10), TAN_D)
m.node("turret", (0, 0, 0.05))
m.add(box(0.34, 0.4, 0.14, 0.8), OLIVE, "turret")
m.add(box(0.5, 0.06, 0.2, 0.9), OLIVE_D, "turret", at=(0, 0.12, 0.02))
gun(m, "turret", 0.75, 0.05, DARK, (0, 0.1, 0.14))
m.add(lathe([(0.82, 0.07), (0.9, 0.07)], 6), DARK, "turret", at=(0, 0, 0.14))


# --- ships -----------------------------------------------------------------------------
def hull(m, half_w, bow, stern, h, col, deck_col, waterline=RED_D):
    o = [(0.0, bow), (half_w * 0.75, bow - half_w * 1.6), (half_w, bow - half_w * 3.2), (half_w, stern + half_w * 0.6),
        (half_w * 0.7, stern), (-half_w * 0.7, stern), (-half_w, stern + half_w * 0.6), (-half_w, bow - half_w * 3.2),
        (-half_w * 0.75, bow - half_w * 1.6)]
    m.add(prism(o, 0.0, h * 0.25, 1.0), waterline)
    m.add(prism(o, h * 0.25, h, 1.0), col)
    m.add(prism(o, h, h + 0.02, 0.9), deck_col)


def naval_turret(m, node, pivot, size=1.0, guns=2):
    m.node(node, pivot)
    m.add(lathe([(0.0, 0.2 * size), (0.13 * size, 0.16 * size)], 8, axis="z"), STEEL_D, node)
    dx = (-0.06 * size, 0.06 * size) if guns == 2 else ((-0.09 * size, 0.0, 0.09 * size) if guns == 3 else (0.0,))
    gun(m, node, 0.45 * size, 0.028 * size, DARK, (0, 0.08 * size, 0.07 * size), dx)


m = model("gunboat")
hull(m, 0.42, 1.3, -1.3, 0.22, STEEL, WOOD)
m.add(box(0.5, 0.7, 0.2, 0.85), STEEL_D, at=(0, -0.25, 0.24))
m.add(box(0.36, 0.3, 0.14, 0.8), WHITE, at=(0, -0.15, 0.44))
m.add(cyl(0.09, 0.3, 8, 0.07), DARK, at=(0, -0.55, 0.44))
m.add(cyl(0.02, 0.4, 5), DARK, at=(0, -0.15, 0.58))
naval_turret(m, "turret", (0, 0.55, 0.24), 1.0, 2)
naval_turret(m, "turret_1", (0, -0.95, 0.24), 0.8, 1)

m = model("battleship")
hull(m, 1.25, 4.6, -4.4, 0.5, STEEL, WOOD)
m.add(box(1.5, 3.0, 0.35, 0.9), STEEL_D, at=(0, -0.4, 0.52))
m.add(box(1.0, 1.3, 0.4, 0.8), STEEL, at=(0, 0.2, 0.87))
m.add(box(0.6, 0.6, 0.5, 0.7), WHITE, at=(0, 0.3, 1.27))
m.add(cyl(0.05, 0.9, 6), DARK, at=(0, 0.3, 1.77))
m.add(box(0.9, 0.08, 0.05), DARK, at=(0, 0.3, 2.3))
for y in (-0.9, -1.6):
    m.add(cyl(0.3, 0.75, 10, 0.24), DARK, at=(0, y, 0.87))
    m.add(cyl(0.25, 0.04, 10), RED, at=(0, y, 1.62))
m.add(box(0.5, 0.7, 0.06), YELLOW, at=(0, -3.6, 0.53))
naval_turret(m, "turret", (0, 2.6, 0.52), 2.6, 3)
naval_turret(m, "turret_1", (0, 1.45, 0.87), 2.2, 3)
naval_turret(m, "turret_2", (0, -2.7, 0.52), 2.6, 3)
naval_turret(m, "turret_3", (0.85, -0.2, 0.52), 1.2, 2)
naval_turret(m, "turret_4", (-0.85, -0.2, 0.52), 1.2, 2)

# --- the carrier: the deck's landing line runs along x = 0 --------------------------------
m = model("carrier")
ho = [(0.0, 7.0), (1.1, 6.0), (1.7, 4.0), (1.7, -6.3), (1.3, -6.8), (-1.3, -6.8), (-1.7, -6.3), (-1.7, 4.0), (-1.1, 6.0)]
m.add(prism(ho, 0.0, 0.25), RED_D)
m.add(prism(ho, 0.25, 0.8), STEEL)
do = [(-1.75, -6.8), (1.75, -6.8), (1.9, -3.0), (1.9, 4.2), (1.2, 6.9), (-1.2, 6.9), (-1.9, 4.2), (-1.9, -3.0)]
m.add(prism(do, 0.8, 0.9), DECK)
m.add(box(0.12, 12.6, 0.012), WHITE, at=(0, 0, 0.9))
for x in (-1.25, 1.25):
    m.add(box(0.06, 12.0, 0.012), YELLOW, at=(x, -0.3, 0.9))
for y in range(-6, 7, 2):
    m.add(box(0.5, 0.1, 0.012), WHITE, at=(0, y + 0.5, 0.9))
m.add(box(2.2, 0.16, 0.012), WHITE, at=(0, -6.0, 0.9))
m.add(box(2.2, 0.16, 0.012), WHITE, at=(0, 5.6, 0.9))
m.add(box(0.55, 2.2, 0.7, 0.9), STEEL_D, at=(2.1, 0.6, 0.9))
m.add(box(0.5, 1.0, 0.4, 0.85), STEEL, at=(2.1, 0.8, 1.6))
m.add(box(0.36, 0.5, 0.25, 0.8), WHITE, at=(2.1, 0.9, 2.0))
m.add(cyl(0.035, 0.9, 6), DARK, at=(2.1, 0.9, 2.25))
m.add(box(0.5, 0.06, 0.2), DARK, at=(2.1, 0.9, 2.9))
m.add(cyl(0.16, 0.5, 8, 0.13), DARK, at=(2.1, -0.1, 1.6))
m.add(box(0.6, 2.6, 0.5), STEEL_D, at=(2.0, 0.6, 0.35))
for (x, y, r) in ((-1.35, 3.6, 0.3), (-1.3, 2.6, -0.2), (1.35, -4.6, 0.4)):   # parked jets
    m.add(prism([(0.0, 0.3), (0.22, -0.12), (0.22, -0.2), (0.08, -0.2), (0.1, -0.3), (-0.1, -0.3), (-0.08, -0.2),
        (-0.22, -0.2), (-0.22, -0.12)], 0.92, 0.99), NAVY_D, at=(x, y, 0), rz=r)

# --- the landing strip (D-552): the runway's centre line runs along x = 0 ------------------
m = model("airstrip")
m.add(box(4.6, 31.0, 0.04), TAN_D, at=(0, 0, 0))
m.add(box(3.7, 30.4, 0.07), DECK, at=(0, 0, 0))
for x in (-1.65, 1.65):
    m.add(box(0.07, 29.6, 0.012), WHITE, at=(x, 0, 0.07))
for y in range(-12, 13, 2):
    m.add(box(0.14, 1.0, 0.012), WHITE, at=(0, y, 0.07))
m.add(box(2.4, 0.16, 0.012), YELLOW, at=(0, -0.9, 0.07))
for y in (-14.0, 14.0):
    for x in (-1.25, -0.85, -0.45, 0.45, 0.85, 1.25):
        m.add(box(0.2, 1.5, 0.012), WHITE, at=(x, y, 0.07))
m.add(box(3.0, 7.0, 0.05), DECK, at=(3.9, -3.0, 0))
m.add(box(0.8, 0.8, 1.3, 0.85), STEEL, at=(3.2, 2.2, 0))
m.add(box(1.0, 1.0, 0.3, 0.9), GLASS, at=(3.2, 2.2, 1.3))
m.add(box(1.1, 1.1, 0.06), STEEL_D, at=(3.2, 2.2, 1.6))
m.add(box(2.0, 2.6, 0.75, 0.85), STEEL_D, at=(4.2, -4.6, 0))
m.add(box(2.0, 2.6, 0.75, 0.85), STEEL_D, at=(4.2, -1.4, 0))
for (x, y, r) in ((2.9, -5.2, 1.4), (2.9, -3.9, 1.5), (2.9, -0.8, 1.7)):   # parked jets
    m.add(prism([(0.0, 0.3), (0.22, -0.12), (0.22, -0.2), (0.08, -0.2), (0.1, -0.3), (-0.1, -0.3), (-0.08, -0.2),
        (-0.22, -0.2), (-0.22, -0.12)], 0.06, 0.13), NAVY_D, at=(x, y, 0), rz=r)

# --- bosses ------------------------------------------------------------------------------
m = model("fortress")   # stage 2: a land crawler
m.add(box(3.6, 4.0, 0.5, 0.9), TAN, at=(0, 0, 0.25))
for x in (1.65, 2.05):
    m.add(box(0.3, 4.4, 0.45), DARK, at=(x, 0, 0), mirror=True)
m.add(box(2.4, 2.4, 0.4, 0.85), TAN_D, at=(0, -0.2, 0.75))
m.add(box(1.2, 1.0, 0.35, 0.8), OLIVE, at=(0, -0.9, 1.15))
m.add(cyl(0.2, 0.5, 8), DARK, at=(0.7, -1.5, 0.75), mirror=True)
m.add(cyl(0.3, 0.06, 10), GLOW_R, at=(0, -0.9, 1.5))
m.add(prism([(-1.8, 2.0), (1.8, 2.0), (1.5, 2.5), (-1.5, 2.5)], 0.25, 0.6, 0.9), OLIVE_D)
naval_turret(m, "turret", (0, 0.75, 0.75), 3.4, 2)
naval_turret(m, "turret_1", (1.3, 1.55, 0.75), 1.6, 2)
naval_turret(m, "turret_2", (-1.3, 1.55, 0.75), 1.6, 2)
naval_turret(m, "turret_3", (1.35, -1.2, 0.75), 1.4, 1)
naval_turret(m, "turret_4", (-1.35, -1.2, 0.75), 1.4, 1)

m = model("flying_wing")   # stage 3: a giant flying wing
wo = [(0.0, 1.3), (0.5, 1.0), (3.3, -0.5), (3.3, -1.0), (1.6, -0.7), (0.8, -1.2), (0.0, -0.9)]
m.add(prism(wo, -0.12, 0.1, 0.9), DARK, mirror=True)
m.add(prism([(0.0, 1.1), (0.4, 0.85), (0.9, -0.6), (0.0, -0.7)], 0.1, 0.3, 0.7), STEEL_D, mirror=True)
m.add(lathe([(0.5, 0.0), (0.62, 0.2), (0.95, 0.16), (1.15, 0.0)], 8, 1.0, 0.7), GLASS_E, at=(0, 0, 0.22))
m.add(prism([(2.5, -0.1), (3.3, -0.5), (3.3, -1.0), (2.5, -0.85)], 0.101, 0.115), RED, mirror=True)
for x in (0.7, 1.4, 2.1):
    m.add(lathe([(-0.5, 0.11), (0.35, 0.15), (0.5, 0.13)], 8), STEEL_D, at=(x, -0.3 - x * 0.2, 0.08), mirror=True)
    m.add(lathe([(-0.52, 0.0), (-0.5, 0.09)], 8), GLOW_R, at=(x, -0.3 - x * 0.2, 0.08), mirror=True)
naval_turret(m, "turret", (0, 0.1, 0.3), 1.8, 2)
naval_turret(m, "turret_1", (1.9, -0.35, 0.1), 1.3, 2)
naval_turret(m, "turret_2", (-1.9, -0.35, 0.1), 1.3, 2)

# --- scenery ------------------------------------------------------------------------------
def palm_at(m, x, y, z, h=0.9, lean=0.12):
    m.add(lathe([(0.0, 0.05), (h, 0.035)], 5, axis="z"), TRUNK, at=(x, y, z))
    for k in range(6):
        a = math.tau * k / 6
        leaf = prism([(0.0, -0.07), (0.5, -0.05), (0.62, 0.0), (0.5, 0.05), (0.0, 0.07)], 0.0, 0.02, 1.0, (0.0, 0.0))
        v = [(px, py, pz - px * 0.35) for (px, py, pz) in leaf[0]]
        m.add((v, leaf[1]), LEAF if k % 2 else LEAF_D, at=(x, y, z + h), rz=a)


m = model("palm")
palm_at(m, 0, 0, 0)

m = model("island")
io = [(0.0, 1.5), (1.0, 1.2), (1.7, 0.3), (1.4, -0.8), (0.5, -1.4), (-0.7, -1.2), (-1.6, -0.5), (-1.5, 0.6), (-0.8, 1.3)]
m.add(prism(io, -0.05, 0.08, 0.86), SAND)
m.add(prism([(x * 0.74, y * 0.74) for (x, y) in io], 0.08, 0.3, 0.7), LEAF_D)
m.add(prism([(x * 0.4 + 0.1, y * 0.4) for (x, y) in io], 0.3, 0.55, 0.5), ROCK)
for (x, y) in ((0.9, 0.5), (-0.9, 0.2), (0.2, -0.8), (-0.4, 0.9), (0.9, -0.4)):
    palm_at(m, x, y, 0.2, 0.7)

m = model("rock")
m.add(prism([(0.0, 0.5), (0.45, 0.25), (0.5, -0.2), (0.1, -0.5), (-0.4, -0.35), (-0.5, 0.15)], 0.0, 0.45, 0.55, (0.05, 0.05)), ROCK)
m.add(prism([(0.5, 0.1), (0.8, -0.1), (0.7, -0.5), (0.3, -0.45)], 0.0, 0.22, 0.6), ROCK_D)

m = model("bunker")
m.add(box(1.2, 0.9, 0.4, 0.88), CONCRETE)
m.add(box(0.7, 0.5, 0.12, 0.85), ROCK_D, at=(0, 0, 0.4))
m.add(box(0.5, 0.05, 0.1), DARK, at=(0, 0.44, 0.2))

m = model("hangar")
ar = [(-0.8, 0.0), (-0.7, 0.4), (-0.35, 0.62), (0.35, 0.62), (0.7, 0.4), (0.8, 0.0)]
v, f = prism(ar, -0.9, 0.9)
m.add(([(x, z, y) for (x, y, z) in v], f), STEEL_D)
m.add(box(1.0, 0.04, 0.45), DARK, at=(0, 0.9, 0.0))
m.add(box(0.5, 0.5, 0.25), CONCRETE, at=(1.15, -0.4, 0.0))

m = model("tree")
m.add(lathe([(0.0, 0.07), (0.3, 0.06)], 5, axis="z"), TRUNK)
m.add(lathe([(0.25, 0.42), (0.7, 0.3), (1.0, 0.0)], 7, axis="z"), LEAF_D)
m.add(lathe([(0.6, 0.3), (1.25, 0.0)], 7, axis="z"), LEAF)

m = model("cactus")
m.add(lathe([(0.0, 0.09), (0.75, 0.08), (0.85, 0.0)], 6, axis="z"), GREEN)
m.add(lathe([(0.0, 0.055), (0.3, 0.05), (0.36, 0.0)], 5, axis="z"), GREEN, at=(0.2, 0, 0.35))
m.add(box(0.2, 0.08, 0.08), GREEN, at=(0.1, 0, 0.3))
m.add(lathe([(0.0, 0.05), (0.22, 0.045), (0.28, 0.0)], 5, axis="z"), GREEN_D, at=(-0.2, 0, 0.45))
m.add(box(0.2, 0.08, 0.08), GREEN_D, at=(-0.1, 0, 0.4))

# --- pick-ups: a medal, and the capsule the letters sit on ----------------------------------
m = model("medal")
m.add(lathe([(-0.03, 0.22), (0.03, 0.22)], 12, axis="z"), mat("ffc93a", 0.25, 0.9))
st = []
for k in range(10):
    r = 0.17 if k % 2 == 0 else 0.07
    st.append((math.sin(math.tau * k / 10) * r, math.cos(math.tau * k / 10) * r))
m.add(prism(st, 0.03, 0.05), mat("fff3b0", 0.2, 0.9, 0.6))

m = model("capsule")
m.add(lathe([(-0.06, 0.26), (0.0, 0.33), (0.06, 0.26)], 8, axis="z"), mat("e9eef5", 0.3, 0.6))


# --- export ---------------------------------------------------------------------------------
print("Redline Zero models -> %s" % OUT)
built = []
for m in MODELS:
    objs = m.build()
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, m.name + ".glb"), export_format='GLB',
        use_selection=True, export_apply=True, export_yup=True)
    tris = sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons)
    bb = [o.matrix_world @ __import__("mathutils").Vector(c) for o in objs for c in o.bound_box]
    print("  %-12s %5d tris  %.2f x %.2f x %.2f" % (m.name, tris, max(v.x for v in bb) - min(v.x for v in bb),
        max(v.y for v in bb) - min(v.y for v in bb), max(v.z for v in bb) - min(v.z for v in bb)))
    built.append((m.name, objs, bb))

if PREVIEW:
    import mathutils
    sc = bpy.context.scene
    x = 0.0
    for name, objs, bb in built:
        w = max(v.x for v in bb) - min(v.x for v in bb)
        objs[0].location.x = x + w / 2
        objs[0].location.y = -(max(v.y for v in bb) + min(v.y for v in bb)) / 2
        x += w + 0.5
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]
    sc.render.engine = 'BLENDER_WORKBENCH' if 'BLENDER_WORKBENCH' in engines else engines[0]
    try:
        sc.display.shading.light = 'STUDIO'
        sc.display.shading.color_type = 'MATERIAL'
        sc.display.shading.show_shadows = True
    except Exception:
        pass
    sc.render.resolution_x = 3600
    sc.render.resolution_y = 1500
    sc.view_settings.view_transform = 'Standard'
    cd = bpy.data.cameras.new("c")
    cd.type = 'ORTHO'
    cd.ortho_scale = x + 0.5
    cam = bpy.data.objects.new("c", cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.location = (x / 2, -12.0, 22.0)
    cam.rotation_euler = (math.radians(28), 0, 0)
    sc.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)
