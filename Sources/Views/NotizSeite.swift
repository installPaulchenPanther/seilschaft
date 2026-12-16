import SwiftUI

/// Eine Notiz als Inhaltsverzeichnis: Gruppen mit Unterabschnitten oder einzelne Abschnitte.
struct NotizSeite: View {
    @Environment(\.inhalt) private var inhalt
    let notizID: String
    var suche: Bool
    @State private var suchText = ""

    var body: some View {
        if let n = inhalt.notiz(notizID) {
            liste(n)
                .navigationTitle(n.kurz)
                .navigationDestination(for: Abschnitt.self) { AbschnittSeite(abschnitt: $0) }
        }
    }

    @ViewBuilder
    private func liste(_ n: Notiz) -> some View {
        let l = List {
            if suchText.isEmpty {
                if !n.intro.isEmpty {
                    Section {
                        BloeckeAnsicht(bloecke: Array(n.intro.prefix(1)))
                            .listRowBackground(Theme.surface)
                    }
                }
                let einzeln = n.gruppen.filter { !$0.hatUnter }
                let mitUnter = n.gruppen.filter { $0.hatUnter }
                ForEach(mitUnter) { g in
                    Section {
                        ForEach(g.abschnitte) { a in
                            NavigationLink(value: a) { AbschnittZeile(abschnitt: a) }
                        }
                    } header: { Ueberschrift(g.titel) }
                }
                if !einzeln.isEmpty {
                    Section {
                        ForEach(einzeln) { g in
                            ForEach(g.abschnitte) { a in
                                NavigationLink(value: a) { AbschnittZeile(abschnitt: a) }
                            }
                        }
                    } header: { Ueberschrift(mitUnter.isEmpty ? "Inhalt" : "Mehr") }
                }
            } else {
                SuchErgebnisse(suche: suchText)
            }
        }
        .seite()
        if suche {
            l.searchable(text: $suchText, prompt: "Knoten, Technik, Zahl …")
        } else {
            l
        }
    }
}

/// Ein Abschnitt mit Clips oben und dem Text darunter
struct AbschnittSeite: View {
    @Environment(\.inhalt) private var inhalt
    let abschnitt: Abschnitt

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(abschnitt.titel)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                if !abschnitt.clips.isEmpty {
                    ClipLeiste(ids: abschnitt.clips)
                }
                BloeckeAnsicht(bloecke: abschnitt.bloecke)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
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
                            Circle().fill(p.ebene == 0 ? Theme.text : Theme.textMuted)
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

/// Abhakbarer Punkt, ganze Zeile tippbar, 56 pt hoch für Handschuhe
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
                    .foregroundStyle(an ? Theme.success : Theme.textMuted)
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
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(Theme.feder) { speicher.umschalten(id) } }
        }
        .padding(.leading, -12)
    }
}

/// Tabellen auf dem Handy als gestapelte Zeilen: links fett, rechts der Rest
struct TabellenAnsicht: View {
    let kopf: [String]
    let zeilen: [[String]]

    var body: some View {
        Flaeche(padding: 0) {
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
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if i < zeilen.count - 1 { Divider().overlay(Theme.border) }
                }
            }
        }
    }
}
