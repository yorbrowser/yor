import Foundation

extension DesktopMax {
    /// One day of one feature with one model: how often, how much. Never a question, a title or an address.
    public struct Use: Codable, Equatable, Sendable {
        /// "2027-01-02", where the person is.
        public var day: String
        public var feature: Feature
        public var model: String
        public var count: Int
        public var input: Int, output: Int
        /// Dollars; what has no known price isn't in it.
        public var cost: Double
        /// How many of `count` had no known price.
        public var unpriced: Int

        public init(day: String, feature: Feature, model: String, count: Int = 1, input: Int, output: Int, cost: Double?) {
            (self.day, self.feature, self.model, self.count, self.input, self.output) = (day, feature, model, count, input, output)
            (self.cost, unpriced) = (cost ?? 0, cost == nil ? count : 0)
        }
    }

    /// What a search on the web costs with Anthropic and OpenAI: 10 $ for a thousand. OpenRouter says its cost itself.
    static func searchPrice(_ provider: Provider) -> Double? {
        switch provider {
        case .anthropic, .openai: 0.01
        case .mistral, .openrouter, .local: nil
        }
    }

    /// Dollars for an answer. nil: nobody knows, and Yor says so rather than guess.
    public static func cost(_ reply: Reply, call: Call, model: Model, provider: Provider) -> Double? {
        if let said = reply.cost { return said }
        guard let price = model.price else { return nil }
        let (input, output) = tokens(reply, call: call)
        guard reply.webSearches > 0 else { return price.cost(input: input, output: output) }
        return searchPrice(provider).map { price.cost(input: input, output: output) + $0 * Double(reply.webSearches) }
    }
    /// What the service counted; for an answer cut before it said, what Yor can tell.
    public static func tokens(_ reply: Reply, call: Call) -> (input: Int, output: Int) {
        reply.counted ? (reply.inputTokens, reply.outputTokens) : (max(reply.inputTokens, call.inputTokens), max(reply.outputTokens, tokens(reply.text)))
    }

    /// The most a call may cost.
    public static func highest(_ call: Call, model: Model, provider: Provider) -> Double? {
        guard let price = model.price else { return nil }
        let text = price.cost(input: call.inputTokens, output: call.outputLimit(model))
        guard call.searchesWeb else { return text }
        // What is read there counts as input too: some 10,000 tokens a search.
        return searchPrice(provider).map { text + Double(webSearches) * ($0 + price.cost(input: 10_000, output: 0)) }
    }

    public static func day(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        func two(_ n: Int?) -> String { (n ?? 0) < 10 ? "0\(n ?? 0)" : "\(n ?? 0)" }
        return "\(c.year ?? 0)-\(two(c.month))-\(two(c.day))"
    }
    static func month(_ day: String) -> String { String(day.prefix(7)) }

    /// An amount the person typed: "3", "2,50". nil: none.
    public static func amount(typed: String) -> Double? {
        let text = typed.trimmingCharacters(in: CharacterSet(charactersIn: " $\u{A0}\u{202F}\n")).replacingOccurrences(of: ",", with: ".")
        return Double(text).flatMap(amount)
    }
    static func amount(_ value: Double) -> Double? { value.isFinite && value >= 0.01 && value <= 100_000 ? (value * 100).rounded() / 100 : nil }

    /// "$0.11": most questions cost less than a cent, which is said as that.
    public static func dollars(_ value: Double) -> String {
        if value > 0, value < 0.01 { return L10n.desktop("less than $0.01") }
        let amount = String(format: "%.2f", locale: L10n.locale, max(0, value))
        return L10n.desktop("$\(amount)")
    }

    /// Why a call doesn't start. Only a limit the person set has one.
    public enum Stop: Equatable, Sendable {
        case limit(Double)
        /// There is a limit and a model without a known price: it couldn't be held.
        case unknownPrice

        public var message: String {
            switch self {
            case .limit(let amount): L10n.desktop("You have reached the limit you set: \(DesktopMax.dollars(amount)) a month. Change it in Settings.")
            case .unknownPrice: L10n.desktop("This model’s price isn’t known, so Yor can’t hold the limit you set. Remove the limit or choose another model.")
            }
        }
    }
}

extension DesktopMax.State {
    public struct Month: Equatable, Sendable {
        public var cost = 0.0, count = 0, tokens = 0, unpriced = 0
    }
    public func month(of day: String) -> Month {
        uses.filter { DesktopMax.month($0.day) == DesktopMax.month(day) }.reduce(into: Month()) { all, use in
            all.cost += use.cost; all.count += use.count; all.tokens += use.input + use.output; all.unpriced += use.unpriced
        }
    }
    /// The month feature by feature, the dearest first.
    public func detail(of day: String) -> [DesktopMax.Use] {
        var rows: [String: DesktopMax.Use] = [:]
        for use in uses where DesktopMax.month(use.day) == DesktopMax.month(day) {
            let key = use.feature.rawValue + " " + use.model
            if rows[key] == nil { rows[key] = use } else { rows[key]?.add(use) }
        }
        return rows.values.sorted { ($0.cost, $0.count, $1.feature.rawValue) > ($1.cost, $1.count, $0.feature.rawValue) }
    }

    /// `reserved`: the most the calls on their way may still cost.
    public func stop(_ call: DesktopMax.Call, model: DesktopMax.Model, reserved: Double, day: String) -> DesktopMax.Stop? {
        guard let limit, let provider else { return nil }
        guard let most = DesktopMax.highest(call, model: model, provider: provider) else { return .unknownPrice }
        return most > 0 && month(of: day).cost + reserved + most > limit ? .limit(limit) : nil
    }

    /// Counts an answer. The amount to tell the person about when this took the month past their alert: once a month, and nothing stops.
    public mutating func count(_ use: DesktopMax.Use) -> Double? {
        if let at = uses.lastIndex(where: { $0.day == use.day && $0.feature == use.feature && $0.model == use.model }) { uses[at].add(use) } else { uses.append(use) }
        // A year and the month it is, to compare.
        let months = Set(uses.map { DesktopMax.month($0.day) }).sorted().suffix(13)
        uses.removeAll { !months.contains(DesktopMax.month($0.day)) }
        guard let alert, alerted != DesktopMax.month(use.day), month(of: use.day).cost > alert else { return nil }
        alerted = DesktopMax.month(use.day)
        return alert
    }
    /// Another amount is another question: it is told again.
    public mutating func setAlert(_ amount: Double?) {
        if amount != alert { alerted = nil }
        alert = amount
    }
    public mutating func clearUses() { uses = [] }
}

extension DesktopMax.Use {
    mutating func add(_ other: Self) {
        count += other.count; input += other.input; output += other.output; cost += other.cost; unpriced += other.unpriced
    }
}
