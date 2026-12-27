import CraCore
import Foundation

extension Shared {
    /// From the engine: history deleted in Chromium, by whoever did, leaves Yor's own, the suggestions and the archive too.
    func historyDeleted(_ command: ShellCommand) -> Bool {
        let folder = command.profile.flatMap { $0 == "Default" ? nil : AppPaths.chromiumCache.appendingPathComponent($0, isDirectory: true).path }
        switch DesktopEngineDeletion(folder: command.profile, title: command.title, time: command.x, text: command.text) {
        case .range(let range): store.clearHistory(range, profilePath: folder)
        case .pages(let urls): store.forgetPagesDeletedInHistory(urls, profilePath: folder)
        case nil: return false
        }
        return true
    }
}
