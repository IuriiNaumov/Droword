#!/usr/bin/env python3
from __future__ import annotations

import json
from pathlib import Path

OUT = Path(__file__).resolve().parent / "seed"

LOCALES = {
    "en": ("English", "en_US"), "ru": ("Русский", "ru_RU"), "de": ("Deutsch", "de_DE"), "es": ("Español", "es_ES"),
    "fr": ("Français", "fr_FR"), "it": ("Italiano", "it_IT"), "pt-PT": ("Português", "pt_PT"), "ja": ("日本語", "ja_JP"),
    "ko": ("한국어", "ko_KR"), "ar": ("العربية", "ar_AE"), "zh-Hans": ("中文", "zh_CN"), "zh-Hant": ("中文", "zh_TW"),
}

SPANISH_DUE = [
    dict(word="La sandía", type="noun", transcription="la sanˈdi.a", example="Compramos una sandía enorme.", collocations=["sandía fresca", "jugo de sandía"], tag="Food", reaction="😋"),
    dict(word="La orilla", type="noun", transcription="la oˈɾi.ʎa", example="Caminamos por la orilla del río.", collocations=["a la orilla", "orilla del mar"]),
    dict(word="La mariposa", type="noun", transcription="la ma.ɾiˈpo.sa", example="Una mariposa azul voló sobre el jardín.", collocations=["mariposa monarca", "alas de mariposa"], reaction="🦋"),
    dict(word="Soñar", type="verb", transcription="soˈɲaɾ", example="Sueño con viajar a México.", collocations=["soñar con", "soñar despierto"], forms=["Sueño"]),
    dict(word="La suerte", type="noun", transcription="la ˈsweɾ.te", example="¡Buena suerte en tu examen!", collocations=["buena suerte", "tener suerte"], reaction="🍀"),
    dict(word="El atardecer", type="noun", transcription="el a.taɾ.ðeˈθeɾ", example="El atardecer en la playa es precioso.", collocations=["al atardecer"]),
    dict(word="Probar", type="verb", transcription="pɾoˈβaɾ", example="¿Quieres probar la paella?", collocations=["probar suerte", "probar algo nuevo"], tag="Food"),
    dict(word="El mercado", type="noun", transcription="el meɾˈka.ðo", example="El sábado fuimos al mercado.", collocations=["mercado de flores"], tag="Travel"),
]

SPANISH_KNOWN = [
    ("La casa", "La casa es grande."), ("El perro", "Mi perro se llama Toby."), ("El agua", "Quiero un vaso de agua."),
    ("Comer", "Vamos a comer juntos."), ("El libro", "Leo un libro cada mes."), ("La calle", "La calle está tranquila."),
    ("Viajar", "Me encanta viajar."), ("El tren", "El tren sale a las ocho."), ("La playa", "Vamos a la playa."),
    ("Feliz", "Estoy muy feliz hoy."), ("El amigo", "Mi amigo vive en Madrid."), ("La ciudad", "Me gusta esta ciudad."),
    ("Hablar", "Hablo un poco de español."), ("El pan", "El pan está caliente."), ("La noche", "Buenas noches."),
    ("El trabajo", "Voy al trabajo en bici."), ("Abrir", "¿Puedes abrir la ventana?"), ("La mesa", "La comida está en la mesa."),
    ("El cielo", "El cielo está azul."), ("Rápido", "El coche es rápido."), ("La flor", "Te regalo una flor."),
    ("Escribir", "Escribo en mi diario."), ("El mar", "El mar está tranquilo."), ("La tienda", "La tienda abre a las diez."),
    ("Bonito", "Qué bonito día."), ("Caminar", "Caminamos por el parque."), ("La luna", "La luna brilla."),
    ("El café", "Un café, por favor."), ("Aprender", "Aprendo algo nuevo cada día."), ("La familia", "Mi familia es grande."),
]

