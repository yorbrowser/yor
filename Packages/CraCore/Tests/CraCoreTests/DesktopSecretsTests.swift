@testable import CraCore
import Foundation
import Testing

/// The store for the person's keys. Every key here is made up.
struct DesktopSecretsTests {
    private final class Keeper: SecretKeeper, @unchecked Sendable {
        var kept: [String: Secret] = [:], takes = true, forgets = false, opens = true
        func read(_ name: String) -> SecretReading { opens ? kept[name].map { .found($0) } ?? .none : .unavailable }
        func write(_ secret: Secret, _ name: String) -> Bool {
            guard takes else { return false }
            if !forgets { kept[name] = secret }
            return true
        }
        func remove(_ name: String) -> Bool {
            guard opens else { return false }
            kept[name] = nil
            return true
        }
    }
    private let made = "sk-made-up-0123456789-wxyz"

    @Test func aKeySaysNothingOfItself() throws {
        let secret = try #require(Secret("  \(made)\n"))
        #expect(secret.reveal() == made && secret.hint == "…wxyz")
        var dumped = ""
        dump(["key": secret], to: &dumped)
        for text in ["\(secret)", String(reflecting: secret), String(describing: [secret]), "\(Optional(secret) as Any)", dumped, "\(SecretReading.found(secret))"] {
            #expect(!text.contains("made") && !text.contains("wxyz"), "\(text)")
        }
        #expect(Secret("short-key")?.hint == "…", "four characters would be half of it")
    }

    @Test(arguments: ["", "  \n", "two words", "line\nbreak", "clé-made-up", String(repeating: "a", count: Secret.longest + 1)])
    func whatNoHeaderCanHoldIsNoKey(_ typed: String) { #expect(Secret(typed) == nil) }

    @Test func theComputerKeepsIt() throws {
        let keeper = Keeper(), store = SecretStore(keeper: keeper), secret = try #require(Secret(made))
        #expect(store.save(secret, as: "max.openai") == .computer)
        // The next start.
        let next = try #require(SecretStore(keeper: keeper).read("max.openai"))
        #expect(next.secret.reveal() == made && next.place == .computer)
        #expect(store.read("max.mistral") == nil)
        #expect(store.remove("max.openai") && store.read("max.openai") == nil && keeper.kept.isEmpty)
    }

    /// Nothing to keep it, a keyring that refuses, one that says yes and keeps nothing: until Yor quits, and no longer.
    @Test(arguments: [0, 1, 2]) func elseItIsKnownUntilYorQuits(_ which: Int) throws {
        let keeper = Keeper(), secret = try #require(Secret(made))
        (keeper.takes, keeper.forgets) = (which != 1, which == 2)
        let store = SecretStore(keeper: which == 0 ? nil : keeper)
        #expect(store.save(secret, as: "max.openai") == .session)
        let read = try #require(store.read("max.openai"))
        #expect(read.secret.reveal() == made && read.place == .session)
        #expect(SecretStore(keeper: which == 0 ? nil : keeper).read("max.openai") == nil, "asked for again at the next start")
        #expect(store.remove("max.openai") && store.read("max.openai") == nil)
    }

    @Test func anOlderKeyDoesntComeBack() throws {
        let keeper = Keeper(), store = SecretStore(keeper: keeper)
        #expect(store.save(try #require(Secret("sk-made-up-the-older-one")), as: "max.openai") == .computer)
        keeper.takes = false
        #expect(store.save(try #require(Secret(made)), as: "max.openai") == .session)
        #expect(SecretStore(keeper: keeper).read("max.openai") == nil)
    }

    @Test func aLockedKeyringSaysNoAndRemovesNothing() {
        let keeper = Keeper()
        keeper.opens = false
        #expect(SecretStore(keeper: keeper).read("max.openai") == nil && !SecretStore(keeper: keeper).remove("max.openai"))
    }

    @Test func namesAreNotAddresses() {
        #expect(SecretStore.isName("max.openai") && SecretStore.isName("max.own-server-2"))
        for name in ["", "Max", "a/b", "a b", "é", String(repeating: "a", count: 65)] { #expect(!SecretStore.isName(name)) }
    }

    @Test func noTextHasOneInIt() throws {
        let store = SecretStore(keeper: nil), plain = "0123456789abcdef0123456789abcdef"
        #expect(SecretMask.masking("key \(plain)", known: store.known) == "key \(plain)")
        #expect(store.save(try #require(Secret(plain)), as: "max.mistral") == .session)
        #expect(SecretMask.masking("key \(plain) refused", known: store.known) == "key … refused", "Mistral's look like nothing, and this one is known")
        #expect(SecretMask.masking("Incorrect API key provided: \(made).") == "Incorrect API key provided: sk-….")
        #expect(SecretMask.masking("Authorization: Bearer abcdefghijkl") == "Authorization: Bearer …")
        #expect(SecretMask.masking(#"{"x-api-key": "abcdefghijkl"}"#) == #"{"x-api-key": "…"}"#)
        let log = "desk-lamp task-list-of-many-things loaded https://a.example/…"
        #expect(SecretMask.masking(log) == log)
    }

    @Test func noExportHasOneInIt() {
        let zip = DesktopDiagnostics.zip([("cra.log", "the service said \(made) is wrong, and mykey12345")], in: "f", home: "/home/me", hiding: nil, secrets: ["mykey12345"])
        let text = String(decoding: zip, as: UTF8.self)
        #expect(text.contains("the service said sk-… is wrong, and …") && !text.contains("made-up"))
    }
}
