import os, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

FONT = os.path.expanduser('~/dev/quran_rooms/assets/fonts/Amiri-Bold.ttf')
OUT = os.path.expanduser('~/dev/quran_rooms/assets/hadith/covers')
os.makedirs(OUT, exist_ok=True)

W, H = 700, 960
BOOK = (72, 40, 612, 900)        # cover face
PAGE = (44, 46, 76, 894)         # page block on the left edge
SPINE = (604, 40, 664, 900)      # spine on the right edge
GOLD = (214, 178, 104)
GOLD_HI = (247, 226, 170)
GOLD_LO = (140, 106, 46)


def noise(size, sigma=14, seed=1):
    rng = np.random.default_rng(seed)
    a = rng.normal(0, sigma, (size[1], size[0]))
    img = Image.fromarray(((a - a.min()) / (a.max() - a.min()) * 255).astype(np.uint8))
    return img.filter(ImageFilter.GaussianBlur(1.2))


def leather(color, size, seed=1):
    w, h = size
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[:, :] = color
    # a soft grain: two scales of noise
    fine = np.array(noise(size, 11, seed), dtype=np.float32) - 127
    coarse = np.array(noise(size, 30, seed + 7).filter(ImageFilter.GaussianBlur(6)), dtype=np.float32) - 127
    g = (fine * 0.10 + coarse * 0.35)[..., None]
    base = np.clip(base + g, 0, 255)
    # lighting: top-left lit, bottom-right in shadow
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    light = 1.22 - 0.42 * ((xx / w) * 0.55 + (yy / h) * 0.75)
    base = np.clip(base * light[..., None], 0, 255)
    # vignette
    cx, cy = w / 2, h / 2
    r = np.sqrt(((xx - cx) / (w * 0.75)) ** 2 + ((yy - cy) / (h * 0.75)) ** 2)
    vig = np.clip(1.0 - 0.35 * np.clip(r - 0.55, 0, 2) ** 1.4, 0.55, 1.0)
    base = np.clip(base * vig[..., None], 0, 255)
    return Image.fromarray(base.astype(np.uint8), 'RGB')


def gold_grad(size, diag=True):
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    t = ((xx / max(w - 1, 1)) * 0.55 + (yy / max(h - 1, 1)) * 0.45) if diag else (yy / max(h - 1, 1))
    lo = np.array(GOLD_LO, dtype=np.float32)
    mid = np.array(GOLD, dtype=np.float32)
    hi = np.array(GOLD_HI, dtype=np.float32)
    t = np.clip(t, 0, 1)[..., None]
    a = np.where(t < 0.5, lo + (mid - lo) * (t / 0.5), mid + (hi - mid) * ((t - 0.5) / 0.5))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGB')


def paste_mask(dst, color_img, mask, xy=(0, 0)):
    dst.paste(color_img, (xy[0], xy[1]), mask)


def frame(draw_layer, box, radius, width, hi, lo, gold_img, gold_box):
    """A raised gold frame: gold fill, a lit edge up-left and a shadow down-right."""
    x0, y0, x1, y1 = box
    m = Image.new('L', gold_img.size, 0)
    md = ImageDraw.Draw(m)
    md.rounded_rectangle([x0, y0, x1, y1], radius=radius, outline=255, width=width)
    # emboss: shift the mask to light the up-left edge and shade the down-right one
    sh = m.transform(m.size, Image.AFFINE, (1, 0, 2, 0, 1, 2))
    sl = m.transform(m.size, Image.AFFINE, (1, 0, -2, 0, 1, -2))
    return m, sh, sl


def rosette(size, petals=16, seed=3):
    """An arabesque medallion: two gold rings with a ring of small petals
    between them and a dot at the centre. Outline only, so the leather shows
    through it the way a tooled ornament does."""
    s = size
    img = Image.new('L', (s, s), 0)
    d = ImageDraw.Draw(img)
    c = s / 2
    w1 = max(2, int(s * 0.014))
    d.ellipse([c - s * 0.47, c - s * 0.47, c + s * 0.47, c + s * 0.47], outline=255, width=w1)
    d.ellipse([c - s * 0.40, c - s * 0.40, c + s * 0.40, c + s * 0.40], outline=255, width=max(1, w1 - 1))
    d.ellipse([c - s * 0.14, c - s * 0.14, c + s * 0.14, c + s * 0.14], outline=255, width=w1)
    d.ellipse([c - s * 0.045, c - s * 0.045, c + s * 0.045, c + s * 0.045], fill=255)
    for i in range(petals):
        a = 2 * math.pi * i / petals
        r0, r1 = s * 0.20, s * 0.345
        px, py = c + r0 * math.cos(a), c + r0 * math.sin(a)
        qx, qy = c + r1 * math.cos(a), c + r1 * math.sin(a)
        t = s * 0.035
        d.polygon([(px, py),
                   (qx + t * math.cos(a + 1.57), qy + t * math.sin(a + 1.57)),
                   (qx - t * math.cos(a + 1.57), qy - t * math.sin(a + 1.57))], fill=255)
    return img.filter(ImageFilter.GaussianBlur(s * 0.004))


