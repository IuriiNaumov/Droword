#!/usr/bin/env python3
from __future__ import annotations

import argparse
import math
import random
from pathlib import Path

import arabic_reshaper
from bidi.algorithm import get_display
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent
RAW = ROOT / "raw" / "v2"
OUT = ROOT / "out" / "v2"
FONTS = ROOT.parent.parent / "Droword" / "Fonts"
SYS = Path("/System/Library/Fonts")

W, H = 1320, 2868
BG = (245, 244, 250)
INK = (23, 21, 31)
MUTED = (112, 108, 128)
ACCENT = (122, 90, 248)
SHADOW = (42, 31, 102)
GREEN = (34, 177, 95)

DEVICES = {
    "iphone-6.9": (1320, 2868),
    "iphone": (1206, 2622),
    "ipad": (2064, 2752),
    "iphone-duo": (2007, 2853),
}

LANGS = ("en", "ru", "de", "es", "fr", "it", "pt-PT", "ja", "ko", "ar", "zh-Hans", "zh-Hant")

COPY = {
    "en": {
        "01": {"lines": ["Snap a page.", "*The words are in.*"], "sub": "Point the camera at a book or a menu.\nNew words turn into cards right away", "pill": "+3 added"},
        "02": {"lines": ["5 minutes a day", "*and words stick*"], "sub": "One daily lesson: reviews and new words.\nWords come back until you know them"},
        "03": {"lines": ["Words from your life,", "in *your dictionary*"], "sub": "Tags, reactions and search:\nall your words in one place"},
        "04": {"lines": ["Type one word.", "*AI does the rest.*"], "sub": "Translation, example, transcription\nand voice, no busywork"},
        "05": {"lines": ["Learning that", "*feels like a game*"], "sub": "Combos, stars and a win\nafter every lesson", "pill": "Perfect lesson!"},
        "06": {"lines": ["Make it", "*yours*"], "sub": "Themes and app icons\nfor every mood"},
    },
    "ru": {
        "01": {"lines": ["Сфоткал страницу —", "*слова уже тут*"], "sub": "Наведи камеру на книгу или меню.\nНовые слова сразу станут карточками", "pill": "+3 в словаре"},
        "02": {"lines": ["5 минут в день —", "*и слова помнятся*"], "sub": "Один урок в день: повторы и новые слова.\nСлова вернутся, пока не запомнишь"},
        "03": {"lines": ["Слова из жизни", "в *твой словарь*"], "sub": "Теги, реакции и поиск —\nвсе твои слова в одном месте"},
        "04": {"lines": ["Пишешь одно слово —", "*ИИ соберёт карточку*"], "sub": "Перевод, пример, транскрипция\nи озвучка — без ручной работы"},
        "05": {"lines": ["Учишь слова,", "*как играешь*"], "sub": "Комбо, звёзды и победа\nпосле каждого урока", "pill": "Идеальный урок!"},
        "06": {"lines": ["Сделай", "*под себя*"], "sub": "Темы и иконки\nпод любое настроение"},
    },
    "de": {
        "01": {"lines": ["Seite fotografieren —", "*Wörter sind drin*"], "sub": "Kamera auf ein Buch oder eine Speisekarte.\nNeue Wörter werden sofort zu Karten", "pill": "+3 gespeichert"},
        "02": {"lines": ["5 Minuten am Tag —", "*und Wörter bleiben*"], "sub": "Eine Lektion am Tag: Wiederholen und Neues.\nWörter kommen wieder, bis sie sitzen"},
        "03": {"lines": ["Wörter aus deinem Leben", "in *deinem Wörterbuch*"], "sub": "Tags, Reaktionen und Suche:\nalle deine Wörter an einem Ort"},
        "04": {"lines": ["Ein Wort tippen.", "*Den Rest macht KI.*"], "sub": "Übersetzung, Beispiel, Lautschrift\nund Aussprache, ganz ohne Tipparbeit"},
        "05": {"lines": ["Lernen, das sich", "*wie ein Spiel anfühlt*"], "sub": "Combos, Sterne und ein Sieg\nnach jeder Lektion", "pill": "Perfekte Lektion!"},
        "06": {"lines": ["Mach es", "*zu deinem*"], "sub": "Themes und App-Icons\nfür jede Stimmung"},
    },
    "es": {
        "01": {"lines": ["Foto a la página:", "*palabras guardadas*"], "sub": "Apunta a un libro o a una carta.\nLas palabras nuevas se vuelven tarjetas", "pill": "+3 guardadas"},
        "02": {"lines": ["5 minutos al día", "*y las recuerdas*"], "sub": "Una lección al día: repaso y palabras nuevas.\nVuelven hasta que te las sabes"},
        "03": {"lines": ["Palabras de tu vida", "en *tu diccionario*"], "sub": "Etiquetas, reacciones y búsqueda:\ntodas tus palabras en un sitio"},
        "04": {"lines": ["Escribe una palabra.", "*La IA hace el resto.*"], "sub": "Traducción, ejemplo, transcripción\ny voz, sin trabajo manual"},
        "05": {"lines": ["Aprender", "*como un juego*"], "sub": "Combos, estrellas y una victoria\ntras cada lección", "pill": "¡Lección perfecta!"},
        "06": {"lines": ["Hazla", "*tuya*"], "sub": "Temas e iconos\npara cada estado de ánimo"},
    },
    "fr": {
        "01": {"lines": ["Une photo de la page,", "*les mots sont là*"], "sub": "Vise un livre ou un menu.\nLes nouveaux mots deviennent des cartes", "pill": "+3 ajoutés"},
        "02": {"lines": ["5 minutes par jour", "*et les mots restent*"], "sub": "Une leçon par jour : révisions et nouveaux mots.\nIls reviennent jusqu'à ce que tu les saches"},
        "03": {"lines": ["Les mots de ta vie", "dans *ton dictionnaire*"], "sub": "Tags, réactions et recherche :\ntous tes mots au même endroit"},
        "04": {"lines": ["Tape un mot.", "*L'IA fait le reste.*"], "sub": "Traduction, exemple, transcription\net voix, sans effort"},
        "05": {"lines": ["Apprendre", "*comme un jeu*"], "sub": "Combos, étoiles et une victoire\naprès chaque leçon", "pill": "Leçon parfaite !"},
        "06": {"lines": ["Fais-la", "*tienne*"], "sub": "Thèmes et icônes\npour toutes les humeurs"},
    },
    "it": {
        "01": {"lines": ["Foto alla pagina:", "*parole salvate*"], "sub": "Inquadra un libro o un menù.\nLe parole nuove diventano schede", "pill": "+3 aggiunte"},
        "02": {"lines": ["5 minuti al giorno", "*e le parole restano*"], "sub": "Una lezione al giorno: ripasso e parole nuove.\nTornano finché non le sai"},
        "03": {"lines": ["Parole dalla tua vita", "nel *tuo dizionario*"], "sub": "Tag, reazioni e ricerca:\ntutte le tue parole in un posto"},
        "04": {"lines": ["Scrivi una parola.", "*Al resto pensa l'IA.*"], "sub": "Traduzione, esempio, trascrizione\ne voce, senza fatica"},
        "05": {"lines": ["Imparare", "*come un gioco*"], "sub": "Combo, stelle e una vittoria\na ogni lezione", "pill": "Lezione perfetta!"},
        "06": {"lines": ["Falla", "*tua*"], "sub": "Temi e icone\nper ogni umore"},
    },
    "pt-PT": {
        "01": {"lines": ["Fotografa a página:", "*as palavras ficam*"], "sub": "Aponta a câmara a um livro ou menu.\nAs palavras novas viram cartões", "pill": "+3 guardadas"},
        "02": {"lines": ["5 minutos por dia", "*e as palavras ficam*"], "sub": "Uma lição por dia: revisões e palavras novas.\nVoltam até as saberes"},
        "03": {"lines": ["Palavras da tua vida", "no *teu dicionário*"], "sub": "Etiquetas, reações e pesquisa:\ntodas as tuas palavras num só sítio"},
        "04": {"lines": ["Escreve uma palavra.", "*A IA faz o resto.*"], "sub": "Tradução, exemplo, transcrição\ne voz, sem trabalho manual"},
        "05": {"lines": ["Aprender", "*como um jogo*"], "sub": "Combos, estrelas e uma vitória\nem cada lição", "pill": "Lição perfeita!"},
        "06": {"lines": ["Faz", "*à tua maneira*"], "sub": "Temas e ícones\npara cada estado de espírito"},
    },
    "ja": {
        "01": {"lines": ["ページを撮るだけ。", "*単語が入る*"], "sub": "本やメニューにカメラを向けて。\n新しい単語がすぐカードになる", "pill": "+3 追加"},
        "02": {"lines": ["1日5分で", "*ちゃんと覚える*"], "sub": "毎日ひとつのレッスンで復習と新しい単語。\n覚えるまで何度でも出てくる"},
        "03": {"lines": ["毎日の言葉を", "*自分の辞書に*"], "sub": "タグ、リアクション、検索。\n単語がぜんぶ一か所に"},
        "04": {"lines": ["単語をひとつ入れたら", "*あとはAIにおまかせ*"], "sub": "訳、例文、発音記号、音声まで\n手作業ゼロで"},
        "05": {"lines": ["覚えるのが", "*ゲームみたい*"], "sub": "コンボ、スター、そして\nレッスンごとに勝利を", "pill": "パーフェクト！"},
        "06": {"lines": ["自分", "*好みに*"], "sub": "テーマとアイコンを\n気分に合わせて"},
    },
    "ko": {
        "01": {"lines": ["페이지를 찍으면", "*단어가 쏙*"], "sub": "책이나 메뉴에 카메라를 대 보세요.\n새 단어가 바로 카드가 돼요", "pill": "+3 추가됨"},
        "02": {"lines": ["하루 5분이면", "*단어가 남아요*"], "sub": "하루 한 번 레슨으로 복습과 새 단어까지.\n외울 때까지 다시 나와요"},
        "03": {"lines": ["일상 속 단어를", "*나만의 사전에*"], "sub": "태그, 반응, 검색까지.\n모든 단어를 한곳에"},
        "04": {"lines": ["단어 하나만 쓰면", "*나머지는 AI가*"], "sub": "번역, 예문, 발음 기호, 음성까지\n손으로 할 일 없이"},
        "05": {"lines": ["게임하듯", "*단어 공부*"], "sub": "콤보, 별, 그리고\n레슨마다 승리", "pill": "완벽한 레슨!"},
        "06": {"lines": ["내", "*스타일대로*"], "sub": "테마와 아이콘을\n기분 따라 골라요"},
    },
    "ar": {
        "01": {"lines": ["صوّر الصفحة،", "*والكلمات عندك*"], "sub": "وجّه الكاميرا إلى كتاب أو قائمة طعام.\nتتحول الكلمات الجديدة إلى بطاقات فورًا", "pill": "+3 أُضيفت"},
        "02": {"lines": ["5 دقائق يوميًا", "*والكلمات تبقى*"], "sub": "درس واحد يوميًا: مراجعة وكلمات جديدة.\nتعود الكلمات حتى تحفظها"},
        "03": {"lines": ["كلمات من حياتك", "في *قاموسك*"], "sub": "وسوم وتفاعلات وبحث:\nكل كلماتك في مكان واحد"},
        "04": {"lines": ["اكتب كلمة واحدة،", "*والباقي على الذكاء*"], "sub": "ترجمة ومثال ونطق صوتي\nبلا أي جهد يدوي"},
        "05": {"lines": ["تعلّم", "*كأنك تلعب*"], "sub": "سلاسل ونجوم وفوز\nبعد كل درس", "pill": "درس مثالي!"},
        "06": {"lines": ["اجعله", "*على ذوقك*"], "sub": "سمات وأيقونات\nلكل مزاج"},
    },
    "zh-Hans": {
        "01": {"lines": ["拍一页书，", "*单词就到手*"], "sub": "把镜头对准书本或菜单，\n生词立刻变成卡片", "pill": "+3 已添加"},
        "02": {"lines": ["每天 5 分钟，", "*单词记得牢*"], "sub": "每天一节课：复习加新词。\n没记住的词会再回来"},
        "03": {"lines": ["生活里的词，", "*收进你的词典*"], "sub": "标签、表情和搜索，\n所有单词都在一处"},
        "04": {"lines": ["只写一个词，", "*剩下交给 AI*"], "sub": "翻译、例句、音标和发音，\n不用手动整理"},
        "05": {"lines": ["学单词，", "*像玩游戏*"], "sub": "连击、星星，\n每节课都有胜利", "pill": "完美一课！"},
        "06": {"lines": ["打造", "*你的风格*"], "sub": "主题和图标，\n随心切换"},
    },
    "zh-Hant": {
        "01": {"lines": ["拍一頁書，", "*單字就到手*"], "sub": "把鏡頭對準書本或菜單，\n生字立刻變成卡片", "pill": "+3 已加入"},
        "02": {"lines": ["每天 5 分鐘，", "*單字記得牢*"], "sub": "每天一堂課：複習加新字。\n沒記住的字會再回來"},
        "03": {"lines": ["生活裡的字，", "*收進你的字典*"], "sub": "標籤、表情和搜尋，\n所有單字都在一處"},
        "04": {"lines": ["只寫一個字，", "*剩下交給 AI*"], "sub": "翻譯、例句、音標和發音，\n不用手動整理"},
        "05": {"lines": ["學單字，", "*像玩遊戲*"], "sub": "連擊、星星，\n每堂課都有勝利", "pill": "完美一課！"},
        "06": {"lines": ["打造", "*你的風格*"], "sub": "主題和圖示，\n隨心切換"},
    },
}

