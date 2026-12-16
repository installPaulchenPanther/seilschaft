import SwiftUI

struct Hauptansicht: View {
    @Environment(Navigator.self) private var navigator
    @Environment(\.inhalt) private var inhalt

    var body: some View {
        @Bindable var nav = navigator
        TabView(selection: $nav.tab) {
            NavigationStack { NotizSeite(notizID: "knoten", suche: true) }
                .tabItem { Label("Knoten", systemImage: "point.topleft.down.to.point.bottomright.curvepath") }
                .tag(Navigator.Tab.knoten)
            NavigationStack { TechnikStart() }
                .tabItem { Label("Technik", systemImage: "mountain.2") }
                .tag(Navigator.Tab.technik)
            NavigationStack { ListenStart() }
                .tabItem { Label("Listen", systemImage: "checklist") }
                .tag(Navigator.Tab.listen)
            NavigationStack { LernStart() }
                .tabItem { Label("Lernen", systemImage: "rectangle.on.rectangle.angled") }
                .tag(Navigator.Tab.lernen)
            NavigationStack { ClipsStart() }
                .tabItem { Label("Clips", systemImage: "play.rectangle") }
                .tag(Navigator.Tab.clips)
        }
        .clipBuehne()
        .sheet(item: $nav.notiz) { z in
            NavigationStack {
                NotizSeite(notizID: z.id, suche: false)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Fertig") { navigator.notiz = nil }
                        }
                    }
            }
            .clipBuehne()
        }
    }
}

/// Technik-Tab: Fixpunkte, Fixseilraupe und Hochtouren-Techniken.
struct TechnikStart: View {
    @Environment(\.inhalt) private var inhalt
    @State private var suche = ""

    var body: some View {
        List {
            if suche.isEmpty {
                ForEach(["anker", "fixseil", "technik"], id: \.self) { id in
                    if let n = inhalt.notiz(id) {
                        Section {
                            if let intro = n.introAbschnitt {
                                NavigationLink(value: intro) { AbschnittZeile(abschnitt: intro) }
                            }
                            ForEach(n.gruppen) { g in
                                ForEach(g.abschnitte) { a in
                                    NavigationLink(value: a) { AbschnittZeile(abschnitt: a, gruppe: g.hatUnter ? g.titel : nil) }
                                }
                            }
                        } header: { Ueberschrift(n.kurz) }
                    }
                }
            } else {
                SuchErgebnisse(suche: suche)
            }
        }
        .seite()
        .navigationTitle("Technik")
        .searchable(text: $suche, prompt: "T-Anker, Prusik, 8-10-12 …")
        .navigationDestination(for: Abschnitt.self) { AbschnittSeite(abschnitt: $0) }
    }
}

/// Zeile für einen Abschnitt mit Anzahl der Clips
struct AbschnittZeile: View {
    let abschnitt: Abschnitt
    var gruppe: String?
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(abschnitt.titel)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.text)
                if let gruppe, gruppe != abschnitt.titel {
                    Text(gruppe).font(.footnote).foregroundStyle(Theme.textMuted)
                }
            }
            Spacer(minLength: 8)
            if !abschnitt.clips.isEmpty {
                Label("\(abschnitt.clips.count)", systemImage: "play.fill")
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.accent)
                    .accessibilityLabel("\(abschnitt.clips.count) Clips")
            }
        }
        .frame(minHeight: 44)
        .listRowBackground(Theme.surface)
    }
}

/// Suche über alle Notizen
struct SuchErgebnisse: View {
    @Environment(\.inhalt) private var inhalt
    let suche: String

    var body: some View {
        let q = Klartext.normal(suche)
        let treffer: [(Notiz, Abschnitt)] = inhalt.notizen.flatMap { n in
            ([n.introAbschnitt].compactMap { $0 } + n.gruppen.flatMap { $0.abschnitte })
                .filter { Klartext.normal($0.suchText).contains(q) }.map { (n, $0) }
        }
        if treffer.isEmpty {
            ContentUnavailableView.search(text: suche)
                .listRowBackground(Color.clear)
        } else {
            ForEach(treffer, id: \.1.id) { n, a in
                NavigationLink(value: a) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(a.titel).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                        Text(Ausschnitt.um(suche, in: a.suchText))
                            .font(.subheadline).foregroundStyle(Theme.textMuted).lineLimit(2)
                        Text(n.kurz).font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(Theme.surface)
            }
        }
    }
}

enum Ausschnitt {
    static func um(_ suche: String, in text: String) -> String {
        let n = Klartext.normal(text)
        guard let r = n.range(of: Klartext.normal(suche)) else { return String(text.prefix(120)) }
        let pos = n.distance(from: n.startIndex, to: r.lowerBound)
        let start = max(0, pos - 40)
        let s = text.index(text.startIndex, offsetBy: min(start, text.count))
        let e = text.index(s, offsetBy: min(140, text.distance(from: s, to: text.endIndex)))
        return (start > 0 ? "… " : "") + text[s..<e] + (e < text.endIndex ? " …" : "")
    }
}
