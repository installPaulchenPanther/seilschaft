import SwiftUI

struct Hauptansicht: View {
    @Environment(Navigator.self) private var navigator
    @Environment(\.inhalt) private var inhalt

    var body: some View {
        @Bindable var nav = navigator
        TabView(selection: $nav.tab) {
            NavigationStack { NotizSeite(notizID: "knoten", kopfbild: "kopf-knoten") }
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
                NotizSeite(notizID: z.id)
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

/// Symbol je Notiz, wenn ein Abschnitt keinen Clip hat
enum NotizSymbol {
    static func fuer(_ notizID: String?) -> String {
        switch notizID ?? "" {
        case "knoten": "point.topleft.down.to.point.bottomright.curvepath"
        case "anker": "link"
        case "fixseil": "arrow.up.forward"
        case "ausruestung": "backpack"
        case "erstehilfe": "cross.case"
        default: "mountain.2"
        }
    }
}

/// Ein Abschnitt in einer Liste, mit der Gruppe als Unterzeile
struct Eintrag: Identifiable, Hashable {
    var abschnitt: Abschnitt
    var gruppe: String?
    var notizID: String?
    var id: String { abschnitt.id }
}

/// Technik-Tab: Fixpunkte, Fixseilraupe und Hochtouren-Techniken.
struct TechnikStart: View {
    @Environment(\.inhalt) private var inhalt
    @State private var suche = ""

    var body: some View {
        KopfSeite(bild: "kopf-technik", titel: "Technik", untertitel: "Fixpunkte, Fixseilraupe, Seilschaft",
                  suche: $suche, suchPrompt: "T-Anker, Prusik, 8-10-12 …") {
            if suche.isEmpty {
                ForEach(["anker", "fixseil", "technik"], id: \.self) { id in
                    if let n = inhalt.notiz(id) {
                        let eintraege: [Eintrag] = [n.introAbschnitt].compactMap { $0 }.map { Eintrag(abschnitt: $0, notizID: id) }
                            + n.gruppen.flatMap { g in
                                g.abschnitte.map { Eintrag(abschnitt: $0, gruppe: g.hatUnter ? g.titel : nil, notizID: id) }
                            }
                        Ueberschrift(n.kurz)
                        ZeilenGruppe(daten: eintraege) { e in
                            NavigationLink(value: e.abschnitt) {
                                AbschnittZeile(abschnitt: e.abschnitt, gruppe: e.gruppe, symbol: NotizSymbol.fuer(id), pfeil: true)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            } else {
                SuchErgebnisse(suche: suche)
            }
        }
        .navigationTitle("Technik")
        .navigationDestination(for: Abschnitt.self) { AbschnittSeite(abschnitt: $0) }
    }
}

/// Zeile für einen Abschnitt: Bild aus dem ersten Clip, Titel und Anzahl der Clips
struct AbschnittZeile: View {
    let abschnitt: Abschnitt
    var gruppe: String?
    var symbol = "mountain.2"
    /// Eigener Pfeil, wenn die Zeile nicht in einer List steht
    var pfeil = false

    var body: some View {
        HStack(spacing: 12) {
            ZeilenBild(clipID: abschnitt.clips.first, symbol: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(abschnitt.titel)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.text)
                    .multilineTextAlignment(.leading)
                if let unter = unterzeile {
                    Text(unter).font(.subheadline).foregroundStyle(Theme.textMuted).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if pfeil {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.borderStark)
            }
        }
        .padding(.leading, pfeil ? 10 : 0)
        .padding(.trailing, pfeil ? 14 : 0)
        .padding(.vertical, pfeil ? 8 : 4)
        .frame(minHeight: 74)
        .contentShape(Rectangle())
        .listRowBackground(Theme.surface)
        .accessibilityElement(children: .combine)
    }

    private var unterzeile: String? {
        var teile: [String] = []
        if let gruppe, gruppe != abschnitt.titel { teile.append(gruppe) }
        if !abschnitt.clips.isEmpty { teile.append(abschnitt.clips.count == 1 ? "1 Clip" : "\(abschnitt.clips.count) Clips") }
        return teile.isEmpty ? nil : teile.joined(separator: ", ")
    }
}

/// Suche über alle Notizen, als weiße Gruppe unter dem Suchfeld
struct SuchErgebnisse: View {
    @Environment(\.inhalt) private var inhalt
    let suche: String

    private struct Treffer: Identifiable {
        var notiz: Notiz
        var abschnitt: Abschnitt
        var id: String { abschnitt.id }
    }

    var body: some View {
        let q = Klartext.normal(suche)
        let treffer: [Treffer] = inhalt.notizen.flatMap { n in
            ([n.introAbschnitt].compactMap { $0 } + n.gruppen.flatMap { $0.abschnitte })
                .filter { Klartext.normal($0.suchText).contains(q) }.map { Treffer(notiz: n, abschnitt: $0) }
        }
        if treffer.isEmpty {
            ContentUnavailableView.search(text: suche)
                .padding(.top, 24)
        } else {
            Ueberschrift(treffer.count == 1 ? "1 Treffer" : "\(treffer.count) Treffer")
            ZeilenGruppe(daten: treffer) { t in
                NavigationLink(value: t.abschnitt) {
                    HStack(alignment: .top, spacing: 12) {
                        ZeilenBild(clipID: t.abschnitt.clips.first, symbol: NotizSymbol.fuer(t.notiz.id))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(t.abschnitt.titel).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                            Text(Ausschnitt.um(suche, in: t.abschnitt.suchText))
                                .font(.subheadline).foregroundStyle(Theme.textMuted).lineLimit(2)
                            Text(t.notiz.kurz).font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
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