TYPED_WORD = {"es": "watermelon"}


def font(lang: str, size: int, weight: str = "ExtraBold") -> ImageFont.FreeTypeFont:
    heavy = weight in ("ExtraBold", "Bold")
    if lang == "ja":
        return ImageFont.truetype(str(SYS / f"ヒラギノ角ゴシック {'W8' if heavy else 'W4'}.ttc"), size)
    if lang == "ko":
        return ImageFont.truetype(str(SYS / "AppleSDGothicNeo.ttc"), size, index=16 if heavy else 2)
    if lang == "zh-Hans":
        return ImageFont.truetype(str(SYS / "Hiragino Sans GB.ttc"), size, index=2 if heavy else 0)
    if lang == "zh-Hant":
        return ImageFont.truetype(str(SYS / f"STHeiti {'Medium' if heavy else 'Light'}.ttc"), size)
    if lang == "ar":
        return ImageFont.truetype(str(SYS / "Supplemental" / ("Tahoma Bold.ttf" if heavy else "Tahoma.ttf")), size)
    return ImageFont.truetype(str(FONTS / f"Onest-{weight}.ttf"), size)


def shape(lang: str, text: str) -> str:
    if lang != "ar" or not text:
        return text
    return get_display(arabic_reshaper.reshape(text))


