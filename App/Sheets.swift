import AVFoundation
import EventKitUI
import ImageIO
import MessageUI
import PDFKit
import Photos
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// Telefonens egna blad: menyer, kameran, filerna, mejlet och kalendern. Varje fråga får ett enda svar.
@MainActor
final class Sheets: NSObject {
    struct Item { let text: String; let danger: Bool }

    private let screen: () -> UIViewController?
    /// Svaret på bladet som är öppet.
    private var done: ((Any?) -> Void)?

    init(_ screen: @escaping () -> UIViewController?) { self.screen = screen }

    /// Visar ett blad och väntar på det. Kommer ett nytt innan det förra är klart räknas det förra som avbrutet.
    private func show(_ sheet: UIViewController) async -> Any? {
        guard let screen = screen() else { return nil }
        finish(nil)
        return await withCheckedContinuation { (reply: CheckedContinuation<Any?, Never>) in
            done = { reply.resume(returning: $0) }
            screen.top.present(sheet, animated: true)
        }
    }

    private func finish(_ value: Any?) {
        let reply = done
        done = nil
        reply?(value)
    }

    private func close(_ sheet: UIViewController, _ value: Any?) { sheet.dismiss(animated: true) { self.finish(value) } }

    /// Numret på det man valde.
    func menu(_ title: String, _ items: [Item]) async -> Int? {
        let sheet = UIAlertController(title: title.isEmpty ? nil : title, message: nil, preferredStyle: .actionSheet)
        for (n, item) in items.enumerated() { sheet.addAction(UIAlertAction(title: item.text, style: item.danger ? .destructive : .default) { _ in self.finish(n) }) }
        sheet.addAction(UIAlertAction(title: "Avbryt", style: .cancel) { _ in self.finish(nil) })
        // iOS 26 vill veta var bladet hör hemma.
        if let view = screen()?.view, let place = sheet.popoverPresentationController {
            place.sourceView = view
            place.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 90, width: 1, height: 1)
        }
        return await show(sheet) as? Int
    }

    private func ask(_ title: String, _ message: String?, _ buttons: [String]) async -> Int? {
        let sheet = UIAlertController(title: title, message: message, preferredStyle: .alert)
        for (n, text) in buttons.enumerated() { sheet.addAction(UIAlertAction(title: text, style: .default) { _ in self.finish(n) }) }
        return await show(sheet) as? Int
    }

    private func tell(_ text: String) async { _ = await ask(text, nil, ["Okej"]) }

    // MARK: Bilder och filer

    func attach() async -> [[String: Any]] {
        let camera = UIImagePickerController.isSourceTypeAvailable(.camera)
        let kinds = (camera ? ["Ta en bild"] : []) + ["Välj bild", "Välj fil"]
        guard let pick = await menu("", kinds.map { Item(text: $0, danger: false) }) else { return [] }
        switch kinds[pick] {
        case "Ta en bild": return await shoot()
        case "Välj bild": return await choose()
        default: return await files()
        }
    }

    private func pictures(_ all: [Data]) async -> [[String: Any]] {
        var out: [[String: Any]] = []
        for data in all { if let small = await Shrink.jpeg(data) { out.append(["kind": "bild", "data": small.base64EncodedString()]) } }
        if out.count < all.count { await tell("Bilden gick inte att läsa.") }
        return out
    }

    private func shoot() async -> [[String: Any]] {
        if [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video)) { await tell("Hugin får inte använda kameran. Det går att ändra i Inställningar."); return [] }
        let sheet = UIImagePickerController()
        sheet.sourceType = .camera
        sheet.delegate = self
        guard let data = await show(sheet) as? Data else { return [] }
        return await pictures([data])
    }

    private func choose() async -> [[String: Any]] {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 4
        let sheet = PHPickerViewController(configuration: config)
        sheet.delegate = self
        guard let chosen = await show(sheet) as? [PHPickerResult], !chosen.isEmpty else { return [] }
        var all: [Data] = []
        for item in chosen {
            let data: Data = await withCheckedContinuation { reply in _ = item.itemProvider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in reply.resume(returning: data ?? Data()) } }
            all.append(data)
        }
        return await pictures(all)
    }

    private func files() async -> [[String: Any]] {
        let sheet = UIDocumentPickerViewController(forOpeningContentTypes: [.text, .sourceCode, .json, .pdf, .image], asCopy: true)
        sheet.allowsMultipleSelection = true
        sheet.delegate = self
        guard let urls = await show(sheet) as? [URL] else { return [] }
        var out: [[String: Any]] = []
        for url in urls.prefix(6) {
            if UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true { out += await pictures([(try? Data(contentsOf: url)) ?? Data()]); continue }
            switch Words.read(url) {
            case .success(let text): out.append(["kind": "fil", "name": url.lastPathComponent, "text": text])
            case .failure(let why): await tell("\(url.lastPathComponent) \(why.text)")
            }
        }
        return out
    }

    // MARK: Mejl, kalender och bilder ut ur appen

    func mail(to: [String], subject: String, body: String) async -> String {
        if MFMailComposeViewController.canSendMail() {
            let sheet = MFMailComposeViewController()
            sheet.mailComposeDelegate = self
            sheet.setToRecipients(to)
            sheet.setSubject(subject)
            sheet.setMessageBody(body, isHTML: false)
            return await show(sheet) as? String ?? "avbrutet"
        }
        // En annan mejlapp säger aldrig om det skickades, så då får man svara själv när man är tillbaka.
        guard let url = Self.mailLink(to: to, subject: subject, body: body), await UIApplication.shared.open(url) else { return "saknas" }
        for await _ in NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification).map({ _ in }) { break }
        return await ask("Skickade du mejlet?", nil, ["Ja", "Nej"]) == 0 ? "skickat" : "avbrutet"
    }

    nonisolated static func mailLink(to: [String], subject: String, body: String) -> URL? {
        // I mejllänkar betyder plus just plus, och radbrytningar måste vara kodade.
        func code(_ text: String) -> String { text.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? "" }
        return URL(string: "mailto:" + to.map { code($0).replacingOccurrences(of: "%40", with: "@") }.joined(separator: ",") + "?subject=" + code(subject) + "&body=" + code(body))
    }

    /// Bladet visas av iOS själv, så Hugin ser aldrig resten av kalendern.
    func event(_ title: String, start: Date, end: Date, place: String, notes: String) async -> String {
        let store = EKEventStore(), event = EKEvent(eventStore: store), sheet = EKEventEditViewController()
        (event.title, event.startDate, event.endDate, event.notes) = (title, start, end, notes)
        if !place.isEmpty { event.location = place }
        sheet.eventStore = store
        sheet.event = event
        sheet.editViewDelegate = self
        return await show(sheet) as? String ?? "avbrutet"
    }

    func keep(_ data: Data?) async -> String {
        guard let data else { return "fel" }
        guard [.authorized, .limited].contains(await PHPhotoLibrary.requestAuthorization(for: .addOnly)) else { return "nekad" }
        do {
            try await PHPhotoLibrary.shared().performChanges { PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil) }
            return "sparad"
        } catch { return "fel" }
    }
}

