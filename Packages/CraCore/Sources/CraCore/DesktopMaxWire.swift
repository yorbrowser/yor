import Foundation

extension DesktopMax {
    /// JSON that keeps its keys' order: providers write a schema's fields in the order they come, and quotes come before the answer.
    public indirect enum JSON: Equatable, Sendable, ExpressibleByStringLiteral, ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral,
                               ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral {
        case string(String), int(Int), bool(Bool), array([JSON]), object([Field]), null
        public struct Field: Equatable, Sendable { var key: String, value: JSON }

        public init(stringLiteral value: String) { self = .string(value) }
        public init(booleanLiteral value: Bool) { self = .bool(value) }
        public init(integerLiteral value: Int) { self = .int(value) }
        public init(arrayLiteral elements: JSON...) { self = .array(elements) }
        public init(dictionaryLiteral elements: (String, JSON)...) { self = .object(elements.map { Field(key: $0.0, value: $0.1) }) }

        mutating func set(_ key: String, _ value: JSON) {
            guard case .object(let fields) = self else { return }
            self = .object(fields.filter { $0.key != key } + [Field(key: key, value: value)])
        }
        var text: String {
            switch self {
            case .string(let s): Self.quoted(s)
            case .int(let n): "\(n)"
            case .bool(let b): b ? "true" : "false"
            case .array(let all): "[" + all.map(\.text).joined(separator: ",") + "]"
            case .object(let fields): "{" + fields.map { Self.quoted($0.key) + ":" + $0.value.text }.joined(separator: ",") + "}"
            case .null: "null"
            }
        }
        private static func quoted(_ s: String) -> String {
            var out = "\""
            for u in s.unicodeScalars {
                switch u {
                case "\"": out += "\\\""
                case "\\": out += "\\\\"
                case "\n": out += "\\n"
                case "\r": out += "\\r"
                case "\t": out += "\\t"
                case _ where u.value < 0x20: out += "\\u" + String(repeating: "0", count: 4 - String(u.value, radix: 16).count) + String(u.value, radix: 16)
                default: out.unicodeScalars.append(u)
                }
            }
            return out + "\""
        }

        /// An object with every field required and no other, which is what strict schemas ask for.
        public static func schema(_ fields: KeyValuePairs<String, JSON>) -> JSON {
            ["type": "object", "properties": .object(fields.map { Field(key: $0.key, value: $0.value) }),
             "required": .array(fields.map { .string($0.key) }), "additionalProperties": false]
        }
        public static func text(_ description: String) -> JSON { ["type": "string", "description": .string(description)] }
        public static func list(_ items: JSON, _ description: String) -> JSON { ["type": "array", "description": .string(description), "items": items] }
        public static func whole(_ description: String) -> JSON { ["type": "integer", "description": .string(description)] }
        public static func flag(_ description: String) -> JSON { ["type": "boolean", "description": .string(description)] }
        public static func choice(_ values: [String], _ description: String) -> JSON {
            ["type": "string", "description": .string(description), "enum": .array(values.map { .string($0) })]
        }
    }

    public enum Part: Equatable, Sendable {
        case text(String)
        /// Its type ("image/png") and bytes.
        case image(String, Data)
        case pdf(String, Data)
    }
    public struct Message: Equatable, Sendable {
        public var fromPerson: Bool
        public var parts: [Part]
        public init(_ text: String, fromPerson: Bool = true) { (self.fromPerson, parts) = (fromPerson, [.text(text)]) }
        public init(parts: [Part]) { (fromPerson, self.parts) = (true, parts) }
        var text: String { parts.compactMap { if case .text(let t) = $0 { t } else { nil } }.joined(separator: "\n") }
    }

    /// One question to a model. It never has tools Yor would run: an answer is text, or fields Yor checks.
    public struct Call: Equatable, Sendable {
        public var feature: Feature
        public var system: String
        public var messages: [Message]
        /// The answer's fields; nil for plain text.
        public var schema: JSON?
        /// Tokens of answer, without the thinking.
        public var answer: Int
        /// The provider looks on the web itself and says where it read.
        public var searchesWeb: Bool

        public init(_ feature: Feature, system: String, messages: [Message], schema: JSON? = nil, answer: Int, searchesWeb: Bool = false) {
            (self.feature, self.system, self.messages, self.schema, self.answer, self.searchesWeb) = (feature, system, messages, schema, answer, searchesWeb)
        }
        public init(_ feature: Feature, system: String, prompt: String, schema: JSON? = nil, answer: Int) {
            self.init(feature, system: system, messages: [Message(prompt)], schema: schema, answer: answer)
        }

