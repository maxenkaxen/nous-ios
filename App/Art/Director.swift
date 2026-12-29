import Foundation

/// Vad som ska ritas just nu, och var.
struct Cue: Equatable {
    var motif: Motif
    var frame: Frame
    var touch = false
    /// Börjar som en krumelur och ritas sedan streck för streck, i stället för att formas om ur förra motivet.
    var written = false
}

/// Håller reda på när motiven byttes och flyttades. Allt annat räknas fram ur tiden i varje bildruta.
struct Director {
    private var now: Cue?
    private var was: Cue?
    private var start = Date.now
    private var born = Date.now
    private var changed = Date.now
    private var hidden: Date?
    private var from: Frame?
    private var moved = Date.now
    /// Motivet som tonar bort medan ett nytt ritas.
    private var gone: (cue: Cue, at: Date)?
    /// När pennan började krumelura. Nil när motivet ritas direkt, till exempel när lyktan tar över efter tänkaren.
    private var doodled: Date?

    /// Så länge krumelurar pennan. Snabba svar hinner komma innan, och då behövs ingen tänkare.
    static let doodling = 1.1
    /// Så lång tid tar det sedan att rita motivet.
    static let writing = 1.6

    mutating func show(_ cue: Cue?, at date: Date) {
        guard let cue else {
            if hidden == nil { hidden = date }
            return
        }
        guard let old = now, hidden == nil else {
            (now, was, hidden, from, gone) = (cue, nil, nil, nil, nil)
            write(cue, at: date)
            return
        }
        if old.motif != cue.motif, cue.written {
            (was, from) = (nil, nil)
            if doodled != nil, date < born {
                // Krumeluren är i gång och blir det nya motivet i stället, redan nu.
                (born, changed) = (date, date)
            } else {
                gone = (old, date)
                if old.written { (doodled, born, changed) = (nil, date, date) } else { write(cue, at: date) }
            }
        } else if old.motif != cue.motif || old.touch != cue.touch {
            (was, changed) = (old, date)
            // Omformningen flyttar redan linjerna till den nya platsen.
            from = nil
        } else if old.frame != cue.frame {
            // Samma motiv på en ny plats, till exempel när tangentbordet kommer upp: glid dit.
            (from, moved) = (place(at: date), date)
        }
        now = cue
    }

    private mutating func write(_ cue: Cue, at date: Date) {
        doodled = cue.written ? date : nil
        born = cue.written ? date.addingTimeInterval(Self.doodling) : date
        changed = born
    }

    private func place(at date: Date) -> Frame? {
        guard let now, let from else { return now?.frame }
        let m = Ease.smooth(date.timeIntervalSince(moved) / 0.35)
        return Frame(x: Ease.lerp(from.x, now.frame.x, m), y: Ease.lerp(from.y, now.frame.y, m), width: Ease.lerp(from.width, now.frame.width, m))
    }

    /// Det gamla motivet på väg bort, och det nya.
    func scenes(at date: Date, calm: Bool, thickness: Double) -> [ArtScene] {
        var out: [ArtScene] = []
        if let gone, !calm {
            let fade = 1 - date.timeIntervalSince(gone.at) / 0.4
            if fade > 0 {
                var scene = ArtScene(motif: gone.cue.motif, frame: gone.cue.frame, opacity: fade, thickness: thickness)
                scene.moment = Moment(time: date.timeIntervalSince(start), open: 1, touch: gone.cue.touch ? 1 : nil)
                out.append(scene)
            }
        }
        if let scene = scene(at: date, calm: calm, thickness: thickness) { out.append(scene) }
        return out
    }

    private func scene(at date: Date, calm: Bool, thickness: Double) -> ArtScene? {
        guard let now else { return nil }
        let fade = hidden.map { 1 - date.timeIntervalSince($0) / 0.35 } ?? 1
        guard fade > 0, !(calm && hidden != nil) else { return nil }
        var scene = ArtScene(motif: now.motif, frame: calm ? now.frame : place(at: date) ?? now.frame, opacity: fade, thickness: thickness)
        if calm {
            scene.moment = Moment(time: 1, open: 1, touch: now.touch ? 1 : nil)
            return scene
        }
        // Kom svaret medan pennan krumelurade blir det ingen tänkare. Krumeluren rätas ut och försvinner.
        let at = hidden.map { min($0, date) } ?? date
        if let doodled, at < born {
            scene.motif = .doodle
            scene.show = date.timeIntervalSince(doodled) / 0.45
            scene.moment = Moment(time: date.timeIntervalSince(start), open: fade)
            return scene
        }
        let since = date.timeIntervalSince(changed)
        scene.show = date.timeIntervalSince(born) / (now.written ? Self.writing : 1.5)
        scene.moment = Moment(time: date.timeIntervalSince(start), open: (since - (was == nil ? 0.2 : 0.5)) / 1.7, touch: now.touch ? Ease.clamp(since / 0.45) : nil)
        if now.written {
            scene.spread = 2.4
            if doodled != nil {
                scene.previous = (.doodle, scene.frame, nil)
                scene.progress = since / 0.9
                scene.grows = true
            }
        }
        if let was {
            scene.previous = (was.motif, was.frame, was.touch ? 1 : nil)
            scene.progress = since / 1.25
            scene.grows = false
        }
        return scene
    }
}
