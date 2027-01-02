#if !canImport(Darwin)
import CraCore
import Foundation

// Max in the places that were there before it: Instant Links from the command bar, a sentence in the Library, an easel from a
// folder, a Boost from a sentence, and Notify Me's judge. What a model gives is checked by CraCore, and shown before it does anything.

// MARK: Instant Links

/// Shift+Return in the bar (the Mac's InstantLinksService). Here the links are listed first, and open when the person says so.
@MainActor
final class InstantLinksService {
    static let shared = InstantLinksService()
    func isAvailable(_ store: SidebarStore) -> Bool { Shared.running?.yorMax.offers(.instantLinks) == true }
    func prewarm(_ store: SidebarStore) {}
}

extension Shell {
    func instantLinks(_ phrase: String, engine: ChromiumSearchEngine) {
        guard !incognito, let call = DesktopMax.instantLinks(phrase) else { return }
        agreeing(to: .instantLinks) { [weak self] in
            guard let self else { return }
            openMax(.links, over: nil)
            let space = store.focusedSpaceID, profile = store.profilePath(space: space)
            maxTurn(phrase) { [weak self] show in
                guard let self else { return nil }
                let plan: InstantLinks.Plan
                switch await yorMax.ask(call) {
                case .success(let reply): plan = DesktopMax.links(reply.text, phrase: phrase)
                case .failure(let problem): return problem
                }
                show { $0.note = InstantLinks.searchingTitle }
                var urls: [URL] = [], seen: Set<String> = []
                for search in InstantLinks.openings(for: plan) {
                    for url in await Self.results(search, engine: engine, profile: profile) where seen.insert(url.absoluteString).inserted { urls.append(url) }
                    guard !Task.isCancelled else { return nil }
                }
                guard !urls.isEmpty else { return .noLinks }
                show { turn in
                    turn.note = nil
                    turn.text = plan.title
                    turn.sources = urls.map { .init(title: LinkSummaryPolicy.displayAddress($0), site: DesktopMax.domain($0.absoluteString)) }
                    turn.opens = plan.format == .folder ? L10n.desktop("Open in a folder") : plan.format == .split && urls.count > 1 ? L10n.desktop("Open in a split view") : L10n.desktop("Open all")
                    self.maxCard?.sources[turn.n] = urls
                    self.maxCard?.plans[turn.n] = (plan, space)
                }
                return nil
            }
        }
    }

    /// Google's first results, read in a page no one sees; another engine's results page is opened itself, as on the Mac.
    private static func results(_ search: InstantLinks.Search, engine: ChromiumSearchEngine, profile: String?) async -> [URL] {
        guard InstantLinks.readsResults(of: engine) else { return URL(string: engine.searchURL(search.query)).map { [$0] } ?? [] }
        let google = InstantLinks.googleURL(for: search.query)
        var page: HiddenPage?
        let said = await withCheckedContinuation { (then: CheckedContinuation<String?, Never>) in
            page = HiddenPage(url: google.absoluteString, profilePath: profile, script: InstantLinks.resultsScript(limit: search.count), timeout: 10) { then.resume(returning: $0) }
        }
        _ = page
        let links = said.map { InstantLinks.results(fromJSON: $0, limit: search.count).links } ?? []
        return links.isEmpty ? [google] : links
    }

    /// The card's button: all of them, as what was typed says (InstantLinksService.open).
    func openLinks(_ turn: Int) -> Bool {
        guard let urls = maxCard?.sources[turn], let (plan, space) = maxCard?.plans[turn], !urls.isEmpty, store.space(space) != nil, !store.isLocked(space: space) else { return false }
        closeMax()
        let ids = urls.enumerated().map { store.createTab(url: $1.absoluteString, in: space, select: false, index: $0, window: window).id }
        var first = ids[0]
        switch plan.format {
        case .split where ids.count > 1: if let split = store.createSplit(with: ids, at: ids[0]) { first = store.paneID(for: ids[0], in: split) ?? ids[0] }
        case .folder where !store.isBlank(space: space):
            if let pinned = store.space(space)?.pinnedContainerID { store.moveItems(ids, to: store.createFolder(named: plan.title, in: pinned).id, index: nil) }
        default: break
        }
        if store.focusedSpaceID(window: window) == space { store.selectTab(first, window: window) }
        return true
    }