STEP_IDS = [
    ("ser-estar", "grammar"), ("cafe", "phrases"), ("pasado", "grammar"), ("direcciones", "listening"),
    ("gustar", "grammar"), ("tienda", "phrases"), ("futuro", "grammar"), ("presentarse", "speaking"),
    ("hay", "grammar"), ("hotel", "listening"), ("reflexivos", "grammar"), ("amigos", "speaking"),
]

SPANISH_STORY = dict(
    title="Un sábado en el mercado",
    story="El sábado Lucía fue al mercado con su abuela. Compraron pan, fresas y una sandía enorme. La sandía era tan grande que Lucía casi no podía llevarla. «Hoy tenemos suerte», dijo la abuela, y sonrió.",
    usedWords=["El mercado", "La sandía", "La suerte"],
)

SPANISH_STEP = dict(
    explanation="Gustar works the other way round: «I like» = me gusta. For many things: me gustan.",
    examples=[dict(text="Me gusta el café.", translation="I like coffee."), dict(text="Me gustan los perros.", translation="I like dogs.")],
    dialog=[],
    exercises=[
        dict(type="choice", prompt="Me ___ los gatos.", options=["gusta", "gustan", "gusto"], answer="gustan", why="Gatos is plural, so gustan."),
        dict(type="choice", prompt="I really love music.", options=["Me encanta la música", "Me encantan la música", "Yo encanto la música"], answer="Me encanta la música", why="Música is one thing, so encanta."),
    ],
    words=[dict(word="encantar", translation="to love")],
    question="¿Qué te gusta hacer los fines de semana?",
    questionHint="What do you like to do on weekends?",
)

