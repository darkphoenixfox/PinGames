"""Redline Zero (D-629): renders the lives' icon from the director's toy jet.

    blender --background --python scripts/tools/render_life_icon.py -- <toy.glb> <out.png>

A three-quarter view from above, nose pointing down and to the left, textured
and lit (D-645: studio light, cavity shading and a dark outline; it was flat),
on a see-through ground. 256 x 256.
"""
import sys
import bpy
from mathutils import Vector

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_homefile(use_empty=True)   # not read_factory_settings: it uninstalls add-on packages (D-922)
bpy.ops.import_scene.gltf(filepath=src)
sc = bpy.context.scene
cam = bpy.data.cameras.new("c")
co = bpy.data.objects.new("c", cam)
sc.collection.objects.link(co)
cam.type = 'ORTHO'
cam.ortho_scale = 2.3
sc.camera = co
# (The model's nose is at -X, its top at +Z.)
co.location = Vector((-1.0, -1.6, 2.2)).normalized() * 6.0
co.rotation_euler = (Vector((0, 0, 0)) - co.location).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'BLENDER_WORKBENCH'
sh = sc.display.shading
sh.light = 'STUDIO'          # D-645: lit, so its shapes read
sh.show_specular_highlight = True
sh.show_cavity = True
sh.cavity_type = 'BOTH'
sh.cavity_ridge_factor = 1.6
sh.cavity_valley_factor = 1.8
sh.curvature_ridge_factor = 1.2
sh.curvature_valley_factor = 1.6
sh.show_object_outline = True
sh.object_outline_color = (0.03, 0.04, 0.07)
sc.display.shading.color_type = 'TEXTURE'
sc.render.film_transparent = True
sc.render.resolution_x = 256
sc.render.resolution_y = 256
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
