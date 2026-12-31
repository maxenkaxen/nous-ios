import AppIntents

/// "Fråga Hugin": svaret kommer direkt, uppläst av Siri eller som text i en genväg, utan att appen öppnas. Frågan ligger sedan som en vanlig chatt.
struct AskHugin: AppIntent {
    static let title: LocalizedStringResource = "Fråga Hugin"
    static let description = IntentDescription("Ställer en fråga och ger svaret direkt.")
    static let supportedModes: IntentModes = .background
    /// Hugin minns saker om den som äger telefonen, så en låst telefon får inget svar.
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Fråga", requestValueDialog: "Vad vill du veta?") var question: String

    static var parameterSummary: some ParameterSummary { Summary("Fråga Hugin \(\.$question)") }

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let answer = await Keys.load()?.ask(question) ?? "Öppna Hugin och koppla ihop den med din server först."
        return .result(value: answer, dialog: "\(answer)")
    }
}

struct TalkToHugin: AppIntent {
    static let title: LocalizedStringResource = "Prata med Hugin"
    static let description = IntentDescription("Öppnar samtalet, så att du kan prata direkt.")
    static let supportedModes: IntentModes = .foreground

    @MainActor func perform() async throws -> some IntentResult {
        Door.enter(.prata)
        return .result()
    }
}

struct NewQuestion: AppIntent {
    static let title: LocalizedStringResource = "Ny fråga till Hugin"
    static let description = IntentDescription("Öppnar en ny fråga med tangentbordet uppe.")
    static let supportedModes: IntentModes = .foreground

    @MainActor func perform() async throws -> some IntentResult {
        Door.enter(.ny)
        return .result()
    }
}

/// Det här kan Siri och Spotlight utan att man ställer in något.
struct HuginShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AskHugin(), phrases: ["Fråga \(.applicationName)", "Ställ en fråga till \(.applicationName)"], shortTitle: "Fråga", systemImageName: "text.bubble")
        AppShortcut(intent: TalkToHugin(), phrases: ["Prata med \(.applicationName)", "Öppna samtalet i \(.applicationName)"], shortTitle: "Prata", systemImageName: "waveform")
        AppShortcut(intent: NewQuestion(), phrases: ["Ny fråga i \(.applicationName)", "Ny chatt i \(.applicationName)"], shortTitle: "Ny fråga", systemImageName: "square.and.pencil")
    }
}

extension Server {
    /// En hel fråga och ett helt svar, gjort för att läsas upp. Siri ger bara en app runt en halv minut,
    /// och hinner svaret inte fram skrivs det klart på servern och kommer som en notis.
    func ask(_ question: String, patience: Double = 24) async -> String {
        struct Asked: Encodable { let id, chat, text: String; let mode = "snabb"; let talk = true, tell = true }
        struct Row: Decodable { struct Answer: Decodable { let text: String }; let sort: String; let svar: Answer? }
        struct Fault: Decodable { let fel: String }
        let ask = Asked(id: UUID().uuidString.lowercased(), chat: UUID().uuidString.lowercased(), text: String(question.prefix(4000)))
        guard let body = try? JSONEncoder().encode(ask) else { return "Jag kunde inte läsa frågan." }
        let work = Task { () -> (String?, Bool, Reply) in
            var answer: String?, heard = false
            let reply = await stream("fragor", String(decoding: body, as: UTF8.self)) { line in
                heard = true
                if let row = try? JSONDecoder().decode(Row.self, from: Data(line.utf8)), row.sort == "klar" { answer = row.svar?.text }
            }
            return (answer, heard, reply)
        }
        let clock = Task {
            try? await Task.sleep(for: .seconds(patience))
            if !Task.isCancelled { work.cancel() }
        }
        let (answer, heard, reply) = await work.value
        clock.cancel()
        if let answer, !answer.isEmpty {
            // Den är läst nu, så det behövs ingen notis om den.
            _ = await http("POST", "last/" + ask.chat, "{}")
            return answer
        }
        if heard { return "Det tar en stund. Du får en notis när svaret är klart." }
        if reply.status == 0 { return "Jag når inte servern. Kolla att Tailscale är på." }
        return (try? JSONDecoder().decode(Fault.self, from: Data(reply.text.utf8)))?.fel ?? "Något gick fel på servern."
    }
}
