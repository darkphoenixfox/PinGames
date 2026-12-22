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
#   "out": name  the file it is written as (the placeholder of its own name stays)
#   "gen": True  it is one of ours (D-649: made with comfy_hunyuan3d.py), read from
#               assets/source/shmup/gen/ and not from the director's inbox
#   "height": h  its size is given by its height (along its top), not its length
#   "tex": n     its textures' size (default TEX)
#   "tone": f    its colour texture is made darker (f < 1) or lighter
#   "sat": f     its colours are made greyer (f < 1)
#   "hue": deg   its colour texture's hues are turned round the colour wheel
# (The director's second jets, 2026-11-28: nose +Z, top +Y. The first had nose -X, top +Z.)
JOBS = [("hero", 1.35, (0, 0, 1), (0, 1, 0), {}),
        ("bandit", 1.08, (0, 0, 1), (0, 1, 0), {}),
        ("red_bandit", 1.08, (0, 0, 1), (0, 1, 0), {}),   # the power-up flights (D-578)
        ("bandit2", 1.08, (-1, 0, 0), (0, 0, 1), {}),   # D-619: the fast ones (the dive-ins and the side flights)
        ("bomb", 0.9, (0, 0, 1), (0, -1, 0), {"out": "energy_bomb"}),   # D-619: the bomb (pick-up and dropped): lens forward, its face up
        # D-622: the weapon and shield pick-ups: spheres, their face (core and letter) up, the letter forward.
        ("powerup", 0.85, (0, 0, 1), (0, -1, 0), {}),
        ("shieldup", 0.85, (0, 0, 1), (0, -1, 0), {}),
        ("missile_pickup", 0.9, (0, 0, 1), (0, -1, 0), {}),   # D-623: the homing missiles' pick-up: its window up
        ("toy", 1.0, (-1, 0, 0), (0, 0, 1), {"out": "toy_jet"}),   # D-629: the 1UP pick-up
        # D-668: the wingmen's pick-up (the director's, from Hyper3D): a canister with a drone in it, its window up.
        # D-715: the plain capsule the canister pick-ups (H, K, B) now are: its emblem up.
        ("capsule", 0.9, (0, 0, 1), (0, -1, 0), {"out": "item_capsule", "tex": 1024}),
        ("drone_pickup", 0.9, (0, 0, 1), (0, -1, 0), {"file": "base_basic_pbr"}),
        # D-628: the stage 2 airfield, 24 long (D-629; 28 at first). Its runway runs along X (y = -0.11); +X is forward,
        # so the hangars (+Y) are on the left. Origin: on the runway's centre line where the jet
        # stands (x = -0.38, abreast of the first hangar), just under the tarmac.
        ("airfield", 24.0, (1, 0, 0), (0, 0, 1), {"base": 0.10, "at": {0: -0.38, 1: -0.11}}),
        # D-649: the director's island (palm, rocks, surf), 3.4 across like its placeholder, standing on its bottom.
        ("island", 3.4, (1, 0, 0), (0, 0, 1), {"out": "isle", "base": 0.0}),
        # D-649: the director's tank hull (front -X: its engine grilles are at +X; top +Z); the game puts the turret on its ring.
        ("tank", 1.15, (-1, 0, 0), (0, 0, 1), {"out": "tank_hull", "base": 0.0}),
        # D-651: scenery made from the racing game's sprites (comfy_hunyuan3d.py); they stand on their foot.
        # (Few triangles each: a forest has two hundred of them on screen.)
        # D-835: but the buildings keep 12,000 (ruins 8,000): thinned to 2,000 to
        # 5,000 the decimation tore their textures (the hangar's roof in strips).
        ("palm", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "palm_tree", "height": 1.5, "base": 0.0, "tex": 512, "tris": 3000}),
        ("tree", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "tree_oak", "height": 1.6, "base": 0.0, "tex": 512, "tris": 2500, "tone": 0.82}),
        ("pine", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "pine_tree", "height": 2.0, "base": 0.0, "tex": 512, "tris": 2000}),
        ("cactus", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "cactus_tall", "height": 1.0, "base": 0.0, "tex": 256, "tris": 1200, "tone": 0.9}),
        # D-651: the raider (D-650), from the director's picture: nose +Z, top -Y.
        ("raider", 2.9, (0, 0, 1), (0, -1, 0), {"gen": True, "out": "raider_jet", "tris": 10000}),
        # D-651: the anti-aircraft gun, from the director's picture: barrels -X. The whole of it turns
        # (its mesh is named turret...), about its ring; it stands on its foot.
        ("artillery", 1.25, (-1, 0, 0), (0, 0, 1), {"gen": True, "out": "turret_aa", "base": 0.0, "at": {0: 0.45}, "tris": 8000}),
        # D-651: the director's quadcopter (front -Y, where its camera hangs): red for our sidekicks,
        # the same with its reds turned to blue for the kamikaze drones. Lightened: it came out near black.
        # (D-670: after remaking these two, run cut_drone_blades.py: the game draws the blades turning.)
        ("drone", 0.62, (0, -1, 0), (0, 0, 1), {"gen": True, "out": "drone_red", "tone": 1.7, "tex": 512, "tris": 6000}),
        ("drone", 0.62, (0, -1, 0), (0, 0, 1), {"gen": True, "out": "drone_blue", "tone": 1.7, "hue": 240, "tex": 512, "tris": 6000}),
        # D-651: the stage 3 boss, from the director's picture (nose +Z, top -Y): 6.4 across; its turrets are added by the game.
        ("flying_wing", 3.1, (0, 0, 1), (0, -1, 0), {"gen": True, "out": "wing_boss"}),
        # D-672: the stage 6 boss, the director's hovercraft (long axis X, top +Z): 5.5 long (D-673: 4.4 at first), on its skirts;
        # the game puts a turret in each of its five rings.
        ("hovertank", 5.5, (1, 0, 0), (0, 0, 1), {"out": "hovertank_boss", "base": 0.0, "tris": 24000}),
        ("heliboss", 5.0, (-1, 0, 0), (0, 0, 1), {"out": "heli_boss", "tris": 14000}),  # D-731: the gunship; its rotor is drawn by the game
        # D-697: the stage 2 boss, the director's desert tank (tracks along Y; top +Z), 3.8 long and 4.4 across;
        # the game puts a turret in each of its five rings. Its main turret (tubes at -Y) turns about its middle.
        # D-712: its tracks run along X: that is the way it drives (it was turned a quarter round, and drove sideways).
        ("desert_tank", 4.08, (-1, 0, 0), (0, 0, 1), {"out": "desert_tank_boss", "base": 0.0, "tris": 16000}),
        # D-704: the city's boss: a tracked base (its radar is aft, at +X) and the robot that stands in its ring.
        ("tank_base_1", 3.8, (-1, 0, 0), (0, 0, 1), {"out": "mecha_base", "base": 0.0, "tris": 14000}),
        ("mecha_top", 2.1, (0, -1, 0), (0, 0, 1), {"base": 0.0, "tris": 12000}),
        # D-698: the rocket its pods fire (nose -X, top +Z).
        ("rocket", 0.85, (-1, 0, 0), (0, 0, 1), {"out": "boss_rocket", "tris": 1500, "tex": 512}),
        ("desert_turret", 1.8, (0, -1, 0), (0, 0, 1), {"base": 0.0, "tris": 9000}),
        # D-651: the stage 2 boss, a fortress (Qwen-Image picture): 4.2 square, its turrets added by the game.
        ("fortress", 4.2, (0, -1, 0), (0, 0, 1), {"gen": True, "base": 0.0, "out": "fortress_boss", "tone": 1.7}),
        ("rock", 1.3, (0, 1, 0), (0, 0, 1), {"gen": True, "base": 0.0, "out": "rocks", "sat": 0.4, "tone": 0.75, "tex": 512, "tris": 1200}),
        # D-651, D-652: scenery from Qwen-Image pictures (the snowy pine from the racing game's sprite).
        ("bunker", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "bunker_post", "height": 0.75, "base": 0.0, "tex": 512, "tris": 12000}),
        ("hangar", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "hangar_shed", "height": 1.1, "base": 0.0, "tex": 512, "tris": 12000}),
        ("ruin_a", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "ruin_block", "height": 2.6, "base": 0.02, "tex": 512, "tris": 8000, "sat": 0.45}),
        ("ruin_b", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "ruin_tower", "height": 3.0, "base": 0.03, "tex": 512, "tris": 8000, "sat": 0.6}),
        ("ruin_c", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "ruin_wrecks", "height": 0.6, "base": 0.08, "tex": 512, "tris": 8000, "sat": 0.7}),
        ("snow_rock", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "snow_crag", "height": 1.4, "base": 0.0, "tex": 512, "tris": 3000}),
        ("cabin", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "snow_cabin", "height": 1.3, "base": 0.0, "tex": 512, "tris": 12000}),
        ("snow_pine", 0.0, (1, 0, 0), (0, 0, 1), {"gen": True, "out": "snow_pine", "height": 2.0, "base": 0.0, "tex": 512, "tris": 2500}),
        ("attack_heli", 1.7, (-1, 0, 0), (0, 0, 1), {}),  # the helicopters; its rotor is added by the game (D-581)
        ("small_gunboat", 2.6, (-1, 0, 0), (0, 0, 1), {"base": 0.12}),   # D-582; its turrets are added by the game
        ("bomber", 2.1, (0, 0, -1), (0, 1, 0), {"out": "heavy_bomber"}),   # D-608: the slow, big aircraft (D-627: its nose is at -Z)
        # D-610: the hero's carrier, 13.8 long: bow -X, top +Z. Its origin is the foot of the
        # starboard catapult (D-612; where the jet stands to take off), 1.0 under the deck (the waterline).
        ("carrier", 13.8, (-1, 0, 0), (0, 0, 1), {"out": "hero_carrier", "base": 0.148, "at": {0: -0.25, 1: 0.14}}),
        # D-613: the stage 1 boss (bow -X, top +Z), 9.0 long like its placeholder; its turrets are added by the game.
        ("boss1", 9.0, (-1, 0, 0), (0, 0, 1), {"out": "battleship_boss", "base": 0.125}),
        ("tri_turret", 1.0, (-1, 0, 0), (0, 0, 1), {"base": 0.0, "at": {0: 0.45}, "tris": 6000}),   # D-613: three barrels
        ("turret", 1.0, (-1, 0, 0), (0, 0, 1), {"base": 0.0, "at": {0: 0.38}, "tris": 6000})]   # D-582