        var inputText: String { ([system] + messages.map(\.text)).joined(separator: "\n") + (schema?.text ?? "") }
        /// What it may cost at most: text at three bytes a token, which is on the high side for English and French alike.
        public var inputTokens: Int {
            DesktopMax.tokens(inputText) + messages.flatMap(\.parts).reduce(0) { sum, part in
                switch part {
                case .text: sum
                // A full image is some 1,600 tokens at Anthropic; a page of PDF some 3,000, and about 50 KB.
                case .image: sum + 1_600
                case .pdf(_, let data): sum + max(3_000, data.count / 16)
                }
            }
        }
        public func outputLimit(_ model: Model) -> Int {
            // A model that thinks counts it in the same limit.
            let all = answer + (model.thinking == .canBeOff ? 0 : DesktopMax.thinkingRoom)
            return min(all, model.maxOutput ?? all)
        }
    }

    static let thinkingRoom = 4_000
    static func tokens(_ text: String) -> Int { (text.utf8.count + 2) / 3 }

    /// A request without its key: the shell adds that last, and only for the address the key was given for.
    public struct Request: Equatable, Sendable {
        public enum Auth: Equatable, Sendable { case none, bearer, apiKey }
        public var url: URL
        public var headers: [String: String]
        public var body: Data?
        public var auth: Auth

        /// Its headers with the key in them. nil: `url` isn't at `base`, whatever the reason.
        public func headers(key: Secret?, base: URL) -> [String: String]? {
            guard url.scheme == base.scheme, url.host() == base.host(), url.port == base.port else { return nil }
            var all = headers
            switch (auth, key) {
            case (.none, _): break
            case (.bearer, let key?): all["Authorization"] = "Bearer " + key.reveal()
            case (.apiKey, let key?): all["x-api-key"] = key.reveal()
            default: return nil
            }
            return all
        }
    }

    public struct Account: Equatable, Sendable {
        public var provider: Provider
        public var base: URL
        /// Some local servers ask for a key too.
        public var hasKey: Bool
        public init?(_ provider: Provider, localBase: String? = nil, hasKey: Bool = true) {
            guard let base = provider.base ?? localBase.flatMap(DesktopMax.localBase) else { return nil }
            (self.provider, self.base, self.hasKey) = (provider, base, provider.needsKey || hasKey)
        }
        var auth: Request.Auth { provider == .anthropic ? .apiKey : hasKey ? .bearer : .none }
        var headers: [String: String] {
            switch provider {
            case .anthropic: ["anthropic-version": "2026-10-21"]
            // Says which app it is to OpenRouter, as it asks; nothing about the person.
            case .openrouter: ["X-Title": "Yor"]
            case .openai, .mistral, .local: [:]
            }
        }
    }

    /// The list of models: it costs nothing and proves the key.
    public static func modelsRequest(_ account: Account) -> Request {
        var url = account.base.appending(path: "models")
        if account.provider == .anthropic { url.append(queryItems: [URLQueryItem(name: "limit", value: "1000")]) }
        return Request(url: url, headers: account.headers, body: nil, auth: account.auth)
    }

    /// OpenRouter shows its list to anyone: this is what proves its key.
    public static func keyRequest(_ account: Account) -> Request? {
        account.provider == .openrouter ? Request(url: account.base.appending(path: "key"), headers: account.headers, body: nil, auth: account.auth) : nil
    }

    public static func request(_ call: Call, model: Model, account: Account) -> Request {
        let (path, body) = switch account.provider.wire {
        case .messages: ("messages", messagesBody(call, model))
        case .responses: ("responses", responsesBody(call, model))
        case .chat: ("chat/completions", chatBody(call, model, account.provider))
        }
        var headers = account.headers
        headers["Content-Type"] = "application/json"
        headers["Accept"] = "text/event-stream"
        return Request(url: account.base.appending(path: path), headers: headers, body: Data(body.text.utf8), auth: account.auth)
    }

    /// Said in words to a model that takes no schema. The answer is checked the same way.
    private static func system(_ call: Call, _ model: Model) -> String {
        guard let schema = call.schema, !model.schema else { return call.system }
        return call.system + "\n\nAnswer with one JSON object and nothing else, following this JSON schema:\n" + schema.text
    }

