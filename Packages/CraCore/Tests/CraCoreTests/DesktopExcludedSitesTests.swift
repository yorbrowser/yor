import Testing
@testable import CraCore

/// CommandBarExcludedSitesView's save and the "…" menu's row, on Windows and Linux (Discussion #1550).
@Suite struct DesktopExcludedSitesTests {
    @Test func savesASiteOnce() {
        var list = DesktopExcludedSites(sites: ["reef.test"])
        #expect(list.save("not a site", editing: nil) == nil && list.problem == "Enter a valid website domain." && list.taken == 0)
        #expect(list.save("https://www.reef.test/coral", editing: nil) == nil && list.problem == "This site is already excluded.")
        #expect(list.save("https://www.shoal.test/a?b", editing: nil) == ["reef.test", "shoal.test"] && list.problem == nil && list.taken == 1)
        // In its own place, itself included.
        #expect(list.save("Reef.test", editing: "reef.test") == ["reef.test", "shoal.test"])
        #expect(list.save("atoll.test", editing: "reef.test") == ["atoll.test", "shoal.test"] && list.taken == 3)
        #expect(list.save("shoal.test", editing: "atoll.test") == nil)
        #expect(list.remove("reef.test") == nil && list.problem == nil)
        #expect(list.remove("atoll.test") == ["shoal.test"])
    }

    @Test func theMenuOffersItOnAWebsite() {
        let offer = { (url: String, incognito: Bool) in DesktopExcludedSites.offer(url, incognito: incognito, sites: ["reef.test"]) }
        #expect(offer("https://shoal.test/a", false) == .never && offer("https://shoal.test/a", true) == nil)
        #expect(offer("https://www.reef.test/", false) == .hidden && offer("https://deep.reef.test/", false) == .hidden && offer("https://reef.test/", true) == nil)
        #expect(offer("chrome://settings", false) == nil && offer("", false) == nil)
        let more = DesktopExtensions.more(boosts: true, neverSuggest: .never)
        #expect(more.last?.map(\.action) == ["neverSuggest", "allSiteSettings"] && more.last?[0].on == nil)
        #expect(more.last?[0].tip == "Hide sites from command bar suggestions without removing history.")
        let hidden = DesktopExtensions.more(boosts: true, neverSuggest: .hidden).last?[0]
        #expect(hidden?.title == "Never Suggest" && hidden?.action == "" && hidden?.on == true)
        #expect(DesktopExtensions.more(boosts: true).last?.map(\.action) == ["allSiteSettings"])
    }

    @Test func settingsHasItsRowBeforeQuickActions() {
        let row = DesktopSettings.sections(.commandBar, AppSettings()).last?.rows.first
        #expect(row?.id == "excludedSites" && row?.title == "Excluded sites" && row?.button == "Manage…")
        #expect(DesktopSettings.sections(.commandBar, AppSettings()).last?.rows.map(\.id) == ["excludedSites", "quickActions"])
    }
}
