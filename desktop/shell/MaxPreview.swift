#if !canImport(Darwin)
import CraCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// 5-Second Previews (LinkSummaryPolicy, LinkSummaryService): Shift held over a link for a second, and what its page says is under it.
// The page is fetched by Yor without cookies, so as anyone sees it, and never from this computer or the local network.

struct LinkPreviewCard: Encodable, Equatable {
    struct Detail: Encodable, Equatable { var icon, label, info: String }
    var page: UUID
    var address: String
    /// The link in its page, in parts of the page's width and height: x, y, width, height. None: the pointer is in a frame of it.
    var at: [Double]?
    var title: String
    var host: String
    var summary: String?
    var details: [Detail] = []
    /// The page's own words, when no model answered; and why.
    var note: String?
    var busy = true
}

/// One page, as anyone is given it: no cookies, one megabyte, and each redirection looked at before it is followed.
final class PreviewFetch: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private enum Event: Sendable { case data(Data), redirect(URL?), refused, end(Bool) }
    private let out: AsyncStream<Event>.Continuation
    private init(_ out: AsyncStream<Event>.Continuation) { self.out = out }

    /// A test's server on this computer, which plays every site: /page/<host>/<path>. What may be fetched is decided on the real address.
    private static let testBase: URL? = {
        let environment = ProcessInfo.processInfo.environment
        guard environment["CRA_TEST_NO_KEYRING"] == "1", let url = environment["CRA_TEST_MAX_BASE"].flatMap(URL.init(string:)), url.scheme == "http", url.host() == "127.0.0.1" else { return nil }
        return url
    }()

    static func page(_ link: URL, httpsOnly: Bool) async -> (html: String, url: URL)? {
        var next = LinkSummaryFetchPolicy.target(link.absoluteString, httpsOnly: httpsOnly), seen: Set<URL> = []
        for _ in 0...LinkSummaryFetchPolicy.maximumRedirects {
            guard let url = next, seen.insert(url).inserted, !Task.isCancelled else { return nil }
            var body = Data(), moved: URL??
            loop: for await event in events(url) {
                switch event {
                case .data(let data):
                    body += data
                    guard body.count <= LinkSummaryFetchPolicy.maximumBytes else { break loop }
                case .redirect(let to): moved = .some(to)
                case .refused: return nil
                case .end(let whole): if !whole { return nil }
                }
            }
            if let moved { next = moved.flatMap { LinkSummaryFetchPolicy.target($0.absoluteString, relativeTo: url, httpsOnly: httpsOnly) }; continue }
            guard !body.isEmpty, !Task.isCancelled else { return nil }
            let kept = body.prefix(LinkSummaryFetchPolicy.maximumBytes)
            return (String(data: kept, encoding: .utf8) ?? String(data: kept, encoding: .isoLatin1) ?? "", url)
        }
        return nil
    }

    private static func events(_ url: URL) -> AsyncStream<Event> {
        let (stream, out) = AsyncStream.makeStream(of: Event.self)
        let c = URLSessionConfiguration.ephemeral
        (c.httpCookieStorage, c.httpShouldSetCookies, c.urlCache, c.urlCredentialStorage) = (nil, false, nil, nil)
        (c.timeoutIntervalForRequest, c.timeoutIntervalForResource) = (LinkSummaryFetchPolicy.timeout, LinkSummaryFetchPolicy.timeout)
        let session = URLSession(configuration: c, delegate: PreviewFetch(out), delegateQueue: nil)
        var asked = URLRequest(url: testBase.map { $0.appending(path: "page/\(url.host() ?? "")\(url.path())") } ?? url, cachePolicy: .reloadIgnoringLocalCacheData)
        asked.setValue("Mozilla/5.0 (compatible; Yor)", forHTTPHeaderField: "User-Agent")
        asked.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        #if os(Windows)
        asked.setValue("close", forHTTPHeaderField: "Connection")
        #endif
        let task = session.dataTask(with: asked)
        out.onTermination = { _ in session.invalidateAndCancel() }
        task.resume()
        return stream
    }

    func urlSession(_: URLSession, task _: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
        // As the site wrote it: what it is relative to is the page's own address.
        out.yield(.redirect(response.value(forHTTPHeaderField: "Location").flatMap(URL.init(string:)) ?? request.url))
        out.finish()
    }
    func urlSession(_: URLSession, dataTask _: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        let type = response.mimeType?.lowercased() ?? "", fine = (200..<300).contains((response as? HTTPURLResponse)?.statusCode ?? 0) && ["", "text/html", "application/xhtml+xml"].contains(type)
        if !fine { out.yield(.refused) }
        completionHandler(fine ? .allow : .cancel)
    }
    func urlSession(_: URLSession, dataTask _: URLSessionDataTask, didReceive data: Data) { out.yield(.data(data)) }
    func urlSession(_: URLSession, task _: URLSessionTask, didCompleteWithError error: (any Error)?) {
        out.yield(.end(error == nil))
        out.finish()
    }
}

