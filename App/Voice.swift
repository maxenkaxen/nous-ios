import AVFoundation
@preconcurrency import Speech
import UIKit

/// Samtalet: örat hör en replik i taget, och munnen säger svaret mening för mening. Sidan bestämmer vems tur det är.
@MainActor
final class Voice {
    private let tell: (String, [String: Any]) -> Void
    private let ear = Ear()
    private let mouth = Mouth()
    private var listening: Task<Void, Never>?
    private var beat: Task<Void, Never>?
    private var talking = false
    private var paused = false
    /// Det är användarens tur att prata.
    private var open = false
    /// Meningarna sägs i den ordning de kom. Det som kommer under en paus får vänta.
    private var order: Task<Void, Never>?
    private var round = 0
    private var held: [(id: String, text: String)] = []
    /// Appen lämnades mitt i, så att samtalet kan fortsätta när den öppnas igen.
    private var left = false

    init(_ tell: @escaping (String, [String: Any]) -> Void) {
        self.tell = tell
        mouth.began = { tell("sager", ["id": $0]) }
        mouth.ended = { tell("sagt", ["id": $0]) }
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let kind = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated { if kind == AVAudioSession.InterruptionType.began.rawValue { self?.interrupted() } }
        }
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { [weak self] _ in
            // Hörlurar eller bilen byter ljudväg. Då stannar mikrofonen och måste startas om.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                if let self, self.ear.stalled, !self.paused { self.listen() }
            }
        }
    }

    func answer(_ what: String, id: String, text: String, voice: String?) async -> [String: Any]? {
        if let voice { mouth.voice = voice }
        switch what {
        case "lyssna":
            begin()
            silence()
            open = true
            if let why = await Ear.problem() { return ["why": why] }
            guard talking, open, !paused else { return nil }
            listen()
        case "sag":
            begin()
            hush()
            open = false
            let before = order, now = round
            order = Task {
                await before?.value
                await Ear.speaker()
                guard talking, now == round else { return }
                if paused { held.append((id, text)) } else { mouth.say(id, text) }
            }
        case "tyst": silence()
        case "dov": ear.level.muted = true
        case "hor": ear.level.muted = false
        case "paus":
            paused = true
            hush()
            mouth.pause()
        case "fortsatt": resume()
        case "sluta": end()
        default: break
        }
        return nil
    }

    private func begin() {
        guard !talking else { return }
        talking = true
        paused = false
        ear.level.muted = false
        // Skärmen får inte slockna mitt i ett samtal.
        UIApplication.shared.isIdleTimerDisabled = true
        beat = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if !paused { tell("niva", ["v": mouth.busy ? mouth.level : ear.level.value]) }
                try? await Task.sleep(for: .milliseconds(66))
            }
        }
    }

    private func end() {
        guard talking else { return }
        talking = false
        left = false
        open = false
        beat?.cancel()
        hush()
        silence()
        UIApplication.shared.isIdleTimerDisabled = false
        Ear.release()
    }

    private func hush() {
        listening?.cancel()
        listening = nil
        ear.stop()
    }

    private func silence() {
        round += 1
        held = []
        mouth.stop()
    }

    private func resume() {
        paused = false
        // Var det Hugins tur fortsätter han mitt i meningen, annars lyssnar appen igen.
        mouth.carryOn()
        for (id, text) in held { mouth.say(id, text) }
        held = []
        if open { listen() }
    }

    private func interrupted() {
        guard talking else { return }
        hush()
        silence()
        open = true
        tell("rostfel", ["why": "Något annat tog ljudet. Tryck på Pausa och sedan Fortsätt."])
    }

    func visible(_ on: Bool) {
        guard talking else { return }
        if !on, !paused {
            left = true
            hush()
            mouth.pause()
        } else if on, left {
            left = false
            resume()
        }
    }

    /// Hör en replik. Sidan får orden medan de sägs, och till sist hela repliken.
    private func listen() {
        hush()
        listening = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                do { try await ear.start() } catch {
                    if !Task.isCancelled { tell("rostfel", ["why": "Mikrofonen gick inte att starta. Tryck på Pausa och sedan Fortsätt."]) }
                    return
                }
                let start = ProcessInfo.processInfo.systemUptime
                var silence = TurnSilence(), shown = ""
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(40))
                    if Task.isCancelled { return }
                    let elapsed = ProcessInfo.processInfo.systemUptime - start, text = ear.text
                    if text != shown { shown = text; tell("hor", ["text": text, "slut": false]) }
                    let settled = silence.ready(text, level: ear.level.value, at: elapsed)
                    // Igenkänningen orkar ungefär en minut i taget. Var det tyst börjar den bara om.
                    guard settled || ear.ended || elapsed > 55 else { continue }
                    let said = await ear.finish(settled: settled)
                    if Task.isCancelled { return }
                    guard !said.isEmpty else { break }
                    listening = nil
                    open = false
                    return tell("hor", ["text": said, "slut": true])
                }
                // Slutar igenkänningen direkt, gång på gång, ska telefonen inte snurra.
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
    }
}

