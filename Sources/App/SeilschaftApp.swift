import SwiftUI
import AVFoundation

@main
struct SeilschaftApp: App {
    @State private var speicher = Speicher()
    @State private var bibliothek = ClipBibliothek()
    @State private var navigator = Navigator()
    private let inhalt = InhaltLader.laden()

    init() {
        // Ton auch bei Stummschalter, wie bei Lernvideos üblich
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            Hauptansicht()
                .environment(speicher)
                .environment(bibliothek)
                .environment(navigator)
                .environment(\.inhalt, inhalt)
                .tint(Theme.accent)
                .onOpenURL { url in
                    // "Öffnen in Seilschaft" aus der Dateien-App
                    if url.isFileURL { navigator.tab = .clips; bibliothek.importiere([url]) }
                }
        }
    }
}

enum InhaltLader {
    static func laden() -> Inhalt {
        guard let url = Bundle.main.url(forResource: "inhalt", withExtension: "json"),
              let d = try? Data(contentsOf: url),
              let i = try? JSONDecoder().decode(Inhalt.self, from: d) else {
            fatalError("inhalt.json fehlt im Bundle oder ist kaputt. Scripts/inhalt.py ausführen.")
        }
        return i
    }
}

private struct InhaltKey: EnvironmentKey {
    static let defaultValue = Inhalt(version: 0, videos: [:], notizen: [], karten: [], clips: [])
}

extension EnvironmentValues {
    var inhalt: Inhalt {
        get { self[InhaltKey.self] }
        set { self[InhaltKey.self] = newValue }
    }
}

private struct ClipWaehlenKey: EnvironmentKey {
    static let defaultValue: (ClipVerweis) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Spielt einen Clip auf der nächsten Bühne ab (Tab, Notizblatt oder Lernrunde)
    var clipWaehlen: (ClipVerweis) -> Void {
        get { self[ClipWaehlenKey.self] }
        set { self[ClipWaehlenKey.self] = newValue }
    }
}

/// Bühne für Clips: fängt Clip-Links ab und zeigt den Player als Blatt über genau dieser Ansicht.
/// So funktionieren Clips auch in Blättern und in der Lernrunde.
struct ClipBuehne: ViewModifier {
    @Environment(\.inhalt) private var inhalt
    @Environment(Navigator.self) private var navigator
    @State private var clip: ClipVerweis?

    func body(content: Content) -> some View {
        content
            .environment(\.clipWaehlen) { clip = $0 }
            .environment(\.openURL, OpenURLAction { url in
                switch SeilLink(url) {
                case .some(.clip(let id)):
                    if let c = inhalt.clip(id) { clip = c }
                    return .handled
                case .some(.notiz(let id)):
                    navigator.notiz = Navigator.NotizZiel(id: id)
                    return .handled
                case .none:
                    return .systemAction
                }
            })
            .sheet(item: $clip) { ClipPlayerSeite(start: $0) }
    }
}

extension View {
    func clipBuehne() -> some View { modifier(ClipBuehne()) }
}

/// Wohin interne Links führen: Clip abspielen oder eine Notiz zeigen.
@Observable
final class Navigator {
    enum Tab: Hashable { case knoten, technik, listen, lernen, clips }
    var tab: Tab = .knoten
    var notiz: NotizZiel?

    struct NotizZiel: Identifiable, Hashable {
        var id: String
        var abschnitt: String?
    }
}
