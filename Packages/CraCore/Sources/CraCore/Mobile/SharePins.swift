import Foundation

/// The app and the extension upload separate files so neither can overwrite the other's pins (#829).
public struct SharePins: Codable, Equatable {
    public struct Entry: Codable, Equatable {
        public let account: String
        public let pin: PhonePins.Request
        public internal(set) var again: PhonePins.Request?
        public internal(set) var handledAt: Date?
    }

    private let writer: UUID
    public private(set) var entries: [Entry]

    public init() {
        writer = UUID()
        entries = []
    }

    public var name: String { PhonePins.fileName(device: "share-" + writer.uuidString) }

    public static func unlocked(in document: SidebarDocument) -> [UUID] {
        let items = Dictionary(document.items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return document.spaces.compactMap { space in
            guard space.standaloneWindowID == nil, space.locked != true,
                  items[space.pinnedContainerID]?.container == .pinned(spaceID: space.id) else { return nil }
            return space.id
        }
    }

    public static func bytes<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    public static func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(type, from: data)
    }

    public mutating func add(_ request: PhonePins.Request, account: String, now: Date) -> Bool {
        guard let url = request.url, PhonePins.isPinnable(url), request.spaceID != nil else { return false }
        retire([:], account: account, now: now)
        let match = entries.firstIndex { $0.account == account && $0.pin.spaceID == request.spaceID && $0.pin.url == url }
        if let match, entries[match].handledAt == nil {
            entries[match].again = request
            return true
        }
        guard entries.lazy.filter({ $0.handledAt == nil }).count < MobileShareInbox.limit else { return false }
        if let match { entries.remove(at: match) }
        entries.append(Entry(account: account, pin: request))
        return true
    }

    public mutating func retire(_ handled: [UUID: Date], account: String, now: Date) {
        entries = entries.compactMap { entry in
            let at = entry.account == account ? handled[entry.pin.id] : nil
            if at == nil, now.timeIntervalSince(entry.pin.createdAt) <= PhonePins.lifetime { return entry }
            guard let next = entry.again, now.timeIntervalSince(next.createdAt) <= PhonePins.lifetime else { return nil }
            if let at, at.isAtOrAfter(next.createdAt) {
                // Another Mac may still report that it handled the pin before the second share.
                var held = entry
                held.handledAt = min(entry.handledAt ?? at, at)
                return held
            }
            if at == nil, entry.handledAt != nil { return entry }
            return Entry(account: entry.account, pin: next)
        }
    }

    public static func appending(_ additions: [PhonePins.Request], to data: Data?, handled: Set<UUID>, now: Date) throws -> Data? {
        var requests: [PhonePins.Request] = []
        if let data {
            let old = try decode(PhonePins.self, data)
            // Leave the file alone if writing it back would drop fields we don't know.
            guard old.version == PhonePins.shareVersion, try bytes(old) == data,
                  Set(old.requests.map(\.id)).count == old.requests.count else { throw CocoaError(.fileReadCorruptFile) }
            requests = old.requests.filter { !handled.contains($0.id) && now.timeIntervalSince($0.createdAt) <= PhonePins.lifetime }
        }
        let count = requests.count
        for pin in additions {
            if let other = requests.first(where: { $0.id == pin.id }) {
                guard other == pin else { throw CocoaError(.fileReadCorruptFile) }
            } else if requests.count < MobileShareInbox.limit,
                      !requests.contains(where: { $0.spaceID == pin.spaceID && $0.url == pin.url }) {
                requests.append(pin)
            }
        }
        guard requests.count != count else { return nil }
        guard requests.count <= MobileShareInbox.limit else { throw CocoaError(.fileWriteOutOfSpace) }
        let bytes = try bytes(PhonePins(version: PhonePins.shareVersion, requests: requests))
        guard bytes.count <= 4_194_304 else { throw CocoaError(.fileWriteOutOfSpace) }
        return bytes
    }
}