def cover(color, title, author, out, seed=1):
    canvas = Image.new('RGBA', (W, H), (0, 0, 0, 0))

    # ---- the shadow on the shelf
    sh = Image.new('L', (W, H), 0)
    ImageDraw.Draw(sh).ellipse([30, H - 70, W - 20, H - 6], fill=150)
    sh = sh.filter(ImageFilter.GaussianBlur(16))
    canvas.paste(Image.new('RGBA', (W, H), (0, 0, 0, 255)), (0, 0), sh)

    # ---- page block on the left edge
    pw = PAGE[2] - PAGE[0]
    ph = PAGE[3] - PAGE[1]
    pages = np.zeros((ph, pw, 3), dtype=np.float32)
    pages[:, :] = (238, 228, 205)
    for i in range(ph):
        if i % 4 == 0:
            pages[i, :] *= 0.86
    pages = np.clip(pages * (1.12 - 0.55 * (np.arange(pw)[None, :] / pw))[..., None], 0, 255)
    pimg = Image.fromarray(pages.astype(np.uint8), 'RGB')
    mask = Image.new('L', (pw, ph), 255)
    canvas.paste(pimg, (PAGE[0], PAGE[1]), mask)

    # ---- the cover face
    bw = BOOK[2] - BOOK[0]
    bh = BOOK[3] - BOOK[1]
    face = leather(color, (bw, bh), seed).convert('RGBA')
    fmask = Image.new('L', (bw, bh), 255)
    d = ImageDraw.Draw(fmask)
    d.rounded_rectangle([0, 0, bw - 1, bh - 1], radius=4, fill=255)
    canvas.paste(face, (BOOK[0], BOOK[1]), fmask)

    gimg = gold_grad((W, H))

    # ---- the gold frames: a wide one outside, a hairline inside
    for box, rad, wid in (( (BOOK[0] + 26, BOOK[1] + 26, BOOK[2] - 26, BOOK[3] - 26), 6, 6),
                          ((BOOK[0] + 42, BOOK[1] + 42, BOOK[2] - 42, BOOK[3] - 42), 3, 2)):
        m, shift_hi, shift_lo = frame(None, box, rad, wid, GOLD_HI, GOLD_LO, gimg, (0, 0, W, H))
        canvas.paste(gimg, (0, 0), m)
        # bevel: the frame sits raised, lit up-left and shaded down-right
        ed = ImageDraw.Draw(canvas)
        x0, y0, x1, y1 = box
        ed.line([(x0, y0), (x1, y0)], fill=(255, 246, 214, 120), width=1)
        ed.line([(x0, y0), (x0, y1)], fill=(255, 246, 214, 120), width=1)
        ed.line([(x1, y0), (x1, y1)], fill=(30, 18, 4, 150), width=1)
        ed.line([(x0, y1), (x1, y1)], fill=(30, 18, 4, 150), width=1)

    # ---- the corner rosettes and a central medallion
    ros = rosette(150, 12, seed)
    for (px, py) in ((BOOK[0] + 40, BOOK[1] + 40), (BOOK[2] - 126, BOOK[1] + 40),
                     (BOOK[0] + 40, BOOK[3] - 126), (BOOK[2] - 126, BOOK[3] - 126)):
        r = ros.resize((86, 86), Image.LANCZOS)
        canvas.paste(gimg.crop((px, py, px + 86, py + 86)), (px, py), r)
    med = rosette(260, 20, seed + 2)
    mx, my = BOOK[0] + bw // 2 - 130, BOOK[3] - 330
    canvas.paste(gimg.crop((mx, my, mx + 260, my + 260)), (mx, my), med)

    # ---- the title, in gold with a soft shadow under the letters
    size = 96 if len(title) <= 12 else 78
    font = ImageFont.truetype(FONT, size)
    words = title.split(' ')
    lines = [title] if len(title) <= 12 else [' '.join(words[:1]), ' '.join(words[1:])]
    tm = Image.new('L', (bw, bh), 0)
    td = ImageDraw.Draw(tm)
    y = 210
    for ln in lines:
        bb = td.textbbox((0, 0), ln, font=font, direction='rtl', language='ar')
        tw, th = bb[2] - bb[0], bb[3] - bb[1]
        td.text(((bw - tw) / 2 - bb[0], y - bb[1]), ln, font=font, fill=255, direction='rtl', language='ar')
        y += int(th * 1.45)
    # shadow then gold, clipped to the cover
    shadow = tm.filter(ImageFilter.GaussianBlur(2.2)).transform(tm.size, Image.AFFINE, (1, 0, 1.5, 0, 1, 2.5))
    canvas.paste(Image.new('RGBA', (bw, bh), (20, 12, 4, 170)), (BOOK[0], BOOK[1]), shadow)
    tg = gold_grad((bw, bh), diag=False).convert('RGBA')
    canvas.paste(tg, (BOOK[0], BOOK[1]), tm)

    # ---- the author, small, under the title
    f2 = ImageFont.truetype(FONT, 34)
    am = Image.new('L', (bw, bh), 0)
    ad = ImageDraw.Draw(am)
    bb = ad.textbbox((0, 0), author, font=f2, direction='rtl', language='ar')
    ad.text(((bw - (bb[2] - bb[0])) / 2 - bb[0], y + 40 - bb[1]), author, font=f2, fill=235, direction='rtl', language='ar')
    canvas.paste(gimg.crop((BOOK[0], BOOK[1], BOOK[0] + bw, BOOK[1] + bh)), (BOOK[0], BOOK[1]), am)

    # ---- the spine on the right, in shadow, with raised bands
    sw = SPINE[2] - SPINE[0]
    spine = leather(tuple(int(c * 0.72) for c in color), (sw, bh), seed + 4).convert('RGBA')
    smask = Image.new('L', (sw, bh), 255)
    ImageDraw.Draw(smask).rounded_rectangle([0, 0, sw - 1, bh - 1], radius=4, fill=255)
    canvas.paste(spine, (SPINE[0], SPINE[1]), smask)
    layer = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(layer)
    for i in range(5):
        by = BOOK[1] + 70 + i * (bh - 160) // 5
        sd.rectangle([SPINE[0] + 2, by, SPINE[2] - 2, by + 10], fill=(0, 0, 0, 70))
        sd.line([SPINE[0] + 2, by, SPINE[2] - 2, by], fill=(255, 240, 200, 80), width=1)
        sd.line([SPINE[0] + 2, by + 10, SPINE[2] - 2, by + 10], fill=(0, 0, 0, 120), width=1)
    sd.line([SPINE[0] + 3, BOOK[1] + 40, SPINE[2] - 3, BOOK[1] + 40], fill=GOLD + (220,), width=2)
    sd.line([SPINE[0] + 3, BOOK[3] - 40, SPINE[2] - 3, BOOK[3] - 40], fill=GOLD + (220,), width=2)
    canvas = Image.alpha_composite(canvas, layer)

    # ---- the inner shadow where the cover meets the spine
    grad = Image.new('L', (36, bh), 0)
    gd = ImageDraw.Draw(grad)
    for x in range(36):
        gd.line([(x, 0), (x, bh)], fill=int(120 * (1 - x / 36)))
    canvas.paste(Image.new('RGBA', (36, bh), (0, 0, 0, 255)), (SPINE[0] - 36, BOOK[1]), grad)
    # the fold between the page block and the cover
    fold = Image.new('L', (10, bh), 0)
    fd = ImageDraw.Draw(fold)
    for x in range(10):
        fd.line([(x, 0), (x, bh)], fill=int(150 * (x / 9)))
    canvas.paste(Image.new('RGBA', (10, bh), (0, 0, 0, 255)), (BOOK[0], BOOK[1]), fold)

    canvas.save(out)
    return out


