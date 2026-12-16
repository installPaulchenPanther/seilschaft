import SwiftUI

/// Listen-Tab: Packlisten und Können-Checkliste mit Fortschritt
struct ListenStart: View {
    @Environment(\.inhalt) private var inhalt
    @Environment(Speicher.self) private var speicher

    private struct Liste: Identifiable, Hashable {
        var id: String
        var titel: String
        var untertitel: String
        var abschnitte: [Abschnitt]
        var punkte: [String] { abschnitte.flatMap { $0.checkPunkte.compactMap(\.id) } }
    }

    private var listen: [Liste] {
        var l: [Liste] = []
        if let n = inhalt.notiz("ausruestung") {
            l.append(Liste(id: "ausruestung", titel: "Ausrüstung", untertitel: "Packliste Gletscher und Grat",
                           abschnitte: [n.introAbschnitt].compactMap { $0 } + n.gruppen.flatMap(\.abschnitte)))
        }
        if let n = inhalt.notiz("erstehilfe") {
            l.append(Liste(id: "erstehilfe", titel: "Erste-Hilfe-Set", untertitel: "Große und kleine Fassung",
                           abschnitte: [n.introAbschnitt].compactMap { $0 } + n.gruppen.flatMap(\.abschnitte)))
        }
        if let n = inhalt.notiz("technik"), let g = n.gruppen.first(where: { $0.titel.hasPrefix("Können") }) {
            l.append(Liste(id: "koennen", titel: "Können-Checkliste", untertitel: "Was sitzen muss, mit Clips",
                           abschnitte: g.abschnitte))
        }
        return l
    }

    var body: some View {
        List {
            Section {
                ForEach(listen) { l in
                    NavigationLink(value: l) {
                        let fertig = l.punkte.filter { speicher.hat($0) }.count
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(l.titel).font(.headline).foregroundStyle(Theme.text)
                                Spacer()
                                Text("\(fertig) von \(l.punkte.count)")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(fertig == l.punkte.count ? Theme.success : Theme.textMuted)
                            }
                            Text(l.untertitel).font(.subheadline).foregroundStyle(Theme.textMuted)
                            ProgressView(value: Double(fertig), total: Double(max(1, l.punkte.count)))
                                .tint(fertig == l.punkte.count ? Theme.success : Theme.accent)
                        }
                        .padding(.vertical, 8)
                    }
                    .listRowBackground(Theme.surface)
                }
            }
        }
        .seite()
        .navigationTitle("Listen")
        .navigationDestination(for: Liste.self) { l in
            ChecklistenSeite(titel: l.titel, abschnitte: l.abschnitte, punkte: l.punkte)
        }
        .navigationDestination(for: Abschnitt.self) { AbschnittSeite(abschnitt: $0) }
    }
}

struct ChecklistenSeite: View {
    @Environment(Speicher.self) private var speicher
    let titel: String
    let abschnitte: [Abschnitt]
    let punkte: [String]
    @State private var fragen = false

    var body: some View {
        let fertig = punkte.filter { speicher.hat($0) }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(fertig) von \(punkte.count) erledigt")
                        .font(.headline.monospacedDigit()).foregroundStyle(Theme.text)
                    ProgressView(value: Double(fertig), total: Double(max(1, punkte.count)))
                        .tint(fertig == punkte.count ? Theme.success : Theme.accent)
                }
                ForEach(abschnitte) { a in
                    VStack(alignment: .leading, spacing: 12) {
                        if abschnitte.count > 1 { Ueberschrift(a.titel) }
                        BloeckeAnsicht(bloecke: a.bloecke)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .animation(Theme.feder, value: fertig)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(titel)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Zurücksetzen") { fragen = true }
                    .disabled(fertig == 0)
            }
        }
        .confirmationDialog("Alle Haken in \(titel) entfernen?", isPresented: $fragen, titleVisibility: .visible) {
            Button("Zurücksetzen", role: .destructive) { speicher.zuruecksetzen(punkte) }
        } message: {
            Text("Praktisch vor der nächsten Tour.")
        }
    }
}
