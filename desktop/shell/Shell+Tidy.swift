import CraCore
import Foundation

/// Tidy on the line above Today (TidyTabsService.swift), by CraCore's rules, or by the person's own model once there is one (MaxTidy.swift).
extension Shell {
    /// How the line shows it: "offered" beside Clear, "running" while the broom sweeps.
    func tidyState(of space: UUID) -> String? {
        guard !store.isBlank(space: space) else { return nil }
        if store.tidyingSpaces.contains(space) { return "running" }
        return store.settings.tidyTabs && store.canTidy(space) ? "offered" : nil
    }

    /// The rules answer at once: the groups come after one sweep of the broom, of the tabs that are there then.
    func tidy(_ space: UUID) -> Bool {
        guard tidyState(of: space) == "offered" else { return false }
        // Asked the first time; "no" tidies nothing.
        if yorMax.offers(.tidyTabs), !incognito, !yorMax.state.hasAgreed(.tidyTabs) {
            agreeing(to: .tidyTabs) { [weak self] in _ = self?.tidy(space) }
            return true
        }
        let store = store
        store.setTidying(space, true)
        Task { @MainActor in
            defer { store.setTidying(space, false) }
            if yorMax.isOpen(.tidyTabs), !incognito, let request = TidyTabsService.request(maxTabs(store.tidyCandidates(space)), in: space, store: store) {
                async let sweep: Void? = try? Task.sleep(for: .seconds(TidyTabs.minimumRun))
                let plan = await tidyByModel(request)
                _ = await sweep
                if let plan, store.settings.tidyTabs, store.space(space) != nil { return store.applyTidy(plan, tabIDs: request.tabIDs, in: space) }
            } else { try? await Task.sleep(for: .seconds(TidyTabs.minimumRun)) }
            guard store.settings.tidyTabs, store.space(space) != nil, let request = TidyTabsService.request(store.tidyCandidates(space), in: space, store: store) else { return }
            store.applyTidy(TidyTabsService.plan(request), tabIDs: request.tabIDs, in: space)
        }
        return true
    }
}

extension Shared {
    /// Settings ▸ Tidy new tabs automatically (#3250), as AppDelegate has it: looked at after every change, and the first look
    /// only takes note of the tabs there are.
    func startAutomaticTidy() {
        let look = { [weak self] in
            guard let self else { return }
            AutomaticTidyService.shared.sidebarChanged(store: store, onScreen: browsers.values.map { self.store.focusedSpaceID(window: $0.window) }) { [weak self] in
                self?.tidySurroundings ?? .init(sidebarInUse: true)
            }
        }
        store.onChange.append(look)
        look()
    }

    /// What it may not disturb: the tabs on screen and a sidebar in use.
    private var tidySurroundings: AutomaticTidyService.Surroundings {
        let open = browsers.values
        return .init(shown: open.reduce(into: []) { all, shell in
            all.formUnion(store.selectedTabID(in: store.focusedSpaceID(window: shell.window), window: shell.window).map(store.paneTabIDs) ?? [])
        }, sidebarInUse: open.contains { TidyTabs.Automatic.sidebarInUse(editing: $0.renaming != nil, pointerInside: $0.listInUse, pointerStillFor: 0) },
           loading: { [weak self] id in
            guard let self, pages[id] != nil else { return nil }
            return browsers.values.contains { $0.pageNavs[id]?.loading == true }
        })
    }
}

/// The Mac's service asks its model; here CraCore's rules answer, for the button and for AutomaticTidyService alike.
@MainActor
final class TidyTabsService {
    static let shared = TidyTabsService()
    let modelAvailable = true

    typealias Generate = @MainActor (TidyTabs.Request) async throws -> TidyTabsModel.Answer
    typealias Name = @MainActor ([LinkGroupNames.Tab]) async -> String?

    static func request(_ items: [SidebarItem], in space: UUID, store: SidebarStore) -> TidyTabs.Request? {
        let tabs = items.prefix(TidyTabs.maximumTabs).map { item in
            TidyTabs.Tab(id: item.id, title: item.displayTitle, host: item.tab.flatMap { URL(string: $0.url)?.host } ?? "")
        }
        let groups = store.tabGroups(in: space).map { TidyTabs.ExistingGroup(id: $0.id, name: $0.title ?? "") }
        return TidyTabs.request(tabs: tabs, existingGroups: groups, maximumBytes: .max)
    }

    private static func proposals(_ request: TidyTabs.Request) -> [TidyTabs.Proposal] {
        TidyTabs.ruleProposals(request.tabs, existingGroups: request.existingGroups, kindName: name)
    }
    static func plan(_ request: TidyTabs.Request) -> TidyTabs.Plan { request.plan(proposals(request)) }

    static func ask(_ request: TidyTabs.Request) async throws -> TidyTabsModel.Answer { .init(request: request, proposals: proposals(request)) }
    /// The rules name their groups.
    static func askName(_ tabs: [LinkGroupNames.Tab]) async -> String? { nil }
    static func named(_ answer: TidyTabsModel.Answer, by name: Name) async throws -> TidyTabs.Plan { answer.request.plan(answer.proposals) }

    private nonisolated static func name(of kind: TidyTabs.SiteKind) -> String {
        switch kind {
        case .mail: L10n.tr("Mail & Calendar")
        case .documents: L10n.tr("Documents")
        case .development: L10n.tr("Development")
        case .design: L10n.tr("Design")
        case .shopping: L10n.tr("Shopping")
        case .travel: L10n.tr("Travel")
        case .video: L10n.tr("Videos")
        case .music: L10n.tr("Music")
        case .social: L10n.tr("Social")
        case .news: L10n.tr("News")
        case .reference: L10n.tr("Reference")
        case .search: L10n.tr("Searches")
        case .assistants: L10n.tr("AI Assistants")
        case .money: L10n.tr("Money")
        case .games: L10n.tr("Games")
        case .work: L10n.tr("Work")
        }
    }
}

enum TidyTabsModel {
    struct Answer {
        let request: TidyTabs.Request
        let proposals: [TidyTabs.Proposal]
    }
}
