"""Turbo Run: the looks of the player's cars (D-929).

  python scripts/tools/prepare_racer_looks.py <dir with the car views>

As prepare_racer_liveries.py (same views, same layout of the picture), four looks
a car side by side in one sheet, imported as a texture array: looks_<model>.png.
Emblems and side graphics: assets/source/racer/looks/ (ComfyUI). The paints are
games/racer/looks.gd's; here they are only needed to hide the supercar's stripes.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import prepare_racer_liveries as L
from prepare_racer_liveries import K, REAR_H, RH, RW, SH, SIDE_H, TH, W, clip, paint_of, put, sticker, stripes, template

SRC = "assets/source/racer/looks/"
OUT = "assets/textures/racer/looks_"
GAIN = 1.35


def key(name, how):
    """The graphic without its ground: `cut` = white from the border inwards,
    `white` / `black` = that ground everywhere, by how far a pixel is from it."""
    if how == "cut":
        return L.cut(SRC + name)
    a = np.asarray(Image.open(SRC + name).convert("RGB")).astype(float) / 255
    al = 1 - a.min(2) if how == "white" else a.max(2)
    al = np.clip((al - 0.06) * GAIN, 0, 1)
    d = np.maximum(al, 0.02)[..., None]
    rgb = (a - (1 - d)) / d if how == "white" else a / d
    im = Image.fromarray((np.dstack([np.clip(rgb, 0, 1), al]) * 255).astype("uint8"), "RGBA")
    return im.crop(im.split()[3].point(lambda v: 255 if v > 60 else 0).getbbox())


# z = metres forward of the car's middle; sizes in metres. Per look: how the
# side and the emblem are cut out, and the stripes. No lettering (the director).
MODELS = {
    "saloon": dict(id="e", roof=(-0.45, 1.0), hood=(1.32, 0.85), side=(-0.1, 0.56, 4.3),
        wheels=((1.294, 0.329, 0.3), (-1.195, 0.329, 0.3))),
    "red_car": dict(id="n", roof=(-0.36, 1.0), hood=(1.3, 0.9), side=(-0.05, 0.56, 4.4),
        wheels=((1.204, 0.334, 0.3), (-1.189, 0.333, 0.3))),
    "supercar": dict(id="h", roof=(-0.2, 0.85), hood=(1.42, 0.72), side=(-0.1, 0.55, 4.4),
        wheels=((1.247, 0.341, 0.3), (-1.294, 0.339, 0.3))),
}
LOOKS = {
    "e1": dict(side="black", emblem="black"),
    "e2": dict(side="white", emblem="cut"),
    "e3": dict(side="black", emblem="black"),
    "e4": dict(flip=True, side="black", emblem="black"),
    "n1": dict(side="white", emblem="cut"),
    "n2": dict(side="white", emblem="cut", rim=True),
    "n3": dict(flip=True, side="black", emblem="black"),
    "n4": dict(side="white", emblem="cut"),
    "h1": dict(flip=True, side="cut", emblem="cut", stripe=("#0d0b0c",)),
    "h2": dict(side="black", emblem="black", stripe=("#0f4a58",)),
    "h3": dict(side="white", emblem="cut", stripe=("#0c0c0e",)),
    "h4": dict(side="black", emblem="black", stripe=("#5a1fb8", "#0fa39a")),
}


def fade(col, n):
    """Stripe colour along the car, tail (0) to nose: as car.gdshader's fade."""
    rgb = [np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)], float) for c in col]
    nose, tail = rgb[0], rgb[-1]
    t = np.clip((np.linspace(-2.4, 2.4, n) + 1.7) / 3.4, 0, 1)
    t = (t * t * (3 - 2 * t))[:, None]
    lin = lambda v: (v / 255) ** 2.2
    return (lin(tail) * (1 - t) + lin(nose) * t) ** (1 / 2.2) * 255