/// Mikrofonen och taligenkänningen.
@MainActor
final class Ear {
    private(set) var text = ""
    /// Igenkänningen slutade av sig själv.
    private(set) var ended = false
    let level = Level()
    private var transcript = Transcript()
    // Motorn rörs bara på ljudkön, även om man slutar medan den startar.
    private final class Recording: @unchecked Sendable { var engine: AVAudioEngine? }
    private var recording: Recording?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var session = 0
    /// Motorn stannade av sig själv.
    var stalled: Bool { recording?.engine.map { !$0.isRunning } ?? false }
    private static let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "sv-SE"))
    /// Ljudet startas och stängs här, utanför huvudtråden, så att fjädern aldrig fastnar.
    nonisolated static let queue = DispatchQueue(label: "hugin.ljud", qos: .userInitiated)

    /// Varför det inte går att lyssna, eller nil. Frågar om lov första gången.
    static func problem() async -> String? {
        guard await allowed(), await AVAudioApplication.requestRecordPermission() else { return "Jag får inte lyssna. Slå på mikrofon och taligenkänning för Hugin i Inställningar." }
        guard let recognizer, recognizer.isAvailable else { return "Taligenkänningen svarar inte just nu. Kolla nätet, eller skriv i stället." }
        return nil
    }

    /// Svaret kommer på en egen tråd, så det här får inte höra till huvudtråden.
    nonisolated private static func allowed() async -> Bool {
        await withCheckedContinuation { done in SFSpeechRecognizer.requestAuthorization { done.resume(returning: $0 == .authorized) } }
    }

    func start() async throws {
        stop()
        let current = session
        transcript = Transcript()
        text = ""
        ended = false
        level.reset()
        guard let recognizer = Self.recognizer else { throw CancellationError() }
        let request = SFSpeechAudioBufferRecognitionRequest(), recording = Recording()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        request.taskHint = .dictation
        // Finns språket i telefonen så lämnar ljudet den aldrig.
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        self.request = request
        self.recording = recording
        try await Self.open(recording, request, level)
        guard current == session, !Task.isCancelled else { throw CancellationError() }
        task = recognizer.recognitionTask(with: request, resultHandler: Self.results { [weak self] text, first, closes, ended in
            guard let self, current == self.session else { return }
            if let text {
                self.transcript.hear(text, closes: closes, firstSound: first)
                self.text = self.transcript.words.joined(separator: " ")
            }
            if ended { self.ended = true }
        })
    }

    /// Stänger mikrofonen men väntar in de sista orden. Har orden redan stått stilla är de nästan alltid rätta.
    func finish(settled: Bool) async -> String {
        let current = session
        silence()
        for _ in 0..<(settled ? 24 : 47) where current == session && !ended { try? await Task.sleep(for: .milliseconds(15)) }
        guard current == session else { return "" }
        let said = text
        stop()
        return said
    }

    func stop() {
        session += 1
        silence()
        task?.cancel()
        task = nil
        request = nil
    }

    private func silence() {
        guard let recording else { return }
        self.recording = nil
        level.reset()
        Self.queue.async { [request] in
            recording.engine?.inputNode.removeTap(onBus: 0)
            recording.engine?.stop()
            recording.engine = nil
            request?.endAudio()
        }
    }

    // De här körs utanför huvudtråden och får därför inte höra till den.
    nonisolated private static func session(_ audio: AVAudioSession) throws {
        if audio.category != .playAndRecord { try audio.setCategory(.playAndRecord, mode: .default, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP]) }
        try? audio.setAllowHapticsAndSystemSoundsDuringRecording(true)
        try audio.setActive(true)
    }

    nonisolated private static func open(_ recording: Recording, _ request: SFSpeechAudioBufferRecognitionRequest, _ level: Level) async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    try session(.sharedInstance())
                    let engine = AVAudioEngine(), format = engine.inputNode.outputFormat(forBus: 0)
                    guard format.sampleRate > 0, format.channelCount > 0 else { throw CancellationError() }
                    engine.inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                        guard !level.muted else { return }
                        request.append(buffer)
                        level.hear(buffer)
                    }
                    recording.engine = engine
                    engine.prepare()
                    try engine.start()
                    done.resume()
                } catch { done.resume(throwing: error) }
            }
        }
    }

    /// Så att rösten hörs även när telefonen står på ljudlöst.
    nonisolated static func speaker() async { await withCheckedContinuation { done in queue.async { try? session(.sharedInstance()); done.resume() } } }
    nonisolated static func release() { queue.async { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) } }

    nonisolated private static func results(_ heard: @escaping @MainActor (String?, TimeInterval?, Bool, Bool) -> Void) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in
            let text = result?.bestTranscription.formattedString, first = result?.bestTranscription.segments.first
            let firstSound = (first?.duration ?? 0) > 0 ? first?.timestamp : nil
            let closes = result?.speechRecognitionMetadata != nil || result?.isFinal == true, ended = error != nil || result?.isFinal == true
            Task { @MainActor in heard(text, firstSound, closes, ended) }
        }
    }
}

