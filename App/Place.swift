import CoreLocation
import MapKit

/// Orten där telefonen är, på någon kilometer när. Sidan frågar bara när svaret beror på den ("regnar det i kväll?"),
/// och första gången frågar iOS om lov. Gatan lämnar aldrig telefonen.
@MainActor
final class Place: NSObject, CLLocationManagerDelegate {
    static let shared = Place()

    private lazy var manager: CLLocationManager = {
        let manager = CLLocationManager()
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.delegate = self
        return manager
    }()
    private let choice = Soon<Bool>(), spot = Soon<CLLocation>(), town = Soon<String>()
    private var known: (at: Date, name: String)?
    private var busy = false
    /// Måste finnas kvar medan den frågar, annars avbryts den.
    private var asking: MKReverseGeocodingRequest?

    /// Nil om det inte är tillåtet eller om det dröjer. Frågan skickas ändå, bara utan ort.
    func name() async -> String? {
        if let known, known.at.timeIntervalSinceNow > -1200 { return known.name }
        guard !busy else { return nil }
        busy = true
        defer { busy = false }
        if manager.authorizationStatus == .notDetermined { _ = await choice.wait(60) { manager.requestWhenInUseAuthorization() } }
        guard [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus) else { return nil }
        var here = manager.location
        if (here?.timestamp.timeIntervalSinceNow ?? -.infinity) < -1200 { here = await spot.wait(5) { manager.requestLocation() } ?? here }
        guard let here, let request = MKReverseGeocodingRequest(location: here) else { return nil }
        request.preferredLocale = Locale(identifier: "sv_SE")
        asking = request
        defer { asking = nil }
        let name = await town.wait(4) {
            request.getMapItems { [town] items, _ in
                let item = items?.first, all = item?.addressRepresentations
                town.give(Self.rough(all?.fullAddress(includingRegion: true, singleLine: true), short: item?.address?.shortAddress, city: all?.cityName, region: all?.regionName))
            }
        }
        if let name { known = (.now, name) }
        return name
    }

    /// Stadsdelen, staden och landet, men aldrig gatan. Stadsdelen är det som står precis före staden i adressen.
    nonisolated static func rough(_ full: String?, short: String?, city: String?, region: String?) -> String? {
        var parts: [String] = []
        if let city, !city.isEmpty {
            let all = (full ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            // Står den först, börjar med en siffra eller finns i den korta adressen är det gatan.
            if let at = all.lastIndex(where: { $0.contains(city) }), at > 1, all[at - 1].first?.isLetter == true, !(short ?? "").contains(all[at - 1]) { parts.append(all[at - 1]) }
            parts.append(city)
        }
        if let region, !region.isEmpty, region != city { parts.append(region) }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // iOS berättar också hur det var från början, innan man har valt något.
        guard manager.authorizationStatus != .notDetermined else { return }
        MainActor.assumeIsolated { choice.give(true) }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        MainActor.assumeIsolated { spot.give(last) }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { MainActor.assumeIsolated { spot.give(nil) } }
}

/// Ett svar som kommer när det kommer, men som man bara väntar på en stund. Nil om det inte kom i tid.
@MainActor
final class Soon<Value> {
    private var reply: CheckedContinuation<Value?, Never>?

    func wait(_ seconds: Double, _ begin: () -> Void) async -> Value? {
        give(nil)
        let clock = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { self?.give(nil) }
        }
        defer { clock.cancel() }
        return await withCheckedContinuation { waiting in
            reply = waiting
            begin()
        }
    }

    func give(_ value: Value?) {
        let waiting = reply
        reply = nil
        waiting?.resume(returning: value)
    }
}