    // https://platform.claude.com/docs/en/api/messages/create
    private static func messagesBody(_ call: Call, _ model: Model) -> JSON {
        var body: JSON = ["model": .string(model.id), "max_tokens": .int(call.outputLimit(model)), "stream": true, "system": .string(system(call, model))]
        body.set("messages", .array(call.messages.map { message in
            ["role": message.fromPerson ? "user" : "assistant", "content": .array(message.parts.map { part in
                switch part {
                case .text(let text): ["type": "text", "text": .string(text)]
                case .image(let type, let data): ["type": "image", "source": ["type": "base64", "media_type": .string(type), "data": .string(data.base64EncodedString())]]
                case .pdf(_, let data): ["type": "document", "source": ["type": "base64", "media_type": "application/pdf", "data": .string(data.base64EncodedString())]]
                }
            })]
        }))
        if model.thinking == .canBeOff { body.set("thinking", ["type": "disabled"]) }
        var output: JSON = [:]
        if model.thinking != .unknown { output.set("effort", "low") }
        if let schema = call.schema, model.schema { output.set("format", ["type": "json_schema", "schema": schema]) }
        if output != [:] { body.set("output_config", output) }
        if call.searchesWeb { body.set("tools", [["type": "web_search_20250305", "name": "web_search", "max_uses": .int(webSearches)]]) }
        return body
    }

    /// Searches one answer may make, where the provider lets Yor say.
    public static let webSearches = 3

    // https://developers.openai.com/api/reference/resources/responses
    private static func responsesBody(_ call: Call, _ model: Model) -> JSON {
        // store: false, or OpenAI keeps the conversation for thirty days.
        var body: JSON = ["model": .string(model.id), "max_output_tokens": .int(call.outputLimit(model)), "stream": true, "store": false,
                          "instructions": .string(system(call, model))]
        body.set("input", .array(call.messages.map { message in
            ["role": message.fromPerson ? "user" : "assistant", "content": .array(message.parts.map { part in
                switch part {
                case .text(let text): ["type": message.fromPerson ? "input_text" : "output_text", "text": .string(text)]
                case .image(let type, let data): ["type": "input_image", "image_url": .string("data:\(type);base64," + data.base64EncodedString())]
                case .pdf(let name, let data): ["type": "input_file", "filename": .string(name), "file_data": .string("data:application/pdf;base64," + data.base64EncodedString())]
                }
            })]
        }))
        switch model.thinking {
        case .unknown: break
        case .canBeOff: body.set("reasoning", ["effort": "none"])
        case .always: body.set("reasoning", ["effort": "low"])
        }
        if let schema = call.schema, model.schema {
            body.set("text", ["format": ["type": "json_schema", "name": "answer", "schema": schema, "strict": true]])
        }
        if call.searchesWeb { body.set("tools", [["type": "web_search"]]) }
        return body
    }

    // Mistral's, OpenRouter's, Ollama's and LM Studio's.
    private static func chatBody(_ call: Call, _ model: Model, _ provider: Provider) -> JSON {
        var body: JSON = ["model": .string(model.id), "max_tokens": .int(call.outputLimit(model)), "stream": true]
        body.set("messages", .array([["role": "system", "content": .string(system(call, model))]] + call.messages.map { message in
            // Text alone stays a string: small servers know nothing else.
            if message.parts.allSatisfy({ if case .text = $0 { true } else { false } }) {
                return ["role": message.fromPerson ? "user" : "assistant", "content": .string(message.text)]
            }
            return ["role": "user", "content": .array(message.parts.map { part in
                switch part {
                case .text(let text): ["type": "text", "text": .string(text)]
                case .image(let type, let data): ["type": "image_url", "image_url": ["url": .string("data:\(type);base64," + data.base64EncodedString())]]
                case .pdf(let name, let data): ["type": "file", "file": ["filename": .string(name), "file_data": .string("data:application/pdf;base64," + data.base64EncodedString())]]
                }
            })]
        }))
        if let schema = call.schema, model.schema {
            body.set("response_format", ["type": "json_schema", "json_schema": ["name": "answer", "schema": schema, "strict": true]])
        }
        switch provider {
        case .openrouter:
            if model.thinking != .unknown { body.set("reasoning", ["effort": "low"]) }
            body.set("provider", ["data_collection": "deny", "require_parameters": true])
            if call.searchesWeb { body.set("tools", [["type": "openrouter:web_search"]]) }
        case .mistral:
            // It sends the count without being asked, and its documentation has no stream_options.
            if model.thinking != .unknown { body.set("reasoning_effort", "low") }
        default:
            body.set("stream_options", ["include_usage": true])
        }
        return body
    }

