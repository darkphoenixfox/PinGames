# Redline Zero: prepares the director's jet models for the game (D-572).
#   blender --background --python scripts/tools/prepare_shmup_jets.py -- <inbox folder> [names...]
# <inbox>/hero.glb   -> assets/models/shmup/hero.glb    (the player's jet, 1.35 long)
# <inbox>/bandit.glb -> assets/models/shmup/bandit.glb  (the basic enemy, 1.08 long)
# The game wants the nose towards Blender +Y (Godot -Z) and the top towards
# +Z, centred, with textures no larger than 1024. Each original says below
# which way its own nose and top point (as Blender imports it).
import os
import sys
import tempfile

import bpy
from mathutils import Matrix, Vector

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
INBOX = sys.argv[sys.argv.index("--") + 1]
# name, length in the game, nose, top, options:
#   "base": f   the origin is at the model's bottom, plus f of its height (a
#               hull's draught), not at its middle
#   "at": {axis: value}   the origin's place on an axis of the original (a
#               turret turns about its house, not about the middle of gun and house)
#   "tris": n   thin it to n triangles (default TRIS)
# (The director's second jets, 2026-11-28: nose +Z, top +Y. The first had nose -X, top +Z.)
JOBS = [("hero", 1.35, (0, 0, 1), (0, 1, 0), {}),
        ("bandit", 1.08, (0, 0, 1), (0, 1, 0), {}),
        ("red_bandit", 1.08, (0, 0, 1), (0, 1, 0), {}),   # the power-up flights (D-578)
        ("attack_heli", 1.7, (-1, 0, 0), (0, 0, 1), {}),  # the helicopters; its rotor is added by the game (D-581)
        ("small_gunboat", 2.6, (-1, 0, 0), (0, 0, 1), {"base": 0.12}),   # D-582; its turrets are added by the game
        ("turret", 1.0, (-1, 0, 0), (0, 0, 1), {"base": 0.0, "at": {0: 0.38}, "tris": 6000})]   # D-582
ONLY = sys.argv[sys.argv.index("--") + 2:]   # names to do; none = all
TEX = 1024
TRIS = 16000

for name, length, nose, top, opt in JOBS:
    if ONLY and name not in ONLY:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(INBOX, name + ".glb"))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    pts = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    mid = (lo + hi) * 0.5
    nose = Vector(nose)
    top = Vector(top)
    if "base" in opt:
        for i in range(3):
            if top[i] != 0:
                mid[i] = (lo[i] if top[i] > 0 else hi[i]) + top[i] * opt["base"] * (hi[i] - lo[i])
    for i, v in opt.get("at", {}).items():
        mid[i] = v
    k = length / abs((hi - lo).dot(nose))
    # Centre, turn it (its right, nose and top become X, Y and Z), scale.
    turn = Matrix((nose.cross(top), nose, top)).to_4x4()
    m = Matrix.Scale(k, 4) @ turn @ Matrix.Translation(-mid)
    for o in meshes:
        o.data.transform(m @ o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
        o.data.update()
        o.name = name
    # Too many triangles for a jet a hundred pixels long: thinned to TRIS.
    for o in meshes:
        o.data.calc_loop_triangles()
        n = len(o.data.loop_triangles)
        want = opt.get("tris", TRIS)
        if n > want * 1.25:
            mod = o.modifiers.new("thin", "DECIMATE")
            mod.ratio = want / n
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=mod.name)
            o.data.calc_loop_triangles()
            print("%s: %d -> %d triangles" % (name, n, len(o.data.loop_triangles)))
    # Textures: written out at the smaller size and loaded again as plain
    # files (scaled in place, the exporter left the colour texture out).
    for mat in bpy.data.materials:
        for node in (mat.node_tree.nodes if mat.use_nodes else []):
            if node.type != "TEX_IMAGE" or node.image is None:
                continue
            im = node.image
            space = im.colorspace_settings.name
            if im.size[0] > TEX:
                im.scale(TEX, TEX)
            tmp = os.path.join(tempfile.gettempdir(), "%s_%s.png" % (name, im.name))
            im.filepath_raw = tmp
            im.file_format = "PNG"
            im.save()
            node.image = bpy.data.images.load(tmp)
            node.image.colorspace_settings.name = space
    out = os.path.join(ROOT, "assets", "models", "shmup", name + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
        export_image_format="AUTO")   # PNG (Godot could not read the exporter's JPEG of the colour texture)
    print("%s -> %s (%d bytes)" % (name, out, os.path.getsize(out)))
