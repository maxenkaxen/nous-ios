import ActivityKit
import CoreText
import SwiftUI
import UIKit

/// För bygget: visar skärmarna med det påhittade innehållet i `web/demo.js`. Startas med `-demo chatt`, och `-rundtur` bläddrar igenom alla.
@MainActor
enum Demo {
    static let scene = UserDefaults.standard.string(forKey: "demo")
    static let scenes = ["chatt", "chatt.meny", "chatt.sok", "chatt.lage", "chatt.minne", "chatt.andra", "chatt.nyar", "chatt.motiv-fyren", "svar.vantar", "svar", "rost", "rost.paus", "flock", "hugin", "duva", "hack", "gok", "uggla", "skata", "kassan", "kassan.at", "nybot", "andra", "hamta", "gok.val", "dator", "dator.du", "dator.klar"]
    private static let folder = URL.documentsDirectory

    private static func note(_ file: String, _ text: String) { try? Data(text.utf8).write(to: folder.appending(path: file)) }
    private static func has(_ file: String) -> Bool { FileManager.default.fileExists(atPath: folder.appending(path: file).path()) }

    static func run() {
        guard let scene else { return }
        // Simulatorn är långsam att starta, så bygget väntar tills appen säger att den har ritat något.
        Task {
            let began = Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "start"))
            await drawn()
            note("start.txt", began.timeIntervalSince1970 > 0 ? "\(Int(Date().timeIntervalSince(began))) s" : "klar")
            if scene.hasPrefix("on") { return await island(keep: scene == "on.chatt" ? "Chatt" : "Skatan") }
            guard UserDefaults.standard.bool(forKey: "rundtur") else { return }
            for next in scenes {
                Bridge.shared.screen?.scene = next
                try? await Task.sleep(for: .milliseconds(300))
                await drawn()
                try? await Task.sleep(for: .seconds(next == "rost" ? 3.6 : next == "rost.paus" ? 3.4 : ["svar", "chatt.nyar", "chatt.motiv-fyren"].contains(next) ? 3 : 1.6))
                note("vy.txt", next)
                while has("vy.txt") { try? await Task.sleep(for: .milliseconds(100)) }
            }
            faces()
            note("vy.txt", "slut")
        }
    }

    /// Widgetarna går inte att lägga på en hemskärm härifrån, så de ritas som bilder i stället.
    private static func faces() {
        if let font = Bundle.main.url(forResource: "SchibstedGrotesk", withExtension: "ttf", subdirectory: "web/typsnitt") { CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil) }
        func draw(_ name: String, _ wide: Double, _ high: Double, edge: Double, _ face: some View) {
            let picture = ImageRenderer(content: face.foregroundStyle(.white).padding(edge).frame(width: wide, height: high).background(.black))
            picture.scale = 3
            try? picture.uiImage?.pngData()?.write(to: folder.appending(path: "widget-\(name).png"))
        }
        draw("liten", 170, 170, edge: 16, SmallFace())
        draw("bred", 364, 170, edge: 16, WideFace())
        draw("ring-prata", 76, 76, edge: 0, RingFace(door: .prata))
        draw("ring-ny", 76, 76, edge: 0, RingFace(door: .ny))
    }

    /// Väntar tills sidan har ritat en skärm.
    private static func drawn() async {
        for _ in 0..<600 {
            if let web = Bridge.shared.screen?.web, !web.isLoading, (try? await web.evaluateJavaScript("!!document.querySelector('.skarm')")) as? Bool == true { return }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    /// Provar ön och skriver ner om iOS kunde rita den. `keep` står kvar för bilden.
    private static func island(keep: String) async {
        // Ett arbete får bara startas när appen är framme.
        while UIApplication.shared.applicationState != .active { try? await Task.sleep(for: .milliseconds(200)) }
        var lines: [String] = []
        for old in Activity<HuginActivity>.activities { await old.end(nil, dismissalPolicy: .immediate) }
        let works = [("Chatt", Swarm.name, "#F4F4F4", "Tänker"), ("Skatan", "skata", "#7FE0B4", "Öppnar butikens sida")]
        for (title, figure, color, doing) in works.filter({ $0.0 != keep }) + works.filter({ $0.0 == keep }) {
            do {
                let live = try Activity.request(attributes: HuginActivity(chat: "skata", title: title, figure: figure, color: color, since: .now), content: ActivityContent(state: .init(doing: doing), staleDate: nil))
                try? await Task.sleep(for: .seconds(5))
                lines.append("ön, \(title): \(live.activityState)")
                if title != keep { await live.end(nil, dismissalPolicy: .immediate) }
            } catch { lines.append("ön, \(title): \(error)") }
        }
        note("on.txt", lines.joined(separator: "\n"))
    }
}
