import AVFoundation
import Foundation

// Reglerna för att höra på, utan något ljud i sig. Från Duet, där de har provats länge.

/// Orden som har hörts. Taligenkänningen skriver om sig själv hela tiden och börjar ibland om från noll efter en paus.
struct Transcript {
    private var done: [String] = []
    private var starts: [(time: TimeInterval, index: Int)] = []
    private var current: [String] = []
    var words: [String] { done + current }

    private static func bare(_ word: String) -> String { word.lowercased().filter { $0.isLetter || $0.isNumber } }

    mutating func hear(_ text: String, closes: Bool, firstSound: TimeInterval? = nil) {
        let new = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !new.isEmpty else { return }
        if let firstSound, let match = starts.firstIndex(where: { abs($0.time - firstSound) <= 0.12 }) {
            done.removeSubrange(starts[match].index...)
            starts.removeSubrange(match...)
        } else if !done.isEmpty, firstSound == nil || starts.isEmpty {
            let prefix = done.prefix(3).map(Self.bare)
            if new.count >= done.count, new.prefix(prefix.count).map(Self.bare) == prefix {
                done = []
                starts = []
            }
        }
        current = new
        if closes {
            if let firstSound { starts.append((firstSound, done.count)) }
            done += current
            current = []
        }
    }
}

/// Gör ljudstyrkan till 0–1 och anpassar sig efter rummet och hur högt man pratar.
struct Loudness {
    private var quiet = -48.0
    private var loud = -26.0

    mutating func level(rms: Float) -> Double {
        let db = 20 * log10(Double(max(rms, 0.000_001)))
        quiet += (db < quiet ? 0.25 : 0.003) * (db - quiet)
        quiet = min(-34, max(-72, quiet))
        loud = max(db, loud - 0.05, quiet + 18)
        return min(1, max(0, (db - quiet - 6) / (loud - quiet - 6)))
    }
}

/// Skrivs av ljudtråden och läses av fjädern.
final class Level: @unchecked Sendable {
    private let lock = NSLock()
    private var loudness = Loudness()
    private var current = 0.0
    private var off = false

    var value: Double { lock.withLock { current } }
    /// Man har tystat sig själv.
    var muted: Bool {
        get { lock.withLock { off } }
        set { lock.withLock { off = newValue; if newValue { current = 0 } } }
    }
    func reset() { lock.withLock { current = 0; loudness = Loudness() } }
    func hear(_ buffer: AVAudioPCMBuffer) {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
        var sum: Float = 0
        for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
        let rms = (sum / Float(buffer.frameLength)).squareRoot()
        lock.withLock { current = loudness.level(rms: rms) }
    }
}

/// Korta pauser mitt i en mening ska inte räknas som att man har pratat klart.
/// Hur länge det väntar beror på om det man sa låter färdigt.
struct TurnSilence {
    private var last = ""
    /// När det senaste ordet kom.
    private(set) var changed: TimeInterval = 0
    private var sound: TimeInterval = 0
    /// Ord som nästan alltid har en fortsättning.
    private static let open: Set<String> = [
        "och", "men", "eller", "så", "att", "som", "för", "med", "till", "från", "på", "i", "av", "om", "en", "ett", "den", "det", "de", "min", "mitt", "mina",
        "när", "där", "vid", "utan", "innan", "efter", "eftersom", "medan", "typ", "liksom", "alltså", "eh", "öh", "ehm", "hmm", "jag", "vi", "ska", "vill", "kan",
        "är", "har"
    ]
    /// De som inte ens kan sluta en fråga. ”Vad tittar du på?” är färdigt, men inte ”Kan du boka ett?”.
    private static let never: Set<String> = ["och", "men", "eller", "att", "som", "en", "ett", "min", "mitt", "mina", "eftersom", "medan", "typ", "liksom", "alltså", "eh", "öh", "ehm", "hmm"]

    /// Så länge ska det vara stilla.
    static func patience(_ words: String) -> TimeInterval {
        let parts = words.split(whereSeparator: \.isWhitespace)
        let word = (parts.last ?? "").lowercased().filter { $0.isLetter || $0.isNumber }
        if never.contains(word) { return 1.35 }
        if let end = words.last(where: { !$0.isWhitespace }), "?!".contains(end) { return 0.5 }
        if open.contains(word) { return 1.35 }
        // Ett ensamt ord är oftast en början, om det inte är ett svar.
        if parts.count == 1 { return 0.9 }
        return words.hasSuffix(".") ? 0.6 : 0.85
    }

    mutating func ready(_ words: String, level: Double, at time: TimeInterval) -> Bool {
        // Igenkänningen rättar ofta bara stor bokstav och punkt i efterhand. Det är inga nya ord.
        let bare = words.lowercased().filter { $0.isLetter || $0.isNumber }
        if bare != last {
            last = bare
            changed = time
        }
        if level > 0.32 { sound = time }
        guard !bare.isEmpty else { return false }
        let stable = time - changed
        let wait = Self.patience(words)
        return stable >= wait && (time - sound >= wait * 0.75 || stable >= 3.5)
    }
}
