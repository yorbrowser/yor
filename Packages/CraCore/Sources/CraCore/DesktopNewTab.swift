import Foundation

/// Whether chrome://newtab is an extension's page in a profile (ExtensionStore.replacesNewTab, #2008), read from what Chromium
/// keeps in the profile's folder: Windows and Linux have no list of the manifests.
public enum DesktopNewTab {
    public static func isReplaced(inProfileFolder folder: URL) -> Bool {
        ["Secure Preferences", "Preferences"].contains { name in
            guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return false }
            return isReplaced(preferences: data) { path in
                // A packed one's is under the profile's Extensions; an unpacked one's is whole.
                let at = HostPath.isAbsolute(path) ? URL(fileURLWithPath: path, isDirectory: true) : folder.appendingPathComponent("Extensions/\(path)", isDirectory: true)
                return try? Data(contentsOf: at.appendingPathComponent("manifest.json"))
            }
        }
    }

    /// `manifest`: the manifest.json in an extension's folder, asked for where the preferences have none (an unpacked one).
    static func isReplaced(preferences: Data, manifest: (String) -> Data?) -> Bool {
        let root = (try? JSONSerialization.jsonObject(with: preferences)) as? [String: Any]
        let all = (root?["extensions"] as? [String: Any])?["settings"] as? [String: Any] ?? [:]
        return all.values.contains { one in
            guard let one = one as? [String: Any], isOn(one) else { return false }
            let kept = one["manifest"] as? [String: Any]
            let read = kept ?? (one["path"] as? String).flatMap(manifest).flatMap { (try? JSONSerialization.jsonObject(with: $0)) as? [String: Any] }
            return read.map(NewTabPage.isReplaced(manifest:)) == true
        }
    }

    /// Nothing turned it off, and it wasn't removed (`state` 2). The reasons are a list, a number before Chromium 135.
    private static func isOn(_ one: [String: Any]) -> Bool {
        if let reasons = one["disable_reasons"] as? [Any], !reasons.isEmpty { return false }
        if let reasons = one["disable_reasons"] as? Int, reasons != 0 { return false }
        return (one["state"] as? Int).map { $0 == 1 } ?? true
    }
}
