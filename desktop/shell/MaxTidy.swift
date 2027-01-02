#if !canImport(Darwin)
import CraCore
import Foundation

// What Max does to names: Tidy's groups when its button is pressed, and by itself, once turned on, the titles of pinned tabs, the
// names of the folders links make, and those of downloads (Arc's Tidy Tabs, Tidy Tab Titles and Tidy Downloads). Each only
// gives a name that can be taken back: nothing is closed, deleted or opened.

extension Shell {
    /// The groups a model makes of them, or none: then the rules do it, as without Max. Tidying by itself always goes by the rules.
    func tidyByModel(_ request: TidyTabs.Request) async -> TidyTabs.Plan? {
        switch await yorMax.ask(DesktopMax.tidy(request)) {
        case .success(let reply): return DesktopMax.tidied(reply.text, request)
        case .failure(let problem):
            toast(problem.message)
            return nil
        }
    }
    /// Those whose titles may go out.
    func maxTabs(_ items: [SidebarItem]) -> [SidebarItem] { items.filter { maxRefusal($0.id) == nil } }
}

/// What is on its way, so that it is asked once and nothing is written over what changed meanwhile.
@MainActor
final class MaxNames {
    fileprivate var titles: Set<UUID> = [], groups: [UUID: Task<Void, Never>] = [:]
    /// The tabs a folder had when no name came of them.
    fileprivate var gaveNothing: [UUID: [UUID]] = [:]
    /// Where a download under way came from, before its tab goes elsewhere.
    fileprivate var sources: [UInt32: TidyDownloads.Source] = [:]
}

extension Shared {
    func startMax() {
        store.tabPinned = { [weak self] in self?.titleByMax($0) }
        store.linkGroupChanged = { [weak self] in self?.groupChanged($0) }
    }

    /// Nobody is asked: only what was turned on in Settings, and never of a private or a refused page.
    private func mayName(_ id: UUID) -> Bool {
        !store.isIncognito(item: id) && !store.isLocked(item: id) && DesktopMax.refusal(url: store.item(id)?.tab?.url ?? "", incognito: false, locked: false, excluded: yorMax.state.excluded) == nil
    }

    // MARK: Pinned tabs

    private func titleByMax(_ id: UUID) {
        guard yorMax.isOpen(.titles), mayName(id), !maxNames.titles.contains(id), let item = store.item(id), item.title == nil, let tab = item.tab, !item.isEmptyTab, store.isPinned(id) else { return }
        let shown = item.displayTitle, home = tab.savedURL
        maxNames.titles.insert(id)
        Task {
            defer { maxNames.titles.remove(id) }
            // As on the Mac, a moment after the pin: the tab may be unpinned or named at once.
            try? await Task.sleep(for: .seconds(1))
            guard stillNamed(id, shown, home), case .success(let reply) = await yorMax.ask(DesktopMax.title(shown, url: DesktopMax.domain(tab.url), language: Shell.maxLanguage)), stillNamed(id, shown, home) else { return }
            // The shortest that says something else: the row cuts a longer one.
            guard let name = TidyTitles.select(DesktopMax.titles(reply.text).map { ($0, Double($0.count)) }, availableWidth: 26, shown: shown) else { return }
            store.rename(id, to: name)
        }
    }
    private func stillNamed(_ id: UUID, _ shown: String, _ home: String) -> Bool {
        let item = store.item(id)
        return TidyTitles.canApply(enabled: yorMax.isOpen(.titles), pinned: store.isPinned(id), customTitle: item?.title, shown: item?.displayTitle, originalShown: shown, homeURL: item?.tab?.savedURL, originalHomeURL: home)
    }

    // MARK: The folders links make

    private func groupTabs(_ id: UUID) -> [SidebarItem] {
        store.children(of: id).flatMap { $0.isSplit ? store.children(of: $0.id).filter(\.isTab) : $0.isTab ? [$0] : [] }
    }
    private func siteNames(_ id: UUID, _ tabs: [LinkGroupNames.Tab]) -> Set<String> {
        LinkGroupNames.siteNames(urls: tabs.map(\.url) + [store.item(id)?.linkGroupSource.flatMap { store.item($0)?.tab?.url }])
    }
    private func groupChanged(_ id: UUID) {
        guard yorMax.isOpen(.groupNames) else { return }
        maxNames.groups[id]?.cancel()
        maxNames.groups[id] = Task {
            // The link's page has its title by then.
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            defer { if !Task.isCancelled { maxNames.groups[id] = nil } }
            let items = groupTabs(id).filter { mayName($0.id) }, tabs = items.map { LinkGroupNames.Tab(title: $0.tab?.savedTitle ?? "", url: DesktopMax.domain($0.tab?.url)) }
            let whole = items.map { LinkGroupNames.Tab(title: $0.tab?.savedTitle ?? "", url: $0.tab?.url ?? "") }
            guard let folder = store.item(id), let asked = folder.title, maxNames.gaveNothing[id] != items.map(\.id),
                  LinkGroupNames.asks(enabled: true, modelAvailable: true, isLinkGroup: folder.isLinkGroup, title: asked, tabs: whole, siteNames: siteNames(id, whole)),
                  case .success(let reply) = await yorMax.ask(DesktopMax.groupName(tabs, language: Shell.maxLanguage)), !Task.isCancelled else { return }
            let now = store.item(id)
            guard LinkGroupNames.canApply(enabled: yorMax.isOpen(.groupNames), isLinkGroup: now?.isLinkGroup == true, title: now?.title, askedTitle: asked, siteNames: siteNames(id, whole).union([asked])) else { return }
            guard let name = DesktopMax.groupName(reply.text) else { return maxNames.gaveNothing[id] = items.map(\.id) }
            store.nameLinkGroup(id, to: name)
        }
    }

    // MARK: Downloads

    /// A download began, from `tab`.
    func downloadBegan(_ id: UInt32, tab: UUID?) {
        guard yorMax.isOpen(.downloads), let tab, maxNames.sources[id] == nil, mayName(tab), let data = store.item(tab)?.tab else { return }
        maxNames.sources[id] = .init(tab: data)
        if maxNames.sources.count > 64, let oldest = maxNames.sources.keys.min() { maxNames.sources[oldest] = nil }
    }
    /// The name a model gives the file at `path`, checked as the Mac's are; nil: it keeps its own. What is in the file stays here.
    func downloadName(_ id: UInt32, path: String, url: String) async -> String? {
        let source = maxNames.sources.removeValue(forKey: id)
        // From a page Max may not read, or none that is known: not by its address alone.
        guard yorMax.isOpen(.downloads), let source else { return nil }
        let request = TidyDownloads.Request(file: (path as NSString).lastPathComponent, source: source, downloadURL: url, language: Shell.maxLanguage)
        guard case .success(let name) = await downloadName(request) else { return nil }
        return name
    }
    func downloadName(_ request: TidyDownloads.Request) async -> Result<String?, Max.Problem> {
        var problem: Max.Problem?
        let answer = await TidyDownloads.answer(request) { [yorMax] instructions in
            switch await yorMax.ask(DesktopMax.download(request, instructions: instructions)) {
            case .success(let reply): return DesktopMax.downloadName(reply.text)
            case .failure(let why):
                problem = why
                return nil
            }
        }
        if let problem { return .failure(problem) }
        return .success(answer.flatMap { TidyDownloads.clean($0, original: request.file) })
    }
}
#endif
