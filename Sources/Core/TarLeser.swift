import Foundation

/// Liest ein unkomprimiertes tar-Archiv (ustar) Stück für Stück und schreibt die Dateien
/// in einen Ordner. Nimmt nur flache Dateinamen aus erlaubten Zeichen an.
enum TarLeser {
    enum Fehler: Error, Equatable {
        case kaputt(String)
    }

    static let blockGroesse = 512

    /// Erlaubte Namen: Clip-Dateien und das Manifest, keine Pfade.
    static func erlaubt(_ name: String) -> Bool {
        name.range(of: #"^[A-Za-z0-9_-]+\.(mp4|jpg|json)$"#, options: .regularExpression) != nil
    }

    /// Entpackt `archiv` nach `ziel`. `fortschritt` bekommt Werte von 0 bis 1.
    /// Rückgabe: Namen der geschriebenen Dateien.
    @discardableResult
    static func entpacke(_ archiv: URL, nach ziel: URL, fortschritt: ((Double) -> Void)? = nil) throws -> [String] {
        let fh = try FileHandle(forReadingFrom: archiv)
        defer { try? fh.close() }
        let gesamt = Double((try? FileManager.default.attributesOfItem(atPath: archiv.path)[.size] as? NSNumber)?.int64Value ?? 1)
        var gelesen: Int64 = 0
        var geschrieben: [String] = []
        try FileManager.default.createDirectory(at: ziel, withIntermediateDirectories: true)

        while true {
            guard let kopf = try fh.read(upToCount: blockGroesse), kopf.count == blockGroesse else {
                if geschrieben.isEmpty { throw Fehler.kaputt("Kein tar-Archiv") }
                break
            }
            gelesen += Int64(blockGroesse)
            if kopf.allSatisfy({ $0 == 0 }) { break }

            let name = text(kopf, 0, 100)
            let praefix = text(kopf, 345, 155)
            let groesse = try oktal(kopf, 124, 12)
            let typ = kopf[kopf.startIndex + 156]
            let polster = (blockGroesse - Int(groesse % Int64(blockGroesse))) % blockGroesse
            let voll = praefix.isEmpty ? name : praefix + "/" + name

            let normaleDatei = typ == 0 || typ == UInt8(ascii: "0")
            if normaleDatei && erlaubt(voll) {
                let datei = ziel.appendingPathComponent(voll)
                let tmp = ziel.appendingPathComponent(voll + ".teil")
                FileManager.default.createFile(atPath: tmp.path, contents: nil)
                let out = try FileHandle(forWritingTo: tmp)
                var rest = groesse
                while rest > 0 {
                    let n = Int(min(rest, 1 << 20))
                    // Je Stück eigener Pool, sonst wächst der Speicher beim 850-MB-Paket bis zum Abbruch
                    let ok = try autoreleasepool { () throws -> Bool in
                        guard let stueck = try fh.read(upToCount: n), stueck.count == n else { return false }
                        try out.write(contentsOf: stueck)
                        return true
                    }
                    guard ok else {
                        try? out.close()
                        try? FileManager.default.removeItem(at: tmp)
                        throw Fehler.kaputt("Archiv endet mitten in \(voll)")
                    }
                    rest -= Int64(n)
                    gelesen += Int64(n)
                    fortschritt?(min(1, Double(gelesen) / gesamt))
                }
                try out.close()
                if FileManager.default.fileExists(atPath: datei.path) { try FileManager.default.removeItem(at: datei) }
                try FileManager.default.moveItem(at: tmp, to: datei)
                geschrieben.append(voll)
            } else {
                try fh.seek(toOffset: fh.offsetInFile + UInt64(groesse))
                gelesen += groesse
            }
            if polster > 0 {
                try fh.seek(toOffset: fh.offsetInFile + UInt64(polster))
                gelesen += Int64(polster)
            }
        }
        fortschritt?(1)
        return geschrieben
    }

    static func text(_ d: Data, _ von: Int, _ laenge: Int) -> String {
        let s = d.startIndex + von
        let bytes = d[s..<(s + laenge)].prefix { $0 != 0 }
        return String(decoding: bytes, as: UTF8.self)
    }

    static func oktal(_ d: Data, _ von: Int, _ laenge: Int) throws -> Int64 {
        let roh = text(d, von, laenge).trimmingCharacters(in: CharacterSet(charactersIn: " \0"))
        if roh.isEmpty { return 0 }
        guard let wert = Int64(roh, radix: 8) else { throw Fehler.kaputt("Größe unlesbar: \(roh)") }
        return wert
    }

    static func oktalText(_ wert: Int, _ stellen: Int) -> String {
        let o = String(wert, radix: 8)
        return String(repeating: "0", count: max(0, stellen - o.count)) + o
    }

    /// Schreibt ein kleines tar-Archiv (für Tests).
    static func baue(_ dateien: [(String, Data)]) -> Data {
        var out = Data()
        for (name, inhalt) in dateien {
            var kopf = Data(count: blockGroesse)
            func setze(_ s: String, _ von: Int) {
                for (i, b) in s.utf8.enumerated() { kopf[von + i] = b }
            }
            setze(name, 0)
            setze("0000644", 100)
            setze("0000000", 108)
            setze("0000000", 116)
            setze(oktalText(inhalt.count, 11), 124)
            setze("00000000000", 136)
            kopf[156] = UInt8(ascii: "0")
            setze("ustar", 257)
            setze("00", 263)
            setze("        ", 148)
            let summe = kopf.reduce(0) { $0 + Int($1) }
            setze(oktalText(summe, 6), 148)
            kopf[154] = 0
            kopf[155] = UInt8(ascii: " ")
            out.append(kopf)
            out.append(inhalt)
            let polster = (blockGroesse - inhalt.count % blockGroesse) % blockGroesse
            out.append(Data(count: polster))
        }
        out.append(Data(count: blockGroesse * 2))
        return out
    }
}
