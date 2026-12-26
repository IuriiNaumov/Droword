#!/usr/bin/env python3
from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import compose_v2 as v2

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "out" / "v3"
SHOTS = Path("/tmp/droword-marketing/shots")
H = v2.H
BASE_W = v2.W

WHITE = (255, 255, 255)
INK = v2.INK
VIOLET = (122, 90, 248)
PAGE = (245, 244, 250)

SLIDES = [
    dict(id="01", shot="home", anchor=840, pad=6, bg=VIOLET, ink=WHITE, mark=WHITE, mark_ink=VIOLET, sub_ink=(232, 226, 255), side="left",
         stickers=[("st_sparkles", 1120, 640, 210, -8), ("star_gold", 170, 760, 110, 12)]),
    dict(id="02", shot="lesson", anchor=2050, pad=6, gap=36, bg=(222, 246, 231), mark=(34, 177, 95), side="right",
         stickers=[("st_flame", 1130, 700, 200, 10), ("star_green", 150, 820, 100, -10)]),
    dict(id="03", shot="dictionary", anchor=1150, pad=6, bg=(236, 231, 255), mark=VIOLET, side="left",
         stickers=[("st_wand", 1140, 700, 200, 12), ("star_pink", 160, 800, 100, 8)]),
    dict(id="04", shot="path", anchor=1000, pad=6, bg=(255, 240, 212), mark=(255, 122, 26), side="right",
         stickers=[("st_target", 160, 760, 190, -10), ("star_gold", 1150, 820, 100, 14)]),
    dict(id="05", shot="story", anchor=850, pad=44, gap=75, bg=(255, 228, 238), mark=(242, 85, 143), side="left",
         stickers=[("st_book", 1140, 720, 210, 8), ("star_purple", 150, 800, 100, -12)]),
    dict(id="06", shot="progress", anchor=850, pad=6, bg=(226, 237, 255), mark=(59, 130, 246), side="right",
         stickers=[("st_trophy", 160, 740, 200, -8), ("star_blue", 1150, 820, 100, 12)]),
]

