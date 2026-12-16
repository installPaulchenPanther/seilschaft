import Foundation

/// Inhalt der App, erzeugt von Scripts/inhalt.py aus den Bergsport-Notizen.
struct Inhalt: Codable {
    var version: Int
    var videos: [String: VideoInfo]
    var notizen: [Notiz]
    var karten: [Karte]
    var clips: [ClipVerweis]

    func notiz(_ id: String) -> Notiz? { notizen.first { $0.id == id } }

    /// Abschnitt mit seiner Notiz, z.B. für Sprünge aus Clips oder der Suche.
    func abschnitt(_ id: String) -> (Notiz, Abschnitt)? {
        for n in notizen {
            if let i = n.introAbschnitt, i.id == id { return (n, i) }
            for g in n.gruppen {
                if let a = g.abschnitte.first(where: { $0.id == id }) { return (n, a) }
            }
        }
        return nil
    }

    func clip(_ id: String) -> ClipVerweis? { clips.first { $0.id == id } }

    /// Alle Clips eines Videos in zeitlicher Reihenfolge.
    func clips(imVideo video: String) -> [ClipVerweis] {
        clips.filter { $0.video == video }.sorted { $0.start < $1.start }
    }
}

struct VideoInfo: Codable, Hashable {
    var titel: String
    var kanal: String
    var dauer: Double
}

struct Notiz: Codable, Identifiable, Hashable {
    var id: String
    var titel: String
    var kurz: String
    var intro: [Block]
    var gruppen: [Gruppe]

    /// Einleitung der Notiz als eigener Abschnitt, damit sie in jeder Liste erreichbar ist.
    var introAbschnitt: Abschnitt? {
        guard !intro.isEmpty else { return nil }
        return Abschnitt(id: id + ".intro", titel: "Worum es geht", ebene: 2, bloecke: intro,
                         clips: intro.flatMap(\.clipIDs))
    }

    /// Alle Checklistenpunkte der Notiz, die abgehakt werden können.
    var checkPunkte: [Punkt] {
        gruppen.flatMap { $0.abschnitte }.flatMap { $0.checkPunkte }
    }
}

struct Gruppe: Codable, Identifiable, Hashable {
    var id: String
    var titel: String
    var abschnitte: [Abschnitt]
    var hatUnter: Bool
}

struct Abschnitt: Codable, Identifiable, Hashable {
    var id: String
    var titel: String
    var ebene: Int
    var bloecke: [Block]
    var clips: [String]

    var checkPunkte: [Punkt] {
        bloecke.filter { $0.typ == .check }.flatMap { $0.punkte ?? [] }.filter { $0.id != nil }
    }

    /// Reiner Text für die Suche.
    var suchText: String {
        ([titel] + bloecke.map(\.suchText)).joined(separator: " ")
    }
}

struct Block: Codable, Hashable {
    enum Typ: String, Codable { case absatz, liste, nummern, tabelle, check }
    var typ: Typ
    var text: String?
    var punkte: [Punkt]?
    var kopf: [String]?
    var zeilen: [[String]]?

    /// Clip-Kennungen aus den Links im Block, in Reihenfolge, ohne Doppelte.
    var clipIDs: [String] {
        var teile: [String] = []
        if let text { teile.append(text) }
        teile += (punkte ?? []).map(\.text)
        teile += (zeilen ?? []).flatMap { $0 }
        var ids: [String] = []
        let muster = try! NSRegularExpression(pattern: #"seil://clip/([A-Za-z0-9_-]+-\d+)"#)
        for t in teile {
            let ns = t as NSString
            for m in muster.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
                let id = ns.substring(with: m.range(at: 1))
                if !ids.contains(id) { ids.append(id) }
            }
        }
        return ids
    }

    var suchText: String {
        var teile: [String] = []
        if let text { teile.append(text) }
        teile += (punkte ?? []).map(\.text)
        teile += (kopf ?? [])
        teile += (zeilen ?? []).flatMap { $0 }
        return Klartext.aus(teile.joined(separator: " "))
    }
}

struct Punkt: Codable, Hashable {
    var text: String
    var ebene: Int
    var id: String?
}

struct Karte: Codable, Identifiable, Hashable {
    var id: String
    var thema: String
    var frage: String
    var antwort: String
    var clips: [String]
}

struct ClipVerweis: Codable, Identifiable, Hashable {
    var id: String
    var video: String
    var start: Int
    var abschnitt: String?
    var text: String?
    var notiz: String?
    var ort: String?

    /// Zeitmarke wie in den Notizen, z.B. "17:34".
    var zeitmarke: String { String(format: "%d:%02d", start / 60, start % 60) }

    /// Link auf YouTube an der Stelle, für den Fall, dass der Clip fehlt und Netz da ist.
    var youtube: URL { URL(string: "https://www.youtube.com/watch?v=\(video)&t=\(start)s")! }
}

/// Interne Links in den Texten: seil://clip/<id> und seil://notiz/<id>.
enum SeilLink: Equatable {
    case clip(String)
    case notiz(String)

    init?(_ url: URL) {
        guard url.scheme == "seil" else { return nil }
        let id = url.lastPathComponent
        switch url.host {
        case "clip": self = .clip(id)
        case "notiz": self = .notiz(id)
        default: return nil
        }
    }
}

enum Klartext {
    /// Entfernt Markdown-Links und Fettdruck, behält den sichtbaren Text.
    static func aus(_ md: String) -> String {
        var s = md.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]+\)"#, with: "$1", options: .regularExpression)
        s = s.replacingOccurrences(of: "**", with: "")
        return s
    }

    /// Vergleich ohne Groß- und Kleinschreibung und ohne Umlaut-Unterschiede.
    static func normal(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_AT"))
    }
}
