import Foundation

/// Settings ▸ Design ▸ Command Bar ▸ Excluded sites on Windows and Linux (CommandBarExcludedSitesView): the sheet, and what is done in it.
public struct DesktopExcludedSites: Encodable, Equatable, Sendable {
    public var sites: [String]
    /// Why the last one typed wasn't taken.
    public var problem: String?
    /// Goes up with each one saved: the field empties.
    public var taken = 0

    public init(sites: [String]) { self.sites = sites }

    /// The site typed, new or in place of `editing`; nil when it isn't one or is there already, which `problem` says.
    public mutating func save(_ input: String, editing: String?) -> [String]? {
        guard let domain = CommandBarExclusions.domain(input) else {
            problem = L10n.tr("Enter a valid website domain.")
            return nil
        }
        guard !sites.contains(where: { $0 != editing && CommandBarExclusions.domain($0) == domain }) else {
            problem = L10n.tr("This site is already excluded.")
            return nil
        }
        if let editing, let index = sites.firstIndex(of: editing) { sites[index] = domain } else { sites.append(domain) }
        problem = nil
        taken += 1
        return sites
    }

    /// nil when the list has no such site.
    public mutating func remove(_ site: String) -> [String]? {
        problem = nil
        guard sites.contains(site) else { return nil }
        sites.removeAll { $0 == site }
        return sites
    }

    /// The "…" menu's Never Suggest for the page `url`: there on a website, outside an incognito window; ticked and off once the site is hidden.
    public enum Offer: Equatable, Sendable { case never, hidden }
    public static func offer(_ url: String, incognito: Bool, sites: [String]) -> Offer? {
        guard !incognito else { return nil }
        if CommandBarExclusions.adding(url, to: sites) != nil { return .never }
        return CommandBarExclusions(sites: sites).excludesSite(url) ? .hidden : nil
    }
}