COPY = {
    "ru": {
        "01": (["Учи слова", "*из своей жизни*"], "Словарь, уроки и ИИ-карточки\n28 языков · от A1 до C2"),
        "02": (["*5 минут* в день —", "и слова не уходят"], "Урок дня сам вернёт слово,\nпока ты его не запомнишь"),
        "03": (["Пишешь слово —", "*ИИ соберёт карточку*"], "Перевод, пример, транскрипция\nи живая озвучка"),
        "04": (["От A2 к B1", "*по 2 минуты в день*"], "Грамматика, фразы и речь — по шагам.\nОшибки разберём отдельно"),
        "05": (["Истории", "*из твоих слов*"], "Читаешь — и слова встают на место"),
        "06": (["Видно,", "*как ты растёшь*"], "Неделя, цель и сколько слов\nты уже знаешь"),
    },
    "en": {
        "01": (["Learn words", "*from your life*"], "Dictionary, lessons and AI cards\n28 languages · A1 to C2"),
        "02": (["*5 minutes* a day,", "words that stick"], "Your daily lesson brings a word back\nuntil you remember it"),
        "03": (["Type a word,", "*AI builds the card*"], "Translation, example, transcription\nand a real voice"),
        "04": (["From A2 to B1", "*2 minutes a day*"], "Grammar, phrases and speaking, step by step.\nMistakes get their own drill"),
        "05": (["Stories", "*from your words*"], "Read, and the words fall into place"),
        "06": (["See", "*how you grow*"], "Your week, your goal and how many\nwords you already know"),
    },
    "de": {
        "01": (["Lerne Wörter", "*aus deinem Leben*"], "Wörterbuch, Lektionen und KI-Karten\n28 Sprachen · A1 bis C2"),
        "02": (["*5 Minuten* am Tag,", "und Wörter bleiben"], "Die Tageslektion bringt ein Wort zurück,\nbis es sitzt"),
        "03": (["Ein Wort tippen,", "*KI baut die Karte*"], "Übersetzung, Beispiel, Lautschrift\nund echte Aussprache"),
        "04": (["Von A2 zu B1", "*2 Minuten am Tag*"], "Grammatik, Wendungen und Sprechen in Schritten.\nFehler bekommen eigene Übungen"),
        "05": (["Geschichten", "*aus deinen Wörtern*"], "Lesen, und die Wörter sitzen"),
        "06": (["Sieh,", "*wie du wächst*"], "Deine Woche, dein Ziel und wie viele\nWörter du schon kannst"),
    },
    "es": {
        "01": (["Aprende palabras", "*de tu vida*"], "Diccionario, lecciones y tarjetas con IA\n28 idiomas · de A1 a C2"),
        "02": (["*5 minutos* al día", "y no se te olvidan"], "La lección del día te trae una palabra\nhasta que la recuerdas"),
        "03": (["Escribe una palabra:", "*la IA crea la tarjeta*"], "Traducción, ejemplo, transcripción\ny voz real"),
        "04": (["De A2 a B1", "*2 minutos al día*"], "Gramática, frases y conversación, paso a paso.\nTus errores tienen su propia práctica"),
        "05": (["Historias", "*con tus palabras*"], "Lees y las palabras encajan"),
        "06": (["Mira", "*cómo avanzas*"], "Tu semana, tu meta y cuántas\npalabras ya sabes"),
    },
    "fr": {
        "01": (["Apprends des mots", "*de ta vie*"], "Dictionnaire, leçons et cartes IA\n28 langues · de A1 à C2"),
        "02": (["*5 minutes* par jour", "et les mots restent"], "La leçon du jour ramène un mot\njusqu'à ce que tu le saches"),
        "03": (["Tape un mot,", "*l'IA crée la carte*"], "Traduction, exemple, transcription\net vraie voix"),
        "04": (["De A2 à B1", "*2 minutes par jour*"], "Grammaire, expressions et oral, pas à pas.\nTes erreurs ont leur propre exercice"),
        "05": (["Des histoires", "*avec tes mots*"], "Tu lis, et les mots se mettent en place"),
        "06": (["Vois", "*tes progrès*"], "Ta semaine, ton objectif et combien\nde mots tu connais déjà"),
    },
    "it": {
        "01": (["Impara parole", "*dalla tua vita*"], "Dizionario, lezioni e schede con IA\n28 lingue · da A1 a C2"),
        "02": (["*5 minuti* al giorno", "e le parole restano"], "La lezione del giorno riporta una parola\nfinché non la ricordi"),
        "03": (["Scrivi una parola,", "*l'IA crea la scheda*"], "Traduzione, esempio, trascrizione\ne voce vera"),
        "04": (["Da A2 a B1", "*2 minuti al giorno*"], "Grammatica, frasi e conversazione, passo dopo passo.\nGli errori hanno il loro esercizio"),
        "05": (["Storie", "*con le tue parole*"], "Leggi e le parole vanno al loro posto"),
        "06": (["Guarda", "*come cresci*"], "La tua settimana, il tuo obiettivo e quante\nparole sai già"),
    },
    "pt-PT": {
        "01": (["Aprende palavras", "*da tua vida*"], "Dicionário, lições e cartões com IA\n28 línguas · de A1 a C2"),
        "02": (["*5 minutos* por dia", "e as palavras ficam"], "A lição do dia traz uma palavra de volta\naté a saberes"),
        "03": (["Escreve uma palavra,", "*a IA cria o cartão*"], "Tradução, exemplo, transcrição\ne voz real"),
        "04": (["De A2 a B1", "*2 minutos por dia*"], "Gramática, expressões e conversação, passo a passo.\nOs erros têm o seu próprio treino"),
        "05": (["Histórias", "*com as tuas palavras*"], "Lês e as palavras encaixam"),
        "06": (["Vê", "*como evoluis*"], "A tua semana, o teu objetivo e quantas\npalavras já sabes"),
    },
    "ja": {
        "01": (["自分の暮らしから", "*単語を覚えよう*"], "辞書、レッスン、AIカード\n28言語 · A1〜C2"),
        "02": (["*1日5分*で", "単語が身につく"], "今日のレッスンが、覚えるまで\n単語を何度も出してくれる"),
        "03": (["単語を入れるだけ", "*AIがカードを作成*"], "訳、例文、発音記号\nそして自然な音声"),
        "04": (["A2からB1へ", "*1日2分ずつ*"], "文法、フレーズ、会話をステップで。\n間違いは専用の練習で"),
        "05": (["自分の単語で", "*ストーリーを*"], "読むうちに単語が定着する"),
        "06": (["成長が", "*目に見える*"], "今週の記録、目標、\n覚えた単語の数"),
    },
    "ko": {
        "01": (["내 일상 속", "*단어로 배우기*"], "사전, 레슨, AI 카드\n28개 언어 · A1부터 C2까지"),
        "02": (["*하루 5분*이면", "단어가 남아요"], "오늘의 레슨이 외울 때까지\n단어를 다시 보여 줘요"),
        "03": (["단어만 쓰면", "*AI가 카드 완성*"], "번역, 예문, 발음 기호\n그리고 자연스러운 음성"),
        "04": (["A2에서 B1까지", "*하루 2분씩*"], "문법, 표현, 말하기를 단계별로.\n틀린 부분은 따로 연습해요"),
        "05": (["내 단어로 만든", "*이야기*"], "읽다 보면 단어가 자리 잡아요"),
        "06": (["눈에 보이는", "*나의 성장*"], "이번 주 기록, 목표, 그리고\n이미 아는 단어 수"),
    },
    "ar": {
        "01": (["تعلّم كلمات", "*من حياتك*"], "قاموس ودروس وبطاقات بالذكاء الاصطناعي\n28 لغة · من A1 إلى C2"),
        "02": (["*5 دقائق* يوميًا", "والكلمات تبقى"], "درس اليوم يعيد الكلمة\nحتى تحفظها"),
        "03": (["اكتب كلمة،", "*والذكاء يصنع البطاقة*"], "ترجمة ومثال ونطق\nوصوت طبيعي"),
        "04": (["من A2 إلى B1", "*دقيقتان يوميًا*"], "قواعد وعبارات ومحادثة خطوة بخطوة.\nولأخطائك تمارين خاصة"),
        "05": (["قصص", "*من كلماتك*"], "تقرأ فتثبت الكلمات"),
        "06": (["شاهد", "*كيف تتقدّم*"], "أسبوعك وهدفك وعدد\nالكلمات التي تعرفها"),
    },
    "zh-Hans": {
        "01": (["从生活中", "*学单词*"], "词典、课程和 AI 卡片\n28 种语言 · A1 到 C2"),
        "02": (["*每天 5 分钟*", "单词不再忘"], "每日一课会把单词带回来，\n直到你记住为止"),
        "03": (["输入一个词，", "*AI 生成卡片*"], "翻译、例句、音标\n还有自然的发音"),
        "04": (["从 A2 到 B1", "*每天 2 分钟*"], "语法、短语和口语，一步一步来。\n错误有专门的练习"),
        "05": (["用你的单词", "*写成故事*"], "读着读着，单词就记住了"),
        "06": (["看得见的", "*进步*"], "本周记录、目标，\n以及你已掌握的单词数"),
    },
    "zh-Hant": {
        "01": (["從生活中", "*學單字*"], "字典、課程和 AI 卡片\n28 種語言 · A1 到 C2"),
        "02": (["*每天 5 分鐘*", "單字不再忘"], "每日一課會把單字帶回來，\n直到你記住為止"),
        "03": (["輸入一個字，", "*AI 產生卡片*"], "翻譯、例句、音標\n還有自然的發音"),
        "04": (["從 A2 到 B1", "*每天 2 分鐘*"], "文法、片語和口說，一步一步來。\n錯誤有專屬的練習"),
        "05": (["用你的單字", "*寫成故事*"], "讀著讀著，單字就記住了"),
        "06": (["看得見的", "*進步*"], "本週紀錄、目標，\n以及你已掌握的單字數"),
    },
}


