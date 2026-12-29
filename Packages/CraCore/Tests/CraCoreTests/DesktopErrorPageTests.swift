@testable import CraCore
import Testing

/// Chromium's error page, told from what the engine says of a page on Windows and Linux (DesktopErrorPage.swift).
@Suite struct DesktopErrorPageTests {
    private func isError(_ title: String?, _ url: String?, certificate: Bool = false) -> Bool {
        ErrorPageTitle.isErrorPage(title: title, url: url, hasCertificate: certificate)
    }

    @Test func titledWithTheHostThatFailed() {
        #expect(isError("names.test", "https://names.test/a?b#c") && isError("localhost", "http://localhost:3000/"))
    }

    @Test func aPagesOwnTitleNamesItsTab() {
        #expect(!isError("Kelpie", "https://names.test/") && !isError("names.test", "https://www.names.test/"))
        #expect(!isError("names.test", "https://names.test/", certificate: true), "it was reached")
    }

    @Test func nothingToldIsNone() {
        #expect(!isError(nil, "https://names.test/") && !isError("names.test", nil) && !isError("", ""))
    }
}
