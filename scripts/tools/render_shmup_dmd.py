"""Redline Zero (D-653): the DMD's dot sprites, rendered from the game's own models.

    blender --background --python scripts/tools/render_shmup_dmd.py
    python scripts/tools/render_shmup_dmd.py --dots

The first (Blender) renders each model big, from the side, the top or the
front, to a temporary folder; the second (plain Python, PIL) reduces each to
its few dots: assets/textures/shmup/dmd/<name>.png. A dot is on or off (no
half-lit edges), and dark paint is lifted so a grey jet shows on a black DMD.
"""
import os
import sys
import tempfile

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
TMP = os.path.join(tempfile.gettempdir(), "shmup_dmd")
OUT = os.path.join(ROOT, "assets", "textures", "shmup", "dmd")
BIG = 16   # rendered pixels per dot

# name: (model, view, most dots wide, most dots high[, lift])
#   view "side": nose to the right; "top": nose up; "front": seen head-on.
SPRITES = {
    "hero": ("hero", "side", 30, 12),
    "hero_top": ("hero", "top", 15, 19),
    "bandit": ("bandit", "side", 22, 9),
    "bandit_top": ("bandit", "top", 11, 14),
    "heli": ("attack_heli", "side", 24, 10),
    "bomber": ("heavy_bomber", "side", 36, 12),
    "bomber_top": ("heavy_bomber", "top", 25, 22),
    "drone": ("drone_blue", "front", 15, 7),
    "drone_red": ("drone_red", "front", 15, 7),
    "raider": ("raider_jet", "top", 17, 26),
    "raider_side": ("raider_jet", "side", 38, 9),
    "tank": ("tank_hull", "side", 18, 8),
    "gun": ("turret_aa", "side", 20, 9),
    "turret": ("turret", "side", 12, 7),
    "gunboat": ("small_gunboat", "side", 34, 10),
    "battleship": ("battleship_boss", "side", 96, 24),
    "fortress": ("fortress_boss", "side", 46, 27),
    # D-718: the newer bosses. A model may be several: (model, where it stands on the first: right, up, forward).
    "desert_tank": ([("desert_tank_boss", (0, 0, 0)), ("desert_turret", (0, 1.05, 0))], "side", 46, 27),
    "mecha_tank": ([("mecha_base", (0, 0, 0)), ("mecha_top", (0, 1.1, 0))], "side", 46, 27),
    "hovertank": ("hovertank_boss", "side", 46, 27),
    "heli_boss": ("heli_boss", "side", 64, 14),   # D-731
    "wing": ("wing_boss", "top", 70, 26),
    "wing_front": ("wing_boss", "front", 86, 12),
    "citadel": ("citadel", "side", 70, 24),   # D-775
    "lance": ("lance", "side", 30, 10),
    "lance_top": ("lance", "top", 15, 19),
    "interceptor": ("interceptor", "side", 22, 8),
    "carrier": ("hero_carrier", "side", 124, 22),
    "bomb": ("energy_bomb", "side", 11, 11),
    "palm": ("palm_tree", "side", 12, 14),
    "pine": ("pine_tree", "side", 9, 16),
    "ruin": ("ruin_tower", "side", 18, 24),
    "crag": ("snow_crag", "side", 26, 14),
}


# --only=a,b: just those sprites (both steps).
ONLY = [a.split("=", 1)[1].split(",") for a in sys.argv if a.startswith("--only=")]
ONLY = ONLY[0] if ONLY else []


