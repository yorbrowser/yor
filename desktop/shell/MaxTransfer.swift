#if !canImport(Darwin)
import CraCore
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// One request to the service the person chose, and what comes back as it comes. No cookies, nothing kept on the disk, and no
/// redirection: a key goes to the address it is for, or nowhere.
final class MaxTransfer: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    enum Event: Sendable {
        case head(Int, retryAfter: String?)
        case data(Data)
        /// The last one; nil when the answer came whole.
        case end(DesktopMax.Failure?)
    }
    private let out: AsyncStream<Event>.Continuation

    private init(_ out: AsyncStream<Event>.Continuation) { self.out = out }

    /// `quiet`: how long it may say nothing. Ends the request as nobody listens any more.
    static func events(_ request: DesktopMax.Request, headers: [String: String], quiet: TimeInterval) -> AsyncStream<Event> {
        let (stream, out) = AsyncStream.makeStream(of: Event.self)
        let c = URLSessionConfiguration.ephemeral
        (c.httpCookieStorage, c.httpShouldSetCookies, c.urlCache, c.urlCredentialStorage) = (nil, false, nil, nil)
        (c.timeoutIntervalForRequest, c.timeoutIntervalForResource) = (quiet, 1_800)
        let session = URLSession(configuration: c, delegate: MaxTransfer(out), delegateQueue: nil)
        var asked = URLRequest(url: request.url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: quiet)
        asked.httpMethod = request.body == nil ? "GET" : "POST"
        asked.httpBody = request.body
        // No version and no system: nothing that tells one person from another.
        asked.setValue("Yor", forHTTPHeaderField: "User-Agent")
        for (name, value) in headers { asked.setValue(value, forHTTPHeaderField: name) }
        #if os(Windows)
        // UpdateTransfer.request.
        asked.setValue("close", forHTTPHeaderField: "Connection")
        #endif
        let task = session.dataTask(with: asked)
        out.onTermination = { _ in session.invalidateAndCancel() }
        task.resume()
        return stream
    }

    func urlSession(_: URLSession, task _: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse, newRequest _: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
        out.yield(.end(.redirected))
        out.finish()
    }
    func urlSession(_: URLSession, dataTask _: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        let http = response as? HTTPURLResponse
        out.yield(.head(http?.statusCode ?? 0, retryAfter: http?.value(forHTTPHeaderField: "Retry-After")))
        completionHandler(.allow)
    }
    func urlSession(_: URLSession, dataTask _: URLSessionDataTask, didReceive data: Data) { out.yield(.data(data)) }
    func urlSession(_: URLSession, task _: URLSessionTask, didCompleteWithError error: (any Error)?) {
        // The error's own words may have the address in them: only its kind is kept.
        let failure: DesktopMax.Failure? = (error as? URLError).map { $0.code == .timedOut ? .timeout : .offline } ?? (error == nil ? nil : .offline)
        out.yield(.end(failure))
        out.finish()
    }
}
#endif
