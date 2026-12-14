"""The «الأحاديث» tile icon: a hadith volume in the same generated-cover
style as the library (leather, gold frame, corner rosettes, medallion),
rendered without text because at tile size lettering turns to mush.

Run: python3 tool/gen_hadith_icon.py
"""
import os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import gen_covers as G

S = 512
COLOR = (16, 84, 60)          # the green of رياض الصالحين
OUT = os.path.expanduser('~/dev/quran_rooms/assets/icons3d2/hadith.png')


def find_coeffs(pa, pb):
    """Perspective coefficients mapping the quad pa onto the quad pb."""
    m = []
    for (x, y), (u, v) in zip(pb, pa):
        m.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        m.append([0, 0, 0, x, y, 1, -v * x, -v * y])
    a = np.array(m, dtype=np.float64)
    b = np.array(pa, dtype=np.float64).reshape(8)
    return np.linalg.solve(a, b).tolist()


def bright(gimg, k):
    """Lift the gold without bleaching it: red climbs fastest, blue slowest,
    so the metal stays warm instead of turning pale yellow."""
    a = np.array(gimg, dtype=np.float32) * np.array([k, k * 0.97, k * 0.86], dtype=np.float32)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGB')


def face(w, h, seed=5, gold=1.0):
    """A flat cover: leather, double gold frame, four small rosettes and one
    central medallion, sized so nothing overlaps."""
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    img.paste(G.leather(COLOR, (w, h), seed).convert('RGBA'), (0, 0))

    gimg = bright(G.gold_grad((w, h)), gold)
    outer = 7 if gold <= 1.02 else (9 if gold < 1.18 else 12)
    inner = 3 if gold <= 1.02 else (4 if gold < 1.18 else 5)
    for box, rad, wid in (((12, 12, w - 12, h - 12), 5, outer),
                          ((27, 27, w - 27, h - 27), 3, inner)):
        m, _, _ = G.frame(None, box, rad, wid, G.GOLD_HI, G.GOLD_LO, gimg, (0, 0, w, h))
        img.paste(gimg, (0, 0), m)
        d = ImageDraw.Draw(img)
        x0, y0, x1, y1 = box
        d.line([(x0, y0), (x1, y0)], fill=(255, 246, 214, 140), width=1)
        d.line([(x0, y0), (x0, y1)], fill=(255, 246, 214, 140), width=1)
        d.line([(x1, y0), (x1, y1)], fill=(30, 18, 4, 170), width=1)
        d.line([(x0, y1), (x1, y1)], fill=(30, 18, 4, 170), width=1)

    ros = G.rosette(120, 12, seed)
    cs = 52 if gold <= 1.02 else (58 if gold < 1.18 else 60)
    for (px, py) in ((40, 40), (w - 40 - cs, 40), (40, h - 40 - cs), (w - 40 - cs, h - 40 - cs)):
        img.paste(gimg.crop((px, py, px + cs, py + cs)), (px, py), ros.resize((cs, cs), Image.LANCZOS))

    # one medallion, clear of the corner ornaments
    ms = 196 if gold <= 1.02 else (215 if gold < 1.18 else 222)
    med = G.rosette(ms, 18, seed + 2)
    mx, my = (w - ms) // 2, int(h * 0.30)
    img.paste(gimg.crop((mx, my, mx + ms, my + ms)), (mx, my), med)
    inner = G.rosette(74, 8, seed + 5)
    ix, iy = w // 2 - 37, my + ms // 2 - 37
    img.paste(gimg.crop((ix, iy, ix + 74, iy + 74)), (ix, iy), inner)

    # sheen: the light falls from the top-left, the right side falls away
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    sheen = 1.0 + 0.22 * np.exp(-(((xx - w * 0.28) ** 2) / (2 * (w * 0.42) ** 2) +
                                 ((yy - h * 0.18) ** 2) / (2 * (h * 0.45) ** 2)))
    sheen -= 0.20 * np.clip((xx / w - 0.55) / 0.45, 0, 1)
    a = np.array(img, dtype=np.float32)
    a[..., :3] = np.clip(a[..., :3] * sheen[..., None], 0, 255)
    return Image.fromarray(a.astype(np.uint8), 'RGBA')


def main():
    import sys
    gold = float(sys.argv[1]) if len(sys.argv) > 1 else 1.0
    out = sys.argv[2] if len(sys.argv) > 2 else OUT
    bw, bh = 300, 412
    cover = face(bw, bh, 7, gold)

    # a slim page block on the left, as on the shelf covers
    pages = np.zeros((bh, 26, 3), dtype=np.float32)
    pages[:, :] = (236, 226, 203)
    for i in range(bh):
        if i % 4 == 0:
            pages[i, :] *= 0.86
    pages = np.clip(pages * (1.12 - 0.55 * (np.arange(26)[None, :] / 26))[..., None], 0, 255)
    book = Image.new('RGBA', (bw + 26 + 22, bh), (0, 0, 0, 0))
    book.paste(Image.fromarray(pages.astype(np.uint8), 'RGB'), (0, 0))
    book.paste(cover, (26, 0))
    # the spine, in shadow, with raised bands
    spine = G.leather(tuple(int(c * 0.55) for c in COLOR), (22, bh), 11).convert('RGBA')
    book.paste(spine, (26 + bw, 0))
    sd = ImageDraw.Draw(book)
    for i in range(4):
        by = int(bh * (0.16 + i * 0.22))
        sd.rectangle([26 + bw + 3, by, 26 + bw + 18, by + 6], fill=(0, 0, 0, 45))
        sd.line([26 + bw + 3, by, 26 + bw + 18, by], fill=(255, 240, 200, 55), width=1)
    sd.line([26 + bw, 0, 26 + bw, bh], fill=(0, 0, 0, 90), width=1)

    # a slight perspective: the right edge nearer, the top tipping back
    src = book
    w, h = src.size
    quad = [(6, 22), (w - 2, 0), (w - 2, h - 1), (6, h - 24)]   # destination quad
    coeffs = find_coeffs(quad, [(0, 0), (w, 0), (w, h), (0, h)])
    tilted = src.transform((w, h), Image.PERSPECTIVE, coeffs, Image.BICUBIC)

    # shadow under the volume
    shadow = Image.new('L', (w, h), 0)
    ImageDraw.Draw(shadow).polygon([(14, 30), (w, 12), (w, h - 6), (14, h - 20)], fill=170)
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))

    pad = 34
    canvas = Image.new('RGBA', (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    slayer = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    slayer.paste(Image.new('RGBA', (w, h), (0, 0, 0, 255)), (pad + 10, pad + 16), shadow)
    canvas = Image.alpha_composite(canvas, slayer)
    canvas.alpha_composite(tilted, (pad, pad))

    # fill the square with the volume, the way the other tile icons do
    box = canvas.getbbox()
    m = 10
    x0, y0 = max(box[0] - m, 0), max(box[1] - m, 0)
    x1, y1 = min(box[2] + m, canvas.width), min(box[3] + m, canvas.height)
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    side = max(x1 - x0, y1 - y0)
    square = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    square.alpha_composite(canvas, (side // 2 - cx, side // 2 - cy))
    square = square.resize((S, S), Image.LANCZOS)
    square.save(out, optimize=True)
    print(out, os.path.getsize(out), square.size)


if __name__ == '__main__':
    main()
