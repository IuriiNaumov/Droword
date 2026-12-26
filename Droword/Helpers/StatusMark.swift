import SwiftUI
import UIKit

extension Color {
    var deepTone: Color {
        toned { hue, saturation, brightness, _ in
            (hue, min(saturation * 1.08, 1), brightness * 0.58)
        }
    }

    var inkTone: Color {
        toned { hue, saturation, brightness, isDark in
            isDark
                ? (hue, saturation * 0.55, min(brightness * 1.25 + 0.12, 1))
                : (hue, min(saturation * 1.08, 1), brightness * 0.52)
        }
    }

    private func toned(_ transform: @escaping (CGFloat, CGFloat, CGFloat, Bool) -> (CGFloat, CGFloat, CGFloat)) -> Color {
        let base = UIColor(self)
        return Color(UIColor { traits in
            let resolved = base.resolvedColor(with: traits)
            var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
            guard resolved.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else {
                return resolved
            }
            let out = transform(hue, saturation, brightness, traits.userInterfaceStyle == .dark)
            return UIColor(hue: out.0, saturation: out.1, brightness: out.2, alpha: alpha)
        })
    }
}

struct StatusMark: View {
    enum Kind {
        case correct
        case wrong
        case fixed

        var glyph: String {
            switch self {
            case .correct: return "checkmark"
            case .wrong: return "xmark"
            case .fixed: return "pencil"
            }
        }

        static func from(systemName: String) -> Kind? {
            switch systemName {
            case "checkmark.circle", "checkmark.circle.fill": return .correct
            case "xmark.circle", "xmark.circle.fill": return .wrong
            default: return nil
            }
        }
    }

    let kind: Kind
    let tint: Color
    var size: CGFloat = 22

    var body: some View {
        Circle()
            .fill(tint)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: kind.glyph)
                    .font(.system(size: size * (kind == .wrong ? 0.44 : 0.5), weight: .black))
                    .foregroundStyle(tint.deepTone)
            }
            .accessibilityHidden(true)
    }
}

#Preview {
    VStack(spacing: 16) {
        HStack(spacing: 16) {
            StatusMark(kind: .correct, tint: Color("AccentGreen"))
            StatusMark(kind: .wrong, tint: Color("AccentRed"))
            StatusMark(kind: .correct, tint: Color("AccentGold"))
        }
        AppToastChrome(icon: "checkmark.circle.fill", text: "Nailed it!", tint: Color("AccentGreen"), inset: false)
        AppToastChrome(icon: "xmark.circle.fill", text: "Missed this time. It's «la orilla»", tint: Color("AccentRed"), inset: false)
        AppToastChrome(icon: "checkmark.circle.fill", text: "Counted. Mind the spelling", tint: Color("AccentGold"), inset: false)
    }
    .padding()
    .environmentObject(ThemeStore())
}

func answerValue(hasAnswered: Bool, isThisCorrect: Bool, isSelected: Bool) -> Text {
    guard hasAnswered else { return Text(verbatim: "") }
    if isThisCorrect { return Text("Correct answer") }
    if isSelected { return Text("Wrong answer") }
    return Text(verbatim: "")
}
