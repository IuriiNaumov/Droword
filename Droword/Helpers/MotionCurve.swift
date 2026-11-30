import Foundation

enum MotionCurve {
    static func clamp(_ value: Double) -> Double {
        min(1, max(0, value))
    }

    static func easeOut(_ value: Double) -> Double {
        let x = clamp(value)
        return 1 - pow(1 - x, 3)
    }

    static func easeInOut(_ value: Double) -> Double {
        let x = clamp(value)
        return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }

    static func easeOutBack(_ value: Double) -> Double {
        let x = clamp(value)
        let c1 = 1.70158
        let c3 = c1 + 1
        return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
    }

    static func ramp(_ time: Double, from start: Double, duration: Double) -> Double {
        clamp((time - start) / duration)
    }

    static func noise(_ seed: Double) -> Double {
        let raw = sin(seed) * 43758.5453
        return raw - floor(raw)
    }
}