NATIVE = {
    "ru": dict(
        name="Алекс",
        words="Арбуз|Берег|Бабочка|Мечтать|Удача|Закат|Пробовать|Рынок|Дом|Собака|Вода|Есть|Книга|Улица|Путешествовать|Поезд|Пляж|Счастливый|Друг|Город|Говорить|Хлеб|Ночь|Работа|Открывать|Стол|Небо|Быстрый|Цветок|Писать|Море|Магазин|Красивый|Гулять|Луна|Кофе|Учить|Семья",
        explain=("Большая зелёная ягода со сладкой красной мякотью.", "Край реки, озера или моря."),
        steps="Ser и estar|В кафе: ¿Me pone un café?|Прошедшее: fui, comí|Как пройти: a la derecha|Me gusta и me encanta|В магазине: ¿Cuánto cuesta?|Планы: voy a + глагол|Расскажи о себе|Hay и está|В отеле|Me levanto, me ducho|Планы с друзьями",
        goal="Скажешь, что тебе нравится",
    ),
    "en": dict(
        name="Alex",
        words="Watermelon|Shore|Butterfly|To dream|Luck|Sunset|To try|Market|House|Dog|Water|To eat|Book|Street|To travel|Train|Beach|Happy|Friend|City|To speak|Bread|Night|Work|To open|Table|Sky|Fast|Flower|To write|Sea|Shop|Pretty|To walk|Moon|Coffee|To learn|Family",
        explain=("A big green fruit with sweet red flesh.", "The edge of a river, lake or sea."),
        steps="Ser and estar|At a café: ¿Me pone un café?|Past tense: fui, comí|Directions: a la derecha|Me gusta and me encanta|In a shop: ¿Cuánto cuesta?|Plans: voy a + verb|Talk about yourself|Hay and está|At the hotel|Me levanto, me ducho|Plans with friends",
        goal="Say what you like",
    ),
    "de": dict(
        name="Alex",
        words="Wassermelone|Ufer|Schmetterling|Träumen|Glück|Sonnenuntergang|Probieren|Markt|Haus|Hund|Wasser|Essen|Buch|Straße|Reisen|Zug|Strand|Glücklich|Freund|Stadt|Sprechen|Brot|Nacht|Arbeit|Öffnen|Tisch|Himmel|Schnell|Blume|Schreiben|Meer|Laden|Schön|Spazieren|Mond|Kaffee|Lernen|Familie",
        explain=("Große grüne Frucht mit süßem rotem Fruchtfleisch.", "Der Rand eines Flusses, Sees oder Meeres."),
        steps="Ser und estar|Im Café: ¿Me pone un café?|Vergangenheit: fui, comí|Wegbeschreibung: a la derecha|Me gusta und me encanta|Im Laden: ¿Cuánto cuesta?|Pläne: voy a + Verb|Erzähl von dir|Hay und está|Im Hotel|Me levanto, me ducho|Pläne mit Freunden",
        goal="Sag, was dir gefällt",
    ),
    "fr": dict(
        name="Alex",
        words="Pastèque|Rive|Papillon|Rêver|Chance|Coucher de soleil|Goûter|Marché|Maison|Chien|Eau|Manger|Livre|Rue|Voyager|Train|Plage|Heureux|Ami|Ville|Parler|Pain|Nuit|Travail|Ouvrir|Table|Ciel|Rapide|Fleur|Écrire|Mer|Magasin|Joli|Marcher|Lune|Café|Apprendre|Famille",
        explain=("Gros fruit vert à la chair rouge et sucrée.", "Le bord d'une rivière, d'un lac ou de la mer."),
        steps="Ser et estar|Au café : ¿Me pone un café?|Le passé : fui, comí|Itinéraire : a la derecha|Me gusta et me encanta|En boutique : ¿Cuánto cuesta?|Projets : voy a + verbe|Parle de toi|Hay et está|À l'hôtel|Me levanto, me ducho|Sortir entre amis",
        goal="Dis ce que tu aimes",
    ),
    "it": dict(
        name="Alex",
        words="Anguria|Riva|Farfalla|Sognare|Fortuna|Tramonto|Assaggiare|Mercato|Casa|Cane|Acqua|Mangiare|Libro|Strada|Viaggiare|Treno|Spiaggia|Felice|Amico|Città|Parlare|Pane|Notte|Lavoro|Aprire|Tavolo|Cielo|Veloce|Fiore|Scrivere|Mare|Negozio|Bello|Camminare|Luna|Caffè|Imparare|Famiglia",
        explain=("Grande frutto verde con polpa rossa e dolce.", "Il bordo di un fiume, di un lago o del mare."),
        steps="Ser e estar|Al bar: ¿Me pone un café?|Il passato: fui, comí|Indicazioni: a la derecha|Me gusta e me encanta|In negozio: ¿Cuánto cuesta?|Progetti: voy a + verbo|Parla di te|Hay e está|In hotel|Me levanto, me ducho|Piani con gli amici",
        goal="Di' cosa ti piace",
    ),
    "pt-PT": dict(
        name="Alex",
        words="Melancia|Margem|Borboleta|Sonhar|Sorte|Pôr do sol|Provar|Mercado|Casa|Cão|Água|Comer|Livro|Rua|Viajar|Comboio|Praia|Feliz|Amigo|Cidade|Falar|Pão|Noite|Trabalho|Abrir|Mesa|Céu|Rápido|Flor|Escrever|Mar|Loja|Bonito|Caminhar|Lua|Café|Aprender|Família",
        explain=("Fruta grande e verde com polpa vermelha e doce.", "A beira de um rio, lago ou mar."),
        steps="Ser e estar|No café: ¿Me pone un café?|Passado: fui, comí|Direções: a la derecha|Me gusta e me encanta|Na loja: ¿Cuánto cuesta?|Planos: voy a + verbo|Fala de ti|Hay e está|No hotel|Me levanto, me ducho|Planos com amigos",
        goal="Diz do que gostas",
    ),
    "ja": dict(
        name="アレックス",
        words="スイカ|岸辺|蝶|夢を見る|運|夕暮れ|試す|市場|家|犬|水|食べる|本|通り|旅行する|電車|ビーチ|幸せな|友達|街|話す|パン|夜|仕事|開ける|テーブル|空|速い|花|書く|海|店|きれいな|歩く|月|コーヒー|学ぶ|家族",
        explain=("甘くて赤い果肉の大きな緑の果物。", "川や湖、海のふち。"),
        steps="Ser と estar|カフェで：¿Me pone un café?|過去形：fui, comí|道案内：a la derecha|Me gusta と me encanta|お店で：¿Cuánto cuesta?|予定：voy a + 動詞|自己紹介|Hay と está|ホテルで|Me levanto, me ducho|友達と予定を立てる",
        goal="好きなものを言えるようになる",
    ),
    "ko": dict(
        name="알렉스",
        words="수박|강가|나비|꿈꾸다|행운|해질녘|맛보다|시장|집|개|물|먹다|책|거리|여행하다|기차|해변|행복한|친구|도시|말하다|빵|밤|일|열다|탁자|하늘|빠른|꽃|쓰다|바다|가게|예쁜|걷다|달|커피|배우다|가족",
        explain=("달콤하고 빨간 속살을 가진 큰 초록 과일.", "강이나 호수, 바다의 가장자리."),
        steps="Ser와 estar|카페에서: ¿Me pone un café?|과거형: fui, comí|길 안내: a la derecha|Me gusta와 me encanta|가게에서: ¿Cuánto cuesta?|계획: voy a + 동사|자기소개|Hay와 está|호텔에서|Me levanto, me ducho|친구와 약속",
        goal="좋아하는 것을 말해요",
    ),
    "ar": dict(
        name="أليكس",
        words="بطيخ|ضفة|فراشة|يحلم|حظ|غروب الشمس|يتذوق|سوق|بيت|كلب|ماء|يأكل|كتاب|شارع|يسافر|قطار|شاطئ|سعيد|صديق|مدينة|يتكلم|خبز|ليل|عمل|يفتح|طاولة|سماء|سريع|زهرة|يكتب|بحر|متجر|جميل|يمشي|قمر|قهوة|يتعلم|عائلة",
        explain=("فاكهة خضراء كبيرة لبّها أحمر وحلو.", "حافة النهر أو البحيرة أو البحر."),
        steps="Ser و estar|في المقهى: ¿Me pone un café?|الماضي: fui, comí|الاتجاهات: a la derecha|Me gusta و me encanta|في المتجر: ¿Cuánto cuesta?|الخطط: voy a + فعل|تحدّث عن نفسك|Hay و está|في الفندق|Me levanto, me ducho|خطط مع الأصدقاء",
        goal="قل ما الذي يعجبك",
    ),
    "zh-Hans": dict(
        name="亚历克斯",
        words="西瓜|岸边|蝴蝶|梦想|运气|黄昏|尝试|市场|房子|狗|水|吃|书|街道|旅行|火车|海滩|快乐|朋友|城市|说|面包|夜晚|工作|打开|桌子|天空|快|花|写|海|商店|漂亮|散步|月亮|咖啡|学习|家庭",
        explain=("绿色的大果实，果肉红而甜。", "河、湖或海的边缘。"),
        steps="Ser 和 estar|在咖啡馆：¿Me pone un café?|过去时：fui, comí|问路：a la derecha|Me gusta 和 me encanta|在商店：¿Cuánto cuesta?|计划：voy a + 动词|介绍自己|Hay 和 está|在酒店|Me levanto, me ducho|和朋友约好",
        goal="说出你喜欢什么",
    ),
    "zh-Hant": dict(
        name="亞歷克斯",
        words="西瓜|岸邊|蝴蝶|夢想|運氣|黃昏|嘗試|市場|房子|狗|水|吃|書|街道|旅行|火車|海灘|快樂|朋友|城市|說|麵包|夜晚|工作|打開|桌子|天空|快|花|寫|海|商店|漂亮|散步|月亮|咖啡|學習|家庭",
        explain=("綠色的大果實，果肉紅而甜。", "河、湖或海的邊緣。"),
        steps="Ser 和 estar|在咖啡館：¿Me pone un café?|過去式：fui, comí|問路：a la derecha|Me gusta 和 me encanta|在商店：¿Cuánto cuesta?|計畫：voy a + 動詞|介紹自己|Hay 和 está|在飯店|Me levanto, me ducho|和朋友約好",
        goal="說出你喜歡什麼",
    ),
}