ONLY = sys.argv[sys.argv.index("--") + 2:]   # names to do; none = all
TEX = 1024
TRIS = 16000

for name, length, nose, top, opt in JOBS:
    if ONLY and name not in ONLY and opt.get("out", name) not in ONLY:
        continue
    bpy.ops.wm.read_homefile(use_empty=True)   # not read_factory_settings: it uninstalls add-on packages (D-922)
    folder = os.path.join(ROOT, "assets", "source", "shmup", "gen") if opt.get("gen") else INBOX
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder, opt.get("file", name) + ".glb"))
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
    if "height" in opt:
        k = opt["height"] / abs((hi - lo).dot(top))
    # Centre, turn it (its right, nose and top become X, Y and Z), scale.
    turn = Matrix((nose.cross(top), nose, top)).to_4x4()
    m = Matrix.Scale(k, 4) @ turn @ Matrix.Translation(-mid)
    for o in meshes:
        o.data.transform(m @ o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
        o.data.update()
        o.name = opt.get("out", name)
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
            if im.size[0] > opt.get("tex", TEX):
                im.scale(opt.get("tex", TEX), opt.get("tex", TEX))
            if space == "sRGB" and ("tone" in opt or "hue" in opt or "sat" in opt):
                import math
                import numpy as np
                px = np.array(im.pixels[:], dtype=np.float32).reshape(-1, 4)
                rgb = px[:, :3]
                if "hue" in opt:   # turned about the grey axis
                    a = math.radians(opt["hue"])
                    c, sn = math.cos(a), math.sin(a)
                    t = (1.0 - c) / 3.0
                    q = math.sqrt(1.0 / 3.0) * sn
                    m = np.array([[c + t, t - q, t + q], [t + q, c + t, t - q], [t - q, t + q, c + t]], dtype=np.float32)
                    rgb = rgb @ m.T
                if "sat" in opt:   # towards its own grey
                    grey = rgb.mean(axis=1, keepdims=True)
                    rgb = grey + (rgb - grey) * opt["sat"]
                px[:, :3] = np.clip(rgb * opt.get("tone", 1.0), 0.0, 1.0)
                im.pixels.foreach_set(px.ravel())
            tmp = os.path.join(tempfile.gettempdir(), "%s_%s.png" % (opt.get("out", name), im.name))
            im.filepath_raw = tmp
            im.file_format = "PNG"
            im.save()
            node.image = bpy.data.images.load(tmp)
            node.image.colorspace_settings.name = space
    out = os.path.join(ROOT, "assets", "models", "shmup", opt.get("out", name) + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
        export_image_format="AUTO")   # PNG (Godot could not read the exporter's JPEG of the colour texture)
    print("%s -> %s (%d bytes)" % (name, out, os.path.getsize(out)))
