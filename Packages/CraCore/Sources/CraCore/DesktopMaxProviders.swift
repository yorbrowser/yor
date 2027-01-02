import Foundation

/// Yor Max: AI features on Windows and Linux, with the person's own key or a model on their computer (docs/desktop-max.md).
/// Nothing here runs on the Mac. CraCore decides; desktop/shell/Shell+Max.swift connects, keeps the key and the file.
public enum DesktopMax {
    /// Who answers. Yor has no server between them and the person.
    public enum Provider: String, Codable, CaseIterable, Sendable {
        case anthropic, openai, mistral, openrouter, local

        /// Brand names: the same in every language.
        public var name: String {
            switch self {
            case .anthropic: "Claude"
            case .openai: "GPT"
            case .mistral: "Mistral"
            case .openrouter: "OpenRouter"
            case .local: L10n.desktop("Local model")
            }
        }
        /// Who gets the text, for the sentence that says where it goes.
        public var company: String {
            switch self {
            case .anthropic: "Anthropic"
            case .openai: "OpenAI"
            case .mistral: "Mistral AI"
            case .openrouter: "OpenRouter"
            case .local: L10n.desktop("your local model")
            }
        }
        /// Where the service answers. `.local`'s is the person's to say.
        public var base: URL? {
            switch self {
            case .anthropic: URL(string: "https://api.anthropic.com/v1")
            case .openai: URL(string: "https://api.openai.com/v1")
            case .mistral: URL(string: "https://api.mistral.ai/v1")
            case .openrouter: URL(string: "https://openrouter.ai/api/v1")
            case .local: nil
            }
        }
        /// The page where the person makes a key.
        public var keyPage: URL? {
            switch self {
            case .anthropic: URL(string: "https://platform.claude.com/settings/keys")
            case .openai: URL(string: "https://platform.openai.com/api-keys")
            case .mistral: URL(string: "https://console.mistral.ai/api-keys")
            case .openrouter: URL(string: "https://openrouter.ai/settings/keys")
            case .local: nil
            }
        }
        /// The key's name in the computer's keyring (SecretStore).
        public var secretName: String { "max." + rawValue }
        public var needsKey: Bool { self != .local }
        var wire: Wire {
            switch self {
            case .anthropic: .messages
            case .openai: .responses
            case .mistral, .openrouter, .local: .chat
            }
        }
        /// What is known of texts sent there, said in the settings (docs/desktop-max.md § 4.3).
        public var dataNote: String {
            switch self {
            case .anthropic: L10n.desktop("Anthropic says it doesn’t train on what comes through a key, unless you allow it, and keeps it 30 days at most in general.")
            case .openai: L10n.desktop("OpenAI says it doesn’t train on what comes through a key, unless you allow it, and keeps it up to 30 days to look for abuse.")
            case .mistral: L10n.desktop("With a free Mistral key, your texts may be used for training unless you turn that off in your Mistral account.")
            case .openrouter: L10n.desktop("OpenRouter passes your text on to another company. Yor asks it to use only those that don’t collect it.")
            case .local: L10n.desktop("The text goes to the address above. Some Ollama models run online: Yor says so when it can tell.")
            }
        }
    }

    enum Wire { case messages, responses, chat }

    // MARK: Keys

    public enum KeyGuess: Equatable, Sendable {
        case provider(Provider)
        /// Yor asks whose it is, and never tries it with several: that would give the secret away.
        case ask
        /// A key that runs the whole account: too much for a browser to hold.
        case admin
        case notAKey
    }

    public static func provider(ofKey typed: String) -> KeyGuess {
        guard let secret = Secret(typed) else { return .notAKey }
        let key = secret.reveal()
        guard key.count >= 16 else { return .notAKey }
        if key.hasPrefix("sk-ant-admin") || key.hasPrefix("sk-admin-") { return .admin }
        if key.hasPrefix("sk-ant-") { return .provider(.anthropic) }
        if key.hasPrefix("sk-or-v1-") { return .provider(.openrouter) }
        if key.hasPrefix("sk-proj-") || key.hasPrefix("sk-svcacct-") { return .provider(.openai) }
        return .ask
    }

    /// Whether a key may go to `provider`: one that says it is another's may not, even when the person picked it.
    public static func accepts(key typed: String, for provider: Provider) -> Bool {
        switch self.provider(ofKey: typed) {
        case .provider(let of): of == provider || provider == .local
        case .ask: true
        case .admin, .notAKey: false
        }
    }

    // MARK: A local model's address

    public static let ollama = "http://localhost:11434/v1"
    public static let lmStudio = "http://localhost:1234/v1"

