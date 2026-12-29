import Foundation

/// Bilderna på telefonen, så att de visas direkt och utan nät. Servern har dem också, så iOS får rensa här när det blir trångt.
struct Shelf: Sendable {
    let folder: URL

    private func file(_ id: String) -> URL? {
        // Numret kommer från servern och blir ett filnamn.
        id.isEmpty || !id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") } ? nil : folder.appendingPathComponent(id + ".jpg")
    }

    func load(_ id: String) -> Data? { file(id).flatMap { try? Data(contentsOf: $0) } }

    func save(_ id: String, _ data: Data) {
        guard let file = file(id) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS)
        try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #else
        try? data.write(to: file, options: .atomic)
        #endif
    }

    func clear() { try? FileManager.default.removeItem(at: folder) }
}
