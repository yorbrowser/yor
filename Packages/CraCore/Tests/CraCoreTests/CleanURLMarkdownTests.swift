import Foundation
import Testing
@testable import CraCore

/// Copy URL as Markdown, by its letters: CleanURLTests reads it back with Foundation, which does so on Apple's systems alone.
struct CleanURLMarkdownTests {
    @Test(arguments: [("[Bug]: Crash on launch", "[[Bug]: Crash on launch](https://example.com/1)"), ("[[wiki]]", "[[[wiki]]](https://example.com/1)"),
                      ("A & B", "[A & B](https://example.com/1)")])
    func aTitleIsCopiedAsWritten(title: String, markup: String) {
        #expect(CleanURL.markdown(title: title, url: "https://example.com/1?utm_source=mail") == markup)
    }

    @Test func aLoneBracketOrReferenceIsEscaped() {
        #expect(CleanURL.markdown(title: "half ] open", url: "https://example.com/1").contains("\\]"))
        #expect(!CleanURL.markdown(title: "Type &copy;", url: "https://example.com/1").contains(" &copy;"))
    }
}
