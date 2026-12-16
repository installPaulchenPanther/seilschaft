import SwiftUI
import AVKit
import Combine
import UniformTypeIdentifiers

/// Waagrechte Leiste mit den Clips eines Abschnitts. Große Kacheln, auch mit Handschuhen tippbar.
struct ClipLeiste: View {
    @Environment(\.inhalt) private var inhalt
    @Environment(\.clipWaehlen) private var clipWaehlen
    let ids: [String]
    var breite: CGFloat = 200
    /// Seitenrand der umgebenden Ansicht, damit die Leiste bis an den Bildschirmrand läuft
    var rand: CGFloat = 16

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(ids, id: \.self) { id in
                    if let c = inhalt.clip(id) {
                        Button { clipWaehlen(c) } label: { ClipKachel(clip: c, breite: breite) }
                            .buttonStyle(KachelDruck())
                    }
                }
            }
            .padding(.horizontal, rand)
        }
        .padding(.horizontal, -rand)
    }
}

struct KachelDruck: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct ClipKachel: View {
    @Environment(ClipBibliothek.self) private var bibliothek
    let clip: ClipVerweis
    var breite: CGFloat = 200

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottomLeading) {
                Vorschaubild(id: clip.id)
                    .frame(width: breite, height: breite * 9 / 16)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous))
                HStack(spacing: 4) {
                    Image(systemName: bibliothek.video(clip.id) == nil ? "icloud.slash" : "play.fill")
                    Text(clip.zeitmarke).monospacedDigit()
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(.black.opacity(0.6), in: Capsule())
                .padding(8)
            }
            Text(Klartext.aus(clip.text ?? clip.zeitmarke))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.text)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
                .frame(width: breite, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Clip ab \(clip.zeitmarke): \(Klartext.aus(clip.text ?? ""))")
    }
}

struct Vorschaubild: View {
    @Environment(ClipBibliothek.self) private var bibliothek
    let id: String
    /// Ersatzsymbol, solange das Clip-Paket nicht importiert ist
    var symbol = "film"

    var body: some View {
        if let url = bibliothek.bild(id), let img = UIImage(contentsOfFile: url.path) {
            Image(uiImage: img).resizable().scaledToFill()
        } else {
            SymbolKachel(symbol: symbol)
        }
    }
}

/// Spielt einen Clip und auf Wunsch die folgenden Stellen desselben Videos.
struct ClipPlayerSeite: View {
    @Environment(\.inhalt) private var inhalt
    @Environment(ClipBibliothek.self) private var bibliothek
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let start: ClipVerweis

    @State private var player = AVQueuePlayer()
    @State private var aktuell: ClipVerweis?
    @State private var weiterlaufen = true

    private var reihe: [ClipVerweis] { inhalt.clips(imVideo: start.video) }
    private var index: Int { reihe.firstIndex { $0.id == (aktuell ?? start).id } ?? 0 }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if bibliothek.video(start.id) != nil {
                    VideoPlayer(player: player)
                        .aspectRatio(16 / 9, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous))
                    infos
                    steuerung
                } else {
                    fehlt
                }
                Spacer()
            }
            .padding(20)
            .background(Theme.bg.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fertig") { dismiss() } }
            }
        }
        .onAppear { laden(ab: start) }
        .onDisappear { player.pause() }
        .onReceive(player.publisher(for: \.currentItem)) { item in
            guard let id = (item?.asset as? AVURLAsset)?.url.deletingPathExtension().lastPathComponent else { return }
            aktuell = inhalt.clip(id)
        }
    }

    private var infos: some View {
        let c = aktuell ?? start
        return VStack(alignment: .leading, spacing: 6) {
            Text(Klartext.aus(c.text ?? "Ab \(c.zeitmarke)"))
                .font(.title3.weight(.bold)).foregroundStyle(Theme.text)
            Text([c.abschnitt, "ab \(c.zeitmarke)"].compactMap { $0 }.joined(separator: ", "))
                .font(.subheadline).foregroundStyle(Theme.textMuted)
            if let v = inhalt.videos[c.video] {
                Text("Quelle: \(v.kanal), \(v.titel)")
                    .font(.footnote).foregroundStyle(Theme.textMuted)
            }
        }
    }

    private var steuerung: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button { springe(-1) } label: { Label("Vorherige Stelle", systemImage: "backward.end.fill") }
                    .buttonStyle(SekundaerKnopf())
                    .disabled(index == 0)
                Button { springe(1) } label: { Label("Nächste Stelle", systemImage: "forward.end.fill") }
                    .buttonStyle(SekundaerKnopf())
                    .disabled(index >= reihe.count - 1)
            }
            .labelStyle(.titleAndIcon)
            Toggle("Danach weiterlaufen lassen", isOn: $weiterlaufen)
                .font(.subheadline)
                .tint(Theme.accent)
                .frame(minHeight: 44)
                .onChange(of: weiterlaufen) { laden(ab: aktuell ?? start) }
        }
    }

    private var fehlt: some View {
        Flaeche {
            VStack(alignment: .leading, spacing: 12) {
                Label("Clip nicht auf dem iPhone", systemImage: "icloud.slash")
                    .font(.headline).foregroundStyle(Theme.text)
                Text("Importieren Sie das Paket \"Seilschaft Clips.tar\" im Tab Clips. Danach laufen alle Clips ohne Netz.")
                    .foregroundStyle(Theme.textMuted)
                Button { openURL(start.youtube) } label: {
                    Label("Auf YouTube ab \(start.zeitmarke) (braucht Netz)", systemImage: "safari")
                }
                .buttonStyle(SekundaerKnopf())
            }
        }
    }

    private func laden(ab c: ClipVerweis) {
        player.removeAllItems()
        let ab = reihe.firstIndex(of: c) ?? 0
        let folge = weiterlaufen ? Array(reihe[ab...]) : [c]
        for clip in folge {
            if let url = bibliothek.video(clip.id) { player.insert(AVPlayerItem(url: url), after: nil) }
        }
        aktuell = c
        player.play()
    }

    private func springe(_ schritt: Int) {
        let ziel = index + schritt
        guard reihe.indices.contains(ziel) else { return }
        laden(ab: reihe[ziel])
    }
}

