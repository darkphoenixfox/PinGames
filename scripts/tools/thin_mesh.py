"""Thins a raw image-to-3D mesh before it is unwrapped and painted (D-649).

    blender --background --python scripts/tools/thin_mesh.py -- <in.glb> <out.glb> <faces>

Hunyuan3D 2.1's raw shape has about 600,000 faces; the texture workflow's own
reducer barely touched it, and unwrapping that many froze ComfyUI. This welds
it, drops loose bits smaller than a fiftieth of the biggest, and decimates it
to <faces> triangles.
"""
import sys

import bmesh
import bpy

src, out, faces = sys.argv[sys.argv.index("--") + 1:][:3]
faces = int(faces)
bpy.ops.wm.read_homefile(use_empty=True)   # not read_factory_settings: it uninstalls add-on packages (D-922)
bpy.ops.import_scene.gltf(filepath=src, merge_vertices=True)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
bm = bmesh.new()
bm.from_mesh(o.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
# The raw shape has every face twice (173,000 points, 600,000 faces): the
# copies go, or nothing can be decimated.
bm.verts.index_update()
have = set()
twice = []
for f in bm.faces:
    key = frozenset(v.index for v in f.verts)
    if key in have:
        twice.append(f)
    else:
        have.add(key)
bmesh.ops.delete(bm, geom=twice, context="FACES")
bm.faces.index_update()
print("WELD", len(bm.verts), "verts", len(bm.faces), "faces,", len(twice), "copies gone")
# Loose islands: keep those with at least 2 % of the biggest one's faces.
seen = set()
islands = []
for f in bm.faces:
    if f.index in seen:
        continue
    stack = [f]
    seen.add(f.index)
    isl = []
    while stack:
        g = stack.pop()
        isl.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h.index not in seen:
                    seen.add(h.index)
                    stack.append(h)
    islands.append(isl)
big = max(len(i) for i in islands)
drop = [f for i in islands if len(i) < big * 0.02 for f in i]
bmesh.ops.delete(bm, geom=drop, context="FACES")
bmesh.ops.triangulate(bm, faces=bm.faces)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(o.data)
bm.free()
n = len(o.data.polygons)
if n > faces:
    # The raw shape is not a clean surface (plain decimation took 3 % off):
    # it is rebuilt from voxels first, 1/220 of its size each, then decimated.
    size = max(o.dimensions)
    re = o.modifiers.new("rebuild", "REMESH")
    re.mode = "VOXEL"
    re.voxel_size = size / 220.0
    re.use_smooth_shade = True
    bpy.ops.object.modifier_apply(modifier=re.name)
    m = len(o.data.polygons) * 2   # quads
    mod = o.modifiers.new("thin", "DECIMATE")
    mod.ratio = min(1.0, faces / m)
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
print("THIN %d -> %d faces" % (n, len(o.data.polygons)))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True)
