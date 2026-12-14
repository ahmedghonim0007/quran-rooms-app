import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.expanduser('~/dev/quran_rooms/assets/hadith/card_parchment.png')
W, H, R = 900, 600, 34
GOLD = (196, 158, 92)
GOLD_HI = (240, 216, 160)
GOLD_LO = (132, 96, 40)


def noise(size, sigma, seed, blur=1.0):
    rng = np.random.default_rng(seed)
    a = rng.normal(0, sigma, (size[1], size[0]))
    img = Image.fromarray(((a - a.min()) / (a.max() - a.min()) * 255).astype(np.uint8))
    return img.filter(ImageFilter.GaussianBlur(blur))


def rosette(s, petals=16):
    img = Image.new('L', (s, s), 0)
    d = ImageDraw.Draw(img)
    c = s / 2
    w1 = max(2, int(s * 0.02))
    d.ellipse([c - s * .47, c - s * .47, c + s * .47, c + s * .47], outline=255, width=w1)
    d.ellipse([c - s * .14, c - s * .14, c + s * .14, c + s * .14], outline=255, width=w1)
    for i in range(petals):
        a = 2 * math.pi * i / petals
        r0, r1 = s * .20, s * .34
        px, py = c + r0 * math.cos(a), c + r0 * math.sin(a)
        qx, qy = c + r1 * math.cos(a), c + r1 * math.sin(a)
        t = s * .035
        d.polygon([(px, py), (qx + t * math.cos(a + 1.57), qy + t * math.sin(a + 1.57)),
                   (qx - t * math.cos(a + 1.57), qy - t * math.sin(a + 1.57))], fill=255)
    return img


def gold_grad(size):
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    t = np.clip((xx / w) * .5 + (yy / h) * .5, 0, 1)[..., None]
    lo, mid, hi = (np.array(c, np.float32) for c in (GOLD_LO, GOLD, GOLD_HI))
    a = np.where(t < .5, lo + (mid - lo) * (t / .5), mid + (hi - mid) * ((t - .5) / .5))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGB')


canvas = Image.new('RGBA', (W, H), (0, 0, 0, 0))

# ---- parchment: warm paper, fine grain, a few long fibres, lit from the top
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
base = np.zeros((H, W, 3), np.float32)
base[:, :] = (246, 235, 208)
grain = (np.array(noise((W, H), 12, 5), np.float32) - 127) * .10
coarse = (np.array(noise((W, H), 30, 9).filter(ImageFilter.GaussianBlur(9)), np.float32) - 127) * .22
base = np.clip(base + (grain + coarse)[..., None], 0, 255)
light = (1.06 - .16 * (yy / H))[..., None]
base = np.clip(base * light, 0, 255)
cx, cy = W / 2, H / 2
r = np.sqrt(((xx - cx) / (W * .85)) ** 2 + ((yy - cy) / (H * .85)) ** 2)
base = np.clip(base * np.clip(1 - .18 * np.clip(r - .5, 0, 2) ** 1.5, .6, 1)[..., None], 0, 255)
paper = Image.fromarray(base.astype(np.uint8), 'RGB').convert('RGBA')

mask = Image.new('L', (W, H), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, W - 1, H - 1], radius=R, fill=255)
canvas.paste(paper, (0, 0), mask)

gg = gold_grad((W, H))
d = ImageDraw.Draw(canvas)
# the double hairline frame
for inset, wid in ((15, 4), (26, 2)):
    d.rounded_rectangle([inset, inset, W - inset, H - inset], radius=R - inset // 2, outline=GOLD + (235,), width=wid)

# the four corner ornaments
ros = rosette(120, 14)
for (px, py) in ((34, 34), (W - 34 - 74, 34), (34, H - 34 - 74), (W - 34 - 74, H - 34 - 74)):
    m = ros.resize((74, 74), Image.LANCZOS)
    canvas.paste(gg.crop((px, py, px + 74, py + 74)), (px, py), m)

# a small divider ornament in the middle bottom
div = rosette(90, 8).resize((64, 64), Image.LANCZOS)
canvas.paste(gg.crop((W // 2 - 32, H - 92, W // 2 + 32, H - 28)), (W // 2 - 32, H - 92), div)

# the outer shadow line inside the edge
sh = Image.new('L', (W, H), 0)
ImageDraw.Draw(sh).rounded_rectangle([1, 1, W - 2, H - 2], radius=R, outline=90, width=3)
sh = sh.filter(ImageFilter.GaussianBlur(3))
canvas.paste(Image.new('RGBA', (W, H), (120, 90, 40, 255)), (0, 0), sh)

canvas.save(OUT, optimize=True)
print(OUT, os.path.getsize(OUT), canvas.size)
