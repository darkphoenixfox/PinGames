"""Turbo Run's HD dashboard (D-926): scales, lettering and the speed's digits on
the parts gen_racer_gauges.py rendered.

  python scripts/tools/prepare_racer_gauges.py <dir with the renders>

Writes assets/textures/racer/hud/. The dials' angles are dial.gd's (SWEEP_FROM,
SWEEP_TO); 1.0 = the gauge's outer radius. Lettering: Inter (SIL OFL 1.1, as
shipped with Blender).
"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

FONT = "C:/dev/Blender/5.3/datafiles/fonts/Inter.woff2"
OUT = "assets/textures/racer/hud/"
FROM, TO = 155.0, 365.0
SS = 3                         # drawn this many times larger, then shrunk
PX = 768
FACE_ALPHA = 0.5
R = PX / 2.04 * SS
C = PX * SS / 2


def at(f, r):
    a = math.radians(FROM + (TO - FROM) * f)
    return C + math.cos(a) * r * R, C + math.sin(a) * r * R


def lettering(s, size, fill, lean=0.16):
    f = ImageFont.truetype(FONT, round(size))
    f.set_variation_by_axes([32, 800])
    b = f.getbbox(s)
    im = Image.new("RGBA", (b[2] - b[0] + 8, b[3] - b[1] + 8), (0, 0, 0, 0))
    ImageDraw.Draw(im).text((4 - b[0], 4 - b[1]), s, font=f, fill=fill)
    k = round(im.height * lean)
    wide = Image.new("RGBA", (im.width + k, im.height), (0, 0, 0, 0))
    wide.paste(im, (0, 0))
    return wide.transform(wide.size, Image.AFFINE, (1, lean, -k, 0, 1, 0), Image.BICUBIC)


def put(canvas, im, x, y):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    layer.paste(im, (round(x - im.width / 2), round(y - im.height / 2)))
    canvas.alpha_composite(layer)


def scale(name, top, major, minor, red_from, big, notes, window):
    im = Image.new("RGBA", (PX * SS, PX * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    n = round(top / minor)
    for i in range(n + 1):
        v = i * minor
        f = v / top
        main = abs(v / major - round(v / major)) < 1e-6
        mid = abs(v / (major / 2) - round(v / (major / 2))) < 1e-6
        r0 = 0.655 if main else (0.695 if mid else 0.725)
        col = (255, 70, 56, 255) if f >= red_from - 1e-6 else (240, 244, 250, 255 if main else 200)
        d.line([at(f, r0), at(f, 0.765)], fill=col, width=round(R * (0.022 if main else 0.011)))
        if main:
            put(im, lettering(str(round(v)), R * big, col), *at(f, 0.52))
            d = ImageDraw.Draw(im)
    if window:   # the digital readout's window
        x, y0, y1 = 0.345 * R, 0.36 * R, 0.68 * R
        d.rounded_rectangle((C - x, C + y0, C + x, C + y1), 0.05 * R, fill=(4, 7, 10, 235), outline=(120, 130, 145, 255), width=round(R * 0.010))
    for s, y, size, col in notes:
        put(im, lettering(s, R * size, col), C, C + y * R)
    im.resize((PX, PX), Image.LANCZOS).save(OUT + name)


SEG = {0: "abcdef", 1: "bc", 2: "abged", 3: "abgcd", 4: "fgbc", 5: "afgcd", 6: "afgedc", 7: "abc", 8: "abcdefg", 9: "abcdfg"}


def digits():
    """0 to 9 and, last, all the segments (drawn dim behind them)."""
    w, h, k = 96, 144, 4
    sheet = Image.new("RGBA", (w * 11, h), (0, 0, 0, 0))
    for n in range(11):
        im = Image.new("L", (w * k, h * k), 0)
        d = ImageDraw.Draw(im)
        x0, x1, y0, ym, y1, t = 26 * k, 74 * k, 18 * k, 72 * k, 126 * k, 7 * k
        g = 2.2 * k

        def bar(p, q):
            if p[1] == q[1]:
                a, b, y = p[0] + g, q[0] - g, p[1]
                d.polygon([(a, y), (a + t, y - t), (b - t, y - t), (b, y), (b - t, y + t), (a + t, y + t)], fill=255)
            else:
                a, b, x = p[1] + g, q[1] - g, p[0]
                d.polygon([(x, a), (x + t, a + t), (x + t, b - t), (x, b), (x - t, b - t), (x - t, a + t)], fill=255)
        where = {"a": ((x0, y0), (x1, y0)), "b": ((x1, y0), (x1, ym)), "c": ((x1, ym), (x1, y1)), "d": ((x0, y1), (x1, y1)),
                 "e": ((x0, ym), (x0, y1)), "f": ((x0, y0), (x0, ym)), "g": ((x0, ym), (x1, ym))}
        for s in SEG[8 if n == 10 else n]:
            bar(*where[s])
        im = im.transform(im.size, Image.AFFINE, (1, 0.10, -0.10 * h * k / 2, 0, 1, 0), Image.BICUBIC).resize((w, h), Image.LANCZOS)
        if n < 10:
            glow = im.filter(ImageFilter.GaussianBlur(6)).point(lambda v: round(v * 0.55))
            im = Image.composite(im, glow, im.point(lambda v: 255 if v > 90 else 0))
        cell = Image.new("RGBA", (w, h), (255, 255, 255, 0))
        cell.putalpha(im)
        sheet.paste(cell, (w * n, 0))
    sheet.save(OUT + "digits.png")


def main():
    src = sys.argv[1] + "/"
    os.makedirs(OUT, exist_ok=True)
    # The gauge on a soft shadow of its own, short enough for the screen's corner
    # (game.gd's DASH_EDGE, 10 px = 24 here).
    g = Image.open(src + "gauge.png").convert("RGBA")
    pad = 48
    base = Image.new("RGBA", (PX + 2 * pad, PX + 2 * pad), (0, 0, 0, 0))
    sh = Image.new("L", base.size, 0)
    ImageDraw.Draw(sh).ellipse((pad + 9, pad + 13, PX + pad - 9, PX + pad - 5), fill=170)
    base.putalpha(sh.filter(ImageFilter.GaussianBlur(6)))
    base.alpha_composite(g, (pad, pad))
    # The dark face lets the road through (D-927); the bezel stays solid.
    big = Image.new("L", (base.width * SS, base.height * SS), 255)
    m, r = base.width * SS / 2, 0.872 * R
    ImageDraw.Draw(big).ellipse((m - r, m - r, m + r, m + r), fill=round(255 * FACE_ALPHA))
    base.putalpha(ImageChops.multiply(base.split()[3], big.resize(base.size, Image.LANCZOS)))
    base.save(OUT + "gauge.png")
    for n in ("needle", "hub", "lamp_off", "lamp_on"):
        Image.open(src + n + ".png").convert("RGBA").save(OUT + n + ".png")
    shadow = Image.new("RGBA", (768, 96), (0, 0, 0, 0))
    shadow.putalpha(Image.open(src + "needle.png").split()[3].filter(ImageFilter.GaussianBlur(5)).point(lambda v: round(v * 0.6)))
    shadow.save(OUT + "needle_shadow.png")
    # The glass: a crescent of sky across the upper left.
    k = PX * SS
    a = Image.new("L", (k, k), 0)
    ImageDraw.Draw(a).ellipse((C - 0.86 * R, C - 0.86 * R, C + 0.86 * R, C + 0.86 * R), fill=255)
    cut = Image.new("L", (k, k), 0)
    ImageDraw.Draw(cut).ellipse((C - 0.95 * R, C - 0.42 * R, C + 1.55 * R, C + 2.1 * R), fill=255)
    a.paste(0, (0, 0), cut)
    fade = Image.linear_gradient("L").resize((k, k)).point(lambda v: max(0, 74 - round(v * 0.45)))
    zero = Image.new("L", (k, k), 0)
    a = Image.composite(fade, zero, a).resize((PX, PX), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.2))
    glass = Image.new("RGBA", (PX, PX), (225, 236, 255, 0))
    glass.putalpha(a)
    glass.save(OUT + "glass.png")
    soft = (176, 186, 202, 255)
    scale("tacho.png", 8, 1, 0.25, 7 / 8, 0.17, [("RPM", 0.47, 0.115, (240, 244, 250, 255)), ("x1000", 0.61, 0.085, soft)], False)
    scale("speedo.png", 220, 40, 10, 2.0, 0.135, [("MPH", 0.775, 0.085, soft)], True)
    digits()
    # The shifter: H and L on the plate, the one it is in lit.
    frames = [Image.open(f"{src}shift_{i}.png").convert("RGBA") for i in range(9)]
    box = [min(f.getbbox()[0] for f in frames) - 6, min(f.getbbox()[1] for f in frames) - 6,
           max(f.getbbox()[2] for f in frames) + 6, max(f.getbbox()[3] for f in frames) + 10]
    w, h = box[2] - box[0], box[3] - box[1]
    sheet = Image.new("RGBA", (w * 9, h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        f = f.crop(box)
        for s, y, lit in (("H", 0.30, i < 4), ("L", 0.80, i > 4)):
            x = w * 0.80
            if lit:
                glow = Image.new("RGBA", f.size, (255, 170, 40, 0))
                m = Image.new("RGBA", f.size, (0, 0, 0, 0))
                put(m, lettering(s, h * 0.125, (255, 255, 255, 255)), x, h * y)
                glow.putalpha(m.split()[3].filter(ImageFilter.GaussianBlur(7)))
                f.alpha_composite(glow)
            put(f, lettering(s, h * 0.125, (255, 214, 120, 255) if lit else (92, 98, 110, 255)), x, h * y)
        back = Image.new("RGBA", f.size, (0, 0, 0, 0))
        back.putalpha(Image.composite(Image.new("L", f.size, 150), Image.new("L", f.size, 0), f.split()[3]).filter(ImageFilter.GaussianBlur(5)))
        back.alpha_composite(f)
        sheet.paste(back, (w * i, 0))
    sheet.save(OUT + "shifter.png")
    print("shifter cell", w, h)


if __name__ == "__main__":
    main()
