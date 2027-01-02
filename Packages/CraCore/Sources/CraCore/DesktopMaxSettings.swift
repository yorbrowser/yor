import Foundation

/// Settings ▸ AI ▸ Max on Windows and Linux: its rows and words.
extension DesktopMax {
    static let rowPrefix = "max."
    public static func has(row id: String) -> Bool { id.hasPrefix(rowPrefix) }

    /// The models, what Max does, and what it may cost. Before there is a key the switches show what there would be, and take nothing.
    public static func sections(_ state: State, models: [Model]) -> [DesktopSettings.Section] {
        func row(_ feature: Feature) -> DesktopSettings.Row {
            let on = feature.isAutomatic ? state.turnedOn.contains(feature) : state.isConnected && !state.turnedOff.contains(feature)
            return .init(id: rowPrefix + feature.rawValue, title: feature.title, detail: unable(feature, state) ?? L10n.desktop("Sends \(feature.sends)."), value: on ? "on" : "off",
                         busy: !state.isConnected || unable(feature, state) != nil ? true : nil)
        }
        var all: [DesktopSettings.Section] = []
        if state.isConnected {
            all.append(.init(title: L10n.desktop("Models"), rows: [modelRow(.fast, state, models), modelRow(.strong, state, models)]))
        }
        all.append(.init(title: L10n.desktop("When you ask"), rows: Feature.allCases.filter { !$0.isAutomatic }.map(row),
                         footnote: L10n.desktop("The first time, Yor says what a feature sends and asks you. Nothing is sent from Incognito windows, locked spaces, pages with a password or card field, or bank, health and government sites.")))
        all.append(.init(title: L10n.desktop("By itself"), rows: Feature.allCases.filter(\.isAutomatic).map(row),
                         footnote: L10n.desktop("These send something each time, without asking. They are off until you turn them on.")))
        if state.isConnected {
            func amount(_ id: String, _ title: String, _ detail: String, _ value: Double?) -> DesktopSettings.Row {
                .init(id: rowPrefix + id, title: title, detail: detail, value: value.map { String(format: "%.2f", locale: L10n.locale, $0) } ?? "", placeholder: L10n.desktop("None"))
            }
            all.append(.init(title: L10n.desktop("Spending"), rows: [
                amount("alert", L10n.desktop("Tell me past"), L10n.desktop("In dollars a month. Yor tells you once and stops nothing."), state.alert),
                amount("limit", L10n.desktop("Stop past"), L10n.desktop("In dollars a month. Max then waits for the next month."), state.limit),
            ], footnote: L10n.desktop("Yor sets no limit. What it counts is an estimate: your provider’s bill is what counts.")))
        }
        return all
    }

    /// Why the chosen model can't do `feature`.
    private static func unable(_ feature: Feature, _ state: State) -> String? {
        guard let model = state.fast else { return nil }
        switch feature {
        case .webSearch where !model.webSearch: return L10n.desktop("The model you chose can’t search the web.")
        case .files where !model.images && !model.pdf: return DocumentProblem.notRead.message
        default: return nil
        }
    }

    private static func modelRow(_ role: Role, _ state: State, _ models: [Model]) -> DesktopSettings.Row {
        let chosen = state.model(role)
        // The one chosen is in the menu even when the list couldn't be had.
        let all = models.contains { $0.id == chosen?.id } ? models : [chosen].compactMap { $0 } + models
        let sorted = all.sorted { ($0.name.lowercased(), $0.id) < ($1.name.lowercased(), $1.id) }
        return .init(id: rowPrefix + role.rawValue, title: role == .fast ? L10n.desktop("For everyday questions") : L10n.desktop("For long texts, when you ask for it"),
                     detail: chosen.map(line) ?? "", value: chosen?.id ?? "", options: sorted.map { .init(value: $0.id, title: $0.name) })
    }
    /// What a model costs, and where it runs when that isn't here.
    static func line(_ model: Model) -> String {
        if model.online { return L10n.desktop("This one doesn’t run on this computer: Ollama’s servers answer.") }
        guard let price = model.price else { return L10n.desktop("Yor doesn’t know its price.") }
        if price == .free { return L10n.desktop("Free, on your own computer.") }
        return L10n.desktop("\(dollars(price.input)) to read and \(dollars(price.output)) to write a million tokens, about 750,000 words.")
    }

    public enum Change: Equatable, Sendable { case model(Role, String), feature(Feature, Bool), alert(Double?), limit(Double?) }
    /// A row set to `value`; nil for a row or a value there isn't.
    public static func change(row id: String, to value: String) -> Change? {
        guard has(row: id) else { return nil }
        let name = String(id.dropFirst(rowPrefix.count))
        if let role = Role(rawValue: name) { return value.isEmpty ? nil : .model(role, value) }
        if let feature = Feature(rawValue: name) { return value == "on" || value == "off" ? .feature(feature, value == "on") : nil }
        let none = value.trimmingCharacters(in: .whitespaces).isEmpty, amount = amount(typed: value)
        guard none || amount != nil else { return nil }
        return name == "alert" ? .alert(amount) : name == "limit" ? .limit(amount) : nil
    }

    /// The line at the page's top.
    public static func status(_ state: State) -> (title: String, line: String) {
        guard let provider = state.provider, let fast = state.fast else {
            return (L10n.desktop("Max is off"), L10n.desktop("Add a key or a local model below. Nothing is sent before that."))
        }
        if state.paused { return (L10n.desktop("Max is paused"), Failure.badKey.message(provider)) }
        if !state.on { return (L10n.desktop("Max is off"), L10n.desktop("Your key stays in the keyring, and nothing is sent.")) }
        let here = provider == .local && !fast.online && state.account.map { isThisComputer($0.base) } == true
        return (L10n.desktop("Max is on"), here ? L10n.desktop("\(fast.name) answers on this computer.") : L10n.desktop("\(fast.name) answers. Requests go straight from this computer to \(provider.name)."))
    }

    /// "This month: about $0.42 for 31 requests."
    public static func spent(_ state: State, day: String) -> String {
        let month = state.month(of: day)
        guard month.count > 0 else { return L10n.desktop("Nothing asked this month.") }
        let asked = L10n.plural("%lld requests", month.count)
        if state.provider == .local, month.cost == 0 { return L10n.desktop("This month: \(asked), free.") }
        let text = month.cost > 0 && month.cost < 0.01 ? L10n.desktop("This month: less than $0.01 for \(asked).") : L10n.desktop("This month: about \(dollars(month.cost)) for \(asked).")
        return month.unpriced == 0 ? text : text + " " + L10n.plural("%lld of them have no known price.", month.unpriced)
    }
}
