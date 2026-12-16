import Foundation
import Observation

/// Lernstand und abgehakte Punkte. Liegt als JSON in Application Support und bleibt offline.
@Observable
final class Speicher {
    struct Stand: Codable {
        var haken: Set<String> = []
        var karten: [String: KartenStand] = [:]
        var neuDatum: String = ""
        var neuAnzahl: Int = 0
        var neuProTag: Int = 15
    }

    private(set) var stand = Stand()
    private let datei: URL

    init(datei: URL? = nil) {
        self.datei = datei ?? Speicher.ordner().appendingPathComponent("stand.json")
        if let d = try? Data(contentsOf: self.datei), let s = try? JSONDecoder().decode(Stand.self, from: d) {
            stand = s
        }
    }

    static func ordner() -> URL {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Seilschaft", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func sichern() {
        do {
            let d = try JSONEncoder().encode(stand)
            try d.write(to: datei, options: .atomic)
        } catch {
            assertionFailure("Stand nicht gespeichert: \(error)")
        }
    }

    // MARK: Checklisten

    func hat(_ id: String) -> Bool { stand.haken.contains(id) }

    func umschalten(_ id: String) {
        if stand.haken.contains(id) { stand.haken.remove(id) } else { stand.haken.insert(id) }
        sichern()
    }

    func zuruecksetzen(_ ids: [String]) {
        stand.haken.subtract(ids)
        sichern()
    }

    // MARK: Lernkarten

    func kartenStand(_ id: String) -> KartenStand? { stand.karten[id] }

    private static let tag: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    /// Wie viele neue Karten heute noch kommen dürfen.
    func neuErlaubt(jetzt: Date = .now) -> Int {
        let heute = Speicher.tag.string(from: jetzt)
        return stand.neuDatum == heute ? max(0, stand.neuProTag - stand.neuAnzahl) : stand.neuProTag
    }

    func bewerte(_ karte: Karte, _ b: Bewertung, jetzt: Date = .now) {
        let warNeu = stand.karten[karte.id] == nil
        stand.karten[karte.id] = Wiederholung.bewerte(stand.karten[karte.id], b, jetzt: jetzt)
        if warNeu {
            let heute = Speicher.tag.string(from: jetzt)
            if stand.neuDatum != heute { stand.neuDatum = heute; stand.neuAnzahl = 0 }
            stand.neuAnzahl += 1
        }
        sichern()
    }

    func setzeNeuProTag(_ n: Int) {
        stand.neuProTag = max(1, min(60, n))
        sichern()
    }

    func lernstandLoeschen() {
        stand.karten = [:]
        stand.neuAnzahl = 0
        sichern()
    }
}