    // MARK: The Library

    /// What is shown while a sentence filters it: the list without the search's own words.
    var librarySought: DesktopLibrary {
        guard maxLibrary != nil else { return library }
        var all = library
        all.search("")
        return all
    }
    func sought(_ e: ArchivedItem) -> Bool {
        maxLibrary?.filter.shows(name: e.item.displayTitle, about: DesktopMax.domain(e.item.tab?.url), day: DesktopMax.day(e.archivedAt), isFile: false) ?? true
    }
    func sought(_ row: DownloadList.Listed) -> Bool {
        guard let filter = maxLibrary?.filter else { return true }
        let from = switch row { case .finished(let e): downloads.origins[e.path]; case .live(let l): l.url as String? }
        return filter.shows(name: row.name, about: DesktopMax.domain(from), day: DesktopMax.day(row.date), isFile: true)
    }
    var canSeek: Bool { yorMax.offers(.library) && !incognito && (library.page == .archive || library.page == .downloads) }

    /// The sentence in its search becomes a filter: the list stays here.
    func seekInLibrary() -> Bool {
        let sentence = library.query.trimmingCharacters(in: .whitespacesAndNewlines), page = library.page
        guard canSeek, maxSeeks == nil, let call = DesktopMax.library(sentence, day: Max.today) else { return false }
        agreeing(to: .library) { [weak self] in
            guard let self, library.page == page else { return }
            maxSeeks = Task { [weak self] in
                let answer = await self?.yorMax.ask(call)
                guard let self else { return }
                maxSeeks = nil
                guard library.page == page, library.query.trimmingCharacters(in: .whitespacesAndNewlines) == sentence, let answer else { return }
                switch answer {
                case .success(let reply):
                    guard let filter = DesktopMax.libraryFilter(reply.text) else { return toast(L10n.desktop("Max found nothing to look for in that sentence.")) }
                    maxLibrary = (filter, filter.line)
                case .failure(let problem): toast(problem.message)
                }
            }
        }
        return true
    }

    // MARK: An easel from a folder

    /// The pages of the folder Max may read, in its order.
    private func readable(in folder: UUID) -> [SidebarItem] {
        store.children(of: folder).flatMap { $0.isTab ? [$0] : readable(in: $0.id) }.filter { $0.tab?.url.hasPrefix("http") == true && maxRefusal($0.id) == nil }
    }

    func easelWithMax(_ folder: UUID) -> Bool {
        guard yorMax.offers(.easel), !incognito, little == nil, let item = store.item(folder), item.isFolder else { return false }
        let tabs = Array(readable(in: folder).prefix(DesktopMax.mostPages)), name = item.displayTitle
        guard !tabs.isEmpty else {
            toast(L10n.desktop("There is no page in this folder Max can read."))
            return true
        }
        agreeing(to: .easel) { [weak self] in
            guard let self else { return }
            openMax(.easel(folder), over: nil)
            maxTurn(name) { [weak self] show in
                guard let self, let model = yorMax.state.fast else { return nil }
                var sides: [DesktopMax.Side] = [], pages: [(title: String, url: String)] = []
                for (i, tab) in tabs.enumerated() {
                    show { $0.note = L10n.desktop("Reading page \(i + 1) of \(tabs.count)…") }
                    guard !Task.isCancelled else { return nil }
                    guard store.item(tab.id) != nil, case .success(let read) = await maxReadAnywhere(tab.id) else { continue }
                    sides.append(.init(page: read))
                    pages.append((tab.displayTitle, tab.tab?.url ?? ""))
                }
                guard let asked = DesktopMax.easel(name, pages: sides, model: model, language: Self.maxLanguage) else { return .noText }
                show { $0.note = L10n.desktop("Writing the notes…") }
                switch await yorMax.ask(asked.call) {
                case .failure(let problem): return problem
                case .success(let reply):
                    guard let notes = DesktopMax.notes(reply.text, pages: asked.pages, name: name) else { return .unreadable }
                    guard !Task.isCancelled else { return nil }
                    let easel = DesktopMax.easel(notes, pages: pages)
                    EaselFiles.store(easel.id).saveNow(easel)
                    shared.listed(easel)
                    show { turn in
                        turn.note = sides.count < tabs.count ? L10n.desktop("Some pages couldn’t be read.") : nil
                        turn.text = notes.summary
                    }
                    let tab = store.createTab(url: easel.url, title: easel.title, select: true, window: window)
                    show { turn in
                        turn.steps = [.init(title: easel.title, why: L10n.desktop("The easel with these notes"))]
                        self.maxCard?.steps[turn.n] = [tab.id]
                    }
                    return nil
                }
            }
        }
        return true
    }

