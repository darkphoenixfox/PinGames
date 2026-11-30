# Redline Zero (D-697): the small turret's skin in digital desert camouflage,
# for the desert tank's four corner turrets.
#   python scripts/tools/make_turret_camo.py
# In:  assets/models/shmup/turret_turret_Image_0.png (the turret's grey skin)
# Out: assets/textures/shmup/turret_desert_camo.png
# The skin's light and dark (its panel lines, rivets, wear) are kept; its grey
# is replaced by square patches of four desert colours. What is strongly
# coloured in the skin (hazard stripes, markings) is left as it is.
import os

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "assets", "models", "shmup", "turret_turret_Image_0.png")
OUT = os.path.join(ROOT, "assets", "textures", "shmup", "turret_desert_camo.png")
COLOURS = np.array([[224, 204, 168], [203, 172, 128], [168, 132, 92], [116, 86, 60]], dtype=float)   # pale, sand, tan, brown
SHARE = [0.22, 0.58, 0.85]   # of the skin: up to here pale, sand, tan; the rest brown
CELL = 26                    # a patch's square, in texels

src = np.array(Image.open(SRC).convert("RGB")).astype(float)
h, w = src.shape[:2]
rng = np.random.default_rng(697)


def blocks(cell):
    """Square-celled noise 0..1, the size of the skin."""
    n = rng.random((h // cell + 2, w // cell + 2))
    return np.kron(n, np.ones((cell, cell)))[:h, :w]


# Big blotches broken up by small squares: the look of a digital pattern.
field = blocks(CELL * 6) * 0.5 + blocks(CELL * 2) * 0.3 + blocks(CELL) * 0.2
order = np.sort(field.ravel())
cuts = [order[int(s * (order.size - 1))] for s in SHARE]
which = np.digitize(field, cuts)
camo = COLOURS[which]

lum = src @ np.array([0.3, 0.59, 0.11])
shade = np.clip((lum / lum.mean()) ** 0.7, 0.35, 1.35)[..., None]
out = np.clip(camo * shade, 0, 255)
# Markings keep their own colour.
sat = (src.max(axis=2) - src.min(axis=2)) / np.maximum(src.max(axis=2), 1.0)
keep = np.clip((sat - 0.35) / 0.2, 0.0, 1.0)[..., None]
out = out * (1.0 - keep) + src * keep
Image.fromarray(out.astype("uint8"), "RGB").save(OUT)
print("wrote", OUT)
