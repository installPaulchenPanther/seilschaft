import SwiftUI

/// Text aus den Notizen: Fettdruck, Links zu Clips (mit Abspiel-Symbol) und zu anderen Notizen.
struct MarkdownText: View {
    let md: String
    var gedimmt = false
    var akzent = false

    init(_ md: String, gedimmt: Bool = false, akzent: Bool = false) {
        self.md = md
        self.gedimmt = gedimmt
        self.akzent = akzent
    }

    var body: some View {
        MarkdownText.text(md)
            .font(.body)
            .lineSpacing(3)
            .foregroundStyle(gedimmt ? Theme.textMuted : (akzent ? Theme.accent : Theme.text))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    static func text(_ md: String) -> Text {
        let optionen = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        guard let attr = try? AttributedString(markdown: md, options: optionen) else { return Text(md) }
        var ergebnis = Text(verbatim: "")
        for run in attr.runs {
            var stueck = AttributedString(attr[run.range])
            if let url = run.link, case .clip = SeilLink(url) {
                stueck.font = .body.weight(.semibold)
                ergebnis = ergebnis
                    + Text(Image(systemName: "play.circle.fill")).foregroundColor(Theme.accent)
                    + Text(verbatim: "\u{00A0}")
                    + Text(stueck)
            } else if run.link != nil {
                stueck.font = .body.weight(.semibold)
                ergebnis = ergebnis + Text(stueck)
            } else {
                ergebnis = ergebnis + Text(stueck)
            }
        }
        return ergebnis
    }
}
