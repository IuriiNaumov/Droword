import AVFoundation

enum AudioSessionGate {
    nonisolated static func activate(
        _ category: AVAudioSession.Category,
        mode: AVAudioSession.Mode = .default,
        options: AVAudioSession.CategoryOptions = [],
        notifyOthers: Bool = false
    ) async throws {
        try await Task.detached(priority: .userInitiated) {
            try AVAudioSession.sharedInstance().setCategory(category, mode: mode, options: options)
        }.value
        if #available(iOS 27.0, *) {
            _ = try await AVAudioSession.sharedInstance().activate(options: [])
        } else {
            try await Task.detached(priority: .userInitiated) {
                try AVAudioSession.sharedInstance().setActive(true, options: notifyOthers ? .notifyOthersOnDeactivation : [])
            }.value
        }
    }

    nonisolated static func setCategory(
        _ category: AVAudioSession.Category,
        mode: AVAudioSession.Mode = .default,
        options: AVAudioSession.CategoryOptions = []
    ) {
        Task.detached(priority: .utility) {
            try? AVAudioSession.sharedInstance().setCategory(category, mode: mode, options: options)
        }
    }

    nonisolated static func makePlayer(data: Data) async throws -> AVAudioPlayer {
        try await Task.detached(priority: .userInitiated) {
            let player = try AVAudioPlayer(data: data)
            player.prepareToPlay()
            return UncheckedPlayer(player: player)
        }.value.player
    }
}

private struct UncheckedPlayer: @unchecked Sendable {
    let player: AVAudioPlayer
}
