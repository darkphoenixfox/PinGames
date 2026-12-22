"""Turbo Run: the rivals' liveries (D-921).

Puts each driver's emblem and side graphic (ComfyUI, assets/source/racer/rivals/)
with a race number and their name on one picture per car, which car.gdshader
projects onto the model from the sides, above and behind. The flat views of the
cars (render_car_views.py) say where there is paintwork, so nothing lands on
glass, lamps, plates or tyres.

  python scripts/tools/prepare_racer_liveries.py <dir with the car views>

Views: blender -b --python scripts/tools/render_car_views.py -- <glb> <albedo> <dir> <name>
The picture (1024 x 1344), LEN = 4.8 m to its width: the car's right side
(nose right), its left side (nose left), the top (nose right), the rear.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC = "assets/source/racer/rivals/"
OUT = "assets/textures/racer/livery_"
FONT = "C:/dev/Blender/5.3/datafiles/fonts/Inter.woff2"   # Inter (SIL OFL 1.1), as shipped with Blender
K = 2048 / 4.8                       # px per metre while composing; halved at the end
SIDE_H, TOP_W, REAR_H = 1.35, 2.1, 1.5   # m
W = 2048
SH, TH, RW, RH = round(SIDE_H * K), round(TOP_W * K), round(TOP_W * K), round(REAR_H * K)

# z = metres forward of the car's middle; sizes in metres.
CARS = {
    "dolly": dict(model="hatchback", number="64", name="DOLLY", ink="#ff6f73", rim="#ffffff",
        roof=(-0.62, 0.95), hood=(1.32, 0.62), art=(0.0, 0.62, 3.7), door=(0.02, 0.6, 0.25), banner=("rear", 1.12, 0.13)),
    "moose": dict(model="saloon", number="55", name="MOOSE", ink="#1c1208", rim="#ff8a1e",
        roof=(-0.45, 0.9), hood=(1.32, 0.8), art=(-0.1, 0.56, 4.1), door=(-0.05, 0.52, 0.24), banner=("top", -1.12, 0.2)),
    "kit": dict(model="hothatch", number="7", name="SPARROW", ink="#0c2a5c", rim="#e8202a",
        roof=(-0.55, 1.05), hood=(1.32, 0.7), art=(-0.2, 0.66, 3.9), door=(0.1, 0.62, 0.25), banner=("rear", 1.33, 0.13)),
    "nina": dict(model="red_car", number="13", name="VOLT", ink="#140826", rim="#22e6ff",
        roof=(-0.36, 0.88), hood=(1.3, 0.8), art=(-0.05, 0.56, 4.2), door=(-0.05, 0.52, 0.24), banner=("top", -1.05, 0.22)),
    "duke": dict(model="supercar", number="1", name="THE DUKE", ink="#1a0508", rim="#e8b23a",
        roof=(-0.2, 0.72), hood=(1.42, 0.62), art=(-0.1, 0.55, 4.3), door=(0.0, 0.5, 0.23), banner=("top", -0.78, 0.17), stripe="#d9a02e"),
}


def cut(path):
    """The graphic without its white ground (from the border inwards only)."""
    im = Image.open(path).convert("RGB")
    a = np.asarray(im).astype(int)
    white = (a.min(2) > 225) & (a.max(2) - a.min(2) < 16)
    m = Image.fromarray(np.where(white, 0, 128).astype("uint8")).copy()
    # Small closed holes in the emblems (goggles' glints, the moose's nose rings) stay.
    pad = Image.new("L", (m.width + 2, m.height + 2), 0)
    pad.paste(m, (1, 1))
    ImageDraw.floodfill(pad, (0, 0), 255)
    out = np.asarray(pad)[1:-1, 1:-1] == 255
    alpha = Image.fromarray(np.where(out, 0, 255).astype("uint8")).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    im = im.convert("RGBA")
    im.putalpha(alpha)
    return im.crop(alpha.point(lambda v: 255 if v > 40 else 0).getbbox())


def put(canvas, im, cx, cy, wide):
    im = im.resize((round(wide), max(1, round(im.height * wide / im.width))), Image.LANCZOS)
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    layer.paste(im, (round(cx - im.width / 2), round(cy - im.height / 2)))
    canvas.alpha_composite(layer)


def sticker(im, px):
    """A white border round it, as on a die-cut sticker."""
    pad = Image.new("RGBA", (im.width + px * 4, im.height + px * 4), (0, 0, 0, 0))
    pad.paste(im, (px * 2, px * 2))
    a = pad.split()[3].filter(ImageFilter.GaussianBlur(px / 2)).point(lambda v: min(255, max(0, (v - 12) * 9)))
    back = Image.new("RGBA", pad.size, (250, 250, 250, 0))
    back.putalpha(a)
    back.alpha_composite(pad)
    return back


def text(s, size, fill, edge=None):
    f = ImageFont.truetype(FONT, round(size))
    f.set_variation_by_axes([32, 900])
    e = round(size * 0.09) if edge else 0
    b = f.getbbox(s, stroke_width=e)
    im = Image.new("RGBA", (b[2] - b[0] + 4, b[3] - b[1] + 4), (0, 0, 0, 0))
    ImageDraw.Draw(im).text((2 - b[0], 2 - b[1]), s, font=f, fill=fill, stroke_width=e, stroke_fill=edge)
    lean = round(im.height * 0.2)
    wide = Image.new("RGBA", (im.width + lean, im.height), (0, 0, 0, 0))
    wide.paste(im, (0, 0))
    return wide.transform(wide.size, Image.AFFINE, (1, 0.2, -lean, 0, 1, 0), Image.BICUBIC)   # italic


def roundel(c, r):
    d = round(r * 2)
    im = Image.new("RGBA", (d, d), (0, 0, 0, 0))
    g = ImageDraw.Draw(im)
    g.ellipse((0, 0, d - 1, d - 1), fill=c["rim"])
    w = d * 0.07
    g.ellipse((w, w, d - 1 - w, d - 1 - w), fill="#f6f4ee")
    n = text(c["number"], d * 0.62, c["ink"])
    im.alpha_composite(n, ((d - n.width) // 2, (d - n.height) // 2))
    return im


def template(view, scale, cx_px, cy_px, size, flip=False, turn=False):
    """A view of the car at K px per metre, on a canvas of `size` with the point
    (cx_px, cy_px) of the view in its middle."""
    im = Image.open(view).convert("RGBA")
    if turn:
        im = im.rotate(180)
        cx_px, cy_px = im.width - cx_px, im.height - cy_px
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
        cx_px = im.width - cx_px
    k = scale / K
    return im.transform(size, Image.AFFINE, (k, 0, cx_px - size[0] / 2 * k, 0, k, cy_px - size[1] / 2 * k), Image.BICUBIC)


def paint_of(t):
    """Where there is paintwork: strong colour, or white (the stripes)."""
    a = np.asarray(t).astype(float) / 255
    hi, lo = a[..., :3].max(2), a[..., :3].min(2)
    sat = np.where(hi > 0.01, (hi - lo) / np.maximum(hi, 0.01), 0)
    on = (a[..., 3] > 0.9) & (sat > 0.45) & (hi > 0.3)
    m = Image.fromarray((on * 255).astype("uint8"))
    m = m.filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.MinFilter(15)).filter(ImageFilter.MaxFilter(5))   # over panel gaps, in from the edges
    return m.filter(ImageFilter.GaussianBlur(1.2)), a, hi, sat


def clip(layer, mask):
    a = np.asarray(layer).copy()
    a[..., 3] = (a[..., 3].astype(float) * np.asarray(mask) / 255).astype("uint8")
    return Image.fromarray(a)


def main():
    views = sys.argv[1]
    for who, c in CARS.items():
        v = f"{views}/{c['model']}_"
        emblem, art = cut(f"{SRC}{who}_emblem.png"), cut(f"{SRC}{who}_side.png")
        atlas = Image.new("RGBA", (W, SH * 2 + TH + RH), (0, 0, 0, 0))
        y_at = lambda y: (SIDE_H - y) * K
        shades = []
        for side in (0, 1):   # the right side, nose right; the left side, nose left
            way = 1 if side == 0 else -1
            t = template(v + "side.png", 365.7, 1024, 768 + (0.85 - SIDE_H / 2) * 365.7, (W, SH), flip=side == 0)
            mask, a, hi, sat = paint_of(t)
            layer = Image.new("RGBA", (W, SH), (0, 0, 0, 0))
            g = art if side == 0 else art.transpose(Image.FLIP_LEFT_RIGHT)
            put(layer, g, W / 2 + way * c["art"][0] * K, y_at(c["art"][1]), c["art"][2] * K)
            r = roundel(c, c["door"][2] * K)
            put(layer, r, W / 2 + way * c["door"][0] * K, y_at(c["door"][1]), r.width)
            atlas.paste(clip(layer, mask), (0, SH * side))
            shades.append(hi[(sat > 0.6) & (a[..., 3] > 0.9) & (hi > 0.3)])
        # The top, drawn as seen from behind (nose up), then laid nose right.
        t = template(v + "top.png", 365.7, 1024, 768, (TH, W), turn=True)
        mask, a, hi, sat = paint_of(t)
        layer = Image.new("RGBA", (TH, W), (0, 0, 0, 0))
        if "stripe" in c:   # the model's own white stripes, recoloured
            layer.alpha_composite(stripes(a, hi, sat, c["stripe"]))
            on = Image.fromarray(np.maximum(np.asarray(mask), np.asarray(layer.split()[3])))
            mask = on.filter(ImageFilter.MaxFilter(5))
        big = sticker(emblem, 5)
        for z, wide in (c["roof"], c["hood"]):
            put(layer, big, TH / 2, W / 2 - z * K, min(wide, wide * emblem.width / emblem.height) * K)
        layer = clip(layer, mask)
        if c["banner"][0] == "top":   # on the glass
            n = text(c["name"], c["banner"][2] * K, "#ffffff")
            put(layer, n, TH / 2, W / 2 - c["banner"][1] * K, n.width)
        atlas.paste(layer.rotate(-90, expand=True), (0, SH * 2))
        # The rear.
        t = template(v + "rear.png", 787.7, 1024, 768 + (0.85 - REAR_H / 2) * 787.7, (RW, RH))
        mask, a, hi, sat = paint_of(t)
        layer = Image.new("RGBA", (RW, RH), (0, 0, 0, 0))
        if "stripe" in c:
            st = np.asarray(stripes(a, hi, sat, c["stripe"])).copy()
            st[round((REAR_H - 0.53) * K):round((REAR_H - 0.35) * K), round(RW / 2 - 0.27 * K):round(RW / 2 + 0.27 * K), 3] = 0   # the number plate stays
            layer.alpha_composite(Image.fromarray(st))
        if c["banner"][0] == "rear":
            n = text(c["name"], c["banner"][2] * K, "#ffffff")
            put(layer, n, RW / 2, (REAR_H - c["banner"][1]) * K, n.width)
        atlas.paste(layer, (0, SH * 2 + TH))
        ref = float(np.median(np.concatenate(shades)))
        atlas = atlas.resize((atlas.width // 2, atlas.height // 2), Image.LANCZOS)
        atlas.save(f"{OUT}{who}.png", optimize=True)
        print(who, atlas.size, "paint ref (sRGB) %.3f, linear %.3f" % (ref, ((ref + 0.055) / 1.055) ** 2.4))


def stripes(a, hi, sat, col):
    x = np.abs(np.arange(a.shape[1]) - a.shape[1] / 2)[None, :] < 0.36 * K
    on = (a[..., 3] > 0.9) & (sat < 0.2) & (hi > 0.72) & x
    m = Image.fromarray((on * 255).astype("uint8")).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1))
    im = Image.new("RGBA", m.size, col)
    im.putalpha(m)
    return im


if __name__ == "__main__":
    main()
