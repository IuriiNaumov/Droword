import Foundation

enum IncomingLink: Equatable {
    case sharedWord(SharedWordPayload)
    case sharedList(SharedWordListPayload)
    case extract
    case scan
    case add(word: String)
    case other(host: String)

    static func parse(_ url: URL) -> IncomingLink? {
        if let payload = SharedWordLink.payload(from: url) { return .sharedWord(payload) }
        if let list = SharedWordLink.listPayload(from: url) { return .sharedList(list) }
        guard url.scheme == "droword" else { return nil }
        let host = url.host ?? ""
        switch host {
        case "extract":
            return .extract
        case "scan":
            return .scan
        case "add":
            let word = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "word" })?.value ?? ""
            return .add(word: word.trimmingCharacters(in: .whitespacesAndNewlines))
        case "word", "list":
            return nil
        default:
            return .other(host: host)
        }
    }
}
