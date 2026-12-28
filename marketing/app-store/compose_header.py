#!/usr/bin/env python3
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent
ART = ROOT / "raw" / "v2" / "shared"
OUT = ROOT / "out" / "v3" / "header"
SIZES = [(5244, 2950), (3840, 1646)]
VIOLET = (122, 90, 248)
PAGE = (245, 244, 250)

ORBIT = [
    ("st_book", 200, -14), ("st_flame", 25, 10), ("st_trophy", 335, -8), ("st_speaker", 155, 12),
    ("st_target", 250, 8), ("st_crown", 90, -10), ("st_check", 290, 14), ("st_wand", 115, -6),
]
STARS = [
    ("star_gold", 60, 1.55), ("star_pink", 230, 1.5), ("star_blue", 320, 1.62), ("star_green", 140, 1.58),
    ("star_purple", 270, 1.95), ("star_gold", 180, 1.9), ("star_pink", 0, 1.95),
]


def sticker(name: str, size: int, angle: float) -> Image.Image:
    img = Image.open(ART / f"{name}.png").convert("RGBA")
    img = img.crop(img.getbbox())
    ratio = size / max(img.size)
    img = img.resize((round(img.width * ratio), round(img.height * ratio)), Image.LANCZOS)
    return img.rotate(angle, resample=Image.BICUBIC, expand=True) if angle else img


def quotes(size: int) -> Image.Image:
    mask = Image.open(ROOT.parent.parent / "scripts" / "quote_mask.png").convert("L")
    mask = mask.filter(ImageFilter.GaussianBlur(1.2)).resize((size, size), Image.LANCZOS)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 255))
    img.putalpha(mask)
    return img


def icon(size: int) -> Image.Image:
    img = Image.open(ART / "icon_christmas.png").convert("RGBA").resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4 - 1, size * 4 - 1), radius=int(size * 4 * 0.2237), fill=255)
    img.putalpha(mask.resize((size, size), Image.LANCZOS))
    return img


def paste_center(canvas: Image.Image, img: Image.Image, cx: float, cy: float) -> None:
    canvas.alpha_composite(img, (int(cx - img.width / 2), int(cy - img.height / 2)))


def soft_shadow(canvas: Image.Image, img: Image.Image, cx: float, cy: float, blur: int, alpha: float, dy: int, color) -> None:
    pad = blur * 3
    sh = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
    tint = Image.new("RGBA", img.size, color + (0,))
    tint.putalpha(img.split()[3].point(lambda a: int(a * alpha)))
    sh.paste(tint, (pad, pad), tint)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    canvas.alpha_composite(sh, (int(cx - sh.width / 2), int(cy - sh.height / 2 + dy)))


def rings(canvas: Image.Image, cx: float, cy: float, radii: list[float], color, width: int) -> None:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for r, a in radii:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=color + (a,), width=width)
    canvas.alpha_composite(layer)


def rays(canvas: Image.Image, cx: float, cy: float, length: float, count: int, color, alpha: int) -> None:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    step = 2 * math.pi / count
    for i in range(count):
        a0, a1 = i * step, i * step + step * 0.45
        d.polygon([(cx, cy), (cx + math.cos(a0) * length, cy + math.sin(a0) * length), (cx + math.cos(a1) * length, cy + math.sin(a1) * length)], fill=color + (alpha,))
    canvas.alpha_composite(layer)


OBJECTS = ["st_book", "st_flame", "st_trophy", "st_speaker", "st_target", "st_crown", "st_check", "st_wand",
           "st_bolt", "st_palette", "st_tag", "st_camera", "st_sparkles", "st_scan"]
TWINKLES = ["star_gold", "star_pink", "star_blue", "star_green", "star_purple"]


