"""Redline Zero bomb blast (D-604): the director's 4x4 sprite sheet, made ready
for an additive shader. The colour is multiplied by the alpha onto black and
the alpha dropped (no data in PNG alpha: Godot's import bleeds it).

  python scripts/tools/prepare_bomb_sprite.py <bomb_sprite.png> [size]
"""
import sys
from PIL import Image, ImageChops

src = sys.argv[1]
size = int(sys.argv[2]) if len(sys.argv) > 2 else 2048
im = Image.open(src).convert("RGBA")
a = im.getchannel("A")
rgb = im.convert("RGB")
out = ImageChops.multiply(rgb, Image.merge("RGB", (a, a, a)))
if out.size[0] != size:
    out = out.resize((size, size), Image.LANCZOS)
out.save("assets/textures/shmup/bomb_blast.png", optimize=True)
print("assets/textures/shmup/bomb_blast.png", out.size)
