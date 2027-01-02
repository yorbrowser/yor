#if !canImport(Darwin)
import CraCore
import Foundation

// Yor Max in a window: the question before a feature's first time, what may be read of a page, and the card over the pages that
// Ask on Page, Compare, Explain and the others answer in (UI/AskOnPageCard.swift). An answer is text to show: nothing in it is run.

/// The card, as the interface draws it.
struct MaxCardState: Encodable {
    struct Quote: Encodable, Equatable {
        var text: String
        /// "verified": Find on Page; "missing": it isn't in what was sent; "waiting": still being written.
        var state: String
        /// Of a comparison: the site it is from.
        var site: String?
    }
    struct Source: Encodable, Equatable { var title, site: String }
    struct Step: Encodable, Equatable { var title, why: String }
    struct Table: Encodable, Equatable { var left, right: String; var rows: [[String]] }
    struct Turn: Encodable, Equatable {
        var n: Int
        var question: String
        var note: String?
        var text = ""
        /// Where its key words are, in UTF-16 units: from, and how many.
        var bold: [Int]?
        var quotes: [Quote] = []
        var table: Table?
        var sources: [Source] = []
        var steps: [Step] = []
        /// The button that opens all of `sources`.
        var opens: String?
        var problem: String?
        /// Settings is where that is put right.
        var settings: Bool?
        /// It can be asked again.
        var again: Bool?
        var busy = true
    }
    var n: Int
    /// The page it is over; none: the window's corner.
    var page: UUID?
    var title: String
    var turns: [Turn]
    /// A field to go on asking; none: this card only answers.
    var placeholder: String?
    /// A question ready to ask, before the first.
    var suggestion: String?
    /// The strong model's switch, where there is one.
    var strong: Bool?
    var busy: Bool
    /// "Claude": who answers.
    var by: String
    /// The question's colour and the button's, in the space's own, on a pale card and a dark one (AskOnPageTone).
    var tone: [String]
}

/// What the shell keeps of it.
struct MaxCard {
    enum Kind: Equatable {
        case ask(UUID)
        case compare([UUID])
        case file(name: String)
        case easel(UUID)
        case explain, translate, resume, answer, links
    }
    var n: Int
    var kind: Kind
    var page: UUID?
    /// The document it talks about: another one closes it.
    var urls: [UUID: String] = [:]
    var turns: [MaxCardState.Turn] = []
    var history = AskOnPage.History()
    var file: Data?
    var strong = false
    /// What a click goes to, by turn: addresses the provider gave and tabs, never what a model wrote.
    var sources: [Int: [URL]] = [:]
    var steps: [Int: [UUID]] = [:]
    /// Of Instant Links: how they open, and in which space.
    var plans: [Int: (plan: InstantLinks.Plan, space: UUID)] = [:]
    /// Which page each quote is of, and its own characters there.
    var quotes: [Int: [(page: UUID, text: String)]] = [:]
}

/// An answer that comes once, or never.
@MainActor
private final class Once<T: Sendable> {
    private var then: CheckedContinuation<T, Never>?
    init(_ then: CheckedContinuation<T, Never>) { self.then = then }
    func give(_ value: T) {
        then?.resume(returning: value)
        then = nil
    }
}

extension Shared {
    /// What `expression` gives on the page; nil when it doesn't answer in time.
    func answer(_ page: UUID, _ expression: String, within seconds: Double = 8) async -> String? {
        await withCheckedContinuation { then in
            let once = Once<String?>(then)
            ask(page, expression) { once.give($0) }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(seconds))
                once.give(nil)
            }
        }
    }
}

extension Shell {
    var yorMax: Max { shared.yorMax }
    static var maxLanguage: String { DesktopTexts.preferred.first.flatMap { Locale(identifier: "en_US").localizedString(forLanguageCode: $0) } ?? "English" }
    static var maxDate: String { Date().formatted(Date.FormatStyle(date: .complete, time: .omitted, locale: Locale(identifier: "en_US"))) }

    // MARK: The person's yes