def scatter(size: tuple[int, int]) -> Image.Image:
    import random
    w, h = size
    rng = random.Random(11)
    canvas = Image.new("RGBA", size, (255, 255, 255, 255))
    big = int(h * 0.22)
    count = max(6, round(8 * (w / h) / 1.78))
    objects = OBJECTS[:]
    rng.shuffle(objects)
    placed: list[tuple[float, float, float, bool]] = []

    def spot(radius: float, large: bool = False) -> tuple[float, float] | None:
        for _ in range(6000):
            x, y = rng.uniform(radius * 0.4, w - radius * 0.4), rng.uniform(radius * 0.4, h - radius * 0.4)
            if all(math.hypot(x - px, y - py) > (radius + pr) * (1.6 if large and pl else 1.15) for px, py, pr, pl in placed):
                return x, y
        return None

    for name in objects[:count]:
        side = int(big * rng.uniform(0.7, 1.15))
        pos = spot(side * 0.62, True)
        if pos:
            placed.append((*pos, side * 0.62, True))
            paste_center(canvas, sticker(name, side, rng.uniform(-35, 35)), *pos)
    for _ in range(count + 3):
        side = int(big * rng.uniform(0.2, 0.38))
        pos = spot(side * 0.7)
        if pos:
            placed.append((*pos, side * 0.7, False))
            paste_center(canvas, sticker(rng.choice(TWINKLES), side, rng.uniform(0, 40)), *pos)
    return canvas.convert("RGB")


def render(size: tuple[int, int], style: str) -> Image.Image:
    if style == "scatter":
        return scatter(size)
    w, h = size
    dark = style == "violet"
    cx, cy = w / 2, h / 2
    unit = h * 0.5
    if style == "white":
        canvas = Image.new("RGBA", size, (255, 255, 255, 255))
        paste_center(canvas, quotes(int(unit * 1.3)), cx, cy)
    else:
        canvas = Image.new("RGBA", size, (VIOLET if dark else PAGE) + (255,))
    if style == "white":
        pass
    elif dark:
        rays(canvas, cx, cy, math.hypot(w, h), 24, (255, 255, 255), 16)
        rings(canvas, cx, cy, [(unit * 0.62, 70), (unit * 0.9, 45), (unit * 1.2, 25)], (255, 255, 255), max(6, int(h * 0.004)))
    else:
        glow = Image.new("RGB", size, PAGE)
        r = unit * 0.95
        ImageDraw.Draw(glow).ellipse((cx - r, cy - r, cx + r, cy + r), fill=(222, 214, 255))
        canvas = glow.filter(ImageFilter.GaussianBlur(int(h * 0.08))).convert("RGBA")
        rings(canvas, cx, cy, [(unit * 0.62, 90), (unit * 0.9, 60), (unit * 1.2, 35)], VIOLET, max(6, int(h * 0.004)))

    if style != "white":
        app = icon(int(unit * 0.78))
        soft_shadow(canvas, app, cx, cy, int(unit * 0.06), 0.35, int(unit * 0.05), (30, 20, 80))
        paste_center(canvas, app, cx, cy)

    rx, ry = unit * 1.12 * max(1.0, w / h / 1.35), unit * 0.72
    swap = {"st_speaker": "st_palette", "st_check": "st_bolt", "st_wand": "st_tag"} if dark else {}
    for name, deg, tilt in ORBIT:
        name = swap.get(name, name)
        a = math.radians(deg)
        x, y = cx + math.cos(a) * rx, cy + math.sin(a) * ry
        if not (0 < x < w and 0 < y < h):
            continue
        img = sticker(name, int(unit * 0.34), tilt)
        if style == "light":
            soft_shadow(canvas, img, x, y, int(unit * 0.03), 0.18, int(unit * 0.03), (42, 31, 102))
        paste_center(canvas, img, x, y)
    for name, deg, k in STARS:
        a = math.radians(deg)
        x, y = cx + math.cos(a) * rx * k * 0.62, cy + math.sin(a) * ry * k * 0.62
        if 0 < x < w and 0 < y < h:
            paste_center(canvas, sticker(name, int(unit * 0.13), deg % 30), x, y)
    return canvas.convert("RGB")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for style in ("scatter",):
        for size in SIZES:
            path = OUT / f"header-{style}-{size[0]}x{size[1]}.png"
            render(size, style).save(path, optimize=True)
            print(path.name)


if __name__ == "__main__":
    main()