extension Shell {
    /// The link under the pointer, in parts of its page.
    private static let linkPlace = "(()=>{const a=[...document.querySelectorAll(':hover')].reverse().find(e=>e.matches('a[href],area[href]'));if(!a)return '';"
        + "const r=a.getBoundingClientRect();return [r.left/innerWidth,r.top/innerHeight,r.width/innerWidth,r.height/innerHeight].join(' ')})()"

    /// The pointer went to another link or to none, or Shift went down or up. A card stays while the pointer is on its link.
    func linkMoved() {
        let link = pageTurn.link
        guard let page = link.page else { return closePreview() }
        if let asked = maxPreviewed {
            if asked.page == page, asked.address == link.address, maxPreview != nil || link.held == 4 { return }
            closePreview()
        }
        // Nothing of a link is fetched before the person holds Shift, and Max has the feature.
        guard link.held == 4, yorMax.offers(.previews), little == nil, !maxPreviewDeclined, maxCard == nil, maxRefusal(page) == nil, let url = URL(string: link.address),
              LinkSummaryPolicy.canPreview(link: url, page: URL(string: maxURL(page))),
              DesktopMax.refusal(url: link.address, incognito: incognito, locked: false, excluded: yorMax.state.excluded) == nil else { return }
        maxPreviewed = (page, link.address)
        maxPreviewTask = Task { [weak self] in
            try? await Task.sleep(for: LinkSummaryPolicy.rest)
            guard let self, !Task.isCancelled else { return }
            guard yorMax.isOpen(.previews) else {
                // Once: a hand on Shift would be asked again and again.
                maxPreviewDeclined = true
                maxPreviewed = nil
                return agreeing(to: .previews, on: page) { [weak self] in self?.maxPreviewDeclined = false }
            }
            await preview(url, on: page, address: link.address)
        }
    }
    func closePreview() {
        maxPreviewTask?.cancel()
        (maxPreviewTask, maxPreviewed, maxPreview) = (nil, nil, nil)
    }

    private func preview(_ url: URL, on page: UUID, address: String) async {
        let language = LinkSummaryPrompt.responseLanguage(preferredLanguages: DesktopTexts.preferred), httpsOnly = store.settings.httpsOnly
        let request = LinkSummaryRequest(link: url, profilePath: nil, httpsOnly: httpsOnly, searchQuery: LinkSummaryPolicy.searchQuery(page: URL(string: maxURL(page))), language: language)
        let host = LinkSummaryPrompt.displayHost(url)
        let place = await shared.answer(page, Self.linkPlace, within: 1)?.split(separator: " ").compactMap { Double($0) } ?? []
        guard !Task.isCancelled else { return }
        var card = LinkPreviewCard(page: page, address: address, at: place.count == 4 && place.allSatisfy(\.isFinite) ? place : nil, title: host, host: host)
        func fill(_ result: LinkSummaryResult) {
            (card.title, card.summary) = (result.title, result.quickSummary)
            card.details = result.details.map { .init(icon: $0.icon, label: $0.label, info: $0.info) }
        }
        if let known = shared.maxPreviews.lookup(request) {
            fill(known)
            card.busy = false
            maxPreview = card
            return
        }
        maxPreview = card
        guard let read = await PreviewFetch.page(request.fetchURL, httpsOnly: httpsOnly) else {
            guard !Task.isCancelled else { return }
            (card.busy, card.note) = (false, L10n.desktop("This page can’t be previewed."))
            maxPreview = card
            return
        }
        let content = await Task.detached { LinkSummaryContent.extractText(from: read.html) }.value
        guard !Task.isCancelled else { return }
        // Where it led may be a site nothing is sent from.
        let refusal = DesktopMax.refusal(url: read.url.absoluteString, incognito: incognito, locked: false, excluded: yorMax.state.excluded)
        card.title = content.title.map { String($0.prefix(200)) } ?? host
        maxPreview = card
        var found: LinkSummaryResult?, problem = refusal?.message
        if refusal == nil {
            switch await yorMax.ask(DesktopMax.preview(url: read.url.absoluteString, content: content, searchQuery: request.searchQuery, language: language)) {
            case .success(let reply): found = DesktopMax.preview(reply.text, url: url, title: content.title)
            case .failure(let why): problem = why.message
            }
        }
        guard !Task.isCancelled else { return }
        card.busy = false
        if let found {
            fill(found)
            shared.maxPreviews.store(found, for: request)
        } else { card.note = content.description.map { String($0.prefix(300)) } ?? problem ?? L10n.desktop("This page can’t be previewed.") }
        maxPreview = card
    }
}
#endif