    /// The address of a server that speaks OpenAI's format, as typed: without its last "/" or the end of a request's path.
    /// Plain http only to this computer and its local network; nil for what isn't one.
    public static func localBase(_ typed: String) -> URL? {
        var text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 512 else { return nil }
        if !text.contains("://") { text = "http://" + text }
        while text.hasSuffix("/") { text.removeLast() }
        for end in ["/chat/completions", "/models"] where text.hasSuffix(end) { text.removeLast(end.count) }
        guard let url = URL(string: text), let host = url.host()?.lowercased(), !host.isEmpty, url.user() == nil, url.password() == nil,
              url.query() == nil, url.fragment() == nil else { return nil }
        switch url.scheme?.lowercased() {
        case "https": break
        case "http" where !LinkSummaryPolicy.isPublicHost(host): break
        default: return nil
        }
        return url.path().isEmpty ? url.appending(path: "v1") : url
    }

    /// Whether what goes to `base` stays on this computer, as far as its address says.
    public static func isThisComputer(_ base: URL) -> Bool {
        guard let host = base.host()?.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]")) else { return false }
        return host == "localhost" || host.hasSuffix(".localhost") || host == "::1" || (host.hasPrefix("127.") && host.allSatisfy { $0.isNumber || $0 == "." })
    }

    // MARK: Models

    /// Tasks Yor does often, and the questions worth a better answer.
    public enum Role: String, Codable, CaseIterable, Sendable { case fast, strong }

    /// Dollars for a million tokens.
    public struct Price: Codable, Equatable, Sendable {
        public var input: Double, output: Double
        /// Above this many tokens of prompt the whole request costs `longInput` and `longOutput`.
        public var longFrom: Int?
        public var longInput: Double?, longOutput: Double?

        public init(input: Double, output: Double, longFrom: Int? = nil, longInput: Double? = nil, longOutput: Double? = nil) {
            (self.input, self.output, self.longFrom, self.longInput, self.longOutput) = (input, output, longFrom, longInput, longOutput)
        }
        public static let free = Price(input: 0, output: 0)

        public func cost(input tokens: Int, output: Int) -> Double {
            let long = longFrom.map { tokens > $0 } ?? false
            return (Double(tokens) * (long ? longInput ?? input : input) + Double(output) * (long ? longOutput ?? self.output : self.output)) / 1_000_000
        }
    }

    public struct Model: Codable, Equatable, Sendable, Identifiable {
        public enum Thinking: String, Codable, Sendable {
            /// Nothing is known, or the model doesn't: no parameter is sent.
            case unknown
            /// It can be told not to.
            case canBeOff
            /// It always does, and takes an effort.
            case always
        }
        public var id: String
        public var name: String
        public var context: Int?
        public var maxOutput: Int?
        public var price: Price?
        public var thinking: Thinking
        /// Whether it holds to a JSON schema; without, Yor asks for JSON in words and checks it all the same.
        public var schema: Bool
        public var images: Bool, pdf: Bool, webSearch: Bool
        /// What the list says of it: "haiku", "sonnet"… Anthropic's.
        public var line: String?
        public var created: Double
        /// A model Ollama runs on its servers, not here.
        public var online: Bool

        public init(id: String, name: String? = nil, context: Int? = nil, maxOutput: Int? = nil, price: Price? = nil, thinking: Thinking = .unknown,
                    schema: Bool = false, images: Bool = false, pdf: Bool = false, webSearch: Bool = false, line: String? = nil, created: Double = 0, online: Bool = false) {
            (self.id, self.name, self.context, self.maxOutput, self.price, self.thinking) = (id, name ?? id, context, maxOutput, price, thinking)
            (self.schema, self.images, self.pdf, self.webSearch, self.line, self.created, self.online) = (schema, images, pdf, webSearch, line, created, online)
        }
    }

    /// The only model names in Yor, with what the providers' lists leave out. Read in their documentation on `date`.
    /// A model that isn't here works too: the person picks it in the list, and its price is said to be unknown.
    enum Known {
        static let date = "2027-01-02"

        struct Family {
            var id: String
            var price: Price
            var role: Role?
            var thinking: Model.Thinking = .unknown
            var context: Int?
        }

        // https://platform.claude.com/docs/en/about-claude/pricing. Its list says the line and what each can do.
        static let anthropic: [Family] = [
            Family(id: "claude-haiku-5-5", price: Price(input: 0.10, output: 0.50, longFrom: 100_000, longInput: 0.50, longOutput: 2.50), role: .fast),
            Family(id: "claude-sonnet-5-6", price: Price(input: 2, output: 10), role: .strong),
            Family(id: "claude-sonnet-5-5", price: Price(input: 2, output: 10)),
            Family(id: "claude-sonnet-5", price: Price(input: 2, output: 10)),
            Family(id: "claude-sonnet-4-6", price: Price(input: 3, output: 15)),
            Family(id: "claude-opus-5-6", price: Price(input: 4, output: 20)),
            Family(id: "claude-opus-5-5", price: Price(input: 4, output: 20)),
            Family(id: "claude-opus-5", price: Price(input: 5, output: 25)),
            Family(id: "claude-opus-4-8", price: Price(input: 5, output: 25)),
            Family(id: "claude-opus-4-7", price: Price(input: 5, output: 25)),
            Family(id: "claude-opus-4-6", price: Price(input: 5, output: 25)),
            Family(id: "claude-haiku-4-5", price: Price(input: 1, output: 5)),
            Family(id: "claude-fable-5-2", price: Price(input: 8, output: 40)),
            Family(id: "claude-fable-5-1", price: Price(input: 10, output: 50)),
            Family(id: "claude-fable-5", price: Price(input: 10, output: 50)),
        ]
        // https://developers.openai.com/api/docs/pricing and /models/<id>. Its list has names and dates only.
        static let openai: [Family] = [
            Family(id: "gpt-6-luna", price: Price(input: 0.10, output: 0.50, longFrom: 272_000, longInput: 0.20, longOutput: 0.75), role: .fast, thinking: .canBeOff, context: 1_050_000),
            Family(id: "gpt-6.2-sol", price: Price(input: 2, output: 10, longFrom: 272_000, longInput: 4, longOutput: 15), role: .strong, thinking: .always, context: 1_050_000),
            Family(id: "gpt-6.1-terra", price: Price(input: 1, output: 5, longFrom: 272_000, longInput: 2, longOutput: 7.50), thinking: .always, context: 1_050_000),
            Family(id: "gpt-6.3-astra", price: Price(input: 8, output: 40, longFrom: 272_000, longInput: 16, longOutput: 60), thinking: .always, context: 1_050_000),
        ]
        // https://docs.mistral.ai/inference/pricing and the models' pages.
        static let mistral: [Family] = [
            Family(id: "mistral-5-flash", price: Price(input: 0.21, output: 0.60), role: .fast),
            Family(id: "mistral-5-nano", price: Price(input: 0.105, output: 0.30)),
            Family(id: "mistral-large-4-0", price: Price(input: 0.70, output: 2.10), role: .strong, thinking: .always),
        ]
        /// OpenRouter's list has the prices and what each can do; these are only its first choices.
        static let openrouter: [Role: [String]] = [
            .fast: ["anthropic/claude-haiku-5.5", "openai/gpt-6-luna", "mistralai/mistral-5-flash"],
            .strong: ["anthropic/claude-sonnet-5.6", "openai/gpt-6.2-sol", "mistralai/mistral-large-4-0"],
        ]

        static func families(_ provider: Provider) -> [Family] {
            switch provider {
            case .anthropic: anthropic
            case .openai: openai
            case .mistral: mistral
            case .openrouter, .local: []
            }
        }
        /// The family of an id, or of its dated name: "claude-haiku-4-5-20251001", "gpt-6-luna-2026-10-01". Nothing looser:
        /// "gpt-6-luna-pro" is another model at another price.
        static func family(_ id: String, _ provider: Provider) -> Family? {
            families(provider).first { f in
                guard id.hasPrefix(f.id) else { return false }
                let rest = id.dropFirst(f.id.count)
                return rest.isEmpty || (rest.first == "-" && rest.count >= 9 && rest.allSatisfy { $0.isNumber || $0 == "-" })
            }
        }
    }

    /// The list a provider's `/models` gives, without what can't answer a question or is on its way out. nil: it isn't a list.
    public static func models(from data: Data, provider: Provider) -> [Model]? {
        let any = try? JSONSerialization.jsonObject(with: data)
        // Mistral's documentation shows a bare array, and its service an object as the others do.
        guard let rows = (any as? [String: Any])?["data"] as? [[String: Any]] ?? any as? [[String: Any]] else { return nil }
        var seen: Set<String> = []
        return rows.compactMap { row -> Model? in
            guard let id = row["id"] as? String, !id.isEmpty, id.utf8.count <= 200, !id.contains(where: \.isNewline), seen.insert(id).inserted else { return nil }
            return model(id, row, provider)
        }
    }

    private static func number(_ any: Any?) -> Double? { (any as? NSNumber)?.doubleValue ?? (any as? String).flatMap(Double.init) }
    private static func supported(_ caps: [String: Any], _ path: String...) -> Bool {
        var at: [String: Any]? = caps
        for step in path { at = at?[step] as? [String: Any] }
        return at?["supported"] as? Bool ?? false
    }

    private static func model(_ id: String, _ row: [String: Any], _ provider: Provider) -> Model? {
        let known = Known.family(id, provider)
        switch provider {
        case .anthropic:
            guard (row["lifecycle"] as? String ?? "active") == "active" else { return nil }
            let caps = row["capabilities"] as? [String: Any] ?? [:]
            let thinking: Model.Thinking = !supported(caps, "effort", "low") ? .unknown : supported(caps, "thinking", "types", "disabled") ? .canBeOff : .always
            // 0 in the documentation's example: unknown.
            func tokens(_ key: String) -> Int? { number(row[key]).flatMap { $0 > 0 ? Int($0) : nil } }
            return Model(id: id, name: row["display_name"] as? String, context: tokens("max_input_tokens"), maxOutput: tokens("max_tokens"), price: known?.price,
                         thinking: thinking, schema: supported(caps, "structured_outputs"), images: supported(caps, "image_input"), pdf: supported(caps, "pdf_input"),
                         webSearch: supported(caps, "server_tools", "web_search"), line: row["line"] as? String,
                         created: (row["created_at"] as? String).flatMap { try? Date($0, strategy: .iso8601).timeIntervalSince1970 } ?? 0)
        case .openai:
            guard row["shutdown_date"] == nil || row["shutdown_date"] is NSNull, id.hasPrefix("gpt-"),
                  !["audio", "realtime", "image", "transcribe", "tts", "search", "instruct", "codex"].contains(where: id.contains) else { return nil }
            return Model(id: id, context: known?.context, price: known?.price, thinking: known?.thinking ?? .unknown,
                         schema: true, images: true, pdf: true, webSearch: true, created: number(row["created"]) ?? 0)
        case .mistral:
            let caps = row["capabilities"] as? [String: Any] ?? [:]
            guard row["deprecation"] == nil || row["deprecation"] is NSNull, caps["completion_chat"] as? Bool ?? true else { return nil }
            return Model(id: id, name: row["name"] as? String, context: number(row["max_context_length"]).map { Int($0) }, price: known?.price, thinking: known?.thinking ?? .unknown,
                         schema: true, images: caps["vision"] as? Bool ?? false, created: number(row["created"]) ?? 0)
        case .openrouter:
            guard row["expiration_date"] == nil || row["expiration_date"] is NSNull, !id.hasSuffix(":batch") else { return nil }
            let architecture = row["architecture"] as? [String: Any] ?? [:], asked = Set(row["supported_parameters"] as? [String] ?? [])
            let into = architecture["input_modalities"] as? [String] ?? ["text"]
            guard architecture["output_modalities"] as? [String] ?? ["text"] == ["text"], into.contains("text"), architecture["instruct_type"] as? String != "none" else { return nil }
            let prices = row["pricing"] as? [String: Any] ?? [:]
            // "-1": no fixed price.
            let price = number(prices["prompt"]).flatMap { input in number(prices["completion"]).flatMap { output in
                input < 0 || output < 0 ? nil : Price(input: input * 1_000_000, output: output * 1_000_000)
            } }
            let top = row["top_provider"] as? [String: Any]
            return Model(id: id, name: row["name"] as? String, context: number(row["context_length"]).map { Int($0) }, maxOutput: number(top?["max_completion_tokens"]).map { Int($0) },
                         price: price, thinking: asked.contains("reasoning") ? .always : .unknown, schema: asked.contains("structured_outputs"),
                         images: into.contains("image"), pdf: into.contains("file"), webSearch: true, created: number(row["created"]) ?? 0)
        case .local:
            // "gpt-oss:120b-cloud": Ollama's own servers answer.
            let online = id.hasSuffix("-cloud") || id.hasSuffix(":cloud")
            guard !["embed", "whisper", "rerank"].contains(where: id.lowercased().contains) else { return nil }
            return Model(id: id, price: online ? nil : .free, schema: true, created: number(row["created"]) ?? 0, online: online)
        }
    }

    /// The model for a role in a provider's list. nil: Yor doesn't guess, the person picks one.
    public static func model(_ role: Role, in models: [Model], provider: Provider) -> Model? {
        func newest(_ these: [Model]) -> Model? { these.max { ($0.created, $1.id) < ($1.created, $0.id) } }
        switch provider {
        case .anthropic:
            return newest(models.filter { $0.line == (role == .fast ? "haiku" : "sonnet") })
                ?? Known.anthropic.first { $0.role == role }.flatMap { f in models.first { $0.id == f.id } }
        case .openai, .mistral:
            guard let family = Known.families(provider).first(where: { $0.role == role }) else { return nil }
            return models.first { $0.id == family.id } ?? newest(models.filter { Known.family($0.id, provider)?.id == family.id })
        case .openrouter:
            return Known.openrouter[role]?.lazy.compactMap { id in models.first { $0.id == id } }.first
        case .local:
            // One that stays here, when there is one; a single model does both.
            let here = models.filter { !$0.online }
            return here.count == 1 || role == .fast ? here.first : nil
        }
    }
}
