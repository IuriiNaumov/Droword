import CoreHaptics
import UIKit

public enum Haptics {
    private static var engine: CHHapticEngine?
    private static var engineFailed = false
    private static var heartbeatTask: Task<Void, Never>?
    private static var previewTask: Task<Void, Never>?
    private static var suggestionTask: Task<Void, Never>?

    private static var supportsCoreHaptics: Bool {
        CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    private static func ensureEngine() -> CHHapticEngine? {
        guard supportsCoreHaptics, !engineFailed else { return nil }
        if let engine { return engine }

        do {
            let engine = try CHHapticEngine()
            engine.isAutoShutdownEnabled = true
            engine.resetHandler = {
                try? engine.start()
            }
            engine.stoppedHandler = { _ in
                try? engine.start()
            }
            try engine.start()
            self.engine = engine
            return engine
        } catch {
            engineFailed = true
            return nil
        }
    }

    private static func play(_ events: [CHHapticEvent], feel: HapticFeel? = nil, keepSustain: Bool = false, victory: Bool = false) {
        let feel = feel ?? HapticFeel.current
        guard feel != .off, !events.isEmpty else { return }
        let shaped = victory
            ? amplify(shape(events, feel: feel, keepSustain: true))
            : shape(events, feel: feel, keepSustain: keepSustain)
        guard let engine = ensureEngine() else { return }
        do {
            let pattern = try CHHapticPattern(events: shaped, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {}
    }

    private static func transient(time: TimeInterval, intensity: Float, sharpness: Float) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: time
        )
    }

    private static func continuous(time: TimeInterval, duration: TimeInterval, intensity: Float, sharpness: Float) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: time,
            duration: duration
        )
    }

    private static func shape(_ events: [CHHapticEvent], feel: HapticFeel, keepSustain: Bool = false) -> [CHHapticEvent] {
        switch feel {
        case .off:
            return []
        case .soft:
            return events
        case .silk:
            return remap(events, intensity: 0.58, sharpness: 0.42, dropContinuous: false)
        case .crisp:
            return remap(events, intensity: 0.88, sharpness: 1.2, dropContinuous: !keepSustain)
        case .pop:
            return popify(remap(events, intensity: 1.0, sharpness: 0.72, dropContinuous: !keepSustain))
        }
    }

    private static func remap(
        _ events: [CHHapticEvent],
        intensity: Float,
        sharpness: Float,
        dropContinuous: Bool
    ) -> [CHHapticEvent] {
        events.compactMap { event in
            if dropContinuous, event.type == .hapticContinuous { return nil }
            let params = event.eventParameters.map { parameter in
                switch parameter.parameterID {
                case .hapticIntensity:
                    return CHHapticEventParameter(
                        parameterID: .hapticIntensity,
                        value: min(1, max(0, parameter.value * intensity))
                    )
                case .hapticSharpness:
                    return CHHapticEventParameter(
                        parameterID: .hapticSharpness,
                        value: min(1, max(0, parameter.value * sharpness))
                    )
                default:
                    return parameter
                }
            }
            return CHHapticEvent(
                eventType: event.type,
                parameters: params,
                relativeTime: event.relativeTime,
                duration: event.duration
            )
        }
    }

    private static func amplify(_ events: [CHHapticEvent]) -> [CHHapticEvent] {
        events.map { event in
            let params = event.eventParameters.map { parameter in
                guard parameter.parameterID == .hapticIntensity else { return parameter }
                return CHHapticEventParameter(
                    parameterID: .hapticIntensity,
                    value: min(1, parameter.value * 1.3 + 0.1)
                )
            }
            return CHHapticEvent(
                eventType: event.type,
                parameters: params,
                relativeTime: event.relativeTime,
                duration: event.type == .hapticContinuous ? event.duration * 1.25 : event.duration
            )
        }
    }

    private static func popify(_ events: [CHHapticEvent]) -> [CHHapticEvent] {
        guard let first = events.first(where: { $0.type == .hapticTransient }) else { return events }
        let intensity = first.eventParameters.first(where: { $0.parameterID == .hapticIntensity })?.value ?? 0.4
        let sharpness = first.eventParameters.first(where: { $0.parameterID == .hapticSharpness })?.value ?? 0.3
        let echo = transient(time: first.relativeTime + 0.03, intensity: intensity * 0.55, sharpness: sharpness * 0.7)
        return events + [echo]
    }

    static func preview(_ feel: HapticFeel) {
        previewTask?.cancel()
        guard feel != .off else { return }
        previewTask = Task { @MainActor in
            play(cardEvents(opening: true), feel: feel)
            try? await Task.sleep(for: .milliseconds(240))
            if Task.isCancelled { return }
            play([
                transient(time: 0.00, intensity: 0.48, sharpness: 0.7),
                transient(time: 0.05, intensity: 0.72, sharpness: 0.42)
            ], feel: feel)
        }
    }

    public static func addWordTap() {
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.7, sharpness: 0.22),
                continuous(time: 0.01, duration: 0.04, intensity: 0.28, sharpness: 0.12)
            ])
        } else {
            fallbackImpact(.soft, intensity: 0.7)
        }
    }

    public static func startHeartbeat() {
        stopHeartbeat()
        guard HapticFeel.current != .off else { return }
        heartbeatTask = Task { @MainActor in
            while !Task.isCancelled {
                playHeartbeatBeat()
                try? await Task.sleep(for: .milliseconds(780))
            }
        }
    }

    public static func stopHeartbeat() {
        heartbeatTask?.cancel()
        heartbeatTask = nil
    }

    private static func playHeartbeatBeat() {
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.62, sharpness: 0.28),
                transient(time: 0.13, intensity: 0.4, sharpness: 0.42)
            ])
        } else {
            fallbackImpact(.soft, intensity: 0.6)
        }
    }

    private static func cardEvents(opening: Bool) -> [CHHapticEvent] {
        if opening {
            return [transient(time: 0.00, intensity: 0.36, sharpness: 0.24)]
        }
        return [transient(time: 0.00, intensity: 0.28, sharpness: 0.18)]
    }

    public static func cardExpand() {
        if supportsCoreHaptics {
            play(cardEvents(opening: true))
        } else {
            fallbackImpact(.soft, intensity: 0.42)
        }
    }

    public static func cardCollapse() {
        if supportsCoreHaptics {
            play(cardEvents(opening: false))
        } else {
            fallbackImpact(.soft, intensity: 0.32)
        }
    }

    public static func soundWave() {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: 0.22, sharpness: 0.7)])
        } else {
            fallbackImpact(.soft, intensity: 0.22)
        }
    }

    public static func fontSizeStep() {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: 0.48, sharpness: 0.88)])
        } else {
            fallbackSelection()
        }
    }

    public static func success() {
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.42, sharpness: 0.7),
                transient(time: 0.055, intensity: 0.78, sharpness: 0.38)
            ])
        } else {
            fallbackImpact(.medium, intensity: 0.8)
        }
    }

    public static func error() {
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.7, sharpness: 0.12),
                continuous(time: 0.02, duration: 0.09, intensity: 0.38, sharpness: 0.08)
            ])
        } else {
            fallbackImpact(.heavy, intensity: 0.9)
        }
    }

    public static func quizCorrect(streak: Int = 0) {
        SoundFX.correct(streak: streak).play()
        let boost = Float(min(max(streak, 0), 10)) * 0.02
        if supportsCoreHaptics {
            var events: [CHHapticEvent] = [
                transient(time: 0.00, intensity: 0.55 + boost, sharpness: 0.88),
                transient(time: 0.07, intensity: min(1, 0.92 + boost), sharpness: 0.48),
                continuous(time: 0.07, duration: 0.10, intensity: 0.34 + boost, sharpness: 0.3),
                transient(time: 0.17, intensity: 0.36, sharpness: 0.95),
                transient(time: 0.23, intensity: 0.26, sharpness: 1.0)
            ]
            if streak >= 3 {
                events.append(transient(time: 0.29, intensity: 0.3 + boost, sharpness: 1.0))
            }
            let milestone = streak == 5 || (streak >= 10 && streak % 5 == 0)
            if milestone {
                events += [
                    transient(time: 0.36, intensity: 0.7, sharpness: 0.6),
                    transient(time: 0.44, intensity: 1.0, sharpness: 0.3),
                    continuous(time: 0.44, duration: 0.22, intensity: 0.7, sharpness: 0.12)
                ]
            }
            play(events, keepSustain: true, victory: milestone)
        } else {
            fallbackSequence([(0, .light, 0.6), (0.07, .medium, 0.95), (0.18, .light, 0.45)])
        }
    }

    public static func quizAlmost() {
        SoundFX.almost.play()
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.45, sharpness: 0.7),
                transient(time: 0.08, intensity: 0.62, sharpness: 0.42),
                transient(time: 0.18, intensity: 0.22, sharpness: 0.9)
            ])
        } else {
            fallbackSequence([(0, .light, 0.5), (0.08, .medium, 0.7)])
        }
    }

    public static func quizWrong() {
        SoundFX.wrong.play()
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.9, sharpness: 0.1),
                continuous(time: 0.00, duration: 0.12, intensity: 0.55, sharpness: 0.04),
                transient(time: 0.15, intensity: 0.6, sharpness: 0.12),
                continuous(time: 0.15, duration: 0.08, intensity: 0.32, sharpness: 0.04),
                transient(time: 0.26, intensity: 0.28, sharpness: 0.3),
                transient(time: 0.32, intensity: 0.18, sharpness: 0.3)
            ], keepSustain: true)
        } else {
            fallbackSequence([(0, .heavy, 0.9), (0.15, .medium, 0.6), (0.28, .light, 0.35)])
        }
    }

    public static func quizMatch() {
        SoundFX.match.play()
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.5, sharpness: 0.85),
                transient(time: 0.05, intensity: 0.8, sharpness: 0.45),
                transient(time: 0.13, intensity: 0.25, sharpness: 1.0)
            ])
        } else {
            fallbackSequence([(0, .light, 0.55), (0.05, .medium, 0.8)])
        }
    }

    public static func combo(streak count: Int) {
        if supportsCoreHaptics {
            if count >= 7 {
                play([
                    transient(time: 0.00, intensity: 0.42, sharpness: 0.8),
                    transient(time: 0.045, intensity: 0.6, sharpness: 0.62),
                    transient(time: 0.09, intensity: 0.82, sharpness: 0.4)
                ])
            } else if count >= 5 {
                play([
                    transient(time: 0.00, intensity: 0.4, sharpness: 0.75),
                    transient(time: 0.05, intensity: 0.68, sharpness: 0.48)
                ])
            } else {
                play([
                    transient(time: 0.00, intensity: 0.38, sharpness: 0.72),
                    transient(time: 0.045, intensity: 0.58, sharpness: 0.46)
                ])
            }
        } else {
            fallbackImpact(.medium, intensity: 0.8)
        }
    }

    public static func victoryLanding(big: Bool) {
        SoundFX.land.play()
        if supportsCoreHaptics {
            var events: [CHHapticEvent] = [
                transient(time: 0.00, intensity: 1.0, sharpness: 0.35),
                continuous(time: 0.01, duration: big ? 0.32 : 0.2, intensity: big ? 0.7 : 0.5, sharpness: 0.18)
            ]
            if big {
                events.append(transient(time: 0.16, intensity: 0.7, sharpness: 0.7))
                events.append(transient(time: 0.26, intensity: 0.85, sharpness: 0.55))
            }
            play(events, keepSustain: true, victory: true)
        } else {
            fallbackImpact(.heavy, intensity: 1)
        }
    }

    public static func victoryCount(step: Int, of total: Int) {
        SoundFX.tick(step: step, of: total).play()
        let progress = total > 1 ? Float(step) / Float(total) : 1
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: 0.32 + 0.5 * progress, sharpness: 0.9 - 0.3 * progress)])
        } else {
            fallbackImpact(.light, intensity: CGFloat(0.4 + 0.5 * progress))
        }
    }

    public static func victoryFinale() {
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.6, sharpness: 0.8),
                transient(time: 0.07, intensity: 0.8, sharpness: 0.6),
                transient(time: 0.14, intensity: 1.0, sharpness: 0.4),
                continuous(time: 0.15, duration: 0.25, intensity: 0.55, sharpness: 0.2),
                transient(time: 0.42, intensity: 0.6, sharpness: 0.85),
                transient(time: 0.50, intensity: 0.9, sharpness: 0.5),
                transient(time: 0.58, intensity: 1.0, sharpness: 0.3),
                continuous(time: 0.58, duration: 0.3, intensity: 0.75, sharpness: 0.1)
            ], victory: true)
        } else {
            fallbackImpact(.heavy, intensity: 1)
        }
    }

    public static func victorySlam() {
        SoundFX.finish.play()
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 1.0, sharpness: 0.25),
                continuous(time: 0.0, duration: 0.42, intensity: 0.85, sharpness: 0.12),
                transient(time: 0.12, intensity: 0.6, sharpness: 0.6),
                transient(time: 0.22, intensity: 0.45, sharpness: 0.75),
                transient(time: 0.30, intensity: 0.3, sharpness: 0.9),
                transient(time: 0.46, intensity: 0.85, sharpness: 0.3),
                continuous(time: 0.46, duration: 0.18, intensity: 0.55, sharpness: 0.1),
                transient(time: 0.66, intensity: 0.5, sharpness: 0.95),
                transient(time: 0.74, intensity: 0.4, sharpness: 1.0)
            ], victory: true)
        } else {
            fallbackImpact(.heavy, intensity: 1)
        }
    }

    public static func lessonComplete() {
        SoundFX.lessonCard.play()
        if supportsCoreHaptics {
            var events: [CHHapticEvent] = []
            let rollTimes: [TimeInterval] = [0.00, 0.11, 0.20, 0.28, 0.35, 0.41, 0.46, 0.50]
            for (index, time) in rollTimes.enumerated() {
                let step = Float(index) / Float(rollTimes.count - 1)
                events.append(transient(time: time, intensity: 0.25 + 0.4 * step, sharpness: 0.85 - 0.2 * step))
            }
            events += [
                transient(time: 0.60, intensity: 1.0, sharpness: 0.22),
                continuous(time: 0.60, duration: 0.40, intensity: 0.88, sharpness: 0.12),
                transient(time: 0.74, intensity: 0.7, sharpness: 0.6),
                transient(time: 0.86, intensity: 0.55, sharpness: 0.75),
                transient(time: 0.96, intensity: 0.4, sharpness: 0.9),
                transient(time: 1.10, intensity: 0.6, sharpness: 0.5),
                transient(time: 1.16, intensity: 0.8, sharpness: 0.4)
            ]
            play(events, victory: true)
        } else {
            fallbackSequence([
                (0, .light, 0.4), (0.2, .light, 0.55), (0.35, .medium, 0.6), (0.46, .medium, 0.75),
                (0.6, .heavy, 1), (0.8, .medium, 0.6), (1.1, .heavy, 0.85)
            ])
        }
    }

    public static func achievementUnlocked() {
        SoundFX.levelUp.play()
        if supportsCoreHaptics {
            var events: [CHHapticEvent] = [
                continuous(time: 0.00, duration: 0.12, intensity: 0.14, sharpness: 0.2),
                continuous(time: 0.12, duration: 0.12, intensity: 0.28, sharpness: 0.24),
                continuous(time: 0.24, duration: 0.12, intensity: 0.44, sharpness: 0.28),
                continuous(time: 0.36, duration: 0.08, intensity: 0.6, sharpness: 0.3),
                transient(time: 0.44, intensity: 1.0, sharpness: 0.2),
                continuous(time: 0.44, duration: 0.42, intensity: 0.9, sharpness: 0.1)
            ]
            let sparkles: [TimeInterval] = [0.62, 0.70, 0.77, 0.83, 0.88, 0.92]
            for (index, time) in sparkles.enumerated() {
                events.append(transient(time: time, intensity: 0.6 - Float(index) * 0.07, sharpness: 0.95))
            }
            events += [
                transient(time: 1.10, intensity: 0.7, sharpness: 0.5),
                transient(time: 1.17, intensity: 0.95, sharpness: 0.35),
                continuous(time: 1.17, duration: 0.22, intensity: 0.5, sharpness: 0.15)
            ]
            play(events, victory: true)
        } else {
            fallbackSequence([
                (0, .soft, 0.3), (0.2, .light, 0.5), (0.44, .heavy, 1), (0.65, .light, 0.6),
                (0.78, .light, 0.5), (0.9, .light, 0.4), (1.1, .medium, 0.7), (1.17, .heavy, 0.95)
            ])
        }
    }

    public static func dayFilled() {
        SoundFX.sparkle.play()
        if supportsCoreHaptics {
            play([
                continuous(time: 0.00, duration: 0.10, intensity: 0.16, sharpness: 0.2),
                continuous(time: 0.10, duration: 0.10, intensity: 0.32, sharpness: 0.24),
                continuous(time: 0.20, duration: 0.08, intensity: 0.5, sharpness: 0.28),
                transient(time: 0.28, intensity: 0.95, sharpness: 0.3),
                transient(time: 0.40, intensity: 0.6, sharpness: 0.8),
                transient(time: 0.47, intensity: 0.75, sharpness: 0.7)
            ], victory: true)
        } else {
            fallbackSequence([(0, .soft, 0.4), (0.28, .heavy, 0.95), (0.42, .light, 0.6), (0.48, .medium, 0.7)])
        }
    }

    public static func storyReady() {
        SoundFX.sparkle.play()
        if supportsCoreHaptics {
            var events: [CHHapticEvent] = []
            let flips: [TimeInterval] = [0.00, 0.07, 0.13, 0.18, 0.22, 0.25]
            for (index, time) in flips.enumerated() {
                events.append(transient(time: time, intensity: 0.22 + Float(index) * 0.06, sharpness: 0.9))
            }
            events += [
                continuous(time: 0.00, duration: 0.30, intensity: 0.16, sharpness: 0.5),
                transient(time: 0.34, intensity: 1.0, sharpness: 0.28),
                continuous(time: 0.34, duration: 0.30, intensity: 0.7, sharpness: 0.12),
                transient(time: 0.56, intensity: 0.55, sharpness: 0.92),
                transient(time: 0.63, intensity: 0.45, sharpness: 0.96),
                transient(time: 0.69, intensity: 0.35, sharpness: 1.0),
                transient(time: 0.86, intensity: 0.75, sharpness: 0.55)
            ]
            play(events, victory: true)
        } else {
            fallbackSequence([
                (0, .light, 0.4), (0.12, .light, 0.5), (0.22, .light, 0.6),
                (0.34, .heavy, 1), (0.56, .light, 0.6), (0.66, .light, 0.5), (0.86, .medium, 0.75)
            ])
        }
    }

    private static func fallbackSequence(_ steps: [(TimeInterval, UIImpactFeedbackGenerator.FeedbackStyle, CGFloat)]) {
        for step in steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + step.0) {
                fallbackImpact(step.1, intensity: step.2)
            }
        }
    }

    public static func tick() {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: 0.4, sharpness: 0.86)])
        } else {
            fallbackSelection()
        }
    }

    public static func selection() {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: 0.34, sharpness: 0.78)])
        } else {
            fallbackSelection()
        }
    }

    public static func onFire() {
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 1.0, sharpness: 1.0),
                transient(time: 0.055, intensity: 0.88, sharpness: 0.82)
            ])
        } else {
            fallbackImpact(.heavy, intensity: 1)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(55))
                fallbackImpact(.heavy, intensity: 0.85)
            }
        }
    }

    public static func sparkleTick() {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: 0.34, sharpness: 0.74)])
        } else {
            fallbackImpact(.soft, intensity: 0.5)
        }
    }

    public static func sparkle() {
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.22, sharpness: 0.55),
                transient(time: 0.07, intensity: 0.38, sharpness: 0.4),
                transient(time: 0.14, intensity: 0.16, sharpness: 0.72)
            ])
        } else {
            fallbackImpact(.soft, intensity: 0.4)
        }
    }

    public static func softTap() {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: 0.28, sharpness: 0.32)])
        } else {
            fallbackImpact(.soft, intensity: 0.35)
        }
    }

    public static func splash() {
        if supportsCoreHaptics {
            play([
                continuous(time: 0.00, duration: 0.18, intensity: 0.12, sharpness: 0.10),
                transient(time: 0.09, intensity: 0.22, sharpness: 0.94),
                transient(time: 0.154, intensity: 0.20, sharpness: 0.90),
                transient(time: 0.218, intensity: 0.24, sharpness: 0.88),
                transient(time: 0.282, intensity: 0.26, sharpness: 0.86),
                transient(time: 0.346, intensity: 0.28, sharpness: 0.84),
                transient(time: 0.410, intensity: 0.30, sharpness: 0.82),
                transient(time: 0.474, intensity: 0.36, sharpness: 0.70),
                continuous(time: 0.54, duration: 0.28, intensity: 0.20, sharpness: 0.14),
                transient(time: 0.58, intensity: 0.32, sharpness: 0.38),
                transient(time: 0.74, intensity: 0.16, sharpness: 0.92),
                transient(time: 0.92, intensity: 0.20, sharpness: 0.78),
                transient(time: 1.12, intensity: 0.14, sharpness: 0.90)
            ], keepSustain: true)
        } else {
            fallbackImpact(.soft, intensity: 0.28)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                fallbackSelection()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                fallbackSelection()
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.56) {
                fallbackImpact(.soft, intensity: 0.38)
            }
        }
    }

    public static func splashExit() {
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.22, sharpness: 0.28),
                continuous(time: 0.04, duration: 0.22, intensity: 0.26, sharpness: 0.12),
                transient(time: 0.12, intensity: 0.46, sharpness: 0.24)
            ], keepSustain: true)
        } else {
            fallbackImpact(.soft, intensity: 0.28)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                fallbackImpact(.medium, intensity: 0.42)
            }
        }
    }

    public static func buttonPress() {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: 0.4, sharpness: 0.3)])
        } else {
            fallbackImpact(.soft, intensity: 0.45)
        }
    }

    public static func menuTap() {
        softTap()
    }

    public static func open() {
        softTap()
    }

    public static func lightImpact(intensity: CGFloat = 0.6) {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: Float(intensity) * 0.42, sharpness: 0.36)])
        } else {
            fallbackImpact(.soft, intensity: intensity * 0.6)
        }
    }

    public static func mediumImpact(intensity: CGFloat = 0.9) {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: Float(intensity) * 0.5, sharpness: 0.34)])
        } else {
            fallbackImpact(.medium, intensity: intensity * 0.7)
        }
    }

    public static func heavyImpact(intensity: CGFloat = 1.0) {
        if supportsCoreHaptics {
            play([transient(time: 0.00, intensity: min(1, Float(intensity) * 0.68), sharpness: 0.22)])
        } else {
            fallbackImpact(.heavy, intensity: intensity)
        }
    }

    public static func warning() {
        if supportsCoreHaptics {
            play([
                transient(time: 0.00, intensity: 0.5, sharpness: 0.2),
                transient(time: 0.07, intensity: 0.38, sharpness: 0.16)
            ])
        } else {
            fallbackImpact(.rigid, intensity: 0.7)
        }
    }

    public static func celebration() {
        combo(streak: 7)
    }

    public static func encourage() {
        if supportsCoreHaptics {
            play([
                continuous(time: 0.00, duration: 0.20, intensity: 0.16, sharpness: 0.06),
                transient(time: 0.10, intensity: 0.26, sharpness: 0.10),
                continuous(time: 0.24, duration: 0.22, intensity: 0.30, sharpness: 0.08),
                transient(time: 0.36, intensity: 0.40, sharpness: 0.12),
                continuous(time: 0.52, duration: 0.26, intensity: 0.18, sharpness: 0.06)
            ], keepSustain: true)
        } else {
            fallbackImpact(.soft, intensity: 0.45)
        }
    }

    public static func suggestionsArrived() {
        suggestionTask?.cancel()
        guard HapticFeel.current != .off else { return }
        if supportsCoreHaptics {
            play([
                continuous(time: 0.00, duration: 0.22, intensity: 0.22, sharpness: 0.10),
                transient(time: 0.10, intensity: 0.38, sharpness: 0.22),
                continuous(time: 0.20, duration: 0.28, intensity: 0.52, sharpness: 0.14),
                transient(time: 0.34, intensity: 0.62, sharpness: 0.18),
                continuous(time: 0.46, duration: 0.34, intensity: 0.40, sharpness: 0.12),
                transient(time: 0.62, intensity: 0.74, sharpness: 0.16),
                continuous(time: 0.74, duration: 0.28, intensity: 0.24, sharpness: 0.10),
                transient(time: 0.98, intensity: 0.48, sharpness: 0.28)
            ], keepSustain: true)
        } else {
            suggestionTask = Task { @MainActor in
                fallbackImpact(.soft, intensity: 0.45)
                try? await Task.sleep(for: .milliseconds(140))
                if Task.isCancelled { return }
                fallbackImpact(.medium, intensity: 0.7)
                try? await Task.sleep(for: .milliseconds(180))
                if Task.isCancelled { return }
                fallbackImpact(.heavy, intensity: 0.95)
                try? await Task.sleep(for: .milliseconds(220))
                if Task.isCancelled { return }
                fallbackImpact(.medium, intensity: 0.55)
            }
        }
    }

    public static func streak() {
        tick()
    }

    private static func fallbackImpact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat) {
        guard HapticFeel.current != .off else { return }
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred(intensity: intensity)
    }

    private static func fallbackSelection() {
        guard HapticFeel.current != .off else { return }
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }
}
