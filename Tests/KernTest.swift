import Foundation

/// Logik-Tests ohne Xcode-Projekt: Inhalt, Wiederholung, tar-Import, Links.
/// Aufruf: swiftc Sources/Core/*.swift Tests/KernTest.swift -o /tmp/kern && /tmp/kern Resources/inhalt.json
@main
struct KernTest {
    static func main() throws {
        var fehler = 0
        func pruefe(_ b: Bool, _ t: String) { if !b { print("FEHLER:", t); fehler += 1 } }

        // Inhalt aus dem Bundle
        let pfad = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources/inhalt.json"
        let inhalt = try JSONDecoder().decode(Inhalt.self, from: Data(contentsOf: URL(fileURLWithPath: pfad)))
        pruefe(inhalt.notizen.count == 6, "6 Notizen, gefunden \(inhalt.notizen.count)")
        for id in ["knoten", "anker", "fixseil", "technik", "ausruestung", "erstehilfe"] {
            pruefe(inhalt.notiz(id) != nil, "Notiz \(id) fehlt")
        }
        let knoten = inhalt.notiz("knoten")!
        let einzeln = knoten.gruppen.first { $0.titel == "Die Knoten einzeln" }
        pruefe(einzeln?.abschnitte.count == 14, "14 Knoten einzeln")
        let tabelle = knoten.gruppen.first?.abschnitte.first?.bloecke.first { $0.typ == .tabelle }
        pruefe((tabelle?.zeilen?.count ?? 0) >= 16, "Tabelle Welcher Knoten wann")
        pruefe(inhalt.notiz("fixseil")!.gruppen.contains { $0.titel.contains("Mastwurf oben und Mastwurf unten") }, "Kursvariante Fixseil")
        pruefe(inhalt.karten.count >= 50, "Lernkarten: \(inhalt.karten.count)")
        pruefe(Set(inhalt.karten.map(\.id)).count == inhalt.karten.count, "Karten-IDs eindeutig")
        pruefe(inhalt.clips.count >= 150, "Clips: \(inhalt.clips.count)")

        // Jeder Clip-Link im Text zeigt auf einen bekannten Clip
        let clipIDs = Set(inhalt.clips.map(\.id))
        var verweise = 0
        for n in inhalt.notizen {
            for g in n.gruppen {
                for a in g.abschnitte {
                    for c in a.clips { verweise += 1; pruefe(clipIDs.contains(c), "Clip \(c) unbekannt") }
                }
            }
        }
        pruefe(verweise >= 150, "Clip-Verweise in Abschnitten: \(verweise)")

        // Checklisten: IDs eindeutig und stabil
        let haken = inhalt.notizen.flatMap(\.checkPunkte).compactMap(\.id)
        pruefe(haken.count >= 80, "Checklistenpunkte: \(haken.count)")
        pruefe(Set(haken).count == haken.count, "Checklisten-IDs eindeutig")

        // Einleitungen sind als eigener Abschnitt erreichbar
        let fix = inhalt.notiz("fixseil")!
        pruefe(fix.introAbschnitt?.bloecke.count == fix.intro.count && fix.intro.count >= 3, "Einleitung Fixseilraupe vollständig")
        pruefe(inhalt.abschnitt("fixseil.intro") != nil, "Einleitung per ID auffindbar")
        pruefe(Block(typ: .absatz, text: "a [x](seil://clip/abc-12) b [y](seil://clip/abc-12)").clipIDs == ["abc-12"], "Clip-IDs aus Block")

        // Links
        pruefe(SeilLink(URL(string: "seil://clip/XPy-183IoPw-41")!) == .clip("XPy-183IoPw-41"), "Clip-Link")
        pruefe(SeilLink(URL(string: "seil://notiz/knoten")!) == .notiz("knoten"), "Notiz-Link")
        pruefe(SeilLink(URL(string: "https://example.org")!) == nil, "fremder Link")
        pruefe(Klartext.aus("**Mastwurf** [ab 0:41](seil://clip/x-41)") == "Mastwurf ab 0:41", "Klartext")
        pruefe(Klartext.normal("Rücklaufsperre").contains(Klartext.normal("rucklauf")), "Suche ohne Umlaute")
        pruefe(inhalt.clips.first { $0.start == 1054 }?.zeitmarke == "17:34", "Zeitmarke")

        // Wiederholung
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var s = Wiederholung.bewerte(nil, .gut, jetzt: t0)
        pruefe(abs(s.tage - 1) < 0.01, "gut 1 Tag")
        s = Wiederholung.bewerte(s, .gut, jetzt: t0)
        pruefe(abs(s.tage - 3) < 0.01, "gut 3 Tage")
        let s3 = Wiederholung.bewerte(s, .gut, jetzt: t0)
        pruefe(s3.tage > 6 && s3.tage < 9, "gut wächst: \(s3.tage)")
        let n = Wiederholung.bewerte(s3, .nochmal, jetzt: t0)
        pruefe(n.serie == 0 && n.faellig.timeIntervalSince(t0) == 60 && n.leichtigkeit < s3.leichtigkeit, "nochmal")
        pruefe(Wiederholung.bewerte(nil, .leicht, jetzt: t0).tage == 4, "leicht neu 4 Tage")
        pruefe(Wiederholung.dauerText(60) == "1 Min" && Wiederholung.dauerText(86_400 * 3) == "3 Tage", "Dauertext")
        var st = KartenStand(faellig: t0)
        for _ in 0..<40 { st = Wiederholung.bewerte(st, .leicht, jetzt: t0) }
        pruefe(st.tage <= 365, "Obergrenze 1 Jahr")
        let k = Array(inhalt.karten.prefix(5))
        let runde = Wiederholung.runde(karten: k, staende: [k[0].id: Wiederholung.bewerte(nil, .gut, jetzt: t0.addingTimeInterval(-200_000))],
                                       jetzt: t0, neuErlaubt: 2)
        pruefe(runde.count == 3 && runde[0].id == k[0].id, "Runde: fällige zuerst, dann neue bis Limit")

        // tar-Import
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("seil-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        let video = Data((0..<1300).map { UInt8($0 % 251) })
        let tar = TarLeser.baue([("manifest.json", Data("{\"version\":1,\"clips\":[]}".utf8)),
                                 ("abc-12.mp4", video),
                                 ("../boese.mp4", Data("x".utf8)),
                                 ("abc-12.jpg", Data([1, 2, 3]))])
        let archiv = tmp.appendingPathComponent("p.tar")
        try tar.write(to: archiv)
        let ziel = tmp.appendingPathComponent("aus")
        var letzter = 0.0
        let namen = try TarLeser.entpacke(archiv, nach: ziel) { letzter = $0 }
        pruefe(namen.sorted() == ["abc-12.jpg", "abc-12.mp4", "manifest.json"], "tar: Namen \(namen)")
        pruefe((try? Data(contentsOf: ziel.appendingPathComponent("abc-12.mp4"))) == video, "tar: Inhalt gleich")
        pruefe(!FileManager.default.fileExists(atPath: tmp.appendingPathComponent("boese.mp4").path), "tar: kein Pfad nach außen")
        pruefe(letzter == 1, "tar: Fortschritt endet bei 1")
        try Data("kein tar".utf8).write(to: archiv)
        do { _ = try TarLeser.entpacke(archiv, nach: ziel); pruefe(false, "kaputtes tar erkannt") } catch {}
        try? FileManager.default.removeItem(at: tmp)

        // Speicher: Haken und Lernstand überstehen einen Neustart
        let standDatei = FileManager.default.temporaryDirectory.appendingPathComponent("stand-\(UUID().uuidString).json")
        let sp = Speicher(datei: standDatei)
        sp.umschalten("ausruestung.x")
        sp.bewerte(inhalt.karten[0], .gut)
        let neu1 = sp.neuErlaubt()
        let sp2 = Speicher(datei: standDatei)
        pruefe(sp2.hat("ausruestung.x"), "Haken gespeichert")
        pruefe(sp2.kartenStand(inhalt.karten[0].id)?.serie == 1, "Lernstand gespeichert")
        pruefe(sp2.neuErlaubt() == neu1 && neu1 == sp2.stand.neuProTag - 1, "Tageslimit neue Karten")
        sp2.zuruecksetzen(["ausruestung.x"])
        pruefe(!Speicher(datei: standDatei).hat("ausruestung.x"), "Zurücksetzen gespeichert")
        try? FileManager.default.removeItem(at: standDatei)

        print(fehler == 0 ? "Alle Tests grün" : "\(fehler) Fehler")
        if fehler > 0 { exit(1) }
    }
}
