import Foundation

extension ErrorPageTitle {
    /// Windows and Linux: the engine tells a page's address, title and connection, not that it is Chromium's error page. That one has no
    /// certificate, and is titled with the host of the page that failed. A page of its own that is both loses nothing: the row shows
    /// its title all the same.
    public static func isErrorPage(title: String?, url: String?, hasCertificate: Bool) -> Bool {
        guard !hasCertificate, let title, let url, !url.isEmpty else { return false }
        return title == self.title(failedURL: url)
    }
}
