#!/usr/bin/env python3
from __future__ import annotations

from PIL import Image, ImageDraw, ImageFont

from compose import INK, OUT, font

SIZES = ((3840, 1646), (5244, 2950))
WORD = "Droword"


def fitted(draw: ImageDraw.ImageDraw, size: tuple[int, int]) -> tuple[ImageFont.FreeTypeFont, list[float], float, int, int]:
    max_w = size[0] * 0.72
    max_h = size[1] * 0.46
    lo, hi = 40, int(min(size))
    point = lo
    while lo <= hi:
        mid = (lo + hi) // 2
        face = font(mid)
        tracking = -mid / 30
        widths = [draw.textlength(ch, font=face) for ch in WORD]
        total = sum(widths) + tracking * (len(WORD) - 1)
        ascent, descent = face.getmetrics()
        if total <= max_w and ascent + descent <= max_h:
            point = mid
            lo = mid + 1
        else:
            hi = mid - 1
    face = font(point)
    tracking = -point / 30
    widths = [draw.textlength(ch, font=face) for ch in WORD]
    ascent, descent = face.getmetrics()
    return face, widths, tracking, ascent, descent


def wordmark(size: tuple[int, int]) -> Image.Image:
    canvas = Image.new("RGB", size, (255, 255, 255))
    draw = ImageDraw.Draw(canvas)
    face, widths, tracking, ascent, descent = fitted(draw, size)
    total = sum(widths) + tracking * (len(WORD) - 1)
    x = (size[0] - total) / 2
    y = (size[1] - (ascent + descent)) / 2
    for ch, width in zip(WORD, widths):
        draw.text((x, y), ch, font=face, fill=INK)
        x += width + tracking
    return canvas


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for width, height in SIZES:
        path = OUT / f"header-{width}x{height}.png"
        wordmark((width, height)).save(path, format="PNG", optimize=True)
        print(f"wrote {path}")


if __name__ == "__main__":
    main()
