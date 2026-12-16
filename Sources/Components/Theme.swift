import SwiftUI

/// Farben aus replica/design/tokens.json. Hell für Sonne am Gletscher, dunkel folgt dem System.
/// Jede Rolle hat einen hellen und einen dunklen Wert, alle Paare bestehen WCAG AA (contrast.py).
enum Theme {
    // Nur dunkel, Bildsprache wie First Chair und Firn (Wunsch 16.12.2026)
    static let bg = Color(hex: 0x0B0B0D)
    static let surface = Color(hex: 0x17181C)
    static let surfaceDim = Color(hex: 0x1F2025)
    static let border = Color(hex: 0x2A2B30)
    static let borderStark = Color(hex: 0x3B3C42)
    static let text = Color(hex: 0xF5F5F7)
    static let textMuted = Color(hex: 0x8E8E93)
    static let accent = Color(hex: 0x7FD4FF)
    static let onAccent = Color(hex: 0x0B0B0D)
    static let accentSoft = Color(hex: 0x14303D)
    static let success = Color(hex: 0x30D158)
    static let danger = Color(hex: 0xFF453A)
    static let warning = Color(hex: 0xFFB340)

    static let radiusS: CGFloat = 10
    static let radiusM: CGFloat = 16
    static let radiusL: CGFloat = 24

    /// Tippfläche für Handschuhe (tokens.json, touch.handschuh)
    static let handschuh: CGFloat = 56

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
            .font(.caption.weight(.semibold))
            .tracking(1.0)
            .foregroundStyle(Theme.textMuted)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Fläche für Inhalte. Eine Kartenart in der ganzen App.
struct Flaeche<Inhalt: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var inhalt: () -> Inhalt
    var body: some View {
        inhalt()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
            .background(Theme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).strokeBorder(Theme.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 20, y: 10)
    }
}

/// Ein Knopfpaar für die ganze App: primär (Eisblau, Kapsel) und sekundär (Umriss).
struct PrimaerKnopf: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: Theme.handschuh)
            .background(Theme.accent, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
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
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).strokeBorder(Theme.borderStark, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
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
