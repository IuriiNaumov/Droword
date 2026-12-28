#!/usr/bin/env python3
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import compose_v2 as v2
import compose_v3 as v3

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "out" / "v3" / "screenshots" / "watch"
SHOTS = Path("/tmp/droword-marketing/watch")
SIZE = (422, 514)
SCALE = 4
W, H = SIZE[0] * SCALE, SIZE[1] * SCALE
VIOLET = v3.VIOLET
WHITE = v3.WHITE

SLIDES = [
    dict(id="01", shot="front", bg=VIOLET, ink=WHITE, mark=WHITE, mark_ink=VIOLET,
         stickers=[("st_sparkles", 1520, 760, 220, -8), ("star_gold", 150, 1250, 120, 12)]),
    dict(id="02", shot="answer", bg=(222, 246, 231), ink=v2.INK, mark=(34, 177, 95), mark_ink=WHITE,
         stickers=[("st_flame", 1520, 760, 210, 10), ("star_green", 150, 1250, 110, -10)]),
]

COPY = {
    "ru": {"01": ["Слова", "*на запястье*"], "02": ["Помнишь или нет —", "*один тап*"]},
    "en": {"01": ["Words", "*on your wrist*"], "02": ["Knew it or not?", "*One tap*"]},
    "de": {"01": ["Wörter", "*am Handgelenk*"], "02": ["Gewusst oder nicht?", "*Ein Tipp*"]},
    "es": {"01": ["Palabras", "*en tu muñeca*"], "02": ["¿Te la sabías?", "*Un toque*"]},
    "fr": {"01": ["Des mots", "*à ton poignet*"], "02": ["Tu savais ?", "*Un seul tap*"]},
    "it": {"01": ["Parole", "*al polso*"], "02": ["La sapevi?", "*Un tocco*"]},
    "pt-PT": {"01": ["Palavras", "*no pulso*"], "02": ["Sabias?", "*Um toque*"]},
    "ja": {"01": ["単語を", "*手首で*"], "02": ["覚えてた？", "*タップひとつ*"]},
    "ko": {"01": ["손목 위의", "*단어*"], "02": ["알았나요?", "*탭 한 번*"]},
    "ar": {"01": ["كلمات", "*على معصمك*"], "02": ["تذكّرتها؟", "*بلمسة واحدة*"]},
    "zh-Hans": {"01": ["单词", "*戴在手腕上*"], "02": ["记得吗？", "*点一下就好*"]},
    "zh-Hant": {"01": ["單字", "*戴在手腕上*"], "02": ["記得嗎？", "*點一下就好*"]},
}


def fixed_clock(screen: Image.Image) -> Image.Image:
    screen = screen.convert("RGB")
    region = screen.crop((260, 30, screen.width, 80)).convert("L").point(lambda v: 255 if v > 200 else 0)
    box = region.getbbox()
    if not box:
        return screen
    x0, y0, x1, y1 = box[0] + 260, box[1] + 30, box[2] + 260, box[3] + 30
    draw = ImageDraw.Draw(screen)
    draw.rectangle((x0 - 4, y0 - 4, x1 + 4, y1 + 4), fill=(0, 0, 0))
    f = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", 34)
    try:
        f.set_variation_by_name("Semibold")
    except Exception:
        pass
    text = "9:41"
    tb = draw.textbbox((0, 0), text, font=f)
    draw.text((x1 - (tb[2] - tb[0]) - tb[0], y1 - tb[3]), text, font=f, fill=(255, 255, 255))
    return screen


def watch(screen: Image.Image, width: int) -> Image.Image:
    bezel = int(width * 0.075)
    inner = width - bezel * 2
    shot = v2.scaled(screen.convert("RGBA"), inner)
    crown_w = int(width * 0.05)
    body_h = shot.height + bezel * 2
    radius = int(width * 0.2)
    band_w = int(width * 0.72)
    canvas = Image.new("RGBA", (width + crown_w, body_h + int(width * 0.6)), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    top = 0
    bx = (width - band_w) // 2
    d.rounded_rectangle((bx, body_h // 2, bx + band_w, canvas.height + 200), radius=int(band_w * 0.12), fill=(46, 44, 58, 255))
    d.rounded_rectangle((width - 8, top + int(body_h * 0.24), width + crown_w, top + int(body_h * 0.4)), radius=crown_w // 2, fill=(206, 102, 52, 255))
    d.rounded_rectangle((width - 8, top + int(body_h * 0.5), width + crown_w // 2, top + int(body_h * 0.68)), radius=crown_w // 3, fill=(120, 118, 132, 255))
    d.rounded_rectangle((0, top, width - 1, top + body_h - 1), radius=radius, fill=(28, 27, 36, 255))
    d.rounded_rectangle((5, top + 5, width - 6, top + body_h - 6), radius=radius - 5, outline=(96, 94, 110, 255), width=5)
    canvas.alpha_composite(v2.rounded(shot, radius - bezel), (bezel, top + bezel))
    return canvas


def render(lang: str, slide: dict) -> Image.Image:
    canvas = Image.new("RGBA", (W, H), slide["bg"] + (255,))
    v3.BASE_W = W
    y = v3.headline(canvas, lang, COPY[lang][slide["id"]], W / 2, 120, slide["ink"], slide["mark"], slide["mark_ink"], size=150)
    screen = fixed_clock(Image.open(SHOTS / lang / f"{slide['shot']}.png"))
    width = 1040
    body = watch(screen, width)
    px = int((W - width) / 2)
    py = max(y + 70, 600)
    v3.shadow_under(canvas, body, px, py, 40, 0.22, 30)
    canvas.alpha_composite(body, (px, py))
    for name, sx, sy, width, angle in slide["stickers"]:
        v2.place(canvas, v2.scaled(v2.asset(lang, name), width), sx, sy, angle=angle, shadow=False)
    return canvas.convert("RGB")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", nargs="*", default=list(COPY))
    args = parser.parse_args()
    for lang in args.lang:
        folder = OUT / lang
        folder.mkdir(parents=True, exist_ok=True)
        for slide in SLIDES:
            render(lang, slide).resize(SIZE, Image.LANCZOS).save(folder / f"poster-{slide['id']}.png", optimize=True)
        print("done", lang)


if __name__ == "__main__":
    main()
