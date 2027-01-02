#if !canImport(Darwin)
import CraCore
import Foundation
import Observation

/// Yor Max: the person's own model, by their own key. What is decided is CraCore's (DesktopMax); here are the requests, the key in the
/// computer's keyring, and max.json. Nothing goes out before the person adds a key or a local model.
@MainActor
@Observable
final class Max {
    /// Why there is no answer, in words for the person.
    enum Problem: Error, Equatable {
        case off
        case stop(DesktopMax.Stop)
        case failed(DesktopMax.Failure, DesktopMax.Provider)
        /// The keyring is locked or has lost it.
        case noKey
        /// An answer that isn't what was asked for.
        case unreadable
        case refused(DesktopMax.Refusal)
        case noText, noSelection, noLinks
        case file(DesktopMax.DocumentProblem)
        var message: String {
            switch self {
            case .off: DesktopMax.Refusal.off.message
            case .stop(let stop): stop.message
            case .failed(let failure, let provider): failure.message(provider)
            case .noKey: L10n.desktop("Your computer’s keyring didn’t give the key back. Unlock it, or add the key again in Settings.")
            case .unreadable: L10n.desktop("The model’s answer couldn’t be read. Try again, or choose another model in Settings.")
            case .refused(let refusal): refusal.message
            case .noText: L10n.desktop("There is no text here Max can read. For a PDF, download it and ask about the file.")
            case .noLinks: InstantLinks.errorTitle
            case .noSelection: L10n.desktop("Select some text on the page first.")
            case .file(let problem): problem.message
            }
        }
        /// Settings is where it is put right.
        var inSettings: Bool {
            switch self {
            case .off, .stop, .noKey: true
            case .failed(let failure, _): failure == .badKey || failure == .modelGone
            case .file(let problem): problem == .notRead
            case .unreadable, .refused, .noText, .noSelection, .noLinks: false
            }
        }
    }

    private(set) var state: DesktopMax.State { didSet { if state != oldValue { file.save(state) } } }
    /// Those the service has, once asked this session.
    private(set) var models: [DesktopMax.Model] = []
    private(set) var listing = false
    /// Settings: a key is being tried, what came of it, and where the key is.
    private(set) var connecting = false
    var notice: (text: String, failed: Bool)?
    private(set) var place: SecretStore.Place?
    private(set) var hint: String?

    @ObservationIgnored private let file = JSONStore<DesktopMax.State>("max.json")
    @ObservationIgnored private let secrets: SecretStore
    /// Tells the person their month passed what they asked to be told of.
    @ObservationIgnored var tells: (String) -> Void = { _ in }
    /// The most the calls on their way may cost.
    @ObservationIgnored private var reserved = 0.0
    /// Goes up as the key or the provider changes: an older answer then changes nothing.
    @ObservationIgnored private var turn = 0

    init(secrets: SecretStore) {
        self.secrets = secrets
        state = file.load(or: { .init() })
    }

    func offers(_ feature: DesktopMax.Feature) -> Bool { state.offers(feature) }
    /// May go out without a question: an automatic feature, or one answered before.
    func isOpen(_ feature: DesktopMax.Feature) -> Bool { state.offers(feature) && state.hasAgreed(feature) }

    func change(_ change: (inout DesktopMax.State) -> Void) {
        var next = state
        change(&next)
        state = next
    }

    static var today: String { DesktopMax.day(Date()) }

    // MARK: A test's service

    /// A fake service on this computer, in place of the real one. Only for a run without the keyring: a key the person saved can't go to it.
    private static let testBase: URL? = {
        let environment = ProcessInfo.processInfo.environment
        guard environment["CRA_TEST_NO_KEYRING"] == "1", let url = environment["CRA_TEST_MAX_BASE"].flatMap(URL.init(string:)), url.scheme == "http", url.host() == "127.0.0.1" else { return nil }
        return url
    }()
    private static let testQuiet = ProcessInfo.processInfo.environment["CRA_TEST_MAX_QUIET"].flatMap(TimeInterval.init)

    private static func settled(_ account: DesktopMax.Account) -> DesktopMax.Account {
        guard let testBase, account.provider != .local else { return account }
        var account = account
        account.base = testBase.appending(path: account.provider.rawValue)
        return account
    }

    // MARK: Requests

    private func key(_ account: DesktopMax.Account) async -> Secret? {
        guard account.hasKey else { return nil }
        let secrets = secrets, name = account.provider.secretName
        // The keyring may ask for its password.
        return await Task.detached { secrets.read(name)?.secret }.value
    }