    /// Runs `then` once the person has agreed to what `feature` sends, which is asked the first time and for each provider.
    func agreeing(to feature: DesktopMax.Feature, on page: UUID? = nil, then: @escaping @MainActor () -> Void) {
        guard let provider = yorMax.state.provider, yorMax.offers(feature) else { return toast(DesktopMax.Refusal.off.message) }
        guard !yorMax.state.hasAgreed(feature) else { return then() }
        let site = page.flatMap { DesktopMax.site(maxURL($0)) }
        let actions = [DialogAction(L10n.tr("Continue")), .cancel] + (site.map { [DialogAction(L10n.desktop("Not on \($0)"), role: .secondary)] } ?? [])
        let whom = yorMax.state.account.map { provider == .local ? L10n.desktop("your local model at \($0.base.host() ?? "")") : provider.company } ?? provider.company
        ask(DesktopDialog(title: L10n.desktop("\(feature.title) with Max?"), message: L10n.desktop("This sends to \(whom): \(feature.sends).") + "\n\n" + provider.dataNote, actions: actions)) { [weak self] n, _ in
            guard let self else { return }
            if n == 2, let site {
                yorMax.change { if !$0.excluded.contains(site) { $0.excluded.append(site) } }
                return toast(L10n.desktop("Max sends nothing from \(site)"))
            }
            // Another provider was chosen meanwhile: that is another question.
            guard n == 0, yorMax.state.provider == provider else { return }
            yorMax.change { $0.agreed[feature] = provider }
            then()
        }
    }

    // MARK: What may be read

    func maxURL(_ page: UUID) -> String { littlePage?.id == page ? littlePage?.url ?? "" : peeks[page]?.url ?? store.item(page)?.tab?.url ?? "" }

    /// Why nothing of the page may go out, by where it is.
    func maxRefusal(_ page: UUID, url: String? = nil) -> DesktopMax.Refusal? {
        let tab = peeks[page]?.source ?? page
        let locked = store.item(tab) != nil ? store.isLocked(item: tab) : store.isLocked(space: store.focusedSpaceID)
        return DesktopMax.refusal(url: url ?? maxURL(page), incognito: incognito || store.isIncognito(item: tab), locked: locked, excluded: yorMax.state.excluded)
    }

    /// The page's text, after every reason not to send it. The document says itself where it is: the tab may be on its way elsewhere.
    func maxRead(_ page: UUID) async -> Result<AskOnPagePrompt.Page, Max.Problem> {
        if let refusal = maxRefusal(page) { return .failure(.refused(refusal)) }
        guard hasPage(page) else { return .failure(.noText) }
        return maxPage(await shared.answer(page, Self.maxReadScript) ?? "", asked: page)
    }
    static let maxReadScript = "(s=>s==='plain'?JSON.stringify({result:{value:\(AskOnPageContent.script)}}):s)(\(DesktopMax.sensitiveFieldsScript))"
    /// What `maxReadScript` said of it.
    func maxPage(_ said: String, asked page: UUID) -> Result<AskOnPagePrompt.Page, Max.Problem> {
        if said == "sensitive" { return .failure(.refused(.sensitiveFields)) }
        struct Where: Decodable { struct Result: Decodable { struct Value: Decodable { var url: String }; var value: Value? }; var result: Result }
        guard let url = (try? JSONDecoder().decode(Where.self, from: Data(said.utf8)))?.result.value?.url else { return .failure(.noText) }
        if let refusal = maxRefusal(page, url: url) { return .failure(.refused(refusal)) }
        return AskOnPageContent.page(evaluation: said, expectedURL: url).map { .success($0) } ?? .failure(.noText)
    }

    /// The words selected on the page. A field's are never read.
    private func maxSelection(_ page: UUID) async -> Result<String, Max.Problem> {
        if let refusal = maxRefusal(page) { return .failure(.refused(refusal)) }
        let said = await shared.answer(page, "(s=>s==='plain'?'plain'+(getSelection()?.toString()||'').slice(0,\(DesktopMax.longestPassage)):s)(\(DesktopMax.sensitiveFieldsScript))") ?? ""
        guard said.hasPrefix("plain") else { return .failure(said == "sensitive" ? .refused(.sensitiveFields) : .noText) }
        let text = said.dropFirst(5).trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? .failure(.noSelection) : .success(text)
    }

    // MARK: The card