extension Sheets: UIImagePickerControllerDelegate, UINavigationControllerDelegate, PHPickerViewControllerDelegate, UIDocumentPickerDelegate, @preconcurrency MFMailComposeViewControllerDelegate, @preconcurrency EKEventEditViewDelegate {
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { close(picker, (info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.95)) }
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { close(picker, nil) }
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) { close(picker, results) }
    // Filväljaren stänger sig själv.
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { finish(urls) }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish(nil) }
    func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) { close(controller, result == .sent ? "skickat" : "avbrutet") }
    func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) { close(controller, action == .saved ? "sparat" : "avbrutet") }
}

/// Texten i en fil.
enum Words {
    struct Refused: Error { let text: String }
    static let limit = 200_000

    static func read(_ url: URL) -> Result<String, Refused> {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0, text: String?
        if url.pathExtension.lowercased() == "pdf" {
            guard size <= 30_000_000 else { return .failure(Refused(text: "är för stor.")) }
            text = PDFDocument(url: url)?.string.map { String($0.prefix(limit)) }
        } else {
            guard size <= limit else { return .failure(Refused(text: "är för stor. Den får vara högst 200 kB.")) }
            text = try? String(contentsOf: url, encoding: .utf8)
        }
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .failure(Refused(text: "har ingen text som går att läsa.")) }
        return .success(text)
    }
}

/// Gör en bild lagom stor att skicka. Plats och annat som kameran sparar i bilden följer inte med.
enum Shrink {
    /// Större än så här gör inte att Claude ser bättre.
    private static let side = 1568

    static func jpeg(_ data: Data) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary
            guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
            let out = NSMutableData()
            guard let file = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(file, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
            return CGImageDestinationFinalize(file) ? out as Data : nil
        }.value
    }
}