def asset(lang: str, name: str) -> Image.Image:
    path = RAW / lang / f"{name}.png"
    if not path.exists():
        path = RAW / "shared" / f"{name}.png"
    return Image.open(path).convert("RGBA")


def scaled(img: Image.Image, width: int) -> Image.Image:
    ratio = width / img.width
    return img.resize((width, round(img.height * ratio)), Image.LANCZOS)


def place(canvas: Image.Image, img: Image.Image, cx: float, cy: float, angle: float = 0, shadow: bool = True) -> None:
    if angle:
        img = img.rotate(angle, resample=Image.BICUBIC, expand=True)
    x, y = int(cx - img.width / 2), int(cy - img.height / 2)
    if shadow:
        alpha = img.split()[3]
        pad = 120
        sh = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
        tint = Image.new("RGBA", img.size, SHADOW + (0,))
        tint.putalpha(alpha.point(lambda a: int(a * 0.16)))
        sh.paste(tint, (pad, pad), tint)
        sh = sh.filter(ImageFilter.GaussianBlur(38))
        canvas.alpha_composite(sh, (x - pad, y - pad + 34))
    canvas.alpha_composite(img, (x, y))


def rounded(img: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.width - 1, img.height - 1), radius=radius, fill=255)
    out = img.copy()
    out.putalpha(mask)
    return out


