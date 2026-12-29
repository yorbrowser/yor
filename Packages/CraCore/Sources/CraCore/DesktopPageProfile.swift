import Foundation

/// The profile a page was made on, on Windows and Linux: a Chromium folder ("Default", "Profile <id>", or a container's), nil being Default.
public enum DesktopPageProfile {
    /// Whether a page of the folder `page` can't be its tab's, which loads on `tab`'s: a tab never shows a page signed in as another profile (#868).
    public static func differs(_ page: String?, _ tab: String?) -> Bool { (page ?? "Default") != (tab ?? "Default") }

    /// Whether the engine's new page, made on `made`, is neither of the space the window shows nor from the tab it shows: an extension of
    /// another profile opened it by itself (chrome.tabs.create), and it waits in its own space, behind (#1792). Nil: the engine didn't say.
    public static func waits(_ made: String?, space: String?, openTab: String?) -> Bool {
        guard let made else { return false }
        return differs(made, space) && differs(made, openTab)
    }
}