    // MARK: Answers

    public enum Failure: Error, Equatable, Sendable {
        case offline
        /// 401: Max waits for another key.
        case badKey
        /// 403: this key may not do that, or the service won't take this text.
        case denied
        case noCredit
        /// With the seconds the service asked to wait, when it did.
        case tooMany(wait: Int?)
        case overloaded
        case modelGone
        case tooLong
        case timeout
        /// The service wants to send Yor elsewhere, which it doesn't follow with a key.
        case redirected
        /// What it said, without a key or an address in it.
        case other(String)

        /// Worth one more try, when nothing was shown yet.
        public var isPassing: Bool { self == .overloaded || self == .timeout }

        public static func http(_ status: Int, body: Data, retryAfter: String? = nil, known: Set<String> = []) -> Failure {
            let any = try? JSONSerialization.jsonObject(with: body.prefix(65_536))
            let row = any as? [String: Any] ?? (any as? [[String: Any]])?.first ?? [:]
            let error = row["error"] as? [String: Any] ?? row
            let kind = [error["type"], error["code"], (error["details"] as? [String: Any])?["error_code"]].compactMap { $0 as? String }.joined(separator: " ")
            switch status {
            case 300..<400: return .redirected
            case 401: return .badKey
            case 402: return .noCredit
            case 403: return .denied
            case 404: return .modelGone
            case 408, 504: return .timeout
            case 413: return .tooLong
            case 429:
                if ["insufficient_quota", "credit_balance_exhausted", "spend_limit", "billing"].contains(where: kind.contains) { return .noCredit }
                return .tooMany(wait: retryAfter.flatMap { Int($0.trimmingCharacters(in: .whitespaces)) }.flatMap { (0...86_400).contains($0) ? $0 : nil })
            case 500...: return .overloaded
            default:
                if kind.contains("context_length") { return .tooLong }
                if kind.contains("billing") || kind.contains("insufficient_quota") { return .noCredit }
                if kind.contains("model_not_found") { return .modelGone }
                return .other(said((error["message"] ?? row["message"] ?? row["detail"]) as? String, known: known) ?? "HTTP \(status)")
            }
        }
        /// An error inside a stream that began well.
        static func inStream(_ error: [String: Any]) -> Failure {
            let kind = [error["type"], error["code"]].compactMap { $0 as? String }.joined(separator: " ")
            if let code = (error["code"] as? NSNumber)?.intValue, code >= 400 {
                return http(code, body: (try? JSONSerialization.data(withJSONObject: ["error": error])) ?? Data())
            }
            if kind.contains("overloaded") || kind.contains("server_error") || kind.contains("api_error") { return .overloaded }
            if kind.contains("rate_limit") { return .tooMany(wait: nil) }
            if kind.contains("timeout") { return .timeout }
            if kind.contains("insufficient_quota") || kind.contains("billing") { return .noCredit }
            return .other(said(error["message"] as? String) ?? L10n.desktop("The service stopped."))
        }
        /// A service's sentence, as a line of plain text. It may repeat a key.
        static func said(_ message: String?, known: Set<String> = []) -> String? {
            guard let message else { return nil }
            let line = DesktopMax.plain(SecretMask.masking(message, known: known)).split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return line.isEmpty ? nil : String(line.prefix(200))
        }

        public func message(_ provider: Provider) -> String {
            switch self {
            case .offline where provider == .local: L10n.desktop("Nothing answers at your local model’s address. Is it running?")
            case .offline: L10n.desktop("\(provider.name) can’t be reached. Check your connection.")
            case .badKey: L10n.desktop("\(provider.name) doesn’t accept this key. Replace it in Settings.")
            case .denied: L10n.desktop("\(provider.name) refused this request.")
            case .noCredit: L10n.desktop("There is no credit left on your \(provider.name) account.")
            case .tooMany(let wait?) where wait > 0: L10n.desktop("\(provider.name) asks to wait \(wait) s before the next question.")
            case .tooMany: L10n.desktop("Too many questions at once for \(provider.name). Try again in a moment.")
            case .overloaded: L10n.desktop("\(provider.name) has a problem right now. Try again in a moment.")
            case .modelGone: L10n.desktop("This model isn’t available any more. Choose another in Settings.")
            case .tooLong: L10n.desktop("This is too long for the model.")
            case .timeout: L10n.desktop("\(provider.name) took too long to answer.")
            case .redirected: L10n.desktop("\(provider.name) answered from another address, which Yor doesn’t follow.")
            case .other(let said): L10n.desktop("\(provider.name) said: \(said)")
            }
        }
    }

