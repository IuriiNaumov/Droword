#!/usr/bin/env python3
from __future__ import annotations

from pathlib import Path

import arabic_reshaper
from bidi.algorithm import get_display
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from compose import FRAMES, GOLD, INK, OUT, RAW, WHITE, paste_with_shadow, phone, rounded, sticker

DESIGN_W, DESIGN_H = 1320, 2868
POPPINS = Path(__file__).resolve().parents[2] / "Droword" / "Fonts" / "Onest-Black.ttf"

DEVICES = {
    "iphone": (1206, 2622),
    "ipad": (2064, 2752),
    "iphone-duo": (2007, 2853),
}

LANGS = ("en", "ru", "de", "es", "fr", "it", "pt-PT", "ja", "ko", "ar", "zh-Hans", "zh-Hant")

COPY = {
    "01": {
        "en": ["Words that", "actually *stick*"],
        "ru": ["Слова, которые", "*запоминаются*"],
        "de": ["Wörter, die", "*bleiben*"],
        "es": ["Palabras que", "*se quedan*"],
        "fr": ["Des mots qui", "*restent*"],
        "it": ["Parole che", "*restano*"],
        "pt-PT": ["Palavras que", "*ficam*"],
        "ja": ["ちゃんと", "*残る言葉*"],
        "ko": ["남는", "*단어*"],
        "ar": ["كلمات", "*تبقى*"],
        "zh-Hans": ["记得住的", "*词*"],
        "zh-Hant": ["記得住的", "*詞*"],
    },
    "02": {
        "en": ["*5 minutes.*", "One lesson.", "Every day."],
        "ru": ["*5 минут.*", "Один урок.", "Каждый день."],
        "de": ["*5 Minuten.*", "Eine Lektion.", "Jeden Tag."],
        "es": ["*5 minutos.*", "Una lección.", "Cada día."],
        "fr": ["*5 minutes.*", "Une leçon.", "Chaque jour."],
        "it": ["*5 minuti.*", "Una lezione.", "Ogni giorno."],
        "pt-PT": ["*5 minutos.*", "Uma lição.", "Todos os dias."],
        "ja": ["*5分。*", "レッスンはひとつ。", "毎日。"],
        "ko": ["*5분.*", "레슨 하나.", "매일."],
        "ar": ["*5 دقائق.*", "درس واحد.", "كل يوم."],
        "zh-Hans": ["*5 分钟。*", "一节课。", "每天。"],
        "zh-Hant": ["*5 分鐘。*", "一堂課。", "每天。"],
    },
    "03": {
        "en": ["AI fills", "*the whole card*"],
        "ru": ["ИИ заполнит", "*всю карточку*"],
        "de": ["KI füllt", "*die ganze Karte*"],
        "es": ["La IA llena", "*toda la ficha*"],
        "fr": ["L'IA remplit", "*toute la fiche*"],
        "it": ["L'IA compila", "*tutta la scheda*"],
        "pt-PT": ["A IA preenche", "*o cartão todo*"],
        "ja": ["AIが埋める", "*カード全部*"],
        "ko": ["AI가 채우는", "*카드 전부*"],
        "ar": ["الذكاء يملأ", "*البطاقة كلها*"],
        "zh-Hans": ["AI 填满", "*整张卡片*"],
        "zh-Hant": ["AI 填滿", "*整張卡片*"],
    },
    "04": {
        "en": ["Snap a page.", "*Keep the words.*"],
        "ru": ["Сфоткай страницу —", "*слова в словаре*"],
        "de": ["Fotografier die Seite.", "*Behalt die Wörter.*"],
        "es": ["Foto de la página.", "*Quédate las palabras.*"],
        "fr": ["Photo de la page.", "*Garde les mots.*"],
        "it": ["Foto della pagina.", "*Tieni le parole.*"],
        "pt-PT": ["Fotografa a página.", "*Fica com as palavras.*"],
        "ja": ["ページを撮って", "*単語を残す*"],
        "ko": ["페이지를 찍고", "*단어는 남기고*"],
        "ar": ["صوّر الصفحة.", "*واحتفظ بالكلمات.*"],
        "zh-Hans": ["拍下一页。", "*留下单词。*"],
        "zh-Hant": ["拍下一頁。", "*留下單字。*"],
    },
    "05": {
        "en": ["Practice that", "*feels like a game*"],
        "ru": ["Практика,", "*как игра*"],
        "de": ["Üben,", "*wie ein Spiel*"],
        "es": ["Práctica", "*como un juego*"],
        "fr": ["La pratique,", "*comme un jeu*"],
        "it": ["Pratica", "*come un gioco*"],
        "pt-PT": ["Praticar", "*como um jogo*"],
        "ja": ["練習が", "*ゲームみたい*"],
        "ko": ["연습이", "*게임처럼*"],
        "ar": ["تدريب", "*كأنه لعبة*"],
        "zh-Hans": ["练习", "*像玩游戏*"],
        "zh-Hant": ["練習", "*像玩遊戲*"],
    },
    "06": {
        "en": ["Make it", "*yours*"],
        "ru": ["Сделай", "*под себя*"],
        "de": ["Mach es", "*zu deinem*"],
        "es": ["Hazla", "*tuya*"],
        "fr": ["Fais-la", "*tienne*"],
        "it": ["Fallo", "*tuo*"],
        "pt-PT": ["Faz", "*à tua maneira*"],
        "ja": ["自分", "*好みに*"],
        "ko": ["내", "*스타일로*"],
        "ar": ["اجعلها", "*لك*"],
        "zh-Hans": ["做成", "*你的*"],
        "zh-Hant": ["做成", "*你的*"],
    },
}