def headline_layout(lang: str, lines: list[str], size: int, draw: ImageDraw.ImageDraw):
    f = font(lang, size)
    pad_x = 22
    widths = []
    for line in lines:
        total = 0
        for i, part in enumerate(line.split("*")):
            if part:
                total += draw.textlength(shape(lang, part), font=f) + (pad_x * 2 if i % 2 else 0)
        widths.append(total)
    return f, max(widths)


def headline(canvas: Image.Image, lang: str, lines: list[str], x0: int, top: int, size: int = 112) -> int:
    draw = ImageDraw.Draw(canvas)
    limit = W - 2 * 96
    f, widest = headline_layout(lang, lines, size, draw)
    while widest > limit and size > 64:
        size -= 4
        f, widest = headline_layout(lang, lines, size, draw)
    rtl = lang == "ar"
    y = top
    line_h = int(size * 1.16)
    for line in lines:
        segments = [(shape(lang, part), i % 2 == 1) for i, part in enumerate(line.split("*")) if part]
        x = x0 + W - 2 * 96 if rtl else x0
        for text, marked in segments:
            w = draw.textlength(text, font=f)
            pad_x = 22 if marked else 0
            left = x - w - pad_x if rtl else x + pad_x
            if marked:
                top_box = draw.textbbox((left, y), text + "Hg", font=f)
                pad_y = int(size * 0.1)
                draw.rounded_rectangle(
                    (left - pad_x, top_box[1] - pad_y, left + w + pad_x, top_box[3] + pad_y),
                    radius=int(size * 0.28),
                    fill=ACCENT,
                )
            draw.text((left, y), text, font=f, fill=(255, 255, 255) if marked else INK)
            step = w + pad_x * 2
            x = x - step if rtl else x + step
        y += line_h + (int(size * 0.2) if "*" in line else 0)
    return y