    /// A page the provider read on the web for its answer.
    public struct WebSource: Codable, Equatable, Hashable, Sendable {
        public var title: String
        public var url: URL
    }

    /// An answer as it comes, whole at every byte: the connection may cut anywhere.
    public struct Reply: Equatable, Sendable {
        public enum End: Equatable, Sendable {
            case complete
            /// The limit of tokens.
            case tooShort
            /// The model said no.
            case refused
            /// It couldn't hold to the schema.
            case broken
            /// The connection closed before the end.
            case cut
        }
        public private(set) var text = ""
        public private(set) var inputTokens = 0, outputTokens = 0, webSearches = 0
        /// Dollars, from a service that says it itself (OpenRouter).
        public private(set) var cost: Double?
        /// Whether the service said how much it was, which a cut answer doesn't.
        public private(set) var counted = false
        public private(set) var sources: [WebSource] = []
        public private(set) var end: End?
        public private(set) var failure: Failure?

        /// An answer that goes on for ever isn't held for ever.
        static let maximumText = 400_000, maximumLine = 4_000_000, maximumSources = 12

        private let wire: Wire
        private var line: [UInt8] = []
        private var data: [UInt8] = []
        private var hasData = false, lastWasReturn = false

        init(wire: Wire) { self.wire = wire }
        public init(provider: Provider) { self.init(wire: provider.wire) }

        public mutating func feed(_ bytes: some Sequence<UInt8>) {
            for byte in bytes where failure == nil {
                // "\n", "\r" or "\r\n" ends a line.
                if byte == 0x0A, lastWasReturn { lastWasReturn = false; continue }
                lastWasReturn = byte == 0x0D
                if byte == 0x0A || byte == 0x0D { endLine(); continue }
                line.append(byte)
                if line.count > Self.maximumLine { failure = .tooLong }
            }
        }

        /// The connection closed.
        public mutating func finish() {
            // A last event without its empty line: half of one reads as nothing.
            if !line.isEmpty { endLine() }
            if hasData { endEvent() }
            if end == nil, failure == nil { end = .cut }
        }

        private mutating func endLine() {
            defer { line.removeAll(keepingCapacity: true) }
            if line.isEmpty { return endEvent() }
            // ": OPENROUTER PROCESSING" keeps the connection; "event:" says again what the data says.
            guard line.starts(with: Array("data:".utf8)) else { return }
            var value = line.dropFirst(5)
            if value.first == 0x20 { value = value.dropFirst() }
            if hasData { data.append(0x0A) }
            data += value
            hasData = true
            if data.count > Self.maximumLine { failure = .tooLong }
        }

        private mutating func endEvent() {
            defer { data.removeAll(keepingCapacity: true); hasData = false }
            guard hasData, let event = (try? JSONSerialization.jsonObject(with: Data(data))) as? [String: Any] else { return }
            switch wire {
            case .messages: messages(event)
            case .responses: responses(event)
            case .chat: chat(event)
            }
            if text.utf8.count > Self.maximumText { failure = .tooLong }
        }

