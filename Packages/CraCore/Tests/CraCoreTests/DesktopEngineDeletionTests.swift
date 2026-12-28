import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopEngineDeletionTests {
    private func told(_ title: String?, _ time: Double? = nil, _ text: String? = nil, end: Double? = nil, folder: String? = "Default") -> EngineHistoryDeletion? {
        DesktopEngineDeletion.told(folder: folder, title: title, time: time, end: end, text: text, now: Date(timeIntervalSince1970: 1000))
    }

    @Test func aTimeOrPagesAreDeleted() {
        #expect(told("all") == .cleared(.allTime))
        #expect(told("since", 60) == .cleared(.since(Date(timeIntervalSince1970: 60))))
        #expect(told("before", 60, folder: "Profile 2") == .cleared(.before(Date(timeIntervalSince1970: 60))))
        #expect(told("pages", nil, "https://a.example/\nhttps://b.example/\n") == .pages(["https://a.example/", "https://b.example/"]))
    }

    /// chrome.history.deleteRange of a day gone by: the pages last visited in it are asked about too.
    @Test func aTimeThatEnded() {
        #expect(told("between", 60, "https://a.example/\n", end: 90) == .between(Date(timeIntervalSince1970: 60), Date(timeIntervalSince1970: 90), pages: ["https://a.example/"]))
        #expect(told("between", 60, end: 90) == .between(Date(timeIntervalSince1970: 60), Date(timeIntervalSince1970: 90), pages: []))
        // From 1970, or until now: ever.
        #expect(told("between", 0, end: 90) == .cleared(.before(Date(timeIntervalSince1970: 90))))
        #expect(told("since", 0) == .cleared(.allTime))
    }

    @Test func whatSaysNothingDeletesNothing() {
        #expect(told("since") == nil)
        #expect(told("between", 60) == nil)
        #expect(told("pages", nil, "") == nil)
        #expect(told("other", 60) == nil)
        #expect(told("all", folder: nil) == nil)
    }

    @Test func aContainersHistoryIsItsOwn() {
        let folder = "Container \(UUID().uuidString)"
        #expect(ChromiumProfileFolder.isContainer(folder))
        #expect(told("all", folder: folder) == nil)
    }
}