def find_block(screen: Image.Image, anchor: int, pad: int, gap: int = 44) -> tuple[int, int, int, int]:
    rgb = screen.convert("RGB")
    diff = ImageChops.difference(rgb, Image.new("RGB", rgb.size, PAGE)).convert("L").point(lambda v: 255 if v > 3 else 0)
    x0, x1 = 40, rgb.width - 40
    rows = [diff.crop((x0, y, x1, y + 1)).getbbox() is not None for y in range(rgb.height)]
    top = anchor
    while top > 0 and not rows[top]:
        top -= 1
    blank, y = 0, top
    while y > 0 and blank < gap:
        y -= 1
        blank = blank + 1 if not rows[y] else 0
    start = y + blank
    blank, y = 0, top
    while y < rgb.height - 1 and blank < gap:
        y += 1
        blank = blank + 1 if not rows[y] else 0
    end = y - blank + 1
    box = diff.crop((x0, start, x1, end)).getbbox()
    left, right = (x0 + box[0], x0 + box[2]) if box else (x0, x1)
    return max(0, left - pad), max(0, start - pad), min(rgb.width, right + pad), min(rgb.height, end + pad)


def shadow_under(canvas: Image.Image, shape: Image.Image, x: int, y: int, blur: int, alpha: float, dy: int, color=(30, 20, 80)) -> None:
    pad = blur * 3
    sh = Image.new("RGBA", (shape.width + pad * 2, shape.height + pad * 2), (0, 0, 0, 0))
    tint = Image.new("RGBA", shape.size, color + (0,))
    tint.putalpha(shape.split()[3].point(lambda a: int(a * alpha)))
    sh.paste(tint, (pad, pad), tint)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    canvas.alpha_composite(sh, (x - pad, y - pad + dy))


