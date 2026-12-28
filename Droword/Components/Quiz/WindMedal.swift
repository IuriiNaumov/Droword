import SwiftUI

enum MedalMetal {
    case gold
    case silver
    case bronze

    var metal: StickerTone {
        switch self {
        case .gold: return .gold
        case .silver: return .ash
        case .bronze: return .wood
        }
    }

    var ribbons: (StickerTone, StickerTone) {
        switch self {
        case .gold: return (.blue, .pink)
        case .silver: return (.purple, .blue)
        case .bronze: return (.green, .gold)
        }
    }
}

enum VictoryPrize: Equatable {
    case trophy
    case medal(MedalMetal)

    init(correct: Int, total: Int) {
        let percentage = total > 0 ? Int((Double(correct) / Double(total) * 100).rounded()) : 100
        switch percentage {
        case 100: self = .trophy
        case 70...: self = .medal(.gold)
        case 40..<70: self = .medal(.silver)
        default: self = .medal(.bronze)
        }
    }
}

struct VictoryPrizeView: View {
    let prize: VictoryPrize
    var scale: CGFloat = 0.84
    var start: Date = .now
    var tugStart: Date? = nil
    var moving: Bool = true

    var body: some View {
        switch prize {
        case .trophy:
            SwayingTrophy(size: 180 * scale, start: start, moving: moving)
                .frame(width: WindMedal.size.width * scale, height: WindMedal.size.height * scale)
        case .medal(let metal):
            WindMedal(metal: metal, start: start, tugStart: tugStart, moving: moving)
                .scaleEffect(scale)
                .frame(width: WindMedal.size.width * scale, height: WindMedal.size.height * scale)
        }
    }
}

struct WindMedal: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let metal: MedalMetal
    var start: Date = .now
    var tugStart: Date? = nil
    var moving: Bool = true

    static let size = CGSize(width: 240, height: 280)

    var body: some View {
        if reduceMotion || !moving {
            frame(t: 0.6, sinceStart: 10)
        } else {
            TimelineView(.animation) { timeline in
                let since = timeline.date.timeIntervalSince(start)
                let sinceTug = timeline.date.timeIntervalSince(tugStart ?? start)
                frame(t: since, sinceStart: sinceTug, wind: tugStart == nil ? 1 : min(max(sinceTug / 0.6, 0), 1))
            }
        }
    }

    private func frame(t: Double, sinceStart: Double, wind: Double = 1) -> some View {
        let tug = (0..<4).contains(sinceStart) ? 16 * exp(-sinceStart * 2.2) * sin(sinceStart * 7) : 0
        let swing = (sin(t * .pi / 2) * 10 + sin(t * .pi) * 2) * wind + tug
        let spin = sin(t * .pi / 2 + 0.6) * 34 * wind
        let phase = t * 2 * .pi
        let shineX = (t * 0.5).truncatingRemainder(dividingBy: 1)
        let flutter = 7 + (sinceStart >= 0 ? 6 * exp(-sinceStart * 1.5) : 0)
        let (left, right) = metal.ribbons

        return ZStack {
            RibbonStrap(
                topLeft: CGPoint(x: 40, y: 0), topRight: CGPoint(x: 78, y: 0),
                bottomLeft: CGPoint(x: 92, y: 132), bottomRight: CGPoint(x: 118, y: 132),
                phase: phase, amp: flutter
            )
            .fill(left.face)
            RibbonFold(phase: phase, amp: flutter, a: CGPoint(x: 59, y: 0), b: CGPoint(x: 105, y: 132))
                .stroke(left.side.opacity(0.5), lineWidth: 2)

            RibbonStrap(
                topLeft: CGPoint(x: 162, y: 0), topRight: CGPoint(x: 200, y: 0),
                bottomLeft: CGPoint(x: 122, y: 132), bottomRight: CGPoint(x: 148, y: 132),
                phase: phase + 1.3, amp: flutter
            )
            .fill(right.face)
            RibbonFold(phase: phase + 1.3, amp: flutter, a: CGPoint(x: 181, y: 0), b: CGPoint(x: 135, y: 132))
                .stroke(right.side.opacity(0.5), lineWidth: 2)

            RoundedRectangle(cornerRadius: 4)
                .fill(metal.metal.side)
                .frame(width: 34, height: 14)
                .position(x: 120, y: 134)

            disc(shineX: shineX)
                .rotation3DEffect(.degrees(spin), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                .position(x: 120, y: 196)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .rotationEffect(.degrees(swing), anchor: .top)
    }

    private func disc(shineX: Double) -> some View {
        let tone = metal.metal
        return ZStack {
            Circle().fill(tone.side)
            Circle().fill(tone.face).padding(6)
            Circle().strokeBorder(tone.side.opacity(0.7), lineWidth: 3).padding(16)
            MedalQuotes()
                .fill(tone.highlight)
                .frame(width: 40, height: 30)
                .offset(x: 1.2, y: 1.2)
            MedalQuotes()
                .fill(tone.side)
                .frame(width: 40, height: 30)
            Rectangle()
                .fill(.white.opacity(0.5))
                .frame(width: 20, height: 170)
                .rotationEffect(.degrees(24))
                .offset(x: -120 + shineX * 240)
            Rectangle()
                .fill(.white.opacity(0.3))
                .frame(width: 8, height: 170)
                .rotationEffect(.degrees(24))
                .offset(x: -96 + shineX * 240)
        }
        .frame(width: 108, height: 108)
        .compositingGroup()
        .mask(Circle())
    }
}

struct SwayingTrophy: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let size: CGFloat
    var start: Date = .now
    var moving: Bool = true

    var body: some View {
        if reduceMotion || !moving {
            trophy(t: 0)
        } else {
            TimelineView(.animation) { timeline in
                trophy(t: timeline.date.timeIntervalSince(start))
            }
        }
    }

    private func trophy(t: Double) -> some View {
        let sway = sin(t * .pi / 2) * 4
        let shineX = ((t * 0.5) + 0.3).truncatingRemainder(dividingBy: 1)
        return StickerIcon(art: .trophy, size: size)
            .overlay {
                ZStack {
                    Rectangle()
                        .fill(.white.opacity(0.55))
                        .frame(width: size * 0.16, height: size * 1.6)
                    Rectangle()
                        .fill(.white.opacity(0.3))
                        .frame(width: size * 0.06, height: size * 1.6)
                        .offset(x: size * 0.2)
                }
                .rotationEffect(.degrees(24))
                .offset(x: -size + shineX * size * 2)
                .mask(StickerIcon(art: .trophy, size: size))
                .allowsHitTesting(false)
            }
            .rotationEffect(.degrees(sway), anchor: .bottom)
    }
}

