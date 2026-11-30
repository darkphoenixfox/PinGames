"""NEON MAW (D-654): its logo, backglass, DMD logo and space backdrop.

    python scripts/tools/prepare_well_art.py

assets/source/well/ (Qwen-Image pictures) -> assets/textures/well/:
  backglass.png  1920x1080, cut from the picture
  logo.png       the logo cut to its own box; black becomes clear (it is light on black)
  dmd_logo.png   the title in the pixel font, 128x32 dots, cyan to pink
  space.png      the starfield, 1024 px, blended with itself rolled half way so it tiles
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "assets", "source", "well")
OUT = os.path.join(ROOT, "assets", "textures", "well")
os.makedirs(OUT, exist_ok=True)

bg = Image.open(os.path.join(SRC, "backglass.png")).convert("RGB")
top = (bg.height - 1080) // 2
bg.crop((0, top, 1920, top + 1080)).save(os.path.join(OUT, "backglass.png"), optimize=True)

logo = np.asarray(Image.open(os.path.join(SRC, "logo.png")).convert("RGB"), dtype=np.float32) / 255.0
lum = logo.max(axis=2)
alpha = np.clip((lum - 0.06) / 0.34, 0.0, 1.0)
ys, xs = np.where(alpha > 0.25)
box = (max(xs.min() - 12, 0), max(ys.min() - 12, 0), min(xs.max() + 12, logo.shape[1]), min(ys.max() + 12, logo.shape[0]))
rgb = logo / np.maximum(lum, 0.05)[..., None] * np.maximum(lum, alpha * 0.999)[..., None]   # un-darkened where it fades out
rgba = np.dstack([np.clip(rgb, 0, 1), alpha])
Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").crop(box).save(os.path.join(OUT, "logo.png"), optimize=True)

font = ImageFont.truetype(os.path.join(ROOT, "assets", "fonts", "pinpixel.ttf"), 24)
mask = Image.new("L", (128, 32), 0)
d = ImageDraw.Draw(mask)
text = "NEON MAW"
w = d.textlength(text, font=font)
bb = d.textbbox((0, 0), text, font=font)
d.text(((128 - w) // 2, (32 - (bb[3] - bb[1])) // 2 - bb[1]), text, font=font, fill=255)
m = np.asarray(mask) > 127
dmd = np.zeros((32, 128, 4), dtype=np.uint8)
for y in range(32):
    k = y / 31.0
    col = np.array([62, 199, 255]) * (1 - k) + np.array([255, 70, 200]) * k
    dmd[y, :, :3] = col
dmd[..., 3] = np.where(m, 255, 0)
# a line of light above and below, like the rim of the well
for x in range(8, 120):
    for y, c in ((2, (62, 199, 255)), (29, (255, 70, 200))):
        if (x // 3) % 2 == 0 and not m[y, x]:
            dmd[y, x] = (*c, 255)
Image.fromarray(dmd, "RGBA").save(os.path.join(OUT, "dmd_logo.png"))

a = np.asarray(Image.open(os.path.join(SRC, "space.png")).convert("RGB").resize((1024, 1024), Image.LANCZOS), dtype=np.float32)
b = np.roll(a, (512, 512), axis=(0, 1))
t = np.linspace(0.0, 1.0, 1024, dtype=np.float32)
ramp = np.clip(np.minimum(t, 1.0 - t) * 2.0 / 0.55, 0.0, 1.0)
ramp = ramp * ramp * (3.0 - 2.0 * ramp)
mm = np.minimum.outer(ramp, ramp)[..., None]
Image.fromarray(np.clip(a * mm + b * (1.0 - mm), 0, 255).astype(np.uint8)).save(os.path.join(OUT, "space.png"), optimize=True)
print("ok")
