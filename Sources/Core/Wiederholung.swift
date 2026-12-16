import Foundation

/// Stand einer Lernkarte für die Wiederholung in wachsenden Abständen (vereinfachtes SM-2).
struct KartenStand: Codable, Hashable {
    var leichtigkeit: Double = 2.5
    var tage: Double = 0
    var serie: Int = 0
    var faellig: Date
    var fehler: Int = 0
    var zuletzt: Date?
}

enum Bewertung: Int, CaseIterable, Codable {
    case nochmal, schwer, gut, leicht

    var titel: String {
        switch self {
        case .nochmal: return "Nochmal"
        case .schwer: return "Schwer"
        case .gut: return "Gut"
        case .leicht: return "Leicht"
        }
    }
}

enum Wiederholung {
    static let minLeichtigkeit = 1.3
    /// "Nochmal" kommt in derselben Runde nach dieser Zeit wieder.
    static let nochmalSekunden: TimeInterval = 60

    /// Neuer Stand nach einer Bewertung. Die Abstände wachsen mit jeder richtigen Antwort.
    static func bewerte(_ alt: KartenStand?, _ b: Bewertung, jetzt: Date) -> KartenStand {
        var s = alt ?? KartenStand(faellig: jetzt)
        s.zuletzt = jetzt
        switch b {
        case .nochmal:
            s.serie = 0
            s.fehler += 1
            s.tage = 0
            s.leichtigkeit = max(minLeichtigkeit, s.leichtigkeit - 0.2)
            s.faellig = jetzt.addingTimeInterval(nochmalSekunden)
            return s
        case .schwer:
            s.tage = s.serie == 0 ? 1 : max(1, s.tage * 1.2)
            s.leichtigkeit = max(minLeichtigkeit, s.leichtigkeit - 0.15)
        case .gut:
            switch s.serie {
            case 0: s.tage = 1
            case 1: s.tage = 3
            default: s.tage = max(s.tage + 1, s.tage * s.leichtigkeit)
            }
        case .leicht:
            s.tage = s.serie == 0 ? 4 : max(s.tage + 2, s.tage * s.leichtigkeit * 1.3)
            s.leichtigkeit += 0.15
        }
        s.tage = min(s.tage, 365)
        s.serie += 1
        s.faellig = jetzt.addingTimeInterval(s.tage * 86_400)
        return s
    }

    /// Vorschau für die Knöpfe: "1 Min", "3 Tage", "2 Mon".
    static func vorschau(_ alt: KartenStand?, _ b: Bewertung, jetzt: Date) -> String {
        let neu = bewerte(alt, b, jetzt: jetzt)
        return dauerText(neu.faellig.timeIntervalSince(jetzt))
    }

    static func dauerText(_ sek: TimeInterval) -> String {
        let tage = sek / 86_400
        if tage < 1 { return "\(max(1, Int((sek / 60).rounded()))) Min" }
        if tage < 30 { let t = Int(tage.rounded()); return t == 1 ? "1 Tag" : "\(t) Tage" }
        if tage < 365 { return "\(Int((tage / 30).rounded())) Mon" }
        return "1 Jahr"
    }

    /// Karten für eine Runde: zuerst fällige, dann neue bis zum Tageslimit.
    static func runde(karten: [Karte], staende: [String: KartenStand], jetzt: Date, neuErlaubt: Int) -> [Karte] {
        let faellig = karten
            .filter { if let s = staende[$0.id] { return s.faellig <= jetzt } else { return false } }
            .sorted { (staende[$0.id]!.faellig) < (staende[$1.id]!.faellig) }
        let neu = karten.filter { staende[$0.id] == nil }.prefix(max(0, neuErlaubt))
        return faellig + neu
    }

    /// Wie gut eine Karte sitzt, für die Übersicht: 0 neu, 1 lernt, 2 sitzt (ab 21 Tagen).
    static func reife(_ s: KartenStand?) -> Int {
        guard let s else { return 0 }
        return s.tage >= 21 ? 2 : 1
    }
}