private struct RibbonStrap: Shape {
    var topLeft: CGPoint
    var topRight: CGPoint
    var bottomLeft: CGPoint
    var bottomRight: CGPoint
    var phase: Double
    var amp: Double

    func path(in rect: CGRect) -> Path {
        let steps = 24
        func point(_ a: CGPoint, _ b: CGPoint, _ s: Double, _ shift: Double) -> CGPoint {
            let wave = sin(phase + s * 2.4 * .pi) * sin(.pi * s) * amp + shift * sin(.pi * s)
            return CGPoint(x: a.x + (b.x - a.x) * s + wave, y: a.y + (b.y - a.y) * s + wave * 0.15)
        }
        var left: [CGPoint] = []
        var right: [CGPoint] = []
        for i in 0...steps {
            let s = Double(i) / Double(steps)
            left.append(point(topLeft, bottomLeft, s, 0))
            right.append(point(topRight, bottomRight, s, sin(phase * 0.5) * 2))
        }
        var path = Path()
        path.move(to: left[0])
        left.dropFirst().forEach { path.addLine(to: $0) }
        right.reversed().forEach { path.addLine(to: $0) }
        path.closeSubpath()
        return path
    }
}

private struct RibbonFold: Shape {
    var phase: Double
    var amp: Double
    var a: CGPoint
    var b: CGPoint

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for i in 0...24 {
            let s = Double(i) / 24
            let wave = sin(phase + s * 2.4 * .pi) * sin(.pi * s) * amp
            let p = CGPoint(x: a.x + (b.x - a.x) * s + wave, y: a.y + (b.y - a.y) * s)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }
}

private struct MedalQuotes: Shape {
    func path(in rect: CGRect) -> Path {
        let quoteHeight = rect.height
        let quoteWidth = min(quoteHeight * 221 / 346, rect.width / 2.448)
        let gap = quoteWidth * 0.448
        let total = quoteWidth * 2 + gap
        let x = rect.midX - total / 2
        let y = rect.midY - quoteHeight / 2
        var path = QuoteGlyph().path(in: CGRect(x: x, y: y, width: quoteWidth, height: quoteHeight))
        path.addPath(QuoteGlyph().path(in: CGRect(x: x + quoteWidth + gap, y: y, width: quoteWidth, height: quoteHeight)))
        return path
    }
}

#Preview {
    HStack {
        SwayingTrophy(size: 140)
        WindMedal(metal: .gold)
        WindMedal(metal: .bronze)
    }
    .environmentObject(ThemeStore())
}
