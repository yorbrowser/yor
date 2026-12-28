import Foundation
import Testing
@testable import CraCore

/// An extension's own new tab page shows at chrome://newtab on Windows and Linux too (Discussion #1653, #2008).
@Suite struct DesktopNewTabTests {
    private func replaced(_ extensions: String, _ manifests: [String: String] = [:]) -> Bool {
        DesktopNewTab.isReplaced(preferences: Data(#"{"extensions":{"settings":{\#(extensions)}}}"#.utf8)) { manifests[$0].map { Data($0.utf8) } }
    }
    private let page = #"{"chrome_url_overrides":{"newtab":"tab.html"}}"#

    @Test func onlyOneThatIsOn() {
        #expect(replaced(#""a":{"manifest":\#(page),"disable_reasons":[],"path":"a/1_0"}"#))
        #expect(replaced(#""a":{"manifest":\#(page),"state":1}"#))
        #expect(!replaced(#""a":{"manifest":\#(page),"disable_reasons":[1]}"#) && !replaced(#""a":{"manifest":\#(page),"disable_reasons":1}"#))
        #expect(!replaced(#""a":{"manifest":\#(page),"state":0}"#))
        #expect(!replaced(#""a":{"manifest":{"name":"None"}},"b":{"path":"/gone"}"#) && !replaced(""))
        #expect(!DesktopNewTab.isReplaced(preferences: Data("cut sho".utf8)) { _ in nil })
    }

    @Test func anUnpackedOnesFolderSaysIt() throws {
        #expect(replaced(#""a":{"path":"/home/me/tab","location":4}"#, ["/home/me/tab": page]))
        #expect(!replaced(#""a":{"path":"/home/me/tab","location":4}"#, ["/home/me/tab": "{}"]))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString), one = folder.appendingPathComponent("Extensions/aa/1_0")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: one, withIntermediateDirectories: true)
        #expect(!DesktopNewTab.isReplaced(inProfileFolder: folder))
        try Data(#"{"extensions":{"settings":{"aa":{"path":"aa/1_0"}}}}"#.utf8).write(to: folder.appendingPathComponent("Secure Preferences"))
        #expect(!DesktopNewTab.isReplaced(inProfileFolder: folder))
        try Data(page.utf8).write(to: one.appendingPathComponent("manifest.json"))
        #expect(DesktopNewTab.isReplaced(inProfileFolder: folder))
    }
}
