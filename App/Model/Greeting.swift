import Foundation

/// Hälsningen i en ny chatt. Den följer dagen och klockan och byts från chatt till chatt.
/// Bara tecken som pennan kan skriva, och rader som är korta nog för en smal skärm.
enum Greeting {
    /// Samma chatt får samma hälsning så länge den är tom.
    static func text(_ chat: String, now: Date = .now, calendar: Calendar = .current) -> String {
        let choices = all(now, calendar), n = chat.utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) }
        return choices[Int(n % UInt64(choices.count))]
    }

    static let always = [
        "Vad behöver du\nhjälp med?", "Vad funderar\ndu på?", "Vad är du\nnyfiken på?", "Var ska vi\nbörja?", "Fråga mig\nnågot svårt.",
        "Vad snurrar\ni huvudet?", "Vad ska vi\nlista ut?", "Berätta,\njag lyssnar."
    ]

    /// Det som passar just nu. Stunden på dagen väger lika tungt som allt annat tillsammans.
    static func all(_ now: Date, _ calendar: Calendar) -> [String] {
        let part = calendar.dateComponents([.month, .day, .weekday, .hour], from: now), hour = part.hour ?? 12
        switch (part.month ?? 0, part.day ?? 0) {
        case (12, 24), (12, 25), (12, 26): return ["God jul!\nVad önskar du?", "God jul!\nVad funderar du på?"]
        case (12, 31): return ["Gott nytt år!\nVad ska vi fira?", "Sista dagen!\nVad hinner vi?"]
        case (1, 1): return ["Gott nytt år!\nVar börjar vi?", "Nytt år,\nnya frågor."]
        default: break
        }
        let moment = switch hour {
        case 5..<10: ["God morgon!\nVad händer i dag?", "Kaffe först,\nsedan frågor?", "Ny dag.\nVar börjar vi?", "Sovit gott?\nJag är redo."]
        case 10..<14: ["Hur går\ndagen?", "Vad gör vi\nföre lunch?", "Vad kan jag ta\nhand om åt dig?"]
        case 14..<18: ["God eftermiddag!\nVad gör vi nu?", "Hur går\ndagen?", "En sista grej\nför i dag?"]
        case 18..<23: ["God kväll!\nVad tänker du på?", "Hur var\ndin dag?", "Lugn kväll?\nFråga på."]
        default: ["Vaken än?\nJag med.", "Kan du inte\nsova?", "Så här sent?\nBerätta."]
        }
        // Hos Apple är söndag dag 1.
        let day: [String] = switch part.weekday {
        case 2 where hour >= 5 && hour < 12: ["Måndag igen.\nVi klarar det."]
        case 6 where hour >= 12: ["Äntligen fredag!\nVad händer?"]
        case 7 where hour >= 5: ["Lördag!\nVad hittar vi på?"]
        case 1 where hour >= 5 && hour < 20: ["Lugn söndag?\nVad undrar du?"]
        default: []
        }
        let fits = (hour >= 10 && hour < 12 ? moment : moment.filter { !$0.contains("lunch") }) + day
        return always + (0..<always.count).map { fits[$0 % fits.count] }
    }
}