def phone(screen: Image.Image, width: int) -> Image.Image:
    bezel = int(width * 0.028)
    inner = width - bezel * 2
    shot = v2.scaled(screen, inner)
    radius = int(width * 0.15)
    body = Image.new("RGBA", (width, shot.height + bezel * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(body)
    d.rounded_rectangle((0, 0, body.width - 1, body.height - 1), radius=radius, fill=(18, 17, 24, 255))
    d.rounded_rectangle((3, 3, body.width - 4, body.height - 4), radius=radius - 3, outline=(70, 68, 82, 255), width=3)
    body.alpha_composite(v2.rounded(shot, radius - bezel), (bezel, bezel))
    island_w, island_h = int(inner * 0.3), int(inner * 0.085)
    ix = (body.width - island_w) // 2
    top = bezel + int(inner * 0.03)
    d.rounded_rectangle((ix, top, ix + island_w, top + island_h), radius=island_h // 2, fill=(0, 0, 0, 255))
    return body


def callout(screen: Image.Image, box, width: int) -> Image.Image:
    piece = v2.scaled(screen.crop(box).convert("RGBA"), width)
    radius = int(width * 0.06)
    frame = Image.new("RGBA", (piece.width + 16, piece.height + 16), (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle((0, 0, frame.width - 1, frame.height - 1), radius=radius + 8, fill=(255, 255, 255, 255))
    frame.alpha_composite(v2.rounded(piece, radius), (8, 8))
    return frame


def headline(canvas: Image.Image, lang: str, lines: list[str], cx: float, top: int, ink, mark, mark_ink, size: int = 128) -> int:
    draw = ImageDraw.Draw(canvas)
    limit = BASE_W - 2 * 90
    f, widest = v2.headline_layout(lang, lines, size, draw)
    while widest > limit and size > 64:
        size -= 4
        f, widest = v2.headline_layout(lang, lines, size, draw)
    y = top
    line_h = int(size * 1.16)
    for line in lines:
        segments = [(v2.shape(lang, p), i % 2 == 1) for i, p in enumerate(line.split("*")) if p]
        if lang == "ar":
            segments.reverse()
        total = sum(draw.textlength(t, font=f) + (44 if m else 0) for t, m in segments)
        x = cx - total / 2
        for text, marked in segments:
            w = draw.textlength(text, font=f)
            pad_x = 22 if marked else 0
            if marked:
                box = draw.textbbox((x + pad_x, y), text + "Hg", font=f)
                pad_y = int(size * 0.09)
                draw.rounded_rectangle((x, box[1] - pad_y, x + w + pad_x * 2, box[3] + pad_y), radius=int(size * 0.3), fill=mark)
            draw.text((x + pad_x, y), text, font=f, fill=mark_ink if marked else ink)
            x += w + pad_x * 2
        y += line_h + (int(size * 0.2) if "*" in line else 0)
    return y


def subline(canvas: Image.Image, lang: str, text: str, cx: float, top: int, color, size: int = 48) -> int:
    draw = ImageDraw.Draw(canvas)
    f = v2.font(lang, size, "Medium")
    while size > 32 and max(draw.textlength(v2.shape(lang, l), font=f) for l in text.split("\n")) > BASE_W - 160:
        size -= 2
        f = v2.font(lang, size, "Medium")
    y = top
    for line in text.split("\n"):
        line = v2.shape(lang, line)
        draw.text((cx - draw.textlength(line, font=f) / 2, y), line, font=f, fill=color)
        y += int(size * 1.32)
    return y


def render(lang: str, slide: dict, fw: int) -> Image.Image:
    lines, sub = COPY[lang][slide["id"]]
    ink = slide.get("ink", INK)
    ox = (fw - BASE_W) / 2
    cx = fw / 2
    canvas = Image.new("RGBA", (fw, H), slide["bg"] + (255,))

    y = headline(canvas, lang, lines, cx, 190, ink, slide["mark"], slide.get("mark_ink", WHITE))
    y = subline(canvas, lang, sub, cx, y + 26, slide.get("sub_ink", v2.MUTED))

    screen = Image.open(SHOTS / lang / f"{slide['shot']}.png").convert("RGBA")
    body = phone(screen, 1010)
    px, py = int(cx - body.width / 2), max(y + 90, 880)
    shadow_under(canvas, body, px, py, 36, 0.16, 30)
    canvas.alpha_composite(body, (px, py))

    for name, sx, sy, width, angle in slide["stickers"]:
        v2.place(canvas, v2.scaled(v2.asset(lang, name), width), ox + sx, sy, angle=angle, shadow=False)

    bezel = int(body.width * 0.028)
    scale = (body.width - bezel * 2) / screen.width
    box = find_block(screen, slide["anchor"], slide["pad"], slide.get("gap", 44))
    left = slide["side"] == "left"
    card = callout(screen, box, round((box[2] - box[0]) * scale * 1.14))
    card = card.rotate(-2.5 if left else 2.5, resample=Image.BICUBIC, expand=True)
    ccx = px + bezel + (box[0] + box[2]) / 2 * scale + (-30 if left else 30)
    ccy = py + bezel + (box[1] + box[3]) / 2 * scale
    x, y0 = int(ccx - card.width / 2), int(ccy - card.height / 2)
    shadow_under(canvas, card, x, y0, 40, 0.30, 34)
    canvas.alpha_composite(card, (x, y0))
    return canvas.convert("RGB")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", nargs="*", default=list(COPY))
    parser.add_argument("--device", nargs="*", default=list(v2.DEVICES))
    args = parser.parse_args()
    for lang in args.lang:
        for device in args.device:
            dw, dh = v2.DEVICES[device]
            fw = max(BASE_W, round(dw * H / dh))
            folder = OUT / "screenshots" / device / lang
            folder.mkdir(parents=True, exist_ok=True)
            for slide in SLIDES:
                poster = render(lang, slide, fw)
                poster.resize((dw, dh), Image.LANCZOS).save(folder / f"poster-{slide['id']}.png", optimize=True)
        print("done", lang)


if __name__ == "__main__":
    main()