ENGLISH_FOR_SPANISH = dict(
    learning="English",
    name="Alex",
    due=[
        dict(word="Watermelon", translation="Sandía", type="noun", transcription="ˈwɔːtərˌmelən", example="We bought a huge watermelon.", explanation="Fruta grande y verde con pulpa roja y dulce.", collocations=["fresh watermelon", "watermelon juice"], tag="Food", reaction="😋"),
        dict(word="Shore", translation="Orilla", type="noun", transcription="ʃɔːr", example="We walked along the shore of the river.", explanation="El borde de un río, un lago o el mar.", collocations=["on the shore", "the shore of the sea"]),
        dict(word="Butterfly", translation="Mariposa", type="noun", transcription="ˈbʌtərflaɪ", example="A blue butterfly flew over the garden.", collocations=["monarch butterfly", "butterfly wings"], reaction="🦋"),
        dict(word="Dream", translation="Soñar", type="verb", transcription="driːm", example="I dream about traveling to Mexico.", collocations=["dream about", "daydream"]),
        dict(word="Luck", translation="Suerte", type="noun", transcription="lʌk", example="Good luck on your exam!", collocations=["good luck", "bad luck"], reaction="🍀"),
        dict(word="Sunset", translation="Atardecer", type="noun", transcription="ˈsʌnset", example="The sunset at the beach is beautiful.", collocations=["at sunset"]),
        dict(word="Try", translation="Probar", type="verb", transcription="traɪ", example="Do you want to try the paella?", collocations=["try something new"], tag="Food"),
        dict(word="Market", translation="Mercado", type="noun", transcription="ˈmɑːrkɪt", example="On Saturday we went to the market.", collocations=["flower market"], tag="Travel"),
    ],
    known=[
        ("House", "Casa", "The house is big."), ("Dog", "Perro", "My dog is called Toby."), ("Water", "Agua", "A glass of water, please."),
        ("Eat", "Comer", "Let's eat together."), ("Book", "Libro", "I read a book every month."), ("Street", "Calle", "The street is quiet."),
        ("Travel", "Viajar", "I love to travel."), ("Train", "Tren", "The train leaves at eight."), ("Beach", "Playa", "Let's go to the beach."),
        ("Happy", "Feliz", "I'm very happy today."), ("Friend", "Amigo", "My friend lives in London."), ("City", "Ciudad", "I like this city."),
        ("Speak", "Hablar", "I speak a little English."), ("Bread", "Pan", "The bread is warm."), ("Night", "Noche", "Good night."),
        ("Work", "Trabajo", "I go to work by bike."), ("Open", "Abrir", "Can you open the window?"), ("Table", "Mesa", "Dinner is on the table."),
        ("Sky", "Cielo", "The sky is blue."), ("Fast", "Rápido", "The car is fast."), ("Flower", "Flor", "This flower is for you."),
        ("Write", "Escribir", "I write in my diary."), ("Sea", "Mar", "The sea is calm."), ("Shop", "Tienda", "The shop opens at ten."),
        ("Pretty", "Bonito", "What a pretty day."), ("Walk", "Caminar", "We walk in the park."), ("Moon", "Luna", "The moon is bright."),
        ("Coffee", "Café", "A coffee, please."), ("Learn", "Aprender", "I learn something new every day."), ("Family", "Familia", "My family is big."),
    ],
    steps="Present Simple y Continuous|En el café: Can I get a coffee?|Pasado: went, ate|Direcciones: turn left|Like y would like|En la tienda: How much is it?|Planes: going to + verbo|Habla de ti|There is y there are|En el hotel|Rutina: I get up early|Planes con amigos",
    step_ids=["present", "cafe", "past", "directions", "like", "shop", "going-to", "yourself", "there-is", "hotel", "routine", "friends"],
    goal="Di qué te gusta y qué quieres",
    mistakes=[("Present Simple y Continuous", "I am work → I work"), ("Present Simple y Continuous", "She go → She goes")],
    story=dict(
        title="A Saturday at the market",
        story="On Saturday Lucy went to the market with her grandma. They bought bread, strawberries and a huge watermelon. The watermelon was so big that Lucy could hardly carry it. “What luck!” said her grandma, and smiled.",
        translation="",
        usedWords=["Market", "Watermelon", "Luck"],
    ),
    step=dict(
        explanation="Like = gustar en general. Would like = querer, con educación.",
        examples=[dict(text="I like coffee.", translation="Me gusta el café."), dict(text="I would like a coffee.", translation="Quisiera un café.")],
        dialog=[],
        exercises=[
            dict(type="choice", prompt="I ___ a table for two, please.", options=["would like", "like", "likes"], answer="would like", why="Pides algo con educación: would like."),
            dict(type="choice", prompt="Me gustan los gatos.", options=["I like cats", "I would like cats", "I likes cats"], answer="I like cats", why="Es un gusto en general: like."),
        ],
        words=[dict(word="would like", translation="querer, quisiera")],
        question="What do you like to do on weekends?",
        questionHint="¿Qué te gusta hacer los fines de semana?",
    ),
)


