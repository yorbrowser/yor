import CraCore
import Foundation

/// Each tab's back and forward list, in the Mac's files (PageHistoryStore, #273). The engine tells a page's a second after it
/// settles, as it goes out of sight and as it closes (cra_view.cc), and asks for it when the tab has a page again.
extension Shared {
    func startPageHistories() {
        // A duplicate has the page's history and session storage, and loads at once, before the tab moves on or closes (#1893).
        store.duplicatePage = { [weak self] source, copy in
            guard let self, pages[source] != nil else { return }
            order("duplicatePage", id: copy, text: source.uuidString, in: holders[source] ?? store.activeWindowID)
        }
        store.whenSecondaryLoaded { [weak self] in
            guard let self else { return }
            PageHistoryStore.shared.prune(keeping: store.pageHistoriesKept)
        }
    }

    /// False: it is no tab's whose list is kept.
    func keeps(state command: ShellCommand) -> Bool {
        guard let id = command.id, keepsHistory(id), let url = command.url,
              let state = command.text.flatMap({ Data(base64Encoded: $0) }), !state.isEmpty else { return false }
        PageHistoryStore.shared.save(PageHistory(engine: .chromium, url: url, state: state, index: command.n ?? 0, savedAt: store.clock.now), for: id)
        return true
    }

    /// A tab just closed is in the archive before its page has gone. An incognito one is in neither.
    private func keepsHistory(_ id: UUID) -> Bool {
        if let item = store.item(id) { return item.isTab && !store.isIncognito(item: id) }
        return store.archive.contains { $0.id == id }
    }

    func history(of id: UUID) -> PageHistory? {
        guard let tab = store.item(id)?.tab, !store.isIncognito(item: id), let history = PageHistoryStore.shared.load(id),
              history.restores(into: .chromium, at: tab.url) else { return nil }
        return history
    }

    /// `id` was closed: when that unloads a pinned tab, its list may go too, once its page has told the last of it.
    func closedPinned(_ id: UUID) {
        guard store.isPinned(id), !store.favoritesClosedWithCmdW.contains(id) else { return }
        pinnedCloses.formUnion(store.paneTabIDs(for: id).filter { pages[$0] != nil })
    }

    /// Delete browsing data, in a page of `container` or of the profile itself: the lists of its tabs with no page, and of the
    /// tabs that left the archive with it (`unlisted`). Chromium empties those of its open pages.
    func forgetLists(_ range: BrowsingDataClear.Range, profilePath: String?, container: TabContainer?, unlisted: Set<UUID>) {
        let profile = store.profileID(path: profilePath)
        unlisted.forEach(PageHistoryStore.shared.forget)
        guard container != nil || profile != nil || profilePath == nil else { return }
        for tab in store.allTabs() where pages[tab.id] == nil && store.container(ofItem: tab.id)?.id == container?.id && !store.isIncognito(item: tab.id) {
            guard container != nil || store.profileID(item: tab.id) == profile, PageHistoryStore.shared.load(tab.id)?.isCleared(by: range) == true else { continue }
            PageHistoryStore.shared.forget(tab.id)
        }
    }

    func historyRests(_ id: UUID) {
        // Back on its pinned page, it loads from the server when clicked again, as in Arc (#1476).
        if pinnedCloses.remove(id) != nil, let home = store.item(id)?.tab?.url, PageHistoryStore.shared.load(id)?.goesWithPinnedClose(home: home) == true {
            PageHistoryStore.shared.forget(id)
        } else {
            PageHistoryStore.shared.closed(id)
        }
    }
}

@MainActor private var listTold: UnsafeMutablePointer<CChar>?

@_cdecl("cra_shell_history")
public func craShellHistory(_ id: UnsafePointer<CChar>, _ n: UnsafeMutablePointer<Int32>) -> UnsafePointer<CChar>? {
    let id = UUID(uuidString: String(cString: id))
    let found: (list: String, place: Int)? = MainActor.assumeIsolated {
        id.flatMap { Shared.running?.history(of: $0) }.map { ($0.state.base64EncodedString(), $0.index) }
    }
    guard let found else { return nil }
    n.pointee = Int32(clamping: found.place)
    let text = Array(found.list.utf8CString)
    let kept = UnsafeMutablePointer<CChar>.allocate(capacity: text.count)
    kept.initialize(from: text, count: text.count)
    nonisolated(unsafe) let told = kept
    MainActor.assumeIsolated {
        listTold?.deallocate()
        listTold = told
    }
    return UnsafePointer(kept)
}
