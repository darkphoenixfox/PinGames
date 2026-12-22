# Redline Zero (D-670): takes the still propeller blades off the quadcopter
# models, so the game can draw turning ones (rotor.gdshader) in their place.
#   blender --background --python scripts/tools/cut_drone_blades.py
# Run it after prepare_shmup_jets.py has written drone_red.glb / drone_blue.glb
# (it works on those files in place). Round each hub, everything between the
# motor and the blade tips goes, but for the arm that holds the motor (the
# faces lying towards the body).
import math
import os

import bmesh
import bpy

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
# The hubs, as Blender imports the prepared model (x across, y forward), and the body's middle.
HUBS = [(-0.248, 0.146), (0.248, 0.146), (-0.226, -0.204), (0.226, -0.204)]
BODY = (0.0, -0.03)
MOTOR_R = 0.04    # kept: the motor itself
TIP_R = 0.23      # the blades end inside this
BODY_HALF = 0.125 # the body's half width
BODY_Y = (-0.17, 0.15)   # and where it begins and ends
LOOSE = 30        # faces: a loose piece smaller than this is a scrap of blade
ARM_HALF = math.radians(30.0)   # kept: this far either side of the line to the body

for name in ["drone_red", "drone_blue"]:
    path = os.path.join(ROOT, "assets", "models", "shmup", name + ".glb")
    bpy.ops.wm.read_homefile(use_empty=True)   # not read_factory_settings: it uninstalls add-on packages (D-922)
    bpy.ops.import_scene.gltf(filepath=path)
    cut = 0
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        doomed = []
        bits = []
        for f in bm.faces:
            c = o.matrix_world @ f.calc_center_median()
            if abs(c.x) < BODY_HALF and BODY_Y[0] < c.y < BODY_Y[1]:   # the body itself is never touched
                continue
            for hx, hy in HUBS:
                dx, dy = c.x - hx, c.y - hy
                r = math.hypot(dx, dy)
                if r < MOTOR_R or r > TIP_R:
                    continue
                arm = math.atan2(BODY[1] - hy, BODY[0] - hx)
                off = abs((math.atan2(dy, dx) - arm + math.pi) % math.tau - math.pi)
                if off > ARM_HALF:
                    doomed.append(f)
                break
        cut += len(doomed)
        bmesh.ops.delete(bm, geom=doomed, context="FACES")
        # What is left of a blade inside the body's width hangs in the air: small loose pieces go too.
        # (The model's faces do not share corners: they are joined first, or every face is a piece.)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bm.faces.ensure_lookup_table()
        seen = set()
        for f in list(bm.faces):
            if f in seen:
                continue
            island = [f]
            seen.add(f)
            i = 0
            while i < len(island):
                for e in island[i].edges:
                    for g in e.link_faces:
                        if g not in seen:
                            seen.add(g)
                            island.append(g)
                i += 1
            if len(island) < LOOSE:
                bits.extend(island)
        cut += len(bits)
        bmesh.ops.delete(bm, geom=bits, context="FACES")
        bits = []
        bm.to_mesh(o.data)
        bm.free()
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True,
        export_image_format="AUTO")
    print("%s: %d faces cut" % (name, cut))
