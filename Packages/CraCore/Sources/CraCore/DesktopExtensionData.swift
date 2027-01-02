import Foundation

/// An imported extension's settings and sign-ins on Windows and Linux. The Chrome Web Store gives the extension, under the ID it had,
/// so its data is in Yor's profile before it: the extension finds it as it starts for the first time.
public enum DesktopExtensionData {
    /// Data brought for an extension that wasn't there yet.
    public struct Placed: Codable, Equatable, Sendable {
        public var id: String
        public var profile: String
        public var at: Date
        public init(id: String, profile: String, at: Date) { (self.id, self.profile, self.at) = (id, profile, at) }
    }

    /// How long it waits for an extension nobody adds: it may hold a sign-in.
    public static let waits: TimeInterval = 30 * 86400

    /// As Yor starts: what still waits, and what is deleted. An added extension's is its own from then on.
    public static func settle(_ placed: [Placed], now: Date, isThere: (Placed) -> Bool) -> (waiting: [Placed], over: [Placed]) {
        let absent = placed.filter { !isThere($0) }
        return (absent.filter { now.timeIntervalSince($0.at) < waits }, absent.filter { now.timeIntervalSince($0.at) >= waits })
    }

    /// The folders in Yor's profile that hold `id`'s.
    public static func folders(_ id: String) -> [String] { ImportedExtensionData.folders(sourceID: id, targetID: id).map(\.target) }

    /// Every profile of the browser goes to `target`, where the extensions' pages open and so where they are added.
    public static func map(_ profiles: some Sequence<String>, to target: String) -> ImportProfileMap {
        ImportProfileMap(folders: Dictionary(profiles.map { ($0, target) }, uniquingKeysWith: { first, _ in first }))
    }
}
