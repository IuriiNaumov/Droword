import Foundation
import NaturalLanguage
import Vision
import UIKit

enum ContextFinder {
    static let maxLength = 220

    static func sentence(for word: String, forms: [String] = [], in text: String, excluding example: String? = nil) -> String? {
        let source = text.replacingOccurrences(of: "\n", with: " ")
        guard !source.isEmpty else { return nil }
        let candidates = ([word] + forms)
            .map { fold($0) }
            .filter { !$0.isEmpty }
        guard !candidates.isEmpty else { return nil }
        let skipped = example.map { fold($0) }
        let stems = candidates.map { stem(of: $0) }.filter { $0.count >= 4 }

        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = source
        var found: String?
        tokenizer.enumerateTokens(in: source.startIndex..<source.endIndex) { range, _ in
            let sentence = source[range]
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "  ", with: " ")
            guard sentence.count >= word.count + 6, sentence.count <= maxLength else { return true }
            let folded = fold(sentence)
            guard folded != skipped else { return true }
            let hit = candidates.contains { folded.contains($0) }
                || stems.contains { stem in folded.split(separator: " ").contains { $0.hasPrefix(stem) } }
            if hit {
                found = sentence
                return false
            }
            return true
        }
        return found
    }

    static func recognizeText(in image: UIImage) async -> String {
        guard let cgImage = image.cgImage else { return "" }
        let orientation = cgOrientation(image.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
            guard (try? handler.perform([request])) != nil else { return "" }
            let lines = request.results?.compactMap { $0.topCandidates(1).first?.string } ?? []
            return lines.joined(separator: " ")
        }.value
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.letters.union(.decimalDigits).union(.whitespaces).inverted)
            .joined()
            .split(separator: " ")
            .joined(separator: " ")
    }

    private static func stem(of word: String) -> String {
        let last = word.split(separator: " ").last.map(String.init) ?? word
        guard last.count > 5 else { return last }
        return String(last.prefix(last.count - 2))
    }

    private static func cgOrientation(_ orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
