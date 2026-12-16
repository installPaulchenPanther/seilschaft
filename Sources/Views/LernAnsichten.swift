import SwiftUI

/// Lernen-Tab: Übersicht, Themen und Start einer Runde
struct LernStart: View {
    @Environment(\.inhalt) private var inhalt
    @Environment(Speicher.self) private var speicher
    @State private var runde: RundenStart?
    @State private var loeschenFragen = false

    struct RundenStart: Identifiable {
        let id = UUID()
        var thema: String?
    }

    private func karten(_ thema: String?) -> [Karte] {
        inhalt.karten.filter { thema == nil || $0.thema == thema }
    }

    private func faellig(_ thema: String?, jetzt: Date) -> Int {
        Wiederholung.runde(karten: karten(thema), staende: speicher.stand.karten, jetzt: jetzt,
                           neuErlaubt: speicher.neuErlaubt(jetzt: jetzt)).count
    }

    var body: some View {
        let jetzt = Date.now
        let heute = faellig(nil, jetzt: jetzt)
        let sitzen = inhalt.karten.filter { Wiederholung.reife(speicher.kartenStand($0.id)) == 2 }.count
        let themen = inhalt.karten.map(\.thema).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }

        List {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Zahl(wert: heute, text: "heute dran")
                        Spacer()
                        Zahl(wert: sitzen, text: "sitzen")
                        Spacer()
                        Zahl(wert: inhalt.karten.count, text: "Karten")
                    }
                    Button { runde = RundenStart(thema: nil) } label: {
                        Text(heute == 0 ? "Für heute alles gelernt" : "Lernen starten (\(heute) Karten)")
                    }
                    .buttonStyle(PrimaerKnopf())
                    .disabled(heute == 0)
                }
                .padding(.vertical, 8)
                .listRowBackground(Theme.surface)
            }

            Section {
                ForEach(themen, id: \.self) { t in
                    let alle = karten(t)
                    let gut = alle.filter { Wiederholung.reife(speicher.kartenStand($0.id)) == 2 }.count
                    let dran = faellig(t, jetzt: jetzt)
                    Button { runde = RundenStart(thema: t) } label: {
                        HStack(spacing: 12) {
                            ZeilenBild(clipID: alle.first(where: { !$0.clips.isEmpty })?.clips.first,
                                       symbol: "rectangle.on.rectangle.angled", groesse: 50)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                                Text("\(alle.count) Karten, \(gut) sitzen")
                                    .font(.footnote).foregroundStyle(Theme.textMuted)
                            }
                            Spacer()
                            if dran > 0 {
                                Text("\(dran)")
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                    .foregroundStyle(Theme.onAccent)
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(Theme.accent, in: Capsule())
                                    .accessibilityLabel("\(dran) dran")
                            }
                        }
                        .frame(minHeight: 52)
                    }
                    .disabled(dran == 0)
                    .listRowBackground(Theme.surface)
                }
            } header: { Ueberschrift("Themen") }

            Section {
                Stepper(value: Binding(get: { speicher.stand.neuProTag }, set: { speicher.setzeNeuProTag($0) }), in: 1...60) {
                    Text("Neue Karten pro Tag: \(speicher.stand.neuProTag)").foregroundStyle(Theme.text)
                }
                .frame(minHeight: 44)
                .listRowBackground(Theme.surface)
                Button("Lernstand löschen", role: .destructive) { loeschenFragen = true }
                    .frame(minHeight: 44)
                    .listRowBackground(Theme.surface)
            } header: { Ueberschrift("Einstellungen") } footer: {
                Text("Karten kommen in wachsenden Abständen wieder: nach einem Tag, nach drei Tagen, dann immer länger. Die Karten stehen im Vault in Lernkarten Hochtouren.")
            }
        }
        .seite()
        .navigationTitle("Lernen")
        .fullScreenCover(item: $runde) { r in
            LernRunde(karten: Wiederholung.runde(karten: karten(r.thema), staende: speicher.stand.karten,
                                                 jetzt: .now, neuErlaubt: speicher.neuErlaubt()),
                      titel: r.thema ?? "Alle Themen")
        }
        .confirmationDialog("Lernstand löschen?", isPresented: $loeschenFragen, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) { speicher.lernstandLoeschen() }
        } message: {
            Text("Alle Karten gelten danach wieder als neu.")
        }
    }
}

