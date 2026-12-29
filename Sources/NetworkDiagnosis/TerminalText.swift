/// Makes text from outside this program safe to print in a terminal.
/// Anyone nearby can choose a Wi-Fi name, and any program its own process name: an escape sequence in one
/// could clear the screen or rewrite a line of the report. Use this only when printing; compare raw values.
public enum TerminalText {
    /// Control, format, line and paragraph separator characters become `\u{1B}`-style text; the rest is unchanged.
    public static func visible(_ text: String) -> String {
        text.unicodeScalars.map { scalar in
            switch scalar.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator:
                "\\u{" + String(scalar.value, radix: 16, uppercase: true) + "}"
            default: String(scalar)
            }
        }.joined()
    }
}
