#if !canImport(Darwin)
import CraCore
import Foundation

/// The settings and sign-ins of imported extensions (ExtensionDataImport copies them, as on the Mac). Only when asked for, and all on
/// this computer: a folder of the other browser's profile is copied to the same place in Yor's.
enum ExtensionDataPlacing {
    private static let record = "extension-data.json"

    private static func isThere(_ id: String, _ profile: String, root: URL) -> Bool {
        FileManager.default.fileExists(atPath: root.appendingPathComponent("\(profile)/Extensions/\(id)").path)
    }

    /// Whether the browser has any for one of them.
    static func has(_ extensions: [ImportableExtension], in userData: URL) -> Bool {
        extensions.contains { one in
            one.profiles.contains { profile in
                DesktopExtensionData.folders(one.id).contains { folder in
                    let at = userData.appendingPathComponent(profile).appendingPathComponent(folder), fm = FileManager.default
                    return ImportedExtensionData.holdsData((fm.enumerator(atPath: at.path)?.compactMap { $0 as? String } ?? []).map { path in
                        .init(path: path, size: (try? fm.attributesOfItem(atPath: at.appendingPathComponent(path).path))?[.size] as? Int ?? 0, modified: .distantPast)
                    })
                }
            }
        }
    }

    /// Those of `extensions` whose data couldn't be read whole, by name. An extension Yor has already may have its own open: it is left alone.
    static func bring(_ extensions: [ImportableExtension], from userData: URL, to profile: String, root: URL = AppPaths.chromiumCache) -> (brought: Int, failed: [String]) {
        var failed: [String] = [], brought: [String] = []
        // One an earlier import didn't finish.
        try? FileManager.default.removeItem(at: ExtensionDataImport.pendingDirectory)
        for one in extensions where !isThere(one.id, profile, root: root) {
            let map = DesktopExtensionData.map(one.profiles, to: profile)
            switch ExtensionDataImport.stage(sourceID: one.id, targetID: one.id, profiles: Dictionary(uniqueKeysWithValues: one.profiles.map { ($0, true) }), userData: userData, map: map, loadsIn: nil) {
            case .nothing: break
            case .staged: brought.append(one.id)
            case .failed: failed.append(one.name)
            }
        }
        guard !brought.isEmpty else { return (0, failed) }
        ExtensionDataImport.applyPending(root: root)
        let all = load() + brought.map { .init(id: $0, profile: profile, at: Date()) }
        JSONStore<[DesktopExtensionData.Placed]>(record).saveNow(all)
        return (brought.count, failed)
    }

    private static func load() -> [DesktopExtensionData.Placed] {
        FileManager.default.fileExists(atPath: AppPaths.file(record).path) ? JSONStore<[DesktopExtensionData.Placed]>(record).load { [] } : []
    }

    /// As Yor starts: what waited a month for an extension nobody added goes.
    static func tidy(root: URL = AppPaths.chromiumCache) {
        let placed = load()
        guard !placed.isEmpty else { return }
        let (waiting, over) = DesktopExtensionData.settle(placed, now: Date()) { isThere($0.id, $0.profile, root: root) }
        for one in over { for folder in DesktopExtensionData.folders(one.id) { try? FileManager.default.removeItem(at: root.appendingPathComponent(one.profile).appendingPathComponent(folder)) } }
        if waiting != placed { JSONStore<[DesktopExtensionData.Placed]>(record).saveNow(waiting) }
    }
}
#endif
