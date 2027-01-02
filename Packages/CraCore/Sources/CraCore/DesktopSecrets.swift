import Foundation

/// A key the person typed for a service. It is never printed, encoded or compared by what it says: logs, files, exports and the
/// interface's state only ever have its `hint`. Only `reveal()` gives it, to the request that needs it.
public struct Secret: Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Windows' credentials hold 2560 bytes.
    public static let longest = 2048
    private let value: String

    /// What was typed or pasted, without the spaces and lines around it. nil: empty, too long, or with anything in it that a request's header can't hold.
    public init?(_ typed: String) {
        let value = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.utf8.count <= Self.longest, value.utf8.allSatisfy({ (0x21...0x7E).contains($0) }) else { return nil }
        self.value = value
    }

    public func reveal() -> String { value }
    /// Its last four characters, which tell one key from another; of a short one nothing, for they would be much of it.
    public var hint: String { value.count >= 16 ? "…" + value.suffix(4) : "…" }

    public var description: String { "(secret)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: [:]) }
}

/// Where the computer keeps secrets: Windows' credentials, or Linux's Secret Service.
public protocol SecretKeeper: Sendable {
    func read(_ name: String) -> SecretReading
    /// False: it has none, or the person said no.
    func write(_ secret: Secret, _ name: String) -> Bool
    /// True too when there was nothing by that name.
    func remove(_ name: String) -> Bool
}

public enum SecretReading: Sendable {
    case found(Secret), none
    /// It is there or not: the keyring is locked, or there is none.
    case unavailable
}

/// The person's keys. Where the computer can't keep one it is held until Yor quits, and asked for again the next time: never in
/// a file of Yor's. Its keeper may ask for the keyring's password, so it is called off the main thread.
public final class SecretStore: @unchecked Sendable {
    public enum Place: Equatable, Sendable {
        case computer
        /// Until Yor quits.
        case session
    }

    private let keeper: (any SecretKeeper)?
    private let lock = NSLock()
    private var held: [String: Secret] = [:]
    /// What was read or saved since the start, which no export may have in it.
    private var seen: Set<String> = []

    /// nil: a computer that keeps none.
    public init(keeper: (any SecretKeeper)?) { self.keeper = keeper }

    /// "max.openai": letters, digits, dots and dashes.
    public static func isName(_ name: String) -> Bool {
        (1...64).contains(name.utf8.count) && name.utf8.allSatisfy { (0x61...0x7A).contains($0) || (0x30...0x39).contains($0) || $0 == 0x2E || $0 == 0x2D }
    }

    /// Where it is now; nil for a name that isn't one.
    public func save(_ secret: Secret, as name: String) -> Place? {
        guard Self.isName(name) else { return nil }
        _ = lock.withLock { seen.insert(secret.reveal()) }
        // Read back: a keyring that says yes and keeps nothing would lose it at the next start.
        if let keeper, keeper.write(secret, name), case .found(let kept) = keeper.read(name), kept.reveal() == secret.reveal() {
            _ = lock.withLock { held.removeValue(forKey: name) }
            return .computer
        }
        // The one before it, if there is one, must not come back at the next start.
        _ = keeper?.remove(name)
        lock.withLock { held[name] = secret }
        return .session
    }

    public func read(_ name: String) -> (secret: Secret, place: Place)? {
        guard Self.isName(name) else { return nil }
        if let secret = lock.withLock({ held[name] }) { return (secret, .session) }
        guard case .found(let secret)? = keeper?.read(name) else { return nil }
        _ = lock.withLock { seen.insert(secret.reveal()) }
        return (secret, .computer)
    }

    /// False: the computer may still have it, which the person is told.
    public func remove(_ name: String) -> Bool {
        guard Self.isName(name) else { return false }
        _ = lock.withLock { held.removeValue(forKey: name) }
        return keeper?.remove(name) ?? true
    }

    /// Those of this session, for what leaves Yor to be masked (SecretMask).
    public var known: Set<String> { lock.withLock { seen } }
}

/// A key that got into a text all the same: a service's error may repeat it.
public enum SecretMask {
    /// OpenAI's, Anthropic's, OpenRouter's and DeepSeek's (sk-), Groq's, xAI's and Google's; then whatever a header or an address names as one.
    private static let patterns: [(NSRegularExpression, String)] = [
        (#"\b(sk-|gsk_|xai-|AIza)[A-Za-z0-9_-]{12,}"#, "$1…"),
        (#"(?i)\b((?:authorization["']?\s*[:=]\s*["']?)?bearer\s+)[A-Za-z0-9._~+/=-]{8,}"#, "$1…"),
        (#"(?i)\b((?:x-)?(?:goog-)?api[-_]?key["']?\s*[:=]\s*["']?)[A-Za-z0-9._~+/=-]{8,}"#, "$1…"),
    ].compactMap { pattern, kept in (try? NSRegularExpression(pattern: pattern)).map { ($0, kept) } }

    public static func masking(_ text: String, known: Set<String> = []) -> String {
        // The longest first: one may begin another.
        let text = known.filter { $0.count >= 4 }.sorted { ($0.count, $0) > ($1.count, $1) }.reduce(text) { $0.replacingOccurrences(of: $1, with: "…") }
        return patterns.reduce(text) { s, each in each.0.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: each.1) }
    }
}
