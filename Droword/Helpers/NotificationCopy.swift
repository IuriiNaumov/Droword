import Foundation

enum NotificationCopy {
    struct Message {
        let title: String
        let body: String
        var word: String? = nil
        var opensPath = false
    }

    private static let pathPairs: [Pair] = [
        (
            L("Step {N} is waiting",
              ru: "Шаг {N} ждёт",
              de: "Schritt {N} wartet",
              es: "El paso {N} te espera",
              fr: "L’étape {N} t’attend",
              ja: "ステップ{N}が待ってるよ",
              ko: "{N}단계가 기다려요",
              ar: "الخطوة {N} بانتظارك",
              it: "Il passo {N} ti aspetta",
              zhHans: "第 {N} 步在等你",
              zhHant: "第 {N} 步在等你",
              pt: "O passo {N} está à tua espera"),
            L("Today: {STEP}. Two minutes, I'll time it.",
              ru: "Сегодня: {STEP}. Две минуты, я засеку.",
              de: "Heute: {STEP}. Zwei Minuten, ich stoppe mit.",
              es: "Hoy: {STEP}. Dos minutos, yo cronometro.",
              fr: "Aujourd’hui : {STEP}. Deux minutes, je chronomètre.",
              ja: "今日は「{STEP}」。2分だけ、タイマーは任せて。",
              ko: "오늘은 {STEP}. 딱 2분, 시간은 제가 잴게요.",
              ar: "اليوم: {STEP}. دقيقتان فقط، وأنا أحسب الوقت.",
              it: "Oggi: {STEP}. Due minuti, cronometro io.",
              zhHans: "今天：{STEP}。两分钟，我来计时。",
              zhHant: "今天：{STEP}。兩分鐘，我來計時。",
              pt: "Hoje: {STEP}. Dois minutos, eu cronometro.")
        ),
        (
            L("Today, step {N}: {STEP}",
              ru: "Сегодня шаг {N}: {STEP}",
              de: "Heute Schritt {N}: {STEP}",
              es: "Hoy, paso {N}: {STEP}",
              fr: "Aujourd’hui, étape {N} : {STEP}",
              ja: "今日はステップ{N}：{STEP}",
              ko: "오늘은 {N}단계: {STEP}",
              ar: "اليوم الخطوة {N}: {STEP}",
              it: "Oggi passo {N}: {STEP}",
              zhHans: "今天第 {N} 步：{STEP}",
              zhHant: "今天第 {N} 步：{STEP}",
              pt: "Hoje, passo {N}: {STEP}"),
            L("Two minutes. I've already laid out the examples.",
              ru: "Две минуты. Примеры я уже разложил.",
              de: "Zwei Minuten. Die Beispiele liegen schon bereit.",
              es: "Dos minutos. Ya dejé los ejemplos listos.",
              fr: "Deux minutes. J’ai déjà préparé les exemples.",
              ja: "2分だけ。例文はもう並べておいたよ。",
              ko: "2분이면 돼요. 예문은 벌써 준비해 뒀어요.",
              ar: "دقيقتان. جهّزت الأمثلة مسبقًا.",
              it: "Due minuti. Gli esempi li ho già preparati.",
              zhHans: "两分钟。例句我已经摆好了。",
              zhHant: "兩分鐘。例句我已經擺好了。",
              pt: "Dois minutos. Já deixei os exemplos prontos.")
        ),
        (
            L("A tiny step for today",
              ru: "Маленький шаг на сегодня",
              de: "Ein kleiner Schritt für heute",
              es: "Un pasito para hoy",
              fr: "Un petit pas pour aujourd’hui",
              ja: "今日の小さな一歩",
              ko: "오늘의 작은 한 걸음",
              ar: "خطوة صغيرة لليوم",
              it: "Un piccolo passo per oggi",
              zhHans: "今天的一小步",
              zhHant: "今天的一小步",
              pt: "Um passinho para hoje"),
            L("Step {N}: {STEP}. Just two minutes, honest.",
              ru: "Шаг {N}: {STEP}. Всего две минуты, честно.",
              de: "Schritt {N}: {STEP}. Nur zwei Minuten, ehrlich.",
              es: "Paso {N}: {STEP}. Solo dos minutos, de verdad.",
              fr: "Étape {N} : {STEP}. Deux minutes, promis.",
              ja: "ステップ{N}：{STEP}。ほんとに2分だけ。",
              ko: "{N}단계: {STEP}. 진짜 2분이면 끝나요.",
              ar: "الخطوة {N}: {STEP}. دقيقتان فقط، صدقًا.",
              it: "Passo {N}: {STEP}. Solo due minuti, giuro.",
              zhHans: "第 {N} 步：{STEP}。真的只要两分钟。",
              zhHant: "第 {N} 步：{STEP}。真的只要兩分鐘。",
              pt: "Passo {N}: {STEP}. Só dois minutos, a sério.")
        )
    ]

    private static let weakPairs: [Pair] = [
        (
            L("{TOPIC} again?",
              ru: "{TOPIC} опять шалят?",
              de: "Schon wieder {TOPIC}?",
              es: "¿Otra vez {TOPIC}?",
              fr: "Encore {TOPIC} ?",
              ja: "また「{TOPIC}」？",
              ko: "또 {TOPIC}?",
              ar: "{TOPIC} مرة أخرى؟",
              it: "Di nuovo {TOPIC}?",
              zhHans: "又是「{TOPIC}」？",
              zhHant: "又是「{TOPIC}」？",
              pt: "Outra vez {TOPIC}?"),
            L("I made a two-minute drill out of your mistakes. Let's sort it out.",
              ru: "Я собрал из твоих ошибок тренировку на две минуты. Давай разберёмся.",
              de: "Ich hab aus deinen Fehlern eine Zwei-Minuten-Übung gebaut. Lass uns das klären.",
              es: "Hice una práctica de dos minutos con tus errores. Vamos a arreglarlo.",
              fr: "J’ai fait un exercice de deux minutes avec tes erreurs. On règle ça.",
              ja: "ミスから2分の練習を作ったよ。片づけちゃおう。",
              ko: "실수로 2분짜리 연습을 만들었어요. 같이 정리해 봐요.",
              ar: "صنعت من أخطائك تدريبًا لدقيقتين. لنصلحها معًا.",
              it: "Ho fatto un esercizio di due minuti con i tuoi errori. Sistemiamolo.",
              zhHans: "我用你的错误做了个两分钟的小练习。一起搞定它。",
              zhHant: "我用你的錯誤做了個兩分鐘的小練習。一起搞定它。",
              pt: "Fiz um treino de dois minutos com os teus erros. Vamos resolver isto.")
        )
    ]

    struct SampleWord {
        let text: String
        let meaning: String?
    }

    enum DayPart {
        case morning, day, evening, night

        init(hour: Int) {
            switch hour {
            case 5..<12: self = .morning
            case 12..<17: self = .day
            case 17..<22: self = .evening
            default: self = .night
            }
        }
    }

    private typealias Table = [String: String]
    private typealias Pair = (title: Table, body: Table)

    nonisolated(unsafe) static var languageOverride: String?

    private static var languageCode: String {
        languageOverride ?? AppLanguage.code
    }

    private static func t(_ table: Table) -> String {
        let code = languageCode
        if let exact = table[code] { return exact }
        let short = String(code.prefix(2))
        return table[short] ?? table["en"] ?? ""
    }

    private static var dayIndex: Int {
        Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
    }

    private static func L(
        _ en: String, ru: String, de: String, es: String, fr: String,
        ja: String, ko: String, ar: String, it: String,
        zhHans: String, zhHant: String, pt: String
    ) -> Table {
        [
            "en": en, "ru": ru, "de": de, "es": es, "fr": fr,
            "ja": ja, "ko": ko, "ar": ar, "it": it,
            "zh-Hans": zhHans, "zh-Hant": zhHant, "pt-PT": pt
        ]
    }

    private static func wordsNoun(_ n: Int) -> String {
        let one = n == 1
        switch languageCode {
        case "ru": return RussianPlural.words(n)
        case "de": return one ? "Wort" : "Wörter"
        case "es": return one ? "palabra" : "palabras"
        case "fr": return one ? "mot" : "mots"
        case "it": return one ? "parola" : "parole"
        case "pt-PT": return one ? "palavra" : "palavras"
        case "ar":
            if n == 1 { return "كلمة" }
            if n == 2 { return "كلمتان" }
            return (3...10).contains(n % 100) ? "كلمات" : "كلمة"
        case "ja", "ko", "zh-Hans", "zh-Hant": return ""
        default: return one ? "word" : "words"
        }
    }