BOOKS = [
    ('bukhari', 'صحيح البخاري', 'البخاري', (94, 26, 26)),
    ('muslim', 'صحيح مسلم', 'مسلم', (26, 74, 46)),
    ('nasai', 'سنن النسائي', 'النسائي', (26, 66, 78)),
    ('abudawud', 'سنن أبي داود', 'أبو داود', (30, 54, 92)),
    ('ibnmajah', 'سنن ابن ماجه', 'ابن ماجه', (104, 66, 32)),
    ('tirmidhi', 'جامع الترمذي', 'الترمذي', (74, 40, 92)),
    ('malik', 'موطأ مالك', 'مالك', (44, 70, 40)),
    ('adabmufrad', 'الأدب المفرد', 'البخاري', (40, 72, 66)),
    ('nawawi', 'الأربعون النووية', 'النووي', (128, 96, 40)),
    ('riyadsalihin', 'رياض الصالحين', 'النووي', (16, 84, 60)),
    ('qudsi', 'الأحاديث القدسية', 'البخاري ومسلم', (58, 46, 96)),
]

if __name__ == '__main__':
    import sys
    only = sys.argv[1:] or None
    for i, (bid, name, author, col) in enumerate(BOOKS):
        if only and bid not in only:
            continue
        p = os.path.join(OUT, bid + '.png')
        cover(col, name, author, p, seed=i * 13 + 3)
        print(bid, os.path.getsize(p))
