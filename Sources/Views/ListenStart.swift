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
        KopfSeite(bild: "kopf-listen", titel: "Listen", untertitel: "Packlisten und Können") {
            Ueberschrift("Abhaken vor der Tour")
            ZeilenGruppe(daten: listen, einzug: 86) { l in
                NavigationLink(value: l) {
                    let fertig = l.punkte.filter { speicher.hat($0) }.count
                    HStack(spacing: 14) {
                        FortschrittRing(fertig: fertig, gesamt: l.punkte.count, groesse: 58)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l.titel).font(.headline).foregroundStyle(Theme.text)
                            Text(l.untertitel).font(.subheadline).foregroundStyle(Theme.textMuted)
                            Text(fertig == l.punkte.count ? "Alles erledigt" : "Noch \(l.punkte.count - fertig) offen")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(fertig == l.punkte.count ? Theme.success : Theme.accent)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.borderStark)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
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
            VStack(alignment: .leading, spacing: 12) {
                Flaeche {
                    HStack(spacing: 16) {
                        FortschrittRing(fertig: fertig, gesamt: punkte.count)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("erledigt").font(.headline).foregroundStyle(Theme.text)
                            Text(fertig == punkte.count ? "Alles dabei" : "Noch \(punkte.count - fertig) offen")
                                .font(.subheadline).foregroundStyle(Theme.textMuted)
                        }
                    }
                }
                ForEach(abschnitte) { a in
                    VStack(alignment: .leading, spacing: 8) {
                        if abschnitte.count > 1 { Ueberschrift(a.titel) }
                        Flaeche(padding: 14) { BloeckeAnsicht(bloecke: a.bloecke) }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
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
