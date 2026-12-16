import SwiftUI

/// Eine Notiz als Inhaltsverzeichnis: Gruppen mit Unterabschnitten oder einzelne Abschnitte.
/// Mit Kopfbild als Startseite eines Tabs (mit Suche), ohne Kopfbild als Liste im Blatt.
struct NotizSeite: View {
    @Environment(\.inhalt) private var inhalt
    let notizID: String
    var kopfbild: String?
    @State private var suchText = ""

    var body: some View {
        if let n = inhalt.notiz(notizID) {
            Group {
                if let kopfbild {
                    mitKopf(n, bild: kopfbild)
                } else {
                    liste(n)
                }
            }
            .navigationTitle(n.kurz)
            .navigationDestination(for: Abschnitt.self) { AbschnittSeite(abschnitt: $0) }
        }
    }

    private func mitKopf(_ n: Notiz, bild: String) -> some View {
        let mitUnter = n.gruppen.filter { $0.hatUnter }
        let einzeln = n.gruppen.filter { !$0.hatUnter }
        let anzahl = mitUnter.flatMap(\.abschnitte).count
        let clips = mitUnter.flatMap(\.abschnitte).reduce(0) { $0 + $1.clips.count }
        return KopfSeite(bild: bild, titel: n.kurz,
                         untertitel: anzahl > 0 ? "\(anzahl) \(n.kurz), \(clips) Clips" : nil,
                         suche: $suchText, suchPrompt: "Knoten, Technik, Zahl …") {
            if suchText.isEmpty {
                if !n.intro.isEmpty {
                    Flaeche { BloeckeAnsicht(bloecke: n.intro) }
                        .padding(.top, 8)
                }
                ForEach(mitUnter) { g in
                    Ueberschrift(g.titel)
                    zeilen(g.abschnitte.map { Eintrag(abschnitt: $0, notizID: n.id) })
                }
                if !einzeln.isEmpty {
                    Ueberschrift(mitUnter.isEmpty ? "Inhalt" : "Mehr")
                    zeilen(einzeln.flatMap(\.abschnitte).map { Eintrag(abschnitt: $0, notizID: n.id) })
                }
            } else {
                SuchErgebnisse(suche: suchText)
            }
        }
    }

    private func zeilen(_ eintraege: [Eintrag]) -> some View {
        ZeilenGruppe(daten: eintraege) { e in
            NavigationLink(value: e.abschnitt) {
                AbschnittZeile(abschnitt: e.abschnitt, symbol: NotizSymbol.fuer(e.notizID), pfeil: true)
            }
            .buttonStyle(.plain)
        }
    }

    private func liste(_ n: Notiz) -> some View {
        List {
            if !n.intro.isEmpty {
                Section {
                    BloeckeAnsicht(bloecke: n.intro)
                        .listRowBackground(Theme.surface)
                }
            }
            let einzeln = n.gruppen.filter { !$0.hatUnter }
            let mitUnter = n.gruppen.filter { $0.hatUnter }
            ForEach(mitUnter) { g in
                Section {
                    ForEach(g.abschnitte) { a in
                        NavigationLink(value: a) { AbschnittZeile(abschnitt: a, symbol: NotizSymbol.fuer(n.id)) }
                    }
                } header: { Ueberschrift(g.titel) }
            }
            if !einzeln.isEmpty {
                Section {
                    ForEach(einzeln) { g in
                        ForEach(g.abschnitte) { a in
                            NavigationLink(value: a) { AbschnittZeile(abschnitt: a, symbol: NotizSymbol.fuer(n.id)) }
                        }
                    }
                } header: { Ueberschrift(mitUnter.isEmpty ? "Inhalt" : "Mehr") }
            }
        }
        .seite()
    }
}

