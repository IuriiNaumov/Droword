import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

MASK = str(Path(__file__).resolve().parent / "quote_mask.png")
ROOT = Path(__file__).resolve().parents[1] / "Droword" / "AlternateIcons"
S = 1024
rng = np.random.default_rng(3)


def hx(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


SRC = Image.open(MASK).convert("L")
SRC = SRC.crop(SRC.getbbox())


def quotes(scale=1.0, angle=0.0, cx=0.5, cy=0.5):
    w = int(S * 0.56 * scale)
    h = int(SRC.height * w / SRC.width)
    q = SRC.resize((w, h), Image.LANCZOS)
    if angle:
        q = q.rotate(angle, resample=Image.BICUBIC, expand=True)
    out = Image.new("L", (S, S), 0)
    out.paste(q, (int(S * cx - q.width / 2), int(S * cy - q.height / 2)))
    return out


def grow(mask, px):
    return mask.filter(ImageFilter.MaxFilter(px * 2 + 1)).filter(ImageFilter.GaussianBlur(1.5)).point(lambda v: 255 if v > 110 else 0)


def fill(color, mask, base):
    base.paste(Image.new("RGB", (S, S), color), (0, 0), mask)
    return base


def star(draw, cx, cy, r, color, points=5, inner=0.48, rot=-90):
    pts = []
    for i in range(points * 2):
        rr = r if i % 2 == 0 else r * inner
        a = math.radians(rot + i * 180 / points)
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    draw.polygon(pts, fill=color)


def sparkle(draw, cx, cy, r, color):
    pts = []
    for i in range(8):
        rr = r if i % 2 == 0 else r * 0.22
        a = math.radians(-90 + i * 45)
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    draw.polygon(pts, fill=color)


def grain(img, amount=10):
    arr = np.asarray(img).astype(np.int16)
    n = rng.normal(0, amount, (S, S, 1))
    return Image.fromarray(np.clip(arr + n, 0, 255).astype(np.uint8))


def sticker():
    img = Image.new("RGB", (S, S), hx("#7A5AF8"))
    q = quotes(1.15, 8, 0.5, 0.52)
    border = grow(q, 34)
    shadow = ImageChops.offset(border, 0, 22)
    fill(hx("#5536D6"), shadow, img)
    fill((255, 255, 255), border, img)
    fill(hx("#16161D"), q, img)
    d = ImageDraw.Draw(img)
    star(d, 800, 230, 92, (255, 255, 255))
    star(d, 800, 230, 66, hx("#FFC83D"))
    sparkle(d, 190, 830, 64, (255, 255, 255))
    sparkle(d, 190, 830, 46, hx("#FF7AB6"))
    return img


def bauhaus():
    img = Image.new("RGB", (S, S), hx("#F4EBDD"))
    d = ImageDraw.Draw(img)
    d.pieslice((-260, 520, 500, 1280), 270, 360, fill=hx("#FFC83D"))
    d.rectangle((640, 0, 1024, 300), fill=hx("#2F55D4"))
    for x, color in ((300, hx("#E8412C")), (640, hx("#16161D"))):
        r = 150
        d.ellipse((x - r, 330, x + r, 330 + 2 * r), fill=color)
        d.polygon([(x - r, 330 + r), (x - r + 40, 760), (x + 20, 330 + 2 * r - 10)], fill=color)
    return img


def riso():
    paper = Image.new("RGB", (S, S), hx("#F6F1E7"))
    pink = np.asarray(quotes(1.25, 0, 0.5, 0.5)).astype(float) / 255
    blue = np.asarray(quotes(1.25, 0, 0.53, 0.535)).astype(float) / 255
    yy, xx = np.mgrid[0:S, 0:S]
    dots = ((np.sin(xx / 6.0) * np.sin(yy / 6.0)) > -0.2).astype(float)
    arr = np.asarray(paper).astype(float) / 255
    pc = np.array(hx("#FF4F9A")) / 255
    bc = np.array(hx("#2B5BFF")) / 255
    arr = arr * (1 - blue[..., None] * dots[..., None] * (1 - bc))
    arr = arr * (1 - pink[..., None] * (1 - pc))
    img = Image.fromarray((arr * 255).astype(np.uint8))
    return grain(img, 14)


def comic():
    img = Image.new("RGB", (S, S), hx("#FFD43B"))
    d = ImageDraw.Draw(img)
    for y in range(0, S + 40, 40):
        for x in range(0, S + 40, 40):
            r = 4 + 10 * (y / S)
            d.ellipse((x - r + (y // 40 % 2) * 20, y - r, x + r + (y // 40 % 2) * 20, y + r), fill=hx("#FFB000"))
    d.rounded_rectangle((150, 190, 874, 740), radius=200, fill=(22, 22, 29))
    d.polygon([(300, 700), (230, 900), (470, 720)], fill=(22, 22, 29))
    d.rounded_rectangle((176, 216, 848, 714), radius=176, fill=(255, 255, 255))
    d.polygon([(318, 690), (270, 840), (448, 700)], fill=(255, 255, 255))
    fill(hx("#16161D"), quotes(0.95, 0, 0.5, 0.45), img)
    return img


def cropped():
    img = Image.new("RGB", (S, S), hx("#C8F560"))
    fill(hx("#7A5AF8"), quotes(2.5, 0, 0.56, 0.6), img)
    return img


def denim():
    yy, xx = np.mgrid[0:S, 0:S]
    twill = (np.sin((xx + yy) / 3.2) * 0.5 + 0.5) * 0.16
    n = ndimage.gaussian_filter(rng.normal(0, 1, (S, S)), 1.2) * 0.06
    base = np.array(hx("#2E4E86")) / 255
    arr = base * (0.82 + twill + n)[..., None]
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    q = quotes(1.15, -6)
    patch = grow(q, 26)
    fill(hx("#E9DFC9"), patch, img)
    fill(hx("#16161D"), q, img)
    edge = np.asarray(grow(q, 13)).astype(bool) & ~np.asarray(grow(q, 9)).astype(bool)
    dash = ((xx + yy) // 18) % 2 == 0
    stitch = Image.fromarray(((edge & dash) * 255).astype(np.uint8))
    fill(hx("#F08A24"), stitch, img)
    return img


def checker():
    yy, xx = np.mgrid[0:S, 0:S]
    k = 128
    wx = xx + 26 * np.sin(yy / 90)
    wy = yy + 26 * np.sin(xx / 90)
    on = ((wx // k + wy // k) % 2 == 0)
    a = np.array(hx("#B9A6FF"))
    b = np.array(hx("#EDE7FF"))
    img = Image.fromarray(np.where(on[..., None], a, b).astype(np.uint8))
    q = quotes(1.2)
    fill(hx("#16161D"), grow(q, 22), img)
    fill(hx("#FF5FA2"), q, img)
    return img


def papercut():
    img = Image.new("RGB", (S, S), hx("#FFE7DA"))
    layers = [("#FFB59A", 1.55), ("#FF8A6B", 1.3), ("#F2483D", 1.05), ("#16161D", 0.82)]
    for color, sc in layers:
        q = quotes(sc)
        sh = ImageChops.offset(q, 0, 14).filter(ImageFilter.GaussianBlur(10))
        img = Image.composite(Image.new("RGB", (S, S), hx("#B4433A")), img, sh.point(lambda v: int(v * 0.35)))
        fill(hx(color), q, img)
    return img


def aura():
    yy, xx = np.mgrid[0:S, 0:S] / S
    arr = np.zeros((S, S, 3))
    blobs = [((0.25, 0.25), "#FF7A1A", 0.45), ((0.8, 0.3), "#FF5FA2", 0.42), ((0.45, 0.85), "#7A5AF8", 0.55), ((0.9, 0.9), "#3D6BFF", 0.4)]
    weight = np.zeros((S, S))
    for (cx, cy), c, r in blobs:
        w = np.exp(-((xx - cx) ** 2 + (yy - cy) ** 2) / (r * r * 0.5))
        arr += w[..., None] * np.array(hx(c)) / 255
        weight += w
    arr = arr / (weight[..., None] + 0.15) + 0.12 * (1 - weight[..., None] / weight.max())
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    img = grain(img, 12)
    fill((255, 255, 255), quotes(1.1), img)
    return img


def ledmatrix():
    img = Image.new("RGB", (S, S), hx("#0B0B12"))
    q = np.asarray(quotes(1.2)).astype(float) / 255
    glow = Image.new("RGB", (S, S), (0, 0, 0))
    d = ImageDraw.Draw(img)
    g = ImageDraw.Draw(glow)
    step = 38
    for y in range(step // 2, S, step):
        for x in range(step // 2, S, step):
            on = q[y, x] > 0.5
            r = 13
            if on:
                g.ellipse((x - r - 8, y - r - 8, x + r + 8, y + r + 8), fill=hx("#7CFF6B"))
                d.ellipse((x - r, y - r, x + r, y + r), fill=hx("#C9FFB8"))
            else:
                d.ellipse((x - r, y - r, x + r, y + r), fill=hx("#171A22"))
    glow = glow.filter(ImageFilter.GaussianBlur(18))
    return ImageChops.add(img, glow.point(lambda v: int(v * 0.7)))


def owl():
    img = Image.new("RGB", (S, S), hx("#58CC02"))
    q = quotes(1.2, 0, 0.5, 0.48)
    fill(hx("#46A302"), ImageChops.offset(q, 0, 30), img)
    fill((255, 255, 255), q, img)
    d = ImageDraw.Draw(img)
    for cx, cy, r in ((815, 215, 70), (215, 820, 52)):
        star(d, cx, cy + 10, r, hx("#E5A400"))
        star(d, cx, cy, r, hx("#FFC800"))
    return img


def pixel():
    cells = 32
    img = Image.new("RGB", (cells, cells), hx("#E03131"))
    q = quotes(1.15).resize((cells, cells), Image.BOX).point(lambda v: 255 if v > 110 else 0)
    outline = q.filter(ImageFilter.MaxFilter(3))
    shadow = ImageChops.offset(outline, 1, 1)
    fill_small = lambda color, m: img.paste(Image.new("RGB", (cells, cells), color), (0, 0), m)
    fill_small(hx("#8E1414"), shadow)
    fill_small(hx("#16161D"), outline)
    fill_small((255, 255, 255), q)
    shine = ImageChops.multiply(q, ImageChops.offset(q, 1, 1).point(lambda v: 255 - v))
    fill_small(hx("#FFD6D6"), shine)
    d = ImageDraw.Draw(img)
    for x, y in ((26, 5), (5, 26)):
        d.point([(x, y - 1), (x - 1, y), (x, y), (x + 1, y), (x, y + 1)], fill=hx("#FFD43B"))
    for y in range(29, 32):
        for x in range(cells):
            if (x + y) % 2 == 0:
                d.point((x, y), fill=hx("#B71E1E"))
    return img.resize((S, S), Image.NEAREST)


def pride():
    colors = ["#E40303", "#FF8C00", "#FFED00", "#008026", "#24408E", "#732982"]
    yy, xx = np.mgrid[0:S, 0:S]
    band = ((yy + 34 * np.sin(xx / 150.0)) / (S / 6)).astype(int).clip(0, 5)
    arr = np.array([hx(c) for c in colors])[band]
    img = Image.fromarray(arr.astype(np.uint8))
    q = quotes(1.12, 6, 0.5, 0.5)
    border = grow(q, 30)
    fill(hx("#16161D"), ImageChops.offset(border, 0, 18), img)
    fill((255, 255, 255), border, img)
    fill(hx("#16161D"), q, img)
    return img


ICONS = {
    "Sticker": sticker,
    "Bauhaus": bauhaus,
    "Riso": riso,
    "Comic": comic,
    "Closeup": cropped,
    "Denim": denim,
    "Checker": checker,
    "Paper": papercut,
    "Aura": aura,
    "LED": ledmatrix,
    "Owl": owl,
    "Pixel": pixel,
    "Pride": pride,
}


def save(name, img):
    img = img.convert("RGB")
    img.save(ROOT / f"AppIcon{name}.png")
    img.resize((180, 180), Image.LANCZOS).save(ROOT / f"AppIcon{name}@3x.png")
    img.resize((120, 120), Image.LANCZOS).save(ROOT / f"AppIcon{name}@2x.png")
    img.resize((152, 152), Image.LANCZOS).save(ROOT / f"AppIcon{name}@2x~ipad.png")


def main():
    for name in sys.argv[1:] or list(ICONS):
        save(name, ICONS[name]())
        print(name)


if __name__ == "__main__":
    main()
