import AudioToolbox
import Foundation

enum SoundFX: String, CaseIterable {
    case correct0 = "sfx_correct_0"
    case correct1 = "sfx_correct_1"
    case correct2 = "sfx_correct_2"
    case correct3 = "sfx_correct_3"
    case correct4 = "sfx_correct_4"
    case streak5 = "sfx_streak_5"
    case streak10 = "sfx_streak_10"
    case almost = "sfx_almost"
    case wrong = "sfx_wrong"
    case match = "sfx_match"
    case finish = "sfx_finish"
    case levelUp = "sfx_levelup"
    case sparkle = "sfx_sparkle"
    case land = "sfx_land"
    case resultPerfect = "sfx_result_perfect"
    case resultGreat = "sfx_result_great"
    case resultGood = "sfx_result_good"
    case resultTry = "sfx_result_try"
    case lessonCard = "sfx_lesson_card"
    case tick0 = "sfx_tick_0"
    case tick1 = "sfx_tick_1"
    case tick2 = "sfx_tick_2"
    case tick3 = "sfx_tick_3"
    case tick4 = "sfx_tick_4"
    case tick5 = "sfx_tick_5"
    case tick6 = "sfx_tick_6"
    case tick7 = "sfx_tick_7"
    case tick8 = "sfx_tick_8"
    case tick9 = "sfx_tick_9"
    case tick10 = "sfx_tick_10"
    case tick11 = "sfx_tick_11"

    nonisolated(unsafe) private static var ids: [SoundFX: SystemSoundID] = [:]

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: AppStorageKeys.soundEffects) as? Bool ?? true
    }

    static func correct(streak: Int) -> SoundFX {
        if streak >= 10, streak % 5 == 0 { return .streak10 }
        if streak == 5 { return .streak5 }
        let steps: [SoundFX] = [.correct0, .correct1, .correct2, .correct3, .correct4]
        return steps[min(max(streak - 1, 0), steps.count - 1)]
    }

    static func tick(step: Int, of total: Int) -> SoundFX {
        let ticks: [SoundFX] = [.tick0, .tick1, .tick2, .tick3, .tick4, .tick5, .tick6, .tick7, .tick8, .tick9, .tick10, .tick11]
        guard total > 1 else { return ticks[ticks.count - 1] }
        let start = max(0, ticks.count - total)
        let index = start + Int((Double(step - 1) / Double(total - 1) * Double(ticks.count - 1 - start)).rounded())
        return ticks[min(max(index, 0), ticks.count - 1)]
    }

    static func result(percentage: Int) -> SoundFX {
        switch percentage {
        case 100...: return .resultPerfect
        case 70...: return .resultGreat
        case 40...: return .resultGood
        default: return .resultTry
        }
    }

    func play() {
        guard Self.isEnabled, let id = soundID else { return }
        AudioServicesPlaySystemSound(id)
    }

    private var soundID: SystemSoundID? {
        if let id = Self.ids[self] { return id }
        guard let url = Bundle.main.url(forResource: rawValue, withExtension: "wav") else { return nil }
        var id: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return nil }
        Self.ids[self] = id
        return id
    }
}