def render():
    import bpy
    from mathutils import Matrix, Vector
    os.makedirs(TMP, exist_ok=True)
    for name, spec in SPRITES.items():
        if ONLY and name not in ONLY:
            continue
        model, view, w, h = spec[:4]
        bpy.ops.wm.read_homefile(use_empty=True)   # not read_factory_settings: it uninstalls add-on packages (D-922)
        for part, at in ([(model, (0, 0, 0))] if isinstance(model, str) else model):
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "models", "shmup", part + ".glb"))
            for o in set(bpy.data.objects) - before:
                if o.parent is None:   # (the model's right, up, forward are Blender's x, z, -y)
                    o.location += Vector((at[0], -at[2], at[1]))
        bpy.context.view_layer.update()
        sc = bpy.context.scene
        pts = [o.matrix_world @ Vector(c) for o in sc.objects if o.type == "MESH" for c in o.bound_box]
        lo = Vector([min(p[i] for p in pts) for i in range(3)])
        hi = Vector([max(p[i] for p in pts) for i in range(3)])
        mid = (lo + hi) / 2
        v, up = {"side": (Vector((1, 0, 0)), Vector((0, 0, 1))), "top": (Vector((0, 0, 1)), Vector((0, 1, 0))),
                 "front": (Vector((0, 1, 0)), Vector((0, 0, 1)))}[view]
        right = up.cross(v).normalized()
        sx = abs((hi - lo).dot(right))
        sy = abs((hi - lo).dot(up))
        k = min(w / sx, h / sy)   # dots per unit
        dw = max(1, round(sx * k))
        dh = max(1, round(sy * k))
        cam = bpy.data.cameras.new("c")
        co = bpy.data.objects.new("c", cam)
        sc.collection.objects.link(co)
        cam.type = "ORTHO"
        cam.ortho_scale = max(dw, dh) / k
        co.location = mid + v * 50
        cam.clip_end = 200
        co.rotation_euler = Matrix((right, up, v)).transposed().to_euler()
        sc.camera = co
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.light = "STUDIO"
        sc.display.shading.color_type = "TEXTURE"
        sc.display.shading.show_cavity = True
        sc.render.film_transparent = True
        sc.render.resolution_x = dw * BIG
        sc.render.resolution_y = dh * BIG
        sc.view_settings.view_transform = "Standard"
        sc.render.filepath = os.path.join(TMP, name + ".png")
        bpy.ops.render.render(write_still=True)
        print("DMD", name, dw, dh)


def dots():
    import numpy as np
    from PIL import Image
    os.makedirs(OUT, exist_ok=True)
    for name in SPRITES:
        if ONLY and name not in ONLY:
            continue
        big = np.asarray(Image.open(os.path.join(TMP, name + ".png")).convert("RGBA"), dtype=np.float32) / 255.0
        h, w = big.shape[0] // BIG, big.shape[1] // BIG
        cells = big[:h * BIG, :w * BIG].reshape(h, BIG, w, BIG, 4)
        alpha = cells[..., 3].mean(axis=(1, 3))
        wsum = np.maximum(cells[..., 3].sum(axis=(1, 3)), 1e-6)
        rgb = (cells[..., :3] * cells[..., 3:4]).sum(axis=(1, 3)) / wsum[..., None]
        # Lifted: its darkest paint still lights a dot; colours kept, a little stronger.
        on = alpha > 0.38
        if on.any():
            lum = rgb.max(axis=2)
            low = np.percentile(lum[on], 4)
            top = max(np.percentile(lum[on], 98), low + 0.08)
            gain = np.clip((lum - low) / (top - low), 0.0, 1.0)   # its own darkest to lightest paint...
            gain = (0.3 + 0.7 * gain) / np.maximum(lum, 0.02)       # ...as 0.3 to 1 on the DMD
            rgb = rgb * gain[..., None]
            grey = rgb.mean(axis=2, keepdims=True)
            rgb = np.clip(grey + (rgb - grey) * 1.6, 0.0, 1.0)
        out = np.zeros((h, w, 4), dtype=np.uint8)
        out[..., :3] = np.clip(rgb * 255.0, 0, 255).astype(np.uint8)
        out[..., 3] = np.where(on, 255, 0)
        Image.fromarray(out).save(os.path.join(OUT, name + ".png"))
        print(name, w, h)


if "--dots" in sys.argv:
    dots()
else:
    render()