    /// A small answer, whole: a list of models.
    private func fetch(_ request: DesktopMax.Request, key: Secret?, base: URL) async -> Result<Data, DesktopMax.Failure> {
        guard let headers = request.headers(key: key, base: base) else { return .failure(.badKey) }
        var body = Data(), status = 0, retryAfter: String?
        for await event in MaxTransfer.events(request, headers: headers, quiet: Self.testQuiet ?? 30) {
            switch event {
            case .head(let code, let after): (status, retryAfter) = (code, after)
            case .data(let data):
                body += data
                guard body.count <= 32_000_000 else { return .failure(.tooLong) }
            case .end(let failure?): return .failure(failure)
            case .end(nil): break
            }
        }
        return status == 200 ? .success(body) : .failure(.http(status, body: body, retryAfter: retryAfter, known: secrets.known))
    }

    /// Asks the model. `onText`: as it writes, ten times a second at most. The person's yes is asked before this (Shell.agreeing).
    func ask(_ call: DesktopMax.Call, role: DesktopMax.Role = .fast, onText: ((DesktopMax.Reply) -> Void)? = nil) async -> Result<DesktopMax.Reply, Problem> {
        guard isOpen(call.feature), let account = state.account.map(Self.settled), let model = state.model(role) else { return .failure(.off) }
        let provider = account.provider, mine = turn
        if let stop = state.stop(call, model: model, reserved: reserved, day: Self.today) { return .failure(.stop(stop)) }
        let most = DesktopMax.highest(call, model: model, provider: provider) ?? 0
        reserved += most
        defer { reserved -= most }
        let secret = await key(account)
        guard !account.hasKey || secret != nil else { return .failure(.noKey) }
        let request = DesktopMax.request(call, model: model, account: account)
        // It was turned off, or the key changed, while the keyring answered.
        guard mine == turn, isOpen(call.feature), !Task.isCancelled else { return .failure(.off) }
        guard let headers = request.headers(key: secret, base: account.base) else { return .failure(.noKey) }
        for attempt in 0..<2 {
            let reply = await stream(request, headers, provider, onText)
            if reply.status == 200 { count(call, reply.reply, model, provider) }
            guard let failure = reply.failure else { return Task.isCancelled ? .failure(.off) : .success(reply.reply) }
            if failure == .badKey, mine == turn { change { $0.paused = true } }
            guard attempt == 0, failure.isPassing, reply.reply.text.isEmpty, !Task.isCancelled else { return .failure(.failed(failure, provider)) }
            try? await Task.sleep(for: .seconds(Self.testBase == nil ? 2 : 0.05))
            guard mine == turn, isOpen(call.feature), !Task.isCancelled else { return .failure(.off) }
        }
        return .failure(.failed(.overloaded, provider))
    }

    private func stream(_ request: DesktopMax.Request, _ headers: [String: String], _ provider: DesktopMax.Provider,
                        _ onText: ((DesktopMax.Reply) -> Void)?) async -> (reply: DesktopMax.Reply, status: Int, failure: DesktopMax.Failure?) {
        var reply = DesktopMax.Reply(provider: provider), status = 0, retryAfter: String?, refusal = Data(), told = 0.0, had = 0
        // A model on this computer may be read from the disk first.
        for await event in MaxTransfer.events(request, headers: headers, quiet: Self.testQuiet ?? (provider == .local ? 600 : 120)) {
            switch event {
            case .head(let code, let after): (status, retryAfter) = (code, after)
            case .data(let data) where status == 200:
                reply.feed(data)
                if let failure = reply.failure { return (reply, status, failure) }
                // Said in the stream: some keep the connection open after it.
                guard reply.text.utf8.count <= 400_000 else { return (reply, status, .tooLong) }
                let now = ProcessInfo.processInfo.systemUptime
                if let onText, reply.text.utf8.count > had, now - told >= AskOnPageStreamPacing.interval {
                    (told, had) = (now, reply.text.utf8.count)
                    onText(reply)
                }
            case .data(let data): if refusal.count < 65_536 { refusal += data }
            // What was written before the line went is the person's: the answer says it was cut.
            case .end(let failure?):
                reply.finish()
                return (reply, status, status == 200 && !reply.text.isEmpty ? nil : failure)
            case .end(nil): break
            }
        }
        guard status == 200 else { return (reply, status, .http(status, body: refusal, retryAfter: retryAfter, known: secrets.known)) }
        reply.finish()
        return (reply, status, reply.failure)
    }

    private func count(_ call: DesktopMax.Call, _ reply: DesktopMax.Reply, _ model: DesktopMax.Model, _ provider: DesktopMax.Provider) {
        let used = DesktopMax.tokens(reply, call: call)
        let use = DesktopMax.Use(day: Self.today, feature: call.feature, model: model.id, input: used.input, output: used.output, cost: DesktopMax.cost(reply, call: call, model: model, provider: provider))
        var passed: Double?
        change { passed = $0.count(use) }
        if let passed { tells(L10n.desktop("Max has used about \(DesktopMax.dollars(passed)) this month, the amount you asked to be told of.")) }
    }

