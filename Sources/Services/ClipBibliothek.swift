import Foundation
import Observation

/// Die importierten Clips. Sie kommen aus dem privaten Paket "Seilschaft Clips.tar" in OneDrive
/// (oder als einzelne Dateien) und liegen danach offline in Application Support/Clips.
@Observable
final class ClipBibliothek {
    struct Manifest: Codable {
        struct Eintrag: Codable, Hashable {
            var id: String
            var video: String
            var start: Double
            var ende: Double
            var titel: String
            var kanal: String
        }
        var version: Int
        var clips: [Eintrag]
    }

    enum Zustand: Equatable {
        case bereit
        case importiert(Double)
        case fertig(Int)
        case fehler(String)
    }

    private(set) var vorhanden: Set<String> = []
    private(set) var manifest: [String: Manifest.Eintrag] = [:]
    var zustand: Zustand = .bereit

    let ordner: URL

    init(ordner: URL? = nil) {
        self.ordner = ordner ?? Speicher.ordner().appendingPathComponent("Clips", isDirectory: true)
        try? FileManager.default.createDirectory(at: self.ordner, withIntermediateDirectories: true)
        var url = self.ordner
        var werte = URLResourceValues()
        werte.isExcludedFromBackup = true
        try? url.setResourceValues(werte)
        neuEinlesen()
    }

    func video(_ id: String) -> URL? {
        vorhanden.contains(id) ? ordner.appendingPathComponent("\(id).mp4") : nil
    }

    func bild(_ id: String) -> URL? {
        let u = ordner.appendingPathComponent("\(id).jpg")
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    func ende(_ id: String) -> Double? { manifest[id]?.ende }

    var groesseMB: Int {
        let dateien = (try? FileManager.default.contentsOfDirectory(at: ordner, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        let bytes = dateien.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        return bytes / 1_000_000
    }

    func neuEinlesen() {
        let dateien = (try? FileManager.default.contentsOfDirectory(atPath: ordner.path)) ?? []
        vorhanden = Set(dateien.filter { $0.hasSuffix(".mp4") }.map { String($0.dropLast(4)) })
        if let d = try? Data(contentsOf: ordner.appendingPathComponent("manifest.json")),
           let m = try? JSONDecoder().decode(Manifest.self, from: d) {
            manifest = Dictionary(m.clips.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        }
    }

    /// Importiert ein tar-Paket oder einzelne mp4/jpg/json-Dateien aus der Dateien-App.
    func importiere(_ urls: [URL]) {
        zustand = .importiert(0)
        let ziel = ordner
        Task.detached(priority: .userInitiated) { [weak self] in
            var anzahl = 0
            var fehler: String?
            for url in urls {
                let zugriff = url.startAccessingSecurityScopedResource()
                defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
                // Datei aus OneDrive erst vollständig laden lassen
                var koordFehler: NSError?
                NSFileCoordinator().coordinate(readingItemAt: url, options: [.withoutChanges], error: &koordFehler) { lokal in
                    do {
                        if lokal.pathExtension.lowercased() == "tar" {
                            let namen = try TarLeser.entpacke(lokal, nach: ziel) { p in
                                Task { @MainActor in self?.zustand = .importiert(p) }
                            }
                            anzahl += namen.filter { $0.hasSuffix(".mp4") }.count
                        } else if TarLeser.erlaubt(lokal.lastPathComponent) {
                            let dest = ziel.appendingPathComponent(lokal.lastPathComponent)
                            try? FileManager.default.removeItem(at: dest)
                            try FileManager.default.copyItem(at: lokal, to: dest)
                            if lokal.pathExtension == "mp4" { anzahl += 1 }
                        }
                    } catch {
                        fehler = "Import fehlgeschlagen: \(error.localizedDescription)"
                    }
                }
                if let koordFehler { fehler = koordFehler.localizedDescription }
            }
            let ergebnis = anzahl
            let meldung = fehler
            await MainActor.run {
                self?.neuEinlesen()
                self?.zustand = meldung.map { .fehler($0) } ?? .fertig(ergebnis)
            }
        }
    }

    func allesLoeschen() {
        let dateien = (try? FileManager.default.contentsOfDirectory(at: ordner, includingPropertiesForKeys: nil)) ?? []
        for d in dateien { try? FileManager.default.removeItem(at: d) }
        neuEinlesen()
        zustand = .bereit
    }
}
