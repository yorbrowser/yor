import CraCore
import Foundation
import Testing

struct SharePinsTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let space = UUID()

    private func pin(_ seconds: TimeInterval) -> PhonePins.Request {
        .pin(url: "https://example.org/", title: "Page", spaceID: space, at: now.addingTimeInterval(seconds))
    }

    @Test(.bug("https://github.com/crabrowser/cra/issues/829"))
    func thePickerKeepsTheLastSpaceWhileItIsUnlocked() {
        var document = SidebarDocument.fresh()
        let id = document.spaces[0].id
        var inbox = MobileShareInbox()
        inbox.macSpaces = [.init(id: id, title: "Space", emoji: "", symbol: nil)]
        inbox.lastSpaceID = id
        inbox.cloud = .init(hash: "earlier", account: "phone")
        inbox.sidebar = .init(hash: "open", unlocked: SharePins.unlocked(in: document))
        #expect(inbox.lastPlace == .space(id))
        document.spaces[0].locked = true
        inbox.sidebar = .init(hash: nil, unlocked: SharePins.unlocked(in: document))
        #expect(inbox.availableSpaces.isEmpty && inbox.lastPlace == nil)
        #expect(inbox.saveFromSheet(url: "https://example.org/", title: "", to: .space(id), at: now) == nil)
        document.spaces = []
        inbox.sidebar = .init(hash: "gone", unlocked: SharePins.unlocked(in: document))
        #expect(inbox.lastPlace == nil)
        inbox.lastSpaceID = nil
        inbox.lastDestination = .favorites
        #expect(inbox.lastPlace == .phone(.favorites))
    }

    /// The sheet reads the inbox again after Try Again, and after another app was in front.
    @Test(.bug("https://github.com/crabrowser/cra/issues/829"))
    func readingTheInboxAgainKeepsThePlaceOnScreen() {
        let last = UUID(), chosen = UUID()
        var inbox = MobileShareInbox()
        inbox.macSpaces = [last, chosen].map { .init(id: $0, title: "Space", emoji: "", symbol: nil) }
        inbox.lastSpaceID = last
        #expect(inbox.place(keeping: nil) == .space(last))
        #expect(inbox.place(keeping: .space(chosen)) == .space(chosen))
        #expect(inbox.place(keeping: .phone(.favorites)) == .phone(.favorites))
        inbox.sidebar = .init(hash: "locked", unlocked: [last])
        #expect(inbox.place(keeping: .space(chosen)) == nil, "never the last Space in its stead")
        inbox.sidebar = nil
        inbox.macSpaces.removeLast()
        #expect(inbox.place(keeping: .space(chosen)) == nil)
    }

    @Test(.bug("https://github.com/crabrowser/cra/issues/829"))
    func sharingTheSamePageAgainKeepsTheFirstRequestUntilTheMacReplies() {
        let first = pin(0), second = pin(10)
        var pins = SharePins()
        _ = pins.add(first, account: "one", now: now)
        _ = pins.add(second, account: "one", now: second.createdAt)
        #expect(pins.entries.map(\.pin) == [first])
        #expect(pins.entries.first?.again == second)
        let other = pin(20)
        _ = pins.add(other, account: "two", now: other.createdAt)
        #expect(pins.entries.map(\.pin) == [first, other])
    }

    @Test(.bug("https://github.com/crabrowser/cra/issues/829"))
    func aShareAfterTheMacHandledTheFirstPinStillGoesThrough() {
        let first = pin(0), second = pin(10)
        var pins = SharePins()
        _ = pins.add(first, account: "one", now: now)
        _ = pins.add(second, account: "one", now: second.createdAt)
        let later = now.addingTimeInterval(20)
        pins.retire([first.id: later], account: "one", now: later)
        #expect(pins.entries.first?.handledAt == later)
        pins.retire([first.id: now], account: "one", now: later)
        #expect(pins.entries.map(\.pin) == [second])
        #expect(pins.entries.first?.handledAt == nil)
        pins.retire([second.id: later], account: "one", now: later)
        #expect(pins.entries.isEmpty)
    }

    @Test(.bug("https://github.com/crabrowser/cra/issues/829"))
    func aRetryLeavesOneCopyOnTheMacAndPreservesANewerFormat() throws {
        let first = pin(0), second = pin(10)
        let data = try #require(try SharePins.appending([first], to: nil, handled: [], now: now))
        #expect(try SharePins.appending([first], to: data, handled: [], now: now) == nil)
        let next = try #require(try SharePins.appending([second], to: data, handled: [first.id], now: second.createdAt))
        #expect(try SharePins.decode(PhonePins.self, next).requests == [second])
        let newer = Data(#"{"new":true,"#.utf8) + data.dropFirst()
        #expect(throws: CocoaError.self) {
            try SharePins.appending([second], to: newer, handled: [first.id], now: second.createdAt)
        }
    }
}