    // MARK: Settings

    /// Tries `typed` with `provider`, and keeps it once the service has answered: a wrong key is never saved.
    func connect(_ provider: DesktopMax.Provider, key typed: String, localBase: String? = nil) {
        guard !connecting else { return }
        let secret = Secret(typed)
        guard var account = DesktopMax.Account(provider, localBase: localBase, hasKey: provider.needsKey || secret != nil) else {
            return notice = (L10n.desktop("This isn’t the address of a local model. Plain http is only for this computer and your own network."), true)
        }
        if provider.needsKey {
            switch DesktopMax.provider(ofKey: typed) {
            case .admin: return notice = (L10n.desktop("This is an administrator’s key, which can do everything on your account. Create an ordinary one for Yor."), true)
            case .notAKey: return notice = (L10n.desktop("This doesn’t look like a key."), true)
            default: break
            }
            guard DesktopMax.accepts(key: typed, for: provider) else { return notice = (L10n.desktop("This key isn’t from \(provider.name)."), true) }
        }
        account = Self.settled(account)
        turn += 1
        let mine = turn
        (connecting, notice) = (true, nil)
        Task {
            defer { if mine == turn { connecting = false } }
            if let proof = DesktopMax.keyRequest(account), case .failure(let failure) = await fetch(proof, key: secret, base: account.base) { return refuse(failure, provider, mine) }
            switch await fetch(DesktopMax.modelsRequest(account), key: secret, base: account.base) {
            case .failure(let failure): refuse(failure, provider, mine)
            case .success(let data):
                guard mine == turn else { return }
                guard let found = DesktopMax.models(from: data, provider: provider), !found.isEmpty, DesktopMax.model(.fast, in: found, provider: provider) != nil else {
                    return notice = (provider == .local ? L10n.desktop("This server has no model yet. Download one in it first.") : L10n.desktop("\(provider.name) gave no model Yor can use with this key."), true)
                }
                var kept: SecretStore.Place?
                if let secret {
                    let secrets = secrets
                    kept = await Task.detached { secrets.save(secret, as: provider.secretName) }.value
                    guard mine == turn else { return }
                }
                models = found
                (place, hint) = (kept, secret?.hint)
                change { $0.connect(provider, localBase: provider == .local ? localBase : nil, localKey: provider == .local && secret != nil, models: found) }
                notice = (kept == .session ? L10n.desktop("Max is on. Your computer has no keyring Yor can use, so the key is forgotten when Yor quits.") : L10n.desktop("Max is on."), false)
            }
        }
    }
    private func refuse(_ failure: DesktopMax.Failure, _ provider: DesktopMax.Provider, _ mine: Int) {
        if mine == turn { notice = (failure.message(provider), true) }
    }

    /// The key out of the keyring, and every yes with it.
    func disconnect() {
        guard let provider = state.provider else { return }
        turn += 1
        (models, place, hint, connecting, listing) = ([], nil, nil, false, false)
        let had = state.account?.hasKey == true, secrets = secrets, name = provider.secretName
        change { $0.disconnect() }
        notice = nil
        guard had else { return }
        Task { if !(await Task.detached { secrets.remove(name) }.value) { notice = (L10n.desktop("Your computer’s keyring didn’t remove the key. Remove “Yor” there yourself."), true) } }
    }

    /// Settings is open: the models there are now, and the key's last letters.
    func refresh() {
        notice = nil
        guard let account = state.account.map(Self.settled), !listing, !connecting else { return }
        let mine = turn
        listing = models.isEmpty
        Task {
            defer { if mine == turn { listing = false } }
            let secrets = secrets, name = account.provider.secretName
            let kept = account.hasKey ? await Task.detached { secrets.read(name) }.value : nil
            guard mine == turn else { return }
            (place, hint) = (kept?.place, kept?.secret.hint)
            guard models.isEmpty, state.on, !state.paused, !account.hasKey || kept != nil else { return }
            if case .success(let data) = await fetch(DesktopMax.modelsRequest(account), key: kept?.secret, base: account.base), mine == turn,
               let found = DesktopMax.models(from: data, provider: account.provider) { models = found }
        }
    }

    func choose(_ id: String, for role: DesktopMax.Role) -> Bool {
        guard let model = models.first(where: { $0.id == id }) else { return false }
        change { if role == .fast { $0.fast = model } else { $0.strong = model } }
        return true
    }
}
#endif
