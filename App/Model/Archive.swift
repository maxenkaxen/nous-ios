import Foundation

/// Chattarna på telefonen, så att de går att läsa utan nät. Servern har alltid rätt; det här är en kopia.
struct Archive: Sendable {
    struct Saved: Codable, Sendable {
        var overview: Overview
        var messages: [String: [Message]]
    }

    let folder: URL
    private var file: URL { folder.appendingPathComponent("chattar.json") }

    init(folder: URL) { self.folder = folder }

    func load() -> Saved? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? Wire.decoder.decode(Saved.self, from: data)
    }

    func save(_ overview: Overview, _ messages: [String: [Message]]) {
        guard let data = try? Wire.encoder.encode(Saved(overview: overview, messages: messages)) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS)
        // Låst tills telefonen har låsts upp en första gång efter en omstart.
        try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try? data.write(to: file, options: .atomic)
        #endif
    }

    func clear() { try? FileManager.default.removeItem(at: file) }
}