    var maxCardState: MaxCardState? {
        guard let card = maxCard else { return nil }
        // Over its own page, and there when the person comes back to it.
        if let page = card.page { guard shownPage == page || panesShown.contains(page) else { return nil } }
        let busy = card.turns.last?.busy == true
        var title = "", placeholder: String?, strong: Bool?
        switch card.kind {
        case .ask: (title, placeholder) = (L10n.tr("Ask on Page"), L10n.desktop("Ask about this page…"))
        case .compare: (title, placeholder) = (L10n.desktop("Compare"), L10n.desktop("What do you want to compare?"))
        case .file(let name): (title, placeholder) = (name, L10n.desktop("Ask about this file…"))
        case .explain: title = L10n.desktop("Explain")
        case .translate: title = L10n.tr("Translate")
        case .resume: title = L10n.desktop("Where was I?")
        case .answer: title = L10n.desktop("Answer")
        case .links: title = InstantLinks.settingsTitle
        case .easel: title = L10n.desktop("Notes from a folder")
        }
        var suggestion: String?
        if case .ask = card.kind, card.turns.isEmpty { suggestion = L10n.desktop("Summarize this page") }
        if placeholder != nil, let long = yorMax.state.strong, long.id != yorMax.state.fast?.id { strong = card.strong }
        let theme = store.focusedSpace.theme, tone = AskOnPageTone(themeHex: theme.accent ?? theme.colors.first ?? "#DDDDDD")
        let css = { (c: AskOnPageTone.RGB) in "rgb(\(Int((c.r * 255).rounded())) \(Int((c.g * 255).rounded())) \(Int((c.b * 255).rounded())))" }
        return .init(n: card.n, page: card.page, title: title, turns: card.turns, placeholder: placeholder, suggestion: suggestion, strong: strong, busy: busy, by: yorMax.state.provider?.name ?? "", tone: [css(tone.questionOnLight), css(tone.questionOnDark)])
    }

    @discardableResult
    func openMax(_ kind: MaxCard.Kind, over page: UUID?) -> Int {
        closeMax()
        maxCards += 1
        var card = MaxCard(n: maxCards, kind: kind, page: page)
        switch kind {
        case .ask(let id): card.urls = [id: maxURL(id)]
        case .compare(let ids): for id in ids { card.urls[id] = maxURL(id) }
        default: break
        }
        maxCard = card
        order("focusInterface")
        return card.n
    }
    func closeMax() {
        maxTask?.cancel()
        (maxTask, maxCard) = (nil, nil)
    }
    /// Its page went, or is another one now: what was read isn't there any more.
    func maxPageMoved(_ id: UUID, to url: String?) {
        guard let before = maxCard?.urls[id], url == nil || url?.prefix(while: { $0 != "#" }) != before.prefix(while: { $0 != "#" }) else { return }
        closeMax()
    }

    /// Runs `work` for a new turn of the card; its answer goes nowhere once the card is another.
    func maxTurn(_ question: String, _ work: @escaping @MainActor (_ show: @escaping @MainActor ((inout MaxCardState.Turn) -> Void) -> Void) async -> Max.Problem?) {
        guard let n = maxCard?.n, maxCard?.turns.last?.busy != true else { return }
        let turn = (maxCard?.turns.last?.n ?? 0) + 1
        maxCard?.turns.append(.init(n: turn, question: question))
        let show: @MainActor ((inout MaxCardState.Turn) -> Void) -> Void = { [weak self] change in
            guard let self, maxCard?.n == n, let at = maxCard?.turns.firstIndex(where: { $0.n == turn }) else { return }
            // On a copy: `change` may look at the card.
            guard var now = maxCard?.turns[at] else { return }
            change(&now)
            maxCard?.turns[at] = now
        }
        maxTask = Task { [weak self] in
            let problem = await work(show)
            // Stopped by the person: what came stays, without a reproach.
            guard !Task.isCancelled else { return }
            show { turn in
                turn.busy = false
                if let problem { (turn.note, turn.problem, turn.settings, turn.again) = (nil, problem.message, problem.inSettings ? true : nil, problem.inSettings ? nil : true) }
                turn.quotes = turn.quotes.map { $0.state == "waiting" ? .init(text: $0.text, state: "missing", site: $0.site) : $0 }
            }
            self?.maxTask = nil
        }
    }

    /// The end of an answer that isn't a whole one.
    private static func cut(_ reply: DesktopMax.Reply) -> String? {
        switch reply.end {
        case .refused: L10n.desktop("The model declined to answer.")
        case .cut: L10n.desktop("The answer was cut off.")
        case .tooShort: L10n.desktop("The answer was too long and stops here.")
        case .complete, .broken, nil: nil
        }
    }