def typeface(lang: str, size: int) -> ImageFont.FreeTypeFont:
    if lang == "ru":
        path, index = "/Library/Fonts/SF-Compact-Display-Black.otf", 0
    elif lang == "ja":
        path, index = "/System/Library/Fonts/ヒラギノ角ゴシック W8.ttc", 0
    elif lang == "ko":
        path, index = "/System/Library/Fonts/AppleSDGothicNeo.ttc", 16
    elif lang == "zh-Hans":
        path, index = "/System/Library/Fonts/Hiragino Sans GB.ttc", 2
    elif lang == "zh-Hant":
        path, index = "/System/Library/Fonts/STHeiti Medium.ttc", 0
    elif lang == "ar":
        path, index = "/System/Library/Fonts/GeezaPro.ttc", 1
    else:
        path, index = str(POPPINS), 0
    return ImageFont.truetype(path, size=size, index=index)


def shape(lang: str, text: str) -> str:
    if lang != "ar" or not text:
        return text
    return get_display(arabic_reshaper.reshape(text))


def shot_dir(lang: str) -> Path:
    folder = RAW / ("ru" if lang == "ru" else "en")
    return folder if folder.exists() else RAW / "en"


class Fit:
    def __init__(self, size: tuple[int, int]) -> None:
        self.w, self.h = size
        self.s = self.h / DESIGN_H
        self.ox = (self.w - DESIGN_W * self.s) / 2

    def x(self, value: float) -> int:
        return int(self.ox + value * self.s)

    def y(self, value: float) -> int:
        return int(value * self.s)

    def n(self, value: float) -> int:
        return max(1, int(value * self.s))


def background(frame: dict, size: tuple[int, int]) -> Image.Image:
    width, height = size
    canvas = Image.new("RGB", size, frame["bg"])
    glow = Image.new("RGB", size, frame["glow"])
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).ellipse((-width * 0.3, -height * 0.32, width * 1.3, height * 0.52), fill=150)
    mask = mask.filter(ImageFilter.GaussianBlur(max(80, width // 8)))
    canvas.paste(glow, (0, 0), mask)
    return canvas


def draw_headline(canvas: Image.Image, lines: list[str], frame: dict, lang: str, fit: Fit) -> None:
    draw = ImageDraw.Draw(canvas)
    fg = frame.get("fg", WHITE)
    accent = frame.get("accent", GOLD)
    size = fit.n(172)
    face = typeface(lang, size)
    limit = fit.w - fit.n(120)
    while size > fit.n(64) and max(draw.textlength(shape(lang, line.replace("*", "")), font=face) for line in lines) > limit:
        size -= 4
        face = typeface(lang, size)
    y = fit.y(190)
    line_h = int(size * 1.08)
    for line in lines:
        parts = line.split("*")
        segments = [(shape(lang, text), accent if i % 2 else fg) for i, text in enumerate(parts) if text]
        if lang == "ar":
            segments.reverse()
        total = sum(draw.textlength(text, font=face) for text, _ in segments)
        x = (fit.w - total) / 2
        for text, color in segments:
            draw.text((x, y), text, font=face, fill=color)
            x += draw.textlength(text, font=face)
        y += line_h


def place_callout(canvas: Image.Image, spec: dict, lang: str, fit: Fit) -> None:
    shot = Image.open(shot_dir(lang) / spec["shot"]).convert("RGB")
    card = shot.crop(spec["crop"])
    if "patch" in spec:
        ImageDraw.Draw(card).rectangle(spec["patch"], fill=WHITE)
    width = fit.n(spec["width"])
    card = card.resize((width, int(card.height * width / card.width)), Image.Resampling.LANCZOS)
    paste_with_shadow(canvas, rounded(card, fit.n(64)), fit.x(DESIGN_W / 2), fit.y(spec["y"]), spec["angle"], shadow=110)


def compose(frame: dict, lang: str, size: tuple[int, int]) -> Image.Image | None:
    fit = Fit(size)
    canvas = background(frame, size)
    draw_headline(canvas, COPY[frame["id"]][lang], frame, lang, fit)
    folder = shot_dir(lang)
    if "fan" in frame:
        for shot_name, dx, top, angle in frame["fan"]:
            path = folder / shot_name
            if not path.exists():
                return None
            paste_with_shadow(
                canvas,
                phone(Image.open(path), fit.n(580)),
                fit.x(DESIGN_W / 2 + dx),
                fit.y(top),
                angle,
            )
    else:
        spec = frame["phone"]
        path = folder / spec["shot"]
        if not path.exists():
            return None
        paste_with_shadow(canvas, phone(Image.open(path), fit.n(1000)), fit.x(DESIGN_W / 2), fit.y(spec["y"]), spec["angle"])
    if "callout" in frame:
        place_callout(canvas, frame["callout"], lang, fit)
    for name, cx, cy, mark, angle in frame["stickers"]:
        sticker(canvas, name, fit.x(cx), fit.y(cy), fit.n(mark), angle)
    return canvas.convert("RGB")


def main() -> None:
    root = OUT / "screenshots"
    for device, size in DEVICES.items():
        for lang in LANGS:
            folder = root / device / lang
            folder.mkdir(parents=True, exist_ok=True)
            for frame in FRAMES:
                image = compose(frame, lang, size)
                if image is None:
                    raise SystemExit(f"missing screenshot for {device}/{lang} poster {frame['id']}")
                path = folder / f"poster-{frame['id']}.png"
                image.save(path, format="PNG", optimize=True)
            print(f"wrote {folder} {size[0]}x{size[1]}")


if __name__ == "__main__":
    main()