/// Ein Abschnitt: großer erster Clip oben, weitere Clips als Leiste, Text in einer weißen Fläche
struct AbschnittSeite: View {
    @Environment(\.inhalt) private var inhalt
    let abschnitt: Abschnitt

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let erster = abschnitt.clips.first, let c = inhalt.clip(erster) {
                    HauptClip(clip: c)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(abschnitt.titel)
                        .font(.title.weight(.bold))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if !abschnitt.clips.isEmpty {
                        Text(abschnitt.clips.count == 1 ? "1 Clip" : "\(abschnitt.clips.count) Clips")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Theme.text.opacity(0.8))
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Theme.surfaceDim, in: Capsule())
                    }
                }
                if abschnitt.clips.count > 1 {
                    ClipLeiste(ids: Array(abschnitt.clips.dropFirst()), breite: 140)
                }
                if !abschnitt.bloecke.isEmpty {
                    Flaeche { BloeckeAnsicht(bloecke: abschnitt.bloecke) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Erster Clip groß im Format 16:9 mit rotem Abspielknopf
struct HauptClip: View {
    @Environment(\.clipWaehlen) private var clipWaehlen
    @Environment(ClipBibliothek.self) private var bibliothek
    let clip: ClipVerweis

    var body: some View {
        Button { clipWaehlen(clip) } label: {
            Color.clear
                .aspectRatio(16 / 9, contentMode: .fit)
                .overlay { Vorschaubild(id: clip.id, symbol: "film") }
                .overlay {
                    ZStack {
                        Circle().fill(Theme.accent).frame(width: 60, height: 60)
                        Image(systemName: bibliothek.video(clip.id) == nil ? "icloud.slash" : "play.fill")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Theme.onAccent)
                            .offset(x: bibliothek.video(clip.id) == nil ? 0 : 2)
                    }
                    .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                }
                .overlay(alignment: .bottomTrailing) {
                    Text(clip.zeitmarke)
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(10)
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
        }
        .buttonStyle(KachelDruck())
        .accessibilityLabel("Clip abspielen ab \(clip.zeitmarke): \(Klartext.aus(clip.text ?? ""))")
    }
}

/// Zeigt Blöcke: Absätze, Listen, Nummern, Tabellen und abhakbare Punkte.
struct BloeckeAnsicht: View {
    let bloecke: [Block]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array(bloecke.enumerated()), id: \.offset) { _, b in
                BlockAnsicht(block: b)
            }
        }
    }
}

struct BlockAnsicht: View {
    @Environment(Speicher.self) private var speicher
    let block: Block

    var body: some View {
        switch block.typ {
        case .absatz:
            MarkdownText(block.text ?? "")
        case .liste, .nummern:
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array((block.punkte ?? []).enumerated()), id: \.offset) { i, p in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        if block.typ == .nummern && p.ebene == 0 {
                            Text("\(nummer(i)).")
                                .font(.body.weight(.bold).monospacedDigit())
                                .foregroundStyle(Theme.accent)
                                .frame(minWidth: 22, alignment: .trailing)
                        } else {
                            Circle().fill(p.ebene == 0 ? Theme.accent : Theme.textMuted)
                                .frame(width: 5, height: 5)
                                .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
                                .frame(minWidth: 22, alignment: .trailing)
                        }
                        MarkdownText(p.text)
                    }
                    .padding(.leading, CGFloat(p.ebene) * 24)
                }
            }
        case .tabelle:
            TabellenAnsicht(kopf: block.kopf ?? [], zeilen: block.zeilen ?? [])
        case .check:
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array((block.punkte ?? []).enumerated()), id: \.offset) { _, p in
                    if let id = p.id {
                        CheckZeile(id: id, text: p.text)
                    } else {
                        MarkdownText(p.text, gedimmt: true)
                            .padding(.leading, 56 + CGFloat(max(0, p.ebene - 1)) * 16)
                            .padding(.bottom, 8)
                    }
                }
            }
        }
    }

    /// Nummer ohne Unterpunkte mitzuzählen
    private func nummer(_ index: Int) -> Int {
        (block.punkte ?? []).prefix(index + 1).filter { $0.ebene == 0 }.count
    }
}

/// Abhakbarer Punkt, Knopf 56 pt groß für Handschuhe
struct CheckZeile: View {
    @Environment(Speicher.self) private var speicher
    let id: String
    let text: String

    var body: some View {
        let an = speicher.hat(id)
        HStack(alignment: .top, spacing: 14) {
            Button {
                withAnimation(Theme.feder) { speicher.umschalten(id) }
            } label: {
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 28, weight: .regular))
                    .foregroundStyle(an ? Theme.success : Theme.borderStark)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: Theme.handschuh, height: Theme.handschuh, alignment: .center)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: an)
            .accessibilityLabel(an ? "Abgehakt" : "Nicht abgehakt")
            .accessibilityValue(Klartext.aus(text))

            MarkdownText(text, gedimmt: an)
                .padding(.top, 16)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, -12)
    }
}

/// Tabellen auf dem Handy als gestapelte Zeilen: links fett, rechts der Rest
struct TabellenAnsicht: View {
    let kopf: [String]
    let zeilen: [[String]]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(zeilen.enumerated()), id: \.offset) { i, z in
                VStack(alignment: .leading, spacing: 4) {
                    MarkdownText("**" + Klartext.aus(z.first ?? "") + "**")
                    ForEach(Array(z.dropFirst().enumerated()), id: \.offset) { j, zelle in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            if kopf.count > 2, j + 1 < kopf.count {
                                Text(Klartext.aus(kopf[j + 1]) + ":")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.textMuted)
                            }
                            MarkdownText(zelle, akzent: kopf.count <= 2)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                if i < zeilen.count - 1 { Rectangle().fill(Theme.border).frame(height: 1) }
            }
        }
        .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous))
    }
}