    /// The card's field: another question to the same page, panes or file.
    private func maxAsks(_ typed: String, strong: Bool) -> Bool {
        let question = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let card = maxCard, !question.isEmpty, card.turns.last?.busy != true else { return false }
        maxCard?.strong = strong
        switch card.kind {
        case .ask(let page): agreeing(to: .ask, on: page) { [weak self] in self?.maxAsk(question, page) }
        case .compare(let pages): agreeing(to: .compare, on: pages.first) { [weak self] in self?.maxCompare(question, pages) }
        case .file: agreeing(to: .files) { [weak self] in self?.maxFile(question) }
        default: return false
        }
        return true
    }
    private var maxRole: DesktopMax.Role { maxCard?.strong == true ? .strong : .fast }

    // MARK: Ask on Page

    /// Whether the find bar has Ask on this page (AskOnPagePolicy.showsAsk).
    func canAsk(_ page: UUID) -> Bool { yorMax.offers(.ask) && little == nil && maxRefusal(page) == nil }

    /// The find bar's Ask, or its Return when the words aren't on the page; without words, the card waits for a question.
    func askMax(_ question: String, on page: UUID) {
        if let refusal = yorMax.offers(.ask) ? maxRefusal(page) : .off { return toast(refusal.message) }
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        agreeing(to: .ask, on: page) { [weak self] in
            guard let self else { return }
            if pageTurn.find?.page == page { closeFind() }
            openMax(.ask(page), over: page)
            if !question.isEmpty { maxAsk(question, page) }
        }
    }

    private func maxAsk(_ question: String, _ page: UUID) {
        guard let model = yorMax.state.model(maxRole), let history = maxCard?.history else { return }
        let role = maxRole
        maxTurn(question) { [weak self] show in
            guard let self else { return nil }
            let read: AskOnPagePrompt.Page
            switch await maxRead(page) {
            case .success(let page): read = page
            case .failure(let problem): return problem
            }
            guard let asked = await DesktopMax.ask(question, page: read, history: history, model: model, language: Self.maxLanguage, date: Self.maxDate) else { return .failed(.tooLong, yorMax.state.provider ?? .local) }
            if let line = AskOnPagePrompt.fractionLine(asked.fitted.fractionRead) { show { $0.note = line } } else if asked.fitted.isPartialPage { show { $0.note = L10n.tr("This page was long, so I read part of it.") } }
            let result = await yorMax.ask(asked.call, role: role) { reply in show { $0.take(DesktopMax.answering(reply, form: asked.fitted.form)) } }
            switch result {
            case .failure(let problem): return problem
            case .success(let reply):
                let end = Self.cut(reply)
                guard let answer = DesktopMax.answer(reply, to: asked.fitted) else {
                    guard let end else { return .unreadable }
                    show { $0.problem = end }
                    return nil
                }
                show { turn in
                    turn.take(answer)
                    turn.problem = end
                    self.maxCard?.quotes[turn.n] = answer.quotes.map { (page, $0.findText) }
                }
                if reply.end == .complete { maxCard?.history.append(.init(question: question, answer: answer.historyText)) }
                return nil
            }
        }
    }

    /// Find on Page: the quote is looked for in the page as it is now, and shown there.
    private func maxFind(_ turn: Int, _ n: Int) -> Bool {
        guard let quotes = maxCard?.quotes[turn], quotes.indices.contains(n) else { return false }
        let (page, text) = quotes[n], url = maxCard?.urls[page] ?? "", lease = UUID(), card = maxCard?.n
        let wrapped = { (script: String) in "JSON.stringify({result:{value:\(script)}})" }
        Task {
            var found = false
            if case .match(let match)? = AskOnPageQuoteDOM.result(await shared.answer(page, wrapped(AskOnPageQuoteDOM.lookup(text, url: url, lease: lease)))) {
                found = AskOnPageQuoteDOM.effected(await shared.answer(page, wrapped(AskOnPageQuoteDOM.effect(text, url: url, lease: lease, match: match)))) == true
            }
            guard maxCard?.n == card, let at = maxCard?.turns.firstIndex(where: { $0.n == turn }), maxCard?.turns[at].quotes.indices.contains(n) == true else { return }
            guard found else { return maxCard!.turns[at].quotes[n].state = "missing" }
            within { if page != self.shownPage, self.store.item(page) != nil { self.store.selectTab(page, window: self.window) } }
            order("findText", id: page, text: text, n: 1)
        }
        return true
    }