def subline(canvas: Image.Image, lang: str, text: str, x0: int, top: int, size: int = 46) -> int:
    draw = ImageDraw.Draw(canvas)
    f = font(lang, size, "Medium")
    limit = W - 2 * 96
    while size > 30 and max(draw.textlength(shape(lang, l), font=f) for l in text.split("\n")) > limit:
        size -= 2
        f = font(lang, size, "Medium")
    y = top
    for line in text.split("\n"):
        line = shape(lang, line)
        x = x0 + W - 2 * 96 - draw.textlength(line, font=f) if lang == "ar" else x0
        draw.text((x, y), line, font=f, fill=MUTED)
        y += int(size * 1.35)
    return y


def pill(canvas: Image.Image, lang: str, text: str, cx: float, cy: float, fill=ACCENT, angle: float = 4, size: int = 56) -> None:
    f = font(lang, size, "Bold")
    text = shape(lang, text)
    w = ImageDraw.Draw(canvas).textlength(text, font=f)
    pad_x, h = int(size * 0.82), int(size * 2.07)
    layer = Image.new("RGBA", (int(w + pad_x * 2), h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle((0, 0, layer.width - 1, h - 1), radius=h // 2, fill=fill)
    d.text((pad_x, h // 2), text, font=f, fill=(255, 255, 255), anchor="lm")
    place(canvas, layer, cx, cy, angle=angle)


def smooth(points: list[tuple[float, float]], steps: int = 40) -> list[tuple[float, float]]:
    pts = [points[0]] + points + [points[-1]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        for k in range(steps):
            t = k / steps
            t2, t3 = t * t, t * t * t
            out.append(tuple(
                0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2 + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3)
                for j in range(2)
            ))
    out.append(points[-1])
    return out


def ribbon(canvas: Image.Image, points: list[tuple[float, float]], width: int = 26) -> None:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for x, y in smooth(points, steps=60):
        d.ellipse((x - width / 2, y - width / 2, x + width / 2, y + width / 2), fill=ACCENT + (255,))
    layer.putalpha(layer.split()[3].point(lambda a: int(a * 0.16)))
    canvas.alpha_composite(layer)


def blank_card(width: int, height: int) -> Image.Image:
    card = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    ImageDraw.Draw(card).rounded_rectangle((0, 0, width - 1, height - 1), radius=60, fill=(255, 255, 255, 255))
    return card


def scan_overlay(page: Image.Image, at: float) -> Image.Image:
    page = page.copy()
    y = int(page.height * at)
    glow_h = 150
    glow = Image.new("RGBA", (page.width, glow_h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for i in range(glow_h):
        gd.line([(0, i), (page.width, i)], fill=ACCENT + (int(110 * (i / glow_h) ** 2),))
    mask = page.split()[3]
    layer = Image.new("RGBA", page.size, (0, 0, 0, 0))
    layer.alpha_composite(glow, (0, max(0, y - glow_h)))
    ImageDraw.Draw(layer).rectangle((0, y - 4, page.width, y + 4), fill=ACCENT + (255,))
    clipped = Image.new("RGBA", page.size, (0, 0, 0, 0))
    clipped.paste(layer, (0, 0), mask)
    page.alpha_composite(clipped)
    return page


def quiz_card(lang: str) -> Image.Image:
    quiz = asset(lang, "quiz").crop((0, 250, 1080, 1440))
    return rounded(quiz, 100)


def theme_card(name: str) -> Image.Image:
    card = asset("shared", f"theme_{name}")
    d = ImageDraw.Draw(card)
    face = card.getpixel((95, 812))
    d.rectangle((90, 815, 660, 874), fill=face)
    bar = tuple(int(c * 0.82) for c in face[:3]) + (255,)
    d.rounded_rectangle((100, 832, 400, 856), radius=12, fill=bar)
    return card


def typed_field(lang: str) -> Image.Image:
    word = TYPED_WORD.get(lang, "sandía")
    f = font("en", 72, "SemiBold")
    w, h = 940, 190
    field = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(field)
    d.rounded_rectangle((0, 0, w - 1, h - 1), radius=56, fill=(255, 255, 255, 255))
    d.text((64, h // 2), word, font=f, fill=INK, anchor="lm")
    tx = 64 + d.textlength(word, font=f) + 10
    d.rounded_rectangle((tx, h // 2 - 46, tx + 8, h // 2 + 46), radius=4, fill=ACCENT)
    return field


def rays(size: int, count: int = 14, color=ACCENT, alpha: int = 34) -> Image.Image:
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    c = size / 2
    for i in range(count):
        a0 = (i / count) * 2 * math.pi
        a1 = a0 + math.pi / count
        d.polygon([(c, c), (c + c * math.cos(a0), c + c * math.sin(a0)), (c + c * math.cos(a1), c + c * math.sin(a1))], fill=color + (alpha,))
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size, size), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(size // 10))
    layer.putalpha(Image.composite(layer.split()[3], Image.new("L", layer.size, 0), mask))
    return layer


def confetti(canvas: Image.Image, cx: float, cy: float, radius: int, seed: int) -> None:
    rnd = random.Random(seed)
    colors = [(242, 85, 143), (226, 160, 70), (34, 177, 95), (122, 90, 248), (59, 130, 246)]
    for _ in range(26):
        a = rnd.uniform(0, 2 * math.pi)
        r = rnd.uniform(radius * 0.55, radius)
        x, y = cx + r * math.cos(a), cy + r * math.sin(a) * 0.9
        piece = Image.new("RGBA", (34, 16), rnd.choice(colors) + (255,))
        piece = rounded(piece, 7)
        place(canvas, piece, x, y, angle=rnd.uniform(0, 180), shadow=False)


class Board:
    def __init__(self, frame_w: int) -> None:
        self.fw = frame_w
        self.ox = (frame_w - W) // 2
        self.canvas = Image.new("RGBA", (frame_w * 6, H), BG + (255,))

    def x(self, poster: int, x: float) -> float:
        return (poster - 1) * self.fw + self.ox + x

    def edge(self, poster: int) -> float:
        return poster * self.fw

    def put(self, poster: int, img: Image.Image, x: float, y: float, angle: float = 0, shadow: bool = True) -> None:
        place(self.canvas, img, self.x(poster, x), y, angle, shadow)

    def sticker(self, poster: int, lang: str, name: str, x: float, y: float, size: int, angle: float = 0) -> None:
        self.put(poster, scaled(asset(lang, name), size), x, y, angle, shadow=False)

    def text(self, poster: int, lang: str, key: str) -> None:
        copy = COPY[lang][key]
        x0 = int(self.x(poster, 96))
        y = headline(self.canvas, lang, copy["lines"], x0, 250)
        subline(self.canvas, lang, copy["sub"], x0, y + 40)


def build(lang: str, frame_w: int) -> list[Image.Image]:
    b = Board(frame_w)
    c = COPY[lang]

    path = [
        (1, -200, 2600), (1, 400, 2700), (1, 1100, 2450),
        (2, 300, 2200), (2, 900, 2600), (2, 1500, 2300),
        (3, 600, 2560), (3, 1200, 2300),
        (4, 400, 2700), (4, 1100, 2500),
        (5, 500, 2720), (5, 1250, 2560),
        (6, 500, 2300), (6, 1500, 2150),
    ]
    ribbon(b.canvas, [(b.x(p, x), y) for p, x, y in path])

    b.text(1, lang, "01")
    page = scan_overlay(scaled(asset(lang, "page"), 940), 0.62)
    b.put(1, page, 620, 1260, angle=-3)
    b.sticker(1, lang, "st_camera", 1120, 840, 240, 10)
    b.put(1, scaled(asset(lang, "mini_0"), 780), 780, 1990, angle=2)
    b.put(1, scaled(asset(lang, "mini_1"), 780), 560, 2350, angle=-3)
    b.put(1, scaled(asset(lang, "mini_2"), 780), 800, 2720, angle=3)
    pill(b.canvas, lang, c["01"]["pill"], b.x(1, 1010), 1760)
    b.sticker(1, lang, "st_sparkles", 1170, 2330, 200, 10)
    b.sticker(1, lang, "star_green", 170, 2030, 150, -12)
    place(b.canvas, scaled(asset(lang, "star_purple"), 190), b.edge(1), 1500, 10, shadow=False)

    b.text(2, lang, "02")
    b.put(2, scaled(quiz_card(lang), 1000), 660, 1720, angle=-2)
    b.put(2, scaled(asset(lang, "combo"), 360), 1060, 1010, angle=8)
    b.sticker(2, lang, "st_flame", 1150, 2560, 230, 12)
    b.sticker(2, lang, "st_bolt", 170, 1130, 200, -14)
    b.sticker(2, lang, "star_gold", 150, 2470, 150, -10)
    place(b.canvas, scaled(asset(lang, "star_pink"), 170), b.edge(2), 2150, -12, shadow=False)

    b.text(3, lang, "03")
    big = scaled(asset(lang, "card_big"), 1130)
    b.put(3, blank_card(1060, big.height), 700, 1560, angle=5)
    b.put(3, blank_card(1090, big.height), 640, 1530, angle=-7)
    b.put(3, big, 660, 1500, angle=-2.5)
    b.sticker(3, lang, "st_book", 1150, 1000, 260, 12)
    b.sticker(3, lang, "st_tag", 170, 2330, 230, -10)
    b.sticker(3, lang, "star_gold", 1180, 2300, 170, 14)
    b.sticker(3, lang, "star_pink", 150, 1070, 120, -16)
    place(b.canvas, scaled(asset(lang, "star_blue"), 160), b.edge(3), 1250, 8, shadow=False)

    b.text(4, lang, "04")
    b.put(4, typed_field(lang), 600, 1040, angle=-2)
    b.sticker(4, lang, "st_wand", 1130, 1000, 250, 14)
    b.put(4, scaled(asset(lang, "card_ai"), 1130), 660, 1830, angle=2)
    b.sticker(4, lang, "st_sparkles", 160, 1330, 200, -10)
    b.sticker(4, lang, "st_speaker", 1160, 2520, 220, 10)
    b.sticker(4, lang, "star_purple", 190, 2500, 140, -14)
    place(b.canvas, scaled(asset(lang, "star_gold"), 180), b.edge(4), 1700, 12, shadow=False)

    b.text(5, lang, "05")
    hero_y = 1450
    b.put(5, rays(1500), 660, hero_y, shadow=False)
    confetti(b.canvas, b.x(5, 660), hero_y, 620, seed=7)
    b.sticker(5, lang, "st_crown", 660, hero_y, 600, -4)
    for name, x, y, s, a in [
        ("star_gold", 270, 1130, 170, -14), ("star_pink", 1080, 1180, 140, 12),
        ("star_green", 1100, 1760, 160, 18), ("star_blue", 230, 1780, 120, -8),
    ]:
        b.sticker(5, lang, name, x, y, s, a)
    score = Image.new("RGBA", (900, 300), (0, 0, 0, 0))
    ImageDraw.Draw(score).text((450, 150), "8/8", font=font("en", 260), fill=INK, anchor="mm")
    b.put(5, score, 660, 2130, shadow=False)
    pill(b.canvas, lang, c["05"]["pill"], b.x(5, 660), 2420, fill=GREEN, angle=-3, size=60)
    b.sticker(5, lang, "st_target", 1130, 2640, 200, 10)

    b.text(6, lang, "06")
    b.put(6, scaled(theme_card("duolingo"), 560), 360, 1640, angle=-9)
    b.put(6, scaled(theme_card("pixel"), 560), 960, 1640, angle=9)
    b.put(6, scaled(theme_card("colorful"), 620), 660, 1560, angle=0)
    icons = ["christmas", "classic", "owl", "pixel", "crystal"]
    size, gap = 196, 34
    start = 660 - (len(icons) * size + (len(icons) - 1) * gap) / 2 + size / 2
    for i, name in enumerate(icons):
        icon = rounded(asset(lang, f"icon_{name}").resize((size, size), Image.LANCZOS), int(size * 0.225))
        b.put(6, icon, start + i * (size + gap), 2470 + (i % 2) * 40, angle=(-6, 4, -3, 6, -5)[i])
    b.sticker(6, lang, "st_palette", 1140, 1020, 240, 12)
    b.sticker(6, lang, "star_pink", 170, 1080, 140, -12)
    b.sticker(6, lang, "star_gold", 1180, 2180, 150, 14)

    return [b.canvas.crop((i * frame_w, 0, (i + 1) * frame_w, H)) for i in range(6)]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", nargs="*", default=list(LANGS))
    parser.add_argument("--device", nargs="*", default=list(DEVICES))
    args = parser.parse_args()
    for lang in args.lang:
        cache: dict[int, list[Image.Image]] = {}
        for device in args.device:
            dw, dh = DEVICES[device]
            frame_w = max(W, round(dw * H / dh))
            if frame_w not in cache:
                cache[frame_w] = build(lang, frame_w)
            folder = OUT / "screenshots" / device / lang
            folder.mkdir(parents=True, exist_ok=True)
            for index, poster in enumerate(cache[frame_w], start=1):
                poster.convert("RGB").resize((dw, dh), Image.LANCZOS).save(folder / f"poster-0{index}.png", optimize=True)
        print("done", lang)


if __name__ == "__main__":
    main()
