import CraCore
import Foundation

/// A split made of a pinned tab or Favorite is of a copy in Today, which goes on with the live page (SplitCopyPage, #1113).
extension Shared {
    /// BrowserManager.show, for the tabs that left the screen since the last time. Before the state with the copy is told: the engine
    /// would load it a page of its own.
    func handPagesToCopies() {
        let before = shownLast
        shownLast = browsers.keys.reduce(into: [:]) { all, window in
            all[window] = store.selectedTabID(in: store.focusedSpaceID(window: window), window: window).map(store.paneTabIDs) ?? []
        }
        for (window, now) in shownLast {
            guard let last = before[window], last != now else { continue }
            for tab in last where !now.contains(tab) && holders[tab] == window {
                if let copy = now.first(where: { !last.contains($0) && isSplitCopy($0, of: tab) }) { handOver(tab, to: copy, in: window) }
            }
        }
    }

    private func isSplitCopy(_ pane: UUID, of tab: UUID) -> Bool {
        guard let split = store.splitContaining(pane), !split.children.contains(tab) else { return false }
        return store.paneID(for: tab, in: split) == pane
    }

    private func handOver(_ tab: UUID, to copy: UUID, in window: UUID) {
        let page = pages[tab].map { _ in (live: crashed[tab] == nil, pictureInPicture: pictures.inside == tab) }
        // The copy has a page of its own while the tab's answers "Leave site?".
        guard SplitCopyPage.decide(copyHasPage: store.hasPage(copy), pinnedPage: page) == .handOver, !leaves.asks(tab),
              store.profileDirectoryName(item: tab) == store.profileDirectoryName(item: copy) else { return }
        (pageNavs[copy], connections[copy]) = (pageNavs[tab], connections[tab])
        (pageNavs[tab], connections[tab]) = (nil, nil)
        (holders[copy], holders[tab]) = (window, nil)
        // A muted page stays muted, and its row says so.
        if store.item(tab)?.tab?.muted == true { store.setMuted(copy, true) }
        order("rename", id: tab, text: copy.uuidString, in: window)
    }
}