    // MARK: Compare two panes

    var canCompare: Bool { yorMax.offers(.compare) && little == nil && panesShown.count == 2 && panesShown.allSatisfy { maxRefusal($0) == nil } }
    func compareWithMax() {
        let pages = panesShown
        guard yorMax.offers(.compare), pages.count == 2 else { return toast(L10n.desktop("Put two pages side by side to compare them.")) }
        if let refusal = pages.lazy.compactMap({ self.maxRefusal($0) }).first { return toast(refusal.message) }
        agreeing(to: .compare, on: pages.first) { [weak self] in
            guard let self, panesShown == pages else { return }
            openMax(.compare(pages), over: pages.last)
        }
    }
    private func maxCompare(_ question: String, _ pages: [UUID]) {
        guard let model = yorMax.state.model(maxRole) else { return }
        let role = maxRole
        maxTurn(question) { [weak self] show in
            guard let self else { return nil }
            var sides: [DesktopMax.Side] = []
            for page in pages {
                switch await maxRead(page) {
                case .success(let read): sides.append(.init(page: read))
                case .failure(let problem): return problem
                }
            }
            guard let asked = DesktopMax.compare(question, sides, model: model, language: Self.maxLanguage) else { return .unreadable }
            switch await yorMax.ask(asked.call, role: role, onText: { reply in show { $0.text = (DesktopMax.partial(reply.text)?["answer"] as? String).map(DesktopMax.plain) ?? "" } }) {
            case .failure(let problem): return problem
            case .success(let reply):
                guard let answer = DesktopMax.comparison(reply.text, sides: asked.sides) else {
                    guard let end = Self.cut(reply) else { return .unreadable }
                    show { $0.problem = end }
                    return nil
                }
                let quotes = zip(pages.indices, [answer.leftQuote, answer.rightQuote]).compactMap { at, text in text.map { (at, $0) } }
                show { turn in
                    turn.text = answer.answer
                    turn.table = answer.rows.isEmpty ? nil : .init(left: asked.sides[0].site, right: asked.sides[1].site, rows: answer.rows.map { [$0.label, $0.left, $0.right] })
                    turn.quotes = quotes.map { .init(text: $0.1, state: "verified", site: asked.sides[$0.0].site) }
                    self.maxCard?.quotes[turn.n] = quotes.map { (pages[$0.0], $0.1) }
                }
                return nil
            }
        }
    }

    // MARK: A passage

    /// Explains or translates what is selected on the page; `text`: what the engine's menu already took of it.
    func maxPassage(_ feature: DesktopMax.Feature, text: String? = nil, on page: UUID) {
        if let refusal = yorMax.offers(feature) ? maxRefusal(page) : .off { return toast(refusal.message) }
        agreeing(to: feature, on: page) { [weak self] in
            guard let self else { return }
            let title = store.item(page)?.displayTitle ?? "", url = maxURL(page)
            openMax(feature == .explain ? .explain : .translate, over: page)
            maxCard?.urls = [page: url]
            maxTurn("") { [weak self] show in
                guard let self else { return nil }
                let passage: String
                // Read again in the page, which says whether it may be.
                switch await maxSelection(page) {
                case .success(let selected): passage = selected
                case .failure(.noSelection) where text?.isEmpty == false: passage = text ?? ""
                case .failure(let problem): return problem
                }
                show { $0.question = passage.count > 140 ? passage.prefix(140) + "…" : passage }
                guard let call = feature == .explain ? DesktopMax.explain(passage, title: title, url: url, language: Self.maxLanguage) : DesktopMax.translate(passage, language: Self.maxLanguage) else { return .noSelection }
                return await maxPlain(call, show)
            }
        }
    }

    /// An answer in plain text, as it comes.
    private func maxPlain(_ call: DesktopMax.Call, role: DesktopMax.Role = .fast, _ show: @escaping @MainActor ((inout MaxCardState.Turn) -> Void) -> Void) async -> Max.Problem? {
        switch await yorMax.ask(call, role: role, onText: { reply in show { $0.text = DesktopMax.plain(reply.text) } }) {
        case .failure(let problem): return problem
        case .success(let reply):
            let text = DesktopMax.plain(reply.text).trimmingCharacters(in: .whitespacesAndNewlines), end = Self.cut(reply)
            guard !text.isEmpty || end != nil else { return .unreadable }
            show { turn in
                (turn.text, turn.problem) = (text, end)
                turn.sources = reply.sources.map { .init(title: $0.title, site: DesktopMax.domain($0.url.absoluteString)) }
                self.maxCard?.sources[turn.n] = reply.sources.map(\.url)
            }
            return nil
        }
    }