/// Säger meningarna i tur och ordning med telefonens egna svenska röster.
@MainActor
final class Mouth: NSObject, AVSpeechSynthesizerDelegate {
    var voice = "Saga"
    var began: (String) -> Void = { _ in }
    var ended: (String) -> Void = { _ in }
    private let synthesizer = AVSpeechSynthesizer()
    private var lines: [ObjectIdentifier: String] = [:]
    private var pulse = Date.distantPast

    var busy: Bool { !lines.isEmpty }
    /// Rösten ger ingen ljudstyrka, så varje nytt ord blir en puls som klingar av.
    var level: Double { synthesizer.isPaused ? 0 : 0.18 + 0.72 * exp(-Date().timeIntervalSince(pulse) * 4.5) }

    override init() {
        super.init()
        synthesizer.delegate = self
        synthesizer.usesApplicationAudioSession = true
    }

    /// Saga, Brage och Embla. Finns bara en svensk röst i telefonen får de olika tonläge i stället.
    struct Look: Equatable { var voice: String?; var pitch: Float; var rate: Float }
    struct Known { let id: String; let name: String; let male: Bool; let quality: Int }

    nonisolated static func look(_ name: String, among all: [Known]) -> Look {
        func best(_ fits: (Known) -> Bool) -> Known? { all.filter(fits).max { $0.quality < $1.quality } }
        let saga = best { $0.name.contains("Alva") } ?? best { !$0.male } ?? best { _ in true }
        switch name {
        case "Brage":
            if let man = best({ $0.male }) { return Look(voice: man.id, pitch: 1, rate: 0.48) }
            return Look(voice: saga?.id, pitch: 0.78, rate: 0.48)
        case "Embla":
            if let other = best({ !$0.male && $0.name.prefix(4) != saga?.name.prefix(4) }) { return Look(voice: other.id, pitch: 1, rate: 0.52) }
            return Look(voice: saga?.id, pitch: 1.18, rate: 0.52)
        default: return Look(voice: saga?.id, pitch: 1, rate: 0.5)
        }
    }

    private static func known() -> [Known] {
        AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("sv") && !$0.voiceTraits.contains(.isNoveltyVoice) }
            .map { Known(id: $0.identifier, name: $0.name, male: $0.gender == .male, quality: $0.quality.rawValue) }
    }

    func say(_ id: String, _ text: String) {
        let line = AVSpeechUtterance(string: text), look = Self.look(voice, among: Self.known())
        line.voice = look.voice.flatMap(AVSpeechSynthesisVoice.init(identifier:)) ?? AVSpeechSynthesisVoice(language: "sv-SE")
        line.pitchMultiplier = look.pitch
        line.rate = look.rate
        lines[ObjectIdentifier(line)] = id
        synthesizer.speak(line)
    }

    func stop() {
        lines = [:]
        synthesizer.stopSpeaking(at: .immediate)
        // En pausad röst som stoppas förblir annars pausad för nästa mening.
        if synthesizer.isPaused { synthesizer.continueSpeaking() }
    }

    func pause() { if busy { synthesizer.pauseSpeaking(at: .immediate) } }
    func carryOn() { if busy { synthesizer.continueSpeaking() } }

    private func over(_ line: ObjectIdentifier) { if let id = lines.removeValue(forKey: line) { ended(id) } }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart line: AVSpeechUtterance) {
        let key = ObjectIdentifier(line)
        Task { @MainActor in if let id = self.lines[key] { self.began(id) } }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString range: NSRange, utterance: AVSpeechUtterance) { Task { @MainActor in self.pulse = Date() } }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish line: AVSpeechUtterance) {
        let key = ObjectIdentifier(line)
        Task { @MainActor in self.over(key) }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel line: AVSpeechUtterance) {
        let key = ObjectIdentifier(line)
        Task { @MainActor in self.over(key) }
    }
}