def spanish_content(lang: str) -> dict:
    native = NATIVE[lang]
    translations = native["words"].split("|")
    assert len(translations) == len(SPANISH_DUE) + len(SPANISH_KNOWN), lang
    due = []
    for index, entry in enumerate(SPANISH_DUE):
        item = dict(entry, translation=translations[index])
        if index < 2:
            item["explanation"] = native["explain"][index]
        due.append(item)
    known = [[word, translations[len(SPANISH_DUE) + i], example] for i, (word, example) in enumerate(SPANISH_KNOWN)]
    titles = native["steps"].split("|")
    steps = [dict(id=sid, kind=kind, title=titles[i], goal=native["goal"] if i == 4 else "") for i, (sid, kind) in enumerate(STEP_IDS)]
    by_word = {e["word"]: translations[i] for i, e in enumerate(SPANISH_DUE)}
    return dict(
        native=LOCALES[lang][0], learning="Español", level="A2", userName=native["name"],
        due=due, known=known, steps=steps, stepsDone=4, stepContent=SPANISH_STEP,
        mistakes=[[titles[0], "es → está"], [titles[0], "soy → estoy"]],
        story=dict(SPANISH_STORY, translation=""),
        storySeeds=[[w, by_word[w]] for w in SPANISH_STORY["usedWords"]],
    )


def english_content() -> dict:
    data = ENGLISH_FOR_SPANISH
    titles = data["steps"].split("|")
    kinds = [kind for _, kind in STEP_IDS]
    steps = [dict(id=sid, kind=kinds[i], title=titles[i], goal=data["goal"] if i == 4 else "") for i, sid in enumerate(data["step_ids"])]
    by_word = {e["word"]: e["translation"] for e in data["due"]}
    return dict(
        native="Español", learning=data["learning"], level="A2", userName=data["name"],
        due=data["due"], known=[list(k) for k in data["known"]], steps=steps, stepsDone=4, stepContent=data["step"],
        mistakes=[list(m) for m in data["mistakes"]], story=data["story"],
        storySeeds=[[w, by_word[w]] for w in data["story"]["usedWords"]],
    )


def main() -> None:
    OUT.mkdir(exist_ok=True)
    for lang, (_, locale) in LOCALES.items():
        content = english_content() if lang == "es" else spanish_content(lang)
        content["appleLanguage"] = lang
        content["appleLocale"] = locale
        (OUT / f"{lang}.json").write_text(json.dumps(content, ensure_ascii=False, indent=1))
    print(OUT)


if __name__ == "__main__":
    main()
