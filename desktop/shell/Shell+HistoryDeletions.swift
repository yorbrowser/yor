import CraCore
import Foundation

extension Shared {
    /// From the engine: history deleted in Chromium, by whoever did, leaves Yor's own, the suggestions and the archive too
    /// (AppDelegate.watchHistoryDeletions, #2934).
    func historyDeleted(_ command: ShellCommand) -> Bool {
        guard let deletion = DesktopEngineDeletion.told(folder: command.profile, title: command.title, time: command.x, end: command.y, text: command.text, now: Date()) else { return false }
        store.forget(deletion, profilePath: command.profile.flatMap { $0 == "Default" ? nil : AppPaths.chromiumCache.appendingPathComponent($0, isDirectory: true).path })
        return true
    }
}