        private func int(_ any: Any?) -> Int? { (any as? NSNumber)?.intValue }
        private mutating func source(_ row: [String: Any]) {
            guard sources.count < Self.maximumSources, let url = (row["url"] as? String).flatMap(URL.init(string:)), ["http", "https"].contains(url.scheme?.lowercased()),
                  let host = url.host(), !sources.contains(where: { $0.url == url }) else { return }
            let title = DesktopMax.plain(row["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            sources.append(WebSource(title: title.isEmpty ? host : String(title.prefix(200)), url: url))
        }

        private mutating func messages(_ event: [String: Any]) {
            func usage(_ u: [String: Any]?) {
                guard let u else { return }
                if let n = int(u["input_tokens"]) { inputTokens = n + (int(u["cache_read_input_tokens"]) ?? 0) + (int(u["cache_creation_input_tokens"]) ?? 0) }
                if let n = int(u["output_tokens"]) { outputTokens = n }
                if let n = int((u["server_tool_use"] as? [String: Any])?["web_search_requests"]) { webSearches = n }
            }
            switch event["type"] as? String {
            case "message_start": usage((event["message"] as? [String: Any])?["usage"] as? [String: Any])
            case "content_block_start":
                // What came before a search was the model saying it would look.
                if (event["content_block"] as? [String: Any])?["type"] as? String == "server_tool_use" { text = "" }
            case "content_block_delta":
                let delta = event["delta"] as? [String: Any] ?? [:]
                switch delta["type"] as? String {
                case "text_delta": text += delta["text"] as? String ?? ""
                case "citations_delta": if let citation = delta["citation"] as? [String: Any] { source(citation) }
                default: break
                }
            case "message_delta":
                usage(event["usage"] as? [String: Any])
                switch (event["delta"] as? [String: Any])?["stop_reason"] as? String {
                case nil: break
                case "end_turn", "stop_sequence": (end, counted) = (.complete, true)
                case "refusal": (end, counted) = (.refused, true)
                case "schema_enforcement_failed": (end, counted) = (.broken, true)
                // max_tokens, model_context_window_exceeded, server_timeout, pause_turn and what comes later: it isn't whole.
                default: (end, counted) = (.tooShort, true)
                }
            case "error": failure = .inStream(event["error"] as? [String: Any] ?? [:])
            default: break
            }
        }

        private mutating func responses(_ event: [String: Any]) {
            let response = event["response"] as? [String: Any] ?? [:]
            switch event["type"] as? String {
            case "response.output_text.delta": text += event["delta"] as? String ?? ""
            case "response.output_text.annotation.added":
                if let note = event["annotation"] as? [String: Any], note["type"] as? String == "url_citation" { source(note) }
            case "response.output_item.done":
                if (event["item"] as? [String: Any])?["type"] as? String == "web_search_call" { webSearches += 1 }
            case "response.refusal.delta", "response.refusal.done": end = .refused
            case "response.completed", "response.incomplete":
                if let u = response["usage"] as? [String: Any] { (inputTokens, outputTokens, counted) = (int(u["input_tokens"]) ?? 0, int(u["output_tokens"]) ?? 0, true) }
                if end == .refused { break }
                let reason = (response["incomplete_details"] as? [String: Any])?["reason"] as? String
                end = event["type"] as? String == "response.completed" ? .complete : reason == "content_filter" ? .refused : .tooShort
            case "response.failed": failure = .inStream(response["error"] as? [String: Any] ?? [:])
            case "error": failure = .inStream(event)
            default: break
            }
        }

        private mutating func chat(_ event: [String: Any]) {
            if let error = event["error"] as? [String: Any] { failure = .inStream(error); return }
            if let u = event["usage"] as? [String: Any], let input = int(u["prompt_tokens"]) {
                (inputTokens, outputTokens, counted) = (input, int(u["completion_tokens"]) ?? 0, true)
                if let n = int(((u["server_tool_use_details"] ?? u["server_tool_use"]) as? [String: Any])?["web_search_requests"]) { webSearches = n }
                if let n = (u["cost"] as? NSNumber)?.doubleValue, n >= 0, n.isFinite { cost = n }
            }
            guard let choice = (event["choices"] as? [[String: Any]])?.first else { return }
            if let delta = choice["delta"] as? [String: Any] {
                if let piece = delta["content"] as? String { text += piece }
                // Mistral's models that think send pieces with a type: only the text is the answer.
                for piece in delta["content"] as? [[String: Any]] ?? [] where piece["type"] as? String == "text" { text += piece["text"] as? String ?? "" }
                for note in delta["annotations"] as? [[String: Any]] ?? [] { if let cited = note["url_citation"] as? [String: Any] { source(cited) } }
                if let no = delta["refusal"] as? String, !no.isEmpty { end = .refused }
            }
            guard let reason = choice["finish_reason"] as? String, end != .refused else { return }
            switch reason {
            case "stop": end = .complete
            case "content_filter": end = .refused
            case "error": failure = .inStream(choice["error"] as? [String: Any] ?? [:])
            default: end = .tooShort
            }
        }
    }

    /// Text from outside, without what could hide or move other text: control characters, and marks that turn a line around.
    public static func plain(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { u in
            if u == "\n" || u == "\t" { return true }
            if u.value < 0x20 || (0x7F...0x9F).contains(u.value) { return false }
            return !(0x202A...0x202E).contains(u.value) && !(0x2066...0x2069).contains(u.value) && !(0xE0000...0xE007F).contains(u.value)
        }))
    }

    /// The object in a structured answer. A model without a schema may put it in a fence, or a word before it.
    public static func object(_ text: String) -> [String: Any]? {
        guard let from = text.firstIndex(of: "{"), let to = text.lastIndex(of: "}"), from < to else { return nil }
        return (try? JSONSerialization.jsonObject(with: Data(text[from...to].utf8))) as? [String: Any]
    }
}
