import Foundation

struct AlphabetLetter: Hashable {
    let glyph: String
    let latin: String
    var note: String? = nil
    var say: String? = nil

    var spoken: String { say ?? glyph.components(separatedBy: " ").last ?? glyph }
}

struct AlphabetSection: Hashable {
    enum Title {
        case none
        case vowels
        case consonants
        case doubleConsonants
    }

    let title: Title
    var columns: Int? = nil
    let letters: [AlphabetLetter?]
}

enum AlphabetChart {
    static func hasChart(for language: String) -> Bool {
        sections(for: language) != nil
    }

    static func sections(for language: String) -> [AlphabetSection]? {
        switch language {
        case "Русский": return [cased("А a Б b В v Г g Д d Е ye Ё yo Ж zh З z И i Й y К k Л l М m Н n О o П p Р r С s Т t У u Ф f Х kh Ц ts Ч ch Ш sh Щ shch Ъ ʺ Ы y Ь ʹ Э e Ю yu Я ya")]
        case "Українська": return [cased("А a Б b В v Г h Ґ g Д d Е e Є ye Ж zh З z И y І i Ї yi Й y К k Л l М m Н n О o П p Р r С s Т t У u Ф f Х kh Ц ts Ч ch Ш sh Щ shch Ь ʹ Ю yu Я ya")]
        case "Ελληνικά": return [cased("Α a Β v Γ gh Δ dh Ε e Ζ z Η i Θ th Ι i Κ k Λ l Μ m Ν n Ξ x Ο o Π p Ρ r Σ s Τ t Υ i Φ f Χ kh Ψ ps Ω o")]
        case "日本語": return japanese
        case "한국어": return korean
        case "العربية": return arabic
        case "עברית": return hebrew
        case "हिन्दी": return hindi
        case "ไทย": return thai
        default: return nil
        }
    }

    private static func pairs(_ spec: String) -> [(String, String)] {
        let parts = spec.split(separator: " ").map(String.init)
        return stride(from: 0, to: parts.count - 1, by: 2).map { (parts[$0], parts[$0 + 1]) }
    }

    private static func cased(_ spec: String) -> AlphabetSection {
        AlphabetSection(title: .none, letters: pairs(spec).map { upper, latin in
            AlphabetLetter(glyph: "\(upper) \(upper.lowercased())", latin: latin, say: upper.lowercased())
        })
    }

    private static let japanese: [AlphabetSection] = {
        let rows = [
            "あア a いイ i うウ u えエ e おオ o",
            "かカ ka きキ ki くク ku けケ ke こコ ko",
            "さサ sa しシ shi すス su せセ se そソ so",
            "たタ ta ちチ chi つツ tsu てテ te とト to",
            "なナ na にニ ni ぬヌ nu ねネ ne のノ no",
            "はハ ha ひヒ hi ふフ fu へヘ he ほホ ho",
            "まマ ma みミ mi むム mu めメ me もモ mo",
            "やヤ ya - - ゆユ yu - - よヨ yo",
            "らラ ra りリ ri るル ru れレ re ろロ ro",
            "わワ wa - - - - - - をヲ wo",
            "んン n - - - - - - - -"
        ]
        let letters: [AlphabetLetter?] = rows.flatMap { row in
            pairs(row).map { kana, latin -> AlphabetLetter? in
                guard kana != "-" else { return nil }
                let hiragana = String(kana.prefix(1))
                return AlphabetLetter(glyph: hiragana, latin: latin, note: String(kana.suffix(1)), say: hiragana)
            }
        }
        return [AlphabetSection(title: .none, columns: 5, letters: letters)]
    }()

    private static let korean: [AlphabetSection] = {
        func jamo(_ spec: String) -> [AlphabetLetter?] {
            spec.split(separator: " ").map { item in
                let parts = item.split(separator: "=").map(String.init)
                return AlphabetLetter(glyph: parts[0], latin: parts[1], say: parts[2])
            }
        }
        return [
            AlphabetSection(title: .consonants, letters: jamo("ㄱ=g/k=가 ㄴ=n=나 ㄷ=d/t=다 ㄹ=r/l=라 ㅁ=m=마 ㅂ=b/p=바 ㅅ=s=사 ㅇ=ng=아 ㅈ=j=자 ㅊ=ch=차 ㅋ=k=카 ㅌ=t=타 ㅍ=p=파 ㅎ=h=하")),
            AlphabetSection(title: .doubleConsonants, letters: jamo("ㄲ=kk=까 ㄸ=tt=따 ㅃ=pp=빠 ㅆ=ss=싸 ㅉ=jj=짜")),
            AlphabetSection(title: .vowels, letters: jamo("ㅏ=a=아 ㅑ=ya=야 ㅓ=eo=어 ㅕ=yeo=여 ㅗ=o=오 ㅛ=yo=요 ㅜ=u=우 ㅠ=yu=유 ㅡ=eu=으 ㅣ=i=이 ㅐ=ae=애 ㅔ=e=에"))
        ]
    }()