private struct Zahl: View {
    let wert: Int
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(wert)").font(.system(.largeTitle, weight: .bold).monospacedDigit()).foregroundStyle(Theme.text)
            Text(text.uppercased()).font(.caption.weight(.semibold)).tracking(0.8).foregroundStyle(Theme.textMuted)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Eine Lernrunde: Frage, Antwort aufdecken, bewerten. "Nochmal" kommt am Ende der Runde wieder.
struct LernRunde: View {
    @Environment(Speicher.self) private var speicher
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung

    @State private var reihe: [Karte]
    @State private var offen = false
    @State private var erledigt = 0
    private let gesamt: Int
    let titel: String

    init(karten: [Karte], titel: String) {
        _reihe = State(initialValue: karten)
        gesamt = karten.count
        self.titel = titel
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let karte = reihe.first {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Karte \(min(erledigt + 1, gesamt)) von \(gesamt)")
                            .font(.subheadline.monospacedDigit()).foregroundStyle(Theme.textMuted)
                        ProgressView(value: Double(erledigt), total: Double(max(1, gesamt))).tint(Theme.accent)
                    }
                    KartenAnsicht(karte: karte, offen: offen)
                        .id(karte.id)
                        .transition(wenigBewegung ? AnyTransition.opacity : AnyTransition.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                           removal: .move(edge: .leading).combined(with: .opacity)))
                        .onTapGesture { if !offen { withAnimation(Theme.flip) { offen = true } } }
                    if offen {
                        bewertung(karte)
                    } else {
                        Button("Antwort zeigen") { withAnimation(Theme.flip) { offen = true } }
                            .buttonStyle(PrimaerKnopf())
                    }
                } else {
                    fertig
                }
            }
            .padding(20)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Beenden") { dismiss() } }
            }
        }
        .clipBuehne()
    }

    private func bewertung(_ karte: Karte) -> some View {
        let stand = speicher.kartenStand(karte.id)
        return HStack(spacing: 8) {
            ForEach(Bewertung.allCases, id: \.self) { b in
                Button { bewerte(karte, b) } label: {
                    VStack(spacing: 2) {
                        Text(b.titel).font(.subheadline.weight(.bold))
                        Text(Wiederholung.vorschau(stand, b, jetzt: .now)).font(.caption)
                            .opacity(0.75)
                    }
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .foregroundStyle(b == .gut ? Theme.onAccent : Theme.text)
                    .background(b == .gut ? Theme.accent : Theme.surface,
                                in: RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous)
                        .strokeBorder(b == .gut ? Theme.accent : Theme.border, lineWidth: 1))
                }
                .buttonStyle(KachelDruck())
                .accessibilityLabel("\(b.titel), wieder in \(Wiederholung.vorschau(stand, b, jetzt: .now))")
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: erledigt)
    }

    private func bewerte(_ karte: Karte, _ b: Bewertung) {
        speicher.bewerte(karte, b)
        withAnimation(wenigBewegung ? .easeInOut(duration: 0.2) : Theme.feder) {
            offen = false
            reihe.removeFirst()
            if b == .nochmal {
                reihe.append(karte)
            } else {
                erledigt += 1
            }
        }
    }

    private var fertig: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(Theme.success)
            Text("Runde geschafft").font(.title.weight(.bold)).foregroundStyle(Theme.text)
            Text("\(erledigt) Karten wiederholt. Die nächsten kommen, wenn sie dran sind.")
                .multilineTextAlignment(.center).foregroundStyle(Theme.textMuted)
            Spacer()
            Button("Fertig") { dismiss() }.buttonStyle(PrimaerKnopf())
        }
    }
}

struct KartenAnsicht: View {
    let karte: Karte
    let offen: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let clip = karte.clips.first {
                    Color.clear
                        .frame(height: 150)
                        .overlay { Vorschaubild(id: clip, symbol: "mountain.2") }
                        .clipped()
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 14) {
                    Text(karte.thema.uppercased())
                        .font(.caption.weight(.semibold)).tracking(1).foregroundStyle(Theme.accent)
                    MarkdownText.text(karte.frage)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    if offen {
                        Rectangle().fill(Theme.border).frame(height: 1)
                        MarkdownText.text(karte.antwort)
                            .font(.title3)
                            .lineSpacing(4)
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.opacity.combined(with: .offset(y: 8)))
                        if !karte.clips.isEmpty { ClipLeiste(ids: karte.clips, breite: 150, rand: 22) }
                    } else {
                        Text("Tippen zum Aufdecken")
                            .font(.subheadline).foregroundStyle(Theme.textMuted)
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxHeight: .infinity)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
        .shadow(color: Theme.schatten, radius: 16, y: 6)
        .contentShape(Rectangle())
    }
}
