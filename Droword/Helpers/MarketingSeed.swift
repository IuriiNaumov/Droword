import Foundation

@MainActor
enum MarketingSeed {
    static let flag = "-marketing"
    static let native = "Русский"
    static let learning = "Español"

    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(flag)
    }

    static func apply() {
        let defaults = UserDefaults.standard
        let shared = UserDefaults(suiteName: appGroupID)
        for store in [defaults, shared].compactMap({ $0 }) {
            store.set(native, forKey: "nativeLanguage")
            store.set(learning, forKey: "learningLanguage")
        }
        if let levels = try? JSONEncoder().encode([learning: "A2"]) {
            defaults.set(levels, forKey: "learningLevelsByLanguage")
        }
        defaults.set("Алекс", forKey: AppStorageKeys.userName)
        defaults.set(true, forKey: AppStorageKeys.showHomeReading)
        if let start = Calendar.current.date(byAdding: .day, value: -32, to: Date()) {
            defaults.set(DateFormatting.dayFormatter.string(from: start), forKey: AppStorageKeys.firstUseDate)
        }
        seedWords()
        seedStudyDays()
        seedPath()
        seedStory()
    }

    private struct Entry {
        let word: String
        let translation: String
        let type: String
        let transcription: String
        let example: String
        var explanation: String? = nil
        var collocations: [String] = []
        var synonyms: [String] = []
        var forms: [String] = []
        var tag: String? = nil
        var reaction: String? = nil
    }

    private static let dueEntries: [Entry] = [
        Entry(word: "La sandía", translation: "Арбуз", type: "существительное", transcription: "la sanˈdi.a", example: "Compramos una sandía enorme.", explanation: "Большая зелёная ягода со сладкой красной мякотью.", collocations: ["sandía fresca", "jugo de sandía"], tag: "Еда", reaction: "😋"),
        Entry(word: "La orilla", translation: "Берег", type: "существительное", transcription: "la oˈɾi.ʎa", example: "Caminamos por la orilla del río.", explanation: "Край реки, озера или моря.", collocations: ["a la orilla", "orilla del mar"]),
        Entry(word: "La mariposa", translation: "Бабочка", type: "существительное", transcription: "la ma.ɾiˈpo.sa", example: "Una mariposa azul voló sobre el jardín.", explanation: "Насекомое с большими яркими крыльями.", collocations: ["mariposa monarca", "alas de mariposa"], reaction: "🦋"),
        Entry(word: "Soñar", translation: "Мечтать, видеть сны", type: "глагол", transcription: "soˈɲaɾ", example: "Sueño con viajar a México.", explanation: "И «видеть сон», и «мечтать о чём-то».", collocations: ["soñar con", "soñar despierto"], forms: ["Sueño"]),
        Entry(word: "La suerte", translation: "Удача", type: "существительное", transcription: "la ˈsweɾ.te", example: "¡Buena suerte en tu examen!", collocations: ["buena suerte", "tener suerte"], reaction: "🍀"),
        Entry(word: "El atardecer", translation: "Закат", type: "существительное", transcription: "el a.taɾ.ðeˈθeɾ", example: "El atardecer en la playa es precioso.", collocations: ["al atardecer"]),
        Entry(word: "Probar", translation: "Пробовать", type: "глагол", transcription: "pɾoˈβaɾ", example: "¿Quieres probar la paella?", collocations: ["probar suerte", "probar algo nuevo"], tag: "Еда"),
        Entry(word: "El mercado", translation: "Рынок", type: "существительное", transcription: "el meɾˈka.ðo", example: "El sábado fuimos al mercado.", collocations: ["mercado de flores"], tag: "Путешествия")
    ]

    private static let knownPairs: [(String, String, String)] = [
        ("La casa", "Дом", "La casa es grande."), ("El perro", "Собака", "Mi perro se llama Toby."),
        ("El agua", "Вода", "Quiero un vaso de agua."), ("Comer", "Есть", "Vamos a comer juntos."),
        ("El libro", "Книга", "Leo un libro cada mes."), ("La calle", "Улица", "La calle está tranquila."),
        ("Viajar", "Путешествовать", "Me encanta viajar."), ("El tren", "Поезд", "El tren sale a las ocho."),
        ("La playa", "Пляж", "Vamos a la playa."), ("Feliz", "Счастливый", "Estoy muy feliz hoy."),
        ("El amigo", "Друг", "Mi amigo vive en Madrid."), ("La ciudad", "Город", "Me gusta esta ciudad."),
        ("Hablar", "Говорить", "Hablo un poco de español."), ("El pan", "Хлеб", "El pan está caliente."),
        ("La noche", "Ночь", "Buenas noches."), ("El trabajo", "Работа", "Voy al trabajo en bici."),
        ("Abrir", "Открывать", "¿Puedes abrir la ventana?"), ("La mesa", "Стол", "La comida está en la mesa."),
        ("El cielo", "Небо", "El cielo está azul."), ("Rápido", "Быстрый", "El coche es rápido."),
        ("La flor", "Цветок", "Te regalo una flor."), ("Escribir", "Писать", "Escribo en mi diario."),
        ("El mar", "Море", "El mar está tranquilo."), ("La tienda", "Магазин", "La tienda abre a las diez."),
        ("Bonito", "Красивый", "Qué bonito día."), ("Caminar", "Гулять", "Caminamos por el parque."),
        ("La luna", "Луна", "La luna brilla."), ("El café", "Кофе", "Un café, por favor."),
        ("Aprender", "Учить", "Aprendo algo nuevo cada día."), ("La familia", "Семья", "Mi familia es grande.")
    ]

    private static func seedWords() {
        let now = Date()
        let day: TimeInterval = 86_400
        var words: [StoredWord] = []
        for (index, entry) in dueEntries.enumerated() {
            words.append(StoredWord(
                word: entry.word,
                type: entry.type,
                translation: entry.translation,
                example: entry.example,
                explanation: entry.explanation,
                transcription: entry.transcription,
                tag: entry.tag,
                dateAdded: now.addingTimeInterval(-Double(index) * 3_600 - 600),
                fromLanguage: learning,
                toLanguage: native,
                intervalDays: 1,
                repetitions: 1,
                dueDate: now.addingTimeInterval(-3_600),
                collocations: entry.collocations,
                synonyms: entry.synonyms,
                forms: entry.forms,
                formsResolved: true,
                reaction: entry.reaction,
                introduced: true
            ))
        }
        for (index, pair) in knownPairs.enumerated() {
            let mastered = index % 4 == 0
            let interval = mastered ? 30 : 8 + index % 5
            words.append(StoredWord(
                word: pair.0,
                type: "",
                translation: pair.1,
                example: pair.2,
                dateAdded: now.addingTimeInterval(-day * Double(3 + index)),
                fromLanguage: learning,
                toLanguage: native,
                intervalDays: interval,
                repetitions: 4,
                dueDate: now.addingTimeInterval(day * Double(2 + index % 6)),
                formsResolved: true,
                introduced: true
            ))
        }
        let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if let data = try? JSONEncoder().encode(words) {
            try? data.write(to: container.appendingPathComponent("words.json"), options: .atomic)
        }
        let known = knownPairs.count
        UserDefaults.standard.set(known - 9, forKey: AppStorageKeys.knownBaseline(week: WeekProgress.weekKey(), language: learning))
    }

    private static func seedStudyDays() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        var days: [String] = []
        for offset in 1...24 where offset % 5 != 3 {
            if let date = calendar.date(byAdding: .day, value: -offset, to: today) {
                days.append(DateFormatting.dayFormatter.string(from: date))
            }
        }
        UserDefaults.standard.set(days, forKey: "studyActivity.days")
    }

    private static func seedPath() {
        var state = LearningPathState()
        state.level = "A2"
        state.native = native
        let titles: [(String, PathStep.Kind, String)] = [
            ("ser-estar", .grammar, "Ser и estar"),
            ("cafe", .phrases, "В кафе: ¿Me pone un café?"),
            ("pasado", .grammar, "Прошедшее: fui, comí"),
            ("direcciones", .listening, "Как пройти: a la derecha"),
            ("gustar", .grammar, "Me gusta и me encanta"),
            ("tienda", .phrases, "В магазине: ¿Cuánto cuesta?"),
            ("futuro", .grammar, "Планы: voy a + глагол"),
            ("presentarse", .speaking, "Расскажи о себе"),
            ("hay", .grammar, "Hay и está"),
            ("hotel", .listening, "В отеле"),
            ("reflexivos", .grammar, "Me levanto, me ducho"),
            ("amigos", .speaking, "Планы с друзьями")
        ]
        state.steps = titles.map { PathStep(id: $0.0, kind: $0.1, title: $0.2, goal: "") }
        let now = Date()
        for (index, step) in state.steps.prefix(4).enumerated() {
            state.done[step.id] = now.addingTimeInterval(-86_400 * Double(4 - index))
        }
        state.steps[4] = PathStep(id: "gustar", kind: .grammar, title: "Me gusta и me encanta", goal: "Скажешь, что тебе нравится")
        state.contents["gustar"] = StepContent(
            explanation: "Gustar работает наоборот: «мне нравится» = me gusta. Если нравится много вещей, говорим me gustan.",
            examples: [
                .init(text: "Me gusta el café.", translation: "Мне нравится кофе."),
                .init(text: "Me gustan los perros.", translation: "Мне нравятся собаки.")
            ],
            dialog: [],
            exercises: [
                .init(type: .choice, prompt: "Me ___ los gatos.", options: ["gusta", "gustan", "gusto"], answer: "gustan", why: "Gatos — много, поэтому gustan."),
                .init(type: .choice, prompt: "Мне очень нравится музыка.", options: ["Me encanta la música", "Me encantan la música", "Yo encanto la música"], answer: "Me encanta la música", why: "Музыка — одна, поэтому encanta.")
            ],
            words: [.init(word: "encantar", translation: "очень нравиться")],
            question: "¿Qué te gusta hacer los fines de semana?",
            questionHint: "Что ты любишь делать по выходным?"
        )
        state.mistakes = [
            MistakeEntry(label: "Ser и estar", fix: "es → está", date: now.addingTimeInterval(-86_400 * 2)),
            MistakeEntry(label: "Ser и estar", fix: "soy → estoy", date: now.addingTimeInterval(-86_400))
        ]
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: AppStorageKeys.learningPath(for: learning))
        }
    }

    private static func seedStory() {
        let seeds = [
            StorySeed(id: UUID(), word: "El mercado", translation: "Рынок", forms: []),
            StorySeed(id: UUID(), word: "La sandía", translation: "Арбуз", forms: []),
            StorySeed(id: UUID(), word: "La suerte", translation: "Удача", forms: [])
        ]
        let result = StoryResult(
            title: "Un sábado en el mercado",
            story: "El sábado Lucía fue al mercado con su abuela. Compraron pan, fresas y una sandía enorme. La sandía era tan grande que Lucía casi no podía llevarla. «Hoy tenemos suerte», dijo la abuela, y sonrió.",
            translation: "В субботу Люсия пошла на рынок с бабушкой. Они купили хлеб, клубнику и огромный арбуз. Арбуз был таким большим, что Люсия едва могла его нести. «Сегодня нам везёт», — сказала бабушка и улыбнулась.",
            usedWords: ["El mercado", "La sandía", "La suerte"]
        )
        StoryArchive.save(SavedReading(day: DateFormatting.todayString, result: result, seeds: seeds))
    }
}