    private static let arabic: [AlphabetSection] = {
        let nonJoining: Set<String> = ["ا", "د", "ذ", "ر", "ز", "و"]
        let letters: [AlphabetLetter?] = pairs("ا a ب b ت t ث th ج j ح ḥ خ kh د d ذ dh ر r ز z س s ش sh ص ṣ ض ḍ ط ṭ ظ ẓ ع ʿ غ gh ف f ق q ك k ل l م m ن n ه h و w ي y").map { letter, latin in
            let forms = nonJoining.contains(letter)
                ? "ـ\(letter)"
                : "\(letter)ـ ـ\(letter)ـ ـ\(letter)"
            return AlphabetLetter(glyph: letter, latin: latin, note: forms)
        }
        return [AlphabetSection(title: .none, letters: letters)]
    }()

    private static let hebrew: [AlphabetSection] = {
        let finals = ["כ": "ך", "מ": "ם", "נ": "ן", "פ": "ף", "צ": "ץ"]
        let letters: [AlphabetLetter?] = pairs("א ʾ ב b/v ג g ד d ה h ו v ז z ח kh ט t י y כ k/kh ל l מ m נ n ס s ע ʿ פ p/f צ ts ק k ר r ש sh ת t").map { letter, latin in
            AlphabetLetter(glyph: letter, latin: latin, note: finals[letter])
        }
        return [AlphabetSection(title: .none, letters: letters)]
    }()

    private static let hindi: [AlphabetSection] = {
        func plain(_ spec: String) -> [AlphabetLetter?] {
            pairs(spec).map { AlphabetLetter(glyph: $0.0, latin: $0.1) }
        }
        return [
            AlphabetSection(title: .vowels, letters: plain("अ a आ ā इ i ई ī उ u ऊ ū ए e ऐ ai ओ o औ au")),
            AlphabetSection(
                title: .consonants,
                columns: 5,
                letters: plain("क k ख kh ग g घ gh ङ ṅ च ch छ chh ज j झ jh ञ ñ ट ṭ ठ ṭh ड ḍ ढ ḍh ण ṇ त t थ th द d ध dh न n प p फ ph ब b भ bh म m")
                    + plain("य y र r ल l व v") + [nil]
                    + plain("श sh ष ṣ स s ह h") + [nil]
            )
        ]
    }()

    private static let thai: [AlphabetSection] = {
        let spec = "ก=k=ไก่ kai|ข=kh=ไข่ khai|ฃ=kh=ขวด khuat|ค=kh=ควาย khwai|ฅ=kh=คน khon|ฆ=kh=ระฆัง rakhang|ง=ng=งู ngu|จ=ch=จาน chan|ฉ=ch=ฉิ่ง ching|ช=ch=ช้าง chang|ซ=s=โซ่ so|ฌ=ch=เฌอ choe|ญ=y=หญิง ying|ฎ=d=ชฎา chada|ฏ=t=ปฏัก patak|ฐ=th=ฐาน than|ฑ=th=มณโฑ montho|ฒ=th=ผู้เฒ่า phuthao|ณ=n=เณร nen|ด=d=เด็ก dek|ต=t=เต่า tao|ถ=th=ถุง thung|ท=th=ทหาร thahan|ธ=th=ธง thong|น=n=หนู nu|บ=b=ใบไม้ bai mai|ป=p=ปลา pla|ผ=ph=ผึ้ง phueng|ฝ=f=ฝา fa|พ=ph=พาน phan|ฟ=f=ฟัน fan|ภ=ph=สำเภา samphao|ม=m=ม้า ma|ย=y=ยักษ์ yak|ร=r=เรือ ruea|ล=l=ลิง ling|ว=w=แหวน waen|ศ=s=ศาลา sala|ษ=s=ฤๅษี ruesi|ส=s=เสือ suea|ห=h=หีบ hip|ฬ=l=จุฬา chula|อ=ʔ=อ่าง ang|ฮ=h=นกฮูก nokhuk"
        let letters: [AlphabetLetter?] = spec.split(separator: "|").map { item in
            let parts = item.split(separator: "=").map(String.init)
            let name = parts[2].split(separator: " ", maxSplits: 1).map(String.init)
            return AlphabetLetter(glyph: parts[0], latin: parts[1], note: name.joined(separator: " · "), say: "\(parts[0]) \(name[0])")
        }
        return [AlphabetSection(title: .none, letters: letters)]
    }()
}