    // MARK: A PDF or a picture

    /// Of this computer: a download, or the file the tab shows.
    func askMax(file path: String) {
        guard yorMax.offers(.files) else { return toast(DesktopMax.Refusal.off.message) }
        guard !incognito else { return toast(DesktopMax.Refusal.incognito.message) }
        let url = URL(fileURLWithPath: path), size = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.intValue ?? 0
        guard size <= DesktopMax.longestPDF else { return toast(DesktopMax.DocumentProblem.tooBig.message) }
        guard size > 0, let data = try? Data(contentsOf: url), let model = yorMax.state.fast else { return toast(DesktopMax.DocumentProblem.unknown.message) }
        // Said before a question is typed.
        if case .failure(let problem) = DesktopMax.file("?", data, model: model, language: "English") { return toast(problem.message) }
        agreeing(to: .files) { [weak self] in
            guard let self else { return }
            openMax(.file(name: url.lastPathComponent), over: shownPage)
            maxCard?.file = data
        }
    }
    /// The file the open tab shows, when Max can be asked about it.
    var shownFile: String? {
        guard yorMax.offers(.files), !incognito, let url = URL(string: shownURL), url.isFileURL, ["pdf", "png", "jpg", "jpeg", "gif", "webp"].contains(url.pathExtension.lowercased()) else { return nil }
        return url.path
    }
    private func maxFile(_ question: String) {
        guard let data = maxCard?.file, let model = yorMax.state.model(maxRole) else { return }
        let role = maxRole
        maxTurn(question) { [weak self] show in
            guard let self else { return nil }
            switch DesktopMax.file(question, data, model: model, language: Self.maxLanguage) {
            case .failure(let problem): return .file(problem)
            case .success(let call): return await maxPlain(call, role: role, show)
            }
        }
    }

    // MARK: The command bar's answer

    func answerWithMax(_ question: String, web: Bool) {
        let feature: DesktopMax.Feature = web ? .webSearch : .answer
        guard !incognito else { return toast(DesktopMax.Refusal.incognito.message) }
        agreeing(to: feature) { [weak self] in
            guard let self, let call = DesktopMax.answer(question, language: Self.maxLanguage, date: Self.maxDate, web: web) else { return }
            openMax(.answer, over: nil)
            maxTurn(question) { [weak self] show in await self?.maxPlain(call, show) }
        }
    }

    // MARK: Where was I?

    /// The tabs of the space it may tell of.
    private var resumable: [(id: UUID, title: String, url: String)] {
        guard let space = store.spaces[store.focusedSpaceID], !store.isLocked(space: space.id) else { return [] }
        // A split's panes and what is in closed folders too, unlike the rows one picks; today's first.
        return [space.todayContainerID, space.pinnedContainerID].flatMap(store.tabs(under:)).compactMap { item in
            guard let url = item.tab?.url, maxRefusal(item.id) == nil else { return nil }
            return (item.id, item.displayTitle, url)
        }
    }
    var canResume: Bool { yorMax.offers(.resume) && little == nil && !incognito && resumable.count >= 2 }
    func resumeWithMax() {
        let tabs = resumable
        guard let call = DesktopMax.resume(tabs, language: Self.maxLanguage) else { return toast(L10n.desktop("There are too few tabs here to tell.")) }
        agreeing(to: .resume) { [weak self] in
            guard let self else { return }
            openMax(.resume, over: nil)
            maxTurn("") { [weak self] show in
                guard let self else { return nil }
                switch await yorMax.ask(call, onText: { reply in show { $0.text = (DesktopMax.partial(reply.text)?["summary"] as? String).map(DesktopMax.plain) ?? "" } }) {
                case .failure(let problem): return problem
                case .success(let reply):
                    guard let found = DesktopMax.resumed(reply.text, tabs: tabs) else { return .unreadable }
                    show { turn in
                        turn.text = found.summary
                        turn.steps = found.steps.map { .init(title: $0.title, why: $0.why) }
                        self.maxCard?.steps[turn.n] = found.steps.map(\.tab)
                    }
                    return nil
                }
            }
        }
    }

