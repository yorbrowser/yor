#if !canImport(Darwin)
import CraCore
import Foundation

/// Settings ▸ AI ▸ Max, while it is open. Of the key there are its last letters, and nothing else.
struct MaxSettingsState: Encodable {
    struct Provider: Encodable { var id, name, note: String; var key: Bool; var page: Bool }
    struct Use: Encodable { var title, model, detail: String }
    var title: String
    var line: String
    var on: Bool
    var connected: Bool
    var paused: Bool
    var provider: String?
    var name: String
    /// "…wxyz · In your computer’s keyring".
    var key: String?
    var note: String?
    var providers: [Provider]
    var local: [DesktopSettings.Option]
    var connecting: Bool
    var notice: String?
    var failed: Bool
    var spent: String
    var uses: [Use]
    var excluded: [String]
}

extension Shell {
    var maxSettings: MaxSettingsState? {
        guard settingsPage == .max else { return nil }
        let max = yorMax, state = max.state, said = DesktopMax.status(state), day = Max.today
        let place = max.place.map { $0 == .computer ? L10n.desktop("In your computer’s keyring") : L10n.desktop("Until Yor quits") }
        return MaxSettingsState(
            title: said.title, line: said.line, on: state.isReady, connected: state.isConnected, paused: state.paused, provider: state.provider?.rawValue, name: state.provider?.name ?? "",
            key: max.hint.map { [$0, place].compactMap { $0 }.joined(separator: " · ") }, note: state.provider?.dataNote,
            providers: DesktopMax.Provider.allCases.map { .init(id: $0.rawValue, name: $0.name, note: $0.dataNote, key: $0.needsKey, page: $0.keyPage != nil) },
            local: [.init(value: DesktopMax.ollama, title: "Ollama"), .init(value: DesktopMax.lmStudio, title: "LM Studio")],
            connecting: max.connecting, notice: max.notice?.text, failed: max.notice?.failed == true, spent: DesktopMax.spent(state, day: day),
            uses: state.detail(of: day).map { use in
                let cost = use.unpriced == use.count ? L10n.desktop("unknown price") : use.cost == 0 ? L10n.desktop("free") : DesktopMax.dollars(use.cost)
                return .init(title: use.feature.title, model: use.model, detail: [L10n.plural("%lld requests", use.count), cost].joined(separator: " · "))
            },
            excluded: state.excluded)
    }

    /// nil: not one of Settings'. The key comes in `text`, from the page's field, and is never said back.
    func run(maxSettings command: ShellCommand) -> Bool? {
        guard let title = command.title, title.hasPrefix("set ") else { return nil }
        let max = yorMax
        switch title.dropFirst(4) {
        case "connect":
            guard let provider = command.name.flatMap(DesktopMax.Provider.init) else { return false }
            max.connect(provider, key: command.text ?? "", localBase: command.url)
        // What was pasted says whose it is, by itself.
        case "guess":
            guard let typed = command.text, case .provider(let provider) = DesktopMax.provider(ofKey: typed) else { return false }
            max.connect(provider, key: typed)
        case "disconnect":
            ask(DesktopDialog(title: L10n.desktop("Turn Max off and remove the key?"), message: L10n.desktop("The key leaves your computer’s keyring. It still works at your provider: delete it there if you don’t need it any more."),
                              actions: [DialogAction(L10n.tr("Remove")), .cancel])) { [weak self] n, _ in
                guard n == 0, let self else { return }
                yorMax.disconnect()
                for shell in shared.windows.values { shell.closeMax() }
            }
        case "on":
            guard let on = command.on, max.state.isConnected else { return false }
            max.change { $0.on = on; if on { $0.paused = false } }
            if !on { for shell in shared.windows.values { shell.closeMax() } }
        case "keyPage":
            guard let page = command.name.flatMap(DesktopMax.Provider.init)?.keyPage else { return false }
            settingsPage = nil
            open(page: page.absoluteString, inProfile: nil)
        case "exclude":
            guard let site = command.text.flatMap(DesktopMax.site) else {
                max.notice = (L10n.desktop("This isn’t a site’s address."), true)
                return false
            }
            max.change { if !$0.excluded.contains(site) { $0.excluded.append(site) } }
        case "include": max.change { $0.excluded.removeAll { $0 == command.text } }
        case "clearUses": max.change { $0.clearUses() }
        default: return false
        }
        return true
    }

    /// A row of DesktopMax.sections.
    func set(max id: String, to value: String) -> Bool {
        guard let change = DesktopMax.change(row: id, to: value) else { return false }
        switch change {
        case .model(let role, let id): return yorMax.choose(id, for: role)
        case .feature(let feature, let on):
            guard yorMax.state.isConnected else { return false }
            yorMax.change { $0.set(feature, on: on) }
        case .alert(let amount): yorMax.change { $0.setAlert(amount) }
        case .limit(let amount): yorMax.change { $0.limit = amount }
        }
        return true
    }
}
#endif
