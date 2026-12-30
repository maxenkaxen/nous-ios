import UniformTypeIdentifiers
import WebKit

/// Ger webbvyn sidorna ur appen, och bilderna i chattarna från servern. Nyckeln till servern stannar här.
final class Pages: NSObject, WKURLSchemeHandler {
    private var work: [ObjectIdentifier: Task<Void, Never>] = [:]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        let id = ObjectIdentifier(task)
        work[id] = Task { @MainActor in
            let url = task.request.url ?? Screen.home
            let (data, type) = await Self.find(url.path())
            // Har sidan hunnit gå vidare får den inget svar.
            guard !Task.isCancelled else { return }
            work[id] = nil
            let headers = ["Content-Type": type, "Content-Length": String(data?.count ?? 0), "Cache-Control": data != nil && url.path().hasPrefix("/bild/") ? "max-age=86400" : "no-cache"]
            task.didReceive(HTTPURLResponse(url: url, statusCode: data == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: headers)!)
            task.didReceive(data ?? Data())
            task.didFinish()
        }
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) { work.removeValue(forKey: ObjectIdentifier(task))?.cancel() }

    static func find(_ path: String) async -> (Data?, String) {
        if path.hasPrefix("/bild/") {
            let id = String(path.dropFirst(6))
            guard Links.isID(id), let server = Keys.load() else { return (nil, "text/plain") }
            return (await Shelf.photo(id, from: server), "image/jpeg")
        }
        guard let file = file(path) else { return (nil, "text/plain") }
        return (try? Data(contentsOf: file), type(file.pathExtension))
    }

    /// Bara filer inuti web, även om någon skriver en konstig sökväg.
    static func file(_ path: String) -> URL? {
        guard let root = Bundle.main.url(forResource: "web", withExtension: nil)?.standardizedFileURL else { return nil }
        let file = root.appending(path: path.removingPercentEncoding ?? "").standardizedFileURL
        return file.path().hasPrefix(root.path()) && FileManager.default.isReadableFile(atPath: file.path(percentEncoded: false)) ? file : nil
    }

    static func type(_ ending: String) -> String {
        switch ending {
        case "html": "text/html; charset=utf-8"
        case "js": "text/javascript; charset=utf-8"
        case "css": "text/css; charset=utf-8"
        case "ttf": "font/ttf"
        default: "text/plain; charset=utf-8"
        }
    }
}

/// Det som ligger kvar i telefonen: chattarna som sidan sparar, och bilderna. Servern har alltid rätt, det här är kopior.
enum Shelf {
    static let folder = URL.applicationSupportDirectory.appending(path: "hugin")
    private static let photos = URL.cachesDirectory.appending(path: "bilder")

    static func load(_ name: String) -> String? { Links.isID(name) ? try? String(contentsOf: folder.appending(path: name + ".json"), encoding: .utf8) : nil }

    static func save(_ name: String, _ text: String) {
        guard Links.isID(name) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? Data(text.utf8).write(to: folder.appending(path: name + ".json"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    static func photo(_ id: String, from server: Server) async -> Data? {
        let file = photos.appending(path: id + ".jpg")
        if let kept = try? Data(contentsOf: file) { return kept }
        guard let data = await server.photo(id) else { return nil }
        try? FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
        try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return data
    }
}