    /// The features with a place in a menu or a field, for the interface.
    var maxOffers: [String]? {
        guard !incognito else { return nil }
        let all = [DesktopMax.Feature.explain, .translate, .files, .easel, .boost, .library].filter(yorMax.offers).map(\.rawValue)
        return all.isEmpty ? nil : all
    }

    // MARK: Commands

    static let maxCommands: Set<String> = ["maxAsk", "maxCompare", "maxExplain", "maxFile", "maxResume", "maxSettings"]
    func offersMax(_ id: String) -> Bool {
        switch id {
        case "maxSettings": true
        case "maxAsk": yorMax.offers(.ask)
        case "maxCompare": yorMax.offers(.compare)
        case "maxExplain": yorMax.offers(.explain)
        case "maxFile": yorMax.offers(.files)
        case "maxResume": yorMax.offers(.resume)
        default: false
        }
    }
    func perform(max id: String) {
        switch id {
        case "maxSettings": open(settings: .max)
        case "maxAsk": if let page = shownPage { askMax("", on: page) }
        case "maxCompare": compareWithMax()
        case "maxExplain": if let page = shownPage { maxPassage(.explain, on: page) }
        case "maxFile": if let file = shownFile { askMax(file: file) } else { toast(L10n.desktop("Open a PDF or a picture of this computer first, or choose Ask Max on a download.")) }
        case "maxResume": resumeWithMax()
        default: break
        }
    }

    /// From the interface: the card's buttons, and Settings' (`run(maxSettings:)`).
    func run(max command: ShellCommand) -> Bool {
        if let ran = run(maxSettings: command) { return ran }
        switch command.title {
        case "ask": return maxAsks(command.text ?? "", strong: command.on == true)
        case "close":
            guard maxCard != nil else { return false }
            closeMax()
            order("focusPage")
        case "stop":
            guard let at = maxCard?.turns.indices.last, maxCard?.turns[at].busy == true else { return false }
            maxTask?.cancel()
            maxTask = nil
            maxCard?.turns[at].busy = false
            maxCard?.turns[at].quotes.removeAll { $0.state == "waiting" }
        case "again":
            guard let last = maxCard?.turns.last, last.again == true else { return false }
            switch maxCard?.kind {
            case .ask, .compare, .file:
                maxCard?.turns.removeLast()
                return maxAsks(last.question, strong: maxCard?.strong == true)
            case .explain: if let page = maxCard?.page { maxPassage(.explain, on: page) }
            case .translate: if let page = maxCard?.page { maxPassage(.translate, on: page) }
            case .resume: resumeWithMax()
            case .answer: answerWithMax(last.question, web: false)
            case .links: instantLinks(last.question, engine: commandBar.engine.searchEngine)
            case .easel(let folder): return easelWithMax(folder)
            case nil: return false
            }
        case "quote": return maxFind(command.n ?? 0, Int(command.x ?? 0))
        case "source":
            guard let urls = maxCard?.sources[command.n ?? 0], let at = command.x.map({ Int($0) }), urls.indices.contains(at) else { return false }
            store.createTab(url: urls[at].absoluteString, select: command.on != true, window: window)
        case "openAll": return openLinks(command.n ?? 0)
        case "step":
            guard let tabs = maxCard?.steps[command.n ?? 0], let at = command.x.map({ Int($0) }), tabs.indices.contains(at), store.item(tabs[at]) != nil else { return false }
            store.selectTab(tabs[at], window: window)
        case "copy":
            guard let turn = maxCard?.turns.first(where: { $0.n == command.n }), !turn.text.isEmpty else { return false }
            order("copy", text: turn.text)
            toast(L10n.desktop("Answer copied"))
        case "settings": open(settings: .max)
        default: return false
        }
        return true
    }
}

private extension MaxCardState.Turn {
    mutating func take(_ answer: AskOnPage.Answer) {
        text = answer.text
        bold = answer.isComplete ? answer.emphasisRange.map { [$0.location, $0.length] } : nil
        quotes = answer.quotes.map { .init(text: $0.text, state: $0.state == .verified ? "verified" : $0.state == .notFound ? "missing" : "waiting") }
    }
}
#endif