/// Clips-Tab: Import des privaten Pakets und alle Clips nach Video.
struct ClipsStart: View {
    @Environment(\.inhalt) private var inhalt
    @Environment(ClipBibliothek.self) private var bibliothek
    @Environment(\.clipWaehlen) private var clipWaehlen
    @State private var importOffen = false
    @State private var loeschenFragen = false

    var body: some View {
        let vorhanden = inhalt.clips.filter { bibliothek.video($0.id) != nil }.count
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(vorhanden)")
                            .font(.largeTitle.weight(.bold).monospacedDigit())
                            .foregroundStyle(Theme.text)
                        Text("von \(inhalt.clips.count) Clips offline")
                            .foregroundStyle(Theme.textMuted)
                    }
                    ProgressView(value: Double(vorhanden), total: Double(max(1, inhalt.clips.count)))
                        .tint(Theme.success)
                    statusText
                    Button { importOffen = true } label: {
                        Label(vorhanden == 0 ? "Clip-Paket importieren" : "Clip-Paket erneut importieren",
                              systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(PrimaerKnopf())
                    .disabled(isImporting)
                    Text("Paket \"Seilschaft Clips.tar\" in OneDrive, Ordner \"Seilschaft App\". Es bleibt privat und liegt nie im Repo.")
                        .font(.footnote).foregroundStyle(Theme.textMuted)
                }
                .padding(.vertical, 8)
                .listRowBackground(Theme.surface)
            }

            ForEach(videoReihenfolge, id: \.self) { vid in
                Section {
                    ForEach(inhalt.clips(imVideo: vid)) { c in
                        Button { clipWaehlen(c) } label: {
                            HStack(spacing: 12) {
                                Vorschaubild(id: c.id)
                                    .frame(width: 96, height: 54)
                                    .clipShape(RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(Klartext.aus(c.text ?? c.zeitmarke))
                                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                                        .lineLimit(2)
                                    Text("\(c.abschnitt ?? ""), ab \(c.zeitmarke)")
                                        .font(.footnote).foregroundStyle(Theme.textMuted).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                                if bibliothek.video(c.id) == nil {
                                    Image(systemName: "icloud.slash").foregroundStyle(Theme.textMuted)
                                        .accessibilityLabel("nicht importiert")
                                }
                            }
                            .frame(minHeight: 56)
                        }
                        .listRowBackground(Theme.surface)
                    }
                } header: {
                    Ueberschrift(inhalt.videos[vid].map { "\($0.kanal): \($0.titel)" } ?? vid)
                }
            }

            if vorhanden > 0 {
                Section {
                    Button("Alle Clips vom iPhone löschen", role: .destructive) { loeschenFragen = true }
                        .frame(minHeight: 44)
                        .listRowBackground(Theme.surface)
                } footer: {
                    Text("Belegt rund \(bibliothek.groesseMB) MB.")
                }
            }
        }
        .seite()
        .navigationTitle("Clips")
        .fileImporter(isPresented: $importOffen,
                      // Alle Dateien wählbar: OneDrive meldet .tar nicht immer als tar-Archiv, dann wäre sie ausgegraut.
                      allowedContentTypes: [.item],
                      allowsMultipleSelection: true) { r in
            if case .success(let urls) = r { bibliothek.importiere(urls) }
        }
        .confirmationDialog("Alle Clips löschen?", isPresented: $loeschenFragen, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) { bibliothek.allesLoeschen() }
        } message: {
            Text("Die Texte bleiben. Die Clips können Sie jederzeit neu importieren.")
        }
    }

    private var isImporting: Bool {
        if case .importiert = bibliothek.zustand { return true }
        return false
    }

    @ViewBuilder private var statusText: some View {
        switch bibliothek.zustand {
        case .bereit: EmptyView()
        case .importiert(let p):
            ProgressView(value: p) { Text("Importiere … \(Int(p * 100)) %").font(.subheadline) }
                .tint(Theme.accent)
        case .fertig(let n):
            Label("\(n) Clips importiert", systemImage: "checkmark.circle.fill")
                .foregroundStyle(Theme.success).font(.subheadline.weight(.semibold))
        case .fehler(let f):
            Label(f, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.danger).font(.subheadline)
        }
    }

    /// Videos in der Reihenfolge, in der sie in den Notizen zuerst vorkommen
    private var videoReihenfolge: [String] {
        var gesehen: [String] = []
        for c in inhalt.clips where !gesehen.contains(c.video) { gesehen.append(c.video) }
        return gesehen.sorted { (inhalt.videos[$0]?.titel ?? $0) < (inhalt.videos[$1]?.titel ?? $1) }
    }
}