    /// A tab's page, loaded where no one sees it when the tab sleeps. The engine keeps that one off this computer and the local network.
    private func maxReadAnywhere(_ id: UUID) async -> Result<AskOnPagePrompt.Page, Max.Problem> {
        if hasPage(id) { return await maxRead(id) }
        guard let url = store.item(id)?.tab?.url, PageWatchPolicy.canWatch(url: url, incognito: false) else { return .failure(.noText) }
        let said = await shared.read(hidden: url, script: Self.maxReadScript, folder: store.profile(store.profileID(item: id))?.directoryName)
        return maxPage(said, asked: id)
    }

    // MARK: A Boost from a sentence

    func boostWithMax(_ sentence: String) -> Bool {
        guard let id = boost?.boost.id, let page = store.selectedTabID, maxBoost == nil, !sentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if let refusal = yorMax.offers(.boost) ? maxRefusal(page) : .off {
            toast(refusal.message)
            return true
        }
        agreeing(to: .boost, on: page) { [weak self] in
            self?.maxBoost = Task { [weak self] in
                defer { self?.maxBoost = nil }
                guard let self, let outline = await shared.answer(page, DesktopMax.outlineScript), !outline.isEmpty, maxRefusal(page) == nil, let call = DesktopMax.boost(sentence, outline: outline) else { return }
                let answer = await yorMax.ask(call)
                guard boost?.boost.id == id, store.selectedTabID(window: window) == page, !Task.isCancelled else { return }
                switch answer {
                case .success(let reply):
                    guard let idea = DesktopMax.boostIdea(reply.text) else { return toast(L10n.desktop("Max found no safe way to do that here.")) }
                    addToBoost(idea.css)
                    toast(L10n.desktop("Added to the Boost’s code. Undo takes it back."))
                case .failure(let problem): toast(problem.message)
                }
            }
        }
        return true
    }
}

// MARK: Notify Me

/// Max judges a changed page when the person turned that on; the words do otherwise, and when Max couldn't.
enum MaxWatch {
    /// The page being looked at may be one nothing is sent from.
    @MainActor private static var max: Max? {
        guard let max = Shared.running?.yorMax, max.isOpen(.notify), let id = PageWatchService.shared.checkingID, let watch = PageWatchService.shared.watch(id: id),
              DesktopMax.refusal(url: watch.url, incognito: false, locked: false, excluded: max.state.excluded) == nil else { return nil }
        return max
    }
    private static let asks = DesktopMax.watchCalls { call in
        guard let max = await max else { return .failed }
        switch await max.ask(call) {
        case .success(let reply): return reply.end == .refused ? .refused : .answer(reply.text)
        case .failure: return .failed
        }
    }
    private static func either<T>(_ model: @escaping PageWatchModelCalls.Call<T>, _ words: @escaping PageWatchModelCalls.Call<T>) -> PageWatchModelCalls.Call<T> {
        { request in
            if await max != nil {
                let said = await model(request)
                if case .failed = said {} else { return said }
            }
            return await words(request)
        }
    }
    static var calls: PageWatchModelCalls {
        let (model, words) = (asks, PageWatchWords.calls)
        return PageWatchModelCalls(condition: either(model.condition, words.condition), question: either(model.question, words.question), amounts: either(model.amounts, words.amounts),
                                   evidence: either(model.evidence, words.evidence), line: either(model.line, words.line), lines: either(model.lines, words.lines),
                                   anyChange: either(model.anyChange, words.anyChange), countTokens: words.countTokens, estimatedTokenCount: words.estimatedTokenCount)
    }
}
#endif
