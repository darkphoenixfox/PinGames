"""A game's DMD logo as lettering (D-807): its title's two words as dots, one
over the other, each with a colour ramp from the game's logo and a one-dot
outline like the logo's frame. Used when the logo, shrunk to 32 dots, can't be
read.

Usage: python scripts/tools/make_dmd_wordmark.py <game> <font.ttf>
       (the game's words and colours are in WORDMARKS below)
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))

# per game: [(word, ramp top..bottom)], outline colour, dots high per word
WORDMARKS = {
    "breakout": ([("TILT", [(255, 220, 100), (255, 150, 30), (214, 88, 18)]),
                  ("BREAKER", [(120, 255, 240), (60, 190, 235), (180, 100, 255)])],
                 (30, 110, 140), 13),
    "racer": ([("TURBO", [(230, 120, 255), (255, 70, 170), (255, 120, 60)]),
               ("RUN", [(255, 90, 140), (255, 150, 40), (255, 235, 90)])],
              (150, 165, 200), 13),
}


def word_mask(text, font_path, height):
    size = height * 2
    while size > 5:
        f = ImageFont.truetype(font_path, size)
        im = Image.new("L", (600, 120), 0)
        d = ImageDraw.Draw(im)
        d.fontmode = "1"
        d.text((6, 6), text, font=f, fill=255)
        bb = im.getbbox()
        if bb[3] - bb[1] <= height:
            return im.crop(bb).point(lambda v: 255 if v > 127 else 0)
        size -= 1
    raise SystemExit("font too big")


def coloured(mask, ramp, outline):
    w, h = mask.size
    out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    solid = Image.new("RGBA", mask.size, outline + (255,))
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            out.paste(solid, (1 + dx, 1 + dy), mask)
    grad = Image.new("RGBA", mask.size)
    gd = ImageDraw.Draw(grad)
    n = len(ramp) - 1
    for y in range(h):
        t = y / max(1, h - 1) * n
        i = min(int(t), n - 1)
        k = t - i
        a, b = ramp[i], ramp[i + 1]
        gd.line([(0, y), (w, y)], fill=tuple(round(a[j] + (b[j] - a[j]) * k) for j in range(3)) + (255,))
    out.paste(grad, (1, 1), mask)
    return out


def main():
    game, font_path = sys.argv[1], sys.argv[2]
    words, outline, height = WORDMARKS[game]
    parts = [coloured(word_mask(t, font_path, height), ramp, outline) for t, ramp in words]
    w = max(p.width for p in parts)
    h = sum(p.height for p in parts)
    if h > 32:
        raise SystemExit("too tall: %d" % h)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    y = 0
    for p in parts:
        out.alpha_composite(p, ((w - p.width) // 2, y))
        y += p.height
    dst = os.path.join(ROOT, "assets", "textures", game, "dmd_logo.png")
    out.save(dst)
    print(dst, out.size)


if __name__ == "__main__":
    main()