    private static func fill(
        _ template: String,
        count: Int? = nil,
        word: String? = nil,
        meaning: String? = nil,
        others: Int? = nil,
        total: Int? = nil
    ) -> String {
        var result = template
        if let count {
            result = result
                .replacingOccurrences(of: "{COUNT}", with: "\(count)")
                .replacingOccurrences(of: "{WORDS}", with: wordsNoun(count))
        }
        if let others {
            result = result
                .replacingOccurrences(of: "{OTHERS}", with: "\(others)")
                .replacingOccurrences(of: "{OTHERWORDS}", with: wordsNoun(others))
        }
        if let total {
            result = result
                .replacingOccurrences(of: "{TOTAL}", with: "\(total)")
                .replacingOccurrences(of: "{TOTALWORDS}", with: wordsNoun(total))
        }
        if let word {
            result = result.replacingOccurrences(of: "{WORD}", with: word)
        }
        if let meaning {
            result = result.replacingOccurrences(of: "{MEANING}", with: meaning)
        }
        return result
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    private static func shortMeaning(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let first = raw
            .components(separatedBy: CharacterSet(charactersIn: ";,\n"))
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !first.isEmpty, first.count <= 40 else { return nil }
        return first
    }

    struct PathInfo {
        let number: Int
        let title: String
        var weakTopic: String? = nil
    }

    static func daily(dueCount: Int, word: SampleWord?, hour: Int, day: Int, path: PathInfo? = nil) -> Message {
        let variant = day % 4
        if let path, variant != 2 {
            if variant == 1, let topic = path.weakTopic {
                let pair = weakPairs[(day / 4) % weakPairs.count]
                return Message(
                    title: t(pair.title).replacingOccurrences(of: "{TOPIC}", with: topic),
                    body: t(pair.body).replacingOccurrences(of: "{TOPIC}", with: topic),
                    opensPath: true
                )
            }
            let pair = pathPairs[day % pathPairs.count]
            func step(_ text: String) -> String {
                text
                    .replacingOccurrences(of: "{N}", with: "\(path.number)")
                    .replacingOccurrences(of: "{STEP}", with: path.title)
            }
            return Message(title: step(t(pair.title)), body: step(t(pair.body)), opensPath: true)
        }
        if variant == 2, let word, let meaning = shortMeaning(word.meaning) {
            let pair = quizPairs[(day / 4) % quizPairs.count]
            return Message(
                title: fill(t(pair.title), meaning: meaning),
                body: fill(t(pair.body), meaning: meaning),
                word: word.text
            )
        }
        if variant == 3 || (dueCount == 0 && variant != 2), let word {
            let pair = wordPairs[(day / 4) % wordPairs.count]
            return Message(
                title: fill(t(pair.title), word: word.text),
                body: fill(t(pair.body), word: word.text),
                word: word.text
            )
        }
        let part = DayPart(hour: hour)
        if dueCount > 0 {
            let pairs = countPairs(part)
            let pair = pairs[day % pairs.count]
            return Message(title: t(pair.title), body: fill(t(pair.body), count: dueCount))
        }
        let pair = freePair(part)
        return Message(title: t(pair.title), body: t(pair.body))
    }

    private static func countPairs(_ part: DayPart) -> [Pair] {
        switch part {
        case .morning:
            return [
                (
                    L("Good morning ☕️",
                      ru: "Доброе утро ☕️",
                      de: "Guten Morgen ☕️",
                      es: "Buenos días ☕️",
                      fr: "Bonjour ☕️",
                      ja: "おはよう ☕️",
                      ko: "좋은 아침 ☕️",
                      ar: "صباح الخير ☕️",
                      it: "Buongiorno ☕️",
                      zhHans: "早上好 ☕️",
                      zhHant: "早安 ☕️",
                      pt: "Bom dia ☕️"),
                    L("I've got {COUNT} {WORDS} to review — exactly one cup of coffee's worth.",
                      ru: "У меня тут {COUNT} {WORDS} на повторение — ровно на одну чашку кофе.",
                      de: "Ich hab {COUNT} {WORDS} zum Wiederholen – genau eine Tasse Kaffee lang.",
                      es: "Tengo {COUNT} {WORDS} para repasar: justo lo que dura un café.",
                      fr: "J'ai {COUNT} {WORDS} à réviser, pile le temps d'un café.",
                      ja: "復習する単語が{COUNT}語あるよ。ちょうどコーヒー1杯ぶん。",
                      ko: "복습할 단어가 {COUNT}개 있어. 딱 커피 한 잔 분량이야.",
                      ar: "عندي {COUNT} {WORDS} للمراجعة، بالضبط بقدر فنجان قهوة.",
                      it: "Ho {COUNT} {WORDS} da ripassare: giusto il tempo di un caffè.",
                      zhHans: "有{COUNT}个词等你复习，刚好一杯咖啡的时间。",
                      zhHant: "有{COUNT}個詞等你複習，剛好一杯咖啡的時間。",
                      pt: "Tenho {COUNT} {WORDS} para rever: o tempo exato de um café.")
                ),
                (
                    L("Morning warm-up",
                      ru: "Утренняя разминка",
                      de: "Morgen-Warm-up",
                      es: "Calentamiento matutino",
                      fr: "Échauffement du matin",
                      ja: "朝のウォーミングアップ",
                      ko: "아침 워밍업",
                      ar: "تمرين الصباح",
                      it: "Riscaldamento mattutino",
                      zhHans: "晨间热身",
                      zhHant: "晨間暖身",
                      pt: "Aquecimento matinal"),
                    L("{COUNT} {WORDS}, five minutes, and your brain wakes up before you do.",
                      ru: "{COUNT} {WORDS}, пять минут — и мозг проснётся раньше тебя.",
                      de: "{COUNT} {WORDS}, fünf Minuten – und dein Gehirn ist schneller wach als du.",
                      es: "{COUNT} {WORDS}, cinco minutos, y tu cerebro se despierta antes que tú.",
                      fr: "{COUNT} {WORDS}, cinq minutes, et ton cerveau se réveille avant toi.",
                      ja: "{COUNT}語を5分で。体より先に頭が起きるよ。",
                      ko: "{COUNT}개, 5분이면 돼. 너보다 뇌가 먼저 깰걸.",
                      ar: "{COUNT} {WORDS} وخمس دقائق، وسيستيقظ عقلك قبلك.",
                      it: "{COUNT} {WORDS}, cinque minuti, e il cervello si sveglia prima di te.",
                      zhHans: "{COUNT}个词，五分钟，你的大脑会比你先醒。",
                      zhHant: "{COUNT}個詞，五分鐘，你的大腦會比你先醒。",
                      pt: "{COUNT} {WORDS}, cinco minutos, e o teu cérebro acorda antes de ti.")
                ),
                (
                    L("I'm up already",
                      ru: "Я уже встал",
                      de: "Ich bin schon wach",
                      es: "Ya me levanté",
                      fr: "Je suis déjà debout",
                      ja: "もう起きてるよ",
                      ko: "난 벌써 일어났어",
                      ar: "أنا مستيقظ من بدري",
                      it: "Io sono già sveglio",
                      zhHans: "我已经起床啦",
                      zhHant: "我已經起床囉",
                      pt: "Já estou acordado"),
                    L("I even sorted {COUNT} {WORDS} for you. Your move.",
                      ru: "И даже разложил {COUNT} {WORDS} по полочкам. Твой ход.",
                      de: "Und hab dir sogar {COUNT} {WORDS} sortiert. Du bist dran.",
                      es: "Y hasta te ordené {COUNT} {WORDS}. Te toca.",
                      fr: "J'ai même rangé {COUNT} {WORDS} pour toi. À toi de jouer.",
                      ja: "{COUNT}語、ちゃんと並べておいた。次はそっちの番。",
                      ko: "단어 {COUNT}개도 정리해 뒀어. 이제 네 차례야.",
                      ar: "وحتى رتّبت لك {COUNT} {WORDS}. دورك الآن.",
                      it: "E ti ho pure messo in ordine {COUNT} {WORDS}. Tocca a te.",
                      zhHans: "还帮你整理好了{COUNT}个词。轮到你了。",
                      zhHant: "還幫你整理好了{COUNT}個詞。輪到你了。",
                      pt: "E até te arrumei {COUNT} {WORDS}. A tua vez.")
                ),
            ]
        case .day:
            return [
                (
                    L("Lunch break?",
                      ru: "Обеденный перерыв?",
                      de: "Mittagspause?",
                      es: "¿Hora de comer?",
                      fr: "Pause déj\u{00A0}?",
                      ja: "お昼休み？",
                      ko: "점심시간이야?",
                      ar: "استراحة الغداء؟",
                      it: "Pausa pranzo?",
                      zhHans: "午休了吗？",
                      zhHant: "午休了嗎？",
                      pt: "Hora de almoço?"),
                    L("While your food heats up: {COUNT} {WORDS} to review.",
                      ru: "Пока греется еда — {COUNT} {WORDS} на повторение.",
                      de: "Während das Essen warm wird: {COUNT} {WORDS} zum Wiederholen.",
                      es: "Mientras se calienta la comida: {COUNT} {WORDS} para repasar.",
                      fr: "Le temps que ça chauffe\u{00A0}: {COUNT} {WORDS} à réviser.",
                      ja: "ごはんを温めてる間に、{COUNT}語だけ復習しよう。",
                      ko: "밥 데우는 동안 {COUNT}개만 복습하자.",
                      ar: "إلى أن يسخن الطعام: {COUNT} {WORDS} للمراجعة.",
                      it: "Mentre si scalda il pranzo: {COUNT} {WORDS} da ripassare.",
                      zhHans: "热饭的工夫，复习{COUNT}个词吧。",
                      zhHant: "熱飯的時間，複習{COUNT}個詞吧。",
                      pt: "Enquanto a comida aquece: {COUNT} {WORDS} para rever.")
                ),
                (
                    L("Knock knock, it's Droword",
                      ru: "Тук-тук, это Droword",
                      de: "Klopf, klopf, hier ist Droword",
                      es: "Toc, toc, soy Droword",
                      fr: "Toc toc, c'est Droword",
                      ja: "トントン、Drowordだよ",
                      ko: "똑똑, Droword야",
                      ar: "طق طق، أنا Droword",
                      it: "Toc toc, sono Droword",
                      zhHans: "咚咚，我是 Droword",
                      zhHant: "叩叩，我是 Droword",
                      pt: "Toc, toc, é o Droword"),
                    L("Brought you {COUNT} {WORDS} to review. Fresh from the garden 🥕",
                      ru: "Принёс {COUNT} {WORDS} на повторение. Прямо с грядки 🥕",
                      de: "Ich bring dir {COUNT} {WORDS} zum Wiederholen. Frisch vom Beet 🥕",
                      es: "Te traigo {COUNT} {WORDS} para repasar. Directo del huerto 🥕",
                      fr: "Je t'apporte {COUNT} {WORDS} à réviser. Tout droit du potager 🥕",
                      ja: "復習用に{COUNT}語持ってきた。畑からとれたて 🥕",
                      ko: "복습할 단어 {COUNT}개 가져왔어. 밭에서 바로 딴 거야 🥕",
                      ar: "جلبت لك {COUNT} {WORDS} للمراجعة، طازجة من الحديقة 🥕",
                      it: "Ti porto {COUNT} {WORDS} da ripassare. Direttamente dall'orto 🥕",
                      zhHans: "给你带来{COUNT}个词复习，刚从菜园摘的 🥕",
                      zhHant: "幫你帶來{COUNT}個詞複習，剛從菜園摘的 🥕",
                      pt: "Trago-te {COUNT} {WORDS} para rever. Direto da horta 🥕")
                ),
                (
                    L("Tiny break",
                      ru: "Маленькая пауза",
                      de: "Kleine Pause",
                      es: "Pausa mini",
                      fr: "Petite pause",
                      ja: "ちょっと休憩",
                      ko: "잠깐 쉬어 가자",
                      ar: "استراحة قصيرة",
                      it: "Pausetta",
                      zhHans: "小憩一下",
                      zhHant: "小歇一下",
                      pt: "Pausa pequenina"),
                    L("Just enough time between tasks to review {COUNT} {WORDS}.",
                      ru: "Между делами как раз успеешь повторить {COUNT} {WORDS}.",
                      de: "Zwischen zwei Aufgaben ist genau Zeit für {COUNT} {WORDS}.",
                      es: "Entre una cosa y otra te da tiempo a repasar {COUNT} {WORDS}.",
                      fr: "Entre deux trucs, t'as le temps de réviser {COUNT} {WORDS}.",
                      ja: "用事の合間に、{COUNT}語ならサクッと復習できるよ。",
                      ko: "일하는 틈틈이 {COUNT}개 복습하기 딱 좋아.",
                      ar: "بين مهمة وأخرى، لديك وقت لمراجعة {COUNT} {WORDS}.",
                      it: "Tra una cosa e l'altra ci stanno {COUNT} {WORDS} da ripassare.",
                      zhHans: "忙里偷闲，刚好能复习{COUNT}个词。",
                      zhHant: "忙裡偷閒，剛好能複習{COUNT}個詞。",
                      pt: "Entre uma coisa e outra, dá para rever {COUNT} {WORDS}.")
                ),
            ]
        case .evening:
            return [
                (
                    L("Evening tea?",
                      ru: "Вечерний чай?",
                      de: "Abendtee?",
                      es: "¿Un té por la noche?",
                      fr: "Une tisane ce soir\u{00A0}?",
                      ja: "夜のお茶タイム？",
                      ko: "저녁에 차 한잔?",
                      ar: "شاي المساء؟",
                      it: "Una tisana stasera?",
                      zhHans: "晚上来杯茶？",
                      zhHant: "晚上來杯茶？",
                      pt: "Um chá ao fim do dia?"),
                    L("And with it, {COUNT} {WORDS} to review. No rush.",
                      ru: "А к нему {COUNT} {WORDS} на повторение. Без спешки.",
                      de: "Und dazu {COUNT} {WORDS} zum Wiederholen. Ganz ohne Eile.",
                      es: "Y para acompañar, {COUNT} {WORDS} para repasar. Sin prisa.",
                      fr: "Avec {COUNT} {WORDS} à réviser. Sans se presser.",
                      ja: "おともに{COUNT}語の復習をどうぞ。急がなくていいよ。",
                      ko: "곁들여서 {COUNT}개 복습 어때. 천천히 해.",
                      ar: "ومعه {COUNT} {WORDS} للمراجعة. بلا عجلة.",
                      it: "E per accompagnarla, {COUNT} {WORDS} da ripassare. Con calma.",
                      zhHans: "配上{COUNT}个词复习，不着急。",
                      zhHant: "配上{COUNT}個詞複習，不急。",
                      pt: "E para acompanhar, {COUNT} {WORDS} para rever. Sem pressa.")
                ),
                (
                    L("So, how was your day?",
                      ru: "Ну что, как день?",
                      de: "Na, wie war dein Tag?",
                      es: "¿Qué tal tu día?",
                      fr: "Alors, ta journée\u{00A0}?",
                      ja: "今日はどうだった？",
                      ko: "오늘 하루 어땠어?",
                      ar: "كيف كان يومك؟",
                      it: "Allora, com'è andata oggi?",
                      zhHans: "今天过得怎么样？",
                      zhHant: "今天過得怎麼樣？",
                      pt: "Então, como foi o dia?"),
                    L("Mine was great: I picked {COUNT} {WORDS} for you to review.",
                      ru: "У меня отлично: собрал тебе {COUNT} {WORDS} на повторение.",
                      de: "Meiner war super: Ich hab dir {COUNT} {WORDS} zum Wiederholen rausgesucht.",
                      es: "El mío, genial: te elegí {COUNT} {WORDS} para repasar.",
                      fr: "La mienne était top\u{00A0}: je t'ai choisi {COUNT} {WORDS} à réviser.",
                      ja: "こっちは最高。復習用に{COUNT}語選んでおいたよ。",
                      ko: "난 최고였어. 복습할 단어 {COUNT}개 골라 뒀거든.",
                      ar: "يومي رائع: اخترت لك {COUNT} {WORDS} للمراجعة.",
                      it: "La mia benissimo: ti ho scelto {COUNT} {WORDS} da ripassare.",
                      zhHans: "我挺好的：给你挑了{COUNT}个词复习。",
                      zhHant: "我很好：幫你挑了{COUNT}個詞複習。",
                      pt: "O meu foi ótimo: escolhi {COUNT} {WORDS} para reveres.")
                ),
                (
                    L("While you're on the couch",
                      ru: "Пока ты на диване",
                      de: "Während du auf dem Sofa liegst",
                      es: "Ya que estás en el sofá",
                      fr: "Pendant que t'es sur le canapé",
                      ja: "ソファでくつろぎ中？",
                      ko: "소파에 누워 있다면",
                      ar: "وأنت على الأريكة",
                      it: "Già che sei sul divano",
                      zhHans: "趁你窝在沙发上",
                      zhHant: "趁你窩在沙發上",
                      pt: "Já que estás no sofá"),
                    L("{COUNT} {WORDS}, then your show with a clear conscience.",
                      ru: "{COUNT} {WORDS} — и сериал с чистой совестью.",
                      de: "{COUNT} {WORDS}, dann Serie mit gutem Gewissen.",
                      es: "{COUNT} {WORDS} y luego tu serie con la conciencia tranquila.",
                      fr: "{COUNT} {WORDS}, puis ta série la conscience tranquille.",
                      ja: "{COUNT}語だけ復習したら、心置きなくドラマへどうぞ。",
                      ko: "{COUNT}개만 하고 마음 편히 드라마 보자.",
                      ar: "{COUNT} {WORDS}، ثم مسلسلك بضمير مرتاح.",
                      it: "{COUNT} {WORDS}, poi la serie con la coscienza pulita.",
                      zhHans: "复习{COUNT}个词，然后安心追剧。",
                      zhHant: "複習{COUNT}個詞，然後安心追劇。",
                      pt: "{COUNT} {WORDS} e depois a série de consciência tranquila.")
                ),
            ]
        case .night:
            return [
                (
                    L("Before bed",
                      ru: "Перед сном",
                      de: "Vor dem Schlafen",
                      es: "Antes de dormir",
                      fr: "Avant de dormir",
                      ja: "寝る前に",
                      ko: "자기 전에",
                      ar: "قبل النوم",
                      it: "Prima di dormire",
                      zhHans: "睡前时间",
                      zhHant: "睡前時間",
                      pt: "Antes de dormir"),
                    L("What you review before bed sticks better. {COUNT} {WORDS}, then sleep.",
                      ru: "Что повторил перед сном, запоминается лучше. {COUNT} {WORDS} — и спать.",
                      de: "Was du vor dem Schlafen wiederholst, bleibt besser hängen. {COUNT} {WORDS}, dann ab ins Bett.",
                      es: "Lo que repasas antes de dormir se queda mejor. {COUNT} {WORDS} y a la cama.",
                      fr: "Ce qu'on révise avant de dormir reste mieux. {COUNT} {WORDS}, puis dodo.",
                      ja: "寝る前の復習は記憶に残りやすいんだ。{COUNT}語やったらおやすみ。",
                      ko: "자기 전에 복습한 건 더 잘 남아. {COUNT}개 하고 자자.",
                      ar: "ما تراجعه قبل النوم يبقى في الذاكرة أكثر. {COUNT} {WORDS} ثم إلى النوم.",
                      it: "Quello che ripassi prima di dormire resta meglio. {COUNT} {WORDS} e poi a nanna.",
                      zhHans: "睡前复习记得更牢。{COUNT}个词，然后睡觉。",
                      zhHant: "睡前複習記得更牢。{COUNT}個詞，然後睡覺。",
                      pt: "O que revês antes de dormir fica melhor. {COUNT} {WORDS} e cama.")
                ),
                (
                    L("Can't sleep?",
                      ru: "Не спится?",
                      de: "Kannst nicht schlafen?",
                      es: "¿No puedes dormir?",
                      fr: "Pas sommeil\u{00A0}?",
                      ja: "眠れないの？",
                      ko: "잠이 안 와?",
                      ar: "لا تستطيع النوم؟",
                      it: "Non riesci a dormire?",
                      zhHans: "睡不着？",
                      zhHant: "睡不著？",
                      pt: "Sem sono?"),
                    L("Me neither. Let's review {COUNT} {WORDS}, might help.",
                      ru: "Мне тоже. Давай повторим {COUNT} {WORDS}, вдруг поможет.",
                      de: "Ich auch nicht. Lass uns {COUNT} {WORDS} wiederholen, vielleicht hilft's.",
                      es: "Yo tampoco. Repasemos {COUNT} {WORDS}, a lo mejor ayuda.",
                      fr: "Moi non plus. On révise {COUNT} {WORDS}, ça aidera peut-être.",
                      ja: "こっちもだよ。{COUNT}語復習しよう、眠くなるかも。",
                      ko: "나도. 단어 {COUNT}개 복습하자, 도움이 될지도.",
                      ar: "ولا أنا. لنراجع {COUNT} {WORDS}، ربما يساعد.",
                      it: "Nemmeno io. Ripassiamo {COUNT} {WORDS}, magari aiuta.",
                      zhHans: "我也是。一起复习{COUNT}个词吧，说不定有用。",
                      zhHant: "我也是。一起複習{COUNT}個詞吧，說不定有用。",
                      pt: "Eu também. Vamos rever {COUNT} {WORDS}, pode ser que ajude.")
                ),
                (
                    L("Last thing today",
                      ru: "Последнее на сегодня",
                      de: "Das Letzte für heute",
                      es: "Lo último por hoy",
                      fr: "Dernier truc pour aujourd'hui",
                      ja: "今日のラスト",
                      ko: "오늘의 마지막",
                      ar: "آخر شيء اليوم",
                      it: "Ultima cosa per oggi",
                      zhHans: "今天最后一件事",
                      zhHant: "今天最後一件事",
                      pt: "Última coisa de hoje"),
                    L("{COUNT} {WORDS}, I promise, then good night.",
                      ru: "{COUNT} {WORDS} — обещаю, и спокойной ночи.",
                      de: "{COUNT} {WORDS}, versprochen, dann gute Nacht.",
                      es: "{COUNT} {WORDS}, te lo prometo, y buenas noches.",
                      fr: "{COUNT} {WORDS}, promis, et bonne nuit.",
                      ja: "{COUNT}語だけ。約束する、そしたらおやすみ。",
                      ko: "{COUNT}개만. 약속해, 그다음엔 잘 자.",
                      ar: "{COUNT} {WORDS}، أعدك، ثم تصبح على خير.",
                      it: "{COUNT} {WORDS}, promesso, e poi buonanotte.",
                      zhHans: "就{COUNT}个词，我保证，然后晚安。",
                      zhHant: "就{COUNT}個詞，我保證，然後晚安。",
                      pt: "{COUNT} {WORDS}, prometo, e boa noite.")
                ),
            ]
        }
    }

    private static func freePair(_ part: DayPart) -> Pair {
        switch part {
        case .morning:
            return (
                L("Good morning ☕️",
                  ru: "Доброе утро ☕️",
                  de: "Guten Morgen ☕️",
                  es: "Buenos días ☕️",
                  fr: "Bonjour ☕️",
                  ja: "おはよう ☕️",
                  ko: "좋은 아침 ☕️",
                  ar: "صباح الخير ☕️",
                  it: "Buongiorno ☕️",
                  zhHans: "早上好 ☕️",
                  zhHant: "早安 ☕️",
                  pt: "Bom dia ☕️"),
                L("Nothing to review today. One new word with your coffee?",
                  ru: "Повторять сегодня нечего. Может, одно новое слово к кофе?",
                  de: "Heute gibt's nichts zu wiederholen. Ein neues Wort zum Kaffee?",
                  es: "Hoy no hay nada que repasar. ¿Una palabra nueva con el café?",
                  fr: "Rien à réviser aujourd'hui. Un nouveau mot avec ton café\u{00A0}?",
                  ja: "今日は復習なし。コーヒーのおともに新しい単語をひとつどう？",
                  ko: "오늘은 복습할 게 없어. 커피랑 새 단어 하나 어때?",
                  ar: "لا شيء للمراجعة اليوم. ما رأيك بكلمة جديدة مع القهوة؟",
                  it: "Oggi niente da ripassare. Una parola nuova col caffè?",
                  zhHans: "今天没有要复习的。配咖啡学个新词？",
                  zhHant: "今天沒有要複習的。配咖啡學個新詞？",
                  pt: "Hoje não há nada para rever. Uma palavra nova com o café?")
            )
        case .day:
            return (
                L("I'm a little bored",
                  ru: "Мне скучновато",
                  de: "Mir ist ein bisschen langweilig",
                  es: "Me aburro un poquito",
                  fr: "Je m'ennuie un peu",
                  ja: "ちょっとヒマ",
                  ko: "나 좀 심심해",
                  ar: "أشعر ببعض الملل",
                  it: "Mi annoio un pochino",
                  zhHans: "我有点无聊",
                  zhHant: "我有點無聊",
                  pt: "Estou meio aborrecido"),
                L("Everything's reviewed. Toss me a new word?",
                  ru: "Всё повторено. Подкинешь новое слово?",
                  de: "Alles wiederholt. Wirfst du mir ein neues Wort rüber?",
                  es: "Todo repasado. ¿Me pasas una palabra nueva?",
                  fr: "Tout est révisé. Tu me files un nouveau mot\u{00A0}?",
                  ja: "復習は全部おわり。新しい単語、ひとつちょうだい？",
                  ko: "복습은 다 끝났어. 새 단어 하나 던져 줄래?",
                  ar: "كل شيء تمت مراجعته. هل تعطيني كلمة جديدة؟",
                  it: "Tutto ripassato. Mi passi una parola nuova?",
                  zhHans: "都复习完了。给我扔个新词？",
                  zhHant: "都複習完了。丟個新詞給我？",
                  pt: "Está tudo revisto. Dás-me uma palavra nova?")
            )
        case .evening:
            return (
                L("Free evening",
                  ru: "Свободный вечер",
                  de: "Freier Abend",
                  es: "Noche libre",
                  fr: "Soirée libre",
                  ja: "フリーな夜",
                  ko: "한가한 저녁",
                  ar: "مساء فارغ",
                  it: "Serata libera",
                  zhHans: "空闲的晚上",
                  zhHant: "空閒的晚上",
                  pt: "Noite livre"),
                L("No reviews — perfect time to add a couple of words.",
                  ru: "Повторений нет — самое время добавить пару слов.",
                  de: "Keine Wiederholungen – perfekt, um ein paar Wörter hinzuzufügen.",
                  es: "Nada que repasar: momento ideal para añadir un par de palabras.",
                  fr: "Rien à réviser, parfait pour ajouter quelques mots.",
                  ja: "復習はなし。単語をいくつか足すのにぴったり。",
                  ko: "복습할 게 없어. 단어 몇 개 추가하기 딱 좋아.",
                  ar: "لا مراجعات، وقت مثالي لإضافة كلمتين.",
                  it: "Niente da ripassare: momento perfetto per aggiungere un paio di parole.",
                  zhHans: "没有要复习的，正好加几个新词。",
                  zhHant: "沒有要複習的，正好加幾個新詞。",
                  pt: "Sem revisões: altura ideal para juntar um par de palavras.")
            )
        case .night:
            return (
                L("Quiet night",
                  ru: "Тихая ночь",
                  de: "Ruhige Nacht",
                  es: "Noche tranquila",
                  fr: "Nuit calme",
                  ja: "静かな夜",
                  ko: "조용한 밤",
                  ar: "ليلة هادئة",
                  it: "Notte tranquilla",
                  zhHans: "安静的夜晚",
                  zhHant: "安靜的夜晚",
                  pt: "Noite calma"),
                L("All reviewed, your words are asleep. One new one for tomorrow?",
                  ru: "Всё повторено, слова спят. Одно новое на завтра?",
                  de: "Alles wiederholt, deine Wörter schlafen. Ein neues für morgen?",
                  es: "Todo repasado, tus palabras duermen. ¿Una nueva para mañana?",
                  fr: "Tout est révisé, tes mots dorment. Un nouveau pour demain\u{00A0}?",
                  ja: "復習は全部おわり、単語たちはおやすみ中。明日用に新しいのをひとつ？",
                  ko: "복습 끝, 단어들은 자는 중이야. 내일을 위해 새 단어 하나?",
                  ar: "كل شيء تمت مراجعته، وكلماتك نائمة. كلمة جديدة للغد؟",
                  it: "Tutto ripassato, le tue parole dormono. Una nuova per domani?",
                  zhHans: "都复习完了，单词们睡着了。给明天加一个新词？",
                  zhHant: "都複習完了，單字們睡著了。幫明天加一個新詞？",
                  pt: "Tudo revisto, as tuas palavras dormem. Uma nova para amanhã?")
            )
        }
    }

    private static var wordPairs: [Pair] {
        [
            (
                L("Found “{WORD}” on your shelf",
                  ru: "Нашёл у тебя «{WORD}»",
                  de: "Hab „{WORD}“ bei dir gefunden",
                  es: "Encontré «{WORD}» en tu diccionario",
                  fr: "J'ai trouvé «\u{00A0}{WORD}\u{00A0}» chez toi",
                  ja: "「{WORD}」を見つけたよ",
                  ko: "‘{WORD}’ 찾았어",
                  ar: "وجدت «{WORD}» عندك",
                  it: "Ho trovato «{WORD}» da te",
                  zhHans: "在你的词库里发现了“{WORD}”",
                  zhHant: "在你的詞庫裡發現了「{WORD}」",
                  pt: "Encontrei «{WORD}» no teu dicionário"),
                L("Great word. Remember what it means?",
                  ru: "Классное слово. Помнишь, что оно значит?",
                  de: "Schönes Wort. Weißt du noch, was es heißt?",
                  es: "Qué buena palabra. ¿Recuerdas qué significa?",
                  fr: "Super mot. Tu te souviens de ce qu'il veut dire\u{00A0}?",
                  ja: "いい単語だね。意味、覚えてる？",
                  ko: "좋은 단어야. 무슨 뜻인지 기억나?",
                  ar: "كلمة رائعة. هل تتذكر معناها؟",
                  it: "Bella parola. Ti ricordi cosa vuol dire?",
                  zhHans: "好词。还记得它是什么意思吗？",
                  zhHant: "好詞。還記得它是什麼意思嗎？",
                  pt: "Que boa palavra. Lembras-te do que significa?")
            ),
            (
                L("Word of the day: {WORD}",
                  ru: "Слово дня: {WORD}",
                  de: "Wort des Tages: {WORD}",
                  es: "Palabra del día: {WORD}",
                  fr: "Mot du jour\u{00A0}: {WORD}",
                  ja: "今日の単語：{WORD}",
                  ko: "오늘의 단어: {WORD}",
                  ar: "كلمة اليوم: {WORD}",
                  it: "Parola del giorno: {WORD}",
                  zhHans: "今日单词：{WORD}",
                  zhHant: "今日單字：{WORD}",
                  pt: "Palavra do dia: {WORD}"),
                L("Picked it myself. No reason, I just like it.",
                  ru: "Выбрал сам. Без причины, просто нравится.",
                  de: "Hab ich selbst ausgesucht. Ohne Grund, ich mag es einfach.",
                  es: "La elegí yo. Sin motivo, simplemente me gusta.",
                  fr: "Choisi par moi. Sans raison, je l'aime bien, c'est tout.",
                  ja: "自分で選んだよ。理由はない、ただ好きなだけ。",
                  ko: "내가 골랐어. 이유는 없어, 그냥 좋아서.",
                  ar: "اخترتها بنفسي. بلا سبب، فقط أحبها.",
                  it: "L'ho scelta io. Senza motivo, mi piace e basta.",
                  zhHans: "我亲自挑的。没什么理由，就是喜欢。",
                  zhHant: "我親自挑的。沒什麼理由，就是喜歡。",
                  pt: "Fui eu que escolhi. Sem razão, só gosto dela.")
            ),
            (
                L("{WORD} says hi",
                  ru: "{WORD} передаёт привет",
                  de: "{WORD} lässt grüßen",
                  es: "{WORD} te manda saludos",
                  fr: "{WORD} te passe le bonjour",
                  ja: "{WORD}がよろしくって",
                  ko: "{WORD}에게서 안부가 왔어",
                  ar: "سلام من {WORD}",
                  it: "{WORD} ti saluta",
                  zhHans: "{WORD}向你问好",
                  zhHant: "{WORD}向你問好",
                  pt: "{WORD} manda cumprimentos"),
                L("Says it's been a while. Drop by?",
                  ru: "Говорит, вы давно не виделись. Заглянешь?",
                  de: "Sagt, ihr habt euch lange nicht gesehen. Schaust du vorbei?",
                  es: "Dice que hace tiempo que no se ven. ¿Te pasas?",
                  fr: "Il dit que ça fait longtemps. Tu passes\u{00A0}?",
                  ja: "しばらく会ってないって言ってるよ。のぞいてみる？",
                  ko: "한동안 못 봤대. 잠깐 들를래?",
                  ar: "تقول إنكما لم تلتقيا منذ مدة. هل تمرّ؟",
                  it: "Dice che è da un po' che non vi vedete. Passi a fare un saluto?",
                  zhHans: "它说你们好久没见了。来看看？",
                  zhHant: "它說你們好久沒見了。來看看？",
                  pt: "Diz que já não se veem há algum tempo. Passas por cá?")
            ),
        ]
    }

    private static var quizPairs: [Pair] {
        [
            (
                L("How do you say “{MEANING}”?",
                  ru: "Как будет «{MEANING}»?",
                  de: "Wie sagt man „{MEANING}“?",
                  es: "¿Cómo se dice «{MEANING}»?",
                  fr: "Comment on dit «\u{00A0}{MEANING}\u{00A0}»\u{00A0}?",
                  ja: "「{MEANING}」って何て言う？",
                  ko: "‘{MEANING}’ 어떻게 말하지?",
                  ar: "كيف تقول «{MEANING}»؟",
                  it: "Come si dice «{MEANING}»?",
                  zhHans: "“{MEANING}”怎么说？",
                  zhHant: "「{MEANING}」怎麼說？",
                  pt: "Como se diz «{MEANING}»?"),
                L("Think for a sec… answer inside 👀",
                  ru: "Подумай секунду… Ответ внутри 👀",
                  de: "Kurz nachdenken … Antwort in der App 👀",
                  es: "Piénsalo un segundo… La respuesta, dentro 👀",
                  fr: "Réfléchis une seconde… Réponse dans l'appli 👀",
                  ja: "ちょっと考えて…答えはアプリの中 👀",
                  ko: "잠깐 생각해 봐… 정답은 앱 안에 👀",
                  ar: "فكّر لحظة… الجواب في الداخل 👀",
                  it: "Pensaci un attimo… La risposta è dentro 👀",
                  zhHans: "想一秒……答案在里面 👀",
                  zhHant: "想一秒……答案在裡面 👀",
                  pt: "Pensa um segundo… A resposta está lá dentro 👀")
            ),
            (
                L("Quick question",
                  ru: "Быстрый вопрос",
                  de: "Kurze Frage",
                  es: "Pregunta rápida",
                  fr: "Petite question",
                  ja: "ちょっと質問",
                  ko: "짧은 질문",
                  ar: "سؤال سريع",
                  it: "Domanda veloce",
                  zhHans: "快问一下",
                  zhHant: "快問一下",
                  pt: "Pergunta rápida"),
                L("How do you say “{MEANING}”? Check yourself, the answer's inside.",
                  ru: "Как сказать «{MEANING}»? Проверь себя — ответ внутри.",
                  de: "Wie sagt man „{MEANING}“? Teste dich, die Antwort wartet in der App.",
                  es: "¿Cómo se dice «{MEANING}»? Ponte a prueba, la respuesta está dentro.",
                  fr: "Comment on dit «\u{00A0}{MEANING}\u{00A0}»\u{00A0}? Teste-toi, la réponse est dans l'appli.",
                  ja: "「{MEANING}」は何て言う？答えはアプリでチェック。",
                  ko: "‘{MEANING}’ 어떻게 말할까? 정답은 앱에서 확인해.",
                  ar: "كيف تقول «{MEANING}»؟ اختبر نفسك، الجواب في الداخل.",
                  it: "Come si dice «{MEANING}»? Mettiti alla prova, la risposta è dentro.",
                  zhHans: "“{MEANING}”怎么说？考考自己，答案在里面。",
                  zhHant: "「{MEANING}」怎麼說？考考自己，答案在裡面。",
                  pt: "Como se diz «{MEANING}»? Testa-te, a resposta está lá dentro.")
            ),
            (
                L("A riddle from Droword",
                  ru: "Загадка от Droword",
                  de: "Ein Rätsel von Droword",
                  es: "Un acertijo de Droword",
                  fr: "Une devinette de Droword",
                  ja: "Drowordからのなぞなぞ",
                  ko: "Droword의 수수께끼",
                  ar: "لغز من Droword",
                  it: "Un indovinello di Droword",
                  zhHans: "Droword 出个谜",
                  zhHant: "Droword 出個謎",
                  pt: "Uma adivinha do Droword"),
                L("“{MEANING}”: remember how to say it?",
                  ru: "«{MEANING}» — помнишь, как это будет?",
                  de: "„{MEANING}“ – weißt du noch, wie man das sagt?",
                  es: "«{MEANING}»: ¿recuerdas cómo se dice?",
                  fr: "«\u{00A0}{MEANING}\u{00A0}»\u{00A0}: tu te souviens comment on dit\u{00A0}?",
                  ja: "「{MEANING}」、何て言うか覚えてる？",
                  ko: "‘{MEANING}’, 어떻게 말하는지 기억나?",
                  ar: "«{MEANING}»: هل تتذكر كيف تقولها؟",
                  it: "«{MEANING}»: ti ricordi come si dice?",
                  zhHans: "“{MEANING}”，还记得怎么说吗？",
                  zhHant: "「{MEANING}」，還記得怎麼說嗎？",
                  pt: "«{MEANING}»: lembras-te de como se diz?")
            ),
        ]
    }

    static func reviewDue(count: Int, word: String?, index: Int) -> Message {
        let titles: [Table] = [
            L("Words are ripe 🍏",
              ru: "Слова созрели 🍏",
              de: "Die Wörter sind reif 🍏",
              es: "Las palabras están maduras 🍏",
              fr: "Les mots sont mûrs 🍏",
              ja: "単語が食べごろ 🍏",
              ko: "단어가 잘 익었어 🍏",
              ar: "الكلمات نضجت 🍏",
              it: "Le parole sono mature 🍏",
              zhHans: "单词熟啦 🍏",
              zhHant: "單字熟囉 🍏",
              pt: "As palavras estão maduras 🍏"),
            L("Word delivery 📦",
              ru: "Доставка слов 📦",
              de: "Wortlieferung 📦",
              es: "Entrega de palabras 📦",
              fr: "Livraison de mots 📦",
              ja: "単語のお届けです 📦",
              ko: "단어 배달 왔어요 📦",
              ar: "توصيل كلمات 📦",
              it: "Consegna di parole 📦",
              zhHans: "单词快递到 📦",
              zhHant: "單字快遞到 📦",
              pt: "Entrega de palavras 📦"),
            L("I've got everything ready",
              ru: "Я всё подготовил",
              de: "Ich hab alles vorbereitet",
              es: "Ya lo tengo todo listo",
              fr: "J'ai tout préparé",
              ja: "準備はできてるよ",
              ko: "다 준비해 뒀어",
              ar: "جهّزت كل شيء",
              it: "Ho preparato tutto",
              zhHans: "我都准备好了",
              zhHant: "我都準備好了",
              pt: "Já tenho tudo pronto"),
            L("Perfect time to review",
              ru: "Самое время повторить",
              de: "Perfekter Moment zum Wiederholen",
              es: "Momento perfecto para repasar",
              fr: "Le moment idéal pour réviser",
              ja: "復習にちょうどいいタイミング",
              ko: "복습하기 딱 좋은 때",
              ar: "الوقت المثالي للمراجعة",
              it: "Momento perfetto per ripassare",
              zhHans: "正是复习的好时候",
              zhHant: "正是複習的好時候",
              pt: "Altura perfeita para rever"),
            L("Five minutes for your brain",
              ru: "Пять минут для мозга",
              de: "Fünf Minuten für dein Gehirn",
              es: "Cinco minutos para tu cerebro",
              fr: "Cinq minutes pour ton cerveau",
              ja: "脳に5分だけちょうだい",
              ko: "뇌를 위한 5분",
              ar: "خمس دقائق لعقلك",
              it: "Cinque minuti per il cervello",
              zhHans: "给大脑五分钟",
              zhHant: "給大腦五分鐘",
              pt: "Cinco minutos para o cérebro"),
            L("Review time is here",
              ru: "Повторение подъехало",
              de: "Wiederholung ist da",
              es: "Llegó la hora de repasar",
              fr: "C'est l'heure de réviser",
              ja: "復習の時間がきたよ",
              ko: "복습 시간이 왔어",
              ar: "حان وقت المراجعة",
              it: "È arrivata l'ora del ripasso",
              zhHans: "复习时间到",
              zhHant: "複習時間到",
              pt: "Chegou a hora de rever"),
        ]
        let title = t(titles[(dayIndex + index) % titles.count])

        guard let word, !word.isEmpty else {
            return Message(title: title, body: fill(t(L(
                "{COUNT} {WORDS} to review. It's quick.",
                ru: "{COUNT} {WORDS} на повторение. Это быстро.",
                de: "{COUNT} {WORDS} zum Wiederholen. Geht schnell.",
                es: "{COUNT} {WORDS} para repasar. Es rapidito.",
                fr: "{COUNT} {WORDS} à réviser. Ça va vite.",
                ja: "復習する単語が{COUNT}語。すぐ終わるよ。",
                ko: "복습할 단어 {COUNT}개. 금방 끝나.",
                ar: "{COUNT} {WORDS} للمراجعة. الأمر سريع.",
                it: "{COUNT} {WORDS} da ripassare. Si fa in fretta.",
                zhHans: "{COUNT}个词要复习。很快的。",
                zhHant: "{COUNT}個詞要複習。很快的。",
                pt: "{COUNT} {WORDS} para rever. É rapidinho."
            )), count: count))
        }

        if count <= 1 {
            return Message(title: title, body: fill(t(L(
                "Time to review “{WORD}”. One word, one minute.",
                ru: "Пора повторить «{WORD}». Одно слово — одна минута.",
                de: "Zeit, „{WORD}“ zu wiederholen. Ein Wort, eine Minute.",
                es: "Toca repasar «{WORD}». Una palabra, un minuto.",
                fr: "C'est l'heure de réviser «\u{00A0}{WORD}\u{00A0}». Un mot, une minute.",
                ja: "「{WORD}」を復習しよう。1語なら1分。",
                ko: "‘{WORD}’ 복습할 시간이야. 한 단어, 1분.",
                ar: "حان وقت مراجعة «{WORD}». كلمة واحدة، دقيقة واحدة.",
                it: "Tocca ripassare «{WORD}». Una parola, un minuto.",
                zhHans: "该复习“{WORD}”了。一个词，一分钟。",
                zhHant: "該複習「{WORD}」了。一個詞，一分鐘。",
                pt: "Está na hora de rever «{WORD}». Uma palavra, um minuto."
            )), word: word), word: word)
        }

        return Message(title: title, body: fill(t(L(
            "Time to review “{WORD}” and {OTHERS} more. It's quick.",
            ru: "Пора повторить «{WORD}» и ещё {OTHERS} {OTHERWORDS}. Это быстро.",
            de: "Zeit für „{WORD}“ und noch {OTHERS} {OTHERWORDS}. Geht schnell.",
            es: "Toca repasar «{WORD}» y {OTHERS} más. Es rapidito.",
            fr: "C'est l'heure de réviser «\u{00A0}{WORD}\u{00A0}» et encore {OTHERS} {OTHERWORDS}. Ça va vite.",
            ja: "「{WORD}」とあと{OTHERS}語を復習しよう。すぐ終わるよ。",
            ko: "‘{WORD}’ 외에 {OTHERS}개 더 복습하자. 금방 끝나.",
            ar: "حان وقت مراجعة «{WORD}» و{OTHERS} {OTHERWORDS} أخرى. الأمر سريع.",
            it: "Tocca ripassare «{WORD}» e ancora {OTHERS} {OTHERWORDS}. Si fa in fretta.",
            zhHans: "该复习“{WORD}”和另外{OTHERS}个词了。很快的。",
            zhHant: "該複習「{WORD}」和另外{OTHERS}個詞了。很快的。",
            pt: "Está na hora de rever «{WORD}» e mais {OTHERS}. É rapidinho."
        )), word: word, others: count - 1), word: word)
    }

    static func inactivity(atIndex index: Int, totalWords: Int, word: String?) -> Message {
        switch index {
        case 0:
            let title = t(L("I tidied up",
                            ru: "Я тут прибрался",
                            de: "Ich hab aufgeräumt",
                            es: "He ordenado un poco",
                            fr: "J'ai fait un peu de rangement",
                            ja: "片付けておいたよ",
                            ko: "정리 좀 해 뒀어",
                            ar: "رتّبت المكان",
                            it: "Ho fatto un po' d'ordine",
                            zhHans: "我收拾了一下",
                            zhHant: "我收拾了一下",
                            pt: "Arrumei tudo"))
            if totalWords >= 5 {
                return Message(title: title, body: fill(t(L(
                    "All {TOTAL} {TOTALWORDS} are here, I counted. Twice.",
                    ru: "Все {TOTAL} {TOTALWORDS} на месте, я пересчитал. Дважды.",
                    de: "Alle {TOTAL} {TOTALWORDS} sind da, ich hab gezählt. Zweimal.",
                    es: "Tus {TOTAL} {TOTALWORDS} siguen aquí, las conté. Dos veces.",
                    fr: "Tes {TOTAL} {TOTALWORDS} sont là, j'ai compté. Deux fois.",
                    ja: "{TOTAL}語ぜんぶそろってる。数えたよ、2回。",
                    ko: "단어 {TOTAL}개 전부 그대로야. 세어 봤어, 두 번.",
                    ar: "كل كلماتك الـ{TOTAL} في مكانها، عددتها. مرتين.",
                    it: "Le tue {TOTAL} {TOTALWORDS} sono tutte qui, le ho contate. Due volte.",
                    zhHans: "{TOTAL}个词都在，我数过了。数了两遍。",
                    zhHant: "{TOTAL}個詞都在，我數過了。數了兩遍。",
                    pt: "As tuas {TOTAL} {TOTALWORDS} estão todas aqui, contei. Duas vezes."
                )), total: totalWords))
            }
            return Message(title: title, body: t(L(
                "Your words are all here, I checked. Twice.",
                ru: "Твои слова на месте, я проверил. Дважды.",
                de: "Deine Wörter sind alle da, ich hab nachgesehen. Zweimal.",
                es: "Tus palabras siguen aquí, lo comprobé. Dos veces.",
                fr: "Tes mots sont tous là, j'ai vérifié. Deux fois.",
                ja: "単語はぜんぶ無事だよ。確認した、2回。",
                ko: "단어는 전부 그대로야. 확인했어, 두 번.",
                ar: "كلماتك كلها في مكانها، تأكدت. مرتين.",
                it: "Le tue parole sono tutte qui, ho controllato. Due volte.",
                zhHans: "你的单词都在，我检查过了。检查了两遍。",
                zhHant: "你的單字都在，我檢查過了。檢查了兩遍。",
                pt: "As tuas palavras estão todas aqui, confirmei. Duas vezes."
            )))
        case 1:
            let title = t(L("A week without you",
                            ru: "Неделя без тебя",
                            de: "Eine Woche ohne dich",
                            es: "Una semana sin ti",
                            fr: "Une semaine sans toi",
                            ja: "会えない1週間",
                            ko: "너 없는 일주일",
                            ar: "أسبوع من دونك",
                            it: "Una settimana senza di te",
                            zhHans: "没有你的一周",
                            zhHant: "沒有你的一週",
                            pt: "Uma semana sem ti"))
            if let word, !word.isEmpty {
                return Message(title: title, body: fill(t(L(
                    "I've started chatting with your words. “{WORD}” is good company, but I miss you.",
                    ru: "Я начал болтать со словами. «{WORD}» — хороший собеседник, но я скучаю.",
                    de: "Ich unterhalte mich jetzt mit deinen Wörtern. „{WORD}“ ist nett, aber ich vermisse dich.",
                    es: "Empecé a charlar con tus palabras. «{WORD}» es buena compañía, pero te echo de menos.",
                    fr: "Je me suis mis à discuter avec tes mots. «\u{00A0}{WORD}\u{00A0}» est de bonne compagnie, mais tu me manques.",
                    ja: "単語たちとおしゃべりを始めたよ。「{WORD}」はいい話し相手だけど、やっぱり会いたいな。",
                    ko: "네 단어들이랑 수다 떨기 시작했어. ‘{WORD}’도 좋은 친구지만, 네가 보고 싶어.",
                    ar: "بدأت أدردش مع كلماتك. «{WORD}» رفيقة لطيفة، لكني أشتاق إليك.",
                    it: "Ho iniziato a chiacchierare con le tue parole. «{WORD}» è di buona compagnia, ma mi manchi.",
                    zhHans: "我开始和你的单词聊天了。“{WORD}”是个好伙伴，但我还是想你。",
                    zhHant: "我開始和你的單字聊天了。「{WORD}」是個好夥伴，但我還是想你。",
                    pt: "Comecei a conversar com as tuas palavras. «{WORD}» é boa companhia, mas tenho saudades tuas."
                )), word: word), word: word)
            }
            return Message(title: title, body: t(L(
                "I've started chatting with your words. They're nice, but I miss you.",
                ru: "Я начал болтать со словами. Они милые, но я скучаю.",
                de: "Ich unterhalte mich jetzt mit deinen Wörtern. Sie sind nett, aber ich vermisse dich.",
                es: "Empecé a charlar con tus palabras. Son simpáticas, pero te echo de menos.",
                fr: "Je me suis mis à discuter avec tes mots. Ils sont sympas, mais tu me manques.",
                ja: "単語たちとおしゃべりを始めたよ。みんないい子だけど、やっぱり会いたいな。",
                ko: "네 단어들이랑 수다 떨기 시작했어. 다들 좋은데, 네가 보고 싶어.",
                ar: "بدأت أدردش مع كلماتك. إنها لطيفة، لكني أشتاق إليك.",
                it: "Ho iniziato a chiacchierare con le tue parole. Sono simpatiche, ma mi manchi.",
                zhHans: "我开始和你的单词聊天了。它们都很好，但我还是想你。",
                zhHant: "我開始和你的單字聊天了。它們都很好，但我還是想你。",
                pt: "Comecei a conversar com as tuas palavras. São simpáticas, mas tenho saudades tuas."
            )))
        case 2:
            return Message(
                title: t(L("No pressure",
                           ru: "Без давления",
                           de: "Ganz ohne Druck",
                           es: "Sin presión",
                           fr: "Aucune pression",
                           ja: "プレッシャーはなし",
                           ko: "부담 갖지 마",
                           ar: "بلا ضغط",
                           it: "Nessuna pressione",
                           zhHans: "没有压力",
                           zhHant: "沒有壓力",
                           pt: "Sem pressão")),
                body: t(L("One word, then back to your life. I'll wait.",
                          ru: "Одно слово — и можно обратно в жизнь. Я подожду.",
                          de: "Ein Wort, dann zurück in dein Leben. Ich warte.",
                          es: "Una palabra y vuelves a lo tuyo. Yo espero.",
                          fr: "Un mot, et tu retournes à ta vie. J'attends.",
                          ja: "1語だけやったら、いつもの毎日に戻っていいよ。待ってるね。",
                          ko: "한 단어만 하고 다시 일상으로. 기다릴게.",
                          ar: "كلمة واحدة، ثم عد إلى حياتك. سأنتظر.",
                          it: "Una parola e poi torni alla tua vita. Io aspetto.",
                          zhHans: "一个词就好，然后回到你的生活。我等你。",
                          zhHant: "一個詞就好，然後回到你的生活。我等你。",
                          pt: "Uma palavra e voltas à tua vida. Eu espero."))
            )
        default:
            return Message(
                title: t(L("A whole month, wow",
                           ru: "Месяц, ничего себе",
                           de: "Ein ganzer Monat, wow",
                           es: "Un mes entero, vaya",
                           fr: "Un mois entier, waouh",
                           ja: "まるひと月、びっくり",
                           ko: "벌써 한 달이라니",
                           ar: "شهر كامل، يا للعجب",
                           it: "Un mese intero, wow",
                           zhHans: "整整一个月，哇",
                           zhHant: "整整一個月，哇",
                           pt: "Um mês inteiro, uau")),
                body: t(L("I haven't forgotten a thing. Have you? Let's check with one word.",
                          ru: "Я ничего не забыл. А ты? Проверим на одном слове.",
                          de: "Ich hab nichts vergessen. Und du? Testen wir's mit einem Wort.",
                          es: "Yo no he olvidado nada. ¿Y tú? Probemos con una palabra.",
                          fr: "Moi, je n'ai rien oublié. Et toi\u{00A0}? On vérifie avec un mot.",
                          ja: "こっちは何も忘れてないよ。そっちは？1語でたしかめよう。",
                          ko: "난 하나도 안 잊었어. 너는? 한 단어로 확인해 보자.",
                          ar: "أنا لم أنسَ شيئاً. وأنت؟ لنتحقق بكلمة واحدة.",
                          it: "Io non ho dimenticato niente. E tu? Proviamo con una parola.",
                          zhHans: "我什么都没忘。你呢？用一个词试试。",
                          zhHant: "我什麼都沒忘。你呢？用一個詞試試。",
                          pt: "Eu não esqueci nada. E tu? Vamos testar com uma palavra."))
            )
        }
    }

    static func goal() -> Message {
        let pairs: [Pair] = [
            (
                L("Daily goal: done 🎉",
                  ru: "Цель дня — твоя 🎉",
                  de: "Tagesziel geschafft 🎉",
                  es: "Meta del día cumplida 🎉",
                  fr: "Objectif du jour atteint 🎉",
                  ja: "今日の目標クリア 🎉",
                  ko: "오늘 목표 달성 🎉",
                  ar: "أنجزت هدف اليوم 🎉",
                  it: "Obiettivo del giorno raggiunto 🎉",
                  zhHans: "今日目标达成 🎉",
                  zhHant: "今日目標達成 🎉",
                  pt: "Objetivo do dia cumprido 🎉"),
                L("I'd high-five you, but I don't have hands.",
                  ru: "Я бы дал пять, но у меня нет рук.",
                  de: "Ich würde dir ein High five geben, aber ich hab keine Hände.",
                  es: "Te chocaría los cinco, pero no tengo manos.",
                  fr: "Je t'aurais bien tapé dans la main, mais je n'ai pas de mains.",
                  ja: "ハイタッチしたいけど、手がないんだ。",
                  ko: "하이파이브하고 싶은데 손이 없네.",
                  ar: "كنت سأصفق معك، لكن ليس لدي يدان.",
                  it: "Ti darei il cinque, ma non ho le mani.",
                  zhHans: "想跟你击个掌，可惜我没有手。",
                  zhHant: "想跟你擊個掌，可惜我沒有手。",
                  pt: "Dava-te um mais cinco, mas não tenho mãos.")
            ),
            (
                L("Done!",
                  ru: "Готово!",
                  de: "Geschafft!",
                  es: "¡Listo!",
                  fr: "C'est fait\u{00A0}!",
                  ja: "できた！",
                  ko: "끝!",
                  ar: "تم!",
                  it: "Fatto!",
                  zhHans: "搞定！",
                  zhHant: "搞定！",
                  pt: "Feito!"),
                L("You did great today. Officially, I wrote it down.",
                  ru: "Сегодня ты молодец. Официально, я записал.",
                  de: "Du warst heute super. Offiziell, ich hab's notiert.",
                  es: "Hoy lo hiciste genial. Oficialmente, lo apunté.",
                  fr: "T'as assuré aujourd'hui. C'est officiel, je l'ai noté.",
                  ja: "今日はよくがんばったね。公式記録に残しておいた。",
                  ko: "오늘 정말 잘했어. 공식적으로 적어 뒀어.",
                  ar: "أبليت حسناً اليوم. رسمياً، دوّنت ذلك.",
                  it: "Oggi hai spaccato. Ufficiale, l'ho segnato.",
                  zhHans: "今天你很棒。官方认证，我记下来了。",
                  zhHant: "今天你很棒。官方認證，我記下來了。",
                  pt: "Hoje arrasaste. Oficialmente, já apontei.")
            ),
            (
                L("Daily goal: closed",
                  ru: "Цель дня закрыта",
                  de: "Tagesziel erledigt",
                  es: "Meta del día, hecha",
                  fr: "Objectif du jour bouclé",
                  ja: "今日の目標、おわり",
                  ko: "오늘 목표 마감",
                  ar: "هدف اليوم مكتمل",
                  it: "Obiettivo del giorno chiuso",
                  zhHans: "今日目标完成",
                  zhHant: "今日目標完成",
                  pt: "Objetivo do dia fechado"),
                L("Your brain's happy, I'm happy. Time to rest.",
                  ru: "Мозг доволен, я доволен. Можно отдыхать.",
                  de: "Dein Gehirn ist zufrieden, ich auch. Zeit zum Ausruhen.",
                  es: "Tu cerebro contento, yo contento. A descansar.",
                  fr: "Ton cerveau est content, moi aussi. Repos.",
                  ja: "脳も満足、こっちも満足。ゆっくり休んで。",
                  ko: "뇌도 만족, 나도 만족. 이제 쉬어.",
                  ar: "عقلك سعيد، وأنا سعيد. وقت الراحة.",
                  it: "Il cervello è contento, io pure. Ora riposo.",
                  zhHans: "大脑很满意，我也很满意。休息吧。",
                  zhHant: "大腦很滿意，我也很滿意。休息吧。",
                  pt: "O cérebro está contente, eu também. Hora de descansar.")
            ),
        ]
        let pair = pairs[dayIndex % pairs.count]
        return Message(title: t(pair.title), body: t(pair.body))
    }

    static func quizAsk(meaning: String, day: Int) -> Message {
        let titles: [Table] = [
            L("Quick quiz", ru: "Мини-квиз", de: "Mini-Quiz", es: "Mini quiz", fr: "Mini quiz",
              ja: "ミニクイズ", ko: "미니 퀴즈", ar: "اختبار سريع", it: "Mini quiz",
              zhHans: "小测验", zhHant: "小測驗", pt: "Mini quiz"),
            L("Ten seconds?", ru: "Есть десять секунд?", de: "Zehn Sekunden?", es: "¿Diez segundos?", fr: "Dix secondes\u{00A0}?",
              ja: "10秒だけいい？", ko: "10초만?", ar: "عشر ثوانٍ؟", it: "Dieci secondi?",
              zhHans: "有十秒吗？", zhHant: "有十秒嗎？", pt: "Dez segundos?"),
            L("One word, no pressure", ru: "Одно слово, без давления", de: "Ein Wort, ganz entspannt", es: "Una palabra, sin presión", fr: "Un mot, sans pression",
              ja: "1語だけ、気楽に", ko: "단어 하나, 부담 없이", ar: "كلمة واحدة، بلا ضغط", it: "Una parola, senza pressione",
              zhHans: "就一个词，别有压力", zhHant: "就一個字，別有壓力", pt: "Uma palavra, sem pressão"),
        ]
        let body = L(
            "How do you say “{MEANING}”? Press and hold to check.",
            ru: "Как будет «{MEANING}»? Зажми, чтобы проверить.",
            de: "Wie sagt man „{MEANING}“? Halte gedrückt, um nachzusehen.",
            es: "¿Cómo se dice «{MEANING}»? Mantén pulsado para comprobar.",
            fr: "Comment on dit «\u{00A0}{MEANING}\u{00A0}»\u{00A0}? Appuie longuement pour vérifier.",
            ja: "「{MEANING}」は何て言う？長押しで答え合わせ。",
            ko: "“{MEANING}”은(는) 뭐라고 할까? 길게 눌러서 확인해.",
            ar: "كيف تقول «{MEANING}»؟ اضغط مطولًا للتحقق.",
            it: "Come si dice «{MEANING}»? Tieni premuto per controllare.",
            zhHans: "“{MEANING}”怎么说？长按查看答案。",
            zhHant: "「{MEANING}」怎麼說？長按查看答案。",
            pt: "Como se diz «{MEANING}»? Mantém premido para ver."
        )
        return Message(title: t(titles[abs(day) % titles.count]), body: fill(t(body), meaning: meaning))
    }

    static func quizAnswer(transcription: String?, meaning: String) -> String {
        let question = t(L(
            "Did you get it?",
            ru: "Угадал?",
            de: "Gewusst?",
            es: "¿Acertaste?",
            fr: "Trouvé\u{00A0}?",
            ja: "わかった？",
            ko: "맞혔어?",
            ar: "هل عرفتها؟",
            it: "Indovinato?",
            zhHans: "答对了吗？",
            zhHant: "答對了嗎？",
            pt: "Acertaste?"
        ))
        var parts: [String] = []
        if let transcription, !transcription.isEmpty { parts.append("[\(transcription)]") }
        parts.append(meaning)
        return parts.joined(separator: " · ") + "\n" + question
    }

    static func quizMeaning(_ raw: String?) -> String? {
        shortMeaning(raw)
    }

    static func vocabBody(
        transcription: String?,
        translation: String?,
        showTranscription: Bool,
        showTranslation: Bool
    ) -> String {
        var parts: [String] = []
        if showTranscription, let transcription, !transcription.isEmpty {
            parts.append("[\(transcription)]")
        }
        if showTranslation, let translation, !translation.isEmpty {
            parts.append(translation)
        }
        if parts.isEmpty {
            return t(L(
                "Remember what this means?",
                ru: "Помнишь, что это значит?",
                de: "Weißt du noch, was das heißt?",
                es: "¿Recuerdas qué significa?",
                fr: "Tu te souviens de ce que ça veut dire\u{00A0}?",
                ja: "これの意味、覚えてる？",
                ko: "이게 무슨 뜻인지 기억나?",
                ar: "هل تتذكر معنى هذه؟",
                it: "Ti ricordi cosa vuol dire?",
                zhHans: "还记得这是什么意思吗？",
                zhHant: "還記得這是什麼意思嗎？",
                pt: "Lembras-te do que significa?"
            ))
        }
        return parts.joined(separator: " · ")
    }
}
