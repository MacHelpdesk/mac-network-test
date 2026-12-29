import Testing
@testable import NetworkDiagnosis

struct TerminalTextTests {
    @Test func `An escape sequence is shown, not run`() {
        #expect(TerminalText.visible("A\u{1B}[2JB") == #"A\u{1B}[2JB"#)
        #expect(TerminalText.visible("A\u{9B}2JB") == #"A\u{9B}2JB"#)
    }

    @Test func `Line breaks cannot start a new line of the report`() {
        #expect(TerminalText.visible("A\nB\rC\r\nD") == #"A\u{A}B\u{D}C\u{D}\u{A}D"#)
        #expect(TerminalText.visible("A\u{2028}B\u{2029}C") == #"A\u{2028}B\u{2029}C"#)
    }

    @Test func `Characters that reorder or hide text are shown`() {
        #expect(TerminalText.visible("A\u{202E}B\u{200B}C") == #"A\u{202E}B\u{200B}C"#)
    }

    @Test func `Ordinary names stay as they are`() {
        for name in ["Example Wi-Fi", "咖啡廳 2F", "カフェ", "Café ☕️", "a\\b"] {
            #expect(TerminalText.visible(name) == name)
        }
    }
}
