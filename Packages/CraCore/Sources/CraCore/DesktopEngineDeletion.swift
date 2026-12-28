import Foundation

/// What Chromium says was deleted of a profile's history on Linux and Windows, whoever deleted it (its own pages, an extension):
/// `historyDeleted` (engine/chromium/cra_desktop/history.h), as the Mac's engine tells it (EngineHistoryDeletion).
public enum DesktopEngineDeletion {
    /// - Parameters:
    ///   - folder: the profile's; a container's has no history of Yor's.
    ///   - title: "all"; "since" or "before" `time`; "between" it and `end`, `text` the pages Chromium has nothing left of; or
    ///     "pages", those of `text`, which may have visits left.
    public static func told(folder: String?, title: String?, time: Double?, end: Double? = nil, text: String?, now: Date) -> EngineHistoryDeletion? {
        guard let folder, !ChromiumProfileFolder.isContainer(folder) else { return nil }
        let pages = (text ?? "").split(separator: "\n").map(String.init)
        func range(_ begin: Double?, _ end: Double?) -> EngineHistoryDeletion? {
            EngineHistoryDeletion(timed: true, begin: begin.map(Date.init(timeIntervalSince1970:)), end: end.map(Date.init(timeIntervalSince1970:)), only: nil, deleted: pages, now: now)
        }
        switch (title, time, end) {
        case ("all", _, _): return range(nil, nil)
        case ("since", let time?, _): return range(time, nil)
        case ("before", let time?, _): return range(nil, time)
        case ("between", let time?, let end?): return range(time, end)
        case ("pages", _, _): return EngineHistoryDeletion(timed: false, begin: nil, end: nil, only: nil, deleted: pages, now: now)
        default: return nil
        }
    }
}