def build(model, c, look, name):
    v = f"{sys.argv[1]}/{model}_"
    side, emblem = key(f"{name}_side.png", look["side"]), key(f"{name}_emblem.png", look["emblem"])
    if look.get("flip"):   # its head to the car's nose
        side = side.transpose(Image.FLIP_LEFT_RIGHT)
    if look.get("rim"):
        side = sticker(side, 4)
    if look["emblem"] == "cut":
        emblem = sticker(emblem, 5)
    atlas = Image.new("RGBA", (W, SH * 2 + TH + RH), (0, 0, 0, 0))
    for s in (0, 1):   # the right side, nose right; the left side, nose left
        way = 1 if s == 0 else -1
        mask = paint_of(template(v + "side.png", 365.7, 1024, 768 + (0.85 - SIDE_H / 2) * 365.7, (W, SH), flip=s == 0))[0]
        d = ImageDraw.Draw(mask)
        for z, y, r in c["wheels"]:   # (gold rims pass for paint)
            x0, y0 = W / 2 + way * z * K, (SIDE_H - y) * K
            d.ellipse((x0 - r * K, y0 - r * K, x0 + r * K, y0 + r * K), fill=0)
        lay = Image.new("RGBA", (W, SH), (0, 0, 0, 0))
        g = side if s == 0 else side.transpose(Image.FLIP_LEFT_RIGHT)
        put(lay, g, W / 2 + way * c["side"][0] * K, (SIDE_H - c["side"][1]) * K, c["side"][2] * K)
        atlas.paste(clip(lay, mask), (0, SH * s))
    # The top, drawn as seen from behind (nose up), then laid nose right.
    mask, a, hi, sat = paint_of(template(v + "top.png", 365.7, 1024, 768, (TH, W), turn=True))
    lay = Image.new("RGBA", (TH, W), (0, 0, 0, 0))
    if "stripe" in look:   # the model's own white stripes, recoloured
        st = np.asarray(stripes(a, hi, sat, "#000000")).copy()
        st[..., :3] = fade(look["stripe"], W)[::-1, None, :]
        lay.alpha_composite(Image.fromarray(st))
        mask = Image.fromarray(np.maximum(np.asarray(mask), st[..., 3])).filter(ImageFilter.MaxFilter(5))
    for z, wide in (c["roof"], c["hood"]):
        put(lay, emblem, TH / 2, W / 2 - z * K, min(wide, wide * emblem.width / emblem.height) * K)
    lay = clip(lay, mask)
    atlas.paste(lay.rotate(-90, expand=True), (0, SH * 2))
    # The rear: only the supercar's stripes.
    _, a, hi, sat = paint_of(template(v + "rear.png", 787.7, 1024, 768 + (0.85 - REAR_H / 2) * 787.7, (RW, RH)))
    lay = Image.new("RGBA", (RW, RH), (0, 0, 0, 0))
    if "stripe" in look:
        st = np.asarray(stripes(a, hi, sat, look["stripe"][-1])).copy()
        st[round((REAR_H - 0.53) * K):round((REAR_H - 0.35) * K), round(RW / 2 - 0.27 * K):round(RW / 2 + 0.27 * K), 3] = 0   # the number plate stays
        lay.alpha_composite(Image.fromarray(st))
    atlas.paste(lay, (0, SH * 2 + TH))
    return atlas.resize((1024, 1344), Image.LANCZOS)


def main():
    for model, c in MODELS.items():
        sheet = Image.new("RGBA", (4096, 1344), (0, 0, 0, 0))
        for i in range(4):
            name = f"{c['id']}{i + 1}"
            sheet.paste(build(model, c, LOOKS[name], name), (1024 * i, 0))
        # Colour past the edges, so that smaller sizes don't pick up black.
        a = np.asarray(sheet).copy()
        soft = np.asarray(Image.fromarray(a).convert("RGBa").filter(ImageFilter.GaussianBlur(4))).astype(float)
        far = a[..., 3] < 8
        a[far, :3] = np.clip(soft[far, :3] / np.maximum(soft[far, 3:4], 1) * 255, 0, 255)
        Image.fromarray(a).save(f"{OUT}{model}.png", optimize=True)
        print(model, "done")


if __name__ == "__main__":
    main()
