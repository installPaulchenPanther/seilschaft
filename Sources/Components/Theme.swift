import SwiftUI

/// Farben aus replica/design/tokens.json, Richtung A "Alpin hell" (Wahl vom 16.12.2026).
/// Heller Grund wie iOS, weiße Flächen, Signalrot als einzige Farbe. Alle Paare bestehen WCAG AA (contrast.py).
enum Theme {
    static let bg = Color(hex: 0xF2F2F7)
    static let surface = Color(hex: 0xFFFFFF)
    static let surfaceDim = Color(hex: 0xE9E9EE)
    static let border = Color(hex: 0xE3E3E8)
    static let borderStark = Color(hex: 0xC7C7CC)
    static let text = Color(hex: 0x111114)
    static let textMuted = Color(hex: 0x636369)
    static let accent = Color(hex: 0xC4161C)
    static let onAccent = Color(hex: 0xFFFFFF)
    static let accentSoft = Color(hex: 0xFBE8E8)
    static let success = Color(hex: 0x1E7F45)
    static let danger = Color(hex: 0xB3141A)
    static let warning = Color(hex: 0x9A5200)

    static let radiusS: CGFloat = 10
    static let radiusM: CGFloat = 14
    static let radiusL: CGFloat = 20

    /// Tippfläche für Handschuhe (tokens.json, touch.handschuh)
    static let handschuh: CGFloat = 56

    static let schatten = Color.black.opacity(0.08)

    static let feder = Animation.spring(response: 0.35, dampingFraction: 1)
    static let flip = Animation.spring(response: 0.45, dampingFraction: 0.85)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

/// Großbuchstaben-Beschriftung über Gruppen
struct Ueberschrift: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(.footnote)
            .tracking(0.4)
            .foregroundStyle(Theme.textMuted)
            .padding(.horizontal, 6)
            .padding(.top, 14)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Weiße Fläche für Inhalte. Eine Kartenart in der ganzen App.
struct Flaeche<Inhalt: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var inhalt: () -> Inhalt
    var body: some View {
        inhalt()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous))
    }
}

/// Weiße Gruppe mit Zeilen und feinen Trennlinien, wie eine iOS-Liste
struct ZeilenGruppe<Daten: RandomAccessCollection, Zeile: View>: View where Daten.Element: Identifiable {
    let daten: Daten
    var einzug: CGFloat = 82
    @ViewBuilder var zeile: (Daten.Element) -> Zeile

    var body: some View {
        let liste = Array(daten)
        VStack(spacing: 0) {
            ForEach(Array(liste.enumerated()), id: \.element.id) { i, e in
                zeile(e)
                if i < liste.count - 1 {
                    Rectangle().fill(Theme.border).frame(height: 1).padding(.leading, einzug)
                }
            }
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous))
    }
}

/// Kopfbild eines Tabs: eigenes Foto aus dem Bundle, Titel weiß unten links.
struct KopfBild: View {
    let bild: String
    let titel: String
    var untertitel: String?
    var hoehe: CGFloat = 250

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear
                .overlay {
                    if let img = UIImage(named: "\(bild).jpg") {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else {
                        Theme.text
                    }
                }
                .clipped()
                .accessibilityHidden(true)

            LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: 2) {
                Text(titel)
                    .font(.largeTitle.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                if let untertitel {
                    Text(untertitel).font(.subheadline).opacity(0.92)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .frame(maxWidth: .infinity)
        .frame(height: hoehe)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
    }
}

/// Suchfeld, das unten in das Kopfbild ragt
struct SuchFeld: View {
    @Binding var text: String
    let prompt: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.textMuted)
            TextField(prompt, text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .foregroundStyle(Theme.text)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.borderStark)
                }
                .accessibilityLabel("Suche leeren")
            }
        }
        .font(.body)
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous))
        .shadow(color: Theme.schatten, radius: 12, y: 4)
    }
}

/// Seite mit Kopfbild oben, optionalem Suchfeld und Inhalt darunter
struct KopfSeite<Inhalt: View>: View {
    let bild: String
    let titel: String
    var untertitel: String?
    var suche: Binding<String>?
    var suchPrompt = "Suchen"
    @ViewBuilder var inhalt: () -> Inhalt

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                KopfBild(bild: bild, titel: titel, untertitel: untertitel)
                if let suche {
                    SuchFeld(text: suche, prompt: suchPrompt)
                        .padding(.horizontal, 12)
                        .padding(.top, -32)
                }
                inhalt()
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Theme.bg.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Kleines Bild links in einer Zeile: Vorschaubild des ersten Clips oder ein Symbol
struct ZeilenBild: View {
    var clipID: String?
    var symbol = "mountain.2"
    var groesse: CGFloat = 58

    var body: some View {
        Group {
            if let clipID {
                Vorschaubild(id: clipID, symbol: symbol)
            } else {
                SymbolKachel(symbol: symbol)
            }
        }
        .frame(width: groesse, height: groesse)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityHidden(true)
    }
}

/// Ersatz, solange kein Bild da ist: Symbol auf hellem Rot
struct SymbolKachel: View {
    let symbol: String
    var body: some View {
        ZStack {
            Theme.accentSoft
            Image(systemName: symbol).font(.title3.weight(.semibold)).foregroundStyle(Theme.accent)
        }
    }
}

/// Fortschrittsring mit Zahl in der Mitte
struct FortschrittRing: View {
    let fertig: Int
    let gesamt: Int
    var groesse: CGFloat = 64

    var body: some View {
        let anteil = gesamt == 0 ? 0 : Double(fertig) / Double(gesamt)
        ZStack {
            Circle().stroke(Theme.surfaceDim, lineWidth: 7)
            Circle().trim(from: 0, to: anteil)
                .stroke(fertig == gesamt && gesamt > 0 ? Theme.success : Theme.accent,
                        style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(fertig)").font(.headline.monospacedDigit()).foregroundStyle(Theme.text)
                Text("von \(gesamt)").font(.caption2.monospacedDigit()).foregroundStyle(Theme.textMuted)
            }
        }
        .frame(width: groesse, height: groesse)
        .animation(Theme.feder, value: fertig)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(fertig) von \(gesamt)")
    }
}

/// Ein Knopfpaar für die ganze App: primär (Signalrot) und sekundär (weiß mit Rand).
struct PrimaerKnopf: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: Theme.handschuh)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct SekundaerKnopf: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: Theme.handschuh)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).strokeBorder(Theme.border, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

extension View {
    /// Seitenhintergrund und Listen ohne Standardgrau
    func seite() -> some View {
        self.scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
    }
}
