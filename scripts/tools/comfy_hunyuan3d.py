"""Image to textured 3D model with the local ComfyUI's Hunyuan3D (approved, D-035).

Usage:
  python scripts/tools/comfy_hunyuan3d.py <image.png> <out.glb> [--seed N] [--faces 50000]
         [--workflow <ui workflow .json>] [--dump api.json]

The shape comes from ComfyUI's own Hunyuan3D 2.1 nodes (the 2.0 wrapper's
shape model no longer loads here: a KeyError in its image encoder). The
texture is painted on it by the rest of the director's saved workflow "Hunyuan3D 2.0 wrapper textured image to 3D"
(fetched from ComfyUI's user data unless --workflow names a file). The saved
workflow is in the editor's format; this turns it into the API's format with
/object_info (widget values by order, links followed through reroutes and
primitives, muted nodes left out), puts the image in its LoadImage node, queues
it, waits, and copies the textured .glb out of ComfyUI's output folder.
The picture should show one object on a plain background.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.parse
import urllib.request
import uuid

HOST = "http://127.0.0.1:8188"
WORKFLOW = "Hunyuan3D 2.0 wrapper textured image to 3D.json"
OUTPUT_DIR = r"C:\StabilityMatrix\Data\Packages\ComfyUI\output"
BLENDER = os.environ.get("BLENDER_BIN", "C:/dev/Blender/blender.exe")
SKIP = {"Note", "MarkdownNote", "Reroute", "PrimitiveNode", "PreviewImage", "Preview3D", "MaskPreview+"}


def _post(path, data, ctype="application/json"):
    req = urllib.request.Request(HOST + path, data=data, headers={"Content-Type": ctype})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read())


def _get(path):
    with urllib.request.urlopen(HOST + path, timeout=120) as r:
        return r.read()


def upload(path):
    boundary = uuid.uuid4().hex
    name = "pg_h3d_" + uuid.uuid4().hex[:8] + ".png"
    with open(path, "rb") as f:
        body = (f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{name}\"\r\n"
                f"Content-Type: image/png\r\n\r\n").encode() + f.read() + f"\r\n--{boundary}--\r\n".encode()
    return _post("/upload/image", body, "multipart/form-data; boundary=" + boundary)["name"]


def to_api(ui, info):
    nodes = {n["id"]: n for n in ui["nodes"]}
    links = {l[0]: l for l in ui["links"]}   # id, from node, from slot, to node, to slot, type

    def source(link_id):
        """Follows a link back to a real node's output, or to a primitive's value."""
        l = links[link_id]
        n = nodes[l[1]]
        if n["type"] == "Reroute":
            return source(n["inputs"][0]["link"])
        if n["type"] == "PrimitiveNode":
            return ("value", n["widgets_values"][0])
        return ("link", [str(l[1]), l[2]])

    api = {}
    for n in ui["nodes"]:
        if n["type"] in SKIP or n.get("mode", 0) != 0:
            continue
        spec = info[n["type"]]["input"]
        linked = {i["name"]: i["link"] for i in n.get("inputs", []) if i.get("link") is not None}
        values = list(n.get("widgets_values") or [])
        inputs = {}
        for group in ("required", "optional"):
            for name, d in (spec.get(group) or {}).items():
                kind = d[0]
                opts = d[1] if len(d) > 1 and isinstance(d[1], dict) else {}
                is_widget = isinstance(kind, list) or kind in ("INT", "FLOAT", "STRING", "BOOLEAN", "COMBO")
                if is_widget:
                    val = values.pop(0) if values else None
                    # A seed-like number is followed by its "control after generate" choice.
                    if kind == "INT" and (opts.get("control_after_generate") or name in ("seed", "noise_seed")) \
                            and values and values[0] in ("fixed", "increment", "decrement", "randomize"):
                        values.pop(0)
                    if name in linked:
                        k, v = source(linked[name])
                        inputs[name] = v
                    elif val is not None:
                        inputs[name] = val
                elif name in linked:
                    k, v = source(linked[name])
                    inputs[name] = v
        api[str(n["id"])] = {"class_type": n["type"], "inputs": inputs}
    # Leave out anything that reads a node that is not there (a muted branch).
    changed = True
    while changed:
        changed = False
        for nid in list(api):
            for name, v in list(api[nid]["inputs"].items()):
                if isinstance(v, list) and len(v) == 2 and isinstance(v[0], str) and v[0] not in api:
                    src = nodes[int(v[0])]
                    # A muted node passes its first matching input through.
                    passed = [i for i in src.get("inputs", []) if i.get("link") is not None]
                    if src.get("mode", 0) != 0 and passed:
                        pick = next((i for i in passed if i["name"] == "image"), passed[0])
                        api[nid]["inputs"][name] = source(pick["link"])[1]
                    else:
                        del api[nid]
                    changed = True
                    break
            if changed:
                break
    return api


def geometry(image_name, seed):
    """The shape, with ComfyUI's own Hunyuan3D 2.1 nodes. Returns the .glb's path."""
    prefix = "pingames/g21_" + uuid.uuid4().hex[:8]
    api = {
        "1": {"class_type": "ImageOnlyCheckpointLoader", "inputs": {"ckpt_name": "hunyuan_3d_v2.1.safetensors"}},
        "2": {"class_type": "LoadImage", "inputs": {"image": image_name}},
        "3": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["1", 0], "shift": 1.0}},
        # The picture, squared, its background taken out and replaced by white.
        "20": {"class_type": "ImageResize+", "inputs": {"image": ["2", 0], "width": 1024, "height": 1024,
            "interpolation": "lanczos", "method": "pad", "condition": "always", "multiple_of": 2}},
        "21": {"class_type": "TransparentBGSession+", "inputs": {"mode": "base", "use_jit": True}},
        "22": {"class_type": "ImageRemoveBackground+", "inputs": {"rembg_session": ["21", 0], "image": ["20", 0]}},
        "23": {"class_type": "SolidMask", "inputs": {"value": 1.0, "width": 1024, "height": 1024}},
        "24": {"class_type": "MaskToImage", "inputs": {"mask": ["23", 0]}},
        "25": {"class_type": "ImageCompositeMasked", "inputs": {"destination": ["24", 0], "source": ["20", 0],
            "x": 0, "y": 0, "resize_source": False, "mask": ["22", 1]}},
        "13": {"class_type": "CLIPVisionEncode", "inputs": {"clip_vision": ["1", 1], "image": ["25", 0], "crop": "center"}},
        "6": {"class_type": "Hunyuan3Dv2Conditioning", "inputs": {"clip_vision_output": ["13", 0]}},
        "4": {"class_type": "EmptyLatentHunyuan3Dv2", "inputs": {"resolution": 4096, "batch_size": 1}},
        "7": {"class_type": "KSampler", "inputs": {"model": ["3", 0], "positive": ["6", 0], "negative": ["6", 1],
            "latent_image": ["4", 0], "seed": seed, "steps": 30, "cfg": 5.0, "sampler_name": "euler",
            "scheduler": "normal", "denoise": 1.0}},
        "8": {"class_type": "VAEDecodeHunyuan3D", "inputs": {"samples": ["7", 0], "vae": ["1", 2], "num_chunks": 8000,
            "octree_resolution": 256}},
        "9": {"class_type": "VoxelToMesh", "inputs": {"voxel": ["8", 0], "algorithm": "surface net", "threshold": 0.6}},
        "10": {"class_type": "SaveGLB", "inputs": {"mesh": ["9", 0], "filename_prefix": prefix}},
    }
    run(api)
    folder = os.path.join(OUTPUT_DIR, "pingames")
    found = sorted(f for f in os.listdir(folder) if f.startswith(os.path.basename(prefix)) and f.endswith(".glb"))
    return os.path.join(folder, found[-1])


def run(api):
    pid = _post("/prompt", json.dumps({"prompt": api, "client_id": uuid.uuid4().hex}).encode())["prompt_id"]
    t0 = time.time()
    while True:
        time.sleep(4)
        try:   # the server does not answer while some texture nodes run
            h = json.loads(_get("/history/" + pid))
        except OSError:
            continue
        if pid in h:
            st = h[pid].get("status", {})
            if st.get("status_str") == "error":
                print("ERROR", json.dumps(st.get("messages", [])[-1:])[:1500])
                sys.exit(1)
            return
        if time.time() - t0 > 1500:
            print("TIMEOUT")
            sys.exit(1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("image")
    ap.add_argument("out")
    ap.add_argument("--seed", type=int, default=123)
    ap.add_argument("--faces", type=int, default=40000)
    ap.add_argument("--workflow")
    ap.add_argument("--dump")
    a = ap.parse_args()
    if a.workflow:
        ui = json.load(open(a.workflow, encoding="utf-8"))
    else:
        ui = json.loads(_get("/api/userdata/" + urllib.parse.quote("workflows/" + WORKFLOW, safe="")))
    info = json.loads(_get("/object_info"))
    api = to_api(ui, info)
    name = upload(a.image)
    prefix = "pingames/h3d_" + uuid.uuid4().hex[:8]
    for nid, n in api.items():
        t = n["class_type"]
        if t == "LoadImage":
            n["inputs"]["image"] = name
        elif t == "Hy3DGenerateMesh":
            n["inputs"]["seed"] = a.seed
        elif t == "Hy3DPostprocessMesh":
            n["inputs"]["max_facenum"] = a.faces
        elif t == "Hy3DExportMesh":
            textured = "textured" in str(n["inputs"].get("filename_prefix", ""))
            n["inputs"]["filename_prefix"] = prefix + ("_tex" if textured else "_raw")
    if a.dump:
        json.dump(api, open(a.dump, "w", encoding="utf-8"), indent=1)
    t0 = time.time()
    # The shape from 2.1, loaded where the wrapper's own decoder was.
    vd = next(nid for nid, n in api.items() if n["class_type"] == "Hy3DVAEDecode")
    raw = geometry(name, a.seed)
    thin = raw[:-4] + "_thin.glb"
    # Thinned in Blender first: the raw shape has ~600,000 faces, and unwrapping that froze ComfyUI.
    subprocess.run([BLENDER, "--background", "--python", os.path.join(os.path.dirname(os.path.abspath(__file__)), "thin_mesh.py"),
        "--", raw, thin, str(a.faces)], check=True, stdout=subprocess.DEVNULL)
    api[vd] = {"class_type": "Hy3DLoadMesh", "inputs": {"glb_path": thin}}
    for nid in [k for k, n in api.items() if n["class_type"] in ("Hy3DModelLoader", "Hy3DGenerateMesh")]:
        del api[nid]
    for nid in [k for k, n in api.items() if n["class_type"] == "Hy3DExportMesh" and "_raw" in n["inputs"]["filename_prefix"]]:
        del api[nid]
    if a.dump:
        json.dump(api, open(a.dump, "w", encoding="utf-8"), indent=1)
    run(api)
    folder = os.path.join(OUTPUT_DIR, "pingames")
    found = sorted(f for f in os.listdir(folder) if f.startswith(os.path.basename(prefix) + "_tex") and f.endswith(".glb"))
    if not found:
        print("NO OUTPUT", os.listdir(folder)[-5:])
        sys.exit(1)
    shutil.copyfile(os.path.join(folder, found[-1]), a.out)
    print("ok", a.out, "%.0f s" % (time.time() - t0), "seed", a.seed)


if __name__ == "__main__":
    main()
