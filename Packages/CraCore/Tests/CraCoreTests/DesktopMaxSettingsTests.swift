import Foundation
import Testing
@testable import CraCore

/// Settings ▸ AI ▸ Max (DesktopMaxSettings.swift).
@Suite struct DesktopMaxSettingsTests {
    private let fast = DesktopMax.Model(id: "small", name: "Small", price: .init(input: 0.1, output: 0.5), images: true)
    private let strong = DesktopMax.Model(id: "big", name: "Big", price: .init(input: 2, output: 10))
    private func on(_ provider: DesktopMax.Provider = .anthropic, model: DesktopMax.Model? = nil) -> DesktopMax.State {
        var state = DesktopMax.State()
        state.connect(provider, localBase: provider == .local ? DesktopMax.ollama : nil, localKey: false, models: [])
        (state.fast, state.strong) = (model ?? fast, strong)
        return state
    }
    private func row(_ id: String, _ state: DesktopMax.State, models: [DesktopMax.Model] = []) -> DesktopSettings.Row? {
        DesktopMax.sections(state, models: models).flatMap(\.rows).first { $0.id == "max." + id }
    }

    @Test func beforeAKeyNothingIsOn() {
        let rows = DesktopMax.sections(.init(), models: []).flatMap(\.rows)
        #expect(rows.count == DesktopMax.Feature.allCases.count)
        #expect(rows.allSatisfy { $0.value == "off" && $0.busy == true })
        #expect(DesktopMax.status(.init()).line.contains("Nothing is sent before that."))
    }

    @Test func whatActsByItselfWaitsToBeTurnedOn() {
        #expect(row("ask", on())?.value == "on")
        for feature in DesktopMax.Feature.allCases where feature.isAutomatic { #expect(row(feature.rawValue, on())?.value == "off") }
    }

    @Test func noLimitUntilThePersonSetsOne() {
        #expect(row("limit", on())?.value == "" && row("limit", on())?.placeholder == "None")
        #expect(row("alert", on())?.value == "")
        #expect(DesktopMax.change(row: "max.limit", to: "5") == .limit(5))
        #expect(DesktopMax.change(row: "max.limit", to: " ") == .limit(nil))
        #expect(DesktopMax.change(row: "max.alert", to: "2,50") == .alert(2.5))
        #expect(DesktopMax.change(row: "max.alert", to: "a lot") == nil)
    }

    @Test func rowsTakeOnlyWhatTheyHave() {
        #expect(DesktopMax.change(row: "max.ask", to: "off") == .feature(.ask, false))
        #expect(DesktopMax.change(row: "max.ask", to: "maybe") == nil)
        #expect(DesktopMax.change(row: "max.fast", to: "small") == .model(.fast, "small"))
        #expect(DesktopMax.change(row: "max.nothing", to: "on") == nil)
        #expect(DesktopMax.change(row: "agentGlow", to: "on") == nil)
    }

    @Test func theModelChosenIsListedEvenWithoutTheList() {
        #expect(row("fast", on())?.options?.map(\.value) == ["small"])
        #expect(row("fast", on(), models: [strong, fast])?.options?.map(\.title) == ["Big", "Small"])
    }

    @Test func aFeatureTheModelCannotDoSaysSo() {
        let blind = DesktopMax.Model(id: "m", price: .free)
        #expect(row("files", on(model: blind))?.busy == true)
        #expect(row("webSearch", on(model: blind))?.detail.contains("search the web") == true)
        #expect(row("files", on())?.busy == nil)
    }

    @Test func itSaysWhereTheModelRuns() {
        let here = DesktopMax.Model(id: "llama", price: .free), away = DesktopMax.Model(id: "big-cloud", online: true)
        #expect(DesktopMax.status(on(.local, model: here)).line.contains("on this computer."))
        #expect(!DesktopMax.status(on(.local, model: away)).line.contains("answers on this computer."))
        #expect(DesktopMax.status(on()).line.contains("straight from this computer to Claude"))
        var paused = on()
        paused.paused = true
        #expect(DesktopMax.status(paused).title == "Max is paused")
    }

    @Test func theMonthInWords() {
        var state = on()
        let day = "2027-01-02"
        #expect(DesktopMax.spent(state, day: day) == "Nothing asked this month.")
        _ = state.count(.init(day: day, feature: .ask, model: "small", input: 10, output: 5, cost: 0.001))
        _ = state.count(.init(day: day, feature: .ask, model: "small", input: 10, output: 5, cost: 0.001))
        #expect(DesktopMax.spent(state, day: day) == "This month: less than $0.01 for 2 requests.")
        _ = state.count(.init(day: day, feature: .ask, model: "small", input: 10, output: 5, cost: 0.42))
        for _ in 0..<2 { _ = state.count(.init(day: day, feature: .ask, model: "new", input: 10, output: 5, cost: nil)) }
        #expect(DesktopMax.spent(state, day: day) == "This month: about $0.42 for 5 requests. 2 of them have no known price.")
        #expect(DesktopMax.spent(state, day: "2027-02-01") == "Nothing asked this month.")
    }
}
